import 'package:flutter/material.dart';
import '../api_service.dart';
import '../models.dart';
import '../theme.dart';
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

  void _openShop(Shop shop, String iconKey) => Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => ShopScreen(shop: shop, categoryIconKey: iconKey)),
      );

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
          const SizedBox(height: 18),
          _offerBanner(),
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
            subtitle: 'اختر مكانًا لعرض منتجاته أو خدماته',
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
              const Text('أهلاً بيك 👋',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 25,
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
      onChanged: (v) => setState(() => query = v.trim()),
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.right,
      keyboardType: TextInputType.text,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'ابحث عن متجر، منتج، خدمة...',
        prefixIcon: const Icon(Icons.search_rounded, color: kGreen),
        suffixIcon: const Icon(Icons.tune_rounded, color: kMuted),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: kLine),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: kLine),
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
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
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
                          fontSize: 21,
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
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      textStyle: const TextStyle(
                          fontSize: 14.5, fontWeight: FontWeight.w800),
                    ),
                    child: const Text('اطلب دلوقتي ←',
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(
            width: MediaQuery.sizeOf(context).width < 360 ? 82 : 118,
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
            childAspectRatio: 0.68,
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
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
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
                            size: 52,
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
                      const SizedBox(height: 8),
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
                    s.name.contains(query) ||
                    s.description.contains(query) ||
                    s.area.contains(query))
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
                  _shopCard(shop, iconKeys[shop.categoryId] ?? 'shop'),
                  const SizedBox(height: 14),
                ],
              ],
            );
          },
        );
      },
    );
  }

  // كارت متجر أفقي زي قائمة المتاجر في المرجع: صورة وتقييم ووقت ورسوم.
  Widget _shopCard(Shop shop, String iconKey) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: kLine),
        boxShadow: kShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openShop(shop, iconKey),
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  ShopThumb(
                    imageUrl: shop.imageUrl,
                    icon: categoryIcon(iconKey),
                    size: MediaQuery.sizeOf(context).width < 360 ? 76 : 96,
                    radius: 18,
                  ),
                  Positioned(
                    bottom: 7,
                    right: 7,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: kGreen,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.star_rounded,
                              size: 13, color: Colors.white),
                          const SizedBox(width: 3),
                          Text(
                            shop.rating == 0
                                ? 'جديد'
                                : shop.rating.toStringAsFixed(1),
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 15),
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
                              style: Theme.of(context).textTheme.titleMedium),
                        ),
                        ServiceTypePill(delivery: shop.delivery),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(shop.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 14,
                      runSpacing: 6,
                      children: [
                        if (shop.area.isNotEmpty)
                          _meta(Icons.location_on_outlined, shop.area),
                        if (shop.delivery && shop.etaMinutes != null)
                          _meta(Icons.schedule_outlined,
                              '${shop.etaMinutes} دقيقة'),
                        if (shop.delivery && shop.deliveryFee != null)
                          _meta(Icons.delivery_dining_outlined,
                              'توصيل ${money(shop.deliveryFee!)}'),
                        if (!shop.delivery)
                          _meta(Icons.call_outlined, 'مكالمة / واتساب'),
                        _meta(
                          Icons.circle,
                          shop.isOpen ? 'مفتوح' : 'مغلق',
                          color: shop.isOpen ? kEmerald : kRed,
                        ),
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

  Widget _meta(IconData icon, String text, {Color color = kMuted}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 4),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 150),
          child: Text(text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: color, fontSize: 12.5, fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }
}
