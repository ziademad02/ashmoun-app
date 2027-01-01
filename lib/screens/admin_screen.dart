import 'package:flutter/material.dart';
import '../api_service.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

// لوحة إدارة المنصة: طلبات التوصيل والمبيعات والعمولة.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});
  @override
  State<AdminScreen> createState() => _State();
}

class _State extends State<AdminScreen> {
  late Future<dynamic> _summary;
  late Future<List<Order>> _orders;
  late Future<List<Shop>> _shops;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _summary = Api.adminSummary();
    _orders = Api.orders();
    _shops = Api.shops();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('لوحة الإدارة')),
      body: RefreshIndicator(
        onRefresh: () async => setState(_reload),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 34),
          children: [
            _stats(),
            const SizedBox(height: 28),
            const SectionTitle(
              title: 'أحدث طلبات التوصيل',
              subtitle: 'طلبات الصيدليات والمطاعم والسوبر ماركت وعمولتها',
            ),
            _orderList(),
            const SizedBox(height: 28),
            const SectionTitle(
              title: 'كل المحلات والخدمات',
              subtitle: 'التوصيل للصيدليات والمطاعم والسوبر ماركت، والباقي دليل مكالمة وواتساب',
            ),
            _shopList(),
          ],
        ),
      ),
    );
  }

  Widget _stats() {
    return FutureBuilder<dynamic>(
      future: _summary,
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final d = snap.data;
        return GridView.count(
          crossAxisCount: MediaQuery.sizeOf(context).width < 320 ? 1 : 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 13,
          crossAxisSpacing: 13,
          childAspectRatio: MediaQuery.sizeOf(context).width < 360 ? 0.92 : 1.05,
          children: [
            _stat(Icons.receipt_long_outlined, 'طلبات التوصيل',
                '${d['orders']}'),
            _stat(Icons.storefront_outlined, 'المحلات والخدمات',
                '${d['shops']}'),
            _stat(Icons.payments_outlined, 'إجمالي المبيعات',
                money((d['sales'] as num).toDouble())),
            _stat(Icons.account_balance_wallet_outlined, 'العمولة',
                money((d['commission'] as num).toDouble()),
                highlight: true),
          ],
        );
      },
    );
  }

  Widget _stat(IconData icon, String title, String value,
      {bool highlight = false}) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: highlight ? kGreenDeep : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: highlight ? kGreenDeep : kLine),
        boxShadow: kShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon,
              size: 23, color: highlight ? kGoldSoft : kGreen),
          const SizedBox(height: 12),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: highlight ? Colors.white : kInk,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                color: highlight ? Colors.white70 : kMuted, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _shopList() {
    return FutureBuilder<List<Shop>>(
      future: _shops,
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        return Column(
          children: [
            for (final shop in snap.data!) ...[
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: kLine),
                ),
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      ShopThumb(imageUrl: shop.imageUrl, size: 62, radius: 16),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(shop.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800)),
                            const SizedBox(height: 3),
                            Text(
                                '${shop.area} • ${shop.phone}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: kMuted, fontSize: 12.5)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                          child: ServiceTypePill(delivery: shop.delivery)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 11),
            ],
          ],
        );
      },
    );
  }

  Widget _orderList() {
    return FutureBuilder<List<Order>>(
      future: _orders,
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snap.data!.isEmpty) {
          return const EmptyState(
            icon: Icons.receipt_long_outlined,
            title: 'لا توجد طلبات بعد',
            subtitle: 'سيظهر هنا أول طلب توصيل',
          );
        }
        return Column(
          children: [
            for (final o in snap.data!) ...[
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: kLine),
                  boxShadow: kShadow,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: kGreenSoft,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            Icons.delivery_dining_outlined,
                            color: kGreenDark,
                          ),
                        ),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                o.shopName.isEmpty
                                    ? 'محل رقم ${o.shopId}'
                                    : o.shopName,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'طلب توصيل رقم ${o.id}',
                                style: const TextStyle(
                                    color: kMuted, fontSize: 12.5),
                              ),
                            ],
                          ),
                        ),
                        Flexible(
                            child: StatusPill(
                                status: o.status, delivery: o.delivery)),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(o.summary, style: const TextStyle(height: 1.6)),
                    if (o.note.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(o.note,
                          style:
                              const TextStyle(color: kMuted, height: 1.55)),
                    ],
                    const SizedBox(height: 13),
                    const Divider(),
                    const SizedBox(height: 11),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${o.customerName} • ${o.customerPhone}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: kMuted, fontSize: 13),
                          ),
                        ),
                        if (o.total != null)
                          Flexible(
                            child: Text(money(o.total!),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.end,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text('العمولة: ${money(o.commission)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: kGreen,
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 13),
            ],
          ],
        );
      },
    );
  }
}
