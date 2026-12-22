package store

import (
	"context"
	"database/sql"
	"encoding/base64"
	"encoding/json"
	"errors"
	"time"
)

type Store struct{ db *sql.DB }

func New(db *sql.DB) *Store { return &Store{db: db} }

func Migrate(ctx context.Context, db *sql.DB) error {
	_, err := db.ExecContext(ctx, `CREATE TABLE IF NOT EXISTS users (
 id UUID PRIMARY KEY, display_name VARCHAR(100) NOT NULL, phone_number_e164 VARCHAR(20) UNIQUE,
 phone_verified_at TIMESTAMPTZ, public_key_bundle JSONB NOT NULL, created_at TIMESTAMPTZ NOT NULL DEFAULT NOW());
CREATE TABLE IF NOT EXISTS messages (
 id UUID PRIMARY KEY, sender_id UUID NOT NULL REFERENCES users(id), recipient_id UUID NOT NULL REFERENCES users(id),
 ciphertext BYTEA NOT NULL, crypto_version SMALLINT NOT NULL, status VARCHAR(20) NOT NULL DEFAULT 'SENT_SERVER',
 created_at TIMESTAMPTZ NOT NULL, expires_at TIMESTAMPTZ, server_received_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
 delivered_at TIMESTAMPTZ, read_at TIMESTAMPTZ,
 CONSTRAINT messages_status_check CHECK (status IN ('SENT_SERVER','DELIVERED','READ')));
CREATE INDEX IF NOT EXISTS idx_messages_pending ON messages(recipient_id, server_received_at, id) WHERE status='SENT_SERVER';`)
	return err
}

type User struct {
	ID          string          `json:"user_id"`
	DisplayName string          `json:"display_name"`
	Phone       string          `json:"phone_number,omitempty"`
	Verified    bool            `json:"phone_verified"`
	PublicKey   json.RawMessage `json:"public_key_bundle"`
	CreatedAt   time.Time       `json:"created_at"`
}

func (s *Store) CreateUser(ctx context.Context, display, phone string, key json.RawMessage) (User, error) {
	var u User
	err := s.db.QueryRowContext(ctx, `INSERT INTO users(id,display_name,phone_number_e164,public_key_bundle) VALUES(gen_random_uuid(),$1,NULLIF($2,''),$3) RETURNING id::text,display_name,COALESCE(phone_number_e164,''),phone_verified_at IS NOT NULL,public_key_bundle,created_at`, display, phone, key).Scan(&u.ID, &u.DisplayName, &u.Phone, &u.Verified, &u.PublicKey, &u.CreatedAt)
	return u, err
}
func (s *Store) UserExists(ctx context.Context, id string) (bool, error) {
	var ok bool
	err := s.db.QueryRowContext(ctx, "SELECT EXISTS(SELECT 1 FROM users WHERE id=$1)", id).Scan(&ok)
	return ok, err
}

type Message struct {
	ID               string     `json:"id"`
	SenderID         string     `json:"sender_id,omitempty"`
	RecipientID      string     `json:"recipient_id"`
	Ciphertext       string     `json:"ciphertext"`
	CryptoVersion    int16      `json:"crypto_version"`
	CreatedAt        time.Time  `json:"created_at"`
	ExpiresAt        *time.Time `json:"expires_at,omitempty"`
	ServerReceivedAt time.Time  `json:"-"`
}
type ItemResult struct {
	ID     string `json:"message_id"`
	Result string `json:"result"`
	Code   string `json:"code,omitempty"`
}

func (s *Store) InsertMessage(ctx context.Context, sender string, m Message) (string, error) {
	ciphertext, err := base64.RawURLEncoding.DecodeString(m.Ciphertext)
	if err != nil {
		return "", errors.New("ciphertext must be base64url")
	}
	var result string
	err = s.db.QueryRowContext(ctx, `INSERT INTO messages(id,sender_id,recipient_id,ciphertext,crypto_version,created_at,expires_at)
VALUES($1,$2,$3,$4,$5,$6,$7) ON CONFLICT(id) DO NOTHING RETURNING 'accepted'`, m.ID, sender, m.RecipientID, ciphertext, m.CryptoVersion, m.CreatedAt, m.ExpiresAt).Scan(&result)
	if err == nil {
		return result, nil
	}
	if !errors.Is(err, sql.ErrNoRows) {
		return "", err
	}
	var oldSender, oldRecipient string
	var oldCipher []byte
	var oldVersion int16
	err = s.db.QueryRowContext(ctx, "SELECT sender_id::text,recipient_id::text,ciphertext,crypto_version FROM messages WHERE id=$1", m.ID).Scan(&oldSender, &oldRecipient, &oldCipher, &oldVersion)
	if err != nil {
		return "", err
	}
	if oldSender != sender || oldRecipient != m.RecipientID || oldVersion != m.CryptoVersion || string(oldCipher) != string(ciphertext) {
		return "", ErrConflict
	}
	return "duplicate", nil
}

var ErrConflict = errors.New("message id conflicts with existing envelope")

func (s *Store) Pending(ctx context.Context, user string, cursor time.Time, cursorID string, limit int) ([]Message, time.Time, string, error) {
	var cursorTime any
	var cursorIDValue any
	if cursorID != "" {
		cursorTime = cursor
		cursorIDValue = cursorID
	}
	rows, err := s.db.QueryContext(ctx, `SELECT id::text,sender_id::text,recipient_id::text,ciphertext,crypto_version,created_at,expires_at,server_received_at FROM messages
WHERE recipient_id=$1 AND status='SENT_SERVER' AND ($2::timestamptz IS NULL OR (server_received_at,id)>($2,$3::uuid)) AND (expires_at IS NULL OR expires_at>NOW())
ORDER BY server_received_at,id LIMIT $4`, user, cursorTime, cursorIDValue, limit)
	if err != nil {
		return nil, time.Time{}, "", err
	}
	defer rows.Close()
	items := []Message{}
	var next time.Time
	var nextID string
	for rows.Next() {
		var m Message
		var ciphertext []byte
		if err = rows.Scan(&m.ID, &m.SenderID, &m.RecipientID, &ciphertext, &m.CryptoVersion, &m.CreatedAt, &m.ExpiresAt, &m.ServerReceivedAt); err != nil {
			return nil, time.Time{}, "", err
		}
		m.Ciphertext = base64.RawURLEncoding.EncodeToString(ciphertext)
		items = append(items, m)
		next = m.ServerReceivedAt
		nextID = m.ID
	}
	return items, next, nextID, rows.Err()
}
func (s *Store) UpdateStatus(ctx context.Context, user, id, status string) (bool, error) {
	var updated string
	err := s.db.QueryRowContext(ctx, `UPDATE messages SET status=$3, delivered_at=CASE WHEN $3 IN ('DELIVERED','READ') THEN COALESCE(delivered_at,NOW()) ELSE delivered_at END, read_at=CASE WHEN $3='READ' THEN COALESCE(read_at,NOW()) ELSE read_at END
WHERE id=$1 AND recipient_id=$2 AND (($3='DELIVERED' AND status='SENT_SERVER') OR ($3='READ' AND status IN ('SENT_SERVER','DELIVERED')) OR status=$3) RETURNING id::text`, id, user, status).Scan(&updated)
	if errors.Is(err, sql.ErrNoRows) {
		return false, nil
	}
	return err == nil, err
}
