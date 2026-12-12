import 'json.dart';
import 'order.dart';

/// POST /api/payments/simulate 200 cevabı.
class PaymentReceipt {
  PaymentReceipt({
    required this.paymentId,
    required this.txStatus,
    required this.maskedCard,
    required this.amount,
    required this.paidAt,
    required this.orderId,
    required this.orderCode,
    required this.orderStatus,
    required this.tableNumber,
    required this.items,
  });

  final int paymentId;
  final String txStatus;
  final String maskedCard;
  final double amount;
  final DateTime? paidAt;
  final int orderId;
  final String orderCode;
  final OrderStatus orderStatus;
  final String tableNumber;
  final List<OrderLine> items;

  factory PaymentReceipt.fromJson(Json j) => PaymentReceipt(
        paymentId: toIntOrNull(j['paymentId']) ?? 0,
        txStatus: j['txStatus'] as String? ?? '',
        maskedCard: j['maskedCard'] as String? ?? '',
        amount: toDouble(j['amount']),
        paidAt: toDate(j['paidAt']),
        orderId: toIntOrNull(j['orderId']) ?? 0,
        orderCode: j['orderCode'] as String? ?? '',
        orderStatus: OrderStatus.parse(j['orderStatus']),
        tableNumber: j['tableNumber'] as String? ?? '',
        items: toList(j['items'], OrderLine.fromJson),
      );
}
