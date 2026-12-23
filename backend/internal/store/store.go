package store

import (
	"context"
	"database/sql"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"strconv"
	"strings"
	"time"
)

type Store struct{ db *sql.DB }

func New(db *sql.DB) *Store { return &Store{db: db} }

func Migrate(ctx context.Context, db *sql.DB) error {
	_, err := db.ExecContext(ctx, `CREATE TABLE IF NOT EXISTS users (
 id UUID PRIMARY KEY, display_name VARCHAR(100) NOT NULL, phone_number_e164 VARCHAR(20) UNIQUE, pending_phone_e164 VARCHAR(20),
 phone_verified_at TIMESTAMPTZ, public_key_bundle JSONB NOT NULL, created_at TIMESTAMPTZ NOT NULL DEFAULT NOW());
CREATE TABLE IF NOT EXISTS messages (
 id UUID PRIMARY KEY, sender_id UUID NOT NULL REFERENCES users(id), recipient_id UUID NOT NULL REFERENCES users(id),
 ciphertext BYTEA NOT NULL, crypto_version SMALLINT NOT NULL, status VARCHAR(20) NOT NULL DEFAULT 'SENT_SERVER',
 created_at TIMESTAMPTZ NOT NULL, expires_at TIMESTAMPTZ, server_received_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
 delivered_at TIMESTAMPTZ, read_at TIMESTAMPTZ,
 CONSTRAINT messages_status_check CHECK (status IN ('SENT_SERVER','DELIVERED','READ')));
CREATE INDEX IF NOT EXISTS idx_messages_pending ON messages(recipient_id, server_received_at, id) WHERE status='SENT_SERVER';
CREATE TABLE IF NOT EXISTS rate_limits (rate_key VARCHAR(256) PRIMARY KEY, window_start TIMESTAMPTZ NOT NULL, request_count INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS one_time_prekeys (
 user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 key_id BIGINT NOT NULL CHECK (key_id BETWEEN 0 AND 4294967295),
 public_key BYTEA NOT NULL,
 created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
 PRIMARY KEY(user_id,key_id));
ALTER TABLE users ADD COLUMN IF NOT EXISTS pending_phone_e164 VARCHAR(20);
UPDATE users SET pending_phone_e164=phone_number_e164,phone_number_e164=NULL WHERE phone_verified_at IS NULL AND phone_number_e164 IS NOT NULL;`)
	return err
}

func (s *Store) AllowRequest(ctx context.Context, key string, limit, windowSeconds int) (bool, error) {
	var allowed bool
	err := s.db.QueryRowContext(ctx, `INSERT INTO rate_limits(rate_key,window_start,request_count) VALUES($1,NOW(),1)
ON CONFLICT(rate_key) DO UPDATE SET
 window_start=CASE WHEN rate_limits.window_start<=NOW()-($3 * INTERVAL '1 second') THEN NOW() ELSE rate_limits.window_start END,
 request_count=CASE WHEN rate_limits.window_start<=NOW()-($3 * INTERVAL '1 second') THEN 1 ELSE rate_limits.request_count+1 END
RETURNING request_count<=$2`, key, limit, windowSeconds).Scan(&allowed)
	return allowed, err
}

func (s *Store) PurgeExpired(ctx context.Context) error {
	_, err := s.db.ExecContext(ctx, `DELETE FROM messages WHERE (expires_at IS NOT NULL AND expires_at<=NOW()) OR (expires_at IS NULL AND server_received_at<NOW()-INTERVAL '30 days'); DELETE FROM rate_limits WHERE window_start<NOW()-INTERVAL '1 day'`)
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
	return s.CreateUserWithPreKeys(ctx, display, phone, key, nil)
}

