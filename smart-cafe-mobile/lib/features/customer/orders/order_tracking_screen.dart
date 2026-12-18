import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/format.dart';
import '../../../core/theme.dart';
import '../../../models/order.dart';
import '../../../state/customer_tabs.dart';
import '../../../state/orders_state.dart';
import '../../../widgets/order_status.dart';
import '../customer_top_bar.dart';
import '../../../state/menu_state.dart';

/// "1 Cappuccino (Medium) · 1 Iced Oat Latte"
String itemsSummary(Order o, MenuState menu) => o.items
    .map(
      (i) =>
          '${i.quantity} ${i.itemName}${i.selectedSize == null ? '' : ' (${sizeLabel(i.selectedSize, menu.byId(i.itemId))})'}',
    )
    .join(' · ');

/// Canlı sipariş takibi (Penpot 04-cart-checkout/07-order-tracking).
/// Durum, OrdersState'in birkaç saniyelik yoklamasıyla güncellenir:
/// PAID -> PREPARING -> READY -> SERVED.
class OrderTrackingScreen extends StatefulWidget {
  const OrderTrackingScreen({super.key, required this.orderId});
  final int orderId;

  @override
  State<OrderTrackingScreen> createState() => _OrderTrackingScreenState();
}

class _OrderTrackingScreenState extends State<OrderTrackingScreen> {
  @override
  void initState() {
    super.initState();
    final orders = context.read<OrdersState>();
    if (orders.byId(widget.orderId) == null) {
      orders.load(widget.orderId).then<void>((_) {}, onError: (_) {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = context.watch<OrdersState>().byId(widget.orderId);
    return Scaffold(
      appBar: const CustomerTopBar(showBack: true),
      body: WithTableBanner(
        child: order == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text('Track your order', style: AppTheme.display(28)),
                  Text(
                    'Order ${order.orderCode} · Table ${order.tableNumber}',
                    style: const TextStyle(color: AppColors.stone),
                  ),
                  const SizedBox(height: 16),
                  _Box(
                    child: order.status.trackingStep >= 0
                        ? OrderTimeline(status: order.status)
                        : Row(
                            children: [
                              StatusPill(order.status),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Text(
                                  'This order is not being prepared.',
                                ),
                              ),
                            ],
                          ),
                  ),
                  if (order.status == OrderStatus.ready) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.vacantBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'Your order is ready. A waiter is bringing it to your table.',
                        style: TextStyle(
                          color: AppColors.vacantFg,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  _Box(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Your items',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          itemsSummary(order, context.watch<MenuState>()),
                          style: const TextStyle(color: AppColors.stone),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            const Text(
                              'Total paid',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            const Spacer(),
                            Text(
                              formatPrice(order.totalAmount),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 18,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  OutlinedButton(
                    onPressed: () {
                      context.read<CustomerTabs>().go(CustomerTab.menu);
                      Navigator.of(context).popUntil((r) => r.isFirst);
                    },
                    child: const Text('Back to menu'),
                  ),
                ],
              ),
      ),
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.sand),
    ),
    child: child,
  );
}
