import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:nearby/nearby.dart';

import '../data/local_database.dart';

class MeshEnvelope {
  const MeshEnvelope({
    required this.packetId,
    required this.targetId,
    required this.ciphertext,
    required this.remainingHops,
    required this.expiresAt,
  });
  final String packetId;
  final String targetId;
  final String ciphertext;
  final int remainingHops;
  final DateTime expiresAt;
  Map<String, Object> toJson() => {
    'packet_id': packetId,
    'target_id': targetId,
    'ciphertext': ciphertext,
    'remaining_hops': remainingHops,
    'expires_at': expiresAt.toUtc().toIso8601String(),
  };
  static MeshEnvelope? parse(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    try {
      return MeshEnvelope(
        packetId: raw['packet_id'] as String,
        targetId: raw['target_id'] as String,
        ciphertext: raw['ciphertext'] as String,
        remainingHops: raw['remaining_hops'] as int,
        expiresAt: DateTime.parse(raw['expires_at'] as String),
      );
    } catch (_) {
      return null;
    }
  }
}

/// Foreground peer transport. Incoming connection requests require a manual
/// short authentication string comparison before acceptance.
class NearbyMesh {
  NearbyMesh({
    required this.database,
    required this.accountId,
    required this.displayName,
  }) : service = NearbyService(
         localPeerId: accountId,
         localDisplayName: displayName,
       );
  final LocalDatabase database;
  final String accountId;
  final String displayName;
  final NearbyService service;
  final _envelopes = StreamController<MeshEnvelope>.broadcast();
  final _forwardLock = _AsyncLock();
  Stream<MeshEnvelope> get envelopes => _envelopes.stream;
  Stream<ConnectionRequest> get connectionRequests =>
      service.connectionRequestsStream;
  Stream<List<Peer>> get peers => service.discoveredPeersStream;
  StreamSubscription? _payloadSub;
  StreamSubscription? _peersSub;
  StreamSubscription? _stateSub;

  Future<void> start() async {
    await service.startAdvertising(
      options: AdvertisingOptions(
        serviceId: 'omnimchat',
        strategy: DiscoveryStrategy.hybrid,
        securityMode: SecurityMode.pinVerification,
        metadata: {'account_id': accountId},
      ),
    );
    await service.startDiscovery(
      options: const DiscoveryOptions(
        serviceId: 'omnimchat',
        strategy: DiscoveryStrategy.hybrid,
      ),
    );
    _payloadSub ??= service.payloadReceivedStream.listen((payload) {
      if (payload.type != PayloadType.bytes || payload.bytes == null) return;
      MeshEnvelope? envelope;
      try {
        envelope = MeshEnvelope.parse(jsonDecode(utf8.decode(payload.bytes!)));
      } catch (_) {
        return;
      }
      if (envelope == null || envelope.expiresAt.isBefore(DateTime.now())) {
        return;
      }
      if (envelope.targetId == accountId) {
        _envelopes.add(envelope);
        return;
      }
      if (envelope.remainingHops <= 0) return;
      unawaited(
        database.storeRelay(
          packetId: envelope.packetId,
          targetId: envelope.targetId,
          encryptedPayload: jsonEncode(envelope.toJson()),
          remainingHops: envelope.remainingHops,
          expiresAt: envelope.expiresAt,
        ),
      );
      unawaited(forwardAvailable());
    });
    _peersSub ??= service.discoveredPeersStream.listen(
      (_) => forwardAvailable(),
    );
    _stateSub ??= service.peerStateStream.listen((update) {
      if (update.state == PeerConnectionState.connected) {
        unawaited(forwardAvailable());
      }
    });
  }

  Future<bool> acceptAfterPinCheck(
    ConnectionRequest request,
    String userEnteredPin,
  ) async {
    if (userEnteredPin.trim() != request.authenticationPin) return false;
    await service.acceptConnection(request.peer.id);
    unawaited(forwardAvailable());
    return true;
  }

  Future<void> send(String peerId, MeshEnvelope envelope) async {
    if (envelope.expiresAt.isBefore(DateTime.now())) {
      throw StateError('Envelope expired');
    }
    if (envelope.remainingHops <= 0) {
      throw StateError('Relay hop limit reached');
    }
    await database.storeRelay(
      packetId: envelope.packetId,
      targetId: envelope.targetId,
      encryptedPayload: jsonEncode(envelope.toJson()),
      remainingHops: envelope.remainingHops,
      expiresAt: envelope.expiresAt,
    );
    final next = MeshEnvelope(
      packetId: envelope.packetId,
      targetId: envelope.targetId,
      ciphertext: envelope.ciphertext,
      remainingHops: envelope.remainingHops - 1,
      expiresAt: envelope.expiresAt,
    );
    await service.sendBytes(
      peerId,
      Uint8List.fromList(utf8.encode(jsonEncode(next.toJson()))),
    );
    await database.deleteRelay(envelope.packetId);
    await database.updateStatus(envelope.packetId, 'RELAYED_MESH');
    await database.setTransport(envelope.packetId, 'nearby');
  }

  Future<void> forwardAvailable() =>
      _forwardLock.synchronized(_forwardAvailable);
  Future<void> _forwardAvailable() async {
    final stored = await database.activeRelays();
    for (final packet in stored) {
      final envelope = MeshEnvelope.parse(jsonDecode(packet.encryptedPayload));
      if (envelope == null ||
          envelope.expiresAt.isBefore(DateTime.now()) ||
          envelope.remainingHops <= 0) {
        continue;
      }
      final targetPeer = service.discoveredPeers
          .where((peer) => peer.metadata['account_id'] == envelope.targetId)
          .firstOrNull;
      if (targetPeer != null && targetPeer.id != accountId) {
        final next = MeshEnvelope(
          packetId: envelope.packetId,
          targetId: envelope.targetId,
          ciphertext: envelope.ciphertext,
          remainingHops: envelope.remainingHops - 1,
          expiresAt: envelope.expiresAt,
        );
        try {
          await service.sendBytes(
            targetPeer.id,
            Uint8List.fromList(utf8.encode(jsonEncode(next.toJson()))),
          );
          if (next.remainingHops <= 0) {
            await database.deleteRelay(packet.packetId);
          } else {
            await database.decrementRelay(packet.packetId);
          }
        } catch (_) {
          /* Keep packet for a later connection attempt. */
        }
        continue;
      }
      // Broadcast the opaque envelope only to already authenticated sessions.
      if (service.connectedPeers.isEmpty) {
        continue;
      }
      final hop = MeshEnvelope(
        packetId: envelope.packetId,
        targetId: envelope.targetId,
        ciphertext: envelope.ciphertext,
        remainingHops: envelope.remainingHops - 1,
        expiresAt: envelope.expiresAt,
      );
      try {
        await service.sendBytesToAll(
          Uint8List.fromList(utf8.encode(jsonEncode(hop.toJson()))),
        );
        if (hop.remainingHops <= 0) {
          await database.deleteRelay(packet.packetId);
        } else {
          await database.decrementRelay(packet.packetId);
        }
      } catch (_) {
        /* A later discovery/session event retries the stored packet. */
      }
    }
  }

  Future<void> dispose() async {
    await _payloadSub?.cancel();
    await _peersSub?.cancel();
    await _stateSub?.cancel();
    await service.dispose();
    await _envelopes.close();
  }
}

class _AsyncLock {
  Future<void> _tail = Future<void>.value();
  Future<void> synchronized(Future<void> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.catchError((Object _) {});
    return result;
  }
}
