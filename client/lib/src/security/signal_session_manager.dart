import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:libsignal/libsignal.dart';

import 'identity_vault.dart';

/// Persists all mutable Signal protocol state as one secure-storage value.
/// Operations are serialized so a Double Ratchet update cannot overwrite a
/// concurrent update. The protocol library remains responsible for the crypto.
class SignalSessionManager {
  SignalSessionManager(this.vault);

  final IdentityVault vault;
  Future<void> _tail = Future<void>.value();

  Future<T> _serialized<T>(Future<T> Function() action) async {
    final previous = _tail;
    final done = Completer<void>();
    _tail = done.future;
    await previous;
    try {
      return await action();
    } finally {
      done.complete();
    }
  }

  Future<_ProtocolState> _load() async {
    final encoded = await vault.readProtocolState();
    final state = encoded == null
        ? _ProtocolState.empty()
        : _ProtocolState.fromJson(jsonDecode(encoded) as Map<String, dynamic>);
    return state;
  }

  Future<void> _save(_ProtocolState state) =>
      vault.writeProtocolState(jsonEncode(state.toJson()));

  Future<String> fingerprint(
    String remoteName,
    List<int> remoteIdentityKey,
  ) async {
    final localName = await vault.accountId();
    if (localName == null) throw StateError('Local account is missing');
    final localIdentity = await vault.loadOrCreateIdentity();
    return Fingerprint(
      iterations: 5200,
      version: 1,
      localIdentifier: utf8.encode(localName),
      localPublicKey: localIdentity.publicKey,
      remoteIdentifier: utf8.encode(remoteName),
      remotePublicKey: remoteIdentityKey,
    ).displayString();
  }

  Future<String> encrypt({
    required String remoteName,
    int remoteDeviceId = 1,
    required String plaintext,
  }) => _serialized(() async {
    final localName = await _localName();
    final identity = await vault.loadOrCreateIdentity();
    final state = await _load();
    final result = await messageEncryptWithCallbacks(
      remoteName: remoteName,
      remoteDeviceId: remoteDeviceId,
      localName: localName,
      localDeviceId: 1,
      plaintext: utf8.encode(plaintext),
      loadSession: (name, device) async => state.sessions[_key(name, device)],
      storeSession: (name, device, record) async =>
          state.sessions[_key(name, device)] = record,
      getIdentityKeyPair: identity.serialize,
      getLocalRegistrationId: vault.registrationId,
      saveIdentity: (name, device, key) async =>
          state.identities[_key(name, device)] = key,
      getIdentity: (name, device) async => state.identities[_key(name, device)],
    );
    await _save(state);
    final envelope = Uint8List(1 + result.ciphertext.length)
      ..[0] = result.messageType
      ..setRange(1, 1 + result.ciphertext.length, result.ciphertext);
    return base64UrlEncode(envelope).replaceAll('=', '');
  });

  Future<String> decrypt({
    required String remoteName,
    int remoteDeviceId = 1,
    required String encodedEnvelope,
  }) => _serialized(() async {
    final localName = await _localName();
    final identity = await vault.loadOrCreateIdentity();
    final envelope = base64Url.decode(base64Url.normalize(encodedEnvelope));
    if (envelope.length < 2) {
      throw const FormatException('Invalid Signal envelope');
    }
    final type = envelope[0];
    final ciphertext = envelope.sublist(1);
    final state = await _load();
    Future<Uint8List?> loadSession(String name, int device) async =>
        state.sessions[_key(name, device)];
    Future<void> storeSession(String name, int device, Uint8List record) async {
      state.sessions[_key(name, device)] = record;
    }

    Future<Uint8List?> getIdentity(String name, int device) async =>
        state.identities[_key(name, device)];
    Future<void> saveIdentity(String name, int device, Uint8List key) async {
      state.identities[_key(name, device)] = key;
    }

    late Uint8List plaintext;
    if (type == 3) {
      plaintext = await messageDecryptPrekeyWithCallbacks(
        remoteName: remoteName,
        remoteDeviceId: remoteDeviceId,
        localName: localName,
        localDeviceId: 1,
        ciphertext: ciphertext,
        loadSession: loadSession,
        storeSession: storeSession,
        getIdentityKeyPair: identity.serialize,
        getLocalRegistrationId: vault.registrationId,
        saveIdentity: saveIdentity,
        getIdentity: getIdentity,
        loadSignedPreKey: (id) async {
          final record = await vault.loadSignedPreKeyRecord();
          return record.id() == id ? record.serialize() : null;
        },
        loadPreKey: (id) async =>
            _decode(await vault.loadOneTimePreKeyRecordEncoded(id)),
        removePreKey: (id) async => state.oneTimePreKeys['$id'] = 'consumed',
        loadKyberPreKey: (id) async {
          final record = await vault.loadKyberPreKeyRecord();
          return record.id() == id ? record.serialize() : null;
        },
        markKyberPreKeyUsed: (kyberId, signedId, baseKey) async {
          final marker = '$kyberId:$signedId:${base64UrlEncode(baseKey)}';
          if (state.usedKyberAgreements.contains(marker)) return false;
          state.usedKyberAgreements.add(marker);
          return true;
        },
      );
    } else if (type == 1) {
      plaintext = await messageDecryptSignalWithCallbacks(
        remoteName: remoteName,
        remoteDeviceId: remoteDeviceId,
        localName: localName,
        localDeviceId: 1,
        ciphertext: ciphertext,
        loadSession: loadSession,
        storeSession: storeSession,
        getIdentityKeyPair: identity.serialize,
        getLocalRegistrationId: vault.registrationId,
        saveIdentity: saveIdentity,
        getIdentity: getIdentity,
      );
    } else {
      throw const FormatException('Unknown Signal message type');
    }
    await _save(state);
    for (final id in state.oneTimePreKeys.keys) {
      await vault.removeOneTimePreKeyRecord(int.parse(id));
    }
    state.oneTimePreKeys.clear();
    await _save(state);
    return utf8.decode(plaintext, allowMalformed: false);
  });

