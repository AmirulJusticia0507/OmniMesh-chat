import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:libsignal/libsignal.dart';
import 'package:nearby/nearby.dart' show ConnectionRequest, Peer;

import 'data/local_database.dart';
import 'data/messenger_api.dart';
import 'security/identity_vault.dart';
import 'security/signal_session_manager.dart';
import 'transport/nearby_mesh.dart';

class OmniMeshApp extends StatefulWidget {
  const OmniMeshApp({super.key, required this.database, required this.vault});
  final LocalDatabase database;
  final IdentityVault vault;
  @override
  State<OmniMeshApp> createState() => _OmniMeshAppState();
}

class _OmniMeshAppState extends State<OmniMeshApp> {
  late final MessengerApi api = MessengerApi(widget.database);
  late final SignalSessionManager signal = SignalSessionManager(widget.vault);
  IdentityKeyPair? identity;
  String? accountId;
  String? displayName;
  String? phoneNumber;
  String? error;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    try {
      identity = await widget.vault.loadOrCreateIdentity();
      accountId = await widget.vault.accountId();
      displayName = await widget.vault.displayName();
      phoneNumber = await widget.vault.phoneNumber();
      if (accountId != null) {
        api.restore(
          accountId: accountId!,
          token: await widget.vault.accessToken(),
        );
        try {
          await api.connect(
            onNewMessage: (_) {
              if (mounted) setState(() {});
            },
          );
          await api.syncAll();
        } catch (_) {}
      }
    } catch (e) {
      error = '$e';
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'OmniMesh Chat',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff1957d2)),
      useMaterial3: true,
    ),
    home: loading
        ? const Scaffold(body: Center(child: CircularProgressIndicator()))
        : accountId == null
        ? OnboardingPage(
            vault: widget.vault,
            api: api,
            onRegistered: (id, name, phone) => setState(() {
              accountId = id;
              displayName = name;
              phoneNumber = phone;
            }),
          )
        : HomePage(
            name: displayName ?? 'OmniMesh',
            phone: phoneNumber,
            api: api,
            database: widget.database,
            accountId: accountId!,
            vault: widget.vault,
            signal: signal,
          ),
  );
}

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({
    super.key,
    required this.vault,
    required this.api,
    required this.onRegistered,
  });
  final IdentityVault vault;
  final MessengerApi api;
  final void Function(String id, String name, String phone) onRegistered;
  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final name = TextEditingController();
  final phone = TextEditingController();
  bool busy = false;
  String? error;
  Future<void> submit() async {
    if (name.text.trim().isEmpty) {
      setState(() => error = 'Masukkan nama tampilan.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final identity = await widget.vault.loadOrCreateIdentity();
      final preKeyBundle = await widget.vault.preparePublicPreKeyBundle(
        identity,
      );
      await widget.api.register(
        displayName: name.text.trim(),
        phone: phone.text.trim(),
        publicKeyBundle: preKeyBundle,
      );
      final id = widget.api.userId!;
      await widget.vault.saveAccount(
        id: id,
        token: widget.api.token!,
        name: name.text.trim(),
      );
      await widget.vault.savePhoneNumber(phone.text.trim());
      try {
        await widget.api.connect(onNewMessage: (_) {});
      } catch (_) {}
      if (mounted) widget.onRegistered(id, name.text.trim(), phone.text.trim());
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.hub_rounded,
                  size: 44,
                  color: Color(0xff1957d2),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Mulai di OmniMesh',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Profil dan kunci identitas dibuat di perangkat ini.',
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: name,
                  maxLength: 100,
                  decoration: const InputDecoration(
                    labelText: 'Nama tampilan',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Nomor telepon (opsional)',
                    hintText: '+62812…',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Nomor belum diverifikasi. Verifikasi SMS belum diaktifkan pada server.',
                  style: TextStyle(fontSize: 12),
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: busy ? null : submit,
                    child: Text(busy ? 'Mendaftarkan…' : 'Buat profil'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.name,
    required this.api,
    required this.database,
    required this.accountId,
    required this.vault,
    required this.signal,
    this.phone,
  });
  final String name;
  final String? phone;
  final MessengerApi api;
  final LocalDatabase database;
  final String accountId;
  final IdentityVault vault;
  final SignalSessionManager signal;
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _peerId = TextEditingController();
  final _message = TextEditingController();
  final _fingerprint = TextEditingController();
  final List<String> _chat = [];
  late final NearbyMesh nearby = NearbyMesh(
    database: widget.database,
    accountId: widget.accountId,
    displayName: widget.name,
  );
  StreamSubscription<ConnectionRequest>? _connectionRequests;
  int queued = 0;
  bool syncing = false;
  bool nearbyStarted = false;
  String? status;

  @override
  void initState() {
    super.initState();
    _connectionRequests = nearby.connectionRequests.listen(
      _handleConnectionRequest,
    );
    _refresh();
  }

  @override
  void dispose() {
    _connectionRequests?.cancel();
    nearby.dispose();
    _peerId.dispose();
    _message.dispose();
    _fingerprint.dispose();
    super.dispose();
  }

  Future<void> _startSignalSession() async {
    final peerId = _peerId.text.trim();
    if (peerId.isEmpty) return;
    try {
      final bundle = await widget.api.fetchPreKeyBundle(peerId);
      final identityKey = bundle['identity_key'] as String;
      final expected = await widget.signal.displayFingerprint(
        peerId,
        identityKey,
      );
      if (!mounted) return;
      // Keep the confirmation field empty. Pre-filling our own value would
      // make the identity check succeed without an out-of-band comparison.
      _fingerprint.clear();
      final verified = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          title: const Text('Verifikasi identitas Signal'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Bandingkan fingerprint perangkat ini dengan yang ditampilkan kontak melalui kanal lain yang kamu percaya. Ketik fingerprint dari perangkat kontak di bawah.',
              ),
              const SizedBox(height: 12),
              SelectableText(
                expected,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _fingerprint,
                decoration: const InputDecoration(
                  labelText: 'Ketik ulang fingerprint dari perangkat kontak',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Verifikasi'),
            ),
          ],
        ),
      );
      if (verified != true) return;
      await widget.signal.establishSession(
        remoteId: peerId,
        bundle: bundle,
        expectedFingerprint: _fingerprint.text.trim(),
      );
      if (mounted) {
        setState(() => status = 'Fingerprint cocok; sesi Signal dibuat.');
      }
    } catch (e) {
      if (mounted) setState(() => status = 'Gagal membuat sesi Signal: $e');
    }
  }

  Future<void> _sendSignalMessage() async {
    final peerId = _peerId.text.trim();
    final text = _message.text.trim();
    if (peerId.isEmpty || text.isEmpty) return;
    try {
      final encodedState = await widget.vault.readProtocolState();
      final protocolState = encodedState == null
          ? <String, dynamic>{}
          : jsonDecode(encodedState) as Map<String, dynamic>;
      final identities =
          protocolState['identities'] as Map<String, dynamic>? ?? {};
      if (!identities.containsKey('$peerId:1')) {
        throw StateError('Buat dan verifikasi sesi Signal terlebih dahulu');
      }
      await widget.api.sendEncrypted(
        signal: widget.signal,
        recipientId: peerId,
        plaintext: text,
      );
      if (mounted) {
        setState(() {
          _chat.add('Saya: $text');
          _message.clear();
          status = 'Pesan terenkripsi masuk outbox.';
        });
      }
      await _refresh();
    } catch (e) {
      if (mounted) setState(() => status = 'Pesan belum terkirim: $e');
    }
  }

  Future<void> _loadEncryptedInbox() async {
    try {
      await widget.api.syncAll();
      final peerId = _peerId.text.trim();
      final messages = await widget.database
          .watchConversation(peerId, widget.accountId)
          .first;
      final plaintexts = <String>[];
      for (final message in messages.where(
        (message) =>
            message.senderId == peerId &&
            message.cryptoVersion == 2 &&
            message.status != 'READ',
      )) {
        try {
          plaintexts.add(
            await widget.signal.decrypt(
              remoteName: peerId,
              encodedEnvelope: message.ciphertext,
            ),
          );
          await widget.database.updateStatus(message.id, 'READ');
        } catch (e) {
          plaintexts.add('[Pesan terenkripsi tidak dapat dibuka: $e]');
        }
      }
      if (mounted) {
        setState(() {
          _chat
            ..clear()
            ..addAll(plaintexts.map((text) => 'Kontak: $text'));
          status = 'Inbox disinkronkan.';
        });
      }
    } catch (e) {
      if (mounted) setState(() => status = 'Sinkronisasi inbox gagal: $e');
    }
  }

  Future<void> _toggleNearby() async {
    try {
      if (nearbyStarted) {
        await nearby.stop();
        if (mounted) setState(() => nearbyStarted = false);
        return;
      }
      await nearby.start();
      if (mounted) {
        setState(() {
          nearbyStarted = true;
          status = 'Nearby aktif di foreground.';
        });
      }
    } catch (e) {
      if (mounted) setState(() => status = 'Nearby tidak dapat dimulai: $e');
    }
  }

  Future<String?> _askPin(String peerName, String expectedPin) async {
    final input = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text('Periksa PIN dengan $peerName'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Bandingkan PIN ini secara langsung di kedua perangkat sebelum menerima koneksi.',
            ),
            const SizedBox(height: 12),
            SelectableText(
              expectedPin,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: input,
              autofocus: true,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Ketik PIN yang terlihat di perangkat lain',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Tolak'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, input.text.trim()),
            child: const Text('Cocok'),
          ),
        ],
      ),
    );
    input.dispose();
    return result;
  }

  Future<void> _handleConnectionRequest(ConnectionRequest request) async {
    final enteredPin = await _askPin(
      request.peer.displayName,
      request.authenticationPin,
    );
    if (!mounted || enteredPin == null) {
      await nearby.service.rejectConnection(request.peer.id);
      return;
    }
    try {
      final accepted = await nearby.acceptAfterPinCheck(request, enteredPin);
      if (mounted) {
        setState(
          () => status = accepted
              ? 'PIN cocok. Terhubung ke ${request.peer.displayName}.'
              : 'PIN tidak cocok; koneksi ditolak.',
        );
      }
    } catch (e) {
      if (mounted) setState(() => status = 'Koneksi ditolak: $e');
    }
  }

  Future<void> _connectPeer(Peer peer) async {
    try {
      final connected = await nearby.connectPeer(
        peer,
        confirmPin: (pin) => _askPin(peer.displayName, pin),
      );
      if (mounted) {
        setState(
          () => status = connected
              ? 'PIN cocok. Terhubung ke ${peer.displayName}.'
              : 'Koneksi ke ${peer.displayName} gagal atau PIN tidak cocok.',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => status = 'Koneksi ke ${peer.displayName} gagal: $e');
      }
    }
  }

  Future<void> _refresh() async {
    final pending = await widget.database.pendingOutbox();
    if (mounted) setState(() => queued = pending.length);
  }

  Future<void> _sync() async {
    setState(() {
      syncing = true;
      status = null;
    });
    try {
      await widget.api.syncAll();
      status = 'Sinkronisasi selesai.';
    } catch (e) {
      status = 'Sinkronisasi gagal: $e';
    }
    await _refresh();
    if (mounted) setState(() => syncing = false);
  }

  Future<void> _verifyPhone() async {
    final phone = widget.phone;
    if (phone == null || phone.isEmpty) return;
    try {
      await widget.api.requestPhoneVerification(phone);
      final code = TextEditingController();
      if (!mounted) return;
      final submitted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Verifikasi nomor'),
          content: TextField(
            controller: code,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Kode SMS'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Nanti'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Verifikasi'),
            ),
          ],
        ),
      );
      if (submitted == true) {
        await widget.api.confirmPhoneVerification(phone, code.text.trim());
        if (mounted) setState(() => status = 'Nomor terverifikasi.');
      }
    } catch (e) {
      if (mounted) setState(() => status = 'Verifikasi gagal: $e');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('OmniMesh'),
      actions: [
        IconButton(
          tooltip: 'Sinkronkan',
          onPressed: syncing ? null : _sync,
          icon: const Icon(Icons.sync),
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Halo, ${widget.name}',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 6),
        SelectableText(
          'Account ID: ${widget.accountId}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 18),
        Card(
          child: ListTile(
            leading: const Icon(Icons.lock_outline),
            title: const Text('Identitas kriptografi siap'),
            subtitle: const Text(
              'Signal Protocol PQXDH dan Double Ratchet aktif untuk klien native; cocokkan fingerprint kontak sebelum sesi.',
            ),
          ),
        ),
        if (widget.phone != null && widget.phone!.isNotEmpty)
          Card(
            child: ListTile(
              leading: const Icon(Icons.phone_android),
              title: Text(widget.phone!),
              subtitle: const Text(
                'Verifikasi nomor memakai OTP provider yang dikonfigurasi server.',
              ),
              trailing: TextButton(
                onPressed: _verifyPhone,
                child: const Text('Verifikasi'),
              ),
            ),
          ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Chat Signal',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _peerId,
                  decoration: const InputDecoration(
                    labelText: 'Account ID kontak',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: _startSignalSession,
                  child: const Text('Ambil pre-key dan verifikasi fingerprint'),
                ),
                for (final line in _chat)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Text(line),
                  ),
                TextField(
                  controller: _message,
                  decoration: const InputDecoration(
                    labelText: 'Pesan',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: _sendSignalMessage,
                        child: const Text('Kirim terenkripsi'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: _loadEncryptedInbox,
                      child: const Text('Muat pesan'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.outbox_outlined),
            title: const Text('Outbox lokal'),
            subtitle: Text(
              '$queued pesan menunggu pengiriman/sinkronisasi. Status: QUEUED_LOCAL → RELAYED_MESH (opsional) → SENT_SERVER → DELIVERED → READ.',
            ),
            trailing: syncing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : TextButton(onPressed: _sync, child: const Text('Sync')),
          ),
        ),
        if (status != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(status!),
          ),
        const SizedBox(height: 18),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: Icon(
                  nearbyStarted
                      ? Icons.bluetooth_connected
                      : Icons.bluetooth_searching,
                ),
                title: const Text('Peer lokal (foreground)'),
                subtitle: Text(
                  nearbyStarted
                      ? '${nearby.connectedPeers.length} peer terverifikasi tersambung. Bandingkan PIN sebelum mengirim.'
                      : 'Izin BLE dan jaringan lokal diminta saat diaktifkan.',
                ),
                trailing: FilledButton.tonal(
                  onPressed: _toggleNearby,
                  child: Text(nearbyStarted ? 'Matikan' : 'Aktifkan'),
                ),
              ),
              if (nearbyStarted)
                StreamBuilder<List<Peer>>(
                  stream: nearby.peers,
                  initialData: const [],
                  builder: (context, snapshot) {
                    final peers = (snapshot.data ?? const <Peer>[])
                        .where(
                          (peer) =>
                              peer.metadata['account_id'] != widget.accountId,
                        )
                        .toList();
                    if (peers.isEmpty) {
                      return const ListTile(
                        title: Text('Mencari peer di sekitar…'),
                      );
                    }
                    return Column(
                      children: peers
                          .map(
                            (peer) => ListTile(
                              leading: const Icon(Icons.person_search),
                              title: Text(peer.displayName),
                              subtitle: Text(
                                'ID: ${peer.metadata['account_id'] ?? 'tidak tersedia'}',
                              ),
                              trailing: TextButton(
                                onPressed: () => _connectPeer(peer),
                                child: const Text('Sambungkan'),
                              ),
                            ),
                          )
                          .toList(),
                    );
                  },
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const Text('Percakapan', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Text(
              'Belum ada kontak. Tambahkan kontak lewat pertukaran QR (account ID + fingerprint kunci publik); verifikasi identitas sebelum sesi Signal diaktifkan.',
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Mode transport: online WebSocket/sync batch; adaptor peer nearby tersedia sebagai prototipe foreground dengan PIN/SAS. Relay multi-hop hanya untuk envelope terenkripsi dengan TTL/hop limit.',
            ),
          ),
        ),
      ],
    ),
  );
}
