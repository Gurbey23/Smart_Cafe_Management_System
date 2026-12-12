import 'dart:io' show HttpDate, HttpException;

/// Sunucu saati tahmini. Her HTTP cevabındaki `Date` başlığıyla telefon saati
/// arasındaki fark tutulur; böylece telefonun saati yanlış olsa da
/// `expiresAt` gibi sunucu zamanlarına göre geri sayım doğru çalışır.
class ServerClock {
  ServerClock({DateTime Function()? deviceNow})
    : _deviceNow = deviceNow ?? DateTime.now;

  final DateTime Function() _deviceNow;
  Duration _offset = Duration.zero;

  /// sunucu - cihaz
  Duration get offset => _offset;

  DateTime now() => _deviceNow().toUtc().add(_offset);

  /// Verilen sunucu anına kalan süre (geçtiyse negatif).
  Duration until(DateTime serverTime) => serverTime.difference(now());

  /// `Date: Sat, 12 Dec 2026 12:44:06 GMT` başlığını işle. Başlık saniye
  /// hassasiyetinde; 2 sn'den küçük farklar yok sayılır.
  void observeDateHeader(String? value) {
    if (value == null || value.isEmpty) return;
    try {
      final server = HttpDate.parse(value);
      final diff = server.difference(_deviceNow().toUtc());
      _offset = diff.abs() < const Duration(seconds: 2) ? Duration.zero : diff;
    } on FormatException {
      // bozuk başlık: önceki tahmin kalsın
    } on HttpException {
      // dart:io HttpDate bazı biçimlerde HttpException fırlatır
    }
  }
}