  Future<String> displayFingerprint(String remoteId, String remotePublicKey) =>
      fingerprint(remoteId, _decode(remotePublicKey));

  Future<void> establishSession({
    required String remoteId,
    required Map<String, dynamic> bundle,
    required String expectedFingerprint,
  }) => _serialized(() async {
    final remoteIdentity = _decode(bundle['identity_key'] as String);
    final actualFingerprint = await fingerprint(remoteId, remoteIdentity);
    if (actualFingerprint.replaceAll(' ', '') !=
        expectedFingerprint.replaceAll(' ', '')) {
      throw StateError('Fingerprint tidak cocok dengan verifikasi manual');
    }
    final stateBefore = await _load();
    final trusted = stateBefore.identities[_key(remoteId, 1)];
    if (trusted != null &&
        base64UrlEncode(trusted) != base64UrlEncode(remoteIdentity)) {
      throw StateError(
        'Kunci identitas kontak berubah; hentikan dan verifikasi ulang',
      );
    }
    final localName = await _localName();
    final oneTime = bundle['one_time_pre_keys'] as List<dynamic>;
    final selected = oneTime.isEmpty
        ? null
        : oneTime.first as Map<String, dynamic>;
    final signed = bundle['signed_pre_key'] as Map<String, dynamic>;
    final kyber = bundle['kyber_pre_key'] as Map<String, dynamic>;
    final parsed = PreKeyBundle(
      registrationId: bundle['registration_id'] as int,
      deviceId: bundle['device_id'] as int,
      preKeyId: selected?['id'] as int?,
      preKeyPublic: selected == null
          ? null
          : _decode(selected['public_key'] as String),
      signedPreKeyId: signed['id'] as int,
      signedPreKeyPublic: _decode(signed['public_key'] as String),
      signedPreKeySignature: _decode(signed['signature'] as String),
      identityKey: remoteIdentity,
      kyberPreKeyId: kyber['id'] as int,
      kyberPreKeyPublic: _decode(kyber['public_key'] as String),
      kyberPreKeySignature: _decode(kyber['signature'] as String),
    );
    final identity = await vault.loadOrCreateIdentity();
    final state = await _load();
    await processPrekeyBundleWithCallbacks(
      remoteName: remoteId,
      remoteDeviceId: parsed.deviceId(),
      localName: localName,
      localDeviceId: 1,
      bundle: parsed,
      loadSession: (name, device) async => state.sessions[_key(name, device)],
      storeSession: (name, device, record) async =>
          state.sessions[_key(name, device)] = record,
      getIdentityKeyPair: identity.serialize,
      getLocalRegistrationId: vault.registrationId,
      saveIdentity: (name, device, key) async =>
          state.identities[_key(name, device)] = key,
      getIdentity: (name, device) async => state.identities[_key(name, device)],
    );
    state.identities[_key(remoteId, parsed.deviceId())] = remoteIdentity;
    await _save(state);
  });

  Future<String> _localName() async =>
      await vault.accountId() ?? (throw StateError('Local account is missing'));

  String _key(String name, int deviceId) => '$name:$deviceId';

  Uint8List _decode(String value) =>
      base64Url.decode(base64Url.normalize(value));
}

class _ProtocolState {
  _ProtocolState(
    this.sessions,
    this.identities,
    this.oneTimePreKeys,
    this.usedKyberAgreements,
  );

  factory _ProtocolState.empty() => _ProtocolState({}, {}, {}, <String>{});

  factory _ProtocolState.fromJson(Map<String, dynamic> json) => _ProtocolState(
    (json['sessions'] as Map<String, dynamic>? ?? {}).map(
      (key, value) => MapEntry(key, _decode(value as String)),
    ),
    (json['identities'] as Map<String, dynamic>? ?? {}).map(
      (key, value) => MapEntry(key, _decode(value as String)),
    ),
    Map<String, String>.from(
      json['one_time_pre_keys'] as Map<String, dynamic>? ?? {},
    ),
    Set<String>.from(
      json['used_kyber_agreements'] as List<dynamic>? ?? const [],
    ),
  );

  final Map<String, Uint8List> sessions;
  final Map<String, Uint8List> identities;
  final Map<String, String> oneTimePreKeys;
  final Set<String> usedKyberAgreements;

  Map<String, Object> toJson() => {
    'sessions': sessions.map((key, value) => MapEntry(key, _encode(value))),
    'identities': identities.map((key, value) => MapEntry(key, _encode(value))),
    'one_time_pre_keys': oneTimePreKeys,
    'used_kyber_agreements': usedKyberAgreements.toList(),
  };

  static String _encode(List<int> bytes) =>
      base64UrlEncode(bytes).replaceAll('=', '');
  static Uint8List _decode(String value) =>
      base64Url.decode(base64Url.normalize(value));
}
