import 'dart:async';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import '../api_service.dart';
import '../models.dart';
import '../order_map.dart';
import '../theme.dart';
import '../widgets.dart';

// متابعة طلب التوصيل فقط (صيدليات/مطاعم/سوبر ماركت): خطوات وخريطة واتصال.
// أماكن الدليل لا تصل هنا أبدًا.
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

  bool get _delivery => true;
  List<(String, String, IconData)> get _steps => _deliverySteps;

  @override
  void initState() {
    super.initState();
    _load();
    // تحديث الحالة من الباك إند كل 5 ثواني عشان تغيير صاحب المحل يظهر فورًا.
    timer = Timer.periodic(const Duration(seconds: 5), (_) => _load());
  }

  @override
  void dispose() {
    timer?.cancel();
    _comment.dispose();
    super.dispose();
  }

  bool _loading = false;
  Future<void> _load() async {
    if (_loading) return;
    _loading = true;
    try {
      final fresh = await Api.order(widget.orderId);
      if (!mounted) return;
      if (fresh != null) {
        setState(() => order = fresh);
      }
      {
        final loc = await Api.orderLocation(widget.orderId);
        if (!mounted) return;
        if (loc != null) {
          setState(() {
            point = LatLng(
                (loc['lat'] as num).toDouble(), (loc['lng'] as num).toDouble());
          });
        }
      }
    } catch (_) {
    } finally {
      _loading = false;
    }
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
      appBar: AppBar(
        title: Text('متابعة الطلب رقم ${widget.orderId}',
            maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      body: Column(
        children: [
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              color: kGreen,
              child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
              children: [
                // الخريطة فوق خالص زي ما العميل طلب.
                if (order != null && status != 'rejected') ...[
                  _animatedIn(
                    Stack(
                      children: [
                        OrderMap(order: order!, driverPoint: point, height: 220),
                        Positioned(
                          top: 12,
                          right: 12,
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 450),
                            transitionBuilder: (child, anim) => FadeTransition(
                              opacity: anim,
                              child: SlideTransition(
                                position: Tween<Offset>(
                                  begin: const Offset(0, -0.4),
                                  end: Offset.zero,
                                ).animate(anim),
                                child: child,
                              ),
                            ),
                            child: StatusPill(
                              key: ValueKey(status),
                              status: status,
                              delivery: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                ],
                if (status == 'rejected')
                  EmptyState(
                    icon: Icons.cancel_outlined,
                    title: rejectReasonLabels[order?.rejectReason] ??
                        'المحل رفض الطلب',
                    subtitle: 'أُغلق الطلب، جرّب محلًا آخر من نفس القسم',
                  )
                else ...[
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 550),
                    switchInCurve: Curves.easeOutBack,
                    switchOutCurve: Curves.easeIn,
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.08),
                          end: Offset.zero,
                        ).animate(anim),
                        child: ScaleTransition(
                          scale: Tween<double>(begin: 0.97, end: 1).animate(anim),
                          child: child,
                        ),
                      ),
                    ),
                    child: KeyedSubtree(
                      key: ValueKey('hero-$status'),
                      child: _stateHero(status, shopName),
                    ),
                  ),
                  const SizedBox(height: 18),
                  _timeline(),
                ],
                if (canCall && shopPhone.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  CallButton(label: 'الاتصال بـ$shopName', phone: shopPhone),
                  const SizedBox(height: 10),
                  Text(
                    'طلبك مسجل، اتصل بالمحل لتأكيد التفاصيل، وسيقبل الطلب بالسعر أو يخبرك إن كان غير متوفر.',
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
          ),
        ],
      ),
    );
  }

  // دخول ناعم للخريطة أول ما الشاشة تفتح.
  Widget _animatedIn(Widget child) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeOutCubic,
      builder: (context, value, inner) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 22 * (1 - value)),
          child: inner,
        ),
      ),
      child: child,
    );
  }


  // واجهة الحالة زي المرجع: قبول / تجهيز / في الطريق / تم التسليم والتقييم.
  Widget _stateHero(String status, String shopName) {
    if (status == 'delivered') {
      return _deliveredHero(shopName);
    }
    if (status == 'accepted') {
      return Container(
        padding: const EdgeInsets.fromLTRB(18, 22, 18, 20),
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
            const Text('تم استلام طلبك!',
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 25, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(
              'تم قبول طلبك من $shopName بنجاح',
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: kMuted, height: 1.6),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: _infoBox('رقم الطلب',
                      '#AS-${widget.orderId}'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _infoBox(
                    'الوقت المتوقع',
                    '${widget.shop?.etaMinutes ?? 30} دقيقة تقريبًا',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _heroImage(
              widget.shop?.imageUrl ??
                  'https://images.unsplash.com/photo-1441986300917-64674bd600d8?auto=format&fit=crop&w=900&q=70',
              Icons.storefront_outlined,
            ),
          ],
        ),
      );
    }
    if (status == 'preparing' || status == 'out_for_delivery') {
      final onWay = status == 'out_for_delivery';
      return Container(
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: kLine),
          boxShadow: kShadow,
        ),
        child: Column(
          children: [
            _heroImage(
              onWay
                  ? 'https://images.unsplash.com/photo-1526367790999-0150786686a2?auto=format&fit=crop&w=900&q=70'
                  : 'https://images.unsplash.com/photo-1577219491135-ce391730fb2c?auto=format&fit=crop&w=900&q=70',
              onWay
                  ? Icons.delivery_dining_rounded
                  : Icons.soup_kitchen_outlined,
            ),
            const SizedBox(height: 18),
            Text(
              onWay ? 'طلبك في الطريق إليك' : 'المحل يجهز طلبك الآن',
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style:
                  const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              onWay
                  ? 'تابع موقع التوصيل على الخريطة فوق'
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
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontWeight: FontWeight.w800)),
                          SizedBox(height: 3),
                          Text('في الطريق إلى عنوانك في أشمون',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: kMuted, fontSize: 13)),
                        ],
                      ),
                    ),
                    Flexible(
                        child: Pill(
                            text: '5 دقائق',
                            icon: Icons.schedule_rounded)),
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
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
      decoration: BoxDecoration(
        color: kGreenDeep,
        borderRadius: BorderRadius.circular(28),
        boxShadow: kShadow,
      ),
      child: Column(
        children: [
          const AppLogo(size: 72),
          const SizedBox(height: 16),
          const Text('طلبك وصل للمحل',
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(
            'في انتظار قبول $shopName، اتصل بيه لتأكيد التفاصيل',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, height: 1.6),
          ),
        ],
      ),
    );
  }


  // صورة حالة الطلب زي المرجع، مع بديل أيقونة لو الصورة ما حملتش.
  Widget _heroImage(String url, IconData fallback) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Image.network(
        url,
        height: 150,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Container(
          height: 150,
          color: kMintSoft,
          child: Icon(fallback, size: 56, color: kGreen),
        ),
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
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: kMuted, fontSize: 12.5)),
          const SizedBox(height: 5),
          Text(value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        ],
      ),
    );
  }

  Widget _deliveredHero(String shopName) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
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
          const Text('تم التوصيل بنجاح!',
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style:
                  TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text('بالهنا والشفا، نتمنى تعجبك تجربتك مع $shopName',
              textAlign: TextAlign.center,
              style: const TextStyle(color: kMuted, height: 1.6)),
          const SizedBox(height: 20),
          _heroImage(
            widget.shop?.imageUrl ??
                'https://images.unsplash.com/photo-1504674900247-0877df9cc836?auto=format&fit=crop&w=900&q=70',
            Icons.restaurant_outlined,
          ),
          const SizedBox(height: 22),
          const Divider(),
          const SizedBox(height: 18),
          const Text('قيّم تجربتك',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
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
            keyboardType: TextInputType.multiline,
            textInputAction: TextInputAction.newline,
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
            child: Text(_rated ? 'تم إرسال التقييم، شكرًا ليك' : 'إرسال التقييم',
                maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );
  }

  Widget _timeline() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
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
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 500),
                    curve: Curves.easeOutBack,
                    width: i == _stepIndex ? 44 : 38,
                    height: i == _stepIndex ? 44 : 38,
                    decoration: BoxDecoration(
                      color: i <= _stepIndex ? kGreen : kGreenSoft,
                      shape: BoxShape.circle,
                      boxShadow: i == _stepIndex
                          ? [
                              BoxShadow(
                                color: kGreen.withValues(alpha: 0.35),
                                blurRadius: 14,
                                spreadRadius: 2,
                              )
                            ]
                          : null,
                    ),
                    child: Icon(
                      _steps[i].$3,
                      color: i <= _stepIndex ? Colors.white : kMuted,
                      size: i == _stepIndex ? 22 : 19,
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    _steps[i].$2,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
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
              AnimatedContainer(
                duration: const Duration(milliseconds: 500),
                width: 6,
                height: 3,
                margin: const EdgeInsets.only(top: 18),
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
      padding: const EdgeInsets.all(16),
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
                child: const Text('ملخص الطلب',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 16.5)),
              ),
              Flexible(
                  child: StatusPill(status: o.status, delivery: o.delivery)),
            ],
          ),
          const SizedBox(height: 14),
          Text(o.summary, style: const TextStyle(height: 1.6)),
          if (o.note.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(o.note,
                style: const TextStyle(color: kMuted, height: 1.6)),
          ],
          if (o.delivery && o.displayAddress.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.location_on_outlined,
                    size: 18, color: kGreen),
                const SizedBox(width: 7),
                Expanded(child: Text(o.displayAddress)),
              ],
            ),
          ],
          if (o.total != null) ...[
            const SizedBox(height: 14),
            const Divider(),
            const SizedBox(height: 12),
            Row(
              children: [
                const Expanded(
                  child: Text('الإجمالي عند الاستلام',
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
        ],
      ),
    );
  }
}
