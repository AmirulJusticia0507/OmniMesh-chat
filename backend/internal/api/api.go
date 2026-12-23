package api

import (
	"context"
	"crypto/hmac"
	"crypto/sha256"
	"database/sql"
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
	"github.com/amiruljusticia0507/omnimchat/backend/internal/verification"
	"github.com/gorilla/websocket"
)

const maxBody = 1 << 20

type API struct {
	db             *store.Store
	secret         []byte
	upgrader       websocket.Upgrader
	peers          sync.Map
	verifier       verification.Provider
	allowedOrigins map[string]bool
}

func New(db *store.Store, secret []byte) *API {
	a := &API{db: db, secret: secret, allowedOrigins: map[string]bool{}, upgrader: websocket.Upgrader{Subprotocols: []string{"omnimchat.v1"}}}
	a.upgrader.CheckOrigin = a.originAllowed
	return a
}
func (a *API) SetVerificationProvider(provider verification.Provider) { a.verifier = provider }
func (a *API) SetAllowedOrigins(origins []string) {
	for _, origin := range origins {
		origin = strings.TrimSpace(origin)
		if origin != "" {
			a.allowedOrigins[origin] = true
		}
	}
}
func (a *API) Handler() http.Handler {
	m := http.NewServeMux()
	m.HandleFunc("GET /healthz", func(w http.ResponseWriter, r *http.Request) { write(w, 200, map[string]string{"status": "ok"}) })
	m.HandleFunc("POST /api/v1/users", a.register)
	m.Handle("PUT /api/v1/users/me/prekeys", a.auth(http.HandlerFunc(a.publishPreKeys)))
	m.Handle("GET /api/v1/users/{id}/prekey-bundle", a.auth(http.HandlerFunc(a.takePreKeyBundle)))
	m.Handle("POST /api/v1/phone-verifications", a.auth(http.HandlerFunc(a.startVerification)))
	m.Handle("POST /api/v1/phone-verifications/{id}/confirm", a.auth(http.HandlerFunc(a.confirmVerification)))
	m.Handle("DELETE /api/v1/users/me", a.auth(http.HandlerFunc(a.deleteAccount)))
	m.Handle("POST /api/v1/contacts/lookup", a.auth(http.HandlerFunc(a.lookupContacts)))
	m.Handle("/api/v1/ws", a.auth(http.HandlerFunc(a.ws)))
	m.Handle("/api/v1/messages/sync-batch", a.auth(http.HandlerFunc(a.syncBatch)))
	m.Handle("/api/v1/messages/pending", a.auth(http.HandlerFunc(a.pending)))
	m.Handle("/api/v1/messages/", a.auth(http.HandlerFunc(a.status)))
	return a.cors(securityHeaders(a.rateLimit(m)))
}

func (a *API) originAllowed(r *http.Request) bool {
	origin := r.Header.Get("Origin")
	return origin == "" || a.allowedOrigins[origin]
}
func (a *API) cors(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		origin := r.Header.Get("Origin")
		if origin != "" && !a.allowedOrigins[origin] {
			fail(w, 403, "origin_not_allowed", "browser origin is not configured")
			return
		}
		if origin != "" {
			w.Header().Set("Access-Control-Allow-Origin", origin)
			w.Header().Add("Vary", "Origin")
			w.Header().Set("Access-Control-Allow-Headers", "Authorization, Content-Type")
			w.Header().Set("Access-Control-Allow-Methods", "GET, POST, PUT, DELETE, OPTIONS")
		}
		if r.Method == http.MethodOptions {
			w.WriteHeader(http.StatusNoContent)
			return
		}
		next.ServeHTTP(w, r)
	})
}

