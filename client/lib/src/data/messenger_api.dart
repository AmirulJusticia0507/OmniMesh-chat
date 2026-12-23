import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

import 'local_database.dart';
import '../security/signal_session_manager.dart';

class MessengerApi {
  MessengerApi(
    this.database, {
    this.baseUrl = const String.fromEnvironment(
      'OMNIMESH_API_URL',
      defaultValue: 'http://10.0.2.2:8080',
    ),
  });
  final LocalDatabase database;
  final String baseUrl;
  String? token;
  String? userId;
  WebSocketChannel? _socket;
  StreamSubscription? _socketSub;
  Timer? _retryTimer;
  int _retry = 0;
  bool _disposed = false;
  void Function(String)? _onNewMessage;
  Future<void>? _syncTail;

  Uri get _base => Uri.parse(baseUrl);
  Map<String, String> get _headers => {
    'Content-Type': 'application/json',
    if (token != null) 'Authorization': 'Bearer $token',
  };

  void restore({required String accountId, required String? token}) {
    userId = accountId;
    this.token = token;
    _disposed = false;
  }

  Future<void> register({
    required String displayName,
    required String phone,
    required String publicKeyBundle,
  }) async {
    final response = await http.post(
      _base.resolve('/api/v1/users'),
      headers: _headers,
      body: jsonEncode({
        'display_name': displayName,
        if (phone.isNotEmpty) 'phone_number': phone,
        'public_key_bundle': jsonDecode(publicKeyBundle),
      }),
    );
    if (response.statusCode != 201) throw ApiException.fromResponse(response);
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    token = body['access_token'] as String;
    userId = (body['user'] as Map<String, dynamic>)['user_id'] as String;
    _disposed = false;
  }

  Future<void> publishPreKeyBundle(String publicBundleJson) async {
    if (token == null) throw StateError('Register or restore a session first');
    final response = await http.put(
      _base.resolve('/api/v1/users/me/prekeys'),
      headers: _headers,
      body: publicBundleJson,
    );
    if (response.statusCode != 204) throw ApiException.fromResponse(response);
  }

