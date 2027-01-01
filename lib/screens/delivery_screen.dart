import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../api_service.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

// تطبيق التوصيل: الطلب المقبول يظهر هنا، والدليفري يبعت مكانه كل 10 ثواني.
class DeliveryScreen extends StatefulWidget {
  const DeliveryScreen({super.key});
  @override
  State<DeliveryScreen> createState() => _State();
}

class _State extends State<DeliveryScreen> {
  Timer? timer;
  int? activeOrder;
  late Future<List<Order>> _orders;

  @override
  void initState() {
    super.initState();
    _orders = Api.orders();
  }

  Future<void> _start(Order o) async {
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    await Api.setOrderStatus(o.id, 'out_for_delivery');
    setState(() => activeOrder = o.id);
    timer?.cancel();
    timer = Timer.periodic(const Duration(seconds: 10), (_) async {
      try {
        final pos = await Geolocator.getCurrentPosition();
        await Api.sendLocation(o.id, pos.latitude, pos.longitude);
      } catch (_) {}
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('التوصيل')),
      body: RefreshIndicator(
        onRefresh: () async => setState(() => _orders = Api.orders()),
        child: FutureBuilder<List<Order>>(
          future: _orders,
          builder: (context, snap) {
            if (snap.hasError) {
              return ListView(children: const [
                Padding(
                  padding: EdgeInsets.only(top: 80),
                  child: EmptyState(emoji: '📡', title: 'مش قادر أوصل للسيرفر'),
                ),
              ]);
            }
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final list = snap.data!
                .where((o) => ['accepted', 'preparing', 'out_for_delivery']
                    .contains(o.status))
                .toList();
            if (list.isEmpty) {
              return ListView(children: const [
                Padding(
                  padding: EdgeInsets.only(top: 80),
                  child: EmptyState(
                    emoji: '🛵',
                    title: 'مفيش طلبات توصيل دلوقتي',
                    subtitle: 'الطلب المقبول من المحل هيظهر هنا',
                  ),
                ),
              ]);
            }
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
              itemCount: list.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, i) => _card(list[i]),
            );
          },
        ),
      ),
    );
  }

  Widget _card(Order o) {
    final active = activeOrder == o.id;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('طلب #${o.id}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 16)),
                ),
                StatusPill(status: o.status),
              ],
            ),
            const SizedBox(height: 12),
            Text(o.summary, style: const TextStyle(fontSize: 16)),
            if (o.note.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('📝 ${o.note}', style: const TextStyle(color: kMuted)),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                const Icon(Icons.person_rounded, size: 19, color: kGreen),
                const SizedBox(width: 8),
                Text('${o.customerName} • ${o.customerPhone}',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ],
            ),
            if (o.address.isNotEmpty) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(Icons.location_on_rounded,
                      size: 19, color: kGreen),
                  const SizedBox(width: 8),
                  Expanded(child: Text(o.address)),
                ],
              ),
            ],
            if (o.total != null) ...[
              const SizedBox(height: 10),
              Text('يتحصل من العميل: ${money(o.total!)}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, color: kGreen)),
            ],
            const SizedBox(height: 16),
            if (!active)
              FilledButton.icon(
                onPressed: () => _start(o),
                icon: const Text('🛵', style: TextStyle(fontSize: 20)),
                label: const Text('خرجت للتوصيل'),
              )
            else
              FilledButton.icon(
                onPressed: () => _delivered(o),
                icon: const Icon(Icons.check_circle_rounded),
                label: const Text('وصلت وسلّمت'),
              ),
          ],
        ),
      ),
    );
  }
}
