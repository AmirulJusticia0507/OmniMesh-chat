import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'local_database.g.dart';

const _statusIndex = <String, int>{
  'QUEUED_LOCAL': 0,
  'RELAYED_MESH': 1,
  'SENT_SERVER': 2,
  'DELIVERED': 3,
  'READ': 4,
};

class LocalMessages extends Table {
  TextColumn get id => text()();
  TextColumn get senderId => text()();
  TextColumn get recipientId => text()();
  TextColumn get ciphertext => text()();
  IntColumn get cryptoVersion => integer()();
  TextColumn get status => text().withDefault(const Constant('QUEUED_LOCAL'))();
  TextColumn get transportType => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get expiresAt => dateTime().nullable()();
  @override
  Set<Column<Object>> get primaryKey => {id};
}

class RelayPackets extends Table {
  TextColumn get packetId => text()();
  TextColumn get targetId => text()();
  TextColumn get encryptedPayload => text()();
  IntColumn get remainingHops => integer()();
  DateTimeColumn get expiresAt => dateTime()();
  DateTimeColumn get storedAt => dateTime()();
  @override
  Set<Column<Object>> get primaryKey => {packetId};
}

class SeenPackets extends Table {
  TextColumn get packetId => text()();
  DateTimeColumn get expiresAt => dateTime()();
  DateTimeColumn get seenAt => dateTime()();
  @override
  Set<Column<Object>> get primaryKey => {packetId};
}

