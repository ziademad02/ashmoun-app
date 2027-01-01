import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../api_service.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

// متابعة الطلب: الطلب اتسجل عندنا الأول، وبعدين زرار كبير «اتصل بالمحل»
// عشان العميل يكلم المحل ويقوله عايز إيه، والمحل يقبل بالسعر أو يقول مش متوفر.
// خطوات واضحة + خريطة OpenStreetMap المجانية.
class TrackingScreen extends StatefulWidget {
  final int orderId;
  final Shop? shop;
  const TrackingScreen({super.key, required this.orderId, this.shop});
  @override
  State<TrackingScreen> createState() => _State();
}

class _State extends State<TrackingScreen> {
  Timer? timer;
  LatLng? point;
  Order? order;
  final _map = MapController();

  static const _steps = [
    ('pending', 'وصل للمحل', Icons.receipt_long_rounded),
    ('accepted', 'المحل قبله', Icons.storefront_rounded),
    ('preparing', 'بيتحضر', Icons.soup_kitchen_rounded),
    ('out_for_delivery', 'خرج للتوصيل', Icons.delivery_dining_rounded),
    ('delivered', 'وصل', Icons.check_circle_rounded),
  ];

  @override
  void initState() {
    super.initState();
    _load();
    timer = Timer.periodic(const Duration(seconds: 10), (_) => _load());
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final orders = await Api.orders();
      final found = orders.where((e) => e.id == widget.orderId);
      final loc = await Api.orderLocation(widget.orderId);
      if (!mounted) return;
      setState(() {
        if (found.isNotEmpty) order = found.first;
        if (loc != null) {
          point = LatLng(
              (loc['lat'] as num).toDouble(), (loc['lng'] as num).toDouble());
        }
      });
      if (point != null) _map.move(point!, 15);
    } catch (_) {}
  }

  int get _stepIndex {
    final status = order?.status ?? 'pending';
    final i = _steps.indexWhere((s) => s.$1 == status);
    return i < 0 ? 0 : i;
  }

  @override
  Widget build(BuildContext context) {
    final status = order?.status ?? 'pending';
    final shopPhone = (order?.shopPhone.isNotEmpty ?? false)
        ? order!.shopPhone
        : (widget.shop?.phone ?? '');
    final shopName = (order?.shopName.isNotEmpty ?? false)
        ? order!.shopName
        : (widget.shop?.name ?? 'المحل');
    final canCall = status != 'rejected' && status != 'delivered';
    return Scaffold(
      appBar: AppBar(title: Text('متابعة الطلب #${widget.orderId}')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (status == 'rejected')
                  EmptyState(
                    emoji: '😔',
                    title: rejectReasonLabels[order?.rejectReason] ??
                        'المحل رفض الطلب',
                    subtitle: 'الطلب اتقفل، جرب محل تاني من نفس القسم',
                  )
                else
                  _timeline(),
                if (canCall && shopPhone.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  CallButton(label: 'اتصل بـ$shopName', phone: shopPhone),
                  const SizedBox(height: 8),
                  const Text(
                    'طلبك اتسجل، كلم المحل وقوله عايز إيه بالظبط، وهو هيقبل الطلب بالسعر أو يقولك مش متوفر.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: kMuted, fontSize: 13.5),
                  ),
                ],
                if (order != null) ...[
                  const SizedBox(height: 16),
                  _summary(order!),
                ],
                const SizedBox(height: 16),
              ],
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(28)),
              child: FlutterMap(
                mapController: _map,
                options: MapOptions(
                  initialCenter: point ?? const LatLng(30.30, 30.98),
                  initialZoom: 14,
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.ashmoun.app',
                  ),
                  if (point != null)
                    MarkerLayer(markers: [
                      Marker(
                        point: point!,
                        width: 52,
                        height: 52,
                        child: const Text('🛵',
                            style: TextStyle(fontSize: 40)),
                      ),
                    ]),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _timeline() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
        child: Row(
          children: [
            for (var i = 0; i < _steps.length; i++) ...[
              Expanded(
                child: Column(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: i <= _stepIndex ? kGreen : kGreenSoft,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        _steps[i].$3,
                        color: i <= _stepIndex ? Colors.white : kMuted,
                        size: 23,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _steps[i].$2,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight:
                            i == _stepIndex ? FontWeight.w800 : FontWeight.w500,
                        color: i <= _stepIndex ? kInk : kMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (i < _steps.length - 1)
                Container(
                  width: 14,
                  height: 3,
                  margin: const EdgeInsets.only(bottom: 30),
                  decoration: BoxDecoration(
                    color: i < _stepIndex ? kGreen : kLine,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _summary(Order o) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text('طلبك',
                      style:
                          TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                ),
                StatusPill(status: o.status),
              ],
            ),
            const SizedBox(height: 10),
            Text(o.summary),
            if (o.note.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('📝 ${o.note}', style: const TextStyle(color: kMuted)),
            ],
            if (o.total != null) ...[
              const SizedBox(height: 10),
              Text('الإجمالي عند الاستلام: ${money(o.total!)}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, color: kGreen)),
            ],
          ],
        ),
      ),
    );
  }
}
