# Keputusan Keamanan (Draft Operasional)

Keputusan ini mengarahkan prototipe dan bukan pengganti review keamanan independen sebelum produksi.

## E2EE

- Implementasi protokol yang dipilih: **Signal Protocol** melalui paket Dart `libsignal`; gunakan alur PQXDH/Double Ratchet yang disediakan library, bukan AES/X25519 buatan sendiri.
- Versi dependensi awal dikunci melalui `pubspec.lock`. Perubahan versi perlu peninjauan changelog dan kompatibilitas data sesi.
- Fingerprint kunci identitas harus dapat dibandingkan melalui QR atau kanal lain. Perubahan kunci menahan pengiriman sampai pengguna mengonfirmasi.
- Server/relay hanya boleh menerima envelope ciphertext dan metadata routing minimum. Ukuran, waktu, sender/recipient, dan status tetap dapat terlihat pada rancangan ini.
- Penyimpanan ratchet dan state pre-key dilakukan melalui satu nilai secure-storage JSON untuk sesi dan replay marker, dengan operasi serial. Konsumsi one-time pre-key ditandai persisten sebelum private pre-key dihapus dari secure storage. Flutter native kini memakai callback stores libsignal untuk pemrosesan pre-key dan Double Ratchet serta meminta verifikasi manual atas fingerprint 60 digit. Review independen dan uji interoperabilitas perangkat belum dilakukan; klaim kesiapan produksi tetap diblokir.

## Nomor telepon dan akun

- Akun memakai UUID server acak. Nomor dalam format E.164 hanya menjadi terverifikasi sesudah OTP provider menyetujui kode.
- Prototipe mendukung Twilio Verify jika tiga variabel rahasia disetel. Tanpa konfigurasi, verifikasi mengembalikan 503 dan profil tetap belum terverifikasi.
- Akun dan seluruh pesan server yang merujuk akun dihapus saat `DELETE /api/v1/users/me` berhasil.

## Retensi dan metadata

- Pesan server tanpa `expires_at` kedaluwarsa setelah 30 hari dari penerimaan server. Envelope dengan `expires_at` lebih awal dihapus pada waktu tersebut.
- Relay lokal menyimpan maksimum sampai `expires_at`; nilai awal default produk adalah 24 jam dan hop limit 5, dengan batas payload 256 KiB.
- Log tidak boleh memuat body, ciphertext, OTP, bearer token, nomor telepon lengkap, atau public/private key. Log akses operasional harus memakai ID request acak dan kode hasil.
- Discovery lokal hanya mengiklankan account ID acak dan nama tampilan; jangan mengiklankan nomor telepon atau fingerprint lengkap.

## Transport

- Library `nearby` dipilih untuk adaptor Flutter foreground Android/iOS, memakai koneksi dengan SAS PIN yang pengguna bandingkan sebelum menerima.
- Background relay, konsumsi baterai, dan interoperabilitas belum tervalidasi pada perangkat nyata. Aplikasi harus menampilkan batas ini dan tidak menjanjikan jangkauan tertentu.
- BLE broadcast connectionless tidak digunakan untuk mengirim ciphertext aplikasi karena tidak menyediakan autentikasi peer.

## Operasional

- Produksi membutuhkan TLS, secret manager, database backup yang diuji, monitoring tanpa payload, rate limit bersama lintas instance, migrasi terkelola, dan review privasi/keamanan.
- JWT saat ini adalah HS256 access token 24 jam; secret minimal 32 byte. Rotasi secret dan refresh/revocation belum tersedia.
- Browser origin harus didaftarkan eksplisit lewat `ALLOWED_ORIGINS`; Origin kosong hanya diterima untuk client native/non-browser.
