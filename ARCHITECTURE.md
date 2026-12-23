# Arsitektur

## Sasaran

Klien harus tetap dapat membuat, menyimpan, dan menampilkan pesan tanpa koneksi internet. Pengiriman dapat berlangsung melalui backend atau koneksi lokal. Transport yang dipakai dicatat sebagai metadata; UI tidak perlu memilih implementasi transport secara langsung.

Dokumen ini adalah rancangan. Dukungan mesh multi-hop dan protokol E2EE belum tervalidasi untuk produksi.

## Komponen

1. **Aplikasi Flutter** mengelola UI, profil, kunci, database lokal, antrean keluar, serta status pesan.
2. **Transport manager** memilih koneksi internet atau adaptor peer-to-peer berdasarkan ketersediaan dan kebijakan platform.
3. **Backend Go** mengautentikasi sesi, menyimpan ciphertext dan metadata minimum, menerima sinkronisasi idempoten, serta mengirim pesan tertunda.
4. **PostgreSQL** menjadi penyimpanan persisten. Redis bersifat opsional untuk fan-out antar-instance, bukan sumber kebenaran pesan.

## Keputusan protokol dan data

- Klien Flutter native memakai Signal Protocol melalui `libsignal`: identity key, pre-key, sesi Double Ratchet, dan state disimpan pada secure storage platform. Operasi sesi diserialisasi; pesan pertama memakai envelope pre-key Signal dan berikutnya memakai Signal message. Pengguna wajib membandingkan fingerprint identitas melalui kanal lain sebelum sesi dibuat. Implementasi dan penyimpanan state ini tetap menunggu pengujian antarperangkat serta review independen sebelum dinyatakan siap produksi. Web PWA belum memakai protokol ini.
- WebSocket autentikasi memakai subprotocol khusus untuk mendukung browser tanpa token pada URL.
- PostgreSQL menyimpan `pending_phone_e164` terpisah dari nomor terverifikasi agar registrasi nomor yang belum diverifikasi tidak dapat memblokir pemiliknya.
- Pesan kedaluwarsa menurut `expires_at` atau 30 hari setelah diterima server. Relay lokal dibatasi 5 hop, 48 jam maksimum, payload 256 KiB, dan 500 paket per perangkat.

## Alur online

1. Klien mengautentikasi melalui HTTPS dan memperoleh token akses berumur pendek.
2. Klien membuka WebSocket memakai autentikasi header atau mekanisme aman yang ditentukan implementasi. Token tidak dimasukkan ke URL karena URL dapat tercatat di log.
3. Klien mengirim envelope pesan ber-ID unik. Server memvalidasi pengirim, penerima, ukuran, timestamp, dan idempotency key.
4. Server menyimpan pesan dengan batas transaksi idempoten lalu mengakui penerimaan. Jika penerima tersambung, server melakukan fan-out; jika tidak, pesan tersedia pada endpoint pending.
5. ACK server berarti pesan telah disimpan server, bukan telah diterima atau dibaca penerima.

## Alur offline dan relay

1. Pesan disimpan di antrean lokal sebagai `QUEUED_LOCAL` sebelum percobaan pengiriman.
2. Envelope terenkripsi dikirim ke peer yang ditemukan melalui adaptor lokal yang tersedia.
3. Jika relay multi-hop diaktifkan, relay menyimpan envelope opak sementara, menolak duplikat, mengurangi hop limit, dan meneruskan saat ada rute.
4. Relay tidak dipercaya untuk menjaga kerahasiaan atau ketersediaan. Paket memiliki masa berlaku dan batas ukuran/kuota.
5. Saat internet tersedia, pengirim atau relay mengunggah envelope ke endpoint batch. Server melakukan deduplikasi berdasarkan message ID.

TTL waktu dan hop limit adalah dua batas berbeda: `expires_at` membatasi umur pesan, sedangkan `hop_limit` membatasi jumlah relay. Nilai awal yang disarankan untuk eksperimen (24 jam dan 5 hop) harus dapat dikonfigurasi dan dievaluasi.

## Identitas dan E2EE

- Server menerbitkan ID akun acak. Nomor telepon bukan primary key dan tidak di-hash dengan SHA-256 biasa untuk menyamarkan identitas.
- Nomor telepon diverifikasi sebelum dianggap sebagai bukti kepemilikan. Privasi pencarian kontak perlu dirancang terpisah.
- QR pertukaran kontak memuat account ID dan fingerprint public key, bukan private key atau klaim nomor yang belum terverifikasi.
- Gunakan protokol E2EE mapan dan ditinjau. Spesifikasi harus menjelaskan autentikasi kunci, derivasi kunci, nonce, rotasi, multi-device, backup/pemulihan, dan perubahan kunci.
- Server dan relay tetap melihat metadata yang diperlukan untuk routing, ukuran, dan waktu. Dokumen privasi harus menyebutkan metadata tersebut.

## Status pesan

Status lokal dan status server didefinisikan sebagai satu urutan monoton:

`QUEUED_LOCAL` → `RELAYED_MESH` (opsional) → `SENT_SERVER` → `DELIVERED` → `READ`

Kegagalan transport disimpan sebagai kondisi/error terpisah agar retry tidak menurunkan status. `RELAYED_MESH` hanya berarti peer relay mengakui penyimpanan; status ini bukan bukti penerimaan oleh penerima.

## Batasan platform

Transport lokal harus disediakan melalui interface platform-specific. Jangan mengasumsikan BLE menyediakan bandwidth atau jangkauan tertentu, atau bahwa Wi-Fi Direct/nearby API memiliki perilaku sama di iOS dan Android. Validasi izin, background mode, konsumsi baterai, dan interoperabilitas melalui matriks perangkat sebelum menetapkan klaim dukungan.

Adaptor Flutter memakai package `nearby` dengan PIN pembanding pengguna. Implementasi ini foreground-only; proses discovery/background dan multi-hop antar perangkat belum divalidasi pada perangkat nyata. Broadcast paket BLE tanpa koneksi terautentikasi tidak boleh digunakan untuk relay ciphertext.
