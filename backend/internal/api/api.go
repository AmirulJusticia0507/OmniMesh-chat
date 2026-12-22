package api

import (
	"context"
	"crypto/hmac"
	"crypto/sha256"
	"encoding/base64"
	"encoding/json"
	"errors"
	"io"
	"net"
	"net/http"
	"strconv"
	"strings"
	"sync"
	"time"

	"github.com/amiruljusticia0507/omnimchat/backend/internal/store"
	"github.com/gorilla/websocket"
)

const maxBody = 1 << 20

type API struct {
	db       *store.Store
	secret   []byte
	upgrader websocket.Upgrader
	peers    sync.Map
	limits   sync.Map
}

func New(db *store.Store, secret []byte) *API {
	return &API{db: db, secret: secret, upgrader: websocket.Upgrader{CheckOrigin: func(r *http.Request) bool { return r.Header.Get("Origin") == "" }}}
}
func (a *API) Handler() http.Handler {
	m := http.NewServeMux()
	m.HandleFunc("GET /healthz", func(w http.ResponseWriter, r *http.Request) { write(w, 200, map[string]string{"status": "ok"}) })
	m.HandleFunc("POST /api/v1/users", a.register)
	m.HandleFunc("POST /api/v1/phone-verifications", a.verificationUnavailable)
	m.HandleFunc("POST /api/v1/phone-verifications/{id}/confirm", a.verificationUnavailable)
	m.Handle("/api/v1/ws", a.auth(http.HandlerFunc(a.ws)))
	m.Handle("/api/v1/messages/sync-batch", a.auth(http.HandlerFunc(a.syncBatch)))
	m.Handle("/api/v1/messages/pending", a.auth(http.HandlerFunc(a.pending)))
	m.Handle("/api/v1/messages/", a.auth(http.HandlerFunc(a.status)))
	return securityHeaders(a.rateLimit(m))
}

type bucket struct {
	mu    sync.Mutex
	start time.Time
	count int
}

func (a *API) rateLimit(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		key := r.RemoteAddr
		if host, _, err := net.SplitHostPort(key); err == nil {
			key = host
		}
		value, _ := a.limits.LoadOrStore(key, &bucket{start: time.Now()})
		b := value.(*bucket)
		// Conservative process-local limit; production deployments should use a shared limiter.
		if r.URL.Path == "/api/v1/users" {
			b.mu.Lock()
			if time.Since(b.start) > time.Minute {
				b.start = time.Now()
				b.count = 0
			}
			b.count++
			limited := b.count > 20
			b.mu.Unlock()
			if limited {
				fail(w, 429, "rate_limited", "too many requests")
				return
			}
		}
		next.ServeHTTP(w, r)
	})
}
func securityHeaders(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("X-Content-Type-Options", "nosniff")
		w.Header().Set("Cache-Control", "no-store")
		next.ServeHTTP(w, r)
	})
}

type userPayload struct {
	DisplayName string          `json:"display_name"`
	Phone       string          `json:"phone_number"`
	PublicKey   json.RawMessage `json:"public_key_bundle"`
}