func (s *Store) CreateUserWithPreKeys(ctx context.Context, display, phone string, key json.RawMessage, keys []OneTimePreKey) (User, error) {
	tx, err := s.db.BeginTx(ctx, nil)
	if err != nil {
		return User{}, err
	}
	defer tx.Rollback()
	var u User
	err = tx.QueryRowContext(ctx, `INSERT INTO users(id,display_name,pending_phone_e164,public_key_bundle) VALUES(gen_random_uuid(),$1,NULLIF($2,''),$3) RETURNING id::text,display_name,COALESCE(phone_number_e164,''),phone_verified_at IS NOT NULL,public_key_bundle,created_at`, display, phone, key).Scan(&u.ID, &u.DisplayName, &u.Phone, &u.Verified, &u.PublicKey, &u.CreatedAt)
	if err != nil {
		return User{}, err
	}
	for _, prekey := range keys {
		if _, err := tx.ExecContext(ctx, `INSERT INTO one_time_prekeys(user_id,key_id,public_key) VALUES($1,$2,$3)`, u.ID, prekey.ID, prekey.PublicKey); err != nil {
			return User{}, err
		}
	}
	if err := tx.Commit(); err != nil {
		return User{}, err
	}
	return u, nil
}
func (s *Store) UserExists(ctx context.Context, id string) (bool, error) {
	var ok bool
	err := s.db.QueryRowContext(ctx, "SELECT EXISTS(SELECT 1 FROM users WHERE id=$1)", id).Scan(&ok)
	return ok, err
}

type OneTimePreKey struct {
	ID        uint32
	PublicKey []byte
}

var ErrPreKeyConflict = errors.New("one-time pre-key id was reused with different public key")

// PublishPreKeys replaces the account's public Signal bundle and adds any new
// one-time keys. Existing unconsumed keys remain available to avoid invalidating
// a bundle already fetched by a sender.
func (s *Store) PublishPreKeys(ctx context.Context, userID string, bundle json.RawMessage, keys []OneTimePreKey) error {
	tx, err := s.db.BeginTx(ctx, nil)
	if err != nil {
		return err
	}
	defer tx.Rollback()
	result, err := tx.ExecContext(ctx, `UPDATE users SET public_key_bundle=$2 WHERE id=$1`, userID, bundle)
	if err != nil {
		return err
	}
	updated, err := result.RowsAffected()
	if err != nil {
		return err
	}
	if updated != 1 {
		return sql.ErrNoRows
	}
	for _, key := range keys {
		result, err := tx.ExecContext(ctx, `INSERT INTO one_time_prekeys(user_id,key_id,public_key) VALUES($1,$2,$3) ON CONFLICT(user_id,key_id) DO UPDATE SET public_key=EXCLUDED.public_key WHERE one_time_prekeys.public_key=EXCLUDED.public_key`, userID, key.ID, key.PublicKey)
		if err != nil {
			return err
		}
		if affected, err := result.RowsAffected(); err != nil {
			return err
		} else if affected == 0 {
			return ErrPreKeyConflict
		}
	}
	return tx.Commit()
}

// TakePreKeyBundle atomically reserves at most one one-time pre-key. The
// signed and Kyber keys remain in the public bundle; one-time keys are removed
// from the server inventory after being handed to an authenticated requester.
func (s *Store) TakePreKeyBundle(ctx context.Context, userID string) (json.RawMessage, *OneTimePreKey, error) {
	tx, err := s.db.BeginTx(ctx, nil)
	if err != nil {
		return nil, nil, err
	}
	defer tx.Rollback()
	var bundle json.RawMessage
	if err := tx.QueryRowContext(ctx, `SELECT public_key_bundle FROM users WHERE id=$1`, userID).Scan(&bundle); err != nil {
		return nil, nil, err
	}
	var key OneTimePreKey
	err = tx.QueryRowContext(ctx, `SELECT key_id,public_key FROM one_time_prekeys WHERE user_id=$1 ORDER BY key_id LIMIT 1 FOR UPDATE SKIP LOCKED`, userID).Scan(&key.ID, &key.PublicKey)
	if errors.Is(err, sql.ErrNoRows) {
		if err := tx.Commit(); err != nil {
			return nil, nil, err
		}
		return bundle, nil, nil
	}
	if err != nil {
		return nil, nil, err
	}
	if _, err := tx.ExecContext(ctx, `DELETE FROM one_time_prekeys WHERE user_id=$1 AND key_id=$2`, userID, key.ID); err != nil {
		return nil, nil, err
	}
	if err := tx.Commit(); err != nil {
		return nil, nil, err
	}
	return bundle, &key, nil
}

