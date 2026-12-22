// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'local_database.dart';

// ignore_for_file: type=lint
class $LocalMessagesTable extends LocalMessages
    with TableInfo<$LocalMessagesTable, LocalMessage> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalMessagesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _senderIdMeta = const VerificationMeta(
    'senderId',
  );
  @override
  late final GeneratedColumn<String> senderId = GeneratedColumn<String>(
    'sender_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _recipientIdMeta = const VerificationMeta(
    'recipientId',
  );
  @override
  late final GeneratedColumn<String> recipientId = GeneratedColumn<String>(
    'recipient_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ciphertextMeta = const VerificationMeta(
    'ciphertext',
  );
  @override
  late final GeneratedColumn<String> ciphertext = GeneratedColumn<String>(
    'ciphertext',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cryptoVersionMeta = const VerificationMeta(
    'cryptoVersion',
  );
  @override
  late final GeneratedColumn<int> cryptoVersion = GeneratedColumn<int>(
    'crypto_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('QUEUED_LOCAL'),
  );
  static const VerificationMeta _transportTypeMeta = const VerificationMeta(
    'transportType',
  );
  @override
  late final GeneratedColumn<String> transportType = GeneratedColumn<String>(
    'transport_type',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _expiresAtMeta = const VerificationMeta(
    'expiresAt',
  );
  @override
  late final GeneratedColumn<DateTime> expiresAt = GeneratedColumn<DateTime>(
    'expires_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    senderId,
    recipientId,
    ciphertext,
    cryptoVersion,
    status,
    transportType,
    createdAt,
    expiresAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_messages';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalMessage> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('sender_id')) {
      context.handle(
        _senderIdMeta,
        senderId.isAcceptableOrUnknown(data['sender_id']!, _senderIdMeta),
      );
    } else if (isInserting) {
      context.missing(_senderIdMeta);
    }
    if (data.containsKey('recipient_id')) {
      context.handle(
        _recipientIdMeta,
        recipientId.isAcceptableOrUnknown(
          data['recipient_id']!,
          _recipientIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_recipientIdMeta);
    }
    if (data.containsKey('ciphertext')) {
      context.handle(
        _ciphertextMeta,
        ciphertext.isAcceptableOrUnknown(data['ciphertext']!, _ciphertextMeta),
      );
    } else if (isInserting) {
      context.missing(_ciphertextMeta);
    }
    if (data.containsKey('crypto_version')) {
      context.handle(
        _cryptoVersionMeta,
        cryptoVersion.isAcceptableOrUnknown(
          data['crypto_version']!,
          _cryptoVersionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_cryptoVersionMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('transport_type')) {
      context.handle(
        _transportTypeMeta,
        transportType.isAcceptableOrUnknown(
          data['transport_type']!,
          _transportTypeMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('expires_at')) {
      context.handle(
        _expiresAtMeta,
        expiresAt.isAcceptableOrUnknown(data['expires_at']!, _expiresAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalMessage map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalMessage(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      senderId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sender_id'],
      )!,
      recipientId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}recipient_id'],
      )!,
      ciphertext: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ciphertext'],
      )!,
      cryptoVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}crypto_version'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      transportType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}transport_type'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      expiresAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}expires_at'],
      ),
    );
  }

  @override
  $LocalMessagesTable createAlias(String alias) {
    return $LocalMessagesTable(attachedDatabase, alias);
  }
}

class LocalMessage extends DataClass implements Insertable<LocalMessage> {
  final String id;
  final String senderId;
  final String recipientId;
  final String ciphertext;
  final int cryptoVersion;
  final String status;
  final String? transportType;
  final DateTime createdAt;
  final DateTime? expiresAt;
  const LocalMessage({
    required this.id,
    required this.senderId,
    required this.recipientId,
    required this.ciphertext,
    required this.cryptoVersion,
    required this.status,
    this.transportType,
    required this.createdAt,
    this.expiresAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['sender_id'] = Variable<String>(senderId);
    map['recipient_id'] = Variable<String>(recipientId);
    map['ciphertext'] = Variable<String>(ciphertext);
    map['crypto_version'] = Variable<int>(cryptoVersion);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || transportType != null) {
      map['transport_type'] = Variable<String>(transportType);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    if (!nullToAbsent || expiresAt != null) {
      map['expires_at'] = Variable<DateTime>(expiresAt);
    }
    return map;
  }

  LocalMessagesCompanion toCompanion(bool nullToAbsent) {
    return LocalMessagesCompanion(
      id: Value(id),
      senderId: Value(senderId),
      recipientId: Value(recipientId),
      ciphertext: Value(ciphertext),
      cryptoVersion: Value(cryptoVersion),
      status: Value(status),
      transportType: transportType == null && nullToAbsent
          ? const Value.absent()
          : Value(transportType),
      createdAt: Value(createdAt),
      expiresAt: expiresAt == null && nullToAbsent
          ? const Value.absent()
          : Value(expiresAt),
    );
  }

  factory LocalMessage.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalMessage(
      id: serializer.fromJson<String>(json['id']),
      senderId: serializer.fromJson<String>(json['senderId']),
      recipientId: serializer.fromJson<String>(json['recipientId']),
      ciphertext: serializer.fromJson<String>(json['ciphertext']),
      cryptoVersion: serializer.fromJson<int>(json['cryptoVersion']),
      status: serializer.fromJson<String>(json['status']),
      transportType: serializer.fromJson<String?>(json['transportType']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      expiresAt: serializer.fromJson<DateTime?>(json['expiresAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'senderId': serializer.toJson<String>(senderId),
      'recipientId': serializer.toJson<String>(recipientId),
      'ciphertext': serializer.toJson<String>(ciphertext),
      'cryptoVersion': serializer.toJson<int>(cryptoVersion),
      'status': serializer.toJson<String>(status),
      'transportType': serializer.toJson<String?>(transportType),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'expiresAt': serializer.toJson<DateTime?>(expiresAt),
    };
  }

  LocalMessage copyWith({
    String? id,
    String? senderId,
    String? recipientId,
    String? ciphertext,
    int? cryptoVersion,
    String? status,
    Value<String?> transportType = const Value.absent(),
    DateTime? createdAt,
    Value<DateTime?> expiresAt = const Value.absent(),
  }) => LocalMessage(
    id: id ?? this.id,
    senderId: senderId ?? this.senderId,
    recipientId: recipientId ?? this.recipientId,
    ciphertext: ciphertext ?? this.ciphertext,
    cryptoVersion: cryptoVersion ?? this.cryptoVersion,
    status: status ?? this.status,
    transportType: transportType.present
        ? transportType.value
        : this.transportType,
    createdAt: createdAt ?? this.createdAt,
    expiresAt: expiresAt.present ? expiresAt.value : this.expiresAt,
  );
  LocalMessage copyWithCompanion(LocalMessagesCompanion data) {
    return LocalMessage(
      id: data.id.present ? data.id.value : this.id,
      senderId: data.senderId.present ? data.senderId.value : this.senderId,
      recipientId: data.recipientId.present
          ? data.recipientId.value
          : this.recipientId,
      ciphertext: data.ciphertext.present
          ? data.ciphertext.value
          : this.ciphertext,
      cryptoVersion: data.cryptoVersion.present
          ? data.cryptoVersion.value
          : this.cryptoVersion,
      status: data.status.present ? data.status.value : this.status,
      transportType: data.transportType.present
          ? data.transportType.value
          : this.transportType,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      expiresAt: data.expiresAt.present ? data.expiresAt.value : this.expiresAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalMessage(')
          ..write('id: $id, ')
          ..write('senderId: $senderId, ')
          ..write('recipientId: $recipientId, ')
          ..write('ciphertext: $ciphertext, ')
          ..write('cryptoVersion: $cryptoVersion, ')
          ..write('status: $status, ')
          ..write('transportType: $transportType, ')
          ..write('createdAt: $createdAt, ')
          ..write('expiresAt: $expiresAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    senderId,
    recipientId,
    ciphertext,
    cryptoVersion,
    status,
    transportType,
    createdAt,
    expiresAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalMessage &&
          other.id == this.id &&
          other.senderId == this.senderId &&
          other.recipientId == this.recipientId &&
          other.ciphertext == this.ciphertext &&
          other.cryptoVersion == this.cryptoVersion &&
          other.status == this.status &&
          other.transportType == this.transportType &&
          other.createdAt == this.createdAt &&
          other.expiresAt == this.expiresAt);
}

class LocalMessagesCompanion extends UpdateCompanion<LocalMessage> {
  final Value<String> id;
  final Value<String> senderId;
  final Value<String> recipientId;
  final Value<String> ciphertext;
  final Value<int> cryptoVersion;
  final Value<String> status;
  final Value<String?> transportType;
  final Value<DateTime> createdAt;
  final Value<DateTime?> expiresAt;
  final Value<int> rowid;
  const LocalMessagesCompanion({
    this.id = const Value.absent(),
    this.senderId = const Value.absent(),
    this.recipientId = const Value.absent(),
    this.ciphertext = const Value.absent(),
    this.cryptoVersion = const Value.absent(),
    this.status = const Value.absent(),
    this.transportType = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.expiresAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalMessagesCompanion.insert({
    required String id,
    required String senderId,
    required String recipientId,
    required String ciphertext,
    required int cryptoVersion,
    this.status = const Value.absent(),
    this.transportType = const Value.absent(),
    required DateTime createdAt,
    this.expiresAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       senderId = Value(senderId),
       recipientId = Value(recipientId),
       ciphertext = Value(ciphertext),
       cryptoVersion = Value(cryptoVersion),
       createdAt = Value(createdAt);
  static Insertable<LocalMessage> custom({
    Expression<String>? id,
    Expression<String>? senderId,
    Expression<String>? recipientId,
    Expression<String>? ciphertext,
    Expression<int>? cryptoVersion,
    Expression<String>? status,
    Expression<String>? transportType,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? expiresAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (senderId != null) 'sender_id': senderId,
      if (recipientId != null) 'recipient_id': recipientId,
      if (ciphertext != null) 'ciphertext': ciphertext,
      if (cryptoVersion != null) 'crypto_version': cryptoVersion,
      if (status != null) 'status': status,
      if (transportType != null) 'transport_type': transportType,
      if (createdAt != null) 'created_at': createdAt,
      if (expiresAt != null) 'expires_at': expiresAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalMessagesCompanion copyWith({
    Value<String>? id,
    Value<String>? senderId,
    Value<String>? recipientId,
    Value<String>? ciphertext,
    Value<int>? cryptoVersion,
    Value<String>? status,
    Value<String?>? transportType,
    Value<DateTime>? createdAt,
    Value<DateTime?>? expiresAt,
    Value<int>? rowid,
  }) {
    return LocalMessagesCompanion(
      id: id ?? this.id,
      senderId: senderId ?? this.senderId,
      recipientId: recipientId ?? this.recipientId,
      ciphertext: ciphertext ?? this.ciphertext,
      cryptoVersion: cryptoVersion ?? this.cryptoVersion,
      status: status ?? this.status,
      transportType: transportType ?? this.transportType,
      createdAt: createdAt ?? this.createdAt,
      expiresAt: expiresAt ?? this.expiresAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (senderId.present) {
      map['sender_id'] = Variable<String>(senderId.value);
    }
    if (recipientId.present) {
      map['recipient_id'] = Variable<String>(recipientId.value);
    }
    if (ciphertext.present) {
      map['ciphertext'] = Variable<String>(ciphertext.value);
    }
    if (cryptoVersion.present) {
      map['crypto_version'] = Variable<int>(cryptoVersion.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (transportType.present) {
      map['transport_type'] = Variable<String>(transportType.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (expiresAt.present) {
      map['expires_at'] = Variable<DateTime>(expiresAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalMessagesCompanion(')
          ..write('id: $id, ')
          ..write('senderId: $senderId, ')
          ..write('recipientId: $recipientId, ')
          ..write('ciphertext: $ciphertext, ')
          ..write('cryptoVersion: $cryptoVersion, ')
          ..write('status: $status, ')
          ..write('transportType: $transportType, ')
          ..write('createdAt: $createdAt, ')
          ..write('expiresAt: $expiresAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RelayPacketsTable extends RelayPackets
    with TableInfo<$RelayPacketsTable, RelayPacket> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RelayPacketsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _packetIdMeta = const VerificationMeta(
    'packetId',
  );
  @override
  late final GeneratedColumn<String> packetId = GeneratedColumn<String>(
    'packet_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _targetIdMeta = const VerificationMeta(
    'targetId',
  );
  @override
  late final GeneratedColumn<String> targetId = GeneratedColumn<String>(
    'target_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _encryptedPayloadMeta = const VerificationMeta(
    'encryptedPayload',
  );
  @override
  late final GeneratedColumn<String> encryptedPayload = GeneratedColumn<String>(
    'encrypted_payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _remainingHopsMeta = const VerificationMeta(
    'remainingHops',
  );
  @override
  late final GeneratedColumn<int> remainingHops = GeneratedColumn<int>(
    'remaining_hops',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _expiresAtMeta = const VerificationMeta(
    'expiresAt',
  );
  @override
  late final GeneratedColumn<DateTime> expiresAt = GeneratedColumn<DateTime>(
    'expires_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _storedAtMeta = const VerificationMeta(
    'storedAt',
  );
  @override
  late final GeneratedColumn<DateTime> storedAt = GeneratedColumn<DateTime>(
    'stored_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    packetId,
    targetId,
    encryptedPayload,
    remainingHops,
    expiresAt,
    storedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'relay_packets';
  @override
  VerificationContext validateIntegrity(
    Insertable<RelayPacket> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('packet_id')) {
      context.handle(
        _packetIdMeta,
        packetId.isAcceptableOrUnknown(data['packet_id']!, _packetIdMeta),
      );
    } else if (isInserting) {
      context.missing(_packetIdMeta);
    }
    if (data.containsKey('target_id')) {
      context.handle(
        _targetIdMeta,
        targetId.isAcceptableOrUnknown(data['target_id']!, _targetIdMeta),
      );
    } else if (isInserting) {
      context.missing(_targetIdMeta);
    }
    if (data.containsKey('encrypted_payload')) {
      context.handle(
        _encryptedPayloadMeta,
        encryptedPayload.isAcceptableOrUnknown(
          data['encrypted_payload']!,
          _encryptedPayloadMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_encryptedPayloadMeta);
    }
    if (data.containsKey('remaining_hops')) {
      context.handle(
        _remainingHopsMeta,
        remainingHops.isAcceptableOrUnknown(
          data['remaining_hops']!,
          _remainingHopsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_remainingHopsMeta);
    }
    if (data.containsKey('expires_at')) {
      context.handle(
        _expiresAtMeta,
        expiresAt.isAcceptableOrUnknown(data['expires_at']!, _expiresAtMeta),
      );
    } else if (isInserting) {
      context.missing(_expiresAtMeta);
    }
    if (data.containsKey('stored_at')) {
      context.handle(
        _storedAtMeta,
        storedAt.isAcceptableOrUnknown(data['stored_at']!, _storedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_storedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {packetId};
  @override
  RelayPacket map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RelayPacket(
      packetId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}packet_id'],
      )!,
      targetId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}target_id'],
      )!,
      encryptedPayload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}encrypted_payload'],
      )!,
      remainingHops: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}remaining_hops'],
      )!,
      expiresAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}expires_at'],
      )!,
      storedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}stored_at'],
      )!,
    );
  }

  @override
  $RelayPacketsTable createAlias(String alias) {
    return $RelayPacketsTable(attachedDatabase, alias);
  }
}

class RelayPacket extends DataClass implements Insertable<RelayPacket> {
  final String packetId;
  final String targetId;
  final String encryptedPayload;
  final int remainingHops;
  final DateTime expiresAt;
  final DateTime storedAt;
  const RelayPacket({
    required this.packetId,
    required this.targetId,
    required this.encryptedPayload,
    required this.remainingHops,
    required this.expiresAt,
    required this.storedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['packet_id'] = Variable<String>(packetId);
    map['target_id'] = Variable<String>(targetId);
    map['encrypted_payload'] = Variable<String>(encryptedPayload);
    map['remaining_hops'] = Variable<int>(remainingHops);
    map['expires_at'] = Variable<DateTime>(expiresAt);
    map['stored_at'] = Variable<DateTime>(storedAt);
    return map;
  }

  RelayPacketsCompanion toCompanion(bool nullToAbsent) {
    return RelayPacketsCompanion(
      packetId: Value(packetId),
      targetId: Value(targetId),
      encryptedPayload: Value(encryptedPayload),
      remainingHops: Value(remainingHops),
      expiresAt: Value(expiresAt),
      storedAt: Value(storedAt),
    );
  }

  factory RelayPacket.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RelayPacket(
      packetId: serializer.fromJson<String>(json['packetId']),
      targetId: serializer.fromJson<String>(json['targetId']),
      encryptedPayload: serializer.fromJson<String>(json['encryptedPayload']),
      remainingHops: serializer.fromJson<int>(json['remainingHops']),
      expiresAt: serializer.fromJson<DateTime>(json['expiresAt']),
      storedAt: serializer.fromJson<DateTime>(json['storedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'packetId': serializer.toJson<String>(packetId),
      'targetId': serializer.toJson<String>(targetId),
      'encryptedPayload': serializer.toJson<String>(encryptedPayload),
      'remainingHops': serializer.toJson<int>(remainingHops),
      'expiresAt': serializer.toJson<DateTime>(expiresAt),
      'storedAt': serializer.toJson<DateTime>(storedAt),
    };
  }

  RelayPacket copyWith({
    String? packetId,
    String? targetId,
    String? encryptedPayload,
    int? remainingHops,
    DateTime? expiresAt,
    DateTime? storedAt,
  }) => RelayPacket(
    packetId: packetId ?? this.packetId,
    targetId: targetId ?? this.targetId,
    encryptedPayload: encryptedPayload ?? this.encryptedPayload,
    remainingHops: remainingHops ?? this.remainingHops,
    expiresAt: expiresAt ?? this.expiresAt,
    storedAt: storedAt ?? this.storedAt,
  );
  RelayPacket copyWithCompanion(RelayPacketsCompanion data) {
    return RelayPacket(
      packetId: data.packetId.present ? data.packetId.value : this.packetId,
      targetId: data.targetId.present ? data.targetId.value : this.targetId,
      encryptedPayload: data.encryptedPayload.present
          ? data.encryptedPayload.value
          : this.encryptedPayload,
      remainingHops: data.remainingHops.present
          ? data.remainingHops.value
          : this.remainingHops,
      expiresAt: data.expiresAt.present ? data.expiresAt.value : this.expiresAt,
      storedAt: data.storedAt.present ? data.storedAt.value : this.storedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RelayPacket(')
          ..write('packetId: $packetId, ')
          ..write('targetId: $targetId, ')
          ..write('encryptedPayload: $encryptedPayload, ')
          ..write('remainingHops: $remainingHops, ')
          ..write('expiresAt: $expiresAt, ')
          ..write('storedAt: $storedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    packetId,
    targetId,
    encryptedPayload,
    remainingHops,
    expiresAt,
    storedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RelayPacket &&
          other.packetId == this.packetId &&
          other.targetId == this.targetId &&
          other.encryptedPayload == this.encryptedPayload &&
          other.remainingHops == this.remainingHops &&
          other.expiresAt == this.expiresAt &&
          other.storedAt == this.storedAt);
}

class RelayPacketsCompanion extends UpdateCompanion<RelayPacket> {
  final Value<String> packetId;
  final Value<String> targetId;
  final Value<String> encryptedPayload;
  final Value<int> remainingHops;
  final Value<DateTime> expiresAt;
  final Value<DateTime> storedAt;
  final Value<int> rowid;
  const RelayPacketsCompanion({
    this.packetId = const Value.absent(),
    this.targetId = const Value.absent(),
    this.encryptedPayload = const Value.absent(),
    this.remainingHops = const Value.absent(),
    this.expiresAt = const Value.absent(),
    this.storedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RelayPacketsCompanion.insert({
    required String packetId,
    required String targetId,
    required String encryptedPayload,
    required int remainingHops,
    required DateTime expiresAt,
    required DateTime storedAt,
    this.rowid = const Value.absent(),
  }) : packetId = Value(packetId),
       targetId = Value(targetId),
       encryptedPayload = Value(encryptedPayload),
       remainingHops = Value(remainingHops),
       expiresAt = Value(expiresAt),
       storedAt = Value(storedAt);
  static Insertable<RelayPacket> custom({
    Expression<String>? packetId,
    Expression<String>? targetId,
    Expression<String>? encryptedPayload,
    Expression<int>? remainingHops,
    Expression<DateTime>? expiresAt,
    Expression<DateTime>? storedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (packetId != null) 'packet_id': packetId,
      if (targetId != null) 'target_id': targetId,
      if (encryptedPayload != null) 'encrypted_payload': encryptedPayload,
      if (remainingHops != null) 'remaining_hops': remainingHops,
      if (expiresAt != null) 'expires_at': expiresAt,
      if (storedAt != null) 'stored_at': storedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RelayPacketsCompanion copyWith({
    Value<String>? packetId,
    Value<String>? targetId,
    Value<String>? encryptedPayload,
    Value<int>? remainingHops,
    Value<DateTime>? expiresAt,
    Value<DateTime>? storedAt,
    Value<int>? rowid,
  }) {
    return RelayPacketsCompanion(
      packetId: packetId ?? this.packetId,
      targetId: targetId ?? this.targetId,
      encryptedPayload: encryptedPayload ?? this.encryptedPayload,
      remainingHops: remainingHops ?? this.remainingHops,
      expiresAt: expiresAt ?? this.expiresAt,
      storedAt: storedAt ?? this.storedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (packetId.present) {
      map['packet_id'] = Variable<String>(packetId.value);
    }
    if (targetId.present) {
      map['target_id'] = Variable<String>(targetId.value);
    }
    if (encryptedPayload.present) {
      map['encrypted_payload'] = Variable<String>(encryptedPayload.value);
    }
    if (remainingHops.present) {
      map['remaining_hops'] = Variable<int>(remainingHops.value);
    }
    if (expiresAt.present) {
      map['expires_at'] = Variable<DateTime>(expiresAt.value);
    }
    if (storedAt.present) {
      map['stored_at'] = Variable<DateTime>(storedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RelayPacketsCompanion(')
          ..write('packetId: $packetId, ')
          ..write('targetId: $targetId, ')
          ..write('encryptedPayload: $encryptedPayload, ')
          ..write('remainingHops: $remainingHops, ')
          ..write('expiresAt: $expiresAt, ')
          ..write('storedAt: $storedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SeenPacketsTable extends SeenPackets
    with TableInfo<$SeenPacketsTable, SeenPacket> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SeenPacketsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _packetIdMeta = const VerificationMeta(
    'packetId',
  );
  @override
  late final GeneratedColumn<String> packetId = GeneratedColumn<String>(
    'packet_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _expiresAtMeta = const VerificationMeta(
    'expiresAt',
  );
  @override
  late final GeneratedColumn<DateTime> expiresAt = GeneratedColumn<DateTime>(
    'expires_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _seenAtMeta = const VerificationMeta('seenAt');
  @override
  late final GeneratedColumn<DateTime> seenAt = GeneratedColumn<DateTime>(
    'seen_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [packetId, expiresAt, seenAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'seen_packets';
  @override
  VerificationContext validateIntegrity(
    Insertable<SeenPacket> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('packet_id')) {
      context.handle(
        _packetIdMeta,
        packetId.isAcceptableOrUnknown(data['packet_id']!, _packetIdMeta),
      );
    } else if (isInserting) {
      context.missing(_packetIdMeta);
    }
    if (data.containsKey('expires_at')) {
      context.handle(
        _expiresAtMeta,
        expiresAt.isAcceptableOrUnknown(data['expires_at']!, _expiresAtMeta),
      );
    } else if (isInserting) {
      context.missing(_expiresAtMeta);
    }
    if (data.containsKey('seen_at')) {
      context.handle(
        _seenAtMeta,
        seenAt.isAcceptableOrUnknown(data['seen_at']!, _seenAtMeta),
      );
    } else if (isInserting) {
      context.missing(_seenAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {packetId};
  @override
  SeenPacket map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SeenPacket(
      packetId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}packet_id'],
      )!,
      expiresAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}expires_at'],
      )!,
      seenAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}seen_at'],
      )!,
    );
  }

  @override
  $SeenPacketsTable createAlias(String alias) {
    return $SeenPacketsTable(attachedDatabase, alias);
  }
}

class SeenPacket extends DataClass implements Insertable<SeenPacket> {
  final String packetId;
  final DateTime expiresAt;
  final DateTime seenAt;
  const SeenPacket({
    required this.packetId,
    required this.expiresAt,
    required this.seenAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['packet_id'] = Variable<String>(packetId);
    map['expires_at'] = Variable<DateTime>(expiresAt);
    map['seen_at'] = Variable<DateTime>(seenAt);
    return map;
  }

  SeenPacketsCompanion toCompanion(bool nullToAbsent) {
    return SeenPacketsCompanion(
      packetId: Value(packetId),
      expiresAt: Value(expiresAt),
      seenAt: Value(seenAt),
    );
  }

  factory SeenPacket.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SeenPacket(
      packetId: serializer.fromJson<String>(json['packetId']),
      expiresAt: serializer.fromJson<DateTime>(json['expiresAt']),
      seenAt: serializer.fromJson<DateTime>(json['seenAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'packetId': serializer.toJson<String>(packetId),
      'expiresAt': serializer.toJson<DateTime>(expiresAt),
      'seenAt': serializer.toJson<DateTime>(seenAt),
    };
  }

  SeenPacket copyWith({
    String? packetId,
    DateTime? expiresAt,
    DateTime? seenAt,
  }) => SeenPacket(
    packetId: packetId ?? this.packetId,
    expiresAt: expiresAt ?? this.expiresAt,
    seenAt: seenAt ?? this.seenAt,
  );
  SeenPacket copyWithCompanion(SeenPacketsCompanion data) {
    return SeenPacket(
      packetId: data.packetId.present ? data.packetId.value : this.packetId,
      expiresAt: data.expiresAt.present ? data.expiresAt.value : this.expiresAt,
      seenAt: data.seenAt.present ? data.seenAt.value : this.seenAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SeenPacket(')
          ..write('packetId: $packetId, ')
          ..write('expiresAt: $expiresAt, ')
          ..write('seenAt: $seenAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(packetId, expiresAt, seenAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SeenPacket &&
          other.packetId == this.packetId &&
          other.expiresAt == this.expiresAt &&
          other.seenAt == this.seenAt);
}

class SeenPacketsCompanion extends UpdateCompanion<SeenPacket> {
  final Value<String> packetId;
  final Value<DateTime> expiresAt;
  final Value<DateTime> seenAt;
  final Value<int> rowid;
  const SeenPacketsCompanion({
    this.packetId = const Value.absent(),
    this.expiresAt = const Value.absent(),
    this.seenAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SeenPacketsCompanion.insert({
    required String packetId,
    required DateTime expiresAt,
    required DateTime seenAt,
    this.rowid = const Value.absent(),
  }) : packetId = Value(packetId),
       expiresAt = Value(expiresAt),
       seenAt = Value(seenAt);
  static Insertable<SeenPacket> custom({
    Expression<String>? packetId,
    Expression<DateTime>? expiresAt,
    Expression<DateTime>? seenAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (packetId != null) 'packet_id': packetId,
      if (expiresAt != null) 'expires_at': expiresAt,
      if (seenAt != null) 'seen_at': seenAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SeenPacketsCompanion copyWith({
    Value<String>? packetId,
    Value<DateTime>? expiresAt,
    Value<DateTime>? seenAt,
    Value<int>? rowid,
  }) {
    return SeenPacketsCompanion(
      packetId: packetId ?? this.packetId,
      expiresAt: expiresAt ?? this.expiresAt,
      seenAt: seenAt ?? this.seenAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (packetId.present) {
      map['packet_id'] = Variable<String>(packetId.value);
    }
    if (expiresAt.present) {
      map['expires_at'] = Variable<DateTime>(expiresAt.value);
    }
    if (seenAt.present) {
      map['seen_at'] = Variable<DateTime>(seenAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SeenPacketsCompanion(')
          ..write('packetId: $packetId, ')
          ..write('expiresAt: $expiresAt, ')
          ..write('seenAt: $seenAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$LocalDatabase extends GeneratedDatabase {
  _$LocalDatabase(QueryExecutor e) : super(e);
  $LocalDatabaseManager get managers => $LocalDatabaseManager(this);
  late final $LocalMessagesTable localMessages = $LocalMessagesTable(this);
  late final $RelayPacketsTable relayPackets = $RelayPacketsTable(this);
  late final $SeenPacketsTable seenPackets = $SeenPacketsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    localMessages,
    relayPackets,
    seenPackets,
  ];
}

typedef $$LocalMessagesTableCreateCompanionBuilder =
    LocalMessagesCompanion Function({
      required String id,
      required String senderId,
      required String recipientId,
      required String ciphertext,
      required int cryptoVersion,
      Value<String> status,
      Value<String?> transportType,
      required DateTime createdAt,
      Value<DateTime?> expiresAt,
      Value<int> rowid,
    });
typedef $$LocalMessagesTableUpdateCompanionBuilder =
    LocalMessagesCompanion Function({
      Value<String> id,
      Value<String> senderId,
      Value<String> recipientId,
      Value<String> ciphertext,
      Value<int> cryptoVersion,
      Value<String> status,
      Value<String?> transportType,
      Value<DateTime> createdAt,
      Value<DateTime?> expiresAt,
      Value<int> rowid,
    });

class $$LocalMessagesTableFilterComposer
    extends Composer<_$LocalDatabase, $LocalMessagesTable> {
  $$LocalMessagesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get senderId => $composableBuilder(
    column: $table.senderId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get recipientId => $composableBuilder(
    column: $table.recipientId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ciphertext => $composableBuilder(
    column: $table.ciphertext,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get cryptoVersion => $composableBuilder(
    column: $table.cryptoVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get transportType => $composableBuilder(
    column: $table.transportType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get expiresAt => $composableBuilder(
    column: $table.expiresAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalMessagesTableOrderingComposer
    extends Composer<_$LocalDatabase, $LocalMessagesTable> {
  $$LocalMessagesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get senderId => $composableBuilder(
    column: $table.senderId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get recipientId => $composableBuilder(
    column: $table.recipientId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ciphertext => $composableBuilder(
    column: $table.ciphertext,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get cryptoVersion => $composableBuilder(
    column: $table.cryptoVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get transportType => $composableBuilder(
    column: $table.transportType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get expiresAt => $composableBuilder(
    column: $table.expiresAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalMessagesTableAnnotationComposer
    extends Composer<_$LocalDatabase, $LocalMessagesTable> {
  $$LocalMessagesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get senderId =>
      $composableBuilder(column: $table.senderId, builder: (column) => column);

  GeneratedColumn<String> get recipientId => $composableBuilder(
    column: $table.recipientId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get ciphertext => $composableBuilder(
    column: $table.ciphertext,
    builder: (column) => column,
  );

  GeneratedColumn<int> get cryptoVersion => $composableBuilder(
    column: $table.cryptoVersion,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get transportType => $composableBuilder(
    column: $table.transportType,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get expiresAt =>
      $composableBuilder(column: $table.expiresAt, builder: (column) => column);
}

class $$LocalMessagesTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $LocalMessagesTable,
          LocalMessage,
          $$LocalMessagesTableFilterComposer,
          $$LocalMessagesTableOrderingComposer,
          $$LocalMessagesTableAnnotationComposer,
          $$LocalMessagesTableCreateCompanionBuilder,
          $$LocalMessagesTableUpdateCompanionBuilder,
          (
            LocalMessage,
            BaseReferences<_$LocalDatabase, $LocalMessagesTable, LocalMessage>,
          ),
          LocalMessage,
          PrefetchHooks Function()
        > {
  $$LocalMessagesTableTableManager(
    _$LocalDatabase db,
    $LocalMessagesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalMessagesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalMessagesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalMessagesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> senderId = const Value.absent(),
                Value<String> recipientId = const Value.absent(),
                Value<String> ciphertext = const Value.absent(),
                Value<int> cryptoVersion = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> transportType = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime?> expiresAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalMessagesCompanion(
                id: id,
                senderId: senderId,
                recipientId: recipientId,
                ciphertext: ciphertext,
                cryptoVersion: cryptoVersion,
                status: status,
                transportType: transportType,
                createdAt: createdAt,
                expiresAt: expiresAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String senderId,
                required String recipientId,
                required String ciphertext,
                required int cryptoVersion,
                Value<String> status = const Value.absent(),
                Value<String?> transportType = const Value.absent(),
                required DateTime createdAt,
                Value<DateTime?> expiresAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalMessagesCompanion.insert(
                id: id,
                senderId: senderId,
                recipientId: recipientId,
                ciphertext: ciphertext,
                cryptoVersion: cryptoVersion,
                status: status,
                transportType: transportType,
                createdAt: createdAt,
                expiresAt: expiresAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalMessagesTable, LocalMessage>(table),
                  BaseReferences<
                    _$LocalDatabase,
                    $LocalMessagesTable,
                    LocalMessage
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalMessagesTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $LocalMessagesTable,
      LocalMessage,
      $$LocalMessagesTableFilterComposer,
      $$LocalMessagesTableOrderingComposer,
      $$LocalMessagesTableAnnotationComposer,
      $$LocalMessagesTableCreateCompanionBuilder,
      $$LocalMessagesTableUpdateCompanionBuilder,
      (
        LocalMessage,
        BaseReferences<_$LocalDatabase, $LocalMessagesTable, LocalMessage>,
      ),
      LocalMessage,
      PrefetchHooks Function()
    >;
typedef $$RelayPacketsTableCreateCompanionBuilder =
    RelayPacketsCompanion Function({
      required String packetId,
      required String targetId,
      required String encryptedPayload,
      required int remainingHops,
      required DateTime expiresAt,
      required DateTime storedAt,
      Value<int> rowid,
    });
typedef $$RelayPacketsTableUpdateCompanionBuilder =
    RelayPacketsCompanion Function({
      Value<String> packetId,
      Value<String> targetId,
      Value<String> encryptedPayload,
      Value<int> remainingHops,
      Value<DateTime> expiresAt,
      Value<DateTime> storedAt,
      Value<int> rowid,
    });

class $$RelayPacketsTableFilterComposer
    extends Composer<_$LocalDatabase, $RelayPacketsTable> {
  $$RelayPacketsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get packetId => $composableBuilder(
    column: $table.packetId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get targetId => $composableBuilder(
    column: $table.targetId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get encryptedPayload => $composableBuilder(
    column: $table.encryptedPayload,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get remainingHops => $composableBuilder(
    column: $table.remainingHops,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get expiresAt => $composableBuilder(
    column: $table.expiresAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get storedAt => $composableBuilder(
    column: $table.storedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RelayPacketsTableOrderingComposer
    extends Composer<_$LocalDatabase, $RelayPacketsTable> {
  $$RelayPacketsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get packetId => $composableBuilder(
    column: $table.packetId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get targetId => $composableBuilder(
    column: $table.targetId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get encryptedPayload => $composableBuilder(
    column: $table.encryptedPayload,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get remainingHops => $composableBuilder(
    column: $table.remainingHops,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get expiresAt => $composableBuilder(
    column: $table.expiresAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get storedAt => $composableBuilder(
    column: $table.storedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RelayPacketsTableAnnotationComposer
    extends Composer<_$LocalDatabase, $RelayPacketsTable> {
  $$RelayPacketsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get packetId =>
      $composableBuilder(column: $table.packetId, builder: (column) => column);

  GeneratedColumn<String> get targetId =>
      $composableBuilder(column: $table.targetId, builder: (column) => column);

  GeneratedColumn<String> get encryptedPayload => $composableBuilder(
    column: $table.encryptedPayload,
    builder: (column) => column,
  );

  GeneratedColumn<int> get remainingHops => $composableBuilder(
    column: $table.remainingHops,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get expiresAt =>
      $composableBuilder(column: $table.expiresAt, builder: (column) => column);

  GeneratedColumn<DateTime> get storedAt =>
      $composableBuilder(column: $table.storedAt, builder: (column) => column);
}

class $$RelayPacketsTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $RelayPacketsTable,
          RelayPacket,
          $$RelayPacketsTableFilterComposer,
          $$RelayPacketsTableOrderingComposer,
          $$RelayPacketsTableAnnotationComposer,
          $$RelayPacketsTableCreateCompanionBuilder,
          $$RelayPacketsTableUpdateCompanionBuilder,
          (
            RelayPacket,
            BaseReferences<_$LocalDatabase, $RelayPacketsTable, RelayPacket>,
          ),
          RelayPacket,
          PrefetchHooks Function()
        > {
  $$RelayPacketsTableTableManager(_$LocalDatabase db, $RelayPacketsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RelayPacketsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RelayPacketsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RelayPacketsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> packetId = const Value.absent(),
                Value<String> targetId = const Value.absent(),
                Value<String> encryptedPayload = const Value.absent(),
                Value<int> remainingHops = const Value.absent(),
                Value<DateTime> expiresAt = const Value.absent(),
                Value<DateTime> storedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RelayPacketsCompanion(
                packetId: packetId,
                targetId: targetId,
                encryptedPayload: encryptedPayload,
                remainingHops: remainingHops,
                expiresAt: expiresAt,
                storedAt: storedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String packetId,
                required String targetId,
                required String encryptedPayload,
                required int remainingHops,
                required DateTime expiresAt,
                required DateTime storedAt,
                Value<int> rowid = const Value.absent(),
              }) => RelayPacketsCompanion.insert(
                packetId: packetId,
                targetId: targetId,
                encryptedPayload: encryptedPayload,
                remainingHops: remainingHops,
                expiresAt: expiresAt,
                storedAt: storedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RelayPacketsTable, RelayPacket>(table),
                  BaseReferences<
                    _$LocalDatabase,
                    $RelayPacketsTable,
                    RelayPacket
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RelayPacketsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $RelayPacketsTable,
      RelayPacket,
      $$RelayPacketsTableFilterComposer,
      $$RelayPacketsTableOrderingComposer,
      $$RelayPacketsTableAnnotationComposer,
      $$RelayPacketsTableCreateCompanionBuilder,
      $$RelayPacketsTableUpdateCompanionBuilder,
      (
        RelayPacket,
        BaseReferences<_$LocalDatabase, $RelayPacketsTable, RelayPacket>,
      ),
      RelayPacket,
      PrefetchHooks Function()
    >;
typedef $$SeenPacketsTableCreateCompanionBuilder =
    SeenPacketsCompanion Function({
      required String packetId,
      required DateTime expiresAt,
      required DateTime seenAt,
      Value<int> rowid,
    });
typedef $$SeenPacketsTableUpdateCompanionBuilder =
    SeenPacketsCompanion Function({
      Value<String> packetId,
      Value<DateTime> expiresAt,
      Value<DateTime> seenAt,
      Value<int> rowid,
    });

class $$SeenPacketsTableFilterComposer
    extends Composer<_$LocalDatabase, $SeenPacketsTable> {
  $$SeenPacketsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get packetId => $composableBuilder(
    column: $table.packetId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get expiresAt => $composableBuilder(
    column: $table.expiresAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get seenAt => $composableBuilder(
    column: $table.seenAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SeenPacketsTableOrderingComposer
    extends Composer<_$LocalDatabase, $SeenPacketsTable> {
  $$SeenPacketsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get packetId => $composableBuilder(
    column: $table.packetId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get expiresAt => $composableBuilder(
    column: $table.expiresAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get seenAt => $composableBuilder(
    column: $table.seenAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SeenPacketsTableAnnotationComposer
    extends Composer<_$LocalDatabase, $SeenPacketsTable> {
  $$SeenPacketsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get packetId =>
      $composableBuilder(column: $table.packetId, builder: (column) => column);

  GeneratedColumn<DateTime> get expiresAt =>
      $composableBuilder(column: $table.expiresAt, builder: (column) => column);

  GeneratedColumn<DateTime> get seenAt =>
      $composableBuilder(column: $table.seenAt, builder: (column) => column);
}

class $$SeenPacketsTableTableManager
    extends
        RootTableManager<
          _$LocalDatabase,
          $SeenPacketsTable,
          SeenPacket,
          $$SeenPacketsTableFilterComposer,
          $$SeenPacketsTableOrderingComposer,
          $$SeenPacketsTableAnnotationComposer,
          $$SeenPacketsTableCreateCompanionBuilder,
          $$SeenPacketsTableUpdateCompanionBuilder,
          (
            SeenPacket,
            BaseReferences<_$LocalDatabase, $SeenPacketsTable, SeenPacket>,
          ),
          SeenPacket,
          PrefetchHooks Function()
        > {
  $$SeenPacketsTableTableManager(_$LocalDatabase db, $SeenPacketsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SeenPacketsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SeenPacketsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SeenPacketsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> packetId = const Value.absent(),
                Value<DateTime> expiresAt = const Value.absent(),
                Value<DateTime> seenAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SeenPacketsCompanion(
                packetId: packetId,
                expiresAt: expiresAt,
                seenAt: seenAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String packetId,
                required DateTime expiresAt,
                required DateTime seenAt,
                Value<int> rowid = const Value.absent(),
              }) => SeenPacketsCompanion.insert(
                packetId: packetId,
                expiresAt: expiresAt,
                seenAt: seenAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SeenPacketsTable, SeenPacket>(table),
                  BaseReferences<
                    _$LocalDatabase,
                    $SeenPacketsTable,
                    SeenPacket
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SeenPacketsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalDatabase,
      $SeenPacketsTable,
      SeenPacket,
      $$SeenPacketsTableFilterComposer,
      $$SeenPacketsTableOrderingComposer,
      $$SeenPacketsTableAnnotationComposer,
      $$SeenPacketsTableCreateCompanionBuilder,
      $$SeenPacketsTableUpdateCompanionBuilder,
      (
        SeenPacket,
        BaseReferences<_$LocalDatabase, $SeenPacketsTable, SeenPacket>,
      ),
      SeenPacket,
      PrefetchHooks Function()
    >;

class $LocalDatabaseManager {
  final _$LocalDatabase _db;
  $LocalDatabaseManager(this._db);
  $$LocalMessagesTableTableManager get localMessages =>
      $$LocalMessagesTableTableManager(_db, _db.localMessages);
  $$RelayPacketsTableTableManager get relayPackets =>
      $$RelayPacketsTableTableManager(_db, _db.relayPackets);
  $$SeenPacketsTableTableManager get seenPackets =>
      $$SeenPacketsTableTableManager(_db, _db.seenPackets);
}
