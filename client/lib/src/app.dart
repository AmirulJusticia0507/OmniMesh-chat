import 'package:flutter/material.dart';
import 'package:libsignal/libsignal.dart';

import 'data/local_database.dart';
import 'data/messenger_api.dart';
import 'security/identity_vault.dart';

class OmniMeshApp extends StatefulWidget {
  const OmniMeshApp({super.key, required this.database, required this.vault});
  final LocalDatabase database;
  final IdentityVault vault;
  @override
  State<OmniMeshApp> createState() => _OmniMeshAppState();
}

class _OmniMeshAppState extends State<OmniMeshApp> {
  late final MessengerApi api = MessengerApi(widget.database);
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
            onNewMessage: (_) async {
              try {
                await api.fetchPending();
              } catch (_) {}
            },
          );
          await api.syncOutbox();
          await api.fetchPending();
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
      await widget.api.register(
        displayName: name.text.trim(),
        phone: phone.text.trim(),
        publicKeyBundle: widget.vault.publicKeyBundle(identity),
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
    this.phone,
  });
  final String name;
  final String? phone;
  final MessengerApi api;
  final LocalDatabase database;
  final String accountId;
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int queued = 0;
  bool syncing = false;
  String? status;

  @override
  void initState() {
    super.initState();
    _refresh();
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
      await widget.api.syncOutbox();
      String? cursor;
      do {
        cursor = await widget.api.fetchPending(cursor: cursor);
      } while (cursor != null);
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
              'Signal Protocol dipilih. Chat E2EE aktif menunggu penerbitan pre-key, sesi Double Ratchet persisten, dan review keamanan.',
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
        const Text('Percakapan', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Text(
              'Belum ada kontak. Tambahkan kontak lewat pertukaran QR (account ID + fingerprint kunci publik) setelah pre-key bundle dan verifikasi fingerprint tersedia.',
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
