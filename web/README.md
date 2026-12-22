# OmniMesh Chat — Web PWA (Next.js)

Client web PWA untuk OmniMesh Chat. Dibangun dengan Next.js App Router, React, TypeScript, dan IndexedDB (`idb`), terhubung ke backend Go di `backend/`.

## Status keamanan (penting)

Ini adalah **prototipe web**, bukan client produksi:

- Identitas perangkat memakai WebCrypto ECDH P-256 (`protocol: "webcrypto-p256-prototype"`) hanya untuk menghasilkan pasangan kunci dan sidik jari akun. Ini **bukan** Signal Protocol dan belum ada pertukaran pre-key/sesi.
- Isi pesan dikirim sebagai payload JSON `{ v: 1, kind: "text", body }` yang di-encode base64url ke field `ciphertext`. **Pesan tidak dienkripsi end-to-end** dan bisa dibaca server. Jangan kirim data sensitif.
- Belum ada alur login ulang: profil dan token tersimpan di IndexedDB perangkat. Menghapus data situs atau memakai perangkat/browser lain akan menghilangkan akses ke akun prototipe tersebut.
- Nearby/BLE mesh hanya ada di client Flutter native; web hanya memakai transport online (HTTP + WebSocket) dengan antrean lokal saat offline.

## Fitur

- Onboarding/registrasi profil (nama tampilan + nomor E.164 opsional) dengan kunci identitas WebCrypto dan sidik jari yang bisa disalin.
- Penyimpanan lokal IndexedDB: profil, vault kunci, kontak, pesan, antrean keluar (`QUEUED_LOCAL`).
- Tambah/hapus kontak berdasarkan Account ID (UUID) atau nomor telepon terverifikasi, tombol **Ambil dari kontak HP** (Contact Picker API; Chrome Android + HTTPS), daftar kontak dengan preview dan badge belum dibaca.
  - Contact Picker API (`navigator.contacts.select(['name', 'tel'])`) tidak didukung di iOS Safari, Firefox, atau desktop. Kontak HP hanya memberi nama + nomor, bukan Account ID, jadi PWA mengirim nomor ke `POST /api/v1/contacts/lookup`; hanya akun yang nomornya sudah diverifikasi OTP yang bisa ditemukan. Nomor lokal `08xx` dinormalisasi ke `+62`.
- Chat real-time lewat WebSocket (`omnimchat.auth.<JWT>` + `omnimchat.v1`), fallback sinkronisasi `sync-batch` + `pending`, status pesan (`QUEUED_LOCAL` → `SENT_SERVER` → `DELIVERED` → `READ`), retry pesan yang ditolak, dan ACK baca.
- Indikator online/offline, reconnect otomatis dengan backoff, sinkronisasi saat tab kembali aktif.
- Pengaturan: Account ID, sidik jari kunci, verifikasi nomor (OTP, butuh provider Twilio di backend), sinkronisasi manual, hapus data lokal, dan hapus akun di server.
- PWA: `manifest.webmanifest`, service worker (`public/sw.js`) yang hanya meng-cache app shell/aset statis same-origin, tombol install (`beforeinstallprompt`), prompt update service worker, dan halaman fallback `/offline`.

## Menjalankan lokal

Prasyarat: Node.js 20+ dan backend Go + PostgreSQL berjalan (lihat README utama).

```powershell
cd backend
# contoh: PostgreSQL di port 55433, backend di 18080
$env:DATABASE_URL='postgres://omnimchat:local-dev-only-change-me@127.0.0.1:55433/omnimchat?sslmode=disable'
$env:JWT_SECRET='local-dev-secret-0123456789abcdefghijklmnopqrstuvwxyz'
$env:ALLOWED_ORIGINS='http://localhost:3000,http://127.0.0.1:3000'
$env:LISTEN_ADDR='0.0.0.0:18080'
go run ./cmd/server
```

Lalu di terminal lain:

```powershell
cd web
Copy-Item .env.example .env.local   # default: NEXT_PUBLIC_API_URL=http://localhost:18080
npm install
npm run dev                          # http://localhost:3000
```

`NEXT_PUBLIC_API_URL` dibaca saat build/dev sebagai default URL backend. URL backend juga dapat diubah langsung dari form onboarding dan disimpan di `localStorage` browser (`omnimesh.apiBaseUrl`), sehingga deployment Vercel bisa diarahkan ke backend publik tanpa build ulang. Tambahkan origin web (persis, tanpa wildcard) ke `ALLOWED_ORIGINS` backend, termasuk `https://omnimesh-chat.vercel.app` jika di-deploy ke Vercel. Service worker hanya didaftarkan pada build produksi (`npm run build && npm run start`), bukan saat `npm run dev`.

## Script

| Perintah | Kegunaan |
| --- | --- |
| `npm run dev` | Development server Next.js |
| `npm run build` | Build produksi |
| `npm run start` | Menjalankan build produksi (SW aktif) |
| `npm run typecheck` | Pemeriksaan TypeScript (`tsc --noEmit`) |

## Deploy

PWA ini di-deploy ke proyek Vercel `omnimesh-chat` di <https://omnimesh-chat.vercel.app> (menggantikan deployment Flutter web statis di proyek yang sama). Framework preset proyek harus Next.js dengan root directory `web` bila deploy dari root repo; dari folder `web/` cukup jalankan:

```powershell
cd web
vercel deploy --prod --yes --project omnimesh-chat --scope amirulputra0507-9703s-projects
```

Backend Go harus memakai HTTPS/WSS publik dan origin Vercel PWA ditambahkan ke `ALLOWED_ORIGINS`. Tanpa backend publik, pengguna tetap bisa mengisi URL backend (misalnya `http://localhost:18080` untuk backend di komputer yang sama) di form onboarding. Jika URL backend diisi lewat form, origin `https://omnimesh-chat.vercel.app` tetap harus ada di `ALLOWED_ORIGINS` backend tersebut.

## Struktur

- `app/` — layout, halaman utama, halaman `/offline`, `globals.css`.
- `components/` — `omni-mesh-app.tsx` (shell), `onboarding.tsx`, `sidebar.tsx`, `chat-pane.tsx`, `settings-modal.tsx`, `pwa-manager.tsx`, `toast.tsx`, `copy-button.tsx`.
- `lib/` — `api.ts` (HTTP client), `mesh-store.ts` (state + IndexedDB + outbox + WebSocket), `crypto.ts` (identitas prototipe + encode payload), `db.ts`, `format.ts`, `types.ts`.
- `public/` — `manifest.webmanifest`, `sw.js`, ikon PNG (192/512/maskable/apple-touch).
