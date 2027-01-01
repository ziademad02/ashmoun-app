import 'package:flutter/material.dart';
import '../api_service.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'write_order_screen.dart';

// صفحة المحل: العميل يضغط على المنتج ويختار الكمية +/- من نفس الصفحة،
// والملخص بيظهر تحت على طول. مفيش سلة شراء تقيلة ولا كتابة كل حاجة.
class ShopScreen extends StatefulWidget {
  final Shop shop;
  const ShopScreen({super.key, required this.shop});

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  late Future<List<Product>> _products;
  final Map<int, int> quantities = {}; // productId -> quantity
  List<Product> _loaded = [];

  @override
  void initState() {
    super.initState();
    _products = Api.products(widget.shop.id);
  }

  int get _count => quantities.values.fold(0, (a, b) => a + b);

  double get _total {
    var sum = 0.0;
    for (final p in _loaded) {
      sum += p.price * (quantities[p.id] ?? 0);
    }
    return sum;
  }

  void _change(Product p, int delta) {
    setState(() {
      final next = (quantities[p.id] ?? 0) + delta;
      if (next <= 0) {
        quantities.remove(p.id);
      } else {
        quantities[p.id] = next;
      }
    });
  }

  void _checkout() {
    final selected = _loaded
        .where((p) => (quantities[p.id] ?? 0) > 0)
        .map((p) => (product: p, quantity: quantities[p.id]!))
        .toList();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            WriteOrderScreen(shop: widget.shop, selected: selected),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shop = widget.shop;
    return Scaffold(
      appBar: AppBar(title: Text(shop.name)),
      bottomNavigationBar: _count == 0 ? null : _summaryBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
        children: [
          _header(shop),
          const SizedBox(height: 24),
          SectionTitle(
            title: shop.delivery ? 'اختار اللي عايزه' : 'الخدمات والاشتراكات',
            subtitle: 'اضغط «ضيف» وعدّل الكمية، من غير ما تكتب كل حاجة',
          ),
          _productList(),
          const SizedBox(height: 26),
          const SectionTitle(title: 'آراء الناس'),
          _reviews(),
          if (_count == 0) ...[
            const SizedBox(height: 26),
            OutlinedButton.icon(
              onPressed: _checkout,
              icon: const Icon(Icons.edit_note_rounded),
              label: Text(shop.delivery
                  ? 'مش لاقي اللي عايزه؟ اكتبه'
                  : 'احجز / استفسر برسالة'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _summaryBar() {
    return SafeArea(
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        padding: const EdgeInsets.fromLTRB(18, 12, 12, 12),
        decoration: BoxDecoration(
          color: kGreenDark,
          borderRadius: BorderRadius.circular(24),
          boxShadow: const [
            BoxShadow(color: Colors.black26, blurRadius: 18, offset: Offset(0, 6)),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('$_count حاجة في طلبك',
                      style: const TextStyle(
                          color: Colors.white70, fontSize: 13)),
                  Text(money(_total),
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w800)),
                ],
              ),
            ),
            FilledButton(
              onPressed: _checkout,
              style: FilledButton.styleFrom(
                backgroundColor: kGold,
                foregroundColor: kInk,
                minimumSize: const Size(150, 54),
              ),
              child: const Text('اطلب دلوقتي'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(Shop shop) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            ShopThumb(
                imageUrl: shop.imageUrl,
                emoji: shop.delivery ? '🛵' : '📅',
                size: 84,
                radius: 24),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(shop.name,
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 4),
                  Text(shop.description,
                      style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Pill(
                        text: shop.isOpen ? 'مفتوح دلوقتي' : 'مقفول',
                        icon: Icons.circle,
                        bg: shop.isOpen
                            ? kGreenSoft
                            : const Color(0xFFFDE8E8),
                        fg: shop.isOpen ? kGreenDark : kRed,
                      ),
                      Pill(
                        text: shop.delivery ? 'فيه توصيل' : 'حجز / استفسار',
                        icon: shop.delivery
                            ? Icons.delivery_dining_rounded
                            : Icons.event_available_rounded,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      RatingStars(
                          rating: shop.rating, count: shop.ratingCount),
                      const SizedBox(width: 14),
                      const Icon(Icons.phone_rounded,
                          size: 17, color: kMuted),
                      const SizedBox(width: 4),
                      Text(shop.phone,
                          style: const TextStyle(color: kMuted)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _productList() {
    return FutureBuilder<List<Product>>(
      future: _products,
      builder: (context, snap) {
        if (snap.hasError) {
          return const EmptyState(
              emoji: '📡', title: 'مش قادر أجيب المنتجات دلوقتي');
        }
        if (!snap.hasData) {
          return const Padding(
            padding: EdgeInsets.all(36),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        _loaded = snap.data!;
        if (_loaded.isEmpty) {
          return const EmptyState(
            emoji: '🧺',
            title: 'صاحب المحل لسه مضافش منتجات',
            subtitle: 'اكتب طلبك في ملحوظة وهو يرد عليك بالسعر',
          );
        }
        return Column(
          children: [
            for (final p in _loaded) ...[
              _productCard(p),
              const SizedBox(height: 10),
            ],
          ],
        );
      },
    );
  }

  Widget _productCard(Product p) {
    final qty = quantities[p.id] ?? 0;
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: qty > 0 ? kGreen : kLine, width: qty > 0 ? 1.6 : 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => _change(p, 1),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ShopThumb(imageUrl: p.imageUrl, size: 62),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.name,
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      qty > 0
                          ? '${money(p.price)} × $qty = ${money(p.price * qty)}'
                          : money(p.price),
                      style: const TextStyle(
                          color: kGreen,
                          fontWeight: FontWeight.w800,
                          fontSize: 16),
                    ),
                  ],
                ),
              ),
              QtyStepper(
                quantity: qty,
                onAdd: () => _change(p, 1),
                onRemove: () => _change(p, -1),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _reviews() {
    return FutureBuilder<List<dynamic>>(
      future: Api.reviews(widget.shop.id),
      builder: (context, snap) {
        if (!snap.hasData || snap.data!.isEmpty) {
          return const Text('لسه مفيش تقييمات، كن أول واحد يقيم بعد طلبك',
              style: TextStyle(color: kMuted));
        }
        return Column(
          children: [
            for (final r in snap.data!) ...[
              Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: kGreenSoft,
                    child: Text(
                      (r['customerName'] as String? ?? '؟').substring(0, 1),
                      style: const TextStyle(
                          color: kGreenDark, fontWeight: FontWeight.w800),
                    ),
                  ),
                  title: Row(
                    children: [
                      Text(r['customerName'] ?? '',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(width: 8),
                      ...List.generate(
                        5,
                        (i) => Icon(
                          i < (r['stars'] ?? 0)
                              ? Icons.star_rounded
                              : Icons.star_border_rounded,
                          size: 16,
                          color: kGold,
                        ),
                      ),
                    ],
                  ),
                  subtitle: Text(r['comment'] ?? ''),
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
        );
      },
    );
  }
}
