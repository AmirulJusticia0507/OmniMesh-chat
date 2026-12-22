
* [ ] **Fase 1: Backend Golang Core**
  * Setup Fiber/Chi + PostgreSQL + WebSocket Hub.
  * Buat endpoint `/register`, `/ws`, dan `/messages/sync-batch` dengan logika  *idempotent insert* .
* [ ] **Fase 2: Flutter Offline-First UI & Local DB**
  * Setup Drift (SQLite) dan layar onboarding (input Nama & Nomor HP saja).
  * Buat generator keypair lokal (X25519) & simpan di `flutter_secure_storage`.
* [ ] **Fase 3: Transport Manager (Online)**
  * Hubungkan Flutter ke WebSocket Golang + mekanisme auto-reconnect.
* [ ] **Fase 4: Local Mesh Networking (Offline)**
  * Integrasikan `nearby_connections` (Android) / Multipeer (iOS) atau BLE (`flutter_blue_plus`).
  * Uji coba kirim pesan antar 2 HP dengan **Airplane Mode menyala** (hanya Bluetooth/Wi-Fi aktif).
* [ ] **Fase 5: Bridge & Mesh Relay**
  * Aktifkan `mesh_relay_queue` dan uji skenario 3 HP: HP A (offline) -> HP B (offline -> online) -> Server -> HP C.
