import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/smart_cafe_api.dart';
import '../../core/theme.dart';
import '../../state/app_session.dart';
import '../../state/waiter_state.dart';
import '../../state/waiter_tabs.dart';
import 'ready_orders_screen.dart';
import 'table_map_screen.dart';
import 'waiter_widgets.dart';

/// Garson modu kabuğu (Penpot 06-waiter-mobile): Overview, Orders, Tables,
/// Profile. Veriler WaiterState'te 3 sn'de bir yenilenir.
class WaiterHomeScreen extends StatelessWidget {
  const WaiterHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final tab = context.watch<WaiterTabs>().current;
    final w = context.watch<WaiterState>();
    final readyCount = w.readyOrders.length;
    final alertCount = w.alerts.length;

    return Scaffold(
      appBar: AppBar(
        title: Text('Smart Café', style: AppTheme.display(20)),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: Text('STAFF',
                style: TextStyle(color: AppColors.stone, fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 1)),
          ),
        ],
        shape: const Border(bottom: BorderSide(color: AppColors.sand)),
      ),
      body: Column(
        children: [
          if (w.error != null)
            Container(
              width: double.infinity,
              color: AppColors.amberBg,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(w.error!.message, style: const TextStyle(color: AppColors.amberFg)),
            ),
          Expanded(
            child: IndexedStack(
              index: tab.index,
              children: const [_Overview(), ReadyOrdersScreen(), TableMapScreen(), _Profile()],
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab.index,
        onDestinationSelected: (i) => context.read<WaiterTabs>().go(WaiterTab.values[i]),
        backgroundColor: AppColors.white,
        indicatorColor: AppColors.caramelLight,
        height: 64,
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Overview',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: readyCount > 0,
              label: Text('$readyCount'),
              backgroundColor: AppColors.success,
              child: const Icon(Icons.room_service_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: readyCount > 0,
              label: Text('$readyCount'),
              backgroundColor: AppColors.success,
              child: const Icon(Icons.room_service),
            ),
            label: 'Orders',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: alertCount > 0,
              label: Text('$alertCount'),
              backgroundColor: AppColors.alertFg,
              child: const Icon(Icons.table_restaurant_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: alertCount > 0,
              label: Text('$alertCount'),
              backgroundColor: AppColors.alertFg,
              child: const Icon(Icons.table_restaurant),
            ),
            label: 'Tables',
          ),
          const NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

/// Penpot 01-waiter-dashboard: uyarılar en üstte, sonra özet ve hazırlar.
class _Overview extends StatelessWidget {
  const _Overview();

  @override
  Widget build(BuildContext context) {
    final w = context.watch<WaiterState>();
    final staff = context.watch<AppSession>().staff;
    final now = context.read<SmartCafeApi>().clock.now();
    final tabs = context.read<WaiterTabs>();
    final ready = w.readyOrders;

    return RefreshIndicator(
      onRefresh: w.refresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Floor service', style: AppTheme.display(28)),
          Text('Hello, ${staff?.fullName ?? ''} · your shift at a glance',
              style: const TextStyle(color: AppColors.stone)),
          const SizedBox(height: 16),
          for (final a in w.alerts) ...[
            TableAlertCard(table: a),
            const SizedBox(height: 10),
          ],
          Row(
            children: [
              Expanded(child: _Stat(label: 'Ready orders', value: ready.length)),
              const SizedBox(width: 10),
              Expanded(child: _Stat(label: 'Occupied tables', value: w.occupiedCount)),
            ],
          ),
          const SectionTitle('Ready for delivery'),
          if (ready.isEmpty)
            const Text('No orders waiting right now.', style: TextStyle(color: AppColors.stone))
          else
            for (final o in ready.take(3)) ...[
              ReadyOrderCard(order: o, nowUtc: now, onOpen: () => openReadyOrder(context, o)),
              const SizedBox(height: 10),
            ],
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => tabs.go(WaiterTab.orders),
            child: const Text('View all ready orders'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => tabs.go(WaiterTab.tables),
            child: const Text('Open table map'),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.sand),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: AppColors.stone)),
            const SizedBox(height: 4),
            Text('$value', style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
          ],
        ),
      );
}

class _Profile extends StatelessWidget {
  const _Profile();

  @override
  Widget build(BuildContext context) {
    final session = context.watch<AppSession>();
    final staff = session.staff;
    final initials = (staff?.fullName ?? '?')
        .split(' ')
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0])
        .join();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Profile', style: AppTheme.display(28)),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.sand),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: AppColors.espresso,
                child: Text(initials,
                    style: const TextStyle(color: AppColors.white, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(staff?.fullName ?? '', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
                    Text(staff?.email ?? '', style: const TextStyle(color: AppColors.stone)),
                    Text(staff?.role ?? '', style: const TextStyle(color: AppColors.stone, fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          key: const Key('sign-out'),
          onPressed: session.logoutWaiter,
          icon: const Icon(Icons.logout),
          label: const Text('Sign out'),
        ),
      ],
    );
  }
}
