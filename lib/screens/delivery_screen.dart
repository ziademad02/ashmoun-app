import 'dart:async';
import 'package:flutter/material.dart';
import '../api_service.dart';
import '../location_service.dart';
import '../models.dart';
import '../order_map.dart';
import '../theme.dart';
import '../widgets.dart';

// حساب الدليفري: طلبات متاحة، أول واحد يقبل ياخد الطلب،
// بعدين وصل المحل، استلم، وصل للعميل، والأرباح.
class DeliveryScreen extends StatefulWidget {
  const DeliveryScreen({super.key});
  @override
  State<DeliveryScreen> createState() => _State();
}

class _State extends State<DeliveryScreen> {
  Timer? _refreshTimer;
  Timer? _locationTimer;
  late Future<Map<String, dynamic>> _dashboard;
  String _tab = 'available'; // available | active | earnings
  final Set<int> _busy = {};
  bool _availabilityBusy = false;
  int? _sharingOrderId;

  @override
  void initState() {
    super.initState();
    _dashboard = Api.deliveryDashboard();
    _refreshTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (mounted) setState(() => _dashboard = Api.deliveryDashboard());
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _locationTimer?.cancel();
    super.dispose();
  }

  void _reload() => setState(() => _dashboard = Api.deliveryDashboard());

  List<Order> _orders(Map<String, dynamic> data, String key) =>
      ((data[key] ?? []) as List)
          .map((e) => Order.fromJson((e as Map).cast<String, dynamic>()))
          .toList();

  Future<void> _action(Order order, String action) async {
    if (_busy.contains(order.id)) return;
    double? total;
    if (action == 'pickup' && order.total == null) {
      total = await _askTotal(order);
      if (total == null) return;
    }
    setState(() => _busy.add(order.id));
    try {
      final updated = await Api.deliveryAction(order.id, action, total: total);
      if (!mounted) return;
      if (action == 'accept') {
        setState(() => _tab = 'active');
        _msg('الطلب بقى معاك، روح ${updated.shopName} استلمه');
        _startSharing(updated);
      } else if (action == 'delivered') {
        _stopSharing(order.id);
        _msg('تم التسليم، أجرك ${money(updated.deliveryFee)} اتضاف لأرباحك');
      } else if (action == 'release') {
        _stopSharing(order.id);
        _msg('سيبت الطلب، هيرجع يظهر لباقي الدليفري');
      }
      _reload();
    } catch (e) {
      if (mounted) {
        _msg(e.toString().replaceFirst('Exception: ', ''));
        _reload();
      }
    } finally {
      if (mounted) setState(() => _busy.remove(order.id));
    }
  }

