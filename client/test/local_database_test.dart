import 'package:omnimchat/src/data/local_database.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late LocalDatabase db;

  setUp(() {
    db = LocalDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> seed(String id, {String status = 'QUEUED_LOCAL'}) {
    return db.enqueue(
      id: id,
      senderId: 'self',
      recipientId: 'peer',
      ciphertext: 'cipher',
      cryptoVersion: 1,
      createdAt: DateTime.utc(2026, 12, 22),
      status: status,
    );
  }

  test('enqueue is idempotent and does not overwrite existing row', () async {
    await seed('m1');
    await db.updateStatus('m1', 'SENT_SERVER');
    await seed('m1');
    final stored = await db.messageById('m1');
    expect(stored?.status, 'SENT_SERVER');
    expect((await db.pendingOutbox()), isEmpty);
  });

  test('status advances monotonically and ignores regressions', () async {
    await seed('m1');
    expect(await db.updateStatus('m1', 'SENT_SERVER'), isTrue);
    expect(await db.updateStatus('m1', 'SENT_SERVER'), isFalse);
    expect(await db.updateStatus('m1', 'DELIVERED'), isTrue);
    expect(await db.updateStatus('m1', 'SENT_SERVER'), isFalse);
    expect(await db.updateStatus('m1', 'READ'), isTrue);
    expect(await db.updateStatus('m1', 'DELIVERED'), isFalse);
    expect((await db.messageById('m1'))?.status, 'READ');
  });

  test('unknown status and missing message are handled safely', () async {
    await seed('m1');
    expect(() => db.updateStatus('m1', 'BOGUS'), throwsArgumentError);
    expect(await db.updateStatus('missing', 'DELIVERED'), isFalse);
  });

  test('relay queue deduplicates, limits hops and cleans up', () async {
    final now = DateTime.now();
    final expires = now.add(const Duration(hours: 1));
    await db.storeRelay(
      packetId: 'p1',
      targetId: 'peer',
      encryptedPayload: 'x' * 10,
      remainingHops: 2,
      expiresAt: expires,
    );
    await db.storeRelay(
      packetId: 'p1',
      targetId: 'peer',
      encryptedPayload: 'y' * 10,
      remainingHops: 2,
      expiresAt: expires,
    );
    expect((await db.activeRelays()).length, 1);
    await db.decrementRelay('p1');
    expect((await db.activeRelays()).single.remainingHops, 1);
    await db.decrementRelay('p1');
    expect(await db.activeRelays(), isEmpty);
    expect(
      () => db.storeRelay(
        packetId: 'p2',
        targetId: 'peer',
        encryptedPayload: 'x',
        remainingHops: 6,
        expiresAt: expires,
      ),
      throwsArgumentError,
    );
    expect(
      () => db.storeRelay(
        packetId: 'p3',
        targetId: 'peer',
        encryptedPayload: 'x',
        remainingHops: 2,
        expiresAt: now.subtract(const Duration(seconds: 1)),
      ),
      throwsArgumentError,
    );
  });
}
