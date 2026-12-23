# Skema Data (Draft)

Skema berikut konseptual; tipe dan migrasi final mengikuti implementasi. UUID dibuat acak/UUIDv7 jika tersedia. ID akun tidak diturunkan dari nomor telepon.

## Database lokal (SQLite/Drift)

```sql
CREATE TABLE profile (
    user_id TEXT PRIMARY KEY,
    display_name TEXT NOT NULL,
    phone_number TEXT,
    phone_verified INTEGER NOT NULL DEFAULT 0,
    created_at INTEGER NOT NULL
);

CREATE TABLE contacts (
    user_id TEXT PRIMARY KEY,
    display_name TEXT NOT NULL,
    phone_number TEXT,
    public_key_bundle TEXT NOT NULL,
    key_fingerprint TEXT NOT NULL,
    trust_state TEXT NOT NULL DEFAULT 'UNVERIFIED',
    last_seen_at INTEGER
);

CREATE TABLE messages (
    id TEXT PRIMARY KEY,
    sender_id TEXT NOT NULL,
    recipient_id TEXT NOT NULL,
    ciphertext BLOB NOT NULL,
    crypto_version INTEGER NOT NULL,
    transport_type TEXT,
    delivery_status TEXT NOT NULL,
    created_at INTEGER NOT NULL,
    expires_at INTEGER,
    server_received_at INTEGER,
    delivered_at INTEGER,
    read_at INTEGER,
    last_error_code TEXT
);

CREATE INDEX idx_messages_recipient_created
    ON messages(recipient_id, created_at);

CREATE TABLE mesh_relay_queue (
    packet_id TEXT PRIMARY KEY,
    target_id TEXT NOT NULL,
    encrypted_payload BLOB NOT NULL,
    remaining_hops INTEGER NOT NULL CHECK (remaining_hops >= 0),
    expires_at INTEGER NOT NULL,
    stored_at INTEGER NOT NULL
);

CREATE INDEX idx_relay_expiry ON mesh_relay_queue(expires_at);

CREATE TABLE seen_packets (
    packet_id TEXT PRIMARY KEY,
    expires_at INTEGER NOT NULL,
    seen_at INTEGER NOT NULL
);
```

Kunci privat tidak disimpan di tabel SQLite biasa; gunakan penyimpanan kunci terlindungi platform. Terapkan enkripsi database lokal sesuai model ancaman dan kemampuan platform.

## PostgreSQL server

```sql
CREATE TABLE users (
    id UUID PRIMARY KEY,
    display_name VARCHAR(100) NOT NULL,
    phone_number_e164 VARCHAR(20) UNIQUE,
    pending_phone_e164 VARCHAR(20),
    phone_verified_at TIMESTAMPTZ,
    public_key_bundle JSONB NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE messages (
    id UUID PRIMARY KEY,
    sender_id UUID NOT NULL REFERENCES users(id),
    recipient_id UUID NOT NULL REFERENCES users(id),
    ciphertext BYTEA NOT NULL,
    crypto_version SMALLINT NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'SENT_SERVER',
    created_at TIMESTAMPTZ NOT NULL,
    expires_at TIMESTAMPTZ,
    server_received_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    delivered_at TIMESTAMPTZ,
    read_at TIMESTAMPTZ,
    CHECK (status IN ('SENT_SERVER', 'DELIVERED', 'READ'))
);

CREATE INDEX idx_messages_pending
    ON messages(recipient_id, server_received_at, id)
    WHERE status = 'SENT_SERVER';

CREATE TABLE rate_limits (
    rate_key VARCHAR(256) PRIMARY KEY,
    window_start TIMESTAMPTZ NOT NULL,
    request_count INTEGER NOT NULL
);

CREATE TABLE one_time_prekeys (
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    key_id BIGINT NOT NULL CHECK (key_id BETWEEN 0 AND 4294967295),
    public_key BYTEA NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (user_id, key_id)
);
```

Primary key `messages.id` memberi idempotensi. Pada konflik, server memastikan pengirim, penerima, versi, dan ciphertext cocok; pesan lama tidak ditimpa. Job server menghapus pesan setelah `expires_at` atau setelah 30 hari. Nomor telepon terverifikasi dan nomor pending disimpan di kolom terpisah; hanya nomor terverifikasi yang memiliki unique constraint.