type ContactMatch struct {
	ID          string `json:"user_id"`
	DisplayName string `json:"display_name"`
	Phone       string `json:"phone_number"`
}

// LookupVerifiedPhones returns only accounts whose phone number has completed
// OTP verification. Pending or unverified numbers stay undiscoverable.
func (s *Store) LookupVerifiedPhones(ctx context.Context, phones []string, excludeID string) ([]ContactMatch, error) {
	matches := []ContactMatch{}
	if len(phones) == 0 {
		return matches, nil
	}
	args := make([]any, 0, len(phones)+1)
	placeholders := make([]string, 0, len(phones))
	for i, phone := range phones {
		args = append(args, phone)
		placeholders = append(placeholders, "$"+strconv.Itoa(i+1))
	}
	args = append(args, excludeID)
	query := fmt.Sprintf(`SELECT id::text, display_name, phone_number_e164 FROM users
WHERE phone_verified_at IS NOT NULL AND phone_number_e164 IN (%s) AND id <> $%d
ORDER BY display_name, id`, strings.Join(placeholders, ","), len(phones)+1)
	rows, err := s.db.QueryContext(ctx, query, args...)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	for rows.Next() {
		var m ContactMatch
		if err := rows.Scan(&m.ID, &m.DisplayName, &m.Phone); err != nil {
			return nil, err
		}
		matches = append(matches, m)
	}
	return matches, rows.Err()
}

func (s *Store) VerifyPhone(ctx context.Context, userID, phone string) error {
	result, err := s.db.ExecContext(ctx, `UPDATE users SET phone_number_e164=pending_phone_e164,pending_phone_e164=NULL,phone_verified_at=NOW() WHERE id=$1 AND pending_phone_e164=$2`, userID, phone)
	if err != nil {
		return err
	}
	n, err := result.RowsAffected()
	if err != nil {
		return err
	}
	if n != 1 {
		return sql.ErrNoRows
	}
	return nil
}

func (s *Store) DeleteUser(ctx context.Context, userID string) error {
	tx, err := s.db.BeginTx(ctx, nil)
	if err != nil {
		return err
	}
	defer tx.Rollback()
	if _, err = tx.ExecContext(ctx, `DELETE FROM messages WHERE sender_id=$1 OR recipient_id=$1`, userID); err != nil {
		return err
	}
	if _, err = tx.ExecContext(ctx, `DELETE FROM users WHERE id=$1`, userID); err != nil {
		return err
	}
	return tx.Commit()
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
func (s *Store) UpdateStatus(ctx context.Context, user, id, status string) (string, bool, error) {
	var updated, sender string
	err := s.db.QueryRowContext(ctx, `UPDATE messages SET status=$3, delivered_at=CASE WHEN $3 IN ('DELIVERED','READ') THEN COALESCE(delivered_at,NOW()) ELSE delivered_at END, read_at=CASE WHEN $3='READ' THEN COALESCE(read_at,NOW()) ELSE read_at END
WHERE id=$1 AND recipient_id=$2 AND (($3='DELIVERED' AND status='SENT_SERVER') OR ($3='READ' AND status IN ('SENT_SERVER','DELIVERED')) OR status=$3) RETURNING id::text, sender_id::text`, id, user, status).Scan(&updated, &sender)
	if errors.Is(err, sql.ErrNoRows) {
		return "", false, nil
	}
	return sender, err == nil, err
}
