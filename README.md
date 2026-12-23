# OmniMesh Chat

OmniMesh Chat adalah proyek awal messenger Flutter dan Go untuk komunikasi online serta pengiriman pesan offline melalui koneksi lokal antarperangkat. Prinsip produk adalah **offline-first**, antrean pesan yang tahan gangguan, dan enkripsi isi pesan di perangkat.

> Status: klien Flutter native sekarang memiliki alur sesi Signal Protocol PQXDH/Double Ratchet, penyimpanan sesi melalui secure storage, verifikasi fingerprint manual, serta chat terenkripsi untuk account ID. Web PWA tetap prototipe tanpa E2EE. Fitur native belum siap produksi: belum ada review keamanan independen dan uji antarperangkat menyeluruh.

## Fitur yang direncanakan

- Profil dengan nama tampilan dan nomor telepon. Nomor telepon hanya dianggap terverifikasi setelah proses verifikasi berhasil.
- Chat online melalui WebSocket dan backend Go.
- Penyimpanan lokal SQLite/Drift dan sinkronisasi ulang yang idempoten.
- Pengiriman lokal melalui teknologi yang didukung perangkat. Dukungan mesh lintas platform masih perlu validasi teknis.
- Enkripsi pesan di perangkat memakai libsignal pada klien Flutter native; kesiapan produksi menunggu review independen.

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
- [Keputusan keamanan](SECURITY_DECISIONS.md)
- [Checklist review keamanan](SECURITY_REVIEW.md)

## Backend awal

Backend awal ada di `backend/`. Salin `backend/.env.example` ke `backend/.env`, ubah secret development bila perlu, lalu jalankan `docker compose --env-file backend/.env -f backend/docker-compose.yml up --build -d`. Compose menjalankan PostgreSQL dan backend Go; API lokal tersedia di `http://localhost:18081`. Browser harus memakai `ALLOWED_ORIGINS` untuk host web yang persis. SMS OTP membutuhkan `TWILIO_ACCOUNT_SID`, `TWILIO_AUTH_TOKEN`, dan `TWILIO_VERIFY_SERVICE_SID`. Target Flutter Android/iOS/web ada di `client/`; URL backend ditentukan saat build dengan `--dart-define=OMNIMESH_API_URL=https://host`.

`10.0.2.2:8080` adalah alamat backend lokal dari Android Emulator saja. Untuk Android Emulator pakai default ini dan pastikan server lokal hidup di komputer pada port 8080. Untuk HP fisik, pakai alamat LAN komputer (contoh `http://192.168.1.20:8080`) dan buka akses firewall. Untuk web/Vercel, pakai URL HTTPS backend publik. Build Vercel yang ada masih memakai default lokal, jadi registrasi dari sana gagal sampai build dibuat ulang memakai URL backend yang bisa dijangkau publik. Menambah `.env` tidak mengubah URL yang sudah tertanam di build Flutter.

## Web PWA (Next.js) di Vercel

PWA Next.js dari `web/` di-deploy ke Vercel di <https://omnimesh-chat.vercel.app> (proyek Vercel `omnimesh-chat`, menggantikan deployment web Flutter statis). Vercel hanya menghosting frontend Next.js; backend Go + PostgreSQL + WebSocket tetap harus di-hosting terpisah dengan HTTPS/WSS publik.

Build produksi memakai `NEXT_PUBLIC_API_URL` sebagai default URL backend, tetapi URL backend juga bisa diisi/diubah langsung di form onboarding (disimpan di `localStorage` browser) sehingga deployment Vercel dapat diarahkan ke backend publik tanpa build ulang. Tambahkan `https://omnimesh-chat.vercel.app` ke `ALLOWED_ORIGINS` backend agar HTTP dan WebSocket dari browser diizinkan.

```powershell
cd web
vercel deploy --prod --yes --project omnimesh-chat --scope amirulputra0507-9703s-projects
```

## Web PWA (Next.js)

Client web PWA lengkap ada di `web/` (Next.js App Router + TypeScript + IndexedDB). Fitur: onboarding/registrasi prototipe, kontak (termasuk ambil dari kontak HP lewat Contact Picker API di Chrome Android + HTTPS dan pencarian nomor terverifikasi), chat real-time via WebSocket, antrean offline + sinkronisasi, ACK status/baca, verifikasi nomor, pengaturan, hapus akun, serta manifest + service worker untuk install/offline shell. **Prototipe ini belum E2EE** — isi pesan dikirim sebagai payload base64url yang bisa dibaca server, dan belum ada alur login ulang.

```powershell
cd web
Copy-Item .env.example .env.local   # NEXT_PUBLIC_API_URL, default http://localhost:18081
npm install
npm run dev                          # http://localhost:3000
```

Tambahkan `http://localhost:3000` (atau origin deploy) ke `ALLOWED_ORIGINS` backend. Detail, catatan keamanan, dan langkah deploy Vercel ada di [`web/README.md`](web/README.md).

## Catatan platform

Jangkauan dan kemampuan koneksi lokal bervariasi menurut perangkat, OS, izin, dan kondisi lingkungan. Klaim jangkauan atau dukungan lintas platform harus didasarkan pada pengujian perangkat nyata. iOS dan Android memiliki batasan berbeda untuk operasi background dan koneksi peer.
