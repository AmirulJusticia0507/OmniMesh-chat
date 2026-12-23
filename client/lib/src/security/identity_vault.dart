import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:libsignal/libsignal.dart';

class IdentityVault {
  static const _identityKey = 'signal_identity_v1';
  static const _preKeyBundleKey = 'signal_prekey_bundle_v1';
  static const _accountKey = 'account_id';
  static const _tokenKey = 'access_token';
  static const _nameKey = 'display_name';
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  Future<IdentityKeyPair> loadOrCreateIdentity() async {
    final encoded = await _storage.read(key: _identityKey);
    if (encoded != null) {
      return IdentityKeyPair.deserialize(
        bytes: base64Url.decode(base64Url.normalize(encoded)),
      );
    }
    final identity = IdentityKeyPair.generate();
    await _storage.write(
      key: _identityKey,
      value: base64UrlEncode(identity.serialize()).replaceAll('=', ''),
    );
    return identity;
  }

  Future<void> saveAccountId(String id) =>
      _storage.write(key: _accountKey, value: id);
  Future<String?> accountId() => _storage.read(key: _accountKey);
  Future<void> saveAccount({
    required String id,
    required String token,
    required String name,
  }) async {
    await _storage.write(key: _accountKey, value: id);
    await _storage.write(key: _tokenKey, value: token);
    await _storage.write(key: _nameKey, value: name);
  }

  Future<void> savePhoneNumber(String phone) =>
      _storage.write(key: 'phone_number', value: phone);
  Future<String?> phoneNumber() => _storage.read(key: 'phone_number');
  Future<String?> accessToken() => _storage.read(key: _tokenKey);
  Future<String?> displayName() => _storage.read(key: _nameKey);
  Future<String> preparePublicPreKeyBundle(IdentityKeyPair identity) async {
    final saved = await _storage.read(key: _preKeyBundleKey);
    if (saved != null) {
      final bundle =
          (jsonDecode(saved) as Map<String, dynamic>)['bundle']
              as Map<String, dynamic>;
      if (bundle['identity_key'] == _encode(identity.publicKey)) {
        return jsonEncode(bundle);
      }
      await _storage.delete(key: _preKeyBundleKey);
    }

    const signedPreKeyId = 1;
    const kyberPreKeyId = 1;
    const oneTimePreKeyCount = 50;
    final timestamp = BigInt.from(DateTime.now().millisecondsSinceEpoch);

    final signedPrivateKey = PrivateKey.generate();
    final signedPublicKey = signedPrivateKey.getPublicKey();
    final signedSignature = identity.sign(
      message: signedPublicKey.serialize().toList(),
    );
    final signedPreKey = SignedPreKeyRecord(
      id: signedPreKeyId,
      timestamp: timestamp,
      publicKey: signedPublicKey,
      privateKey: signedPrivateKey,
      signature: signedSignature.toList(),
    );

    final kyberPair = KyberKeyPair.generate();
    final kyberPublicBytes = kyberPair.getPublicKey().serialize();
    final kyberSignature = identity.sign(message: kyberPublicBytes.toList());
    final kyberPreKey = KyberPreKeyRecord.create(
      id: kyberPreKeyId,
      timestamp: timestamp,
      keyPair: kyberPair,
      signature: kyberSignature.toList(),
    );

    final privateOneTimeRecords = <String, String>{};
    final publicOneTimeKeys = <Map<String, Object>>[];
    for (var id = 1; id <= oneTimePreKeyCount; id++) {
      final privateKey = PrivateKey.generate();
      final record = PreKeyRecord(
        id: id,
        publicKey: privateKey.getPublicKey(),
        privateKey: privateKey,
      );
      privateOneTimeRecords['$id'] = _encode(record.serialize());
      publicOneTimeKeys.add({
        'id': id,
        'public_key': _encode(record.publicKey()),
      });
    }

    final bundle = <String, Object>{
      'version': 1,
      'protocol': 'signal-libsignal-pqxdh',
      'registration_id': Random.secure().nextInt(16383) + 1,
      'device_id': 1,
      'identity_key': _encode(identity.publicKey),
      'signed_pre_key': {
        'id': signedPreKeyId,
        'public_key': _encode(signedPreKey.publicKey()),
        'signature': _encode(signedPreKey.signature()),
        'timestamp': timestamp.toInt(),
      },
      'kyber_pre_key': {
        'id': kyberPreKeyId,
        'public_key': _encode(kyberPreKey.getPublicKey().serialize()),
        'signature': _encode(kyberPreKey.signature()),
        'timestamp': timestamp.toInt(),
      },
      'one_time_pre_keys': publicOneTimeKeys,
    };
    final value = jsonEncode({
      'bundle': bundle,
      'signed_pre_key_record': _encode(signedPreKey.serialize()),
      'kyber_pre_key_record': _encode(kyberPreKey.serialize()),
      'one_time_pre_key_records': privateOneTimeRecords,
    });
    await _storage.write(key: _preKeyBundleKey, value: value);
    return jsonEncode(bundle);
  }

  Future<SignedPreKeyRecord> loadSignedPreKeyRecord() async {
    final records = await _privatePreKeyRecords();
    return SignedPreKeyRecord.deserialize(
      bytes: decodeKey(records['signed_pre_key_record'] as String),
    );
  }

  Future<KyberPreKeyRecord> loadKyberPreKeyRecord() async {
    final records = await _privatePreKeyRecords();
    return KyberPreKeyRecord.deserialize(
      bytes: decodeKey(records['kyber_pre_key_record'] as String),
    );
  }

  Future<PreKeyRecord?> loadOneTimePreKeyRecord(int id) async {
    final records = await _privatePreKeyRecords();
    final keys = records['one_time_pre_key_records'] as Map<String, dynamic>;
    final encoded = keys['$id'] as String?;
    return encoded == null
        ? null
        : PreKeyRecord.deserialize(bytes: decodeKey(encoded));
  }

  Future<Map<String, dynamic>> _privatePreKeyRecords() async {
    final saved = await _storage.read(key: _preKeyBundleKey);
    if (saved == null) throw StateError('Signal pre-key records are missing');
    return jsonDecode(saved) as Map<String, dynamic>;
  }

  String _encode(List<int> bytes) => base64UrlEncode(bytes).replaceAll('=', '');

  Uint8List decodeKey(String value) =>
      base64Url.decode(base64Url.normalize(value));
}
