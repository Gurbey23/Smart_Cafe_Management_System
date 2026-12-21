import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_cafe_mobile/core/api/api_client.dart';
import 'package:smart_cafe_mobile/core/api/api_exception.dart';
import 'package:smart_cafe_mobile/core/api/smart_cafe_api.dart';
import 'package:smart_cafe_mobile/core/storage/session_store.dart';
import 'package:smart_cafe_mobile/state/app_session.dart';

import 'support/fake_backend.dart';

Map<String, Object?> loginBody(String role, {String expiresAt = '2099-01-01T00:00:00Z'}) => {
      'accessToken': 'jwt-$role',
      'tokenType': 'Bearer',
      'expiresAt': expiresAt,
      'userId': 4,
      'fullName': 'Mehmet Efe',
      'email': 'Mefe@smartcafe.com',
      'role': role,
    };

Future<AppSession> buildSession(FakeHandler h) async {
  final store = SessionStore(await SharedPreferences.getInstance());
  final session = AppSession(store);
  session.attachApi(SmartCafeApi(ApiClient(
    readToken: () => session.staffToken,
    dio: FakeBackend(h).dio(),
  )));
  await session.restore();
  return session;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  test('misafir kimliği UUID olarak üretilir ve yeniden açılışta korunur', () async {
    final first = await buildSession((_) => (200, null));
    final id = first.guestSessionId;
    expect(id, matches(RegExp(r'^[0-9a-f-]{36}$')));

    final second = await buildSession((_) => (200, null));
    expect(second.guestSessionId, id);
  });

  test('garson girişi JWT saklar, yeniden açılışta garson modu döner', () async {
    final s = await buildSession((_) => (200, loginBody('WAITER')));
    await s.loginWaiter('Mefe@smartcafe.com', 'waiter123');
    expect(s.mode, AppMode.waiter);
    expect(s.staffToken, 'jwt-WAITER');

    final restored = await buildSession((_) => (200, null));
    expect(restored.mode, AppMode.waiter);
    expect(restored.staff?.fullName, 'Mehmet Efe');
  });

  for (final role in ['BARISTA', 'MANAGER']) {
    test('$role hesabı mobile giremez', () async {
      final s = await buildSession((_) => (200, loginBody(role)));
      await expectLater(s.loginWaiter('staff@smartcafe.com', 'x'),
          throwsA(isA<ApiException>().having((e) => e.isForbidden, '403', isTrue)));
      expect(s.mode, AppMode.none);
      expect(s.staffToken, isNull);
    });
  }

  test('eski sürümde açık kalmış yönetici oturumu geri yüklenmez', () async {
    SharedPreferences.setMockInitialValues({'app_mode': 'waiter'});
    FlutterSecureStorage.setMockInitialValues({
      'staff_session': jsonEncode(loginBody('MANAGER')),
    });
    final s = await buildSession((_) => (200, null));
    expect(s.mode, AppMode.none);
    expect(s.staff, isNull);
  });

  test('süresi dolmuş JWT geri yüklenmez', () async {
    SharedPreferences.setMockInitialValues({'app_mode': 'waiter'});
    FlutterSecureStorage.setMockInitialValues({
      'staff_session': jsonEncode(loginBody('WAITER', expiresAt: '2020-01-01T00:00:00Z')),
    });
    final s = await buildSession((_) => (200, null));
    expect(s.mode, AppMode.none);
    expect(s.staff, isNull);
  });

  test('çıkış yapınca JWT silinir, misafir kimliği kalır', () async {
    final s = await buildSession((_) => (200, loginBody('WAITER')));
    final guest = s.guestSessionId;
    await s.loginWaiter('Mefe@smartcafe.com', 'waiter123');
    await s.logoutWaiter();

    final restored = await buildSession((_) => (200, null));
    expect(restored.mode, AppMode.none);
    expect(restored.staff, isNull);
    expect(restored.guestSessionId, guest);
  });
}
