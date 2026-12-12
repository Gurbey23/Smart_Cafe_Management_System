import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_exception.dart';
import '../../core/theme.dart';
import '../../models/order.dart';
import '../../models/table.dart';
import '../../state/waiter_state.dart';
import '../../widgets/brand.dart';
import '../customer/customer_top_bar.dart' show tableLabel;

/// "Ready 2 min ago"
String readyAgo(Order o, DateTime nowUtc) {
  final at = o.readyAt;
  if (at == null) return 'Ready';
  final m = nowUtc.difference(at).inMinutes;
  return m <= 0 ? 'Ready just now' : 'Ready $m min ago';
}

/// "2 items · Cappuccino, Cheesecake"
String orderBrief(Order o) {
  final count = o.items.fold<int>(0, (n, i) => n + i.quantity);
  final names = o.items.map((i) => i.itemName).toSet().join(', ');
  return '$count ${count == 1 ? 'item' : 'items'} · $names';
}

/// Masa kontrol uyarısı (8 dk): kırmızı kart; zemin #FEE2E2, sol kenarlık,
/// ikon ve başlık #B91C1C. Liste ve haritanın en üstünde gösterilir.
class TableAlertCard extends StatelessWidget {
  const TableAlertCard({super.key, required this.table});
  final CafeTable table;

  @override
  Widget build(BuildContext context) {
    // Uyarı ortak süre bitince düşer: uzatılmışsa 5 + 3 = 8 dk.
    final minutes = table.sessionExtended ? 8 : 5;
    return Container(
      key: Key('alert-${table.tableId}'),
      decoration: BoxDecoration(
        color: AppColors.alertBg,
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 5, color: AppColors.alertFg),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.warning_amber_rounded, color: AppColors.alertFg),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Table ${table.tableNumber} · $minutes min without a paid order',
                                style: const TextStyle(
                                  color: AppColors.alertFg,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const Text('Check on the table.',
                                  style: TextStyle(color: AppColors.ink, fontSize: 13)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(child: VacantButton(table: table, compact: true)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => context.read<WaiterState>().dismissAlert(table.tableId),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 44),
                              side: const BorderSide(color: AppColors.alertFg),
                              foregroundColor: AppColors.alertFg,
                              backgroundColor: AppColors.white,
                            ),
                            child: const Text('Dismiss'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Masayı Boşalt (VACANT)". Masada aktif sipariş (UNDER_REVIEW, PAID,
/// PREPARING, READY) varken soluk ve tıklanamaz: zemin #E8DFD3, kenar
/// #DFD3C3, yazı #786B60. 409 gelirse açıklayıcı uyarı gösterilir.
class VacantButton extends StatelessWidget {
  const VacantButton({super.key, required this.table, this.compact = false});
  final CafeTable table;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final w = context.watch<WaiterState>();
    final enabled = w.canVacate(table);
    final busy = w.isVacating(table.tableId);
    final height = compact ? 44.0 : 48.0;

    if (!enabled) {
      return Semantics(
        button: true,
        enabled: false,
        label: 'Mark Vacant, unavailable while the table has an active order',
        child: Container(
          key: Key('vacant-disabled-${table.tableId}'),
          height: height,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.sand,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.sandDark),
          ),
          child: const Text('Mark Vacant',
              style: TextStyle(color: AppColors.stone, fontWeight: FontWeight.w600)),
        ),
      );
    }

    return FilledButton(
      key: Key('vacant-${table.tableId}'),
      onPressed: busy ? null : () => confirmVacate(context, table),
      style: FilledButton.styleFrom(minimumSize: Size(0, height)),
      child: busy
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.espresso),
            )
          : const Text('Mark Vacant'),
    );
  }
}

/// Onay -> PATCH vacant. 409: masada aktif sipariş var.
Future<void> confirmVacate(BuildContext context, CafeTable table) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Mark ${tableLabel(table.tableNumber)} as vacant?'),
      content: const Text('Do this after the guests have left and the table is clean.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
          child: const Text('Confirm vacant'),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  try {
    await context.read<WaiterState>().vacate(table.tableId);
    if (context.mounted) showMessage(context, '${tableLabel(table.tableNumber)} is now vacant.');
  } on ApiException catch (e) {
    if (!context.mounted) return;
    if (e.isConflict) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.block, color: AppColors.alertFg),
          title: Text('${tableLabel(table.tableNumber)} still has an active order'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'An order at this table is awaiting payment, being prepared or '
                'waiting for delivery. Serve it (or let it be cancelled) before '
                'marking the table vacant.',
              ),
              const SizedBox(height: 8),
              Text(e.message, style: const TextStyle(color: AppColors.stone, fontSize: 12)),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
          ],
        ),
      );
    } else {
      showMessage(context, e.message);
    }
  }
}

/// Hazır sipariş kartı (Penpot 02-ready-orders).
class ReadyOrderCard extends StatelessWidget {
  const ReadyOrderCard({super.key, required this.order, required this.nowUtc, required this.onOpen});
  final Order order;
  final DateTime nowUtc;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AppColors.sand),
        ),
        child: InkWell(
          key: Key('ready-${order.orderId}'),
          borderRadius: BorderRadius.circular(12),
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('${order.orderCode}  ·  ${tableLabel(order.tableNumber)}',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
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
                const SizedBox(height: 4),
                Text(orderBrief(order), style: const TextStyle(color: AppColors.stone)),
                Text(readyAgo(order, nowUtc), style: const TextStyle(color: AppColors.stone, fontSize: 12)),
                const SizedBox(height: 6),
                const Text('View order  →', style: TextStyle(fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ),
      );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 10),
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 20)),
      );
}
