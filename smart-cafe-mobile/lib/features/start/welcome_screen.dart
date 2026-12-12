import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../widgets/brand.dart';
import '../waiter/waiter_login_screen.dart';

/// Açılış ekranı (Penpot 02-customer-mobile/01-welcome).
/// Müşteri girişsiz devam eder; personel sağ üstten giriş yapar.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  void _openStaffLogin(BuildContext context) => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const WaiterLoginScreen()),
      );

  void _tableEntry(BuildContext context) =>
      showMessage(context, 'Table check-in arrives in the next update.');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, c) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: c.maxHeight - 28),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    BrandMark(
                      trailing: TextButton(
                        onPressed: () => _openStaffLogin(context),
                        child: const Text('Staff'),
                      ),
                    ),
                    const SizedBox(height: 48),
                    Text(
                      'Welcome to\nSmart Café.',
                      textAlign: TextAlign.center,
                      style: AppTheme.display(28),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Good coffee. Thoughtful service.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.stone),
                    ),
                    const SizedBox(height: 32),
                    Center(
                      child: Container(
                        width: 144,
                        height: 144,
                        decoration: BoxDecoration(
                          color: AppColors.caramelLight,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(Icons.qr_code_2,
                            size: 104, color: AppColors.espresso),
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Scan the QR code on your table\nto get started.',
                      textAlign: TextAlign.center,
                    ),
                    const Spacer(),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: () => _tableEntry(context),
                      child: const Text('Scan QR Code'),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text('or',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.stone)),
                    ),
                    OutlinedButton(
                      onPressed: () => _tableEntry(context),
                      child: const Text('Enter Table Code'),
                    ),
                    const SizedBox(height: 32),
                    const FooterNote(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
