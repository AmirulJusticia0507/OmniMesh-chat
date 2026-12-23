package api

import (
	"encoding/base64"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/amiruljusticia0507/omnimchat/backend/internal/store"
)

const testSecret = "0123456789abcdef0123456789abcdef"

func TestHealthz(t *testing.T) {
	a := New(nil, []byte(testSecret))
	req := httptest.NewRequest(http.MethodGet, "/healthz", nil)
	rec := httptest.NewRecorder()
	a.Handler().ServeHTTP(rec, req)
	if rec.Code != 200 {
		t.Fatalf("status=%d body=%s", rec.Code, rec.Body.String())
	}
	if !strings.Contains(rec.Body.String(), "\"ok\"") {
		t.Fatalf("unexpected body: %s", rec.Body.String())
	}
}

func TestInvalidTokenRejected(t *testing.T) {
	a := New(nil, []byte(testSecret))
	req := httptest.NewRequest(http.MethodGet, "/api/v1/messages/pending", nil)
	req.Header.Set("Authorization", "Bearer not-a-token")
	rec := httptest.NewRecorder()
	a.Handler().ServeHTTP(rec, req)
	if rec.Code != 401 {
		t.Fatalf("status=%d body=%s", rec.Code, rec.Body.String())
	}
}

func TestAuthRequiredForPending(t *testing.T) {
	a := New(nil, []byte(testSecret))
	req := httptest.NewRequest(http.MethodGet, "/api/v1/messages/pending", nil)
	rec := httptest.NewRecorder()
	a.Handler().ServeHTTP(rec, req)
	if rec.Code != 401 {
		t.Fatalf("status=%d body=%s", rec.Code, rec.Body.String())
	}
}

func TestDeleteRequiresAuth(t *testing.T) {
	a := New(nil, []byte(testSecret))
	req := httptest.NewRequest(http.MethodDelete, "/api/v1/users/me", nil)
	rec := httptest.NewRecorder()
	a.Handler().ServeHTTP(rec, req)
	if rec.Code != 401 {
		t.Fatalf("status=%d body=%s", rec.Code, rec.Body.String())
	}
}

func TestLookupRequiresAuth(t *testing.T) {
	a := New(nil, []byte(testSecret))
	handler := a.auth(http.HandlerFunc(a.lookupContacts))
	req := httptest.NewRequest(http.MethodPost, "/api/v1/contacts/lookup", strings.NewReader(`{"phone_numbers":["+628123456789"]}`))
	rec := httptest.NewRecorder()
	handler.ServeHTTP(rec, req)
	if rec.Code != 401 {
		t.Fatalf("status=%d body=%s", rec.Code, rec.Body.String())
	}
}

func TestPreKeyRoutesRequireAuth(t *testing.T) {
	a := New(nil, []byte(testSecret))
	for _, tc := range []struct {
		method  string
		path    string
		handler http.Handler
	}{
		{http.MethodPut, "/api/v1/users/me/prekeys", a.auth(http.HandlerFunc(a.publishPreKeys))},
		{http.MethodGet, "/api/v1/users/123e4567-e89b-12d3-a456-426614174000/prekey-bundle", a.auth(http.HandlerFunc(a.takePreKeyBundle))},
	} {
		req := httptest.NewRequest(tc.method, tc.path, strings.NewReader(`{}`))
		rec := httptest.NewRecorder()
		tc.handler.ServeHTTP(rec, req)
		if rec.Code != http.StatusUnauthorized {
			t.Errorf("%s %s status=%d body=%s", tc.method, tc.path, rec.Code, rec.Body.String())
		}
	}
}

func TestValidatePreKeyPublication(t *testing.T) {
	encoded := base64.RawURLEncoding.EncodeToString([]byte("public-key-bytes"))
	signature := base64.RawURLEncoding.EncodeToString(make([]byte, 64))
	p := preKeyPublication{
		Version: 1, Protocol: "signal-libsignal-pqxdh", RegistrationID: 3, DeviceID: 1,
		IdentityKey:    encoded,
		SignedPreKey:   publicPreKey{ID: 1, PublicKey: encoded, Signature: signature, Timestamp: 1},
		KyberPreKey:    publicPreKey{ID: 1, PublicKey: encoded, Signature: signature, Timestamp: 1},
		OneTimePreKeys: []publicPreKey{{ID: 9, PublicKey: encoded}},
	}
	keys, err := p.validate()
	if err != nil || len(keys) != 1 || string(keys[0].PublicKey) != "public-key-bytes" {
		t.Fatalf("valid publication rejected: keys=%v err=%v", keys, err)
	}
	p.Protocol = "webcrypto-p256-prototype"
	if _, err := p.validate(); err == nil {
		t.Fatal("non-Signal bundle was accepted")
	}
	p.Protocol = "signal-libsignal-pqxdh"
	p.OneTimePreKeys = append(p.OneTimePreKeys, p.OneTimePreKeys[0])
	if _, err := p.validate(); err == nil {
		t.Fatal("duplicate one-time key id was accepted")
	}
}

