import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_exception.dart';
import '../../core/api/smart_cafe_api.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/order.dart';
import '../../state/waiter_state.dart';
import '../../widgets/brand.dart';
import '../customer/customer_top_bar.dart' show tableLabel;
import 'waiter_widgets.dart';
import '../../state/menu_state.dart';

/// Teslime hazır siparişler (Penpot 02-ready-orders, 07-no-ready-orders).
class ReadyOrdersScreen extends StatelessWidget {
  const ReadyOrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final w = context.watch<WaiterState>();
    final now = context.read<SmartCafeApi>().clock.now();
    final ready = w.readyOrders;
    return RefreshIndicator(
      onRefresh: w.refresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Ready orders', style: AppTheme.display(28)),
          Text(
            ready.isEmpty
                ? 'Nothing waiting for delivery'
                : '${ready.length} ${ready.length == 1 ? 'order' : 'orders'} waiting for delivery',
            style: const TextStyle(color: AppColors.stone),
          ),
          const SizedBox(height: 16),
          if (!w.loaded)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (ready.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Column(
                children: [
                  Icon(Icons.check_circle_outline, color: AppColors.success, size: 40),
                  SizedBox(height: 8),
                  Text('No ready orders', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
                  Text('New orders appear here as soon as the barista marks them ready.',
                      textAlign: TextAlign.center, style: TextStyle(color: AppColors.stone)),
                ],
              ),
            )
          else
            for (final o in ready) ...[
              ReadyOrderCard(order: o, nowUtc: now, onOpen: () => openReadyOrder(context, o)),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}

void openReadyOrder(BuildContext context, Order o) => Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ReadyOrderDetailScreen(orderId: o.orderId, initial: o)),
    );

/// Sipariş detayı + "Mark as delivered" (Penpot 03-order-details,
/// 04-confirm-delivery). PATCH /api/waiter/orders/{id}/serve: READY -> SERVED.
class ReadyOrderDetailScreen extends StatelessWidget {
  const ReadyOrderDetailScreen({super.key, required this.orderId, required this.initial});
  final int orderId;
  final Order initial;

  Future<void> _deliver(BuildContext context, Order o) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Confirm delivery?', textAlign: TextAlign.center, style: AppTheme.display(22)),
              const SizedBox(height: 8),
              Text('${o.orderCode} · ${tableLabel(o.tableNumber)}',
                  textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              const Text('Confirm all items reached the guests.',
                  textAlign: TextAlign.center, style: TextStyle(color: AppColors.stone)),
              const SizedBox(height: 20),
              FilledButton(
                key: const Key('confirm-delivery'),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Confirm delivery'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ],
          ),
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await context.read<WaiterState>().serve(o.orderId);
      if (!context.mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(SnackBar(content: Text('${o.orderCode} delivered to ${tableLabel(o.tableNumber)}.')));
    } on ApiException catch (e) {
      if (context.mounted) showMessage(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = context.watch<WaiterState>();
    final o = w.readyOrders.where((x) => x.orderId == orderId).firstOrNull ?? initial;
    final count = o.items.fold<int>(0, (n, i) => n + i.quantity);
    return Scaffold(
      appBar: AppBar(title: const Text('Smart Café')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(o.orderCode, style: AppTheme.display(28)),
          const Text('Ready for delivery', style: TextStyle(color: AppColors.stone)),
          const SizedBox(height: 16),
          _Box(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tableLabel(o.tableNumber), style: AppTheme.display(24)),
                      Text('$count ${count == 1 ? 'item' : 'items'} · Dine-in',
                          style: const TextStyle(color: AppColors.stone)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.vacantBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text('Ready',
                      style: TextStyle(color: AppColors.vacantFg, fontWeight: FontWeight.w700, fontSize: 12)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _Box(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Order items', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
                for (final i in o.items)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${i.quantity} × ${i.itemName}${i.selectedSize == null ? '' : ' · ${sizeLabel(i.selectedSize, context.watch<MenuState>().byId(i.itemId))}'}',
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        if (i.selectedAddOns.isNotEmpty || i.removedIngredients.isNotEmpty)
                          Text(
                            [...i.selectedAddOns, ...i.removedIngredients.map((r) => 'No $r')].join(' · '),
                            style: const TextStyle(color: AppColors.stone, fontSize: 13),
                          ),
                      ],
                    ),
                  ),
                if (o.customerNote != null && o.customerNote!.isNotEmpty) ...[
                  const Divider(height: 24, color: AppColors.sand),
                  Text('Note: ${o.customerNote}', style: const TextStyle(fontStyle: FontStyle.italic)),
                ],
                const Divider(height: 24, color: AppColors.sand),
                Row(children: [
                  const Text('Paid', style: TextStyle(color: AppColors.stone)),
                  const Spacer(),
                  Text(formatPrice(o.totalAmount), style: const TextStyle(fontWeight: FontWeight.w700)),
                ]),
              ],
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            key: const Key('mark-delivered'),
            onPressed: w.isServing(o.orderId) ? null : () => _deliver(context, o),
            child: const Text('Mark as delivered'),
          ),
        ],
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
