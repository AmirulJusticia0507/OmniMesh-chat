# Rencana Kerja

Urutan ini menempatkan keputusan keamanan dan kontrak data sebelum fitur transport yang lebih kompleks.

## Fase 0: Keputusan dan review desain

- [x] Pilih protokol E2EE mapan. **Dipilih:** Signal Protocol (`libsignal`, PQXDH/Double Ratchet). Keputusan desain dan batas klaim produksi tercatat di `SECURITY_DECISIONS.md`.
- [~] Implementasi awal E2EE klien Flutter native: record pre-key dibuat dan dipublikasikan, sesi Double Ratchet diserialisasi ke secure storage, pesan pre-key diproses dengan konsumsi private one-time pre-key/replay marker, dan pembuatan sesi meminta pencocokan fingerprint manual. Ada UI percakapan awal untuk mengirim/memuat pesan. Ini belum divalidasi end-to-end antarperangkat; review independen, rotasi/replenish pre-key, recovery, perubahan identitas, dan hardening atomisitas tetap pending. **Jangan klaim siap produksi. Web PWA belum E2EE.**
- [ ] Lakukan review keamanan independen atas protokol, callback store, lifecycle pre-key/ratchet, serta UX verifikasi dan perubahan identitas sebelum rilis produksi.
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
- [~] Simpan identity dan record signed/Kyber/one-time pre-key di secure storage serta publikasikan public bundle Signal saat registrasi. Callback libsignal menyimpan sesi ratchet, memproses pesan pre-key, menandai replay, dan menghapus private one-time pre-key setelah state disimpan. Implementasi belum diuji antarperangkat dan lifecycle key belum di-hardening/review independen.

## Fase 3: Transport online

- [x] Hubungkan klien ke WebSocket, reconnect dengan backoff, dan retry aman.
- [x] Implementasi sinkronisasi batch serta pagination pesan pending.
- [x] Pastikan idempotensi dan konflik pesan ditangani konsisten di klien/server. (Server: insert idempoten + konflik ID-konten berbeda; klien: deduplikasi oleh primary key lokal dan retry aman.)

## Fase 4: Peer transport

- [x] Buat adaptor untuk platform yang dipilih dan dokumentasikan dukungan OS/perangkat. (Adaptor `nearby` foreground; dokumentasi batasan di README/SECURITY_DECISIONS.)
- [x] Implementasikan permintaan izin runtime dan UI discovery/koneksi dengan verifikasi SAS sebelum peer dipercaya. (Perubahan prototipe tersedia di klien.)
- [ ] Validasi izin, background behavior, konsumsi baterai, serta kirim/terima E2EE langsung pada dua perangkat nyata. (UI chat awal tersedia; validasi perangkat belum dilakukan. Transport masih foreground.)
- [ ] Ukur performa pada perangkat nyata; hindari klaim jangkauan sebelum hasil tersedia.

Catatan: adaptor peer ada sebagai prototipe foreground dengan SAS PIN. Item validasi perangkat nyata belum dapat diselesaikan di lingkungan ini.

## Fase 5: Relay dan hardening

- [x] Implementasi TTL waktu, hop limit, deduplikasi, kuota, dan pembersihan queue relay. (Lokal: batas payload/hop/expiry, deduplikasi packet_id, kuota 500, cleanup expired/hop habis. Server: purge pesan expired/retensi dan cleanup rate-limit window.)
- [~] Uji alur multi-peer dan sinkronisasi ulang setelah koneksi pulih. (Lima kasus unit test database lokal mencakup enqueue/status dan relay TTL/hop/deduplikasi; tes tersebut belum dijalankan dalam audit ini. Uji resync multi-peer dan perangkat nyata belum dilakukan.)
- [ ] Lakukan review keamanan, privasi, observability, dan pemulihan data sebelum rilis. (Checklist dan temuan awal ada di `SECURITY_REVIEW.md`; review independen dan item produksi masih terbuka.)

Catatan verifikasi: pada audit 2026-12-23, `dart analyze` untuk `app.dart` dan `signal_session_manager.dart` berhasil tanpa isu; formatter Dart juga berhasil. Analyzer tidak dijalankan untuk seluruh klien dalam putaran audit ini. Suite `client/test/local_database_test.dart` berisi lima tes, tetapi belum dijalankan pada putaran ini. `flutter devices` tidak mengeluarkan daftar perangkat, sehingga uji Android/iOS dua perangkat, performa, background, dan multi-peer belum dilakukan. Catatan build APK yang pernah macet di Gradle tetap berlaku; build penuh belum dikonfirmasi ulang.

Catatan: hardening awal ada di kode/dokumen, tetapi uji multi-peer nyata dan review keamanan independen masih wajib sebelum rilis.
