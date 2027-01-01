import 'package:flutter/material.dart';
import '../api_service.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'cart_screen.dart';

// صفحة المكان:
// - صيدليات/مطاعم/سوبر ماركت: منتجات + طلب توصيل + مكالمة + تتبع.
// - أي قسم تاني: دليل فقط، تفاصيل وخدمات للعرض وتقييمات ومكالمة/واتساب.
//   لا اختيار ولا طلب ولا حجز ولا تتبع.
class ShopScreen extends StatefulWidget {
  final Shop shop;
  final String categoryIconKey;
  // منتج جاي من البحث: يظهر أول واحد مميز، ولو توصيل يتحط في الطلب على طول.
  final int? highlightProductId;
  const ShopScreen({
    super.key,
    required this.shop,
    this.categoryIconKey = 'shop',
    this.highlightProductId,
  });

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  late Future<List<Product>> _products;
  late Future<List<dynamic>> _reviewsFuture;
  final Map<int, int> quantities = {};
  List<Product> _loaded = [];
  String _sort = 'all'; // all | cheap | expensive

  bool get _delivery => widget.shop.delivery;

  @override
  void initState() {
    super.initState();
    _products = Api.products(widget.shop.id);
    _reviewsFuture = Api.reviews(widget.shop.id);
    // جاي من البحث على منتج توصيل: ضيفه للطلب فورًا، العميل يكمل بس.
    if (_delivery && widget.highlightProductId != null) {
      quantities[widget.highlightProductId!] = 1;
    }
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
            CartScreen(shop: widget.shop, selected: selected),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shop = widget.shop;
    return Scaffold(
      appBar: AppBar(
          title: Text(shop.name,
              maxLines: 1, overflow: TextOverflow.ellipsis)),
      bottomNavigationBar:
          !_delivery || _count == 0 ? _actionBar() : _summaryBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          _header(shop),
          const SizedBox(height: 28),
          SectionTitle(
            title: _delivery ? 'عايز إيه؟ دوس عليه' : 'الخدمات والأسعار',
            subtitle: _delivery
                ? 'دوس على الحاجة وهتتحط في طلبك على طول'
                : 'للعرض فقط، تواصل مكالمة أو واتساب',
          ),
          if (_delivery) ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                _sortChip('all', 'الكل'),
                _sortChip('cheap', 'الأرخص'),
                _sortChip('expensive', 'الأغلى'),
              ]),
            ),
            const SizedBox(height: 16),
          ],
          _productList(),
          const SizedBox(height: 28),
          const SectionTitle(title: 'آراء العملاء'),
          _reviews(),
        ],
      ),
    );
  }

  // شريط سفلي: توصيل = طلب + اتصال. دليل = اتصال + واتساب فقط.
  Widget _actionBar() {
    final shop = widget.shop;
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: kLine)),
        ),
        child: Row(
          children: [
            if (_delivery) ...[
              Expanded(
                flex: 3,
                child: FilledButton.icon(
                  onPressed: _checkout,
                  icon: const Icon(Icons.shopping_bag_outlined),
                  label: const Text('اطلب اللي عايزه',
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                  flex: 2,
                  child: CallButton(
                      label: 'اتصال', phone: shop.phone, filled: false)),
            ] else ...[
              Expanded(
                  child: CallButton(label: 'اتصال', phone: shop.phone)),
              const SizedBox(width: 12),
              Expanded(child: WhatsAppButton(phone: shop.phone)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _summaryBar() {
    return SafeArea(
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 14),
        padding: const EdgeInsets.fromLTRB(20, 14, 14, 14),
        decoration: BoxDecoration(
          color: kGreenDeep,
          borderRadius: BorderRadius.circular(24),
          boxShadow: kShadow,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$_count منتج في طلبك',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 2),
                  Text(money(_total),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
                minimumSize: const Size(126, 54),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              child: const Text('كمّل الطلب ←',
                  maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(Shop shop) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: kLine),
        boxShadow: kShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ShopCover(
            shop: shop,
            categoryIconKey: widget.categoryIconKey,
            height: 168,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(shop.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 6),
                Text(shop.description,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: kMuted, height: 1.6)),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ServiceTypePill(delivery: shop.delivery),
                    OpenPill(isOpen: shop.isOpen),
                    if (shop.area.isNotEmpty)
                      Pill(
                          text: shop.area,
                          icon: Icons.location_on_outlined,
                          bg: kCream,
                          fg: kMuted),
                  ],
                ),
                const SizedBox(height: 18),
                const Divider(),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _info(
                      Icons.star_outline_rounded,
                      shop.rating == 0
                          ? 'جديد'
                          : '${shop.rating.toStringAsFixed(1)} من 5',
                      '${shop.ratingCount} تقييم',
                    ),
                    _info(
                      shop.delivery
                          ? Icons.schedule_outlined
                          : Icons.storefront_outlined,
                      shop.delivery
                          ? (shop.etaMinutes == null
                              ? 'توصيل'
                              : '${shop.etaMinutes} دقيقة')
                          : 'دليل فقط',
                      shop.delivery ? 'وقت التوصيل' : 'مكالمة / واتساب',
                    ),
                    _info(
                      shop.delivery
                          ? Icons.delivery_dining_outlined
                          : Icons.call_outlined,
                      shop.delivery
                          ? (shop.deliveryFee == null
                              ? 'حسب المحل'
                              : money(shop.deliveryFee!))
                          : shop.phone,
                      shop.delivery ? 'رسوم التوصيل' : 'رقم التواصل',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _info(IconData icon, String value, String label) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, size: 22, color: kGreen),
          const SizedBox(height: 7),
          Text(value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontWeight: FontWeight.w800, fontSize: 14.5)),
          const SizedBox(height: 2),
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(color: kMuted, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _productList() {
    return FutureBuilder<List<Product>>(
      future: _products,
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Padding(
            padding: EdgeInsets.all(36),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        _loaded = [...snap.data!];
        // منتج البحث أول واحد عشان عين العميل توصله من غير ما يدور.
        if (widget.highlightProductId != null) {
          _loaded.sort((a, b) => (b.id == widget.highlightProductId ? 1 : 0)
              .compareTo(a.id == widget.highlightProductId ? 1 : 0));
        }
        if (_sort == 'cheap') {
          _loaded.sort((a, b) => a.price.compareTo(b.price));
        } else if (_sort == 'expensive') {
          _loaded.sort((a, b) => b.price.compareTo(a.price));
        }
        if (_loaded.isEmpty) {
          return EmptyState(
            icon: _delivery
                ? Icons.shopping_bag_outlined
                : Icons.storefront_outlined,
            title: _delivery ? 'لم تُضف منتجات بعد' : 'لم تُضف خدمات بعد',
            subtitle: _delivery
                ? 'يمكنك كتابة طلبك وإرساله للمحل'
                : 'اتصل بالمكان أو راسله واتساب لمعرفة التفاصيل',
          );
        }
        return LayoutBuilder(builder: (context, constraints) {
          final narrow = constraints.maxWidth < 340;
          return GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _loaded.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: narrow ? 0.60 : 0.70,
            ),
            itemBuilder: (context, i) => _productCard(_loaded[i]),
          );
        });
      },
    );
  }

  // كارت منتج في شبكة عمودين زي المرجع: صورة كبيرة واسم وسعر وزرار +.
  Widget _productCard(Product p) {
    final qty = quantities[p.id] ?? 0;
    final selected = qty > 0;
    final highlighted = p.id == widget.highlightProductId;
    return Container(
      decoration: BoxDecoration(
        color: highlighted ? kGoldSoft : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: highlighted
                ? kGold
                : selected
                    ? kGreen
                    : kLine,
            width: highlighted || selected ? 2 : 1),
        boxShadow: kShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _delivery ? () => _change(p, 1) : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (p.imageUrl != null && p.imageUrl!.startsWith('http'))
                    Image.network(
                      p.imageUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _thumbFallback(),
                    )
                  else
                    _thumbFallback(),
                  if (highlighted)
                    Positioned(
                      top: 9,
                      left: 9,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: kGold,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text('اللي بتدور عليه',
                            style: TextStyle(
                                color: kInk,
                                fontWeight: FontWeight.w800,
                                fontSize: 11.5)),
                      ),
                    ),
                  if (selected)
                    Positioned(
                      top: 9,
                      right: 9,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: kGreen,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text('×$qty',
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5)),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(13, 11, 13, 13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 15)),
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          qty > 0
                              ? money(p.price * qty)
                              : money(p.price),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: kGreen,
                              fontWeight: FontWeight.w800,
                              fontSize: 15.5),
                        ),
                      ),
                      if (!_delivery)
                        const SizedBox.shrink()
                      else if (qty == 0)
                        Container(
                          height: 44,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: kGreen,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.add_rounded,
                                  color: Colors.white, size: 20),
                              SizedBox(width: 2),
                              Text('ضيف',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14)),
                            ],
                          ),
                        )
                      else
                        QtyStepper(
                          quantity: qty,
                          onAdd: () => _change(p, 1),
                          onRemove: () => _change(p, -1),
                        ),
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

  Widget _thumbFallback() {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [kMintSoft, kMint],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
      ),
      child: Icon(Icons.shopping_bag_outlined, size: 44, color: kGreen),
    );
  }

  Widget _sortChip(String value, String label) {
    final selected = _sort == value;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 9),
      child: ChoiceChip(
        label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        selected: selected,
        showCheckmark: false,
        selectedColor: kGreen,
        backgroundColor: Colors.white,
        labelStyle: TextStyle(
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : kInk),
        side: BorderSide(color: selected ? kGreen : kLine),
        onSelected: (_) => setState(() => _sort = value),
      ),
    );
  }

  Widget _reviews() {
    return FutureBuilder<List<dynamic>>(
      future: _reviewsFuture,
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snap.data!.isEmpty) {
          return const Text('لا توجد تقييمات بعد، كن أول من يقيّم بعد تجربتك',
              style: TextStyle(color: kMuted, height: 1.6));
        }
        return Column(
          children: [
            for (final r in snap.data!) ...[
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: kLine),
                ),
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 23,
                      backgroundColor: kGreenSoft,
                      child: Text(
                        (r['customerName'] as String? ?? '؟').substring(0, 1),
                        style: const TextStyle(
                            color: kGreenDark, fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(r['customerName'] ?? '',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800)),
                              ),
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
                          const SizedBox(height: 5),
                          Text(r['comment'] ?? '',
                              maxLines: 6,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: kMuted, height: 1.55)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
          ],
        );
      },
    );
  }
}
