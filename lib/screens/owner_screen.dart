import 'dart:async';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../api_service.dart';
import '../demo_data.dart';
import '../order_map.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

// صفحة صاحب المكان: إجراءات كبيرة وواضحة.
// - صيدليات/مطاعم/سوبر ماركت: قبول بالسعر ثم تجهيز ثم خروج للتوصيل.
// - أي مكان تاني: دليل فقط، إدارة بياناته وخدماته المعروضة، بلا طلبات.
class OwnerScreen extends StatefulWidget {
  final int shopId;
  final bool lockShop; // صاحب المحل يدير محله بس
  const OwnerScreen({super.key, this.shopId = 1, this.lockShop = false});
  @override
  State<OwnerScreen> createState() => _State();
}

class _State extends State<OwnerScreen> {
  late int shopId = widget.shopId;
  // المحل معروف من أول لحظة (من البيانات المدمجة) عشان قسم طلبات التوصيل
  // يظهر فورًا، وبعدين يتحدث من الباك إند. قبل كده كان بيختفي لحد ما
  // المحلات تحمل ومفيش إعادة رسم بعدها.
  late Shop? currentShop =
      demoShops.where((s) => s.id == widget.shopId).firstOrNull;
  late Future<List<Shop>> _shops;
  late Future<List<Order>> _orders;
  late Future<List<Product>> _products;
  Timer? _timer;
  // حالة متفائلة: القبول يظهر فورًا من غير انتظار السيرفر،
  // وتفضل ظاهرة لحد ما السيرفر يأكد نفس الحالة، وتتراجع لو فشل.
  final Map<int, Order> _optimistic = {};
  final Set<int> _busyOrders = {};
  final Map<int, String> _saveErrors = {};

  bool get _delivery => currentShop?.delivery ?? false;