@DriftDatabase(tables: [LocalMessages, RelayPackets, SeenPackets])
class LocalDatabase extends _$LocalDatabase {
  LocalDatabase() : super(driftDatabase(name: 'omnimchat_local'));
  LocalDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) => migrator.createAll(),
    onUpgrade: (migrator, from, to) async {
      if (from < 2) await migrator.createTable(seenPackets);
    },
  );

  Future<void> enqueue({
    required String id,
    required String senderId,
    required String recipientId,
    required String ciphertext,
    required int cryptoVersion,
    required DateTime createdAt,
    DateTime? expiresAt,
    String status = 'QUEUED_LOCAL',
    String? transportType,
  }) async {
    // insertOrIgnore keeps retries safe: an existing message (for example one
    // already DELIVERED/READ) is never reset back to a queued status.
    await into(localMessages).insert(
      LocalMessagesCompanion.insert(
        id: id,
        senderId: senderId,
        recipientId: recipientId,
        ciphertext: ciphertext,
        cryptoVersion: cryptoVersion,
        createdAt: createdAt,
        expiresAt: Value(expiresAt),
        status: Value(status),
        transportType: Value(transportType),
      ),
      mode: InsertMode.insertOrIgnore,
    );
  }

  Stream<List<LocalMessage>> watchConversation(String peerId, String selfId) =>
      (select(localMessages)
            ..where(
              (m) =>
                  m.senderId.equals(peerId) & m.recipientId.equals(selfId) |
                  m.senderId.equals(selfId) & m.recipientId.equals(peerId),
            )
            ..orderBy([(m) => OrderingTerm.asc(m.createdAt)]))
          .watch();

  Future<List<LocalMessage>> pendingOutbox() =>
      (select(localMessages)
            ..where(
              (m) =>
                  m.status.equals('QUEUED_LOCAL') |
                  m.status.equals('RELAYED_MESH'),
            )
            ..orderBy([(m) => OrderingTerm.asc(m.createdAt)]))
          .get();

  Future<LocalMessage?> messageById(String id) =>
      (select(localMessages)..where((m) => m.id.equals(id))).getSingleOrNull();

  /// Advances status monotonically; a late/duplicate event can never downgrade
  /// a message (for example DELIVERED back to SENT_SERVER).
  Future<bool> updateStatus(String id, String status) async {
    final next = _statusIndex[status];
    if (next == null) throw ArgumentError('Unknown status: $status');
    return transaction(() async {
      final existing = await messageById(id);
      if (existing == null) return false;
      final current = _statusIndex[existing.status] ?? -1;
      if (next <= current) return false;
      await (update(localMessages)..where((m) => m.id.equals(id))).write(
        LocalMessagesCompanion(status: Value(status)),
      );
      return true;
    });
  }

  Future<void> setTransport(String id, String transportType) =>
      (update(localMessages)..where((m) => m.id.equals(id))).write(
        LocalMessagesCompanion(transportType: Value(transportType)),
      );

  Future<bool> storeRelay({
    required String packetId,
    required String targetId,
    required String encryptedPayload,
    required int remainingHops,
    required DateTime expiresAt,
  }) async {
    if (encryptedPayload.length > 350000 ||
        remainingHops < 0 ||
        remainingHops > 5 ||
        expiresAt.isBefore(DateTime.now()) ||
        expiresAt.isAfter(DateTime.now().add(const Duration(hours: 48)))) {
      throw ArgumentError('Relay packet exceeds size, hop, or expiry limits');
    }
    return transaction(() async {
      await (delete(
        seenPackets,
      )..where((p) => p.expiresAt.isSmallerOrEqualValue(DateTime.now()))).go();
      final seen = await (select(
        seenPackets,
      )..where((p) => p.packetId.equals(packetId))).getSingleOrNull();
      if (seen != null) return false;
      final seenCountQuery = selectOnly(seenPackets)
        ..addColumns([seenPackets.packetId.count()]);
      final seenCount = await seenCountQuery
          .map((row) => row.read(seenPackets.packetId.count()) ?? 0)
          .getSingle();
      if (seenCount >= 2000) {
        final oldestSeen =
            await (select(seenPackets)
                  ..orderBy([(p) => OrderingTerm.asc(p.seenAt)])
                  ..limit(1))
                .getSingleOrNull();
        if (oldestSeen != null) {
          await (delete(
            seenPackets,
          )..where((p) => p.packetId.equals(oldestSeen.packetId))).go();
        }
      }
      await into(seenPackets).insert(
        SeenPacketsCompanion.insert(
          packetId: packetId,
          expiresAt: expiresAt,
          seenAt: DateTime.now(),
        ),
      );
      final countQuery = selectOnly(relayPackets)
        ..addColumns([relayPackets.packetId.count()]);
      final count = await countQuery
          .map((row) => row.read(relayPackets.packetId.count()) ?? 0)
          .getSingle();
      if (count >= 500) {
        final oldest =
            await (select(relayPackets)
                  ..orderBy([(p) => OrderingTerm.asc(p.storedAt)])
                  ..limit(1))
                .getSingleOrNull();
        if (oldest != null) {
          await (delete(
            relayPackets,
          )..where((p) => p.packetId.equals(oldest.packetId))).go();
        }
      }
      await into(relayPackets).insert(
        RelayPacketsCompanion.insert(
          packetId: packetId,
          targetId: targetId,
          encryptedPayload: encryptedPayload,
          remainingHops: remainingHops,
          expiresAt: expiresAt,
          storedAt: DateTime.now(),
        ),
        mode: InsertMode.insertOrIgnore,
      );
      return true;
    });
  }

  Future<void> decrementRelay(String packetId) =>
      (update(relayPackets)..where(
            (p) =>
                p.packetId.equals(packetId) &
                p.remainingHops.isBiggerThanValue(0),
          ))
          .write(
            RelayPacketsCompanion.custom(
              remainingHops: relayPackets.remainingHops - const Constant(1),
            ),
          );

  Future<void> deleteRelay(String packetId) =>
      (delete(relayPackets)..where((p) => p.packetId.equals(packetId))).go();

  Future<List<RelayPacket>> activeRelays() async {
    await (delete(relayPackets)..where(
          (p) =>
              p.expiresAt.isSmallerThanValue(DateTime.now()) |
              p.remainingHops.isSmallerOrEqualValue(0),
        ))
        .go();
    return (select(relayPackets)..where(
          (p) =>
              p.expiresAt.isBiggerThanValue(DateTime.now()) &
              p.remainingHops.isBiggerThanValue(0),
        ))
        .get();
  }
}
