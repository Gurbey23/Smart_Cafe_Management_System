// JSON okuma yardımcıları. Backend BigDecimal'leri sayı, Instant'ları
// UTC ISO-8601 metin olarak döndürür.

typedef Json = Map<String, dynamic>;

double toDouble(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

int? toIntOrNull(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');

DateTime? toDate(Object? v) =>
    v is String && v.isNotEmpty ? DateTime.tryParse(v)?.toUtc() : null;

List<String> toStringList(Object? v) =>
    v is List ? v.map((e) => '$e').toList() : const [];

List<T> toList<T>(Object? v, T Function(Json) f) =>
    v is List ? v.whereType<Map>().map((e) => f(e.cast<String, dynamic>())).toList() : <T>[];
