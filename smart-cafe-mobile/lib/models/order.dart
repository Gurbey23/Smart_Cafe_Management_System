import 'json.dart';

enum OrderStatus {
  underReview('UNDER_REVIEW'),
  paid('PAID'),
  preparing('PREPARING'),
  ready('READY'),
  served('SERVED'),
  cancelled('CANCELLED'),
  expired('EXPIRED'),
  unknown('UNKNOWN');

  const OrderStatus(this.code);
  final String code;

  static OrderStatus parse(Object? v) =>
      values.firstWhere((s) => s.code == v, orElse: () => OrderStatus.unknown);

  /// Masayı boşaltmayı engelleyen durumlar.
  bool get blocksVacant =>
      this == underReview || this == paid || this == preparing || this == ready;

  bool get isFinal => this == served || this == cancelled || this == expired;
}

class OrderLine {
  OrderLine({
    required this.orderItemId,
    required this.itemId,
    required this.itemName,
    required this.category,
    required this.quantity,
    required this.selectedSize,
    required this.unitPrice,
    required this.lineTotal,
    required this.selectedAddOns,
    required this.removedIngredients,
  });

  final int? orderItemId;
  final int itemId;
  final String itemName;
  final String? category;
  final int quantity;
  final String? selectedSize;
  final double unitPrice;
  final double lineTotal;
  final List<String> selectedAddOns;
  final List<String> removedIngredients;

  factory OrderLine.fromJson(Json j) => OrderLine(
        orderItemId: toIntOrNull(j['orderItemId']),
        itemId: toIntOrNull(j['itemId']) ?? 0,
        itemName: j['itemName'] as String? ?? '',
        category: j['category'] as String?,
        quantity: toIntOrNull(j['quantity']) ?? 1,
        selectedSize: j['selectedSize'] as String?,
        unitPrice: toDouble(j['unitPrice']),
        lineTotal: toDouble(j['lineTotal']),
        selectedAddOns: toStringList(j['selectedAddOns']),
        removedIngredients: toStringList(j['removedIngredients']),
      );
}

class Order {
  Order({
    required this.orderId,
    required this.orderCode,
    required this.tableId,
    required this.tableNumber,
    required this.guestSessionId,
    required this.guestLabel,
    required this.status,
    required this.totalAmount,
    required this.customerNote,
    required this.createdAt,
    required this.expiresAt,
    this.remainingSeconds,
    required this.paidAt,
    required this.preparingAt,
    required this.readyAt,
    required this.servedAt,
    required this.items,
  });

  final int orderId;
  final String orderCode;
  final int tableId;
  final String tableNumber;
  final String? guestSessionId;
  final String? guestLabel;
  final OrderStatus status;
  final double totalAmount;
  final String? customerNote;
  final DateTime? createdAt;

  /// UNDER_REVIEW ödeme son anı (5 dk).
  final DateTime? expiresAt;

  /// Cevap anında ödeme süresinden kalan saniye (sunucu hesaplar). Geri
  /// sayım buna göre kurulur: telefonun saati sunucudan farklı olsa da
  /// sayaç tam 05:00'ten başlar.
  final int? remainingSeconds;
  final DateTime? paidAt;
  final DateTime? preparingAt;
  final DateTime? readyAt;
  final DateTime? servedAt;
  final List<OrderLine> items;

  factory Order.fromJson(Json j) => Order(
        orderId: toIntOrNull(j['orderId']) ?? 0,
        orderCode: j['orderCode'] as String? ?? '',
        tableId: toIntOrNull(j['tableId']) ?? 0,
        tableNumber: j['tableNumber'] as String? ?? '',
        guestSessionId: j['guestSessionId'] as String?,
        guestLabel: j['guestLabel'] as String?,
        status: OrderStatus.parse(j['status'] ?? j['orderStatus']),
        totalAmount: toDouble(j['totalAmount']),
        customerNote: j['customerNote'] as String?,
        createdAt: toDate(j['createdAt']),
        expiresAt: toDate(j['expiresAt']),
        remainingSeconds: toIntOrNull(j['remainingSeconds']),
        paidAt: toDate(j['paidAt']),
        preparingAt: toDate(j['preparingAt']),
        readyAt: toDate(j['readyAt']),
        servedAt: toDate(j['servedAt']),
        items: toList(j['items'], OrderLine.fromJson),
      );

  /// Sunucunun bildirdiği yeni durumla aynı sipariş (ör. 409 cevabındaki
  /// "Current status: CANCELLED").
  Order withStatus(OrderStatus s) => Order(
        orderId: orderId,
        orderCode: orderCode,
        tableId: tableId,
        tableNumber: tableNumber,
        guestSessionId: guestSessionId,
        guestLabel: guestLabel,
        status: s,
        totalAmount: totalAmount,
        customerNote: customerNote,
        createdAt: createdAt,
        expiresAt: expiresAt,
        remainingSeconds: remainingSeconds,
        paidAt: paidAt,
        preparingAt: preparingAt,
        readyAt: readyAt,
        servedAt: servedAt,
        items: items,
      );
}

/// POST /api/orders gövdesindeki tek satır.
class OrderItemRequest {
  OrderItemRequest({
    required this.itemId,
    required this.quantity,
    this.sizeCode,
    this.addOnIds = const [],
    this.removedIngredients = const [],
  });

  final int itemId;
  final int quantity;
  final String? sizeCode;
  final List<int> addOnIds;
  final List<String> removedIngredients;

  Json toJson() => {
        'itemId': itemId,
        'quantity': quantity,
        if (sizeCode != null) 'sizeCode': sizeCode,
        'addOnIds': addOnIds,
        'removedIngredients': removedIngredients,
      };
}
