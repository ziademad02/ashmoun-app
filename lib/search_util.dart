import 'models.dart';

// نفس تطبيع الباك إند: العميل يكتب زي ما بينطق ويلاقي الحاجة.
// ة/ه، ي/ى، أإآ/ا، تشكيل وتطويل يتشالوا، أرقام عربية تبقى إنجليزية.
String normalizeArabic(String value) {
  var s = value.toLowerCase();
  const arabicDigits = '٠١٢٣٤٥٦٧٨٩';
  for (var i = 0; i < arabicDigits.length; i++) {
    s = s.replaceAll(arabicDigits[i], '$i');
  }
  s = s.replaceAll(RegExp(r'[ً-ٰٟـ]'), '');
  s = s.replaceAll(RegExp(r'[أإآٱ]'), 'ا');
  s = s.replaceAll('ة', 'ه').replaceAll('ى', 'ي');
  s = s.replaceAll('ؤ', 'و').replaceAll('ئ', 'ي');
  s = s.replaceAll(RegExp(r'[^a-z0-9؀-ۿ\s]'), ' ');
  return s.replaceAll(RegExp(r'\s+'), ' ').trim();
}

int matchScore(String query, String text) {
  final q = normalizeArabic(query);
  final t = normalizeArabic(text);
  if (q.isEmpty || t.isEmpty) return 0;
  if (t == q) return 100;
  if (t.startsWith(q)) return 90;
  final words = t.split(' ');
  if (words.any((w) => w.startsWith(q))) return 80;
  if (t.contains(q)) return 70;
  final qWords = q.split(' ').where((w) => w.isNotEmpty).toList();
  if (qWords.length > 1 && qWords.every(t.contains)) return 60;
  if (qWords.any(
      (w) => w.length >= 2 && words.any((x) => x.startsWith(w)))) {
    return 40;
  }
  return 0;
}

bool matchesQuery(String query, String text) => matchScore(query, text) > 0;

// نتيجة منتج من البحث: المنتج + محله، عشان الضغطة تفتح المحل على طول.
class ProductHit {
  final Product product;
  final Shop shop;
  const ProductHit(this.product, this.shop);
}

class SearchResults {
  final List<ProductHit> products;
  final List<Shop> shops;
  const SearchResults(this.products, this.shops);
  bool get isEmpty => products.isEmpty && shops.isEmpty;
}

// بحث محلي فوري على البيانات اللي عندنا (احتياطي لو الباك إند وقع،
// ونفس ترتيب الباك إند: الأقرب، ثم توصيل ومفتوح، ثم الأرخص).
SearchResults searchLocally(
  String query, {
  required List<Shop> shops,
  required List<Product> products,
}) {
  if (normalizeArabic(query).isEmpty) {
    return const SearchResults([], []);
  }
  final shopById = {for (final s in shops) s.id: s};
  final scored = <(int, ProductHit)>[];
  for (final p in products) {
    final shop = shopById[p.shopId];
    if (shop == null) continue;
    var score = matchScore(query, p.name);
    final shopScore = matchScore(query, shop.name);
    if (shopScore > 0) {
      score = score > shopScore - 25 ? score : shopScore - 25;
    }
    if (score <= 0) continue;
    if (shop.delivery) score += 5;
    if (shop.isOpen) score += 3;
    scored.add((score, ProductHit(p, shop)));
  }
  scored.sort((a, b) {
    final byScore = b.$1.compareTo(a.$1);
    return byScore != 0
        ? byScore
        : a.$2.product.price.compareTo(b.$2.product.price);
  });
  final shopHits = shops
      .map((s) {
        var score = matchScore(query, s.name);
        final d = matchScore(query, s.description);
        if (d > 0 && d - 20 > score) score = d - 20;
        final a = matchScore(query, s.area);
        if (a > 0 && a - 30 > score) score = a - 30;
        return (score, s);
      })
      .where((e) => e.$1 > 0)
      .toList()
    ..sort((a, b) {
      final byScore = b.$1.compareTo(a.$1);
      return byScore != 0 ? byScore : b.$2.rating.compareTo(a.$2.rating);
    });
  return SearchResults(
    scored.take(30).map((e) => e.$2).toList(),
    shopHits.take(10).map((e) => e.$2).toList(),
  );
}
