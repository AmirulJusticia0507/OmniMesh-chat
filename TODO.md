# Rencana Kerja

Urutan ini menempatkan keputusan keamanan dan kontrak data sebelum fitur transport yang lebih kompleks.

## Fase 0: Keputusan dan review desain

- [ ] Pilih protokol E2EE mapan dan minta review keamanan sebelum implementasi produksi.
- [ ] Tetapkan alur verifikasi nomor, privasi discovery kontak, model metadata, retensi, dan penghapusan akun.
- [ ] Validasi pilihan transport lokal serta batas platform Android/iOS melalui prototipe.
- [ ] Bekukan kontrak API dan skema migrasi awal.

## Fase 1: Backend dasar

- [x] Setup service Go, PostgreSQL, migrasi dasar, konfigurasi, dan health check.
- [ ] Implementasi akun dengan ID acak dan alur verifikasi nomor.
- [ ] Implementasi autentikasi dan WebSocket dengan validasi, rate limit, dan batas ukuran.
- [x] Implementasi awal insert idempoten, pending cursor, dan ACK delivery/read.

Catatan progres: autentikasi bearer HS256, WebSocket, validasi envelope, batas request, dan pembatasan registrasi lokal sudah tersedia. OTP provider, rate limit terdistribusi, pengujian integrasi database, dan hardening deployment masih diperlukan sebelum fase ini dianggap selesai.

## Fase 2: Flutter offline-first

- [ ] Setup aplikasi, Drift, migrasi lokal, dan layar onboarding.
- [ ] Implementasi antrean keluar dan status pesan sesuai arsitektur.
- [ ] Integrasikan penyimpanan kunci terlindungi platform setelah protokol E2EE dipilih.

## Fase 3: Transport online

- [ ] Hubungkan klien ke WebSocket, reconnect dengan backoff, dan retry aman.
- [ ] Implementasi sinkronisasi batch serta pagination pesan pending.
- [ ] Pastikan idempotensi dan konflik pesan ditangani konsisten di klien/server.

## Fase 4: Peer transport

- [ ] Buat adaptor untuk platform yang dipilih dan dokumentasikan dukungan OS/perangkat.
- [ ] Validasi izin, background behavior, konsumsi baterai, dan transfer pesan langsung.
- [ ] Ukur performa pada perangkat nyata; hindari klaim jangkauan sebelum hasil tersedia.

## Fase 5: Relay dan hardening

- [ ] Implementasi TTL waktu, hop limit, deduplikasi, kuota, dan pembersihan queue relay.
- [ ] Uji alur multi-peer dan sinkronisasi ulang setelah koneksi pulih.
- [ ] Lakukan review keamanan, privasi, observability, dan pemulihan data sebelum rilis.
