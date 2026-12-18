import 'json.dart';

enum TableStatus { vacant, occupied, reserved, unknown }

TableStatus _status(Object? v) => switch (v) {
      'VACANT' => TableStatus.vacant,
      'OCCUPIED' => TableStatus.occupied,
      'RESERVED' => TableStatus.reserved,
      _ => TableStatus.unknown,
    };

/// GET /api/tables/map, POST /api/tables/enter, /extend, /api/waiter/alerts
class CafeTable {
  CafeTable({
    required this.tableId,
    required this.tableNumber,
    required this.capacity,
    required this.zone,
    required this.status,
    required this.sessionExpiresAt,
    required this.remainingSeconds,
    required this.sessionExtended,
    required this.waiterAlertSent,
    required this.updatedAt,
    this.guestSessionId,
    this.hasActiveOrder,
  });

  final int tableId;
  final String tableNumber;
  final int capacity;
  final String zone;
  final TableStatus status;

  /// Ortak masa sayacının bittiği an (UTC). İlk PAID siparişte null olur.
  final DateTime? sessionExpiresAt;
  final int? remainingSeconds;
  final bool sessionExtended;
  final bool waiterAlertSent;
  final DateTime? updatedAt;

  /// Yalnızca /api/tables/enter cevabında dolu gelir.
  final String? guestSessionId;

  /// Backend henüz göndermiyor; eklenirse (`hasActiveOrder` ya da
  /// `activeOrderCount`) garson ekranı "Masayı Boşalt"ı doğrudan buna göre
  /// pasifleştirir. null = bilinmiyor.
  final bool? hasActiveOrder;

  bool get hasRunningTimer => sessionExpiresAt != null;

  /// Sayaç çalışıyor ve süresi gerçekten bitmiş. Müşteri uygulaması ilk
  /// 5 dk'da +3 dk'yı kendisi eklediği için, o an düşmüş bir uyarı bayrağı
  /// uzatılan masada garsona gösterilmez.
  bool get isOverdue =>
      sessionExpiresAt != null && (remainingSeconds ?? 0) <= 0;

  factory CafeTable.fromJson(Json j) => CafeTable(
        tableId: toIntOrNull(j['tableId']) ?? 0,
        tableNumber: j['tableNumber'] as String? ?? '',
        capacity: toIntOrNull(j['capacity']) ?? 0,
        zone: j['zone'] as String? ?? '',
        status: _status(j['status']),
        sessionExpiresAt: toDate(j['sessionExpiresAt']),
        remainingSeconds: toIntOrNull(j['remainingSeconds']),
        sessionExtended: j['sessionExtended'] == true,
        waiterAlertSent: j['waiterAlertSent'] == true,
        updatedAt: toDate(j['updatedAt']),
        guestSessionId: j['guestSessionId'] as String?,
        hasActiveOrder: j['hasActiveOrder'] is bool
            ? j['hasActiveOrder'] as bool
            : (j['activeOrderCount'] is num ? (j['activeOrderCount'] as num) > 0 : null),
      );
}
