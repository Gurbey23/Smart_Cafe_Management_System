import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_cafe_mobile/app.dart';
import 'package:smart_cafe_mobile/core/api/api_client.dart';
import 'package:smart_cafe_mobile/core/api/smart_cafe_api.dart';
import 'package:smart_cafe_mobile/core/storage/session_store.dart';
import 'package:smart_cafe_mobile/core/theme.dart';
import 'package:smart_cafe_mobile/state/app_session.dart';

import 'support/fake_backend.dart';

Future<void> pumpApp(WidgetTester tester, FakeHandler h) async {
  final store = SessionStore(await SharedPreferences.getInstance());
  final session = AppSession(store);
  final api = SmartCafeApi(ApiClient(
    readToken: () => session.staffToken,
    dio: FakeBackend(h).dio(),
  ));
  session.attachApi(api);
  await session.restore();
  await tester.pumpWidget(MultiProvider(
    providers: [
      Provider.value(value: api),
      ChangeNotifierProvider.value(value: session),
    ],
    child: const SmartCafeApp(),
  ));
}

void main() {
  setUp(() {
    AppTheme.useGoogleFonts = false;
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  /// Gerçek asenkron isteği bekler (sahte adaptör de Future döndürür).
  Future<void> tapSignInAndWait(WidgetTester tester, Finder until) async {
    await tester.tap(find.text('Sign in'));
    for (var i = 0; i < 100 && until.evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  Future<void> openLogin(WidgetTester tester) async {
    await tester.tap(find.text('Staff'));
    await tester.pumpAndSettle();
    expect(find.text('Staff login'), findsOneWidget);
  }

  testWidgets('yanlış şifrede açıklayıcı hata görünür', (tester) async {
    await tester.runAsync(() => pumpApp(
        tester, (_) => (401, apiError(401, 'E-posta veya şifre hatalı.'))));
    await tester.pumpAndSettle();
    await openLogin(tester);

    await tester.enterText(find.byKey(const Key('login-email')), 'Mefe@smartcafe.com');
    await tester.enterText(find.byKey(const Key('login-password')), 'wrong');
    final done = find.text('Email or password is incorrect.');
    await tapSignInAndWait(tester, done);

    expect(done, findsOneWidget);
  });

  testWidgets('başarılı girişte garson ana ekranına geçilir', (tester) async {
    await tester.runAsync(() => pumpApp(
          tester,
          (_) => (200, {
                'accessToken': 'jwt',
                'expiresAt': '2099-01-01T00:00:00Z',
                'userId': 4,
                'fullName': 'Mehmet Efe',
                'email': 'Mefe@smartcafe.com',
                'role': 'WAITER',
              }),
        ));
    await tester.pumpAndSettle();
    await openLogin(tester);

    await tester.enterText(find.byKey(const Key('login-email')), 'Mefe@smartcafe.com');
    await tester.enterText(find.byKey(const Key('login-password')), 'waiter123');
    final done = find.text('Hello, Mehmet Efe');
    await tapSignInAndWait(tester, done);

    expect(done, findsOneWidget);
    expect(find.text('Staff login'), findsNothing);
  });
}
