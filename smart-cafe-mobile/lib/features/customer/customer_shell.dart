import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../state/table_session.dart';
import 'customer_top_bar.dart';

/// Müşteri modu kabuğu: üst bar (sayaç) sabit, gövde sekmelere göre değişir.
/// Menü, AI, sepet ve siparişler sonraki kısımlarda bu kabuğa eklenecek.
class CustomerShell extends StatelessWidget {
  const CustomerShell({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<TableSession>();
    final table = s.table;
    return Scaffold(
      appBar: const CustomerTopBar(),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TableExpiredBanner(),
          if (s.lastError != null)
            Container(
              color: AppColors.amberBg,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(s.lastError!.message,
                  style: const TextStyle(color: AppColors.amberFg)),
            ),
          Expanded(
            child: table == null
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text('You’re at ${tableLabel(table.tableNumber)}',
                          style: AppTheme.display(28)),
                      const SizedBox(height: 4),
                      Text('${table.capacity} seats · ${table.zone}',
                          style: const TextStyle(color: AppColors.stone)),
                      const SizedBox(height: 24),
                      const Text(
                        'Your table has 5 minutes to place its first order. '
                        'Anyone at the table can add 3 more minutes once.',
                      ),
                      const SizedBox(height: 32),
                      OutlinedButton(
                        onPressed: s.leave,
                        child: const Text('Leave table'),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
