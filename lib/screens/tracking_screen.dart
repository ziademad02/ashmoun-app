import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../api_service.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

// متابعة الطلب أو الحجز:
// - توصيل: خطوات + خريطة OpenStreetMap + زر اتصال بالمحل.
// - حجز: خطوات تأكيد + زر اتصال. مفيش خريطة ولا كلام توصيل.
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
  int _stars = 5;
  bool _rated = false;
  final _comment = TextEditingController();

  static const _deliverySteps = [
    ('pending', 'وصل للمحل', Icons.receipt_long_outlined),
    ('accepted', 'تم القبول', Icons.storefront_outlined),
    ('preparing', 'جاري التجهيز', Icons.inventory_2_outlined),
    ('out_for_delivery', 'خرج للتوصيل', Icons.delivery_dining_outlined),
    ('delivered', 'تم التسليم', Icons.check_circle_outlined),
  ];
  static const _bookingSteps = [
    ('pending', 'وصل الطلب', Icons.receipt_long_outlined),
    ('accepted', 'تم التأكيد', Icons.event_available_outlined),
    ('completed', 'اكتمل', Icons.check_circle_outlined),
  ];

  bool get _delivery => order?.delivery ?? widget.shop?.delivery ?? true;
  List<(String, String, IconData)> get _steps =>
      _delivery ? _deliverySteps : _bookingSteps;

  @override
  void initState() {
    super.initState();
    _load();
    timer = Timer.periodic(const Duration(seconds: 10), (_) => _load());
  }

  @override
  void dispose() {
    timer?.cancel();
    _comment.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final orders = await Api.orders();
      final found = orders.where((e) => e.id == widget.orderId);
      if (!mounted) return;
      setState(() {
        if (found.isNotEmpty) order = found.first;
      });
      // الموقع للتوصيل فقط.
      if (_delivery) {
        final loc = await Api.orderLocation(widget.orderId);
        if (!mounted) return;
        if (loc != null) {
          setState(() {
            point = LatLng(
                (loc['lat'] as num).toDouble(), (loc['lng'] as num).toDouble());
          });
          _map.move(point!, 15);
        }
      }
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
    final canCall = status != 'rejected' &&
        status != 'delivered' &&
        status != 'completed';
    return Scaffold(
      appBar: AppBar(
        title: Text(_delivery
            ? 'متابعة الطلب رقم ${widget.orderId}'
            : 'حالة الحجز رقم ${widget.orderId}'),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
              children: [
                ValueListenableBuilder<bool>(
                  valueListenable: Api.demoMode,
                  builder: (_, demo, __) =>
                      demo ? const OfflineBanner() : const SizedBox.shrink(),
                ),
                if (status == 'rejected')
                  EmptyState(
                    icon: Icons.cancel_outlined,
                    title: rejectReasonLabels[order?.rejectReason] ??
                        (_delivery ? 'المحل رفض الطلب' : 'لم يتم تأكيد الحجز'),
                    subtitle: _delivery
                        ? 'أُغلق الطلب، جرّب محلًا آخر من نفس القسم'
                        : 'أُغلق الحجز، جرّب مقدم خدمة آخر من نفس القسم',
                  )
                else ...[
                  _stateHero(status, shopName),
                  const SizedBox(height: 18),
                  _timeline(),
                ],
                if (canCall && shopPhone.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  CallButton(label: 'الاتصال بـ$shopName', phone: shopPhone),
                  const SizedBox(height: 10),
                  Text(
                    _delivery
                        ? 'طلبك مسجل، اتصل بالمحل لتأكيد التفاصيل، وسيقبل الطلب بالسعر أو يخبرك إن كان غير متوفر.'
                        : 'حجزك مسجل، اتصل بمقدم الخدمة لتأكيد الميعاد والتفاصيل.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: kMuted, fontSize: 13.5, height: 1.6),
                  ),
                ],
                if (order != null) ...[
                  const SizedBox(height: 18),
                  _summary(order!),
                ],
              ],
            ),
          ),
          if (_delivery && status == 'out_for_delivery')
            SizedBox(
              height: 320,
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
                          width: 54,
                          height: 54,
                          child: Container(
                            decoration: BoxDecoration(
                              color: kGreen,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 3),
                              boxShadow: kShadow,
                            ),
                            child: const Icon(
                                Icons.delivery_dining_outlined,
                                color: Colors.white,
                                size: 27),
                          ),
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


  // واجهة الحالة زي المرجع: قبول / تجهيز / في الطريق / تم التسليم والتقييم.
  Widget _stateHero(String status, String shopName) {
    if (status == 'delivered' || status == 'completed') {
      return _deliveredHero(shopName);
    }
    if (status == 'accepted') {
      return Container(
        padding: const EdgeInsets.fromLTRB(24, 30, 24, 26),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: kLine),
          boxShadow: kShadow,
        ),
        child: Column(
          children: [
            Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 150,
                  height: 150,
                  decoration: const BoxDecoration(
                      color: kMintSoft, shape: BoxShape.circle),
                ),
                Container(
                  width: 112,
                  height: 112,
                  decoration: const BoxDecoration(
                      color: kMint, shape: BoxShape.circle),
                ),
                Container(
                  width: 78,
                  height: 78,
                  decoration: const BoxDecoration(
                      color: kEmerald, shape: BoxShape.circle),
                  child: const Icon(Icons.check_rounded,
                      color: Colors.white, size: 46),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Text(_delivery ? 'تم استلام طلبك!' : 'تم تأكيد حجزك!',
                style: const TextStyle(
                    fontSize: 26, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(
              _delivery
                  ? 'تم قبول طلبك من $shopName بنجاح'
                  : 'تم تأكيد حجزك عند $shopName بنجاح',
              textAlign: TextAlign.center,
              style: const TextStyle(color: kMuted, height: 1.6),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: _infoBox('رقم ${_delivery ? 'الطلب' : 'الحجز'}',
                      '#AS-${widget.orderId}'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _infoBox(
                    _delivery ? 'الوقت المتوقع' : 'الميعاد',
                    _delivery
                        ? '${widget.shop?.etaMinutes ?? 30} دقيقة تقريبًا'
                        : (order?.preferredTime.isNotEmpty ?? false)
                            ? order!.preferredTime
                            : 'يُؤكد بالمكالمة',
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }
    if (status == 'preparing' || status == 'out_for_delivery') {
      final onWay = status == 'out_for_delivery';
      return Container(
        padding: const EdgeInsets.fromLTRB(24, 26, 24, 24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: kLine),
          boxShadow: kShadow,
        ),
        child: Column(
          children: [
            Container(
              width: 104,
              height: 104,
              decoration: const BoxDecoration(
                  color: kMintSoft, shape: BoxShape.circle),
              child: Icon(
                onWay
                    ? Icons.delivery_dining_rounded
                    : Icons.soup_kitchen_outlined,
                size: 54,
                color: kGreen,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              onWay ? 'طلبك في الطريق إليك' : 'المحل يجهز طلبك الآن',
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              onWay
                  ? 'تابع موقع التوصيل على الخريطة تحت'
                  : 'طلبك في التجهيز وسيخرج للتوصيل قريبًا',
              textAlign: TextAlign.center,
              style: const TextStyle(color: kMuted, height: 1.6),
            ),
            if (onWay) ...[
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: kMintSoft,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: kMint),
                ),
                child: const Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: kGreen,
                      child: Icon(Icons.person_rounded,
                          color: Colors.white, size: 27),
                    ),
                    SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('سائق التوصيل',
                              style: TextStyle(fontWeight: FontWeight.w800)),
                          SizedBox(height: 3),
                          Text('في الطريق إلى عنوانك في أشمون',
                              style: TextStyle(color: kMuted, fontSize: 13)),
                        ],
                      ),
                    ),
                    Pill(text: '5 دقائق', icon: Icons.schedule_rounded),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
    }
    // pending
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
      decoration: BoxDecoration(
        color: kGreenDeep,
        borderRadius: BorderRadius.circular(28),
        boxShadow: kShadow,
      ),
      child: Column(
        children: [
          const AppLogo(size: 72),
          const SizedBox(height: 16),
          Text(_delivery ? 'طلبك وصل للمحل' : 'طلب الحجز وصل',
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(
            _delivery
                ? 'في انتظار قبول $shopName، اتصل بيه لتأكيد التفاصيل'
                : 'في انتظار تأكيد $shopName، اتصل بيه لتأكيد الميعاد',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, height: 1.6),
          ),
        ],
      ),
    );
  }

  Widget _infoBox(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      decoration: BoxDecoration(
        color: kCream,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kLine),
      ),
      child: Column(
        children: [
          Text(label, style: const TextStyle(color: kMuted, fontSize: 12.5)),
          const SizedBox(height: 5),
          Text(value,
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        ],
      ),
    );
  }

  Widget _deliveredHero(String shopName) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: kLine),
        boxShadow: kShadow,
      ),
      child: Column(
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: const BoxDecoration(
                color: kEmerald, shape: BoxShape.circle),
            child: const Icon(Icons.check_rounded,
                color: Colors.white, size: 48),
          ),
          const SizedBox(height: 18),
          Text(_delivery ? 'تم التوصيل بنجاح!' : 'اكتمل الحجز بنجاح!',
              style:
                  const TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text('بالهنا والشفا، نتمنى تعجبك تجربتك مع $shopName',
              textAlign: TextAlign.center,
              style: const TextStyle(color: kMuted, height: 1.6)),
          const SizedBox(height: 22),
          const Divider(),
          const SizedBox(height: 18),
          const Text('قيّم تجربتك',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  onPressed:
                      _rated ? null : () => setState(() => _stars = i),
                  icon: Icon(
                    i <= _stars
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    size: 38,
                    color: kGold,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: const [
              Pill(text: 'طعم رائع'),
              Pill(text: 'توصيل سريع'),
              Pill(text: 'تعامل محترم'),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _comment,
            enabled: !_rated,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.right,
            maxLines: 2,
            decoration: const InputDecoration(
              hintText: 'اكتب تعليقك عن التجربة (اختياري)',
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _rated
                ? null
                : () async {
                    final shopId = order?.shopId ?? widget.shop?.id;
                    if (shopId != null) {
                      await Api.addReview(
                        shopId,
                        order?.customerName ?? 'عميل أشمون',
                        _stars,
                        _comment.text.trim(),
                      );
                    }
                    if (mounted) setState(() => _rated = true);
                  },
            child: Text(_rated ? 'تم إرسال التقييم، شكرًا ليك' : 'إرسال التقييم'),
          ),
        ],
      ),
    );
  }

  Widget _timeline() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: kLine),
        boxShadow: kShadow,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < _steps.length; i++) ...[
            Expanded(
              child: Column(
                children: [
                  Container(
                    width: 48,
                    height: 48,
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
                  const SizedBox(height: 9),
                  Text(
                    _steps[i].$2,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.35,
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
                width: 16,
                height: 3,
                margin: const EdgeInsets.only(top: 23),
                decoration: BoxDecoration(
                  color: i < _stepIndex ? kGreen : kLine,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _summary(Order o) {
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
                child: Text(_delivery ? 'ملخص الطلب' : 'ملخص الحجز',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 16.5)),
              ),
              StatusPill(status: o.status, delivery: o.delivery),
            ],
          ),
          const SizedBox(height: 14),
          Text(o.summary, style: const TextStyle(height: 1.6)),
          if (o.note.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(o.note,
                style: const TextStyle(color: kMuted, height: 1.6)),
          ],
          if (!o.delivery && o.preferredTime.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.schedule_outlined, size: 18, color: kGreen),
                const SizedBox(width: 7),
                Text('الميعاد المطلوب: ${o.preferredTime}',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ],
            ),
          ],
          if (o.delivery && o.address.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.location_on_outlined,
                    size: 18, color: kGreen),
                const SizedBox(width: 7),
                Expanded(child: Text(o.address)),
              ],
            ),
          ],
          if (o.total != null) ...[
            const SizedBox(height: 14),
            const Divider(),
            const SizedBox(height: 12),
            Row(
              children: [
                Text(o.delivery ? 'الإجمالي عند الاستلام' : 'الإجمالي',
                    style: const TextStyle(color: kMuted)),
                const Spacer(),
                Text(money(o.total!),
                    style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: kGreen,
                        fontSize: 18)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
