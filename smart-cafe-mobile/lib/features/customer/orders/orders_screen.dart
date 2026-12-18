import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/format.dart';
import '../../../core/table_timer.dart';
import '../../../core/theme.dart';
import '../../../models/order.dart';
import '../../../state/customer_tabs.dart';
import '../../../state/orders_state.dart';
import '../../../widgets/countdown.dart';
import '../../../widgets/order_status.dart';
import '../checkout/payment_screen.dart';
import 'order_tracking_screen.dart';
import '../../../state/menu_state.dart';

/// Siparişlerim (Penpot my-orders, empty-my-order). Aktif sipariş varken
/// yeni sipariş vermek serbest; her sipariş ayrı kartta takip edilir.
class OrdersScreen extends StatelessWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<OrdersState>();
    final orders = state.orders;

    return RefreshIndicator(
      onRefresh: state.refresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('My Orders', style: AppTheme.display(28)),
          const Text(
            'Track your orders at this table',
            style: TextStyle(color: AppColors.stone),
          ),
          const SizedBox(height: 16),
          if (orders.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 24),
                  Text('No active orders yet', style: AppTheme.display(22)),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: () =>
                        context.read<CustomerTabs>().go(CustomerTab.menu),
                    child: const Text('Back to Menu'),
                  ),
                ],
              ),
            )
          else
            for (final o in orders) ...[
              _OrderCard(order: o),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    final awaiting = order.status == OrderStatus.underReview;
    final ordersState = context.watch<OrdersState>();
    final limit = ordersState.payLimit(order.orderId);
    final tracked = order.status.trackingStep >= 0;
    final count = order.items.fold<int>(0, (n, i) => n + i.quantity);

    return Material(
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.sand),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => awaiting
                ? PaymentScreen(orderId: order.orderId)
                : OrderTrackingScreen(orderId: order.orderId),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Order ${order.orderCode}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                          ),
                        ),
                        Text(
                          'Table ${order.tableNumber} · $count ${count == 1 ? 'item' : 'items'}',
                          style: const TextStyle(
                            color: AppColors.stone,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  StatusPill(order.status),
                ],
              ),
              if (tracked) ...[
                const Divider(height: 24, color: AppColors.sand),
                const Text(
                  'Order status',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                OrderProgressBar(status: order.status),
              ],
              if (awaiting && limit != null) ...[
                const SizedBox(height: 12),
                Countdown(
                  until: limit.until,
                  now: ordersState.now,
                  onExpired: ordersState.refresh,
                  builder: (context, r) => Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.amberBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Pay within',
                            style: TextStyle(
                              color: AppColors.amberFg,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Text(
                          formatRemaining(r),
                          style: const TextStyle(
                            color: AppColors.amberFg,
                            fontWeight: FontWeight.w800,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const Divider(height: 24, color: AppColors.sand),
              const Text(
                'Order details',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              for (final i in order.items)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${i.quantity} × ${i.itemName}${i.selectedSize == null ? '' : ' · ${sizeLabel(i.selectedSize, context.watch<MenuState>().byId(i.itemId))}'}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (i.selectedAddOns.isNotEmpty ||
                                i.removedIngredients.isNotEmpty)
                              Text(
                                [
                                  ...i.selectedAddOns,
                                  ...i.removedIngredients.map((r) => 'No $r'),
                                ].join(' · '),
                                style: const TextStyle(
                                  color: AppColors.stone,
                                  fontSize: 12,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Text(formatPrice(i.lineTotal)),
                    ],
                  ),
                ),
              if (order.customerNote != null &&
                  order.customerNote!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'Note: ${order.customerNote}',
                  style: const TextStyle(
                    color: AppColors.stone,
                    fontSize: 13,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
              const Divider(height: 24, color: AppColors.sand),
              Row(
                children: [
                  Text(
                    tracked ? 'Total paid' : 'Total',
                    style: const TextStyle(fontWeight: FontWeight.w700),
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
              if (tracked)
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text(
                    'Payment successful',
                    style: TextStyle(
                      color: AppColors.success,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
              if (awaiting) ...[
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => PaymentScreen(orderId: order.orderId),
                    ),
                  ),
                  child: const Text('Continue to payment'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
