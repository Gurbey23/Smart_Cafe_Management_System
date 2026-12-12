import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_cafe_mobile/app.dart';
import 'package:smart_cafe_mobile/core/api/api_client.dart';
import 'package:smart_cafe_mobile/core/api/smart_cafe_api.dart';
import 'package:smart_cafe_mobile/core/storage/session_store.dart';
import 'package:smart_cafe_mobile/state/app_session.dart';
import 'package:smart_cafe_mobile/state/table_session.dart';

import 'fake_backend.dart';

class TestDeps {
  TestDeps(this.store, this.app, this.api, this.table, this.backend);
  final SessionStore store;
  final AppSession app;
  final SmartCafeApi api;
  final TableSession table;
  final FakeBackend backend;
}

/// main.dart'taki kurulumun sahte backend'li kopyası.
Future<TestDeps> buildDeps(
  FakeHandler h, {
  Duration pollEvery = const Duration(hours: 1),
  DateTime Function()? clock,
}) async {
  final store = SessionStore(await SharedPreferences.getInstance());
  final app = AppSession(store);
  final backend = FakeBackend(h);
  final api = SmartCafeApi(ApiClient(readToken: () => app.staffToken, dio: backend.dio()));
  app.attachApi(api);
  await app.restore();
  final table = TableSession(
      api: api, store: store, app: app, pollEvery: pollEvery, clock: clock);
  await table.restore();
  return TestDeps(store, app, api, table, backend);
}

Future<TestDeps> pumpApp(WidgetTester tester, FakeHandler h) async {
  final deps = (await tester.runAsync(() => buildDeps(h)))!;
  await tester.pumpWidget(MultiProvider(
    providers: [
      Provider.value(value: deps.api),
      ChangeNotifierProvider.value(value: deps.app),
      ChangeNotifierProvider.value(value: deps.table),
    ],
    child: const SmartCafeApp(),
  ));
  await tester.pumpAndSettle();
  return deps;
}

/// [until] görünene kadar (en fazla ~5 sn test saati) bekler.
Future<void> waitFor(WidgetTester tester, Finder until) async {
  for (var i = 0; i < 100 && until.evaluate().isEmpty; i++) {
    // İstek ya test saatinde (dokunuşla başlayan) ya da gerçek saatte
    // (runAsync içinde başlayan) ilerler; ikisini de ilerlet.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pump();
}

Map<String, Object?> tableJson({
  int id = 3,
  String number = 'T03',
  String status = 'OCCUPIED',
  int? remaining = 300,
  bool extended = false,
  String? guest,
}) =>
    {
      'tableId': id,
      'tableNumber': number,
      'capacity': 4,
      'zone': 'Main seating',
      'status': status,
      'active': true,
      'sessionExpiresAt': remaining == null ? null : '2026-12-12T10:05:00Z',
      'remainingSeconds': remaining,
      'sessionExtended': extended,
      'waiterAlertSent': false,
      'guestSessionId': ?guest,
    };
