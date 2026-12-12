import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/theme.dart';
import 'features/customer/customer_shell.dart';
import 'features/start/welcome_screen.dart';
import 'features/waiter/waiter_home_screen.dart';
import 'state/app_session.dart';

class SmartCafeApp extends StatelessWidget {
  const SmartCafeApp({super.key});

  @override
  Widget build(BuildContext context) {
    final mode = context.select<AppSession, AppMode>((s) => s.mode);
    return MaterialApp(
      title: 'Smart Café',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      // Mod değişince kök ekran değişir (ValueKey yığını sıfırlar).
      home: switch (mode) {
        AppMode.waiter => const WaiterHomeScreen(key: ValueKey('waiter')),
        AppMode.customer => const CustomerShell(key: ValueKey('customer')),
        _ => const WelcomeScreen(key: ValueKey('welcome')),
      },
    );
  }
}
