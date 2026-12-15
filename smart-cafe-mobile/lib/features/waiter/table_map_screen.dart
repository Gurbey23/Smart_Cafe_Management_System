import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../models/table.dart';
import '../../state/waiter_state.dart';
import '../customer/customer_top_bar.dart' show tableLabel;
import 'ready_orders_screen.dart';
import 'waiter_widgets.dart';

(Color bg, Color fg) tableColors(TableStatus s) => switch (s) {
      TableStatus.vacant => (AppColors.vacantBg, AppColors.vacantFg),
      TableStatus.occupied => (AppColors.occupiedBg, AppColors.occupiedFg),
      TableStatus.reserved => (AppColors.reservedBg, AppColors.reservedFg),
      TableStatus.unknown => (AppColors.sand, AppColors.stone),
    };

String tableStatusLabel(TableStatus s) => switch (s) {
      TableStatus.vacant => 'Vacant',
      TableStatus.occupied => 'Occupied',
      TableStatus.reserved => 'Reserved',
      TableStatus.unknown => 'Unknown',
    };

/// Canlı masa haritası (Penpot 05-live-table-map/03-staff-table-map,
/// 04-staff-table-details-active-order). Tek kat, 12 masa; 3 sn'de bir yenilenir.
class TableMapScreen extends StatefulWidget {
  const TableMapScreen({super.key});

  @override
  State<TableMapScreen> createState() => _TableMapScreenState();
}

class _TableMapScreenState extends State<TableMapScreen> {
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final w = context.watch<WaiterState>();
    final tables = w.tables;
    final selected = _selected == null ? null : w.tableById(_selected!);

    return RefreshIndicator(
      onRefresh: w.refresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Live table map', style: AppTheme.display(28)),
          const Text('Manage table availability', style: TextStyle(color: AppColors.stone)),
          const SizedBox(height: 12),
          for (final a in w.alerts) ...[
            TableAlertCard(table: a),
            const SizedBox(height: 10),
          ],
          Row(
            children: [
              for (final s in [TableStatus.vacant, TableStatus.occupied, TableStatus.reserved]) ...[
                if (s != TableStatus.vacant) const SizedBox(width: 8),
                Expanded(child: _Legend(status: s, count: w.countOf(s))),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Text('${tables.length} tables · single floor',
              style: const TextStyle(color: AppColors.stone, fontSize: 13)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.sand),
            ),
            child: Column(
              children: [
                Container(
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.caramelLight,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text('BAR / PICKUP',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 1)),
                ),
                const SizedBox(height: 16),
                if (!w.loaded)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: CircularProgressIndicator(),
                  )
                else
                  GridView.count(
                    crossAxisCount: 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 14,
                    childAspectRatio: 1.15,
                    children: [
                      for (final t in tables)
                        _TableTile(
                          table: t,
                          alert: w.hasAlert(t.tableId),
                          readyCount: w.readyFor(t.tableId).length,
                          selected: t.tableId == _selected,
                          onTap: () => setState(() => _selected = t.tableId == _selected ? null : t.tableId),
                        ),
                    ],
                  ),
                const SizedBox(height: 12),
                const Text('ENTRANCE',
                    style: TextStyle(color: AppColors.stone, fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 1)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (selected == null)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.sand),
              ),
              child: const Row(
                children: [
                  Icon(Icons.circle, size: 10, color: AppColors.success),
                  SizedBox(width: 8),
                  Expanded(child: Text('Live status · select a table to view its details.')),
                ],
              ),
            )
          else
            TableDetailsPanel(table: selected),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.status, required this.count});
  final TableStatus status;
  final int count;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = tableColors(status);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text('${tableStatusLabel(status)} $count',
          style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 13)),
    );
  }
}

/// Masa: numara, kişi sayısı; sandalyeler 2 kişilikte üst/alt, 4 kişilikte
/// dört yanda. Uyarılı masa kırmızı halka ve ünlem taşır.
class _TableTile extends StatelessWidget {
  const _TableTile({
    required this.table,
    required this.alert,
    required this.readyCount,
    required this.selected,
    required this.onTap,
  });

  final CafeTable table;
  final bool alert;
  final int readyCount;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = tableColors(table.status);
    final four = table.capacity >= 4;
    Widget chair({required bool vertical}) => Container(
          width: vertical ? 6 : 22,
          height: vertical ? 22 : 6,
          decoration: BoxDecoration(color: fg, borderRadius: BorderRadius.circular(3)),
        );

    return Semantics(
      button: true,
      selected: selected,
      label: '${tableLabel(table.tableNumber)}, ${table.capacity} seats, ${tableStatusLabel(table.status)}'
          '${alert ? ', needs attention' : ''}',
      child: GestureDetector(
        key: Key('table-${table.tableId}'),
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Positioned(top: 0, child: chair(vertical: false)),
            Positioned(bottom: 0, child: chair(vertical: false)),
            if (four) Positioned(left: 4, child: chair(vertical: true)),
            if (four) Positioned(right: 4, child: chair(vertical: true)),
            Container(
              margin: const EdgeInsets.symmetric(vertical: 5, horizontal: 10),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: selected ? AppColors.ink : (alert ? AppColors.alertFg : fg),
                  width: selected || alert ? 2.5 : 1.2,
                ),
              ),
              alignment: Alignment.center,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(table.tableNumber.replaceFirst(RegExp(r'^[Tt]'), ''),
                      style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 18)),
                  Text('${table.capacity} seats', style: TextStyle(color: fg, fontSize: 11)),
                ],
              ),
            ),
            if (alert || readyCount > 0)
              Positioned(
                top: 2,
                right: 6,
                child: Container(
                  width: 18,
                  height: 18,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: alert ? AppColors.alertFg : AppColors.success,
                    shape: BoxShape.circle,
                  ),
                  child: Text(alert ? '!' : '$readyCount',
                      style: const TextStyle(color: AppColors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Seçili masanın durumu ve Masayı Boşalt.
class TableDetailsPanel extends StatelessWidget {
  const TableDetailsPanel({super.key, required this.table});
  final CafeTable table;

  @override
  Widget build(BuildContext context) {
    final w = context.watch<WaiterState>();
    final active = w.activeOrderOf(table);
    final ready = w.readyFor(table.tableId);
    final occupied = table.status == TableStatus.occupied;

    final (title, subtitle) = switch ((table.status, active)) {
      (TableStatus.vacant, _) => ('Vacant', 'Ready for new guests'),
      (TableStatus.reserved, _) => ('Reserved', 'Held for upcoming guests'),
      (_, ActiveOrderState.ready) => ('Active order', '${ready.length} ready for delivery'),
      (_, ActiveOrderState.active) => ('Active order', 'Awaiting payment or being prepared'),
      _ when !table.hasRunningTimer => ('Occupied', 'Order paid · timer stopped'),
      _ => ('Occupied', 'Table timer running'),
    };

    return Container(
      key: Key('details-${table.tableId}'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.sand),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('${tableLabel(table.tableNumber)} · $title',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
          Text('$subtitle · ${table.capacity} seats', style: const TextStyle(color: AppColors.stone)),
          if (ready.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final o in ready)
              TextButton(
                onPressed: () => openReadyOrder(context, o),
                style: TextButton.styleFrom(alignment: Alignment.centerLeft),
                child: Text('Deliver ${o.orderCode}  →'),
              ),
          ],
          if (occupied) ...[
            const SizedBox(height: 12),
            VacantButton(table: table),
            if (!w.canVacate(table))
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text('Cannot vacate until active orders are served.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.stone, fontSize: 12)),
              ),
          ],
        ],
      ),
    );
  }
}