  Future<Map<String, dynamic>> fetchPreKeyBundle(String recipientId) async {
    if (token == null) throw StateError('Register or restore a session first');
    final response = await http.get(
      _base.resolve('/api/v1/users/$recipientId/prekey-bundle'),
      headers: _headers,
    );
    if (response.statusCode != 200) throw ApiException.fromResponse(response);
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<void> connect({required void Function(String) onNewMessage}) async {
    if (token == null) throw StateError('Register or restore a session first');
    _disposed = false;
    _onNewMessage = onNewMessage;
    _retryTimer?.cancel();
    await _socketSub?.cancel();
    await _socket?.sink.close();
    final wsUri = _base.replace(
      scheme: _base.scheme == 'https' ? 'wss' : 'ws',
      path: '/api/v1/ws',
    );
    final socket = WebSocketChannel.connect(
      wsUri,
      protocols: ['omnimchat.auth.$token', 'omnimchat.v1'],
    );
    _socket = socket;
    try {
      await socket.ready;
    } catch (_) {
      _scheduleReconnect();
      rethrow;
    }
    _retry = 0;
    _socketSub = socket.stream.listen(
      (raw) {
        try {
          final frame = jsonDecode(raw as String) as Map<String, dynamic>;
          if (frame['type'] == 'message.new') {
            final message = frame['message'] as Map<String, dynamic>;
            final id = message['id'] as String;
            unawaited(
              syncIncoming(message)
                  .then((_) => _onNewMessage?.call(id), onError: (Object _) {}),
            );
          }
        } catch (_) {
          // Ignore malformed frames; the next pending sync recovers state.
        }
      },
      onDone: _scheduleReconnect,
      onError: (_) => _scheduleReconnect(),
    );
    // Resynchronise after every successful (re)connect.
    unawaited(syncAll().catchError((Object _) {}));
  }

  /// Serialises outbox/pending sync so reconnect and WebSocket events do not
  /// race and acknowledge messages twice.
  Future<void> syncAll() {
    final next = (_syncTail ?? Future<void>.value()).then((_) async {
      await syncOutbox();
      String? cursor;
      do {
        cursor = await fetchPending(cursor: cursor);
      } while (cursor != null);
    });
    _syncTail = next.catchError((Object _) {});
    return next;
  }

  Future<void> syncIncoming(Map<String, dynamic> m) async {
    final id = m['id'] as String;
    final existing = await database.messageById(id);
    if (existing == null) {
      await database.enqueue(
        id: id,
        senderId: m['sender_id'] as String,
        recipientId: m['recipient_id'] as String,
        ciphertext: m['ciphertext'] as String,
        cryptoVersion: m['crypto_version'] as int,
        createdAt: DateTime.parse(m['created_at'] as String),
        expiresAt: m['expires_at'] == null
            ? null
            : DateTime.parse(m['expires_at'] as String),
        status: 'DELIVERED',
      );
    }
    if (existing?.status != 'READ') {
      await _sendStatus(id, 'DELIVERED');
    }
  }

  Future<void> sendEncrypted({
    required SignalSessionManager signal,
    required String recipientId,
    required String plaintext,
  }) async {
    final senderId = userId;
    if (senderId == null) throw StateError('Account is not restored');
    final ciphertext = await signal.encrypt(
      remoteName: recipientId,
      plaintext: plaintext,
    );
    await database.enqueue(
      id: 'sig-${DateTime.now().microsecondsSinceEpoch}-$senderId',
      senderId: senderId,
      recipientId: recipientId,
      ciphertext: ciphertext,
      cryptoVersion: 2,
      createdAt: DateTime.now().toUtc(),
    );
    await syncOutbox();
  }

  Future<void> _sendStatus(String id, String status) async {
    if (token == null) return;
    final response = await http.post(
      _base.resolve('/api/v1/messages/$id/status'),
      headers: _headers,
      body: jsonEncode({'status': status}),
    );
    // 404 means the server already has a later status for this message.
    if (response.statusCode != 200 && response.statusCode != 404) {
      throw ApiException.fromResponse(response);
    }
  }

  Future<void> syncOutbox() async {
    if (token == null) return;
    final pending = await database.pendingOutbox();
    for (var i = 0; i < pending.length; i += 100) {
      final batch = pending
          .skip(i)
          .take(100)
          .map(
            (m) => {
              'id': m.id,
              'recipient_id': m.recipientId,
              'ciphertext': m.ciphertext,
              'crypto_version': m.cryptoVersion,
              'created_at': m.createdAt.toUtc().toIso8601String(),
              if (m.expiresAt != null)
                'expires_at': m.expiresAt!.toUtc().toIso8601String(),
            },
          )
          .toList();
      final response = await http.post(
        _base.resolve('/api/v1/messages/sync-batch'),
        headers: _headers,
        body: jsonEncode({'messages': batch}),
      );
      if (response.statusCode != 200) throw ApiException.fromResponse(response);
      for (final result in (jsonDecode(response.body)['results'] as List)) {
        final item = result as Map<String, dynamic>;
        if (item['result'] == 'accepted' || item['result'] == 'duplicate') {
          await database.updateStatus(
            item['message_id'] as String,
            'SENT_SERVER',
          );
        }
      }
    }
  }

  Future<void> requestPhoneVerification(String phone) async {
    final response = await http.post(
      _base.resolve('/api/v1/phone-verifications'),
      headers: _headers,
      body: jsonEncode({'phone_number': phone}),
    );
    if (response.statusCode != 202) throw ApiException.fromResponse(response);
  }

  Future<void> confirmPhoneVerification(String phone, String code) async {
    final response = await http.post(
      _base.resolve('/api/v1/phone-verifications/current/confirm'),
      headers: _headers,
      body: jsonEncode({'phone_number': phone, 'code': code}),
    );
    // Endpoint accepts the placeholder {id}; the server verifies ownership via token.
    if (response.statusCode != 200) throw ApiException.fromResponse(response);
  }

  Future<void> deleteAccount() async {
    final response = await http.delete(
      _base.resolve('/api/v1/users/me'),
      headers: _headers,
    );
    if (response.statusCode != 200) throw ApiException.fromResponse(response);
    await dispose();
  }

  Future<String?> fetchPending({String? cursor}) async {
    if (token == null) return null;
    final uri = _base
        .resolve('/api/v1/messages/pending')
        .replace(
          queryParameters: {
            'limit': '100',
            if (cursor != null && cursor.isNotEmpty) 'cursor': cursor,
          },
        );
    final response = await http.get(uri, headers: _headers);
    if (response.statusCode != 200) throw ApiException.fromResponse(response);
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    for (final raw in body['messages'] as List) {
      await syncIncoming(raw as Map<String, dynamic>);
    }
    final value = body['next_cursor'] as String?;
    return value == null || value.isEmpty ? null : value;
  }

  void _scheduleReconnect() {
    if (_disposed) return;
    _retryTimer?.cancel();
    if (token == null) return;
    final delay = Duration(seconds: (1 << _retry.clamp(0, 5)));
    _retry = (_retry + 1).clamp(0, 5);
    _retryTimer = Timer(delay, () async {
      try {
        await connect(onNewMessage: _onNewMessage ?? (_) {});
      } catch (_) {
        // connect() already scheduled the next retry when the handshake failed.
      }
    });
  }

  Future<void> dispose() async {
    _disposed = true;
    token = null;
    _retryTimer?.cancel();
    await _socketSub?.cancel();
    await _socket?.sink.close();
  }
}

class ApiException implements Exception {
  ApiException(this.status, this.message);
  final int status;
  final String message;
  static ApiException fromResponse(http.Response response) {
    try {
      return ApiException(
        response.statusCode,
        jsonDecode(response.body)['error']['message'] as String,
      );
    } catch (_) {
      return ApiException(response.statusCode, 'Request failed');
    }
  }

  @override
  String toString() => 'API $status: $message';
}
