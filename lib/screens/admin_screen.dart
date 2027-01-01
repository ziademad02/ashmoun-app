import 'package:flutter/material.dart';
import '../api_service.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

// داشبورد زياد: كل الطلبات والنسبة.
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
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
          children: [
            _stats(),
            const SizedBox(height: 26),
            const SectionTitle(
                title: 'آخر الطلبات', subtitle: 'كل طلب ونسبتك منه'),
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
        if (snap.hasError) {
          return const EmptyState(emoji: '📡', title: 'مش قادر أوصل للسيرفر');
        }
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
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.45,
          children: [
            _stat('🧾', 'كل الطلبات', '${d['orders']}'),
            _stat('🏪', 'المحلات', '${d['shops']}'),
            _stat('💰', 'إجمالي المبيعات',
                money((d['sales'] as num).toDouble())),
            _stat('⭐', 'نسبتي', money((d['commission'] as num).toDouble()),
                highlight: true),
          ],
        );
      },
    );
  }

  Widget _stat(String emoji, String title, String value,
      {bool highlight = false}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: highlight ? kGreen : Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: highlight ? kGreen : kLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 24)),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.w800,
              color: highlight ? Colors.white : kInk,
            ),
          ),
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
        if (!snap.hasData) return const SizedBox.shrink();
        if (snap.data!.isEmpty) {
          return const EmptyState(
              emoji: '🧾', title: 'لسه مفيش طلبات', subtitle: 'أول طلب هيظهر هنا');
        }
        return FutureBuilder<List<Shop>>(
          future: _shops,
          builder: (context, shopSnap) {
            final names = {
              for (final s in shopSnap.data ?? <Shop>[]) s.id: s.name
            };
            return Column(
              children: [
                for (final o in snap.data!) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '#${o.id} • ${names[o.shopId] ?? 'محل ${o.shopId}'}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800),
                                ),
                              ),
                              StatusPill(status: o.status),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(o.summary),
                          if (o.note.isNotEmpty)
                            Text('📝 ${o.note}',
                                style: const TextStyle(color: kMuted)),
                          const SizedBox(height: 8),
                          Text(
                            '${o.customerName} • ${o.customerPhone}'
                            '${o.total == null ? '' : ' • الإجمالي ${money(o.total!)}'}'
                            ' • نسبتك ${money(o.commission)}',
                            style: const TextStyle(color: kMuted, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  ),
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
