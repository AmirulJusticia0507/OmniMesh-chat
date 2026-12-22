import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:libsignal/libsignal.dart';

class IdentityVault {
  static const _identityKey = 'signal_identity_v1';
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
  String publicKeyBundle(IdentityKeyPair identity) => jsonEncode({
    'version': 1,
    'protocol': 'signal-libsignal',
    'identity_key': base64UrlEncode(identity.publicKey).replaceAll('=', ''),
  });

  Uint8List decodeKey(String value) =>
      base64Url.decode(base64Url.normalize(value));
}
