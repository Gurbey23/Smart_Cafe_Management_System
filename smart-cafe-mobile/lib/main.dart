import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'app_scope.dart';
import 'core/storage/session_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final scope = await AppScope.create(SessionStore(await SharedPreferences.getInstance()));

  runApp(MultiProvider(providers: scope.providers, child: const SmartCafeApp()));
}
