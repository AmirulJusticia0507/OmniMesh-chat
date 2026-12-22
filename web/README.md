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
- Tambah/hapus kontak berdasarkan Account ID (UUID), daftar kontak dengan preview dan badge belum dibaca.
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

`NEXT_PUBLIC_API_URL` dibaca saat build/dev untuk browser. Tambahkan origin web (persis, tanpa wildcard) ke `ALLOWED_ORIGINS` backend, termasuk origin Vercel jika di-deploy. Service worker hanya didaftarkan pada build produksi (`npm run build && npm run start`), bukan saat `npm run dev`.

## Script

| Perintah | Kegunaan |
| --- | --- |
| `npm run dev` | Development server Next.js |
| `npm run build` | Build produksi |
| `npm run start` | Menjalankan build produksi (SW aktif) |
| `npm run typecheck` | Pemeriksaan TypeScript (`tsc --noEmit`) |

## Deploy

Deploy sebagai proyek Vercel terpisah dari build Flutter lama (jangan timpa proyek `omnimesh-chat` tanpa keputusan):

```powershell
cd web
vercel link --yes --project omnimesh-chat-pwa
vercel env add NEXT_PUBLIC_API_URL production   # isi URL HTTPS backend publik
vercel deploy --prod
```

Backend Go harus memakai HTTPS/WSS publik dan origin Vercel PWA ditambahkan ke `ALLOWED_ORIGINS`. Tanpa backend publik, build Vercel hanya bisa memakai `http://localhost:18080` dan registrasi dari perangkat lain akan gagal.

## Struktur

- `app/` — layout, halaman utama, halaman `/offline`, `globals.css`.
- `components/` — `omni-mesh-app.tsx` (shell), `onboarding.tsx`, `sidebar.tsx`, `chat-pane.tsx`, `settings-modal.tsx`, `pwa-manager.tsx`, `toast.tsx`, `copy-button.tsx`.
- `lib/` — `api.ts` (HTTP client), `mesh-store.ts` (state + IndexedDB + outbox + WebSocket), `crypto.ts` (identitas prototipe + encode payload), `db.ts`, `format.ts`, `types.ts`.
- `public/` — `manifest.webmanifest`, `sw.js`, ikon PNG (192/512/maskable/apple-touch).
