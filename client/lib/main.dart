import 'package:flutter/material.dart';
import 'package:libsignal/libsignal.dart';

import 'src/app.dart';
import 'src/data/local_database.dart';
import 'src/security/identity_vault.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LibSignal.init();
  final database = LocalDatabase();
  final vault = IdentityVault();
  runApp(OmniMeshApp(database: database, vault: vault));
}
