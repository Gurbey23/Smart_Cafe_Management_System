import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_cafe_mobile/core/theme.dart';
import 'package:smart_cafe_mobile/state/app_session.dart';

import 'support/fake_backend.dart';
import 'support/test_app.dart';

void main() {
  setUp(() {
    AppTheme.useGoogleFonts = false;
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  Future<void> openLoginAndSubmit(WidgetTester tester, String password) async {
    await tester.tap(find.text('Staff'));
    await tester.pumpAndSettle();
    expect(find.text('Staff login'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('login-email')), 'Mefe@smartcafe.com');
    await tester.enterText(find.byKey(const Key('login-password')), password);
    await tester.tap(find.text('Sign in'));
  }

  testWidgets('yanlış şifrede açıklayıcı hata görünür', (tester) async {
    await pumpApp(tester, (_) => (401, apiError(401, 'E-posta veya şifre hatalı.')));
    await openLoginAndSubmit(tester, 'wrong');

    final error = find.text('Email or password is incorrect.');
    await waitFor(tester, error);
    expect(error, findsOneWidget);
  });

  testWidgets('yönetici hesabı giremez, web paneline yönlendirilir', (tester) async {
    await pumpApp(
      tester,
      (_) => (200, {
            'accessToken': 'jwt',
            'expiresAt': '2099-01-01T00:00:00Z',
            'userId': 1,
            'fullName': 'Manager',
            'email': 'manager@smartcafe.com',
            'role': 'MANAGER',
          }),
    );
    await openLoginAndSubmit(tester, 'x');

    await waitFor(tester, find.text(AppSession.notWaiterMessage));
    expect(find.text('Staff login'), findsOneWidget);
    expect(find.text('Floor service'), findsNothing);
  });

  testWidgets('başarılı girişte garson ana ekranına geçilir', (tester) async {
    final d = await pumpApp(
      tester,
      (_) => (200, {
            'accessToken': 'jwt',
            'expiresAt': '2099-01-01T00:00:00Z',
            'userId': 4,
            'fullName': 'Mehmet Efe',
            'email': 'Mefe@smartcafe.com',
            'role': 'WAITER',
          }),
    );
    await openLoginAndSubmit(tester, 'waiter123');

    final hello = find.textContaining('Hello, Mehmet Efe');
    await waitFor(tester, hello);
    await settle(tester);
    expect(find.text('Floor service'), findsOneWidget);
    expect(hello, findsOneWidget);
    expect(find.text('Staff login'), findsNothing);

    d.scope.dispose();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });
}