  Future<double?> _askTotal(Order order) async {
    final controller = TextEditingController();
    final value = await showModalBottomSheet<double>(
      context: context,
      isScrollControlled: true,
      backgroundColor: kCream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.fromLTRB(
            20, 20, 20, 20 + MediaQuery.viewInsetsOf(sheetContext).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('سعر الطلب من المحل',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            const Text('الطلب ده مكتوب من غير سعر. اكتب اللي المحل قاله قبل ما تستلم.',
                style: TextStyle(color: kMuted, height: 1.55)),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.right,
              decoration: const InputDecoration(
                labelText: 'السعر بالجنيه',
                prefixIcon: Icon(Icons.payments_outlined, color: kGreen),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () {
                final parsed = double.tryParse(controller.text.trim());
                if (parsed != null && parsed > 0) {
                  Navigator.pop(sheetContext, parsed);
                }
              },
              child: const Text('استلمت، طالع للعميل'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    return value;
  }

  void _startSharing(Order order) {
    if (_sharingOrderId == order.id) return;
    _sharingOrderId = order.id;
    _sendLocation(order.id);
    _locationTimer?.cancel();
    _locationTimer = Timer.periodic(
        const Duration(seconds: 10), (_) => _sendLocation(order.id));
  }

  Future<void> _sendLocation(int orderId) async {
    final result = await LocationService.currentPosition();
    if (result.ok) {
      await Api.sendLocation(
          orderId, result.point!.latitude, result.point!.longitude);
    }
  }

  void _stopSharing(int orderId) {
    if (_sharingOrderId == orderId) {
      _sharingOrderId = null;
      _locationTimer?.cancel();
    }
  }

  void _msg(String text) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(text)));

  Future<void> _toggleAvailability(bool value) async {
    if (_availabilityBusy) return;
    setState(() => _availabilityBusy = true);
    try {
      await Api.setDeliveryAvailability(value);
      if (mounted) {
        _msg(value ? 'انت متاح دلوقتي، الطلبات هتظهرلك' : 'وقفت استقبال طلبات جديدة');
        _reload();
      }
    } catch (e) {
      if (mounted) _msg(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _availabilityBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = Api.currentUser.value;
    return Scaffold(
      backgroundColor: kCream,
      appBar: AppBar(title: Text(user?.isAdmin == true ? 'متابعة التوصيل' : 'حساب الدليفري')),
      body: RefreshIndicator(
        onRefresh: () async => _reload(),
        child: FutureBuilder<Map<String, dynamic>>(
          future: _dashboard,
          builder: (context, snap) {
            if (snap.hasError) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  const SizedBox(height: 70),
                  EmptyState(
                    icon: Icons.cloud_off_outlined,
                    title: 'مش قادرين نجيب الطلبات',
                    subtitle: '${snap.error}'.replaceFirst('Exception: ', ''),
                  ),
                ],
              );
            }
            if (!snap.hasData) {
              return const SkeletonList(message: 'بنجيب طلبات التوصيل...');
            }
            final data = snap.data!;
            final available = _orders(data, 'available');
            final active = _orders(data, 'active');
            final history = _orders(data, 'history');
            final earnings =
                ((data['earnings'] ?? {}) as Map).cast<String, dynamic>();
            final readOnly = data['readOnly'] == true || user?.isAdmin == true;
            final isAvailable = data['isAvailable'] != false;
            if (!readOnly && active.isNotEmpty && _sharingOrderId == null) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) _startSharing(active.first);
              });
            }
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                _header(user, isAvailable, earnings, available.length, readOnly: readOnly),
                const SizedBox(height: 14),
                _tabs(available.length, active.length, readOnly: readOnly),
                const SizedBox(height: 14),
                if (_tab == 'available') ...[
                  if (!readOnly && !isAvailable)
                    const EmptyState(
                      icon: Icons.pause_circle_outline_rounded,
                      title: 'انت مش متاح دلوقتي',
                      subtitle: 'فعّل الاستقبال من فوق عشان الطلبات تظهرلك',
                    )
                  else if (available.isEmpty)
                    const EmptyState(
                      icon: Icons.delivery_dining_outlined,
                      title: 'مفيش طلبات متاحة دلوقتي',
                      subtitle: 'أول طلب جديد هيظهر هنا على طول',
                    )
                  else
                    for (final order in available) ...[
                      _availableCard(order, readOnly: readOnly),
                      const SizedBox(height: 12),
                    ],
                ] else if (_tab == 'active') ...[
                  if (active.isEmpty)
                    const EmptyState(
                      icon: Icons.route_outlined,
                      title: 'مفيش طلب معاك دلوقتي',
                      subtitle: 'اقبل طلب من «طلبات متاحة» وهيظهر هنا',
                    )
                  else
                    for (final order in active) ...[
                      _activeCard(order, readOnly: readOnly),
                      const SizedBox(height: 12),
                    ],
                ] else ...[
                  _earningsCard(earnings, readOnly: readOnly),
                  const SizedBox(height: 14),
                  const SectionTitle(title: 'آخر التوصيلات'),
                  if (history.isEmpty)
                    const EmptyState(
                      icon: Icons.payments_outlined,
                      title: 'لسه مفيش توصيلات مكتملة',
                      subtitle: 'أرباحك هتظهر هنا بعد أول تسليم',
                    )
                  else
                    for (final order in history) ...[
                      _historyCard(order, readOnly: readOnly),
                      const SizedBox(height: 10),
                    ],
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _header(AppUser? user, bool isAvailable,
      Map<String, dynamic> earnings, int availableCount,
      {bool readOnly = false}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kGreenDeep,
        borderRadius: BorderRadius.circular(24),
        boxShadow: kShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.delivery_dining_rounded,
                    color: Colors.white, size: 29),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(user?.name ?? 'دليفري أشمون',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 19,
                            fontWeight: FontWeight.w900)),
                    Text(
                      readOnly
                          ? 'متابعة الإدارة • $availableCount طلب مستني دليفري'
                          : isAvailable
                              ? 'متاح • $availableCount طلب مستني'
                              : 'مش متاح لطلبات جديدة',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
              if (!readOnly)
                Switch(
                  value: isAvailable,
                  onChanged: _availabilityBusy ? null : _toggleAvailability,
                  activeThumbColor: kGold,
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _miniStat(readOnly ? 'أجور توصيل النهاردة' : 'أرباح النهاردة', money(_num(earnings['today'])))),
              const SizedBox(width: 10),
              Expanded(child: _miniStat('توصيلات النهاردة', '${earnings['todayCount'] ?? 0}')),
              const SizedBox(width: 10),
              Expanded(child: _miniStat(readOnly ? 'كل أجور التوصيل' : 'كل الأرباح', money(_num(earnings['total'])))),
            ],
          ),
        ],
      ),
    );
  }

  double _num(dynamic v) => (v as num?)?.toDouble() ?? 0;

  Widget _miniStat(String label, String value) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Text(value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w900)),
            const SizedBox(height: 2),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white70, fontSize: 11.5)),
          ],
        ),
      );

  Widget _tabs(int available, int active, {bool readOnly = false}) {
    final tabs = [
      ('available', 'طلبات متاحة${available == 0 ? '' : ' ($available)'}'),
      ('active', '${readOnly ? 'جاري توصيلها' : 'معايا دلوقتي'}${active == 0 ? '' : ' ($active)'}'),
      ('earnings', readOnly ? 'الأجور' : 'أرباحي'),
    ];
    return Row(
      children: [
        for (final (key, label) in tabs) ...[
          Expanded(
            child: ChoiceChip(
              label: SizedBox(
                width: double.infinity,
                child: Text(label,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ),
              selected: _tab == key,
              onSelected: (_) => setState(() => _tab = key),
              selectedColor: kGreen,
              labelStyle: TextStyle(
                color: _tab == key ? Colors.white : kInk,
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
              backgroundColor: Colors.white,
              side: BorderSide(color: _tab == key ? kGreen : kLine),
              showCheckmark: false,
            ),
          ),
          if (key != 'earnings') const SizedBox(width: 8),
        ],
      ],
    );
  }

  Widget _cardShell({required Widget child}) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: kLine),
          boxShadow: kShadow,
        ),
        child: child,
      );

  Widget _orderHead(Order order) => Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(order.shopName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium),
                Text('طلب رقم ${order.id}',
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          Flexible(child: StatusPill(status: order.status, delivery: true)),
        ],
      );

  Widget _moneyRows(Order order, {bool readOnly = false}) => Column(
        children: [
          _moneyRow('حق المحل', order.total == null ? 'لسه هيتحدد' : money(order.total!)),
          _moneyRow(readOnly ? 'أجر التوصيل' : 'أجرك', money(order.deliveryFee), strong: true),
          _moneyRow('المستلم من العميل',
              order.grandTotal == null ? 'بعد تحديد السعر' : money(order.grandTotal!),
              strong: true),
        ],
      );

  Widget _moneyRow(String label, String value, {bool strong = false}) => Padding(
        padding: const EdgeInsets.only(top: 5),
        child: Row(
          children: [
            Expanded(child: Text(label, style: const TextStyle(color: kMuted))),
            Text(value,
                style: TextStyle(
                    fontWeight: strong ? FontWeight.w900 : FontWeight.w700,
                    color: strong ? kGreen : kInk)),
          ],
        ),
      );

  Widget _availableCard(Order order, {bool readOnly = false}) {
    final busy = _busy.contains(order.id);
    return _cardShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _orderHead(order),
          const SizedBox(height: 12),
          OrderItemsList(order: order, compact: true),
          if (order.note.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(order.note, style: const TextStyle(color: kMuted, height: 1.5)),
          ],
          const Divider(height: 24),
          _moneyRows(order, readOnly: readOnly),
          const SizedBox(height: 8),
          Text(
              readOnly
                  ? 'الطلب مستني أول دليفري يقبله.'
                  : 'أول دليفري يقبل هو اللي ياخد الطلب، ولو حد سبقك هيظهر «الطلب اتاخد».',
              style: const TextStyle(color: kMuted, fontSize: 12.5, height: 1.5)),
          if (!readOnly) ...[
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: busy ? null : () => _action(order, 'accept'),
            icon: busy
                ? const InlineLoader(size: 19)
                : const Icon(Icons.check_rounded),
            label: Text(busy ? 'بيتقفل عليك...' : 'قبول الطلب'),
          ),
          ],
        ],
      ),
    );
  }

  Widget _activeCard(Order order, {bool readOnly = false}) {
    final busy = _busy.contains(order.id);
    final (action, label, icon) = switch (order.status) {
      'accepted' => ('arrived', 'وصلت المحل', Icons.storefront_outlined),
      'preparing' => ('pickup', 'استلمت الطلب، طالع للعميل', Icons.delivery_dining_outlined),
      _ => ('delivered', 'وصلت للعميل وتم التسليم', Icons.check_circle_outlined),
    };
    return _cardShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _orderHead(order),
          const SizedBox(height: 12),
          _steps(order.status),
          const SizedBox(height: 14),
          OrderItemsList(order: order, compact: order.status != 'preparing'),
          if (order.status == 'preparing')
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('راجع الحاجة مع المحل قبل ما تتحرك.',
                  style: TextStyle(color: kGreenDark, fontWeight: FontWeight.w700)),
            ),
          if (order.note.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('ملحوظة العميل: ${order.note}',
                style: const TextStyle(color: kMuted, height: 1.5)),
          ],
          const SizedBox(height: 12),
          _row(Icons.storefront_outlined, '${order.shopName} • ${order.shopPhone}'),
          const SizedBox(height: 7),
          _row(Icons.person_outlined, '${order.customerName} • ${order.customerPhone}'),
          if (order.displayAddress.isNotEmpty) ...[
            const SizedBox(height: 7),
            _row(Icons.location_on_outlined, order.displayAddress),
          ],
          const Divider(height: 24),
          _moneyRows(order, readOnly: readOnly),
          const SizedBox(height: 12),
          OrderMap(order: order, height: 180),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: CallButton(label: 'كلم المحل', phone: order.shopPhone, filled: false)),
              const SizedBox(width: 10),
              Expanded(child: CallButton(label: 'كلم العميل', phone: order.customerPhone, filled: false)),
              const SizedBox(width: 10),
              Expanded(child: WhatsAppButton(phone: order.customerPhone)),
            ],
          ),
          if (!readOnly) ...[
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: busy ? null : () => _action(order, action),
            icon: busy ? const InlineLoader(size: 19) : Icon(icon),
            label: Text(busy ? 'بيتحفظ...' : label,
                maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          if (order.status != 'out_for_delivery')
            TextButton(
              onPressed: busy ? null : () => _action(order, 'release'),
              style: TextButton.styleFrom(foregroundColor: kRed),
              child: const Text('مش هقدر أكمل، سيب الطلب لغيري'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _steps(String status) {
    const steps = ['قبلت', 'المحل', 'استلمت', 'العميل'];
    final index = switch (status) {
      'accepted' => 0,
      'preparing' => 1,
      'out_for_delivery' => 2,
      'delivered' => 3,
      _ => 0,
    };
    return Row(
      children: [
        for (var i = 0; i < steps.length; i++) ...[
          Expanded(
            child: Column(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: i <= index ? kGreen : kCream,
                    shape: BoxShape.circle,
                    border: Border.all(color: i <= index ? kGreen : kLine),
                  ),
                  child: Icon(
                    i < index ? Icons.check_rounded : Icons.circle,
                    size: i < index ? 17 : 8,
                    color: i <= index ? Colors.white : kMuted,
                  ),
                ),
                const SizedBox(height: 4),
                Text(steps[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: i <= index ? FontWeight.w800 : FontWeight.w500,
                        color: i <= index ? kGreenDark : kMuted)),
              ],
            ),
          ),
          if (i < steps.length - 1)
            Expanded(
              child: Container(
                height: 2,
                margin: const EdgeInsets.only(bottom: 18),
                color: i < index ? kGreen : kLine,
              ),
            ),
        ],
      ],
    );
  }

  Widget _row(IconData icon, String text) => Row(
        children: [
          Icon(icon, size: 19, color: kGreen),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text,
                style: const TextStyle(fontWeight: FontWeight.w600, height: 1.45)),
          ),
        ],
      );

  Widget _earningsCard(Map<String, dynamic> earnings, {bool readOnly = false}) => _cardShell(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionTitle(
              title: readOnly ? 'أجور التوصيل' : 'أرباحي',
              subtitle: 'أجر التوصيل بس، من غير حق المحلات',
            ),
            Row(
              children: [
                Expanded(child: _earningStat('النهاردة', earnings['today'], earnings['todayCount'])),
                const SizedBox(width: 10),
                Expanded(child: _earningStat('آخر 7 أيام', earnings['last7Days'], earnings['last7DaysCount'])),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _earningStat('آخر 30 يوم', earnings['last30Days'], earnings['last30DaysCount'])),
                const SizedBox(width: 10),
                Expanded(child: _earningStat('الإجمالي', earnings['total'], earnings['totalCount'])),
              ],
            ),
            const Divider(height: 26),
            _moneyRow(readOnly ? 'فلوس اتستلمت من العملاء' : 'فلوس استلمتها من العملاء', money(_num(earnings['cashCollected']))),
            _moneyRow('حق المحلات منها', money(_num(earnings['shopAmount']))),
          ],
        ),
      );

  Widget _earningStat(String label, dynamic amount, dynamic count) => Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: kCream,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: kLine),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: kMuted, fontSize: 12.5)),
            const SizedBox(height: 4),
            Text(money(_num(amount)),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 19, fontWeight: FontWeight.w900, color: kGreenDark)),
            Text('${count ?? 0} توصيلة',
                style: const TextStyle(color: kMuted, fontSize: 12)),
          ],
        ),
      );

  Widget _historyCard(Order order, {bool readOnly = false}) => _cardShell(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _orderHead(order),
            const Divider(height: 22),
            _moneyRow(readOnly ? 'اتستلم من العميل' : 'استلمت من العميل',
                order.grandTotal == null ? '-' : money(order.grandTotal!)),
            _moneyRow('حق المحل', order.total == null ? '-' : money(order.total!)),
            _moneyRow(readOnly ? 'أجر التوصيل' : 'أجرك', money(order.deliveryFee), strong: true),
          ],
        ),
      );
}
