import 'package:flutter/foundation.dart';

enum CustomerTab { menu, assistant, orders, cart }

/// Müşteri alt gezinme sekmesi; başka ekranlardan sekme değiştirmek için.
class CustomerTabs extends ChangeNotifier {
  CustomerTab _current = CustomerTab.menu;

  CustomerTab get current => _current;

  void go(CustomerTab tab) {
    if (tab == _current) return;
    _current = tab;
    notifyListeners();
  }
}
