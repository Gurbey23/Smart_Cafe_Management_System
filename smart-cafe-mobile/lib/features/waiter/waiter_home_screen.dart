import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../state/app_session.dart';
import '../../widgets/brand.dart';

/// Garson modu kabuğu. Hazır siparişler, uyarılar ve masa haritası
/// sonraki kısımda bu ekrana eklenecek.
class WaiterHomeScreen extends StatelessWidget {
  const WaiterHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<AppSession>();
    final staff = session.staff;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BrandMark(
                trailing: TextButton.icon(
                  onPressed: session.logoutWaiter,
                  icon: const Icon(Icons.logout, size: 18),
                  label: const Text('Sign out'),
                ),
              ),
              const SizedBox(height: 32),
              Text('Hello, ${staff?.fullName ?? ''}',
                  style: AppTheme.display(24)),
              const SizedBox(height: 4),
              Text(staff?.email ?? '',
                  style: const TextStyle(color: AppColors.stone)),
            ],
          ),
        ),
      ),
    );
  }
}
