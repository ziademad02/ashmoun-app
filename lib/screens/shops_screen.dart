import 'package:flutter/material.dart';
import '../api_service.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'shop_screen.dart';

// قائمة المتاجر والتقييمات زي المرجع: بحث وفلاتر وكروت أفقية بصور وتقييم.
// التوصيل فقط صيدليات/مطاعم/سوبر ماركت، والباقي دليل مكالمة/واتساب.
class ShopsScreen extends StatefulWidget {
  const ShopsScreen({super.key});
  @override
  State<ShopsScreen> createState() => _ShopsScreenState();
}

class _ShopsScreenState extends State<ShopsScreen> {
  String query = '';
  String filter = 'all'; // all | top | delivery | directory
  late Future<List<ShopCategory>> _categories;
  late Future<List<Shop>> _shops;

  @override
  void initState() {
    super.initState();
    _categories = Api.categories();
    _shops = Api.shops();
  }

  Future<void> _refresh() async => setState(() {
        _categories = Api.categories();
        _shops = Api.shops(topRated: filter == 'top');
      });

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Text('المتاجر في أشمون',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 4),
          const Text(
            'توصيل من الصيدليات والمطاعم والسوبر ماركت، وباقي الخدمات دليل للتواصل',
            style: TextStyle(color: kMuted, height: 1.55),
          ),
          const SizedBox(height: 14),
          TextField(
            onChanged: (v) => setState(() => query = v.trim()),
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.right,
            keyboardType: TextInputType.text,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'ابحث عن متجر...',
              prefixIcon: const Icon(Icons.search_rounded, color: kGreen),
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
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _chip('all', 'الكل'),
                _chip('top', 'الأعلى تقييمًا'),
                _chip('delivery', 'توصيل فقط'),
                _chip('directory', 'دليل خدمات'),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _list(),
        ],
      ),
    );
  }

  Widget _chip(String value, String label) {
    final selected = filter == value;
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
          color: selected ? Colors.white : kInk,
        ),
        side: BorderSide(color: selected ? kGreen : kLine),
        onSelected: (_) => setState(() {
          filter = value;
          _shops = Api.shops(topRated: value == 'top');
        }),
      ),
    );
  }

  Widget _list() {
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
                padding: EdgeInsets.only(top: 48),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final shops = snap.data!.where((s) {
              final matchesQuery = query.isEmpty ||
                  s.name.contains(query) ||
                  s.description.contains(query) ||
                  s.area.contains(query);
              final matchesFilter = switch (filter) {
                'delivery' => s.delivery,
                'directory' => !s.delivery,
                _ => true,
              };
              return matchesQuery && matchesFilter;
            }).toList();
            if (shops.isEmpty) {
              return const Padding(
                padding: EdgeInsets.only(top: 24),
                child: EmptyState(
                  icon: Icons.storefront_outlined,
                  title: 'لا توجد نتائج هنا بعد',
                  subtitle: 'جرّب فلترًا آخر أو غيّر كلمة البحث',
                ),
              );
            }
            return Column(
              children: [
                for (final shop in shops) ...[
                  ShopListCard(
                    shop: shop,
                    categoryIconKey: iconKeys[shop.categoryId] ?? 'shop',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ShopScreen(
                          shop: shop,
                          categoryIconKey:
                              iconKeys[shop.categoryId] ?? 'shop',
                        ),
                      ),
                    ),
                  ),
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
