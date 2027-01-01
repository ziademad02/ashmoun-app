import 'package:flutter/material.dart';
import '../api_service.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

// لوحة إدارة المنصة: طلبات التوصيل والحجوزات والمبيعات والعمولة.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});
  @override
  State<AdminScreen> createState() => _State();
}

class _State extends State<AdminScreen> {
  late Future<dynamic> _summary;
  late Future<List<Order>> _orders;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _summary = Api.adminSummary();
    _orders = Api.orders();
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
            ValueListenableBuilder<bool>(
              valueListenable: Api.demoMode,
              builder: (_, demo, __) =>
                  demo ? const OfflineBanner() : const SizedBox.shrink(),
            ),
            _stats(),
            const SizedBox(height: 28),
            const SectionTitle(
              title: 'أحدث الطلبات والحجوزات',
              subtitle: 'كل عملية وعمولتها، مع تمييز التوصيل عن الحجز',
            ),
            _orderList(),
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
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 13,
          crossAxisSpacing: 13,
          childAspectRatio: 1.38,
          children: [
            _stat(Icons.receipt_long_outlined, 'كل العمليات',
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
      padding: const EdgeInsets.all(18),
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
              size: 26, color: highlight ? kGoldSoft : kGreen),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: highlight ? Colors.white : kInk,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            title,
            style: TextStyle(
                color: highlight ? Colors.white70 : kMuted, fontSize: 13),
          ),
        ],
      ),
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
            title: 'لا توجد عمليات بعد',
            subtitle: 'سيظهر هنا أول طلب أو حجز',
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
                            color: o.delivery ? kGreenSoft : kGoldSoft,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            o.delivery
                                ? Icons.delivery_dining_outlined
                                : Icons.event_available_outlined,
                            color: o.delivery
                                ? kGreenDark
                                : const Color(0xFF7A5A12),
                          ),
                        ),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                o.shopName.isEmpty
                                    ? 'محل رقم ${o.shopId}'
                                    : o.shopName,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${o.delivery ? 'طلب توصيل' : 'حجز خدمة'} رقم ${o.id}',
                                style: const TextStyle(
                                    color: kMuted, fontSize: 12.5),
                              ),
                            ],
                          ),
                        ),
                        StatusPill(status: o.status, delivery: o.delivery),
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
                            style: const TextStyle(
                                color: kMuted, fontSize: 13),
                          ),
                        ),
                        if (o.total != null)
                          Text(money(o.total!),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text('العمولة: ${money(o.commission)}',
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
