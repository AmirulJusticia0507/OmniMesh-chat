
POST /api/v1/auth/register

Payload: { "phone_number": "08123456789", "display_name": "Budi", "public_key": "base64..." }

Fungsi: Registrasi cepat atau update nama/public key, mengembalikan JWT token.

GET /api/v1/ws?token=<JWT></jwt> (WebSocket)

Kanal real-time dua arah untuk mengirim/menerima payload pesan dan pembaruan status (DELIVERED/READ).

POST /api/v1/messages/sync-batch

Payload: Array berisi pesan-pesan dari QUEUED_LOCAL maupun titipan mesh_relay_queue yang berhasil dibawa ke area berinternet.

Response: Daftar message_id yang sukses masuk ke server sehingga HP bisa menandai status menjadi SENT_SERVER.

GET /api/v1/messages/pending?since=<timestamp></timestamp>

Mengambil pesan yang dikirim orang lain saat perangkat pengguna sedang offline.
