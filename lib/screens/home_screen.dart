import 'package:flutter/material.dart';
import '../api_service.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'shop_screen.dart';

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
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
        children: [
          ValueListenableBuilder<bool>(
            valueListenable: Api.demoMode,
            builder: (_, demo, __) =>
                demo ? const OfflineBanner() : const SizedBox.shrink(),
          ),
          _hero(),
          const SizedBox(height: 28),
          const SectionTitle(
            title: 'تصفح الأقسام',
            subtitle: 'أقسام توصيل وأقسام حجز وخدمات',
          ),
          _categoryGrid(),
          const SizedBox(height: 28),
          SectionTitle(
            title: 'المحلات والخدمات',
            subtitle: 'اختر مكانًا لعرض منتجاته أو خدماته',
            trailing: FilterChip(
              label: const Text('الأعلى تقييمًا'),
              avatar:
                  const Icon(Icons.star_rounded, size: 17, color: kGold),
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

  Widget _hero() {
    return HeroBackdrop(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: Colors.white24),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.location_on_outlined,
                        size: 16, color: kGoldSoft),
                    SizedBox(width: 5),
                    Text('أشمون، المنوفية',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              const Spacer(),
              const Text('أشمون في جيبك',
                  style: TextStyle(
                      color: kGoldSoft,
                      fontSize: 13,
                      fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 20),
          const Text(
            'محلات وخدمات مدينتك\nفي مكان واحد',
            style: TextStyle(
              color: Colors.white,
              fontSize: 29,
              fontWeight: FontWeight.w800,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'اطلب من محلات التوصيل وتابع طلبك، أو احجز خدمة وتواصل مع مقدمها مباشرة.',
            style: TextStyle(color: Colors.white70, fontSize: 14.5, height: 1.6),
          ),
          const SizedBox(height: 20),
          TextField(
            onChanged: (v) => setState(() => query = v.trim()),
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.right,
            keyboardType: TextInputType.text,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'ابحث عن محل أو خدمة',
              prefixIcon: const Icon(Icons.search_rounded, color: kGreen),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: kGold, width: 1.6),
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _HeroFeature(
                  icon: Icons.delivery_dining_outlined, text: 'توصيل وتتبع'),
              _HeroFeature(
                  icon: Icons.event_available_outlined, text: 'حجز خدمات'),
              _HeroFeature(icon: Icons.star_outline_rounded, text: 'تقييمات حقيقية'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _categoryGrid() {
    return FutureBuilder<List<ShopCategory>>(
      future: _categories,
      builder: (context, snap) {
        if (snap.hasError) {
          return const Text('تعذر الاتصال بالخادم، شغّل الباك إند وحاول مجددًا',
              style: TextStyle(color: kRed));
        }
        if (!snap.hasData) {
          return const SizedBox(
              height: 120, child: Center(child: CircularProgressIndicator()));
        }
        final items = <({int? id, String name, String icon, bool? delivery})>[
          (id: null, name: 'الكل', icon: 'shop', delivery: null),
          ...snap.data!.map((c) =>
              (id: c.id, name: c.name, icon: c.icon, delivery: c.delivery)),
        ];
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.66,
          ),
          itemBuilder: (context, i) {
            final item = items[i];
            final selected = categoryId == item.id;
            return Material(
              color: selected ? kGreen : Colors.white,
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
                    border: Border.all(color: selected ? kGreen : kLine),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: selected ? Colors.white.withValues(alpha: 0.14) : kGreenSoft,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          item.id == null
                              ? Icons.grid_view_rounded
                              : categoryIcon(item.icon),
                          size: 23,
                          color: selected ? Colors.white : kGreenDark,
                        ),
                      ),
                      const SizedBox(height: 9),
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
                      if (item.delivery != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          item.delivery! ? 'توصيل' : 'حجز',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: selected
                                ? kGoldSoft
                                : (item.delivery! ? kGreen : kGold),
                          ),
                        ),
                      ],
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
            if (snap.hasError) {
              return const Padding(
                padding: EdgeInsets.only(top: 24),
                child: EmptyState(
                  icon: Icons.cloud_off_outlined,
                  title: 'تعذر الاتصال بالخادم',
                  subtitle: 'تأكد أن الباك إند يعمل ثم اسحب للأسفل للتحديث',
                ),
              );
            }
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
                  const SizedBox(height: 16),
                ],
              ],
            );
          },
        );
      },
    );
  }

  Widget _shopCard(Shop shop, String iconKey) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: kLine),
        boxShadow: kShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openShop(shop, iconKey),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ShopCover(shop: shop, categoryIconKey: iconKey),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(shop.name,
                            style: Theme.of(context).textTheme.titleLarge),
                      ),
                      const Icon(Icons.arrow_back_ios_new_rounded,
                          size: 17, color: kMuted),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(shop.description,
                      style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 16,
                    runSpacing: 8,
                    children: [
                      if (shop.area.isNotEmpty)
                        _meta(Icons.location_on_outlined, shop.area),
                      if (shop.delivery && shop.etaMinutes != null)
                        _meta(Icons.schedule_outlined,
                            '${shop.etaMinutes} دقيقة تقريبًا'),
                      if (shop.delivery && shop.deliveryFee != null)
                        _meta(Icons.delivery_dining_outlined,
                            'رسوم التوصيل ${money(shop.deliveryFee!)}'),
                      if (!shop.delivery)
                        _meta(Icons.event_available_outlined,
                            'حجز أو استفسار بالمكالمة'),
                      _meta(
                        Icons.circle,
                        shop.isOpen ? 'مفتوح الآن' : 'مغلق حاليًا',
                        color: shop.isOpen ? kGreen : kRed,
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

  Widget _meta(IconData icon, String text, {Color color = kMuted}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 5),
        Text(text,
            style: TextStyle(
                color: color, fontSize: 12.5, fontWeight: FontWeight.w600)),
      ],
    );
  }
}

class _HeroFeature extends StatelessWidget {
  final IconData icon;
  final String text;
  const _HeroFeature({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white10,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: kGoldSoft),
          const SizedBox(width: 6),
          Text(text,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
