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
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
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
    setState(() {
      _busyOrders.add(o.id);
      _optimistic[o.id] =
          o.copyWith(status: status, total: total, rejectReason: rejectReason);
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(status == 'accepted'
          ? 'تم قبول الطلب'
          : status == 'rejected'
              ? 'تم رفض الطلب'
              : 'تم تحديث حالة الطلب'),
      duration: const Duration(seconds: 2),
    ));
    try {
      await Api.setOrderStatus(o.id, status,
          total: total, rejectReason: rejectReason);
      // ما نعملش reload فوري: التحديث التلقائي هيجيب تأكيد السيرفر،
      // والحالة المتفائلة بتتشال لوحدها لما تطابق حالة السيرفر.
    } catch (e) {
      if (mounted) {
        setState(() => _optimistic.remove(o.id));
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                'ما اتحفظش: ${e.toString().replaceFirst('Exception: ', '')}')));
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
              height: 52, child: Center(child: CircularProgressIndicator()));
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
          return const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          );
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
        final pending = mine.where((o) => o.status == 'pending').length;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (pending > 0) ...[
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: kGoldSoft,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: kGold),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.notifications_active_outlined,
                        color: Color(0xFF7A5A12)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        pending == 1
                            ? 'عندك طلب توصيل جديد مستني قبولك'
                            : 'عندك $pending طلبات توصيل جديدة مستنية قبولك',
                        style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF7A5A12)),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],
            for (final o in mine) ...[
              _orderCard(o),
              const SizedBox(height: 14),
            ],
          ],
        );
      },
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
          if (o.items.isNotEmpty)
            for (final item in o.items)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    const Icon(Icons.check_rounded, size: 18, color: kGreen),
                    const SizedBox(width: 8),
                    Expanded(
                        child: Text('${item.name} ×${item.quantity}',
                            maxLines: 2, overflow: TextOverflow.ellipsis)),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 84),
                      child: Text(money(item.lineTotal),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: const TextStyle(color: kMuted)),
                    ),
                  ],
                ),
              )
          else
            Text(o.text, style: const TextStyle(fontSize: 16, height: 1.6)),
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
          if (o.status == 'rejected')
            Text(
              '${rejectReasonLabels[o.rejectReason] ?? 'تم الرفض'} • أُغلق ولا عمولة عليه',
              style: const TextStyle(color: kRed, fontWeight: FontWeight.w700),
            ),
          if (o.delivery && o.status == 'accepted')
            FilledButton.icon(
              onPressed: _busyOrders.contains(o.id) ? null : () => _setStatus(o, 'preparing'),
              icon: const Icon(Icons.inventory_2_outlined),
              label: const Text('بدء تجهيز الطلب', maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          if (o.delivery && o.status == 'preparing')
            FilledButton.icon(
              onPressed: _busyOrders.contains(o.id) ? null : () => _setStatus(o, 'out_for_delivery'),
              icon: const Icon(Icons.delivery_dining_outlined),
              label: const Text('خرج للتوصيل', maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          if (o.delivery && o.status == 'out_for_delivery')
            FilledButton.icon(
              onPressed: _busyOrders.contains(o.id) ? null : () => _setStatus(o, 'delivered'),
              icon: const Icon(Icons.check_circle_outlined),
              label: const Text('تم التسليم للعميل', maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          if (o.status == 'delivered')
            const Text('تم تسليم الطلب ده للعميل',
                style: TextStyle(color: kGreen, fontWeight: FontWeight.w800)),
        ],
      ),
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
            child: Center(child: CircularProgressIndicator()),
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
