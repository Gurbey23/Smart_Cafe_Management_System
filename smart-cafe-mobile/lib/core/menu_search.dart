import '../models/menu.dart';
import 'format.dart';

/// Menü araması kelime başından eşleşir: "w" yazınca "White Chocolate Mocha"
/// çıkar, içinde w geçen "Brownie" çıkmaz. Birden çok kelime yazılırsa her
/// biri adın bir kelimesinin başı olmalıdır ("iced lat" -> "Iced Oat Latte").
///
/// Hiçbir ürün adı uymuyorsa kategori adına bakılır ("desserts", "coffee");
/// böylece "c" yazınca bütün kahveler listeye dolmaz.
List<MenuItem> searchMenu(List<MenuItem> items, String query) {
  final wanted = _words(query);
  if (wanted.isEmpty) return query.trim().isEmpty ? items : const [];
  final byName = items.where((m) => _matches(m.name, wanted)).toList();
  if (byName.isNotEmpty) return byName;
  return items
      .where(
        (m) =>
            _matches(m.category, wanted) ||
            _matches(categoryLabel(m.category), wanted),
      )
      .toList();
}

bool _matches(String text, List<String> wanted) {
  final words = _words(text);
  return wanted.every((q) => words.any((w) => w.startsWith(q)));
}

/// Küçük harfli kelimeler. Türkçe klavyeden gelen "İ/ı" i sayılır.
List<String> _words(String s) => s
    .replaceAll('İ', 'i')
    .toLowerCase()
    .replaceAll('ı', 'i')
    .split(RegExp(r'[^\p{L}\p{N}]+', unicode: true))
    .where((w) => w.isNotEmpty)
    .toList();