  @override
  void initState() {
    super.initState();
    _shops = Api.shops();
    _shops.then((shops) {
      if (!mounted) return;
      final shop = shops.where((s) => s.id == shopId).firstOrNull;
      if (shop != null) setState(() => currentShop = shop);
    });
    _reload();
    // تحديث تلقائي: أي طلب توصيل جديد يوصل لمحلك يظهر لوحده.
    _timer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (mounted) {
        setState(() {
          _orders = Api.orders(shopId: shopId);
        });
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _reload() {
    _orders = Api.orders(shopId: shopId);
    _products = Api.products(shopId);
  }

  Future<void> _setStatus(Order o, String status,
      {double? total, String? rejectReason}) async {
    if (_busyOrders.contains(o.id)) return;
    // تحديث فوري في الواجهة قبل أي انتظار للشبكة.
    // الحالة بتتغير في الشاشة فورًا، واللودر البسيط جوه الزرار
    // بيبين إن الحفظ شغال في الخلفية من غير ما يعطل صاحب المحل.
    setState(() {
      _busyOrders.add(o.id);
      _saveErrors.remove(o.id);
      _optimistic[o.id] =
          o.copyWith(status: status, total: total, rejectReason: rejectReason);
    });
    try {
      await Api.setOrderStatus(o.id, status,
          total: total, rejectReason: rejectReason);
      // ما نعملش reload فوري: التحديث التلقائي هيجيب تأكيد السيرفر،
      // والحالة المتفائلة بتتشال لوحدها لما تطابق حالة السيرفر.
    } catch (e) {
      if (mounted) {
        // من غير SnackBar يعطل الشاشة: نرجع الحالة ونبين الخطأ جوه الكارت.
        setState(() {
          _optimistic.remove(o.id);
          _saveErrors[o.id] =
              'ما اتحفظش، جرب تاني: ${e.toString().replaceFirst('Exception: ', '')}';
        });
      }
    } finally {
      if (mounted) setState(() => _busyOrders.remove(o.id));
    }
  }

  Future<void> _acceptWithPrice(Order o) async {
    final price = TextEditingController(
        text: o.total == null ? '' : o.total!.toStringAsFixed(0));
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: kCream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) => SingleChildScrollView(
        child: Padding(
        padding: EdgeInsets.fromLTRB(
            24, 24, 24, 24 + MediaQuery.of(sheetContext).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('قبول الطلب بالسعر',
                style:
                    const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 7),
            const Text('اكتب السعر النهائي المتفق عليه مع العميل',
                style: TextStyle(color: kMuted, height: 1.55)),
            const SizedBox(height: 20),
            TextField(
              controller: price,
              autofocus: true,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.right,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                  labelText: 'السعر بالجنيه', hintText: 'مثال: 200'),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () async {
                final value = double.tryParse(price.text.trim());
                if (value == null || value <= 0) return;
                Navigator.pop(sheetContext);
                await _setStatus(o, 'accepted', total: value);
              },
              icon: const Icon(Icons.check_rounded),
              label: const Text('قبول الطلب',
                      maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        ),
      ),
    );
  }

  Future<void> _addProduct() async {
    final name = TextEditingController();
    final price = TextEditingController();
    String? imagePath;
    final itemLabel = _delivery ? 'منتج' : 'خدمة';
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: kCream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheet) => SingleChildScrollView(
          child: Padding(
          padding: EdgeInsets.fromLTRB(
              24, 24, 24, 24 + MediaQuery.of(context).viewInsets.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('$itemLabel جديد',
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 7),
              Text(
                _delivery
                    ? 'صورة واسم وسعر، وسيظهر للعميل مباشرة'
                    : 'اسم الخدمة وسعرها، وسيظهر في الدليل للعرض فقط',
                style: const TextStyle(color: kMuted, height: 1.55),
              ),
              const SizedBox(height: 20),
              OutlinedButton.icon(
                onPressed: () async {
                  final x = await ImagePicker().pickImage(
                      source: ImageSource.gallery,
                      imageQuality: 60,
                      maxWidth: 800);
                  if (x != null) setSheet(() => imagePath = x.path);
                },
                icon: Icon(imagePath == null
                    ? Icons.add_a_photo_outlined
                    : Icons.check_circle_outlined),
                label: Text(
                    imagePath == null ? 'اختيار صورة' : 'تم اختيار الصورة',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ),
              const SizedBox(height: 13),
              TextField(
                controller: name,
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.right,
                keyboardType: TextInputType.text,
                decoration: InputDecoration(
                  labelText: _delivery ? 'اسم المنتج' : 'اسم الخدمة',
                  hintText: _delivery ? 'مثال: سكر 1 كيلو' : 'مثال: قص شعر',
                ),
              ),
              const SizedBox(height: 13),
              TextField(
                controller: price,
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.right,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                    labelText: 'السعر بالجنيه', hintText: 'مثال: 35'),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () async {
                  if (name.text.trim().isEmpty) return;
                  await Api.addProduct(shopId, name.text.trim(),
                      double.tryParse(price.text) ?? 0, imagePath);
                  if (sheetContext.mounted) Navigator.pop(sheetContext);
                  if (mounted) setState(_reload);
                },
                child: Text('حفظ $itemLabel',
                    maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: const Text('صفحة صاحب المحل',
              maxLines: 1, overflow: TextOverflow.ellipsis)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addProduct,
        backgroundColor: kGreen,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: Text(_delivery ? 'منتج جديد' : 'خدمة جديدة',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: RefreshIndicator(
        onRefresh: () async => setState(_reload),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 104),
          children: [
            _shopPicker(),
            const SizedBox(height: 18),
            if (_delivery) ...[
              const SectionTitle(
                title: 'طلبات التوصيل اللي جاتلك',
                subtitle:
                    'بتتحدث لوحدها كل 10 ثواني. اقبل بالسعر، جهّز، خرّج للتوصيل، وبعدين سلّم',
              ),
              _orderList(),
              const SizedBox(height: 18),
            ] else ...[
              const SectionTitle(
                title: 'دليل فقط',
                subtitle:
                    'مكانك يظهر للعملاء بالتفاصيل والتقييمات، والتواصل مكالمة أو واتساب',
              ),
            ],
            SectionTitle(
              title: _delivery ? 'منتجاتك' : 'خدماتك',
              subtitle: _delivery
                  ? 'هذه المنتجات يختارها العميل بالضغط'
                  : 'هذه الخدمات تظهر في الدليل للعرض فقط',
            ),
            _productList(),
          ],
        ),
      ),
    );
  }

  Widget _shopPicker() {
    return FutureBuilder<List<Shop>>(
      future: _shops,
      builder: (context, snap) {
        if (!snap.hasData) {
          return const SizedBox(
              height: 92, child: Center(child: AshmounLoader(compact: true, message: 'بنجيب محلك...')));
        }
        final loaded =
            snap.data!.where((s) => s.id == shopId).firstOrNull ??
                snap.data!.first;
        if (currentShop?.id == loaded.id) currentShop = loaded;
        if (widget.lockShop) {
          final shop = currentShop!;
          return Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: kLine),
              boxShadow: kShadow,
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ShopCover(shop: shop, height: 112),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(shop.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 4),
                      Text(
                          shop.delivery
                              ? 'محلك في قسم توصيل: الطلبات والمنتجات من هنا'
                              : 'مكانك في الدليل: التواصل مكالمة أو واتساب',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
          );
        }
        return SizedBox(
          height: 52,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: snap.data!.length,
            separatorBuilder: (_, __) => const SizedBox(width: 9),
            itemBuilder: (context, i) {
              final shop = snap.data![i];
              final selected = shopId == shop.id;
              return ChoiceChip(
                avatar: Icon(
                  shop.delivery
                      ? Icons.delivery_dining_outlined
                      : Icons.storefront_outlined,
                  size: 18,
                  color: selected ? kGreenDark : kMuted,
                ),
                label: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 150),
                    child: Text(shop.name,
                        maxLines: 1, overflow: TextOverflow.ellipsis)),
                selected: selected,
                onSelected: (_) => setState(() {
                  shopId = shop.id;
                  currentShop = shop;
                  _reload();
                }),
              );
            },
          ),
        );
      },
    );
  }

