# OmniMesh Chat

OmniMesh Chat adalah rancangan messenger Flutter dan Go yang mendukung komunikasi online serta pengiriman pesan offline melalui koneksi lokal antarperangkat. Prinsip utama produk adalah **offline-first**, antrean pesan yang tahan gangguan, dan enkripsi isi pesan di perangkat.

> Status: tahap spesifikasi. Belum ada implementasi aplikasi atau backend.

## Fitur yang direncanakan

- Profil dengan nama tampilan dan nomor telepon. Nomor telepon hanya dianggap terverifikasi setelah proses verifikasi berhasil.
- Chat online melalui WebSocket dan backend Go.
- Penyimpanan lokal SQLite/Drift dan sinkronisasi ulang yang idempoten.
- Pengiriman lokal melalui teknologi yang didukung perangkat. Dukungan mesh lintas platform masih perlu validasi teknis.
- Enkripsi pesan di perangkat. Rancangan protokol kriptografi harus ditinjau sebelum dianggap siap produksi.

## Komponen

- **Client:** Flutter, Dart, SQLite/Drift, penyimpanan kunci yang terlindungi platform.
- **Backend:** Go, PostgreSQL, WebSocket. Redis dapat ditambahkan jika dibutuhkan untuk beberapa instance backend.
- **Transport:** HTTPS/WebSocket untuk online; adaptor transport lokal untuk koneksi peer.

## Prinsip identitas dan keamanan

- `user_id` adalah ID acak yang dibuat server, bukan hash nomor telepon.
- Nomor telepon disimpan terpisah untuk verifikasi dan penemuan kontak. Akses serta retensi datanya harus dibatasi.
- Kontak offline ditambahkan dengan pertukaran QR yang memuat ID dan fingerprint kunci publik; pengguna harus dapat memverifikasi fingerprint melalui kanal lain.
- Klaim nomor tanpa OTP atau metode verifikasi setara tidak membuktikan kepemilikan nomor.
- Gunakan protokol E2EE yang ditinjau ahli. X25519 dan AES-GCM saja belum mendefinisikan protokol yang aman. Jangan membuat konstruksi kriptografi sendiri.

## Dokumen

- [Arsitektur](ARCHITECTURE.md)
- [Spesifikasi API](API_SPEC.md)
- [Skema tabel](TABLES.md)
- [Rencana kerja](TODO.md)
- [Aturan kerja agent](AGENTS.md)

## Backend awal

Implementasi fondasi Go ada di `backend/`. Jalankan PostgreSQL lokal dengan `docker compose -f backend/docker-compose.yml up -d`, lalu dari `backend/` set `DATABASE_URL` dan `JWT_SECRET` (minimal 32 karakter) dan jalankan `go run ./cmd/server`. Service menyediakan `/healthz`, registrasi awal, WebSocket, sync batch, pending cursor, dan ACK status. Verifikasi OTP belum aktif sampai provider dikonfigurasi; nomor telepon belum dianggap verified.

## Catatan platform

Jangkauan dan kemampuan koneksi lokal bervariasi menurut perangkat, OS, izin, dan kondisi lingkungan. Klaim jangkauan atau dukungan lintas platform harus didasarkan pada pengujian perangkat nyata. iOS dan Android memiliki batasan berbeda untuk operasi background dan koneksi peer.
