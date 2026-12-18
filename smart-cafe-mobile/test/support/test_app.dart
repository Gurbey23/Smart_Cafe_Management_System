import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_cafe_mobile/app.dart';
import 'package:smart_cafe_mobile/app_scope.dart';
import 'package:smart_cafe_mobile/core/api/api_client.dart';
import 'package:smart_cafe_mobile/core/api/smart_cafe_api.dart';
import 'package:smart_cafe_mobile/core/storage/session_store.dart';
import 'package:smart_cafe_mobile/state/app_session.dart';
import 'package:smart_cafe_mobile/state/table_session.dart';

import 'fake_backend.dart';

/// main.dart'taki kurulumun sahte backend'li kopyası.
class TestDeps {
  TestDeps(this.scope, this.backend);
  final AppScope scope;
  final FakeBackend backend;

  SessionStore get store => scope.store;
  AppSession get app => scope.app;
  SmartCafeApi get api => scope.api;
  TableSession get table => scope.table;
}

Future<TestDeps> buildDeps(
  FakeHandler h, {
  Duration? Function(RequestOptions req)? delay,
  Duration pollEvery = const Duration(hours: 1),
  DateTime Function()? clock,
}) async {
  final backend = FakeBackend(h, delay: delay);
  final scope = await AppScope.create(
    SessionStore(await SharedPreferences.getInstance()),
    client: (app) => ApiClient(readToken: () => app.staffToken, dio: backend.dio()),
    tablePoll: pollEvery,
    menuPoll: pollEvery,
    clock: clock,
  );
  return TestDeps(scope, backend);
}

Future<TestDeps> pumpApp(WidgetTester tester, FakeHandler h) async {
  final deps = (await tester.runAsync(() => buildDeps(h)))!;
  await tester.pumpWidget(MultiProvider(
    providers: deps.scope.providers,
    child: const SmartCafeApp(),
  ));
  await tester.pumpAndSettle();
  return deps;
}

/// Sayfa geçişlerini bitirir. Müşteri ekranında sayaç her 250 ms yeniden
/// çizdiği için pumpAndSettle hiç durulmaz; birkaç kare yeter.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// [until] görünene kadar bekler; görünmezse açık bir hatayla düşer.
///
/// Sınır gerçek saatle (varsayılan 15 sn) konur, adım sayısıyla değil:
/// yavaş CI makinesinde (GitHub runner) sahte backend'in cevabı yerelden
/// çok daha geç gelebiliyor. Hızlı makinede bulununca hemen çıkar.
Future<void> waitFor(
  WidgetTester tester,
  Finder until, {
  Duration timeout = const Duration(seconds: 15),
}) async {
  final watch = Stopwatch()..start();
  while (until.evaluate().isEmpty) {
    if (watch.elapsed > timeout) {
      fail('waitFor: ${timeout.inSeconds} sn içinde bulunamadı: $until');
    }
    // İstek ya test saatinde (dokunuşla başlayan) ya da gerçek saatte
    // (runAsync içinde başlayan) ilerler; ikisini de ilerlet. Test saati
    // küçük adımlarla ilerler ki sayaçlar gereksiz yere akmasın.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 20));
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