  Widget _orderList() {
    return FutureBuilder<List<Order>>(
      future: _orders,
      builder: (context, snap) {
        if (!snap.hasData) {
return const SkeletonList(message: 'بنجيب طلبات التوصيل اللي جاتلك...');
        }
        final mine = snap.data!
            .where((o) => o.shopId == shopId && o.delivery)
            .map((o) {
              final opt = _optimistic[o.id];
              if (opt == null) return o;
              if (opt.status == o.status) {
                // السيرفر أكد الحالة: نشيل النسخة المتفائلة.
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) setState(() => _optimistic.remove(o.id));
                });
                return o;
              }
              return opt;
            })
            .toList();
        const rank = {
          'pending': 0, 'accepted': 1, 'preparing': 2,
          'out_for_delivery': 3, 'delivered': 4, 'rejected': 5,
        };
        mine.sort((a, b) {
          final r = (rank[a.status] ?? 9).compareTo(rank[b.status] ?? 9);
          return r != 0 ? r : b.id.compareTo(a.id);
        });
        if (mine.isEmpty) {
          return EmptyState(
            icon: Icons.receipt_long_outlined,
            title: 'لا توجد طلبات بعد',
            subtitle: 'سيظهر هنا أول طلب توصيل يصلك، وبيتحدث لوحده',
          );
        }
        // تقسيم الطلبات لأقسام حسب الحالة عشان صاحب المحل
        // يلاقي كل مجموعة في حتة واحدة بسرعة.
        final sections = <({
          String title,
          String subtitle,
          IconData icon,
          Color color,
          Color soft,
          List<Order> orders,
        })>[
          (
            title: 'طلبات جديدة مستنية قبولك',
            subtitle: 'اقبل بالسعر أو قول غير متوفر',
            icon: Icons.notifications_active_outlined,
            color: const Color(0xFF7A5A12),
            soft: kGoldSoft,
            orders: mine.where((o) => o.status == 'pending').toList(),
          ),
          (
            title: 'مقبولة وجاري تجهيزها',
            subtitle: 'جهّز الطلب وخرّجه للتوصيل',
            icon: Icons.inventory_2_outlined,
            color: kGreenDark,
            soft: kGreenSoft,
            orders: mine
                .where((o) =>
                    o.status == 'accepted' || o.status == 'preparing')
                .toList(),
          ),
          (
            title: 'خرجت للتوصيل',
            subtitle: 'في الطريق للعميل دلوقتي',
            icon: Icons.delivery_dining_outlined,
            color: kEmerald,
            soft: kMintSoft,
            orders:
                mine.where((o) => o.status == 'out_for_delivery').toList(),
          ),
          (
            title: 'تم تسليمها',
            subtitle: 'طلبات خلصت ووصلت للعميل',
            icon: Icons.check_circle_outlined,
            color: kGreen,
            soft: kGreenSoft,
            orders: mine.where((o) => o.status == 'delivered').toList(),
          ),
          (
            title: 'مرفوضة / غير متوفرة',
            subtitle: 'طلبات اتقفلت ومفيش عليها عمولة',
            icon: Icons.cancel_outlined,
            color: kRed,
            soft: const Color(0xFFF9E3E0),
            orders: mine.where((o) => o.status == 'rejected').toList(),
          ),
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final section in sections)
              if (section.orders.isNotEmpty) ...[
                _sectionHeader(
                  title: section.title,
                  subtitle: section.subtitle,
                  icon: section.icon,
                  color: section.color,
                  soft: section.soft,
                  count: section.orders.length,
                ),
                const SizedBox(height: 12),
                for (final o in section.orders) ...[
                  _orderCard(o),
                  const SizedBox(height: 14),
                ],
                const SizedBox(height: 10),
              ],
          ],
        );
      },
    );
  }

  // عنوان قسم من أقسام الطلبات: أيقونة واسم وعدد الطلبات.
  Widget _sectionHeader({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required Color soft,
    required int count,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: soft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.75),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: color, size: 23),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: color)),
                const SizedBox(height: 2),
                Text(subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12.5,
                        color: kMuted,
                        fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            constraints: const BoxConstraints(minWidth: 34),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text('$count',
                textAlign: TextAlign.center,
                maxLines: 1,
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 14)),
          ),
        ],
      ),
    );
  }

  Widget _orderCard(Order o) {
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
                child: Text(
                  'طلب رقم ${o.id}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              Flexible(
                  child: StatusPill(status: o.status, delivery: o.delivery)),
            ],
          ),
          const SizedBox(height: 15),
          OrderItemsList(order: o),
          if (o.note.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: kCream,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: kLine),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.edit_note_outlined,
                      size: 19, color: kGold),
                  const SizedBox(width: 8),
                  Expanded(child: Text(o.note, style: const TextStyle(height: 1.55))),
                ],
              ),
            ),
          ],
          const SizedBox(height: 15),
          _infoRow(Icons.person_outlined, o.customerName),
          const SizedBox(height: 6),
          _infoRow(Icons.phone_outlined, o.customerPhone),
          if (o.displayAddress.isNotEmpty) ...[
            const SizedBox(height: 6),
            _infoRow(Icons.location_on_outlined, o.displayAddress),
          ],
          const SizedBox(height: 14),
          OrderMap(order: o, height: 190),
          if (o.total != null) ...[
            const SizedBox(height: 11),
            Text('الإجمالي: ${money(o.total!)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontWeight: FontWeight.w800, color: kGreen)),
          ],
          const SizedBox(height: 18),
          if (o.status == 'pending') ...[
            CallButton(
              label: 'الاتصال بالعميل',
              phone: o.customerPhone,
              filled: false,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _busyOrders.contains(o.id) ? null : () => _acceptWithPrice(o),
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('قبول بالسعر',
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busyOrders.contains(o.id)
                        ? null
                        : () => _setStatus(o, 'rejected',
                            rejectReason: 'not_available'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: kRed,
                      side: const BorderSide(color: kRed, width: 1.2),
                    ),
                    icon: const Icon(Icons.inventory_2_outlined),
                    label: const Text('غير متوفر', maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
              ],
            ),
            TextButton(
              onPressed: () =>
                  _setStatus(o, 'rejected', rejectReason: 'other'),
              style: TextButton.styleFrom(foregroundColor: kRed),
              child: const Text('رفض الطلب لسبب آخر',
                  maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ],
          if (_saveErrors[o.id] != null) ...[
            const SizedBox(height: 10),
            Text(_saveErrors[o.id]!,
                style: const TextStyle(
                    color: kRed, fontWeight: FontWeight.w700, height: 1.5)),
          ],
          if (_busyOrders.contains(o.id) &&
              (o.status == 'rejected' || o.status == 'delivered')) ...[
            const SizedBox(height: 10),
            const Row(
              children: [
                InlineLoader(color: kGreen, size: 16),
                SizedBox(width: 8),
                Text('بيتحفظ...',
                    style: TextStyle(color: kMuted, fontWeight: FontWeight.w700)),
              ],
            ),
          ],
          if (o.status == 'rejected')
            Text(
              '${rejectReasonLabels[o.rejectReason] ?? 'تم الرفض'} • أُغلق ولا عمولة عليه',
              style: const TextStyle(color: kRed, fontWeight: FontWeight.w700),
            ),
          if (o.delivery && o.status == 'accepted')
            _statusButton(o, 'preparing', Icons.inventory_2_outlined, 'بدء تجهيز الطلب'),
          if (o.delivery && o.status == 'preparing')
            _statusButton(o, 'out_for_delivery', Icons.delivery_dining_outlined, 'خرج للتوصيل'),
          if (o.delivery && o.status == 'out_for_delivery')
            _statusButton(o, 'delivered', Icons.check_circle_outlined, 'تم التسليم للعميل'),
          if (o.status == 'delivered')
            const Text('تم تسليم الطلب ده للعميل',
                style: TextStyle(color: kGreen, fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }


  // زرار حالة الطلب: أثناء الحفظ يفضل شكله أخضر وفيه لودر بسيط.
  Widget _statusButton(Order o, String status, IconData icon, String label) {
    final busy = _busyOrders.contains(o.id);
    return FilledButton.icon(
      onPressed: busy ? null : () => _setStatus(o, status),
      style: FilledButton.styleFrom(
        disabledBackgroundColor: kGreen.withValues(alpha: 0.78),
        disabledForegroundColor: Colors.white,
      ),
      icon: busy
          ? const InlineLoader(size: 18)
          : Icon(icon),
      label: Text(busy ? 'بيتحفظ...' : label,
          maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }

  Widget _infoRow(IconData icon, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 19, color: kGreen),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text,
              style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
      ],
    );
  }

  Widget _productList() {
    return FutureBuilder<List<Product>>(
      future: _products,
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: SkeletonList(message: 'بنجيب طلبات التوصيل اللي جاتلك...'),
          );
        }
        if (snap.data!.isEmpty) {
          return Text(
            _delivery
                ? 'لم تضف منتجات بعد، اضغط «منتج جديد» بالأسفل'
                : 'لم تضف خدمات بعد، اضغط «خدمة جديدة» بالأسفل',
            style: const TextStyle(color: kMuted, height: 1.6),
          );
        }
        return Column(
          children: [
            for (final p in snap.data!) ...[
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: kLine),
                ),
                padding: const EdgeInsets.all(13),
                child: Row(
                  children: [
                    ShopThumb(
                      imageUrl: p.imageUrl,
                      icon: _delivery
                          ? Icons.shopping_bag_outlined
                          : Icons.storefront_outlined,
                      size: 54,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(p.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 84),
                      child: Text(money(p.price),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: const TextStyle(
                              color: kGreen, fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 11),
            ],
          ],
        );
      },
    );
  }
}
