import 'package:flutter/material.dart';
import '../api_service.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'admin_screen.dart';
import 'delivery_screen.dart';
import 'owner_screen.dart';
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
  late Future<List<Category>> _categories;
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

  void _push(Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async => setState(() {
            _categories = Api.categories();
            _reloadShops();
          }),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
            children: [
              _header(),
              const SizedBox(height: 18),
              TextField(
                onChanged: (v) => setState(() => query = v.trim()),
                decoration: const InputDecoration(
                  hintText: 'دوّر على محل أو خدمة...',
                  prefixIcon: Icon(Icons.search_rounded, color: kGreen),
                ),
              ),
              const SizedBox(height: 22),
              const SectionTitle(title: 'الأقسام'),
              _categoryRow(),
              const SizedBox(height: 24),
              Row(
                children: [
                  const Expanded(
                    child: SectionTitle(
                        title: 'المحلات والخدمات',
                        subtitle: 'اختار مكان واضغط على اللي عايزه'),
                  ),
                  FilterChip(
                    label: const Text('الأعلى تقييمًا'),
                    avatar: const Icon(Icons.star_rounded,
                        size: 18, color: kGold),
                    selected: topRated,
                    selectedColor: kGreenSoft,
                    checkmarkColor: kGreen,
                    onSelected: (v) => setState(() {
                      topRated = v;
                      _reloadShops();
                    }),
                  ),
                ],
              ),
              _shopList(),
            ],
          ),
        ),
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
              const Text('أهلاً بيك 👋',
                  style: TextStyle(color: kMuted, fontSize: 14)),
              const SizedBox(height: 2),
              Row(
                children: [
                  const Icon(Icons.location_on_rounded,
                      color: kGreen, size: 20),
                  const SizedBox(width: 4),
                  Text('أشمون، المنوفية',
                      style: Theme.of(context).textTheme.titleLarge),
                ],
              ),
            ],
          ),
        ),
        _iconBtn(Icons.storefront_rounded, 'صاحب محل',
            () => _push(const OwnerScreen())),
        _iconBtn(Icons.delivery_dining_rounded, 'التوصيل',
            () => _push(const DeliveryScreen())),
        _iconBtn(Icons.admin_panel_settings_rounded, 'الإدارة',
            () => _push(const AdminScreen())),
      ],
    );
  }

  Widget _iconBtn(IconData icon, String tip, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: IconButton.filledTonal(
        tooltip: tip,
        onPressed: onTap,
        icon: Icon(icon, color: kGreenDark),
        style: IconButton.styleFrom(backgroundColor: kGreenSoft),
      ),
    );
  }

  Widget _categoryRow() {
    return FutureBuilder<List<Category>>(
      future: _categories,
      builder: (context, snap) {
        if (snap.hasError) {
          return const Text('مش قادر أوصل للسيرفر، شغّل الباك إند وجرب تاني',
              style: TextStyle(color: kRed));
        }
        if (!snap.hasData) {
          return const SizedBox(
              height: 96, child: Center(child: CircularProgressIndicator()));
        }
        final items = <(int?, String, String)>[
          (null, 'الكل', '⭐'),
          ...snap.data!.map((c) => (c.id, c.name, c.icon)),
        ];
        return SizedBox(
          height: 104,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, i) {
              final (id, name, icon) = items[i];
              final selected = categoryId == id;
              return InkWell(
                borderRadius: BorderRadius.circular(22),
                onTap: () => setState(() {
                  categoryId = id;
                  _reloadShops();
                }),
                child: Container(
                  width: 84,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: selected ? kGreen : Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: selected ? kGreen : kLine),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(icon, style: const TextStyle(fontSize: 30)),
                      const SizedBox(height: 8),
                      Text(
                        name,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: selected ? Colors.white : kInk,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _shopList() {
    return FutureBuilder<List<Shop>>(
      future: _shops,
      builder: (context, snap) {
        if (snap.hasError) {
          return const Padding(
            padding: EdgeInsets.only(top: 40),
            child: EmptyState(
              emoji: '📡',
              title: 'مش قادر أوصل للسيرفر',
              subtitle: 'اتأكد إن الباك إند شغال وبعدين اسحب لتحت للتحديث',
            ),
          );
        }
        if (!snap.hasData) {
          return const Padding(
            padding: EdgeInsets.only(top: 48),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final shops = snap.data!
            .where((s) =>
                query.isEmpty ||
                s.name.contains(query) ||
                s.description.contains(query))
            .toList();
        if (shops.isEmpty) {
          return const Padding(
            padding: EdgeInsets.only(top: 40),
            child: EmptyState(
                emoji: '🏪',
                title: 'لسه مفيش محلات هنا',
                subtitle: 'جرب قسم تاني أو غيّر كلمة البحث'),
          );
        }
        return Column(
          children: [
            for (final shop in shops) ...[
              _shopCard(shop),
              const SizedBox(height: 12),
            ],
          ],
        );
      },
    );
  }

  Widget _shopCard(Shop shop) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => _push(ShopScreen(shop: shop)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ShopThumb(
                imageUrl: shop.imageUrl,
                emoji: shop.delivery ? '🛵' : '📅',
                size: 76,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(shop.name,
                              style:
                                  Theme.of(context).textTheme.titleMedium),
                        ),
                        RatingStars(
                            rating: shop.rating, count: shop.ratingCount),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(shop.description,
                        style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      children: [
                        Pill(
                          text: shop.delivery ? 'توصيل' : 'حجز / استفسار',
                          icon: shop.delivery
                              ? Icons.delivery_dining_rounded
                              : Icons.event_available_rounded,
                        ),
                        Pill(
                          text: shop.isOpen ? 'مفتوح دلوقتي' : 'مقفول',
                          icon: Icons.circle,
                          bg: shop.isOpen
                              ? kGreenSoft
                              : const Color(0xFFFDE8E8),
                          fg: shop.isOpen ? kGreenDark : kRed,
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
}
