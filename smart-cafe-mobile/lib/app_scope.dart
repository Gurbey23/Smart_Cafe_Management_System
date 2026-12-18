import 'dart:async';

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
import 'state/orders_state.dart';
import 'state/table_session.dart';
import 'state/waiter_state.dart';
import 'state/waiter_tabs.dart';

/// Uygulamanın tüm durum nesneleri ve aralarındaki bağlar.
/// main.dart ve testler aynı kurulumu kullanır.
class AppScope {
  AppScope._(
    this.store,
    this.app,
    this.api,
    this.table,
    this.menu,
    this.cart,
    this.chat,
    this.tabs,
    this.orders,
    this.waiter,
    this.waiterTabs,
  );

  final SessionStore store;
  final AppSession app;
  final SmartCafeApi api;
  final TableSession table;
  final MenuState menu;
  final Cart cart;
  final AiChat chat;
  final CustomerTabs tabs;
  final OrdersState orders;
  final WaiterState waiter;
  final WaiterTabs waiterTabs;

  static Future<AppScope> create(
    SessionStore store, {
    ApiClient Function(AppSession app)? client,
    Duration tablePoll = const Duration(seconds: 5),
    Duration ordersPoll = const Duration(seconds: 4),
    Duration waiterPoll = const Duration(seconds: 3),
    Duration menuPoll = const Duration(seconds: 15),
    DateTime Function()? clock,
  }) async {
    final app = AppSession(store);
    final api = SmartCafeApi(
      client?.call(app) ??
          ApiClient(
            readToken: () => app.staffToken,
            onUnauthorized: app.handleUnauthorized,
          ),
    );
    app.attachApi(api);
    await app.restore();

    final table = TableSession(
      api: api,
      store: store,
      app: app,
      pollEvery: tablePoll,
      clock: clock,
    );
    final cart = Cart();
    final orders = OrdersState(
      api: api,
      app: app,
      table: table,
      cart: cart,
      pollEvery: ordersPoll,
      clock: clock,
    );
    final scope = AppScope._(
      store,
      app,
      api,
      table,
      MenuState(api),
      cart,
      AiChat(api),
      CustomerTabs(),
      orders,
      WaiterState(api, pollEvery: waiterPoll),
      WaiterTabs(),
    );

    // Müşteri masadan ayrılınca (ya da garson boşaltınca) sepet, sohbet ve
    // filtreler bir sonraki misafire kalmasın.
    var wasCustomer = app.mode == AppMode.customer;
    var wasWaiter = app.mode == AppMode.waiter;
    app.addListener(() {
      final isCustomer = app.mode == AppMode.customer;
      if (wasCustomer && !isCustomer) scope._resetCustomer();
      if (!wasCustomer && isCustomer) {
        orders.start();
        scope._startMenuPolling(menuPoll, now: true);
      }
      wasCustomer = isCustomer;

      // Garson modu: girişte 3 sn'lik yoklama başlar, çıkışta durur.
      final isWaiter = app.mode == AppMode.waiter;
      if (!wasWaiter && isWaiter) {
        scope.waiter.start();
        // Sipariş kalemlerindeki boyut kodlarını etikete çevirmek için.
        if (scope.menu.neverLoaded) scope.menu.load();
      }
      if (wasWaiter && !isWaiter) {
        scope.waiter.reset();
        scope.waiterTabs.go(WaiterTab.overview);
      }
      wasWaiter = isWaiter;
    });

    await table.restore();
    if (app.mode == AppMode.customer) {
      orders.start();
      scope._startMenuPolling(menuPoll);
    }
    if (app.mode == AppMode.waiter) {
      scope.waiter.start();
      scope.menu.load();
    }
    return scope;
  }

  /// Stoklar başka misafirlerin siparişleriyle değişir: menü müşteri
  /// modunda arada bir yenilenir ki tükenen ürün "Sold out", geri dönen
  /// stok yeniden seçilebilir görünsün.
  Timer? _menuPoll;

  void _startMenuPolling(Duration every, {bool now = false}) {
    _menuPoll?.cancel();
    _menuPoll = Timer.periodic(every, (_) => menu.load());
    // İlk yükleme menü ekranında yapılır; yeniden oturunca eski stok kalmasın.
    if (now && !menu.neverLoaded) menu.load();
  }

  void _resetCustomer() {
    _menuPoll?.cancel();
    _menuPoll = null;
    orders.reset();
    cart.clear();
    chat.reset();
    menu.reset();
    tabs.go(CustomerTab.menu);
  }

  /// Yoklama zamanlayıcılarını durdurur (testler ve uygulama kapanışı).
  void dispose() {
    _menuPoll?.cancel();
    // Siparişler masayı dinliyor; önce onlar kapanır.
    orders.dispose();
    table.dispose();
    waiter.dispose();
  }

  List<SingleChildWidget> get providers => [
    Provider<SmartCafeApi>.value(value: api),
    ChangeNotifierProvider<AppSession>.value(value: app),
    ChangeNotifierProvider<TableSession>.value(value: table),
    ChangeNotifierProvider<MenuState>.value(value: menu),
    ChangeNotifierProvider<Cart>.value(value: cart),
    ChangeNotifierProvider<AiChat>.value(value: chat),
    ChangeNotifierProvider<CustomerTabs>.value(value: tabs),
    ChangeNotifierProvider<OrdersState>.value(value: orders),
    ChangeNotifierProvider<WaiterState>.value(value: waiter),
    ChangeNotifierProvider<WaiterTabs>.value(value: waiterTabs),
  ];
}
