import 'package:flutter/foundation.dart';

import '../core/api/api_exception.dart';
import '../core/api/smart_cafe_api.dart';
import '../core/format.dart';
import '../models/menu.dart';

/// GET /api/menu (+ alerjen dışlama) ve menü ekranının filtreleri.
///
/// Alerjen dışlama sunucuda yapılır (excludeAllergens), kategori ve arama
/// eldeki liste üzerinde süzülür.
class MenuState extends ChangeNotifier {
  MenuState(this._api);

  final SmartCafeApi _api;

  List<MenuItem> _items = const [];
  List<String> _categories = const [];
  List<Allergen> _allergens = const [];
  Set<String> _excluded = {};
  String? _category;
  String _query = '';
  bool _loading = false;
  ApiException? _error;
  int _requestId = 0;

  List<MenuItem> get allItems => _items;
  List<String> get categories => _categories;
  List<Allergen> get allergens => _allergens;
  Set<String> get excluded => Set.unmodifiable(_excluded);
  String? get category => _category;
  String get query => _query;
  bool get loading => _loading;
  ApiException? get error => _error;

  /// Henüz hiç yüklenmediyse true (ilk açılışta yükleme tetiklenir).
  bool get neverLoaded => _requestId == 0;

  /// Ekranda gösterilecek ürünler.
  List<MenuItem> get visibleItems {
    final q = _query.trim().toLowerCase();
    return _items.where((m) {
      if (_category != null && m.category != _category) return false;
      if (q.isEmpty) return true;
      return m.name.toLowerCase().contains(q) ||
          m.description.toLowerCase().contains(q) ||
          m.category.toLowerCase().contains(q) ||
          categoryLabel(m.category).toLowerCase().contains(q);
    }).toList();
  }

  MenuItem? byId(int id) => _items.where((m) => m.itemId == id).firstOrNull;

  /// Menü + kategori + alerjen listesini yükler.
  Future<void> load() async {
    final id = ++_requestId;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        _api.getMenu(excludeAllergens: _excluded.toList()..sort()),
        if (_categories.isEmpty) _api.getCategories(),
        if (_allergens.isEmpty) _api.getAllergens(),
      ]);
      if (id != _requestId) return; // daha yeni bir istek var
      _items = results[0] as List<MenuItem>;
      var i = 1;
      if (_categories.isEmpty) _categories = results[i++] as List<String>;
      if (_allergens.isEmpty) _allergens = results[i] as List<Allergen>;
    } on ApiException catch (e) {
      if (id != _requestId) return;
      _error = e;
    } finally {
      if (id == _requestId) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  /// Ürün menüde yoksa (ör. alerjen filtresiyle gizli) tek tek çek.
  Future<MenuItem> fetchItem(int id) async => byId(id) ?? await _api.getMenuItem(id);

  void setCategory(String? c) {
    if (c == _category) return;
    _category = c;
    notifyListeners();
  }

  void setQuery(String q) {
    if (q == _query) return;
    _query = q;
    notifyListeners();
  }

  Future<void> setExcluded(Set<String> codes) async {
    if (setEquals(codes, _excluded)) return;
    _excluded = {...codes};
    await load();
  }

  Future<void> removeExcluded(String code) => setExcluded({..._excluded}..remove(code));

  /// Müşteri masadan çıkınca filtreler sıfırlanır.
  void reset() {
    _excluded = {};
    _category = null;
    _query = '';
    notifyListeners();
  }
}
