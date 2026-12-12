import 'package:flutter_test/flutter_test.dart';
import 'package:smart_cafe_mobile/core/table_timer.dart';
import 'package:smart_cafe_mobile/features/customer/customer_top_bar.dart';
import 'package:smart_cafe_mobile/features/customer/qr_scan_screen.dart';

void main() {
  test('sayaç evreleri: amber, son dakika kırmızı, dolunca kırmızı, ödeme sonrası gizli', () {
    expect(timerPhase(null), TimerPhase.hidden);
    expect(timerPhase(const Duration(minutes: 5)), TimerPhase.running);
    expect(timerPhase(const Duration(seconds: 61)), TimerPhase.running);
    expect(timerPhase(const Duration(seconds: 60)), TimerPhase.lastMinute);
    expect(timerPhase(const Duration(seconds: 1)), TimerPhase.lastMinute);
    expect(timerPhase(Duration.zero), TimerPhase.expired);
    expect(timerPhase(const Duration(seconds: -30)), TimerPhase.expired);
  });

  test('kalan süre biçimi yukarı yuvarlanır', () {
    expect(formatRemaining(const Duration(minutes: 5)), '05:00');
    expect(formatRemaining(const Duration(minutes: 4, seconds: 42)), '04:42');
    expect(formatRemaining(const Duration(milliseconds: 400)), '00:01');
    expect(formatRemaining(Duration.zero), '00:00');
    expect(formatRemaining(const Duration(seconds: -5)), '00:00');
    expect(formatRemaining(const Duration(minutes: 8)), '08:00');
  });

  test('masa etiketi', () {
    expect(tableLabel('T08'), 'Table 08');
    expect(tableLabel('12'), 'Table 12');
  });

  test('QR içeriğinden token', () {
    expect(parseQrToken('QR_T03_2615'), 'QR_T03_2615');
    expect(parseQrToken('  QR_T03_2615 \n'), 'QR_T03_2615');
    expect(parseQrToken('https://cafe.example/t?qr=QR_T01_4821'), 'QR_T01_4821');
    expect(parseQrToken('https://cafe.example/table/QR_T09_1764'), 'QR_T09_1764');
    expect(parseQrToken(''), isNull);
    expect(parseQrToken(null), isNull);
  });
}
