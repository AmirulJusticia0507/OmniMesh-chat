# API Specification (Draft)

Base path: `/api/v1`. Semua endpoint produksi menggunakan TLS. JSON memakai UTF-8. Timestamp adalah RFC 3339 UTC. HTTP token dikirim lewat `Authorization: Bearer <token>`; jangan taruh token di URL. WebSocket memakai subprotocol `omnimchat.auth.<JWT>` saat handshake dan server memilih subprotocol `omnimchat.v1` supaya browser juga dapat mengautentikasi tanpa query-string token.

## Identitas

Server menerbitkan `user_id` acak (UUID). Nomor telepon bukan ID akun. Registrasi dan verifikasi nomor adalah alur terpisah; API registrasi tidak boleh menganggap nomor terverifikasi tanpa bukti verifikasi.

## Registrasi profil

`POST /users`

Payload:

```json
{
  "display_name": "Budi",
  "phone_number": "+628123456789",
  "public_key_bundle": {"version": 1, "identity_key": "base64url..."}
}
```

Nomor telepon opsional sampai proses verifikasi dimulai. Respons `201` mengembalikan `user_id`, status verifikasi, dan token akses. Implementasi wajib membatasi laju percobaan serta tidak mengungkap apakah nomor tertentu terdaftar melalui respons yang berbeda.

Klien Flutter native mendaftarkan `public_key_bundle` Signal v1 yang berisi identity public key, signed pre-key, Kyber pre-key, dan hingga 100 one-time public pre-keys. Server menyimpan inventory one-time key terpisah dan menghapus key dari inventory saat dibagikan. Private key tidak boleh dikirim ke server. Bundle WebCrypto P-256 milik PWA tetap prototipe terpisah dan tidak dapat dipakai sebagai bundle Signal.

## Pre-key Signal

- `PUT /users/me/prekeys` (Bearer) menerbitkan bundle Signal publik yang sama dan menambahkan one-time pre-key baru untuk replenishment. ID key per perangkat harus unik dan tidak digunakan ulang.
- `GET /users/{user_id}/prekey-bundle` (Bearer) mengembalikan public bundle dan, bila tersedia, satu one-time pre-key yang direservasi secara atomik. Bila inventory habis, bundle tetap dikembalikan tanpa one-time key.
- Klien penerima wajib memverifikasi signature signed pre-key dan Kyber pre-key terhadap identity key sebelum memproses bundle. Endpoint ini hanya menyimpan/mendistribusikan public key; ia tidak membuat sesi atau membuktikan keaslian identity key.
- Pengambilan bundle belum mengimplementasikan pembangunan sesi Double Ratchet atau penghapusan private one-time key setelah pesan pre-key berhasil diproses.

## Verifikasi nomor

- `POST /phone-verifications` (Bearer) dengan `{ "phone_number": "+628123456789" }` meminta kode SMS.
- `POST /phone-verifications/current/confirm` (Bearer) dengan `{ "phone_number": "+628123456789", "code": "123456" }` memverifikasi kode.

Provider prototipe: Twilio Verify, dikonfigurasi melalui `TWILIO_ACCOUNT_SID`, `TWILIO_AUTH_TOKEN`, dan `TWILIO_VERIFY_SERVICE_SID`. Tanpa konfigurasi endpoint menjawab 503. Provider membatasi masa berlaku kode; aplikasi juga membatasi permintaan berdasarkan IP. Nomor baru ditandai verified setelah provider menyetujui kode dan cocok dengan nomor pada akun.

## Pencarian kontak lewat nomor

`POST /contacts/lookup` (Bearer)

```json
{"phone_numbers": ["+628123456789", "+14155552671"]}
```

Respons `200`:

```json
{"matches": [{"user_id": "uuid", "display_name": "Budi", "phone_number": "+628123456789"}]}
```

Hanya akun dengan nomor yang sudah terverifikasi (`phone_verified_at` terisi) yang dikembalikan; nomor yang masih pending atau belum terverifikasi tidak pernah muncul. Akun pemanggil sendiri tidak disertakan. Maksimal 100 nomor per permintaan, format E.164 wajib, dan endpoint dibatasi laju (30 permintaan/menit per IP). Respons selalu `200` dengan daftar `matches` kosong bila tidak ada yang cocok agar tidak membocorkan keberadaan nomor lewat status berbeda.

## Hapus akun

`DELETE /users/me` (Bearer) menghapus akun serta pesan yang terkait dalam transaksi database. Token setelah penghapusan ditolak.

## WebSocket

`GET /ws` dengan token dikirim melalui header `Authorization` saat handshake.

Frame pesan yang diterima:

```json
{
  "type": "message.send",
  "message": {
    "id": "019...",
    "recipient_id": "uuid",
    "ciphertext": "base64url...",
    "crypto_version": 1,
    "created_at": "2026-12-22T00:00:00Z",
    "expires_at": "2026-12-23T00:00:00Z"
  }
}
```

Server mengambil `sender_id` dari token, bukan payload. Server mengirim `message.accepted` setelah penyimpanan persisten; pengiriman ke perangkat penerima menghasilkan `message.delivered`, dan tanda baca menghasilkan `message.read`. ACK harus memuat `message_id` dan waktu server. Frame invalid menerima error berkode; batas ukuran frame ditetapkan konfigurasi.

## Sinkronisasi batch

`POST /messages/sync-batch`

```json
{
  "messages": [
    {
      "id": "019...",
      "recipient_id": "uuid",
      "ciphertext": "base64url...",
      "crypto_version": 1,
      "created_at": "2026-12-22T00:00:00Z",
      "expires_at": "2026-12-23T00:00:00Z"
    }
  ]
}
```

Respons `200` memberikan hasil per item: `accepted`, `duplicate`, atau kode penolakan. ID yang sudah diterima dengan isi berbeda ditolak sebagai konflik, bukan ditimpa. Ukuran batch dan envelope dibatasi.

## Pesan tertunda

`GET /messages/pending?cursor=<opaque>&limit=100`

Mengambil pesan yang ditujukan ke pengguna terautentikasi. Respons memuat `messages` dan `next_cursor`; cursor stabil memungkinkan pagination tanpa mengandalkan jam perangkat. Pesan tidak dihapus hanya karena telah dibaca melalui halaman ini. Klien mengirim ACK delivery terpisah setelah penyimpanan lokal berhasil.

## ACK status

`POST /messages/{message_id}/status`

```json
{"status":"DELIVERED"}
```

Status yang dapat dikirim penerima: `DELIVERED` atau `READ`. Server memeriksa bahwa pengguna terautentikasi adalah penerima. Status tidak boleh mundur.

## Error dan batas operasional

Gunakan status HTTP standar dan objek `{ "error": { "code": "...", "message": "..." } }`. Terapkan autentikasi, otorisasi penerima, rate limit, validasi ukuran/format, timeout, dan kebijakan retensi. Isi ciphertext tidak boleh dimasukkan ke log aplikasi.

Browser HTTP/WS hanya diizinkan untuk origin eksplisit dalam `ALLOWED_ORIGINS`. Origin kosong diterima untuk klien native; wildcard origin tidak dipakai.
