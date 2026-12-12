import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import 'core/api/api_client.dart';
import 'core/api/smart_cafe_api.dart';
import 'core/storage/session_store.dart';
import 'state/ai_chat.dart';
import 'state/app_session.dart';
import 'state/cart.dart';
import 'state/customer_tabs.dart';
import 'state/menu_state.dart';
import 'state/table_session.dart';

/// Uygulamanın tüm durum nesneleri ve aralarındaki bağlar.
/// main.dart ve testler aynı kurulumu kullanır.
class AppScope {
  AppScope._(this.store, this.app, this.api, this.table, this.menu, this.cart, this.chat, this.tabs);

  final SessionStore store;
  final AppSession app;
  final SmartCafeApi api;
  final TableSession table;
  final MenuState menu;
  final Cart cart;
  final AiChat chat;
  final CustomerTabs tabs;

  static Future<AppScope> create(
    SessionStore store, {
    ApiClient Function(AppSession app)? client,
    Duration tablePoll = const Duration(seconds: 5),
    DateTime Function()? clock,
  }) async {
    final app = AppSession(store);
    final api = SmartCafeApi(client?.call(app) ??
        ApiClient(readToken: () => app.staffToken, onUnauthorized: app.handleUnauthorized));
    app.attachApi(api);
    await app.restore();

    final table = TableSession(api: api, store: store, app: app, pollEvery: tablePoll, clock: clock);
    final scope = AppScope._(store, app, api, table, MenuState(api), Cart(), AiChat(api), CustomerTabs());

    // Müşteri masadan ayrılınca (ya da garson boşaltınca) sepet, sohbet ve
    // filtreler bir sonraki misafire kalmasın.
    var wasCustomer = app.mode == AppMode.customer;
    app.addListener(() {
      final isCustomer = app.mode == AppMode.customer;
      if (wasCustomer && !isCustomer) scope._resetCustomer();
      wasCustomer = isCustomer;
    });

    await table.restore();
    return scope;
  }

  void _resetCustomer() {
    cart.clear();
    chat.reset();
    menu.reset();
    tabs.go(CustomerTab.menu);
  }

  List<SingleChildWidget> get providers => [
        Provider<SmartCafeApi>.value(value: api),
        ChangeNotifierProvider<AppSession>.value(value: app),
        ChangeNotifierProvider<TableSession>.value(value: table),
        ChangeNotifierProvider<MenuState>.value(value: menu),
        ChangeNotifierProvider<Cart>.value(value: cart),
        ChangeNotifierProvider<AiChat>.value(value: chat),
        ChangeNotifierProvider<CustomerTabs>.value(value: tabs),
      ];
}
