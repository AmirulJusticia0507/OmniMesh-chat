# Rencana Kerja

Urutan ini menempatkan keputusan keamanan dan kontrak data sebelum fitur transport yang lebih kompleks.

## Fase 0: Keputusan dan review desain

- [~] Pilih protokol E2EE mapan dan siapkan review keamanan sebelum implementasi produksi. **Dipilih:** Signal Protocol (`libsignal`, PQXDH/Double Ratchet). Klien Flutter kini membuat/menyimpan record pre-key dan backend menerbitkan serta mengambil public bundle dengan one-time key sekali pakai. Sesi Double Ratchet persisten, konsumsi private pre-key, manajemen sesi, verifikasi identitas pengguna, dan review independen masih pending; belum boleh mengklaim E2EE siap produksi.
- [x] Tetapkan alur verifikasi nomor, privasi discovery kontak, model metadata, retensi, dan penghapusan akun. Didokumentasikan di `SECURITY_DECISIONS.md` dan `API_SPEC.md` (OTP Twilio Verify opsional, UUID acak, discovery lokal tanpa nomor/fingerprint penuh, retensi 30 hari/default expiry, penghapusan akun+pesan via `DELETE /api/v1/users/me`).
- [x] Validasi pilihan transport lokal serta batas platform Android/iOS melalui prototipe. **Keputusan awal:** adaptor `nearby` foreground dengan PIN/SAS; BLE connectionless tidak dipakai untuk ciphertext. Validasi perangkat nyata/background/baterai/interoperabilitas masih wajib sebelum klaim dukungan produksi.
- [x] Bekukan kontrak API dan skema migrasi awal. `API_SPEC.md` + migrasi PostgreSQL awal (`users`, `messages`, `rate_limits`) dan skema Drift lokal (`local_messages`, `relay_packets`) tersedia.

## Fase 1: Backend dasar

- [x] Setup service Go, PostgreSQL, migrasi dasar, konfigurasi, dan health check.
- [x] Implementasi akun dengan ID acak dan alur verifikasi nomor. (OTP nyata aktif saat variabel Twilio Verify disetel; tanpa konfigurasi endpoint mengembalikan 503.)
- [x] Implementasi autentikasi dan WebSocket dengan validasi, rate limit, dan batas ukuran. (Bearer HS256, subprotocol WS auth, batas body/frame, rate limit DB per IP+path untuk POST, validasi envelope.)
- [x] Implementasi awal insert idempoten, pending cursor, dan ACK delivery/read.

Catatan progres: backend dasar dapat dikompilasi (`go test ./...` lulus). Rate limit memakai tabel PostgreSQL bersama lintas instance. Masih diperlukan untuk produksi: provider OTP terkonfigurasi di lingkungan nyata, pengujian integrasi database, observability tanpa payload, trusted client IP di belakang reverse proxy, dan hardening deployment/TLS/secret manager.

## Fase 2: Flutter offline-first

- [x] Setup aplikasi, Drift, migrasi lokal, dan layar onboarding.
- [x] Implementasi antrean keluar dan status pesan sesuai arsitektur. (Outbox lokal, status QUEUED_LOCAL/RELAYED_MESH/SENT_SERVER/DELIVERED/READ, sync batch + pending fetch + ACK delivery.)
- [x] Simpan identity dan record signed/Kyber/one-time pre-key di secure storage serta publikasikan public bundle Signal saat registrasi. (Sesi ratchet persisten dan pemakaian/penghapusan one-time private key belum diimplementasikan.)

## Fase 3: Transport online

- [x] Hubungkan klien ke WebSocket, reconnect dengan backoff, dan retry aman.
- [x] Implementasi sinkronisasi batch serta pagination pesan pending.
- [x] Pastikan idempotensi dan konflik pesan ditangani konsisten di klien/server. (Server: insert idempoten + konflik ID-konten berbeda; klien: deduplikasi oleh primary key lokal dan retry aman.)

## Fase 4: Peer transport

- [x] Buat adaptor untuk platform yang dipilih dan dokumentasikan dukungan OS/perangkat. (Adaptor `nearby` foreground; dokumentasi batasan di README/SECURITY_DECISIONS.)
- [x] Implementasikan permintaan izin runtime dan UI discovery/koneksi dengan verifikasi SAS sebelum peer dipercaya. (Perubahan prototipe tersedia di klien.)
- [ ] Validasi izin, background behavior, konsumsi baterai, dan transfer pesan langsung pada perangkat nyata. (Belum ada perangkat; transport masih foreground dan alur E2EE belum terhubung ke UI chat.)
- [ ] Ukur performa pada perangkat nyata; hindari klaim jangkauan sebelum hasil tersedia.

Catatan: adaptor peer ada sebagai prototipe foreground dengan SAS PIN. Item validasi perangkat nyata belum dapat diselesaikan di lingkungan ini.

## Fase 5: Relay dan hardening

- [x] Implementasi TTL waktu, hop limit, deduplikasi, kuota, dan pembersihan queue relay. (Lokal: batas payload/hop/expiry, deduplikasi packet_id, kuota 500, cleanup expired/hop habis. Server: purge pesan expired/retensi dan cleanup rate-limit window.)
- [ ] Uji alur multi-peer dan sinkronisasi ulang setelah koneksi pulih. (Unit test antrean relay/TTL/hop/deduplikasi dan resync otomatis setelah reconnect sudah ditambahkan; uji multi-perangkat nyata belum.)
- [ ] Lakukan review keamanan, privasi, observability, dan pemulihan data sebelum rilis. (Checklist dan temuan awal ada di `SECURITY_REVIEW.md`; review independen dan item produksi masih terbuka.)

Catatan verifikasi sebelumnya: analyzer Flutter dan web build lulus; `flutter test --no-pub` (4 tes Drift) lulus. Build APK debug tertahan di Gradle selama 525 detik tanpa output lanjutan dan dihentikan. Jalankan ulang verifikasi klien setelah perubahan Fase 4 ini. iOS/Xcode, PostgreSQL/Docker, Twilio credentials, dan perangkat Android/iOS multi-peer tidak tersedia untuk tes nyata.

Catatan: hardening awal ada di kode/dokumen, tetapi uji multi-peer nyata dan review keamanan independen masih wajib sebelum rilis.