func (a *API) register(w http.ResponseWriter, r *http.Request) {
	var p userPayload
	if !decode(w, r, &p) {
		return
	}
	if strings.TrimSpace(p.DisplayName) == "" || len(p.DisplayName) > 100 || len(p.Phone) > 20 || !json.Valid(p.PublicKey) {
		fail(w, 400, "invalid_request", "display name and valid public key bundle are required")
		return
	}
	if p.Phone != "" && !strings.HasPrefix(p.Phone, "+") {
		fail(w, 400, "invalid_phone", "phone number must use E.164 format")
		return
	}
	u, err := a.db.CreateUser(r.Context(), strings.TrimSpace(p.DisplayName), p.Phone, p.PublicKey)
	if err != nil {
		fail(w, 409, "registration_failed", "account could not be created")
		return
	}
	token := a.token(u.ID, time.Now().Add(24*time.Hour))
	write(w, 201, map[string]any{"user": u, "access_token": token, "token_type": "Bearer", "expires_in": 86400})
}
func (a *API) verificationUnavailable(w http.ResponseWriter, r *http.Request) {
	fail(w, 503, "verification_provider_unconfigured", "phone verification is unavailable until an OTP provider is configured")
}
func (a *API) syncBatch(w http.ResponseWriter, r *http.Request) {
	var p struct {
		Messages []store.Message `json:"messages"`
	}
	if !decode(w, r, &p) {
		return
	}
	if len(p.Messages) > 100 {
		fail(w, 413, "batch_too_large", "maximum batch size is 100")
		return
	}
	results := make([]store.ItemResult, 0, len(p.Messages))
	sender := userID(r)
	for _, m := range p.Messages {
		res := store.ItemResult{ID: m.ID}
		if !validMessage(m) {
			res.Result = "rejected"
			res.Code = "invalid_message"
		} else if ok, err := a.db.UserExists(r.Context(), m.RecipientID); err != nil {
			res.Result = "rejected"
			res.Code = "server_error"
		} else if !ok {
			res.Result = "rejected"
			res.Code = "unknown_recipient"
		} else if outcome, err := a.db.InsertMessage(r.Context(), sender, m); err != nil {
			res.Result = "rejected"
			if errors.Is(err, store.ErrConflict) {
				res.Code = "id_conflict"
			} else {
				res.Code = "server_error"
			}
		} else {
			res.Result = outcome
			if outcome == "accepted" {
				a.deliver(m.RecipientID, map[string]any{"type": "message.new", "message": m})
			}
		}
		results = append(results, res)
	}
	write(w, 200, map[string]any{"results": results})
}
func (a *API) pending(w http.ResponseWriter, r *http.Request) {
	limit := 100
	if s := r.URL.Query().Get("limit"); s != "" {
		v, e := strconv.Atoi(s)
		if e != nil || v < 1 || v > 100 {
			fail(w, 400, "invalid_limit", "limit must be between 1 and 100")
			return
		}
		limit = v
	}
	cursor := time.Time{}
	id := ""
	if c := r.URL.Query().Get("cursor"); c != "" {
		raw, e := base64.RawURLEncoding.DecodeString(c)
		if e != nil {
			fail(w, 400, "invalid_cursor", "cursor is invalid")
			return
		}
		parts := strings.SplitN(string(raw), "|", 2)
		if len(parts) != 2 {
			fail(w, 400, "invalid_cursor", "cursor is invalid")
			return
		}
		cursor, e = time.Parse(time.RFC3339Nano, parts[0])
		if e != nil {
			fail(w, 400, "invalid_cursor", "cursor is invalid")
			return
		}
		id = parts[1]
	}
	items, next, id, err := a.db.Pending(r.Context(), userID(r), cursor, id, limit)
	if err != nil {
		fail(w, 500, "server_error", "could not fetch pending messages")
		return
	}
	nextCursor := ""
	if len(items) == limit {
		nextCursor = base64.RawURLEncoding.EncodeToString([]byte(next.Format(time.RFC3339Nano) + "|" + id))
	}
	write(w, 200, map[string]any{"messages": items, "next_cursor": nextCursor})
}
func (a *API) status(w http.ResponseWriter, r *http.Request) {
	if r.Method != "POST" {
		fail(w, 405, "method_not_allowed", "method not allowed")
		return
	}
	path := strings.TrimPrefix(r.URL.Path, "/api/v1/messages/")
	if !strings.HasSuffix(path, "/status") {
		http.NotFound(w, r)
		return
	}
	id := strings.TrimSuffix(path, "/status")
	var p struct {
		Status string `json:"status"`
	}
	if !decode(w, r, &p) {
		return
	}
	if p.Status != "DELIVERED" && p.Status != "READ" {
		fail(w, 400, "invalid_status", "status must be DELIVERED or READ")
		return
	}
	ok, err := a.db.UpdateStatus(r.Context(), userID(r), id, p.Status)
	if err != nil {
		fail(w, 500, "server_error", "could not update status")
		return
	}
	if !ok {
		fail(w, 404, "message_not_found", "message not found or status transition is invalid")
		return
	}
	write(w, 200, map[string]string{"message_id": id, "status": p.Status})
}
func (a *API) ws(w http.ResponseWriter, r *http.Request) {
	conn, err := a.upgrader.Upgrade(w, r, nil)
	if err != nil {
		return
	}
	defer conn.Close()
	id := userID(r)
	ch := make(chan any, 32)
	actual, _ := a.peers.LoadOrStore(id, ch)
	if actual != ch {
		a.peers.Store(id, ch)
	}
	defer a.peers.CompareAndDelete(id, ch)
	conn.SetReadLimit(maxBody)
	conn.SetReadDeadline(time.Now().Add(70 * time.Second))
	conn.SetPongHandler(func(string) error { conn.SetReadDeadline(time.Now().Add(70 * time.Second)); return nil })
	done := make(chan struct{})
	var writeMu sync.Mutex
	writeJSON := func(v any) error {
		writeMu.Lock()
		defer writeMu.Unlock()
		_ = conn.SetWriteDeadline(time.Now().Add(10 * time.Second))
		return conn.WriteJSON(v)
	}
	go func() {
		defer close(done)
		ticker := time.NewTicker(30 * time.Second)
		defer ticker.Stop()
		for {
			select {
			case v := <-ch:
				if writeJSON(v) != nil {
					return
				}
			case <-ticker.C:
				writeMu.Lock()
				_ = conn.SetWriteDeadline(time.Now().Add(10 * time.Second))
				err := conn.WriteMessage(websocket.PingMessage, nil)
				writeMu.Unlock()
				if err != nil {
					return
				}
			}
		}
	}()
	for {
		var frame struct {
			Type    string        `json:"type"`
			Message store.Message `json:"message"`
		}
		if err = conn.ReadJSON(&frame); err != nil {
			break
		}
		if frame.Type != "message.send" || !validMessage(frame.Message) {
			_ = writeJSON(map[string]any{"type": "error", "code": "invalid_message"})
			continue
		}
		frame.Message.SenderID = id
		if ok, e := a.db.UserExists(r.Context(), frame.Message.RecipientID); e != nil || !ok {
			_ = writeJSON(map[string]any{"type": "error", "message_id": frame.Message.ID, "code": "unknown_recipient"})
			continue
		}
		out, e := a.db.InsertMessage(r.Context(), id, frame.Message)
		if e != nil {
			code := "server_error"
			if errors.Is(e, store.ErrConflict) {
				code = "id_conflict"
			}
			_ = writeJSON(map[string]any{"type": "error", "message_id": frame.Message.ID, "code": code})
			continue
		}
		_ = writeJSON(map[string]any{"type": "message.accepted", "message_id": frame.Message.ID, "result": out})
		if out == "accepted" {
			a.deliver(frame.Message.RecipientID, map[string]any{"type": "message.new", "message": frame.Message})
		}
	}
	conn.Close()
	<-done
}
func (a *API) deliver(id string, v any) {
	if c, ok := a.peers.Load(id); ok {
		select {
		case c.(chan any) <- v:
		default:
		}
	}
}
func (a *API) auth(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		h := strings.TrimSpace(strings.TrimPrefix(r.Header.Get("Authorization"), "Bearer "))
		if h == r.Header.Get("Authorization") {
			fail(w, 401, "unauthorized", "bearer token required")
			return
		}
		id, err := a.verify(h)
		if err != nil {
			fail(w, 401, "unauthorized", "token is invalid or expired")
			return
		}
		r = withUser(r, id)
		next.ServeHTTP(w, r)
	})
}
func (a *API) token(id string, exp time.Time) string {
	header := base64.RawURLEncoding.EncodeToString([]byte(`{"alg":"HS256","typ":"JWT"}`))
	payload, _ := json.Marshal(map[string]any{"sub": id, "exp": exp.Unix(), "iat": time.Now().Unix()})
	body := header + "." + base64.RawURLEncoding.EncodeToString(payload)
	mac := hmac.New(sha256.New, a.secret)
	mac.Write([]byte(body))
	return body + "." + base64.RawURLEncoding.EncodeToString(mac.Sum(nil))
}
func (a *API) verify(t string) (string, error) {
	p := strings.Split(t, ".")
	if len(p) != 3 || p[0] != base64.RawURLEncoding.EncodeToString([]byte(`{"alg":"HS256","typ":"JWT"}`)) {
		return "", errors.New("bad token")
	}
	mac := hmac.New(sha256.New, a.secret)
	mac.Write([]byte(p[0] + "." + p[1]))
	sig, e := base64.RawURLEncoding.DecodeString(p[2])
	if e != nil || !hmac.Equal(sig, mac.Sum(nil)) {
		return "", errors.New("bad signature")
	}
	body, e := base64.RawURLEncoding.DecodeString(p[1])
	if e != nil {
		return "", e
	}
	var claims struct {
		Subject string `json:"sub"`
		Exp     int64  `json:"exp"`
	}
	if e = json.Unmarshal(body, &claims); e != nil || claims.Subject == "" || time.Now().Unix() >= claims.Exp {
		return "", errors.New("expired")
	}
	return claims.Subject, nil
}
func validMessage(m store.Message) bool {
	return m.ID != "" && m.RecipientID != "" && len(m.Ciphertext) > 0 && len(m.Ciphertext) <= 256<<10 && m.CryptoVersion > 0 && !m.CreatedAt.IsZero() && (m.ExpiresAt == nil || m.ExpiresAt.After(time.Now()))
}
func decode(w http.ResponseWriter, r *http.Request, v any) bool {
	r.Body = http.MaxBytesReader(w, r.Body, maxBody)
	d := json.NewDecoder(r.Body)
	d.DisallowUnknownFields()
	if err := d.Decode(v); err != nil {
		fail(w, 400, "invalid_request", "request body is invalid")
		return false
	}
	var extra any
	if err := d.Decode(&extra); !errors.Is(err, io.EOF) {
		fail(w, 400, "invalid_request", "request must contain one JSON value")
		return false
	}
	return true
}
func write(w http.ResponseWriter, status int, v any) {
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(v)
}
func fail(w http.ResponseWriter, status int, code, message string) {
	write(w, status, map[string]any{"error": map[string]string{"code": code, "message": message}})
}

type contextKey string

func withUser(r *http.Request, id string) *http.Request {
	return r.WithContext(context.WithValue(r.Context(), contextKey("user"), id))
}
func userID(r *http.Request) string {
	id, _ := r.Context().Value(contextKey("user")).(string)
	return id
}
