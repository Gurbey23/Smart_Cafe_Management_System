/// Ortak masa sayacının görünümü.
enum TimerPhase {
  /// İlk PAID siparişten sonra sayaç gösterilmez.
  hidden,

  /// Amber: süre devam ediyor.
  running,

  /// Kırmızı: son 1 dakika.
  lastMinute,

  /// Kırmızı 00:00: süre doldu, garsona uyarı düşer.
  expired,
}

TimerPhase timerPhase(Duration? remaining) {
  if (remaining == null) return TimerPhase.hidden;
  if (remaining <= Duration.zero) return TimerPhase.expired;
  if (remaining <= const Duration(minutes: 1)) return TimerPhase.lastMinute;
  return TimerPhase.running;
}

/// 04:42 biçimi; yukarı yuvarlanır ki 0.4 sn kala 00:00 görünmesin.
String formatRemaining(Duration remaining) {
  final total = remaining <= Duration.zero
      ? 0
      : (remaining.inMilliseconds + 999) ~/ 1000;
  final m = (total ~/ 60).toString().padLeft(2, '0');
  final s = (total % 60).toString().padLeft(2, '0');
  return '$m:$s';
}
