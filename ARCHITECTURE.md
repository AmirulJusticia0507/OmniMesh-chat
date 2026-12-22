
Kunci agar aplikasi ini tidak *stuck* saat transisi dari online ke offline adalah **Unified Transport Layer** di Flutter. UI chat tidak perlu tahu apakah pesan sedang dikirim lewat internet atau Bluetooth.

#### A. Alur Dual-Transport (Online vs Offline)

1. **Pengecekan Jaringan (Connection Manager):**
   * **Jika ada internet (Wi-Fi/Seluler):** Transport layer mengaktifkan **WebSocket Client** ke server Golang.
   * **Jika internet mati:** Transport layer otomatis beralih ke **Local Mesh Driver** (Nearby Connections / BLE + Wi-Fi Direct).
2. **Mekanisme Pesan Offline (Store-and-Forward & Gossip Protocol):**
   * Setiap pesan diberi **UUID v7** (unik secara global dan berurutan berdasarkan waktu) +  **TTL (Time-to-Live / Hop Count)** , misalnya maksimal 5 lompatan ( *hops* ).
   * HP A mengirim pesan ke HP C (di luar jangkauan), tapi HP B berada di tengah. HP A memancarkan paket terenkripsi ke HP B -> HP B menyimpannya sementara di antrean *relay* -> saat HP B bertemu HP C (atau mendapat internet), paket diteruskan ke tujuan.
   * HP B tidak bisa membaca isi pesan karena terenkripsi dengan *public key* milik HP C.

#### B. Skema Identitas Tanpa Ribet (Nama & Nomor HP)

* Saat pertama kali buka aplikasi, user hanya input **Nama** dan  **Nomor Telepon** .
* Aplikasi langsung men-generate pasangan kunci kriptografi di perangkat ( **Public Key & Private Key** ).
* `user_id` bisa menggunakan hash dari nomor telepon (contoh: `SHA-256(phone_normalized)`). Saat sedang  *pure offline* , dua orang bisa langsung bertukar kontak lewat **scan QR Code** atau deteksi radar Bluetooth lokal.

#### C. Strategi Resolusi Konflik (Sync saat Kembali Online)

* **Idempotency:** Server Golang menggunakan `message_id` (UUID v7) sebagai  *primary key* . Jika pesan yang sama masuk dua kali (misal lewat estafet HP B dan HP C), server otomatis mengabaikan duplikatnya (`ON CONFLICT DO NOTHING`).
* **Status Pesan:**
  * `QUEUED_LOCAL` (jam) : Tersimpan di HP, belum terkirim ke mana-mana.
  * `RELAYED_MESH` (centang 1 putus-putus) : Sudah berhasil dilempar ke peer offline terdekat.
  * `SENT_SERVER` (centang 1) : Sudah diterima server Golang.
  * `DELIVERED` (centang 2) : Sudah sampai di HP penerima.
  * `READ` (centang 2 biru) : Sudah dibaca penerima.
