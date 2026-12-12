import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_cafe_mobile/core/theme.dart';

import 'support/fake_backend.dart';
import 'support/test_app.dart';

void main() {
  setUp(() {
    AppTheme.useGoogleFonts = false;
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  Future<void> typeCode(WidgetTester tester, String code) async {
    await tester.tap(find.text('Enter Table Code'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('table-code-input')), code);
  }

  testWidgets('geçersiz kod: kırmızı uyarı ve "Try again"', (tester) async {
    await pumpApp(tester, (_) => (404, apiError(404, 'Masa bulunamadı.')));
    await typeCode(tester, '0000');

    final error = find.text('Code not found. Check your table and try again.');
    await waitFor(tester, error);
    expect(error, findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('doğru kod: üst barda amber sayaç ve +3 min, uzatınca buton gider',
      (tester) async {
    var extended = false;
    final d = await pumpApp(tester, (req) {
      if (req.path.endsWith('/extend')) extended = true;
      return (200, tableJson(remaining: extended ? 480 : 300, extended: extended));
    });
    await typeCode(tester, '2615');

    final pill = find.byKey(const Key('timer-pill'));
    await waitFor(tester, pill);
    // Kod ekranının kapanma geçişi bitsin (sayaç her 250 ms yeniden çizdiği
    // için pumpAndSettle kullanılamaz).
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Explore the menu'), findsOneWidget);
    expect(find.textContaining('T03 · 0'), findsOneWidget);

    final pillBox = tester.widget<Container>(pill).decoration as BoxDecoration;
    expect(pillBox.color, AppColors.amberBg);

    await tester.tap(find.byKey(const Key('extend-button')));
    await waitFor(tester, find.text('Table time extended by 3 minutes.'));
    expect(find.byKey(const Key('extend-button')), findsNothing);
    expect(find.textContaining('T03 · 0'), findsOneWidget);

    // Kapanırken açık zamanlayıcı kalmasın.
    d.scope.dispose();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('son dakikada rozet kırmızı', (tester) async {
    final d = await pumpApp(tester, (req) => (200, tableJson(remaining: 45)));
    await typeCode(tester, '2615');

    final pill = find.byKey(const Key('timer-pill'));
    await waitFor(tester, pill);
    // Kod ekranının kapanma geçişi bitsin (sayaç her 250 ms yeniden çizdiği
    // için pumpAndSettle kullanılamaz).
    await tester.pump(const Duration(seconds: 1));
    final box = tester.widget<Container>(pill).decoration as BoxDecoration;
    expect(box.color, AppColors.alertBg);

    d.scope.dispose();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('ödeme sonrası sayaç yerine masa adı görünür', (tester) async {
    final d = await pumpApp(tester, (req) => (200, tableJson(remaining: null)));
    await typeCode(tester, '2615');

    await waitFor(tester, find.text('Table 03'));
    expect(find.byKey(const Key('timer-pill')), findsNothing);
    expect(find.byKey(const Key('extend-button')), findsNothing);

    d.scope.dispose();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });
}
