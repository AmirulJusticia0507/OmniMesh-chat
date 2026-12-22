
#### A. Database Lokal di Flutter (SQLite via Drift)

**SQL**

```sql
-- Menyimpan profil sendiri & kontak yang dikenal
CREATE TABLE contacts (
    id TEXT PRIMARY KEY,            -- SHA-256 dari nomor telepon
    phone_number TEXT UNIQUE NOT NULL,
    display_name TEXT NOT NULL,
    public_key TEXT NOT NULL,       -- Untuk enkripsi E2EE
    last_seen_at INTEGER,
    is_verified INTEGER DEFAULT 0
);

-- Menyimpan semua pesan (milik sendiri)
CREATE TABLE messages (
    id TEXT PRIMARY KEY,            -- UUID v7
    sender_id TEXT NOT NULL,
    receiver_id TEXT NOT NULL,
    ciphertext TEXT NOT NULL,       -- Isi pesan terenkripsi
    transport_type TEXT,            -- 'ONLINE' | 'MESH_BLE' | 'WIFI_DIRECT'
    sync_status TEXT NOT NULL,      -- 'QUEUED' | 'RELAYED' | 'SENT' | 'DELIVERED' | 'READ'
    created_at INTEGER NOT NULL     -- Unix timestamp (ms)
);

-- Antrean pesan milik ORANG LAIN yang sedang numpang lewat (Mesh Relay)
CREATE TABLE mesh_relay_queue (
    packet_id TEXT PRIMARY KEY,     -- UUID v7 pesan
    target_id TEXT NOT NULL,        -- ID tujuan
    encrypted_payload TEXT NOT NULL,
    ttl INTEGER NOT NULL DEFAULT 5, -- Sisa lompatan
    expires_at INTEGER NOT NULL     -- Hapus otomatis setelah 24-48 jam
);
```

#### B. Database Server di Golang (PostgreSQL)

**SQL**

```sql
CREATE TABLE users (
    id VARCHAR(64) PRIMARY KEY,     -- SHA-256(phone_number)
    phone_number VARCHAR(20) UNIQUE NOT NULL,
    display_name VARCHAR(100) NOT NULL,
    public_key TEXT NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE messages (
    id UUID PRIMARY KEY,            -- UUID v7 dari client
    sender_id VARCHAR(64) REFERENCES users(id),
    receiver_id VARCHAR(64) REFERENCES users(id),
    ciphertext TEXT NOT NULL,
    status VARCHAR(20) DEFAULT 'SENT',
    created_at TIMESTAMPTZ NOT NULL,
    server_received_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_messages_receiver_status ON messages(receiver_id, status);
```
