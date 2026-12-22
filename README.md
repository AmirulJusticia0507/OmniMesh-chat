
# OmniMesh Chat (Hybrid Offline-Online Messenger)

Aplikasi chat lintas platform berbasis **Flutter** dan **Golang** yang mengutamakan kesederhanaan identitas (hanya **Nama** dan **Nomor Telepon**) serta ketahanan koneksi melalui arsitektur **Offline-First & Local Mesh**.

## Fitur Utama

- **Zero-Friction Identity:** Daftar cukup menggunakan Nama & Nomor Telepon (verifikasi opsional saat online, *self-claimed* via QR/Bluetooth saat offline).
- **Online Mode (Internet):** Real-time chat via WebSocket ke backend Golang dengan penyimpanan PostgreSQL.
- **Offline Mode (No Internet):** Komunikasi langsung antar perangkat dalam radius ~10–100 meter menggunakan **Bluetooth Low Energy (BLE)** dan **Wi-Fi Direct / LAN** dengan sistem *mesh hopping* (estafet pesan antar HP).
- **Store-and-Forward Sync:** Pesan yang dikirim saat offline masuk ke antrean lokal (SQLite/Drift). Saat salah satu node terhubung kembali ke internet, pesan otomatis tersinkronisasi ke server tujuan.
- **End-to-End Encryption (E2EE):** Pesan dienkripsi di perangkat pengirim (X25519 + AES-256-GCM) sehingga HP perantara di jaringan *mesh* maupun server tidak bisa membaca isi pesan.

## Tech Stack

- **Mobile Client:** Flutter (Dart), Drift/SQLite (Local DB), `flutter_blue_plus` / `nearby_connections` (P2P/Mesh).
- **Backend Server:** Golang (Fiber/Chi + Gorilla WebSocket), PostgreSQL 17/18, Redis (Pub/Sub).