func TestValidPhone(t *testing.T) {
	for _, phone := range []string{"+628123456789", "+14155552671"} {
		if !validPhone(phone) {
			t.Fatalf("valid phone rejected: %s", phone)
		}
	}
	for _, phone := range []string{"", "08123456789", "+62 812-3456-789", "+", "+123456", "+12345678901234567"} {
		if validPhone(phone) {
			t.Fatalf("invalid phone accepted: %s", phone)
		}
	}
}

func TestTokenRoundTripAndRejectsTampering(t *testing.T) {
	a := New(nil, []byte(testSecret))
	valid := a.token("user-1", time.Now().Add(time.Hour))
	subject, err := a.verify(valid)
	if err != nil || subject != "user-1" {
		t.Fatalf("verify valid token: subject=%q err=%v", subject, err)
	}
	if _, err := a.verify(valid + "x"); err == nil {
		t.Fatal("tampered token was accepted")
	}
	expired := a.token("user-1", time.Now().Add(-time.Second))
	if _, err := a.verify(expired); err == nil {
		t.Fatal("expired token was accepted")
	}
	other := New(nil, []byte("another-secret-that-is-long-enough!!"))
	if _, err := other.verify(valid); err == nil {
		t.Fatal("token signed with a different secret was accepted")
	}
}

func TestValidMessage(t *testing.T) {
	cipher := base64.RawURLEncoding.EncodeToString([]byte("ciphertext"))
	valid := store.Message{
		ID:            "123e4567-e89b-12d3-a456-426614174000",
		RecipientID:   "123e4567-e89b-12d3-a456-426614174001",
		Ciphertext:    cipher,
		CryptoVersion: 1,
		CreatedAt:     time.Now(),
	}
	if !validMessage(valid) {
		t.Fatal("valid message rejected")
	}
	for name, mutate := range map[string]func(*store.Message){
		"bad id":          func(m *store.Message) { m.ID = "not-a-uuid" },
		"bad recipient":   func(m *store.Message) { m.RecipientID = "x" },
		"empty cipher":    func(m *store.Message) { m.Ciphertext = "" },
		"bad base64":      func(m *store.Message) { m.Ciphertext = "!!!" },
		"zero version":    func(m *store.Message) { m.CryptoVersion = 0 },
		"zero created at": func(m *store.Message) { m.CreatedAt = time.Time{} },
		"expired": func(m *store.Message) {
			past := time.Now().Add(-time.Minute)
			m.ExpiresAt = &past
		},
		"oversized": func(m *store.Message) { m.Ciphertext = strings.Repeat("A", 350001) },
	} {
		t.Run(name, func(t *testing.T) {
			m := valid
			mutate(&m)
			if validMessage(m) {
				t.Fatal("invalid message accepted")
			}
		})
	}
}

func TestCORSOriginPolicy(t *testing.T) {
	a := New(nil, []byte(testSecret))
	a.SetAllowedOrigins([]string{"https://chat.example.test", " https://second.example.test "})

	disallowed := httptest.NewRequest(http.MethodOptions, "/api/v1/messages/pending", nil)
	disallowed.Header.Set("Origin", "https://evil.example.test")
	rec := httptest.NewRecorder()
	a.Handler().ServeHTTP(rec, disallowed)
	if rec.Code != 403 {
		t.Fatalf("disallowed origin status=%d", rec.Code)
	}

	allowed := httptest.NewRequest(http.MethodOptions, "/api/v1/messages/pending", nil)
	allowed.Header.Set("Origin", "https://chat.example.test")
	allowed.Header.Set("Access-Control-Request-Method", "PUT")
	rec = httptest.NewRecorder()
	a.Handler().ServeHTTP(rec, allowed)
	if rec.Code != http.StatusNoContent || rec.Header().Get("Access-Control-Allow-Origin") != "https://chat.example.test" || !strings.Contains(rec.Header().Get("Access-Control-Allow-Methods"), "PUT") {
		t.Fatalf("allowed preflight status=%d headers=%v", rec.Code, rec.Header())
	}
}
