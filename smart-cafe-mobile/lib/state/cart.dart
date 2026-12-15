import 'package:flutter/foundation.dart';

import '../models/menu.dart';
import '../models/order.dart';

/// Sepetteki bir satır: ürün + seçilen boyut/ekstra/çıkarılan malzeme.
class CartLine {
  CartLine({
    required this.item,
    required this.size,
    required this.addOns,
    required this.removed,
    required this.quantity,
  });

  final MenuItem item;
  final MenuItemSize? size;
  final List<MenuAddOn> addOns;
  final List<String> removed;
  int quantity;

  /// Tahmini birim fiyat. Kesin tutarı sipariş oluşturulunca sunucu hesaplar.
  double get unitPrice =>
      item.price +
      (size?.priceDelta ?? 0) +
      addOns.fold<double>(0, (sum, a) => sum + a.extraPrice);

  double get lineTotal => unitPrice * quantity;

  /// Aynı ürünü aynı seçeneklerle tekrar eklemek adedi artırır.
  String get key {
    final ids = addOns.map((a) => a.addonId).toList()..sort();
    final rem = [...removed]..sort();
    return '${item.itemId}|${size?.sizeCode ?? ''}|${ids.join(',')}|${rem.join(',')}';
  }

  /// "Medium · Oat Milk · No Cinnamon"
  String get optionsSummary => [
    ?size?.sizeLabel,
    ...addOns.map((a) => a.name),
    ...removed.map((r) => 'No $r'),
  ].join(' · ');

  OrderItemRequest toRequest() => OrderItemRequest(
    itemId: item.itemId,
    quantity: quantity,
    sizeCode: size?.sizeCode,
    addOnIds: addOns.map((a) => a.addonId).toList(),
    removedIngredients: removed,
  );
}

class Cart extends ChangeNotifier {
  /// Backend sınırları: satır başına 1-20 adet, siparişte en fazla 30 satır.
  static const maxQuantity = 20;
  static const maxLines = 30;

  /// customerNote alanının backend sınırı.
  static const noteMaxLength = 200;

  final List<CartLine> _lines = [];
  String _note = '';

  /// Siparişe eklenecek not (en fazla [noteMaxLength] karakter).
  String get note => _note;

  void setNote(String v) {
    final next = v.length > noteMaxLength ? v.substring(0, noteMaxLength) : v;
    if (next == _note) return;
    _note = next;
    notifyListeners();
  }

  List<CartLine> get lines => List.unmodifiable(_lines);
  bool get isEmpty => _lines.isEmpty;
  int get count => _lines.fold(0, (n, l) => n + l.quantity);
  double get total => _lines.fold(0, (sum, l) => sum + l.lineTotal);

  /// Eklenen ya da güncellenen satırı döndürür; sepet doluysa null.
  CartLine? add(CartLine line) {
    final existing = _lines.where((l) => l.key == line.key).firstOrNull;
    if (existing != null) {
      existing.quantity = (existing.quantity + line.quantity).clamp(
        1,
        maxQuantity,
      );
      notifyListeners();
      return existing;
    }
    if (_lines.length >= maxLines) return null;
    line.quantity = line.quantity.clamp(1, maxQuantity);
    _lines.add(line);
    notifyListeners();
    return line;
  }

  /// Varsayılan seçeneklerle tek dokunuşta ekleme (AI önerileri).
  CartLine? addDefault(MenuItem item) => add(
    CartLine(
      item: item,
      size: item.defaultSize,
      addOns: const [],
      removed: const [],
      quantity: 1,
    ),
  );

  void setQuantity(CartLine line, int quantity) {
    if (!_lines.contains(line)) return;
    if (quantity <= 0) {
      _lines.remove(line);
      if (_lines.isEmpty) _note = '';
    } else {
      line.quantity = quantity.clamp(1, maxQuantity);
    }
    notifyListeners();
  }

  void remove(CartLine line) {
    if (!_lines.remove(line)) return;
    if (_lines.isEmpty) _note = '';
    notifyListeners();
  }

  void clear() {
    if (_lines.isEmpty && _note.isEmpty) return;
    _lines.clear();
    _note = '';
    notifyListeners();
  }
}
