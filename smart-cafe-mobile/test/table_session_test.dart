import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_cafe_mobile/core/api/api_exception.dart';
import 'package:smart_cafe_mobile/core/table_timer.dart';
import 'package:smart_cafe_mobile/state/app_session.dart';

import 'support/fake_backend.dart';
import 'support/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DateTime now;
  DateTime clock() => now;

  setUp(() {
    now = DateTime(2026, 12, 12, 13, 0, 0);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  test('kodla giriş: müşteri modu, masa kaydı ve 5 dk sayaç', () async {
    final d = await buildDeps((req) => (200, tableJson(guest: 'server-guest')), clock: clock);
    await d.table.enterWithCode('2615');

    final body = d.backend.requests.single.data as Map;
    expect(body['fallbackCode'], '2615');
    expect(body['guestSessionId'], isNotEmpty);
    expect(d.app.mode, AppMode.customer);
    expect(d.app.guestSessionId, 'server-guest');
    expect(d.store.savedTableId, 3);
    expect(d.table.remaining, const Duration(minutes: 5));
    expect(d.table.phase, TimerPhase.running);
    expect(d.table.canExtend, isTrue);

    now = now.add(const Duration(minutes: 4, seconds: 1));
    expect(d.table.phase, TimerPhase.lastMinute);
    now = now.add(const Duration(seconds: 59));
    expect(d.table.phase, TimerPhase.expired);
    d.table.dispose();
  });

  test('geçersiz kod 404 fırlatır, mod değişmez', () async {
    final d = await buildDeps((req) => (404, apiError(404, 'Masa bulunamadı veya aktif değil.')));
    await expectLater(d.table.enterWithCode('0000'),
        throwsA(isA<ApiException>().having((e) => e.isNotFound, '404', isTrue)));
    expect(d.app.mode, AppMode.none);
    expect(d.table.table, isNull);
  });

  test('+3 dk uzatma sonrası buton kaybolur', () async {
    final d = await buildDeps((req) {
      if (req.path.endsWith('/extend')) return (200, tableJson(remaining: 400, extended: true));
      return (200, tableJson(remaining: 100));
    }, clock: clock);
    await d.table.enterWithCode('2615');
    expect(d.table.canExtend, isTrue);

    await d.table.extend();
    expect(d.backend.requests.last.path, '/api/tables/3/extend');
    expect(d.table.remaining, const Duration(seconds: 400));
    expect(d.table.canExtend, isFalse);
    d.table.dispose();
  });

  test('başkası uzatmışsa 409 sonrası durum yenilenir', () async {
    var extendedOnServer = false;
    final d = await buildDeps((req) {
      if (req.path.endsWith('/extend')) {
        extendedOnServer = true;
        return (409, apiError(409, 'Masa oturum süresi en fazla 1 kez uzatılabilir.'));
      }
      return (200, tableJson(remaining: 200, extended: extendedOnServer));
    }, clock: clock);
    await d.table.enterWithCode('2615');

    await expectLater(d.table.extend(),
        throwsA(isA<ApiException>().having((e) => e.isConflict, '409', isTrue)));
    expect(d.table.canExtend, isFalse);
    d.table.dispose();
  });

  test('ilk PAID sonrası sayaç kalkar (sessionExpiresAt null)', () async {
    var paid = false;
    final d = await buildDeps(
        (req) => (200, tableJson(remaining: paid ? null : 250)), clock: clock);
    await d.table.enterWithCode('2615');
    expect(d.table.phase, TimerPhase.running);

    paid = true;
    await d.table.refresh();
    expect(d.table.phase, TimerPhase.hidden);
    expect(d.table.canExtend, isFalse);
    d.table.dispose();
  });

  test('garson masayı boşaltınca müşteri karşılama ekranına döner', () async {
    var status = 'OCCUPIED';
    final d = await buildDeps((req) => (200, tableJson(status: status)), clock: clock);
    await d.table.enterWithCode('2615');

    status = 'VACANT';
    await d.table.refresh();
    expect(d.app.mode, AppMode.none);
    expect(d.table.table, isNull);
    expect(d.store.savedTableId, isNull);
    expect(d.table.takeEndReason(), contains('ended'));
    expect(d.table.takeEndReason(), isNull);
  });

  test('yoklamadaki 1 sn sapma sayacı zıplatmaz, büyük fark düzeltilir', () async {
    var remaining = 300;
    final d = await buildDeps((req) => (200, tableJson(remaining: remaining)), clock: clock);
    await d.table.enterWithCode('2615');

    now = now.add(const Duration(seconds: 5));
    remaining = 296; // sunucu aşağı yuvarlar
    await d.table.refresh();
    expect(d.table.remaining, const Duration(seconds: 295));

    remaining = 475; // başka misafir +3 dk uzattı
    await d.table.refresh();
    expect(d.table.remaining, const Duration(seconds: 475));
    d.table.dispose();
  });

  test('uygulama yeniden açılınca kayıtlı masaya döner', () async {
    SharedPreferences.setMockInitialValues({'app_mode': 'customer', 'table_id': 3});
    final d = await buildDeps((req) => (200, tableJson(remaining: 120)), clock: clock);
    expect(d.backend.requests.single.path, '/api/tables/3');
    expect(d.app.mode, AppMode.customer);
    expect(d.table.remaining, const Duration(seconds: 120));
    d.table.dispose();
  });

  test('sunucuya ulaşılamazsa masa korunur ve hata gösterilir', () async {
    var offline = false;
    final d = await buildDeps((req) => offline ? (0, null) : (200, tableJson()), clock: clock);
    await d.table.enterWithCode('2615');

    offline = true;
    await d.table.refresh();
    expect(d.app.mode, AppMode.customer);
    expect(d.table.table, isNotNull);
    expect(d.table.lastError?.isNetwork, isTrue);
    d.table.dispose();
  });
}
