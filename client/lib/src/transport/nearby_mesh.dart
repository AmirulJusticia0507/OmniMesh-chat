import 'dart:async';
import 'dart:convert';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:nearby/nearby.dart';
import 'package:permission_handler/permission_handler.dart';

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
  bool get isValid {
    if (!_isUuid(packetId) || !_isUuid(targetId) || remainingHops < 0 ||
        remainingHops > 5 || expiresAt.isBefore(DateTime.now()) ||
        expiresAt.isAfter(DateTime.now().add(const Duration(hours: 48)))) {
      return false;
    }
    try {
      final bytes = base64Url.decode(base64Url.normalize(ciphertext));
      return bytes.isNotEmpty && bytes.length <= 256 * 1024;
    } on FormatException {
      return false;
    }
  }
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
      final envelope = MeshEnvelope(
        packetId: raw['packet_id'] as String,
        targetId: raw['target_id'] as String,
        ciphertext: raw['ciphertext'] as String,
        remainingHops: raw['remaining_hops'] as int,
        expiresAt: DateTime.parse(raw['expires_at'] as String),
      );
      return envelope.isValid ? envelope : null;
    } catch (_) {
      return null;
    }
  }
}

bool _isUuid(String value) => RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
).hasMatch(value);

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
  final Set<String> _verifiedPeers = <String>{};
  Stream<MeshEnvelope> get envelopes => _envelopes.stream;
  Stream<ConnectionRequest> get connectionRequests =>
      service.connectionRequestsStream;
  Stream<List<Peer>> get peers => service.discoveredPeersStream;
  List<Peer> get connectedPeers => service.connectedPeers
      .where((peer) => _verifiedPeers.contains(peer.id))
      .toList(growable: false);
  bool get isAdvertising => service.isAdvertising;
  StreamSubscription? _payloadSub;
  StreamSubscription? _peersSub;
  StreamSubscription? _stateSub;

  Future<void> start() async {
    if (service.isAdvertising && service.isDiscovering) return;
    await _requestRuntimePermissions();
    _payloadSub ??= service.payloadReceivedStream.listen((payload) {
      unawaited(_handlePayload(payload));
    });
    _peersSub ??= service.discoveredPeersStream.listen((_) {
      unawaited(forwardAvailable());
    });
    _stateSub ??= service.peerStateStream.listen((update) {
      if (update.state == PeerConnectionState.disconnected) {
        _verifiedPeers.remove(update.peer.id);
      }
      if (update.state == PeerConnectionState.connected &&
          _verifiedPeers.contains(update.peer.id)) {
        unawaited(forwardAvailable());
      }
    });
    await service.startAdvertising(
      options: AdvertisingOptions(
        serviceId: 'omnimchat',
        strategy: DiscoveryStrategy.hybrid,
        securityMode: SecurityMode.pinVerification,
        metadata: {'account_id': accountId},
      ),
    );
    try {
      await service.startDiscovery(
        options: const DiscoveryOptions(
          serviceId: 'omnimchat',
          strategy: DiscoveryStrategy.hybrid,
        ),
      );
    } catch (_) {
      await service.stopAdvertising();
      rethrow;
    }
  }

  Future<void> _requestRuntimePermissions() async {
    if (kIsWeb) {
      throw const NearbyPermissionException(
        'Nearby transport is unavailable on web.',
      );
    }
    final permissions = <Permission>[
      Permission.bluetoothScan,
      Permission.bluetoothAdvertise,
      Permission.bluetoothConnect,
    ];
    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = await DeviceInfoPlugin().androidInfo;
      if (android.version.sdkInt <= 30) {
        permissions.add(Permission.locationWhenInUse);
      } else if (android.version.sdkInt >= 33) {
        permissions.add(Permission.nearbyWifiDevices);
      }
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      permissions
        ..clear()
        ..add(Permission.bluetooth);
    } else {
      throw const NearbyPermissionException(
        'Nearby transport only supports Android and iOS.',
      );
    }
    final result = await permissions.request();
    final denied = result.entries
        .where((entry) => !entry.value.isGranted && !entry.value.isLimited)
        .map((entry) => entry.key.toString())
        .toList();
    if (denied.isNotEmpty) {
      throw NearbyPermissionException(
        'Required permissions denied: ${denied.join(', ')}',
      );
    }
  }

  Future<void> _handlePayload(NearbyPayload payload) async {
    final peerId = payload.peerId;
    if (peerId == null ||
        !_verifiedPeers.contains(peerId) ||
        payload.type != PayloadType.bytes ||
        payload.bytes == null) {
      return;
    }
    MeshEnvelope? envelope;
    try {
      envelope = MeshEnvelope.parse(jsonDecode(utf8.decode(payload.bytes!)));
    } catch (_) {
      return;
    }
    if (envelope == null || envelope.expiresAt.isBefore(DateTime.now())) return;
    if (envelope.targetId == accountId) {
      final isNew = await database.storeRelay(
        packetId: envelope.packetId,
        targetId: envelope.targetId,
        encryptedPayload: jsonEncode(envelope.toJson()),
        remainingHops: envelope.remainingHops,
        expiresAt: envelope.expiresAt,
      );
      if (isNew) {
        await database.deleteRelay(envelope.packetId);
        _envelopes.add(envelope);
      }
      return;
    }
    if (envelope.remainingHops <= 0) return;
    final stored = await database.storeRelay(
      packetId: envelope.packetId,
      targetId: envelope.targetId,
      encryptedPayload: jsonEncode(envelope.toJson()),
      remainingHops: envelope.remainingHops,
      expiresAt: envelope.expiresAt,
    );
    if (!stored) return;
    await forwardAvailable();
  }

  Future<bool> acceptAfterPinCheck(
    ConnectionRequest request,
    String userEnteredPin,
  ) async {
    if (userEnteredPin.trim() != request.authenticationPin) {
      await service.rejectConnection(
        request.peer.id,
        reason: 'SAS verification failed',
      );
      return false;
    }
    await service.acceptConnection(request.peer.id);
    _verifiedPeers.add(request.peer.id);
    unawaited(forwardAvailable());
    return true;
  }

  Future<bool> connectPeer(
    Peer peer, {
    required Future<String?> Function(String expectedPin) confirmPin,
  }) async {
    final pin = Completer<String>();
    final subscription = service.peerStateStream.listen((update) {
      if (update.peer.id == peer.id &&
          update.sasPin != null &&
          !pin.isCompleted) {
        pin.complete(update.sasPin!);
      }
    });
    try {
      final connecting = service.requestConnection(
        peer,
        timeout: const Duration(minutes: 2),
      );
      unawaited(
        connecting.then<void>(
          (_) {},
          onError: (Object error, StackTrace stackTrace) {
            if (!pin.isCompleted) pin.completeError(error, stackTrace);
          },
        ),
      );
      final expected = await pin.future.timeout(const Duration(minutes: 2));
      final entered = await confirmPin(expected);
      if (entered != expected) {
        await service.disconnectPeer(
          peer.id,
          reason: 'SAS verification failed',
        );
        return false;
      }
      if (!await connecting) return false;
      _verifiedPeers.add(peer.id);
      await forwardAvailable();
      return true;
    } catch (_) {
      await service.disconnectPeer(peer.id, reason: 'SAS verification failed');
      rethrow;
    } finally {
      await subscription.cancel();
    }
  }

  Future<void> send(String peerId, MeshEnvelope envelope) async {
    if (!envelope.isValid) throw ArgumentError('Invalid mesh envelope');
    if (!_verifiedPeers.contains(peerId)) {
      throw StateError('Peer SAS has not been verified');
    }
    if (envelope.expiresAt.isBefore(DateTime.now())) {
      throw StateError('Envelope expired');
    }
    if (envelope.remainingHops <= 0) {
      throw StateError('Relay hop limit reached');
    }
    final stored = await database.storeRelay(
      packetId: envelope.packetId,
      targetId: envelope.targetId,
      encryptedPayload: jsonEncode(envelope.toJson()),
      remainingHops: envelope.remainingHops,
      expiresAt: envelope.expiresAt,
    );
    if (!stored) throw StateError('Relay packet was already handled');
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
      final targetPeer = service.connectedPeers
          .where((peer) => _verifiedPeers.contains(peer.id))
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
      final relays = connectedPeers;
      if (relays.isEmpty || envelope.remainingHops <= 1) {
        if (envelope.remainingHops <= 1) {
          await database.deleteRelay(packet.packetId);
        }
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
        final bytes = Uint8List.fromList(utf8.encode(jsonEncode(hop.toJson())));
        for (final peer in relays) {
          await service.sendBytes(peer.id, bytes);
        }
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

  Future<void> stop() async {
    await service.stopDiscovery();
    await service.stopAdvertising();
    await service.disconnectAll(reason: 'Nearby transport stopped');
    _verifiedPeers.clear();
  }

  Future<void> dispose() async {
    await _payloadSub?.cancel();
    await _peersSub?.cancel();
    await _stateSub?.cancel();
    await service.dispose();
    await _envelopes.close();
  }
}

class NearbyPermissionException implements Exception {
  const NearbyPermissionException(this.message);
  final String message;
  @override
  String toString() => message;
}

class _AsyncLock {
  Future<void> _tail = Future<void>.value();
  Future<void> synchronized(Future<void> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.catchError((Object _) {});
    return result;
  }
}
