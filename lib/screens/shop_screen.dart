import 'dart:convert';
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
  List<dynamic> _reviewsList = [];
  bool _reviewsLoading = true;
  final Map<int, int> quantities = {};
  final TextEditingController _reviewComment = TextEditingController();
  int _reviewStars = 0;
  bool _reviewSubmitting = false;
  String? _reviewError;
  String? _reviewSuccess;
  List<Product> _loaded = [];
  String _sort = 'all'; // all | cheap | expensive

  bool get _delivery => widget.shop.delivery;

  late final int? _accountId = Api.currentUser.value?.id;

  void _onAccountChanged() {
    if (!mounted || Api.currentUser.value?.id == _accountId) return;
    setState(() {
      quantities.clear();
      _reviewComment.clear();
      _reviewStars = 0;
      _reviewError = null;
      _reviewSuccess = null;
    });
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  void initState() {
    super.initState();
    Api.currentUser.addListener(_onAccountChanged);
    _products = Api.products(widget.shop.id);
    _loadReviews();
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
    if (!widget.shop.isOpen) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('المحل قافل دلوقتي، مواعيده ${widget.shop.hoursLabel}')),
      );
      return;
    }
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
    if (!widget.shop.isOpen) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('المحل قافل دلوقتي، مواعيده ${widget.shop.hoursLabel}')),
      );
      return;
    }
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
  void dispose() {
    Api.currentUser.removeListener(_onAccountChanged);
    _reviewComment.dispose();
    super.dispose();
  }

  Future<void> _loadReviews() async {
    final reviews = await Api.reviews(widget.shop.id);
    if (!mounted) return;
    setState(() {
      _reviewsList = [...reviews];
      _reviewsLoading = false;
    });
  }

  Future<void> _submitReview() async {
    if (_reviewSubmitting) return;
    final user = Api.currentUser.value;
    if (user == null || (user.token ?? '').isEmpty) {
      setState(() {
        _reviewError = 'سجّل دخول الأول عشان تقيّم المحل';
        _reviewSuccess = null;
      });
      return;
    }
    if (!user.isUser) {
      setState(() {
        _reviewError = 'التقييم متاح للعملاء بس';
        _reviewSuccess = null;
      });
      return;
    }
    if (_reviewStars < 1 || _reviewStars > 5) {
      setState(() {
        _reviewError = 'اختار عدد النجوم الأول';
        _reviewSuccess = null;
      });
      return;
    }
    final comment = _reviewComment.text.trim();
    if (comment.length > 500) {
      setState(() {
        _reviewError = 'التعليق طويل، خليه 500 حرف أو أقل';
        _reviewSuccess = null;
      });
      return;
    }

    final tempId = -DateTime.now().microsecondsSinceEpoch;
    final optimistic = <String, dynamic>{
      'id': tempId,
      'shopId': widget.shop.id,
      'userId': user.id,
      'customerName': user.name,
      'stars': _reviewStars,
      'comment': comment,
    };
    setState(() {
      _reviewSubmitting = true;
      _reviewError = null;
      _reviewSuccess = null;
      _reviewsList = [optimistic, ..._reviewsList];
    });

    try {
      final saved = await Api.addReview(widget.shop.id, _reviewStars, comment);
      if (!mounted) return;
      setState(() {
        _reviewsList = [
          saved,
          ..._reviewsList.where((r) => r['id'] != tempId),
        ];
        _reviewStars = 0;
        _reviewComment.clear();
        _reviewSuccess = 'تم نشر تقييمك، شكرًا ليك';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _reviewsList =
            _reviewsList.where((r) => r['id'] != tempId).toList();
        _reviewError = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => _reviewSubmitting = false);
    }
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
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _header(shop),
          const SizedBox(height: 20),
          SectionTitle(
            title: _delivery ? 'عايز إيه؟ دوس عليه' : 'الخدمات والأسعار',
            subtitle: _delivery
                ? (shop.isOpen
                    ? 'دوس على الحاجة وهتتحط في طلبك على طول'
                    : 'المحل قافل دلوقتي، مواعيده ${shop.hoursLabel}')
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
          const SizedBox(height: 20),
          const SectionTitle(
            title: 'آراء العملاء',
            subtitle: 'قول رأيك وقيّم تجربتك مع المكان',
          ),
          _reviewForm(),
          const SizedBox(height: 16),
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
                  onPressed: shop.isOpen ? _checkout : null,
                  icon: const Icon(Icons.shopping_bag_outlined),
                  label: Text(shop.isOpen ? 'اطلب اللي عايزه' : 'المحل قافل',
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
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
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
              onPressed: widget.shop.isOpen ? _checkout : null,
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
            height: 132,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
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
                    OpenPill(isOpen: shop.isOpen, hoursLabel: shop.hoursLabel),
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
return const SkeletonList(message: 'بنجيب منتجات المحل...');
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
              childAspectRatio: narrow ? 0.58 : 0.68,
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
                  if (p.imageUrl != null &&
                      p.imageUrl!.startsWith('data:image/'))
                    Image.memory(
                      base64Decode(p.imageUrl!.split(',').last),
                      fit: BoxFit.cover,
                      cacheWidth: 480,
                      errorBuilder: (_, __, ___) => _thumbFallback(),
                    )
                  else if (p.imageUrl != null &&
                      p.imageUrl!.startsWith('http'))
                    Image.network(
                      p.imageUrl!,
                      fit: BoxFit.cover,
                      cacheWidth: 480,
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
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 15)),
                  const SizedBox(height: 4),
                  Text(
                    qty > 0 ? money(p.price * qty) : money(p.price),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: kGreen,
                        fontWeight: FontWeight.w800,
                        fontSize: 15.5),
                  ),
                  if (_delivery) ...[
                    const SizedBox(height: 8),
                    if (qty == 0)
                      Container(
                        height: 42,
                        alignment: Alignment.center,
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
                      Align(
                        alignment: Alignment.center,
                        child: QtyStepper(
                          quantity: qty,
                          onAdd: () => _change(p, 1),
                          onRemove: () => _change(p, -1),
                        ),
                      ),
                  ]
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

  Widget _reviewForm() {
    final user = Api.currentUser.value;
    final canReview = !_reviewsLoading &&
        user != null && user.isUser && (user.token ?? '').isNotEmpty;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: kLine),
        boxShadow: kShadow,
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'قيّم تجربتك',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            canReview
                ? 'تقييمك هيظهر باسمك على طول بعد الإرسال'
                : user == null
                    ? 'سجّل دخول كعميل عشان تقدر تقيّم المكان'
                    : 'التقييم متاح للعملاء بس',
            style: const TextStyle(color: kMuted, height: 1.5),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  tooltip: '$i نجوم',
                  onPressed: canReview && !_reviewSubmitting
                      ? () => setState(() {
                            _reviewStars = i;
                            _reviewError = null;
                            _reviewSuccess = null;
                          })
                      : null,
                  icon: Icon(
                    i <= _reviewStars
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    size: 38,
                    color: kGold,
                  ),
                ),
            ],
          ),
          TextField(
            controller: _reviewComment,
            enabled: canReview && !_reviewSubmitting,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.right,
            keyboardType: TextInputType.multiline,
            textInputAction: TextInputAction.newline,
            minLines: 2,
            maxLines: 4,
            maxLength: 500,
            decoration: const InputDecoration(
              hintText: 'اكتب رأيك في المكان (اختياري)',
              counterText: '',
            ),
          ),
          if (_reviewError != null) ...[
            const SizedBox(height: 10),
            Text(
              _reviewError!,
              style: const TextStyle(
                  color: kRed, fontWeight: FontWeight.w700, height: 1.5),
            ),
          ],
          if (_reviewSuccess != null) ...[
            const SizedBox(height: 10),
            Text(
              _reviewSuccess!,
              style: const TextStyle(
                  color: kGreen, fontWeight: FontWeight.w800, height: 1.5),
            ),
          ],
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: canReview && !_reviewSubmitting ? _submitReview : null,
            icon: _reviewSubmitting
                ? const InlineLoader(size: 18)
                : const Icon(Icons.rate_review_outlined),
            label: Text(
              _reviewSubmitting ? 'بننشر تقييمك...' : 'إرسال التقييم',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _reviews() {
    if (_reviewsLoading) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(
          child: AshmounLoader(compact: true, message: 'بنجيب التقييمات...'),
        ),
      );
    }
    if (_reviewsList.isEmpty) {
      return const Text(
        'لا توجد تقييمات بعد، كن أول من يقيّم بعد تجربتك',
        style: TextStyle(color: kMuted, height: 1.6),
      );
    }
    return Column(
      children: [
        for (final r in _reviewsList) ...[
          Builder(builder: (context) {
            final name = (r['customerName'] ?? 'عميل أشمون').toString().trim();
            final comment = (r['comment'] ?? '').toString().trim();
            final stars = (r['stars'] as num?)?.toInt() ?? 0;
            return Container(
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
                      name.isEmpty ? '؟' : name.substring(0, 1),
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
                              child: Text(
                                name.isEmpty ? 'عميل أشمون' : name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800),
                              ),
                            ),
                            ...List.generate(
                              5,
                              (i) => Icon(
                                i < stars
                                    ? Icons.star_rounded
                                    : Icons.star_border_rounded,
                                size: 16,
                                color: kGold,
                              ),
                            ),
                          ],
                        ),
                        if (comment.isNotEmpty) ...[
                          const SizedBox(height: 5),
                          Text(
                            comment,
                            maxLines: 6,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: kMuted, height: 1.55),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

}
