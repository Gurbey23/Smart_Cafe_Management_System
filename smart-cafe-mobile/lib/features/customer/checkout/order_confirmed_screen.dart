import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/format.dart';
import '../../../core/theme.dart';
import '../../../models/payment.dart';
import '../../../state/customer_tabs.dart';
import '../customer_top_bar.dart';
import '../orders/order_tracking_screen.dart';

/// Ödeme onayı (Penpot 04-cart-checkout/05-order-confirmed).
class OrderConfirmedScreen extends StatelessWidget {
  const OrderConfirmedScreen({super.key, required this.receipt});
  final PaymentReceipt receipt;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const CustomerTopBar(showBack: true),
      body: WithTableBanner(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Order confirmed', style: AppTheme.display(28)),
            Text(
              'Order ${receipt.orderCode} · Table ${receipt.tableNumber}',
              style: const TextStyle(color: AppColors.stone),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.sand),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.check_circle_outline,
                    color: AppColors.success,
                    size: 56,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Payment successful',
                    style: TextStyle(
                      color: AppColors.success,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Your order has been sent to the barista.',
                    style: TextStyle(color: AppColors.stone),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    formatPrice(receipt.amount),
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Paid · ${receipt.maskedCard}',
                    style: const TextStyle(
                      color: AppColors.stone,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              key: const Key('track-order'),
              onPressed: () => Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (_) => OrderTrackingScreen(orderId: receipt.orderId),
                ),
              ),
              child: const Text('Track order'),
            ),
            const SizedBox(height: 8),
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
