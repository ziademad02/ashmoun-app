import 'package:flutter/material.dart';
import '../api_service.dart';
import '../models.dart';
import '../theme.dart';
import '../search_util.dart';
import '../widgets.dart';
import '../ui_theme.dart';
import 'notifications_screen.dart';
import 'rides_coming_soon_screen.dart';
import 'shop_screen.dart';

// الرئيسية عملية زي تطبيقات التوصيل: موقع + بحث، بانر عرض صغير،
// تصنيفات بتتحرك بالعرض، والمحلات على طول تحتها من غير فراغات.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int? categoryId;
  bool topRated = false;
  bool onlyDelivery = false;
  bool onlyOpen = false;
  String query = '';
  final _searchController = TextEditingController();
  SearchResults? _results;
  bool _searching = false;
  int _searchSeq = 0;
  static const _popular = ['سكر', 'زيت', 'بيتزا', 'شاورما', 'فيتامين', 'برجر'];
  late Future<List<ShopCategory>> _categories;
  late Future<List<Shop>> _shops;

  @override
  void initState() {
    super.initState();
    _categories = Api.categories();
    _reloadShops();
  }

  void _reloadShops() {
    _shops = Api.shops(categoryId: categoryId, topRated: topRated);
  }

  void _openShop(Shop shop, String iconKey, {int? productId}) =>
      Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => ShopScreen(
                shop: shop,
                categoryIconKey: iconKey,
                highlightProductId: productId)),
      );

  // بحث فوري مع كل حرف، وآخر بحث بس هو اللي يتعرض.
  Future<void> _runSearch(String value) async {
    final seq = ++_searchSeq;
    setState(() {
      query = value.trim();
      _searching = query.isNotEmpty;
      if (query.isEmpty) _results = null;
    });
    if (query.isEmpty) return;
    final results = await Api.search(query);
    if (!mounted || seq != _searchSeq) return;
    setState(() {
      _results = results;
      _searching = false;
    });
  }

  void _clearSearch() {
    _searchController.clear();
    _runSearch('');
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async {
        Api.fetchUiTheme();
        setState(() {
          _categories = Api.categories();
          _reloadShops();
        });
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
        children: [
          _header(),
          const SizedBox(height: 12),
          _search(),
          if (query.isEmpty) ...[
            const SizedBox(height: 10),
            _popularChips(),
            const SizedBox(height: 14),
            ValueListenableBuilder<ServerUiTheme>(
              valueListenable: Api.uiTheme,
              builder: (_, __, ___) => _offerBanner(),
            ),
            const SizedBox(height: 14),
            _sectionRow('خدمة جديدة'),
            const SizedBox(height: 10),
            const RidesComingSoonCard(),
            const SizedBox(height: 18),
            _sectionRow('التصنيفات',
                actionLabel: categoryId == null ? null : 'عرض الكل',
                onAction: () => setState(() {
                      categoryId = null;
                      _reloadShops();
                    })),
            const SizedBox(height: 10),
            _categoryStrip(),
            const SizedBox(height: 18),
            _sectionRow(
                categoryId == null ? 'محلات أشمون' : 'المتاجر والخدمات'),
            const SizedBox(height: 10),
            _filterChips(),
            const SizedBox(height: 12),
            _shopList(),
          ] else ...[
            const SizedBox(height: 14),
            _searchResults(),
          ],
        ],
      ),
    );
  }

  Widget _sectionRow(String title,
      {String? actionLabel, VoidCallback? onAction}) {
    return Row(
      children: [
        Expanded(
          child: Text(title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 18, fontWeight: FontWeight.w800, color: kInk)),
        ),
        if (actionLabel != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(actionLabel,
                style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
      ],
    );
  }

  Widget _header() {
    final name = (Api.currentUser.value?.name ?? '').split(' ').first;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.location_on_rounded, size: 17, color: kGreen),
                  SizedBox(width: 3),
                  Flexible(
                      child: Text('التوصيل إلى أشمون، المنوفية',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: kMuted))),
                  Icon(Icons.keyboard_arrow_down_rounded,
                      size: 17, color: kMuted),
                ],
              ),
              const SizedBox(height: 3),
              Text(name.isEmpty ? 'محتاج إيه النهاردة؟' : 'أهلاً $name، محتاج إيه؟',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: kInk)),
            ],
          ),
        ),
        const SizedBox(width: 10),
        const NotificationBell(),
      ],
    );
  }

  Widget _search() {
    return TextField(
      controller: _searchController,
      onChanged: _runSearch,
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.right,
      keyboardType: TextInputType.text,
      textInputAction: TextInputAction.search,
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        isDense: true,
        hintText: 'بتدور على إيه؟ اكتب اسم الحاجة...',
        hintStyle: const TextStyle(fontSize: 15),
        prefixIcon: const Icon(Icons.search_rounded, color: kGreen, size: 25),
        suffixIcon: query.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.close_rounded, size: 24),
                tooltip: 'امسح البحث',
                onPressed: _clearSearch,
              ),
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: kLine),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: kLine),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: kGreen, width: 1.8),
        ),
      ),
    );
  }

  // أكتر حاجات الناس بتدور عليها: ضغطة واحدة من غير كتابة.
  Widget _popularChips() {
    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          const Center(
            child: Text('الناس بتدور على: ',
                style: TextStyle(
                    color: kMuted, fontSize: 13, fontWeight: FontWeight.w700)),
          ),
          for (final word in _popular)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 7),
              child: ActionChip(
                label: Text(word,
                    style: const TextStyle(
                        fontSize: 13.5, fontWeight: FontWeight.w700)),
                backgroundColor: Colors.white,
                side: const BorderSide(color: kLine),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                onPressed: () {
                  _searchController.text = word;
                  _runSearch(word);
                },
              ),
            ),
        ],
      ),
    );
  }

  // فلاتر سريعة فوق المحلات على طول.
  Widget _filterChips() {
    Widget chip(String label, IconData icon, bool selected,
        ValueChanged<bool> onSelected) {
      return FilterChip(
        label: Text(label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        avatar: Icon(icon, size: 16, color: selected ? kGreenDark : kGold),
        selected: selected,
        showCheckmark: false,
        visualDensity: VisualDensity.compact,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        onSelected: onSelected,
      );
    }

    return SizedBox(
      height: 38,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          chip('الأعلى تقييمًا', Icons.star_rounded, topRated, (v) {
            setState(() {
              topRated = v;
              _reloadShops();
            });
          }),
          const SizedBox(width: 8),
          chip('توصيل فقط', Icons.delivery_dining_outlined, onlyDelivery,
              (v) => setState(() => onlyDelivery = v)),
          const SizedBox(width: 8),
          chip('مفتوح دلوقتي', Icons.circle, onlyOpen,
              (v) => setState(() => onlyOpen = v)),
        ],
      ),
    );
  }

  // نتائج البحث: منتجات الأول (ضغطة تفتح المحل والمنتج جاهز)، وبعدها المحلات.
  Widget _searchResults() {
    if (_searching && _results == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: Center(child: AshmounLoader(compact: true, message: 'بندور لك عليها...')),
      );
    }
    final results = _results;
    if (results == null || results.isEmpty) {
      return EmptyState(
        icon: Icons.search_off_rounded,
        title: 'ملقيناش «$query»',
        subtitle: 'جرّب كلمة أقصر، أو امسح البحث وشوف التصنيفات',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (results.products.isNotEmpty) ...[
          _sectionRow('لقينا اللي بتدور عليه'),
          const SizedBox(height: 10),
          for (final hit in results.products) ...[
            _productHitCard(hit),
            const SizedBox(height: 10),
          ],
        ],
        if (results.shops.isNotEmpty) ...[
          const SizedBox(height: 6),
          _sectionRow('محلات وأماكن'),
          const SizedBox(height: 10),
          for (final shop in results.shops) ...[
            _compactShopCard(shop, 'shop'),
            const SizedBox(height: 10),
          ],
        ],
        Center(
          child: TextButton.icon(
            onPressed: _clearSearch,
            icon: const Icon(Icons.arrow_back_rounded),
            label: const Text('رجوع لكل المحلات',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          ),
        ),
      ],
    );
  }

  Widget _productHitCard(ProductHit hit) {
    final p = hit.product;
    final shop = hit.shop;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openShop(shop, 'shop', productId: p.id),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: kLine),
          ),
          padding: const EdgeInsets.all(10),
          child: Row(children: [
            ShopThumb(
                imageUrl: p.imageUrl,
                icon: Icons.shopping_bag_outlined,
                size: 56,
                radius: 12),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 15.5, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(
                      '${shop.name}${shop.area.isEmpty ? '' : ' • ${shop.area}'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: kMuted, fontSize: 12.5)),
                  const SizedBox(height: 2),
                  Text(
                      shop.delivery
                          ? (shop.isOpen ? 'توصيل لباب البيت' : 'المحل مقفول دلوقتي')
                          : 'دليل: مكالمة أو واتساب',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: shop.delivery && shop.isOpen
                              ? kEmerald
                              : kGold,
                          fontSize: 12,
                          fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(children: [
              Text(money(p.price),
                  maxLines: 1,
                  style: const TextStyle(
                      color: kGreen,
                      fontSize: 15,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 5),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: kGreen,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(shop.delivery ? 'اطلبها' : 'شوفها',
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 13)),
              ),
            ]),
          ]),
        ),
      ),
    );
  }

  // بانر موسمي من السيرفر: تدرج غني + أنيميشن LottieFiles + زينة
  // Flutter خفيفة (دوائر/أقواس). العادي يفضل بانر العرض البسيط.
  Widget _seasonalBanner(ServerUiTheme t) {
    final narrow = MediaQuery.sizeOf(context).width < 360;
    return Material(
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => setState(() {
          categoryId = 3;
          _reloadShops();
        }),
        child: Container(
          height: 142,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [t.deep, t.primary, t.deep],
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
            ),
          ),
          child: Stack(children: [
            // أقواس ودوائر ذهبية خفيفة ورا النص والأنيميشن.
            PositionedDirectional(
              start: -34,
              top: -52,
              child: Container(
                width: 132,
                height: 132,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                      color: t.accent.withValues(alpha: 0.38), width: 18),
                ),
              ),
            ),
            PositionedDirectional(
              end: 54,
              bottom: -64,
              child: Container(
                width: 128,
                height: 128,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
            ),
            if (t.overlayAnimationUrl != null)
              PositionedDirectional(
                start: 0,
                top: 0,
                bottom: 0,
                width: narrow ? 150 : 190,
                child: IgnorePointer(
                  child: Opacity(
                    opacity: 0.34,
                    child: SeasonalLottie(theme: t, size: 190, overlay: true),
                  ),
                ),
              ),
            Row(children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 6, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 3),
                        decoration: BoxDecoration(
                          color: t.accent,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(t.bannerBadge,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                color: kInk)),
                      ),
                      const SizedBox(height: 6),
                      Text(t.bannerTitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              height: 1.25,
                              fontWeight: FontWeight.w900)),
                      const SizedBox(height: 4),
                      Text(t.bannerSubtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12.5,
                              height: 1.35)),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 13, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Text(t.bannerAction,
                              style: TextStyle(
                                  color: t.deep,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900)),
                          const SizedBox(width: 4),
                          Icon(Icons.arrow_back_rounded,
                              color: t.deep, size: 16),
                        ]),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(
                width: narrow ? 104 : 132,
                height: 142,
                child: SeasonalLottie(theme: t, size: narrow ? 104 : 132),
              ),
            ]),
          ]),
        ),
      ),
    );
  }

  // بانر عرض صغير: سطرين وزرار، مش واخد نص الشاشة.
  Widget _offerBanner() {
    final serverTheme = Api.uiTheme.value;
    if (serverTheme.isSeasonal) return _seasonalBanner(serverTheme);
    return Material(
      color: kGreenDeep,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => setState(() {
          categoryId = 3;
          _reloadShops();
        }),
        child: SizedBox(
          height: 118,
          child: Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 8, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: kGold,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text('عرض اليوم',
                                style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: kInk)),
                          ),
                          const SizedBox(width: 8),
                          const Flexible(
                            child: Text('خصم 25% على أول طلب',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      const Text('من محلات التوصيل المشاركة في أشمون',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              TextStyle(color: Colors.white70, fontSize: 12.5)),
                      const SizedBox(height: 7),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text('اطلب دلوقتي',
                            style: TextStyle(
                                color: kGreenDeep,
                                fontSize: 13,
                                fontWeight: FontWeight.w800)),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(
                width: MediaQuery.sizeOf(context).width < 360 ? 76 : 96,
                height: 118,
                child: Image.network(
                  'https://images.unsplash.com/photo-1568901346375-23c9450c58cd?auto=format&fit=crop&w=500&q=70',
                  fit: BoxFit.cover,
                  cacheWidth: 360,
                  errorBuilder: (_, __, ___) => const ColoredBox(
                    color: kGreenDark,
                    child: Icon(Icons.fastfood_outlined,
                        color: Colors.white, size: 36),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // تصنيفات بتتحرك بالعرض: كروت صغيرة في صف واحد، والمحلات بعدها على طول.
  Widget _categoryStrip() {
    return FutureBuilder<List<ShopCategory>>(
      future: _categories,
      builder: (context, snap) {
        if (!snap.hasData) {
          return const SizedBox(
              height: 112,
              child: Row(children: [
                ShimmerBox(width: 74, height: 112, radius: 18),
                SizedBox(width: 10),
                ShimmerBox(width: 74, height: 112, radius: 18),
                SizedBox(width: 10),
                ShimmerBox(width: 74, height: 112, radius: 18),
                SizedBox(width: 10),
                ShimmerBox(width: 74, height: 112, radius: 18),
              ]));
        }
        final items = <({int? id, String name, String icon, bool? delivery, String? image})>[
          (id: null, name: 'الكل', icon: 'shop', delivery: null, image: 'https://images.unsplash.com/photo-1441986300917-64674bd600d8?auto=format&fit=crop&w=700&q=70'),
          ...snap.data!.map((c) => (
                id: c.id,
                name: c.name,
                icon: c.icon,
                delivery: c.delivery,
                image: c.imageUrl
              )),
        ];
        return SizedBox(
          height: 112,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, i) {
              final item = items[i];
              final selected = categoryId == item.id;
              return SizedBox(
                width: 74,
                child: Material(
                  color: selected ? kGreen : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => setState(() {
                      categoryId = item.id;
                      _reloadShops();
                    }),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border:
                            Border.all(color: selected ? kGreen : kLine),
                      ),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 4, vertical: 6),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          ShopThumb(
                            imageUrl: item.image,
                            icon: item.id == null
                                ? Icons.grid_view_rounded
                                : categoryIcon(item.icon),
                            size: 42,
                            radius: 13,
                          ),
                          const SizedBox(height: 5),
                          Text(
                            item.name,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              height: 1.2,
                              fontWeight: FontWeight.w700,
                              color: selected ? Colors.white : kInk,
                            ),
                          ),
                          if (item.delivery != null)
                            Text(
                              item.delivery! ? 'توصيل' : 'دليل',
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: selected
                                    ? kMint
                                    : (item.delivery! ? kEmerald : kGold),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  // كارت محل مضغوط: صورة صغيرة وكل المعلومات في سطرين.
  Widget _compactShopCard(Shop shop, String iconKey) {
    final meta = <String>[
      if (shop.area.isNotEmpty) shop.area,
      if (shop.delivery && shop.etaMinutes != null) '${shop.etaMinutes} دقيقة',
      if (shop.delivery && shop.deliveryFee != null)
        'توصيل ${money(shop.deliveryFee!)}',
      if (!shop.delivery) 'مكالمة / واتساب',
    ].join(' • ');
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openShop(shop, iconKey),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: kLine),
          ),
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              Stack(
                children: [
                  ShopThumb(
                    imageUrl: shop.imageUrl,
                    icon: categoryIcon(iconKey),
                    size: 68,
                    radius: 13,
                  ),
                  if (!shop.isOpen)
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.black45,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        alignment: Alignment.center,
                        child: const Text('مغلق',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w800)),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(shop.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                  color: kInk)),
                        ),
                        const SizedBox(width: 6),
                        ServiceTypePill(delivery: shop.delivery),
                      ],
                    ),
                    if (shop.description.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(shop.description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: kMuted, fontSize: 12.5)),
                    ],
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        const Icon(Icons.star_rounded,
                            size: 15, color: kGold),
                        const SizedBox(width: 2),
                        Text(
                            shop.rating == 0
                                ? 'جديد'
                                : '${shop.rating.toStringAsFixed(1)} (${shop.ratingCount})',
                            maxLines: 1,
                            style: const TextStyle(
                                fontSize: 12.5, fontWeight: FontWeight.w800)),
                        if (meta.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(meta,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: kMuted,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600)),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _shopList() {
    return FutureBuilder<List<ShopCategory>>(
      future: _categories,
      builder: (context, catSnap) {
        final iconKeys = {
          for (final c in catSnap.data ?? <ShopCategory>[]) c.id: c.icon
        };
        return FutureBuilder<List<Shop>>(
          future: _shops,
          builder: (context, snap) {
            if (!snap.hasData) {
              return const SkeletonList(message: 'بنجيب المحلات...');
            }
            final shops = snap.data!
                .where((s) =>
                    (!onlyDelivery || s.delivery) &&
                    (!onlyOpen || s.isOpen))
                .toList();
            if (shops.isEmpty) {
              return const Padding(
                padding: EdgeInsets.only(top: 16),
                child: EmptyState(
                  icon: Icons.storefront_outlined,
                  title: 'لا توجد نتائج هنا بعد',
                  subtitle: 'جرّب قسمًا آخر أو شيل الفلاتر',
                ),
              );
            }
            return Column(
              children: [
                for (final shop in shops) ...[
                  _compactShopCard(
                      shop, iconKeys[shop.categoryId] ?? 'shop'),
                  const SizedBox(height: 10),
                ],
              ],
            );
          },
        );
      },
    );
  }
}
