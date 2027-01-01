import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../api_service.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

// صفحة صاحب المحل: سهلة على أي حد. طلبات جديدة بزرارين كبار قبول/رفض،
// وإضافة منتج بصورة واسم وسعر في خطوة واحدة.
class OwnerScreen extends StatefulWidget {
  const OwnerScreen({super.key});
  @override
  State<OwnerScreen> createState() => _State();
}

class _State extends State<OwnerScreen> {
  int shopId = 1;
  late Future<List<Shop>> _shops;
  late Future<List<Order>> _orders;
  late Future<List<Product>> _products;

  @override
  void initState() {
    super.initState();
    _shops = Api.shops();
    _reload();
  }

  void _reload() {
    _orders = Api.orders();
    _products = Api.products(shopId);
  }

  Future<void> _setStatus(Order o, String status,
      {double? total, String? rejectReason}) async {
    try {
      await Api.setOrderStatus(o.id, status,
          total: total, rejectReason: rejectReason);
      if (mounted) setState(_reload);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content:
                Text(e.toString().replaceFirst('Exception: ', ''))));
      }
    }
  }

  // القبول بالسعر: بعد مكالمة العميل صاحب المحل يكتب السعر النهائي ويقبل.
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
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.fromLTRB(
            22, 22, 22, 22 + MediaQuery.of(sheetContext).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('قبول الطلب بالسعر',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            const Text('اكتب السعر النهائي اللي اتفقت عليه مع العميل',
                style: TextStyle(color: kMuted)),
            const SizedBox(height: 18),
            TextField(
              controller: price,
              autofocus: true,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                  labelText: 'السعر بالجنيه', hintText: 'مثال: 200'),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: () async {
                final value = double.tryParse(price.text.trim());
                if (value == null || value <= 0) return;
                Navigator.pop(sheetContext);
                await _setStatus(o, 'accepted', total: value);
              },
              icon: const Icon(Icons.check_rounded),
              label: const Text('قبول الطلب'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addProduct() async {
    final name = TextEditingController();
    final price = TextEditingController();
    String? imagePath;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: kCream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
              22, 22, 22, 22 + MediaQuery.of(context).viewInsets.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('منتج جديد',
                  style:
                      TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              const Text('صورة واسم وسعر، والعميل هيشوفه على طول',
                  style: TextStyle(color: kMuted)),
              const SizedBox(height: 18),
              OutlinedButton.icon(
                onPressed: () async {
                  final x = await ImagePicker().pickImage(
                      source: ImageSource.gallery,
                      imageQuality: 60,
                      maxWidth: 800);
                  // الصورة تترفع على Cloudinary من الباك إند وتتضغط هناك.
                  if (x != null) setSheet(() => imagePath = x.path);
                },
                icon: Icon(imagePath == null
                    ? Icons.add_a_photo_rounded
                    : Icons.check_circle_rounded),
                label: Text(imagePath == null ? 'اختار صورة المنتج' : 'الصورة جاهزة ✅'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: name,
                decoration: const InputDecoration(
                    labelText: 'اسم المنتج', hintText: 'مثال: سكر 1 كيلو'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: price,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                    labelText: 'السعر بالجنيه', hintText: 'مثال: 35'),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () async {
                  if (name.text.trim().isEmpty) return;
                  await Api.addProduct(shopId, name.text.trim(),
                      double.tryParse(price.text) ?? 0, imagePath);
                  if (sheetContext.mounted) Navigator.pop(sheetContext);
                  if (mounted) setState(_reload);
                },
                child: const Text('حفظ المنتج'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('صفحة صاحب المحل')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addProduct,
        backgroundColor: kGreen,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('منتج جديد',
            style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: RefreshIndicator(
        onRefresh: () async => setState(_reload),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 96),
          children: [
            _shopPicker(),
            const SizedBox(height: 22),
            const SectionTitle(
                title: 'الطلبات', subtitle: 'اقبل الطلب وبعدين حدّث حالته'),
            _orderList(),
            const SizedBox(height: 26),
            const SectionTitle(
                title: 'منتجاتك', subtitle: 'دي اللي العميل بيضغط عليها ويطلب'),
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
        if (!snap.hasData) return const SizedBox.shrink();
        return SizedBox(
          height: 48,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: snap.data!.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final shop = snap.data![i];
              return ChoiceChip(
                label: Text(shop.name),
                selected: shopId == shop.id,
                selectedColor: kGreenSoft,
                checkmarkColor: kGreen,
                onSelected: (_) => setState(() {
                  shopId = shop.id;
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
        if (snap.hasError) {
          return const EmptyState(emoji: '📡', title: 'مش قادر أوصل للسيرفر');
        }
        if (!snap.hasData) {
          return const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final mine = snap.data!.where((o) => o.shopId == shopId).toList();
        if (mine.isEmpty) {
          return const EmptyState(
              emoji: '🧾',
              title: 'لسه مفيش طلبات',
              subtitle: 'أول ما عميل يطلب هيظهر هنا على طول');
        }
        return Column(
          children: [
            for (final o in mine) ...[
              _orderCard(o),
              const SizedBox(height: 12),
            ],
          ],
        );
      },
    );
  }

  Widget _orderCard(Order o) {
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
            if (o.items.isNotEmpty)
              for (final item in o.items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      const Icon(Icons.check_rounded,
                          size: 18, color: kGreen),
                      const SizedBox(width: 8),
                      Expanded(child: Text('${item.name} ×${item.quantity}')),
                      Text(money(item.lineTotal),
                          style: const TextStyle(color: kMuted)),
                    ],
                  ),
                )
            else
              Text(o.text, style: const TextStyle(fontSize: 16)),
            if (o.note.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF1D6),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text('📝 ${o.note}'),
              ),
            ],
            const SizedBox(height: 12),
            Text('${o.customerName} • ${o.customerPhone}',
                style: const TextStyle(fontWeight: FontWeight.w700)),
            if (o.address.isNotEmpty)
              Text(o.address, style: const TextStyle(color: kMuted)),
            if (o.total != null) ...[
              const SizedBox(height: 8),
              Text('الإجمالي: ${money(o.total!)}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, color: kGreen)),
            ],
            const SizedBox(height: 16),
            if (o.status == 'pending') ...[
              OutlinedButton.icon(
                onPressed: () => launchCall(context, o.customerPhone),
                icon: const Icon(Icons.call_rounded),
                label: const Text('اتصل بالعميل'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => _acceptWithPrice(o),
                      icon: const Icon(Icons.check_rounded),
                      label: const Text('قبول بالسعر'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _setStatus(o, 'rejected',
                          rejectReason: 'not_available'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: kRed,
                        side: const BorderSide(color: kRed, width: 1.4),
                      ),
                      icon: const Icon(Icons.inventory_2_outlined),
                      label: const Text('مش متوفر'),
                    ),
                  ),
                ],
              ),
              TextButton(
                onPressed: () =>
                    _setStatus(o, 'rejected', rejectReason: 'other'),
                style: TextButton.styleFrom(foregroundColor: kRed),
                child: const Text('رفض الطلب لسبب تاني'),
              ),
            ],
            if (o.status == 'rejected')
              Text(
                '${rejectReasonLabels[o.rejectReason] ?? 'الطلب اترفض'} • الطلب مقفول ومفيش عمولة عليه',
                style: const TextStyle(color: kRed, fontWeight: FontWeight.w700),
              ),
            if (o.status == 'accepted')
              FilledButton(
                onPressed: () => _setStatus(o, 'preparing'),
                child: const Text('بدأت أحضّر الطلب'),
              ),
            if (o.status == 'preparing')
              FilledButton.icon(
                onPressed: () => _setStatus(o, 'out_for_delivery'),
                icon: const Text('🛵', style: TextStyle(fontSize: 20)),
                label: const Text('خرج للتوصيل'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _productList() {
    return FutureBuilder<List<Product>>(
      future: _products,
      builder: (context, snap) {
        if (!snap.hasData) return const SizedBox.shrink();
        if (snap.data!.isEmpty) {
          return const Text('لسه مضفتش منتجات، دوس «منتج جديد» تحت',
              style: TextStyle(color: kMuted));
        }
        return Column(
          children: [
            for (final p in snap.data!) ...[
              Card(
                child: ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  leading: ShopThumb(imageUrl: p.imageUrl, size: 52),
                  title: Text(p.name,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  trailing: Text(money(p.price),
                      style: const TextStyle(
                          color: kGreen, fontWeight: FontWeight.w800)),
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
        );
      },
    );
  }
}
