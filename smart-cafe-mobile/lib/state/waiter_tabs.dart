import 'package:flutter/foundation.dart';

enum WaiterTab { overview, orders, tables, profile }

/// Garson alt gezinme sekmesi; kartlardan sekme değiştirmek için.
class WaiterTabs extends ChangeNotifier {
  WaiterTab _current = WaiterTab.overview;

  WaiterTab get current => _current;

  void go(WaiterTab tab) {
    if (tab == _current) return;
    _current = tab;
    notifyListeners();
  }
}
