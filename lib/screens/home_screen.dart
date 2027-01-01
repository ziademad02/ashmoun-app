import 'package:flutter/material.dart';
import '../api_service.dart';
import '../models.dart';
import '../theme.dart';
import '../search_util.dart';
import '../widgets.dart';
import 'shop_screen.dart';

// الرئيسية زي المرجع: موقع + جرس، أهلاً، بحث، بانر عرض،
// تصنيفات، الأعلى تقييمًا، وقائمة متاجر بكروت أفقية وتقييمات.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int? categoryId;
  bool topRated = false;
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
      onRefresh: () async => setState(() {
        _categories = Api.categories();
        _reloadShops();
      }),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          _header(),
          const SizedBox(height: 18),
          _search(),
          if (query.isEmpty) ...[
            const SizedBox(height: 12),
            _popularChips(),
            const SizedBox(height: 18),
            _offerBanner(),
          ] else ...[
            const SizedBox(height: 16),
            _searchResults(),
          ],
          // وقت البحث النتائج بس، عشان العميل ميتوهش في الصفحة.
          if (query.isEmpty) ...[
          const SizedBox(height: 26),
          SectionTitle(
            title: 'التصنيفات',
            subtitle: 'توصيل من الصيدليات والمطاعم والسوبر ماركت، ودليل باقي خدمات أشمون',
            trailing: TextButton(
              onPressed: () => setState(() {
                categoryId = null;
                _reloadShops();
              }),
              child: const Text('عرض الكل'),
            ),
          ),
          _categoryGrid(),
          const SizedBox(height: 28),
          SectionTitle(
            title: categoryId == null ? 'الأعلى تقييمًا في أشمون' : 'المتاجر والخدمات',
            subtitle: 'دوس على المحل وشوف اللي عنده',
            trailing: FilterChip(
              label: const Text('الأعلى تقييمًا',
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              avatar: const Icon(Icons.star_rounded, size: 17, color: kGold),
              selected: topRated,
              onSelected: (v) => setState(() {
                topRated = v;
                _reloadShops();
              }),
            ),
          ),
          _shopList(),
          ],
        ],
      ),
    );
  }

  Widget _header() {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.location_on_rounded, size: 18, color: kGreen),
                  SizedBox(width: 4),
                  Flexible(
                      child: Text('أشمون، المنوفية',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontWeight: FontWeight.w700, color: kMuted))),
                  Icon(Icons.keyboard_arrow_down_rounded,
                      size: 18, color: kMuted),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                  'أهلاً، ${(Api.currentUser.value?.name ?? 'بيك').split(' ').first} 👋',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                      color: kInk)),
              const SizedBox(height: 2),
              const Text('محتاج إيه النهاردة؟',
                  style: TextStyle(color: kMuted, fontSize: 14)),
            ],
          ),
        ),
        Stack(
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: kLine),
              ),
              child: const Icon(Icons.notifications_none_rounded,
                  color: kGreenDark, size: 25),
            ),
            Positioned(
              top: 10,
              left: 12,
              child: Container(
                width: 9,
                height: 9,
                decoration: const BoxDecoration(
                    color: kRed, shape: BoxShape.circle),
              ),
            ),
          ],
        ),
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
      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        hintText: 'بتدور على إيه؟ اكتب اسم الحاجة...',
        hintStyle: const TextStyle(fontSize: 16),
        prefixIcon: const Icon(Icons.search_rounded, color: kGreen, size: 28),
        suffixIcon: query.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.close_rounded, size: 26),
                tooltip: 'امسح البحث',
                onPressed: _clearSearch,
              ),
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: const BorderSide(color: kLine),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: const BorderSide(color: kGreen, width: 1.4),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: const BorderSide(color: kGreen, width: 2.2),
        ),
      ),
    );
  }

  // أكتر حاجات الناس بتدور عليها: ضغطة واحدة من غير كتابة.
  Widget _popularChips() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        const Text('الناس بتدور على: ',
            style: TextStyle(color: kMuted, fontWeight: FontWeight.w700)),
        for (final word in _popular)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 8),
            child: ActionChip(
              label: Text(word,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w700)),
              backgroundColor: Colors.white,
              side: const BorderSide(color: kLine),
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              onPressed: () {
                _searchController.text = word;
                _runSearch(word);
              },
            ),
          ),
      ]),
    );
  }

  // نتائج البحث: منتجات الأول (ضغطة تفتح المحل والمنتج جاهز)، وبعدها المحلات.
  Widget _searchResults() {
    if (_searching && _results == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final results = _results;
    if (results == null || results.isEmpty) {
      return EmptyState(
        icon: Icons.search_off_rounded,
        title: 'ملقيناش «$query»',
        subtitle: 'جرّب كلمة أقصر، أو دوس على قسم تحت وشوف اللي فيه',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (results.products.isNotEmpty) ...[
          const SectionTitle(
              title: 'لقينا اللي بتدور عليه',
              subtitle: 'دوس على الحاجة وهتروح لمحلها على طول'),
          for (final hit in results.products) ...[
            _productHitCard(hit),
            const SizedBox(height: 12),
          ],
        ],
        if (results.shops.isNotEmpty) ...[
          const SizedBox(height: 8),
          const SectionTitle(title: 'محلات وأماكن'),
          for (final shop in results.shops) ...[
            ShopListCard(
              shop: shop,
              categoryIconKey: 'shop',
              onTap: () => _openShop(shop, 'shop'),
            ),
            const SizedBox(height: 14),
          ],
        ],
        Center(
          child: TextButton.icon(
            onPressed: _clearSearch,
            icon: const Icon(Icons.arrow_back_rounded),
            label: const Text('رجوع لكل المحلات',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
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
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _openShop(shop, 'shop', productId: p.id),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: kLine),
            boxShadow: kShadow,
          ),
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            ShopThumb(
                imageUrl: p.imageUrl,
                icon: Icons.shopping_bag_outlined,
                size: 64,
                radius: 16),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 3),
                  Text(
                      '${shop.name}${shop.area.isEmpty ? '' : ' • ${shop.area}'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: kMuted, fontSize: 13.5)),
                  const SizedBox(height: 3),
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
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(children: [
              Text(money(p.price),
                  style: const TextStyle(
                      color: kGreen,
                      fontSize: 16,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(
                  color: kGreen,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(shop.delivery ? 'اطلبها' : 'شوفها',
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 14)),
              ),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _offerBanner() {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [kGreenDeep, kGreen, kEmerald],
          begin: Alignment.centerRight,
          end: Alignment.centerLeft,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: kShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: kGold,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text('عرض اليوم',
                        style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: kInk)),
                  ),
                  const SizedBox(height: 10),
                  const Text('خصم 25% على أول طلب',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 5),
                  const Text('من محلات التوصيل المشاركة في أشمون',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: Colors.white70, fontSize: 13)),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: () => setState(() {
                      categoryId = 3;
                      _reloadShops();
                    }),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: kGreenDeep,
                      minimumSize: const Size(0, 52),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      textStyle: const TextStyle(
                          fontSize: 14.5, fontWeight: FontWeight.w800),
                    ),
                    child: const Text('اطلب دلوقتي',
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(
            width: MediaQuery.sizeOf(context).width < 360 ? 72 : 110,
            height: 148,
            child: Image.network(
              'https://images.unsplash.com/photo-1568901346375-23c9450c58cd?auto=format&fit=crop&w=500&q=70',
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const ColoredBox(
                color: kGreenDark,
                child: Icon(Icons.fastfood_outlined,
                    color: Colors.white, size: 48),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _categoryGrid() {
    return FutureBuilder<List<ShopCategory>>(
      future: _categories,
      builder: (context, snap) {
        if (!snap.hasData) {
          return const SizedBox(
              height: 110, child: Center(child: CircularProgressIndicator()));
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
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: MediaQuery.sizeOf(context).width < 340 ? 3 : 4,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.56,
          ),
          itemBuilder: (context, i) {
            final item = items[i];
            final selected = categoryId == item.id;
            return Material(
              color: selected ? kGreen : kMintSoft,
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => setState(() {
                  categoryId = item.id;
                  _reloadShops();
                }),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: selected ? kGreen : kMint),
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Stack(
                        children: [
                          ShopThumb(
                            imageUrl: item.image,
                            icon: item.id == null
                                ? Icons.grid_view_rounded
                                : categoryIcon(item.icon),
                            size: 46,
                            radius: 16,
                          ),
                          Positioned(
                            bottom: -1,
                            left: -1,
                            child: Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: selected ? Colors.white : kGreen,
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white, width: 1.5),
                              ),
                              child: Icon(
                                item.id == null
                                    ? Icons.grid_view_rounded
                                    : categoryIcon(item.icon),
                                size: 13,
                                color: selected ? kGreen : Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.name,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.25,
                          fontWeight: FontWeight.w700,
                          color: selected ? Colors.white : kInk,
                        ),
                      ),
                      if (item.delivery != null)
                        Text(
                          item.delivery! ? 'توصيل' : 'دليل',
                          style: TextStyle(
                            fontSize: 10.5,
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
            );
          },
        );
      },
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
              return const Padding(
                padding: EdgeInsets.only(top: 40),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final shops = snap.data!
                .where((s) =>
                    query.isEmpty ||
                    matchesQuery(query, s.name) ||
                    matchesQuery(query, s.description) ||
                    matchesQuery(query, s.area))
                .toList();
            if (shops.isEmpty) {
              return const Padding(
                padding: EdgeInsets.only(top: 24),
                child: EmptyState(
                  icon: Icons.storefront_outlined,
                  title: 'لا توجد نتائج هنا بعد',
                  subtitle: 'جرّب قسمًا آخر أو غيّر كلمة البحث',
                ),
              );
            }
            return Column(
              children: [
                for (final shop in shops) ...[
                  ShopListCard(shop: shop, categoryIconKey: iconKeys[shop.categoryId] ?? 'shop', onTap: () => _openShop(shop, iconKeys[shop.categoryId] ?? 'shop')),
                  const SizedBox(height: 14),
                ],
              ],
            );
          },
        );
      },
    );
  }

}