func (a *API) rateLimit(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		key := r.RemoteAddr
		if host, _, err := net.SplitHostPort(key); err == nil {
			key = host
		}
		if r.Method == http.MethodPost || r.Method == http.MethodPut {
			route := r.URL.Path
			if strings.HasPrefix(route, "/api/v1/messages/") && strings.HasSuffix(route, "/status") {
				route = "/api/v1/messages/*/status"
			}
			if strings.HasPrefix(route, "/api/v1/phone-verifications/") {
				route = "/api/v1/phone-verifications/*/confirm"
			}
			key += ":" + route
			limit := 60
			if route == "/api/v1/users" {
				limit = 20
			}
			if route == "/api/v1/contacts/lookup" {
				limit = 30
			}
			allowed, err := a.db.AllowRequest(r.Context(), key, limit, 60)
			if err != nil {
				fail(w, 503, "rate_limiter_unavailable", "request could not be rate limited")
				return
			}
			if !allowed {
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

type preKeyPublication struct {
	Version        int            `json:"version"`
	Protocol       string         `json:"protocol"`
	RegistrationID int            `json:"registration_id"`
	DeviceID       int            `json:"device_id"`
	IdentityKey    string         `json:"identity_key"`
	SignedPreKey   publicPreKey   `json:"signed_pre_key"`
	KyberPreKey    publicPreKey   `json:"kyber_pre_key"`
	OneTimePreKeys []publicPreKey `json:"one_time_pre_keys"`
}

type publicPreKey struct {
	ID        uint32 `json:"id"`
	PublicKey string `json:"public_key"`
	Signature string `json:"signature,omitempty"`
	Timestamp int64  `json:"timestamp,omitempty"`
}

func (p preKeyPublication) validate() ([]store.OneTimePreKey, error) {
	if p.Version != 1 || p.Protocol != "signal-libsignal-pqxdh" || p.RegistrationID < 1 || p.RegistrationID > 16383 || p.DeviceID < 1 || p.DeviceID > 127 || len(p.OneTimePreKeys) > 100 {
		return nil, errors.New("invalid pre-key bundle metadata")
	}
	if _, err := decodePublicKey(p.IdentityKey); err != nil {
		return nil, err
	}
	if _, err := decodePublicKey(p.SignedPreKey.PublicKey); err != nil || p.SignedPreKey.Signature == "" {
		return nil, errors.New("invalid signed pre-key")
	}
	signedSignature, err := decodePublicKey(p.SignedPreKey.Signature)
	if err != nil || len(signedSignature) != 64 {
		return nil, errors.New("invalid signed pre-key signature")
	}
	if _, err := decodePublicKey(p.KyberPreKey.PublicKey); err != nil || p.KyberPreKey.Signature == "" {
		return nil, errors.New("invalid Kyber pre-key")
	}
	kyberSignature, err := decodePublicKey(p.KyberPreKey.Signature)
	if err != nil || len(kyberSignature) != 64 {
		return nil, errors.New("invalid Kyber pre-key signature")
	}
	seen := make(map[uint32]bool, len(p.OneTimePreKeys))
	keys := make([]store.OneTimePreKey, 0, len(p.OneTimePreKeys))
	for _, key := range p.OneTimePreKeys {
		publicKey, err := decodePublicKey(key.PublicKey)
		if key.Signature != "" || key.Timestamp != 0 || err != nil || seen[key.ID] {
			return nil, errors.New("invalid one-time pre-key")
		}
		seen[key.ID] = true
		keys = append(keys, store.OneTimePreKey{ID: key.ID, PublicKey: publicKey})
	}
	return keys, nil
}

func decodePublicKey(raw string) ([]byte, error) {
	if raw == "" || len(raw) > 8192 {
		return nil, errors.New("invalid public key encoding")
	}
	decoded, err := base64.RawURLEncoding.DecodeString(strings.TrimRight(raw, "="))
	if err != nil || len(decoded) == 0 || len(decoded) > 4096 {
		return nil, errors.New("invalid public key encoding")
	}
	return decoded, nil
}

func (a *API) publishPreKeys(w http.ResponseWriter, r *http.Request) {
	var p preKeyPublication
	if !decode(w, r, &p) {
		return
	}
	keys, err := p.validate()
	if err != nil {
		fail(w, 400, "invalid_prekey_bundle", err.Error())
		return
	}
	p.OneTimePreKeys = nil
	bundle, err := json.Marshal(p)
	if err != nil {
		fail(w, 400, "invalid_prekey_bundle", "could not encode pre-key bundle")
		return
	}
	if err := a.db.PublishPreKeys(r.Context(), userID(r), bundle, keys); err != nil {
		if errors.Is(err, sql.ErrNoRows) {
			fail(w, 404, "account_not_found", "account not found")
		} else if errors.Is(err, store.ErrPreKeyConflict) {
			fail(w, 409, "prekey_id_conflict", "one-time pre-key id was reused")
		} else {
			fail(w, 503, "prekey_store_unavailable", "pre-key bundle could not be stored")
		}
		return
	}
	w.WriteHeader(http.StatusNoContent)
}

func (a *API) takePreKeyBundle(w http.ResponseWriter, r *http.Request) {
	id := r.PathValue("id")
	if !validUUID(id) {
		fail(w, 400, "invalid_user_id", "user id must be a UUID")
		return
	}
	bundle, key, err := a.db.TakePreKeyBundle(r.Context(), id)
	if errors.Is(err, sql.ErrNoRows) {
		fail(w, 404, "prekey_bundle_not_found", "pre-key bundle not found")
		return
	}
	if err != nil {
		fail(w, 503, "prekey_store_unavailable", "pre-key bundle could not be loaded")
		return
	}
	var decoded map[string]any
	if err := json.Unmarshal(bundle, &decoded); err != nil {
		fail(w, 503, "invalid_stored_bundle", "stored pre-key bundle is invalid")
		return
	}
	if key != nil {
		decoded["one_time_pre_key"] = publicPreKey{ID: key.ID, PublicKey: base64.RawURLEncoding.EncodeToString(key.PublicKey)}
	}
	write(w, 200, decoded)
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
	publicBundle := p.PublicKey
	var oneTimePreKeys []store.OneTimePreKey
	var protocol struct {
		Protocol string `json:"protocol"`
	}
	if err := json.Unmarshal(p.PublicKey, &protocol); err == nil && protocol.Protocol == "signal-libsignal-pqxdh" {
		var publication preKeyPublication
		if err := json.Unmarshal(p.PublicKey, &publication); err != nil {
			fail(w, 400, "invalid_prekey_bundle", "pre-key bundle is invalid")
			return
		}
		keys, err := publication.validate()
		if err != nil {
			fail(w, 400, "invalid_prekey_bundle", err.Error())
			return
		}
		publication.OneTimePreKeys = nil
		publicBundle, err = json.Marshal(publication)
		if err != nil {
			fail(w, 400, "invalid_prekey_bundle", "could not encode pre-key bundle")
			return
		}
		oneTimePreKeys = keys
	}
	u, err := a.db.CreateUserWithPreKeys(r.Context(), strings.TrimSpace(p.DisplayName), p.Phone, publicBundle, oneTimePreKeys)
	if err != nil {
		fail(w, 409, "registration_failed", "account could not be created")
		return
	}
	token := a.token(u.ID, time.Now().Add(24*time.Hour))
	write(w, 201, map[string]any{"user": u, "access_token": token, "token_type": "Bearer", "expires_in": 86400})
}
func (a *API) startVerification(w http.ResponseWriter, r *http.Request) {
	if a.verifier == nil {
		fail(w, 503, "verification_provider_unconfigured", "phone verification is unavailable until an OTP provider is configured")
		return
	}
	var p struct {
		Phone string `json:"phone_number"`
	}
	if !decode(w, r, &p) {
		return
	}
	if len(p.Phone) < 8 || len(p.Phone) > 20 || !strings.HasPrefix(p.Phone, "+") {
		fail(w, 400, "invalid_phone", "phone number must use E.164 format")
		return
	}
	if err := a.verifier.Start(r.Context(), p.Phone); err != nil {
		fail(w, 502, "verification_provider_error", "could not start phone verification")
		return
	}
	write(w, 202, map[string]string{"status": "pending"})
}
func (a *API) confirmVerification(w http.ResponseWriter, r *http.Request) {
	if a.verifier == nil {
		fail(w, 503, "verification_provider_unconfigured", "phone verification is unavailable until an OTP provider is configured")
		return
	}
	var p struct {
		Phone string `json:"phone_number"`
		Code  string `json:"code"`
	}
	if !decode(w, r, &p) {
		return
	}
	if p.Phone == "" || len(p.Code) < 4 || len(p.Code) > 10 {
		fail(w, 400, "invalid_request", "phone number and verification code are required")
		return
	}
	approved, err := a.verifier.Confirm(r.Context(), p.Phone, p.Code)
	if err != nil {
		fail(w, 502, "verification_provider_error", "could not confirm phone verification")
		return
	}
	if !approved {
		fail(w, 400, "invalid_code", "verification code was not approved")
		return
	}
	if err = a.db.VerifyPhone(r.Context(), userID(r), p.Phone); err != nil {
		fail(w, 400, "phone_mismatch", "phone number does not belong to this account")
		return
	}
	write(w, 200, map[string]string{"status": "verified"})
}
func (a *API) lookupContacts(w http.ResponseWriter, r *http.Request) {
	var p struct {
		PhoneNumbers []string `json:"phone_numbers"`
	}
	if !decode(w, r, &p) {
		return
	}
	if len(p.PhoneNumbers) == 0 || len(p.PhoneNumbers) > 100 {
		fail(w, 400, "invalid_request", "phone_numbers must contain between 1 and 100 numbers")
		return
	}
	phones := make([]string, 0, len(p.PhoneNumbers))
	seen := map[string]bool{}
	for _, raw := range p.PhoneNumbers {
		phone := strings.TrimSpace(raw)
		if !validPhone(phone) {
			fail(w, 400, "invalid_phone", "phone numbers must use E.164 format")
			return
		}
		if !seen[phone] {
			seen[phone] = true
			phones = append(phones, phone)
		}
	}
	matches, err := a.db.LookupVerifiedPhones(r.Context(), phones, userID(r))
	if err != nil {
		fail(w, 500, "server_error", "could not look up contacts")
		return
	}
	write(w, 200, map[string]any{"matches": matches})
}
func validPhone(phone string) bool {
	if len(phone) < 9 || len(phone) > 16 || phone[0] != '+' {
		return false
	}
	for _, c := range phone[1:] {
		if c < '0' || c > '9' {
			return false
		}
	}
	return true
}
func (a *API) deleteAccount(w http.ResponseWriter, r *http.Request) {
	if err := a.db.DeleteUser(r.Context(), userID(r)); err != nil {
		fail(w, 500, "server_error", "could not delete account")
		return
	}
	write(w, 200, map[string]string{"status": "deleted"})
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
		m.SenderID = sender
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
	sender, ok, err := a.db.UpdateStatus(r.Context(), userID(r), id, p.Status)
	if err != nil {
		fail(w, 500, "server_error", "could not update status")
		return
	}
	if !ok {
		fail(w, 404, "message_not_found", "message not found or status transition is invalid")
		return
	}
	if sender != "" && sender != userID(r) {
		a.deliver(sender, map[string]any{"type": "message.status", "message_id": id, "status": p.Status})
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
		if h == r.Header.Get("Authorization") && r.URL.Path == "/api/v1/ws" {
			for _, protocol := range websocket.Subprotocols(r) {
				if strings.HasPrefix(protocol, "omnimchat.auth.") {
					h = strings.TrimPrefix(protocol, "omnimchat.auth.")
					break
				}
			}
		}
		if h == r.Header.Get("Authorization") {
			fail(w, 401, "unauthorized", "bearer token required")
			return
		}
		id, err := a.verify(h)
		if err != nil {
			fail(w, 401, "unauthorized", "token is invalid or expired")
			return
		}
		if ok, err := a.db.UserExists(r.Context(), id); err != nil || !ok {
			fail(w, 401, "unauthorized", "account no longer exists")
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
	if !validUUID(m.ID) || !validUUID(m.RecipientID) || len(m.Ciphertext) == 0 || len(m.Ciphertext) > 350000 || m.CryptoVersion <= 0 || m.CreatedAt.IsZero() || (m.ExpiresAt != nil && !m.ExpiresAt.After(time.Now())) {
		return false
	}
	bytes, err := base64.RawURLEncoding.DecodeString(m.Ciphertext)
	return err == nil && len(bytes) > 0 && len(bytes) <= 256<<10
}
func validUUID(value string) bool {
	if len(value) != 36 {
		return false
	}
	for i, c := range value {
		if i == 8 || i == 13 || i == 18 || i == 23 {
			if c != '-' {
				return false
			}
			continue
		}
		if !((c >= '0' && c <= '9') || (c >= 'a' && c <= 'f') || (c >= 'A' && c <= 'F')) {
			return false
		}
	}
	return true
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
