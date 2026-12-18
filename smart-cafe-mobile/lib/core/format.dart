import '../models/menu.dart';

/// ₺180 ya da ₺180.50
String formatPrice(double v) {
  final whole = v.roundToDouble() == v;
  return '₺${whole ? v.toStringAsFixed(0) : v.toStringAsFixed(2)}';
}

/// Seçenek fiyat farkı: "+₺20"; sıfırsa "+₺0".
String formatDelta(double v) => '+${formatPrice(v)}';

/// Menü kategorisinin ekrandaki adı. Veritabanındaki "Savory & Snacks"
/// arayüzde "Savory Bites" olarak gösterilir; filtre yine asıl adla çalışır.
const categoryLabels = {'Savory & Snacks': 'Savory Bites'};

String categoryLabel(String category) =>
    categoryLabels[category] ??
    (category.toLowerCase().startsWith('savory') ? 'Savory Bites' : category);

/// Alerjen kodlarının kısa, menüdeki adları (Penpot: "Milk", "Tree nuts").
const allergenLabels = {
  'DAIRY': 'Milk',
  'GLUTEN': 'Gluten',
  'EGGS': 'Eggs',
  'PEANUTS': 'Peanuts',
  'TREE_NUTS': 'Tree nuts',
  'SOY': 'Soy',
};

String allergenLabel(String code, [String? fallback]) =>
    allergenLabels[code] ?? fallback ?? code;

/// Sipariş kalemindeki boyut. Backend `selectedSize` olarak kodu ("M")
/// döndürüyor; menüden ürünün etiketi bulunur (Espresso'da M = "Double").
String sizeLabel(String? selected, MenuItem? item) {
  if (selected == null || selected.isEmpty) return '';
  final match = item?.sizes
      .where((s) => s.sizeCode == selected || s.sizeLabel == selected)
      .firstOrNull;
  if (match != null) return match.sizeLabel;
  return const {'S': 'Small', 'M': 'Medium', 'L': 'Large'}[selected] ?? selected;
}
