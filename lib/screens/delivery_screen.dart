import 'dart:async';
import 'package:flutter/material.dart';
import '../location_service.dart';
import '../api_service.dart';
import '../models.dart';
import '../order_map.dart';
import '../theme.dart';
import '../widgets.dart';

// قسم التوصيل: طلبات الصيدليات والمطاعم والسوبر ماركت المقبولة فقط.
// الدليفري يشارك موقعه كل 10 ثوانٍ أثناء التوصيل.
class DeliveryScreen extends StatefulWidget {
  const DeliveryScreen({super.key});
  @override
  State<DeliveryScreen> createState() => _State();
}

class _State extends State<DeliveryScreen> {
  Timer? timer;
  Timer? refreshTimer;
  int? activeOrder;
  late Future<List<Order>> _orders;

  @override
  void initState() {
    super.initState();
    _orders = Api.orders();
    refreshTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (mounted) {
        setState(() {
          _orders = Api.orders();
        });
      }
    });
  }

  Future<void> _start(Order o) async {
    final first = await LocationService.currentPosition();
    if (!first.ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(first.error ??
              'صلاحية الموقع مرفوضة، العميل مش هيشوف مكانك على الخريطة')));
    } else if (first.ok) {
      await Api.sendLocation(o.id, first.point!.latitude, first.point!.longitude);
    }
    await Api.setOrderStatus(o.id, 'out_for_delivery');
    if (!mounted) return;
    setState(() {
      activeOrder = o.id;
      _orders = Api.orders();
    });
    timer?.cancel();
    timer = Timer.periodic(const Duration(seconds: 10), (_) async {
      final result = await LocationService.currentPosition();
      if (result.ok) {
        await Api.sendLocation(
            o.id, result.point!.latitude, result.point!.longitude);
      }
    });
  }

  Future<void> _delivered(Order o) async {
    timer?.cancel();
    await Api.setOrderStatus(o.id, 'delivered');
    if (mounted) {
      setState(() {
        activeOrder = null;
        _orders = Api.orders();
      });
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    refreshTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('التوصيل')),
      body: RefreshIndicator(
        onRefresh: () async {
          setState(() {
            _orders = Api.orders();
          });
        },
        child: FutureBuilder<List<Order>>(
          future: _orders,
          builder: (context, snap) {
            if (!snap.hasData) {
              return const SkeletonList(message: 'بنجيب طلبات التوصيل...');
            }
            final list = snap.data!
                .where((o) =>
                    o.delivery &&
                    ['accepted', 'preparing', 'out_for_delivery']
                        .contains(o.status))
                .toList();
            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 34),
              itemCount: list.isEmpty ? 2 : list.length + 1,
              itemBuilder: (_, i) {
                if (i == 0) {
                  return const SectionTitle(
                    title: 'طلبات جاهزة للتوصيل',
                    subtitle: 'طلبات محلات التوصيل المقبولة فقط',
                  );
                }
                if (list.isEmpty) {
                  return const EmptyState(
                    icon: Icons.delivery_dining_outlined,
                    title: 'لا توجد طلبات توصيل حاليًا',
                    subtitle: 'سيظهر هنا أي طلب توصيل يقبله المحل',
                  );
                }
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: RepaintBoundary(child: _card(list[i - 1])),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _card(Order o) {
    final active = activeOrder == o.id || o.status == 'out_for_delivery';
    return Container(
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: kLine),
        boxShadow: kShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(o.shopName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 3),
                    Text('طلب رقم ${o.id}',
                        style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              Flexible(child: StatusPill(status: o.status, delivery: true)),
            ],
          ),
          const SizedBox(height: 15),
          OrderItemsList(order: o, compact: true),
          if (o.note.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(o.note,
                style: const TextStyle(color: kMuted, height: 1.6)),
          ],
          const SizedBox(height: 16),
          _row(Icons.person_outlined, '${o.customerName} • ${o.customerPhone}'),
          if (o.displayAddress.isNotEmpty) ...[
            const SizedBox(height: 8),
            _row(Icons.location_on_outlined, o.displayAddress),
          ],
          if (o.total != null) ...[
            const SizedBox(height: 13),
            Row(
              children: [
                const Expanded(
                  child: Text('يُحصّل من العميل',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: kMuted)),
                ),
                Flexible(
                  child: Text(money(o.total!),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: kGreen,
                          fontSize: 18)),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          OrderMap(order: o, height: 190),
          const SizedBox(height: 18),
          if (!active)
            FilledButton.icon(
              onPressed: () => _start(o),
              icon: const Icon(Icons.delivery_dining_outlined),
              label: const Text('بدء التوصيل ومشاركة الموقع', maxLines: 1, overflow: TextOverflow.ellipsis),
            )
          else
            FilledButton.icon(
              onPressed: () => _delivered(o),
              icon: const Icon(Icons.check_circle_outlined),
              label: const Text('تم التسليم', maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
        ],
      ),
    );
  }

  Widget _row(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 19, color: kGreen),
        const SizedBox(width: 8),
        Expanded(
            child: Text(text,
                style: const TextStyle(fontWeight: FontWeight.w600))),
      ],
    );
  }
}
