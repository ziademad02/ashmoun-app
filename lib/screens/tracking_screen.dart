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
  bool _loadFailed = false;
  final _comment = TextEditingController();
  late final int? _accountId = Api.currentUser.value?.id;

  void _onAccountChanged() {
    if (!mounted || Api.currentUser.value?.id == _accountId) return;
    timer?.cancel();
    setState(() {
      order = null;
      point = null;
      _loadFailed = true;
    });
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  static const _deliverySteps = [
    ('pending', 'مستني دليفري', Icons.receipt_long_outlined),
    ('accepted', 'رايح المحل', Icons.delivery_dining_outlined),
    ('preparing', 'بيستلم', Icons.inventory_2_outlined),
    ('out_for_delivery', 'طالع ليك', Icons.route_outlined),
    ('delivered', 'تم التسليم', Icons.check_circle_outlined),
  ];

  bool get _delivery => true;
  List<(String, String, IconData)> get _steps => _deliverySteps;

  @override
  void initState() {
    super.initState();
    Api.currentUser.addListener(_onAccountChanged);
    _load();
    // تحديث الحالة من الباك إند كل 5 ثواني عشان تغيير صاحب المحل يظهر فورًا.
    timer = Timer.periodic(const Duration(seconds: 8), (_) => _load());
  }

  @override
  void dispose() {
    Api.currentUser.removeListener(_onAccountChanged);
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
      if (!mounted || Api.currentUser.value?.id != _accountId) return;
      if (fresh != null) {
        setState(() {
          order = fresh;
          _loadFailed = false;
        });
      } else if (order == null) {
        setState(() => _loadFailed = true);
      }
      if (fresh != null && ['accepted', 'preparing', 'out_for_delivery'].contains(fresh.status)) {
        final loc = await Api.orderLocation(widget.orderId);
        if (!mounted || Api.currentUser.value?.id != _accountId) return;
        final lat = loc?['lat'];
        final lng = loc?['lng'];
        setState(() {
          point = lat is num && lng is num
              ? LatLng(lat.toDouble(), lng.toDouble())
              : null;
        });
      } else if (fresh != null && point != null) {
        setState(() => point = null);
      }
    } catch (_) {
      if (mounted && order == null) setState(() => _loadFailed = true);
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
    final canCall = order != null && status != 'rejected' && status != 'delivered';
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
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 20),
              children: [
                // الخريطة الحقيقية فوق خالص، ومفيش صورة توصيل مكانها.
                if (order == null) ...[
                  Container(
                    height: MediaQuery.sizeOf(context).width < 360 ? 176 : 198,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: kLine),
                      boxShadow: kShadow,
                    ),
                    child: Center(
                      child: _loadFailed
                          ? Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.map_outlined,
                                    size: 42, color: kMuted),
                                const SizedBox(height: 8),
                                const Text('مش قادرين نجيب الطلب ده لحسابك',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(fontWeight: FontWeight.w800)),
                                TextButton(
                                  onPressed: _load,
                                  child: const Text('حاول تاني'),
                                ),
                              ],
                            )
                          : const AshmounLoader(
                              compact: true, message: 'بنجيب خريطة طلبك...'),
                    ),
                  ),
                  const SizedBox(height: 12),
                ] else if (status != 'rejected') ...[
                  _animatedIn(
                    Stack(
                      children: [
                        OrderMap(order: order!, driverPoint: point, height: MediaQuery.sizeOf(context).width < 360 ? 176 : 198),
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
                  const SizedBox(height: 12),
                ],
                if (order != null && status == 'rejected')
                  EmptyState(
                    icon: Icons.cancel_outlined,
                    title: rejectReasonLabels[order?.rejectReason] ??
                        'المحل رفض الطلب',
                    subtitle: 'أُغلق الطلب، جرّب محلًا آخر من نفس القسم',
                  )
                else if (order != null) ...[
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
                  const SizedBox(height: 12),
                  _timeline(),
                ],
                if (order != null && order!.hasDriver && status != 'rejected') ...[
                  const SizedBox(height: 12),
                  _driverCard(order!),
                ],
                if (canCall && shopPhone.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  CallButton(label: 'الاتصال بـ$shopName', phone: shopPhone),
                  const SizedBox(height: 7),
                  Text(
                    switch (status) {
                      'pending' =>
                        'طلبك ظاهر للدليفري، وأول واحد يقبله هيروح المحل يستلمه.',
                      'accepted' =>
                        'الدليفري قبل طلبك ورايح المحل. تقدر تكلمه من الكارت اللي فوق.',
                      'preparing' =>
                        'الدليفري وصل المحل وبيستلم طلبك دلوقتي.',
                      'out_for_delivery' =>
                        'الدليفري استلم طلبك وطالع ليك، وموقعه بيظهر على الخريطة.',
                      _ => 'لو محتاج مساعدة بخصوص الطلب، كلم المحل.',
                    },
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: kMuted, fontSize: 13.5, height: 1.6),
                  ),
                ],
                if (order != null) ...[
                  const SizedBox(height: 12),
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


  // حالة الطلب الحقيقية بس: مفيش صورة دليفري، ومفيش سائق أو وقت وصول
  // متخيل. موقع الدليفري يظهر على الخريطة فوق لو المحل بيشاركه فعلًا.
  Widget _driverCard(Order order) {
    return Container(
      padding: const EdgeInsets.all(14),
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
                width: 46,
                height: 46,
                decoration: const BoxDecoration(
                    color: kGreenSoft, shape: BoxShape.circle),
                child: const Icon(Icons.delivery_dining_rounded, color: kGreenDark),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(order.deliveryName.isEmpty ? 'الدليفري' : order.deliveryName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w900)),
                    Text(order.deliveryPhone,
                        style: const TextStyle(color: kMuted)),
                  ],
                ),
              ),
            ],
          ),
          if (order.deliveryPhone.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: CallButton(
                      label: 'كلم الدليفري', phone: order.deliveryPhone, filled: false),
                ),
                const SizedBox(width: 10),
                Expanded(child: WhatsAppButton(phone: order.deliveryPhone)),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _stateHero(String status, String shopName) {
    if (status == 'delivered') return _deliveredHero(shopName);
    final (icon, title, subtitle) = switch (status) {
      'accepted' => (
          Icons.delivery_dining_rounded,
          'الدليفري قبل طلبك',
          '${order?.deliveryName ?? 'الدليفري'} رايح $shopName يستلم طلبك.',
        ),
      'preparing' => (
          Icons.inventory_2_outlined,
          'الدليفري وصل المحل',
          'بيستلم طلبك من $shopName ويراجعه قبل ما يتحرك.',
        ),
      'out_for_delivery' => (
          Icons.route_rounded,
          'طلبك طالع ليك',
          point == null
              ? 'الدليفري استلم الطلب. موقعه لسه مش ظاهر على الخريطة، فمش هنعرض وقت وصول متخيل.'
              : 'موقع الدليفري ظاهر على الخريطة فوق وبيتحدث مع الحركة.',
        ),
      _ => (
          Icons.receipt_long_outlined,
          'مستنيين دليفري يقبل',
          'طلبك ظاهر للدليفري، وأول واحد يقبله هيروح $shopName يستلمه.',
        ),
    };
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: kLine),
        boxShadow: kShadow,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
                color: kGreen, shape: BoxShape.circle),
            child: Icon(icon, color: Colors.white, size: 26),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 19, fontWeight: FontWeight.w900)),
                const SizedBox(height: 4),
                Text(subtitle,
                    style: const TextStyle(
                        color: kMuted, height: 1.55, fontSize: 13.5)),
                const SizedBox(height: 8),
                Text('رقم الطلب #AS-${widget.orderId}',
                    style: const TextStyle(
                        color: kGreenDark, fontWeight: FontWeight.w800)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _deliveredHero(String shopName) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: kLine),
        boxShadow: kShadow,
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
                color: kEmerald, shape: BoxShape.circle),
            child: const Icon(Icons.check_rounded,
                color: Colors.white, size: 32),
          ),
          const SizedBox(height: 10),
          const Text('تم التوصيل بنجاح!',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          const SizedBox(height: 6),
          Text('نتمنى تجربتك مع $shopName كانت كويسة',
              textAlign: TextAlign.center,
              style: const TextStyle(color: kMuted, height: 1.55)),
          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 10),
          const Text('قيّم تجربتك',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  onPressed: _rated ? null : () => setState(() => _stars = i),
                  icon: Icon(
                    i <= _stars
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    size: 36,
                    color: kGold,
                  ),
                ),
            ],
          ),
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
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _rated
                ? null
                : () async {
                    final shopId = order?.shopId ?? widget.shop?.id;
                    if (shopId == null) return;
                    try {
                      await Api.addReview(
                          shopId, _stars, _comment.text.trim());
                      if (mounted) setState(() => _rated = true);
                    } catch (e) {
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                              e.toString().replaceFirst('Exception: ', '')),
                        ),
                      );
                    }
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
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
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
                    width: i == _stepIndex ? 42 : 36,
                    height: i == _stepIndex ? 42 : 36,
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
                  const SizedBox(height: 6),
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
      padding: const EdgeInsets.all(14),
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
          const SizedBox(height: 10),
          OrderItemsList(order: o, compact: true),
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
