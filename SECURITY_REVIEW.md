# Review Keamanan, Privasi, Observability, dan Pemulihan Data (Internal Checklist)

Dokumen ini adalah checklist review internal untuk prototipe. **Bukan** pengganti audit keamanan independen sebelum rilis produksi.

## Keamanan

- [x] ID akun berupa UUID acak dari server; nomor telepon bukan primary key.
- [x] Token akses tidak ditaruh di URL; WebSocket memakai subprotocol `omnimchat.auth.<JWT>` dan header Bearer untuk HTTP.
- [x] Validasi ukuran body/frame, validasi UUID dan base64url ciphertext, penolakan field JSON tak dikenal, batas ukuran batch.
- [x] Rate limit POST per IP+path disimpan di PostgreSQL; registrasi dibatasi lebih ketat.
- [x] Origin browser wajib eksplisit lewat `ALLOWED_ORIGINS`; tanpa wildcard.
- [x] ACK status penerima tidak dapat mundur (`DELIVERED`/`READ`), dan update status memeriksa kepemilikan penerima.
- [ ] TLS terminasi, HSTS, dan hardening reverse proxy di lingkungan deployment.
- [ ] Secret manager dan rotasi `JWT_SECRET`; refresh/revocation token belum ada.
- [ ] E2EE siap produksi: review independen, uji interoperabilitas multi-perangkat, penanganan perubahan kunci dan recovery, serta pengujian persistence/rollback.
- [~] Fondasi klien Flutter native tersedia: libsignal PQXDH/Double Ratchet, secure storage, processing pesan pre-key, replay marker, dan pencocokan fingerprint manual. Belum diverifikasi lintas dua perangkat nyata; bukan hasil review keamanan independen. Web PWA belum E2EE.
- [ ] Review keamanan independen atas protokol dan implementasi.
- [~] Review kode internal pada 2026-12-23 menemukan dan memperbaiki UX bypass verifikasi: kolom fingerprint sebelumnya otomatis diisi fingerprint lokal sehingga sesi dapat dikonfirmasi tanpa membandingkan perangkat lain. Analyzer Dart untuk `app.dart` dan `signal_session_manager.dart` lulus setelah perbaikan. Review ini bukan review independen.
- [ ] Inbound plaintext belum dipersistenkan sebagai pesan lokal; UI menandai pesan `READ` setelah decrypt sehingga pesan lama dilewati pada muat berikutnya, tetapi isi yang sudah didekripsi hilang setelah app restart. Rancang penyimpanan riwayat lokal yang terlindungi sebelum menyatakan UX chat selesai.
- [ ] Pre-key publik dapat terpakai saat bundle diambil meski pengguna membatalkan verifikasi sesi; replenishment/retensi dan pembatasan penyalahgunaan endpoint perlu ditinjau.

## Privasi

- [x] Server hanya menyimpan ciphertext dan metadata routing minimum (pengirim, penerima, ukuran, waktu, status).
- [x] Retensi pesan dibatasi (`expires_at` atau 30 hari), cleanup rate limit dijalankan berkala.
- [x] Hapus akun menghapus user dan pesan terkait dalam satu transaksi.
- [x] Discovery lokal hanya mengiklankan `account_id` dan nama tampilan; tidak ada nomor telepon/fingerprint lengkap.
- [ ] Review privasi formal untuk kebijakan retensi, hak hapus, dan kepatuhan lokal.

## Observability

- [x] `GET /healthz` tersedia; error API memakai kode terstruktur.
- [ ] ID request acak untuk log akses dan pengukuran latency tanpa payload/ciphertext/token/nomor.
- [ ] Metrics dan alerting tanpa data sensitif; audit log akses admin.
- [ ] Log retention dan akses terkontrol di deployment.

## Pemulihan Data

- [x] Outbox lokal menyimpan pesan sebelum pengiriman dan retry idempoten; status monoton dan konflik ID tidak menimpa data.
- [x] Relay lokal membersihkan paket kedaluwarsa/hop habis dan membatasi kuota.
- [x] Klien melakukan sinkronisasi ulang otomatis setelah koneksi WebSocket pulih.
- [ ] Backup PostgreSQL terjadwal dan uji restore (RPO/RTO ditetapkan).
- [ ] Strategi migrasi skema dan rotasi kunci backup.
- [ ] Uji kehilangan perangkat/pemulihan identitas (backup kunci terenkripsi) masih belum dirancang.

## Catatan Pengujian

- Backend: `go test ./...` (validasi token, validasi pesan, auth, CORS origin policy).
- Klien: pada perubahan Signal terbaru formatter Dart selesai; `dart analyze` macet di tahap “Analyzing…” tanpa hasil dan dihentikan. Implementasi perlu dianalisis ulang dan dites pada mesin Flutter yang berfungsi.
- Belum dijalankan di lingkungan ini: uji integrasi PostgreSQL nyata, OTP provider nyata, build iOS, dan uji perangkat Android/iOS multi-peer.
