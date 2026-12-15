import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../state/cart.dart';
import '../../state/customer_tabs.dart';
import '../../state/table_session.dart';
import 'ai/ai_assistant_screen.dart';
import 'cart/cart_screen.dart';
import 'customer_top_bar.dart';
import 'menu/menu_screen.dart';
import 'orders/orders_screen.dart';
import '../../state/orders_state.dart';

/// Müşteri modu kabuğu: üst bar (sayaç) sabit, alt gezinmeyle sekmeler.
class CustomerShell extends StatelessWidget {
  const CustomerShell({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<TableSession>();
    final tab = context.watch<CustomerTabs>().current;
    final count = context.select<Cart, int>((c) => c.count);
    // Ödeme bekleyen ya da hazırlanan sipariş varsa Orders sekmesinde nokta.
    final activeOrders = context.select<OrdersState, int>(
      (o) => o.inProgress.length + (o.awaitingPayment == null ? 0 : 1),
    );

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
              child: Text(
                s.lastError!.message,
                style: const TextStyle(color: AppColors.amberFg),
              ),
            ),
          Expanded(
            child: s.table == null
                ? const Center(child: CircularProgressIndicator())
                : IndexedStack(
                    index: tab.index,
                    children: const [
                      MenuScreen(),
                      AiAssistantScreen(),
                      OrdersScreen(),
                      CartScreen(),
                    ],
                  ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab.index,
        onDestinationSelected: (i) =>
            context.read<CustomerTabs>().go(CustomerTab.values[i]),
        backgroundColor: AppColors.white,
        indicatorColor: AppColors.caramelLight,
        height: 64,
        destinations: [
          const NavigationDestination(icon: Icon(Icons.menu), label: 'Menu'),
          const NavigationDestination(
            icon: Icon(Icons.auto_awesome_outlined),
            selectedIcon: Icon(Icons.auto_awesome),
            label: 'AI Assistant',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: activeOrders > 0,
              smallSize: 8,
              backgroundColor: AppColors.copper,
              child: const Icon(Icons.receipt_long_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: activeOrders > 0,
              smallSize: 8,
              backgroundColor: AppColors.copper,
              child: const Icon(Icons.receipt_long),
            ),
            label: 'Orders',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: count > 0,
              label: Text('$count'),
              backgroundColor: AppColors.copper,
              child: const Icon(Icons.shopping_bag_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: count > 0,
              label: Text('$count'),
              backgroundColor: AppColors.copper,
              child: const Icon(Icons.shopping_bag),
            ),
            label: 'Cart',
          ),
        ],
      ),
    );
  }
}
