import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/api/api_client.dart';
import 'core/api/smart_cafe_api.dart';
import 'core/storage/session_store.dart';
import 'state/app_session.dart';
import 'state/table_session.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final store = SessionStore(await SharedPreferences.getInstance());
  final session = AppSession(store);
  final api = SmartCafeApi(ApiClient(
    readToken: () => session.staffToken,
    onUnauthorized: session.handleUnauthorized,
  ));
  session.attachApi(api);
  await session.restore();
  final table = TableSession(api: api, store: store, app: session);
  await table.restore();

  runApp(MultiProvider(
    providers: [
      Provider<SmartCafeApi>.value(value: api),
      ChangeNotifierProvider<AppSession>.value(value: session),
      ChangeNotifierProvider<TableSession>.value(value: table),
    ],
    child: const SmartCafeApp(),
  ));
}
