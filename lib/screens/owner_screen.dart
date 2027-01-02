import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../api_service.dart';
import '../demo_data.dart';
import '../order_map.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

// صفحة صاحب المكان: إجراءات كبيرة وواضحة.
// - صيدليات/مطاعم/سوبر ماركت: المحل يجهز، والدليفري يقبل ويستلم ويوصل.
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
  final Set<int> _busyProducts = {};
  final Map<int, String> _saveErrors = {};
  String _filter = 'all';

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
            const Text('تحديد سعر الطلب',
                style:
                    const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 7),
            const Text('اكتب سعر الحاجة من المحل، والدليفري هيستلم ويوصل',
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
                await _setStatus(o, o.status, total: value);
              },
              icon: const Icon(Icons.check_rounded),
              label: const Text('حفظ السعر',
                      maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        ),
      ),
    );
  }

  Future<void> _addProduct() => _showProductForm();

  Future<void> _showProductForm({Product? product}) async {
    final name = TextEditingController(text: product?.name ?? '');
    final price = TextEditingController(
        text: product == null ? '' : product.price.toStringAsFixed(
            product.price == product.price.roundToDouble() ? 0 : 2));
    String? imageData = product?.imageUrl;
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
              Text(product == null ? '$itemLabel جديد' : 'تعديل $itemLabel',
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
                      imageQuality: 45,
                      maxWidth: 500);
                  if (x != null) {
                    final bytes = await x.readAsBytes();
                    final ext = x.name.split('.').last.toLowerCase();
                    final mime = ext == 'png'
                        ? 'png'
                        : ext == 'webp'
                            ? 'webp'
                            : 'jpeg';
                    setSheet(() => imageData =
                        'data:image/$mime;base64,${base64Encode(bytes)}');
                  }
                },
                icon: Icon(imageData == null
                    ? Icons.add_a_photo_outlined
                    : Icons.check_circle_outlined),
                label: Text(
                    imageData == null ? 'اختيار صورة' : 'تغيير الصورة',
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
                  final parsedPrice =
                      double.tryParse(price.text.trim().replaceAll(',', '.'));
                  if (name.text.trim().length < 2 || parsedPrice == null) {
                    ScaffoldMessenger.of(sheetContext).showSnackBar(
                        const SnackBar(
                            content: Text('اكتب اسم المنتج وسعره صح')));
                    return;
                  }
                  try {
                    if (product == null) {
                      await Api.addProduct(shopId, name.text.trim(),
                          parsedPrice, imageData);
                    } else {
                      await Api.updateProduct(shopId, product.id,
                          name.text.trim(), parsedPrice, imageData);
                    }
                  } catch (e) {
                    if (sheetContext.mounted) {
                      ScaffoldMessenger.of(sheetContext).showSnackBar(SnackBar(
                          content: Text(e.toString().replaceFirst(
                              'Exception: ', 'ما اتحفظش: '))));
                    }
                    return;
                  }
                  if (sheetContext.mounted) Navigator.pop(sheetContext);
                  if (mounted) {
                    setState(() {
                      _filter = 'products';
                      _reload();
                    });
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(product == null
                            ? 'اتحفظ المنتج في صفحة المنتجات'
                            : 'اتحفظ تعديل المنتج')));
                  }
                },
                child: Text(product == null ? 'حفظ $itemLabel' : 'حفظ التعديل',
                    maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
          ),
        ),
      ),
    );
  }

  Future<void> _deleteProduct(Product product) async {
    final itemLabel = _delivery ? 'المنتج' : 'الخدمة';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('حذف $itemLabel؟'),
        content: Text('هيتشال «${product.name}» من صفحة المنتجات ومش هيظهر للعملاء.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: kRed),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _busyProducts.contains(product.id)) {
      return;
    }
    setState(() => _busyProducts.add(product.id));
    try {
      await Api.deleteProduct(shopId, product.id);
      if (!mounted) return;
      setState(() {
        _filter = 'products';
        _reload();
      });
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('اتحذف $itemLabel')));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(e.toString().replaceFirst(
                'Exception: ', 'ما اتحذفش: '))));
      }
    } finally {
      if (mounted) setState(() => _busyProducts.remove(product.id));
    }
  }

  String get _filterTitle => switch (_filter) {
        'new' => 'طلبات جديدة',
        'preparing' => 'جاري التجهيز',
        'out' => 'خرجت للتوصيل',
        'delivered' => 'تم تسليمها',
        'rejected' => 'مرفوضة',
        'products' => _delivery ? 'صفحة المنتجات' : 'صفحة الخدمات',
        'info' => 'بيانات المحل',
        _ => 'صفحة صاحب المحل',
      };

  bool get _showOrders =>
      _delivery &&
      const {'all', 'new', 'preparing', 'out', 'delivered', 'rejected'}
          .contains(_filter);
  bool get _showProducts => _filter == 'all' || _filter == 'products';
  bool get _showInfo => _filter == 'all' || _filter == 'info';

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Scaffold(
      drawer: _ownerDrawer(),
      appBar: AppBar(
        leading: Builder(
          builder: (context) => IconButton(
            tooltip: 'أقسام صفحة المحل',
            onPressed: () => Scaffold.of(context).openDrawer(),
            icon: const Icon(Icons.menu_rounded),
          ),
        ),
        title: Text(_filterTitle,
            maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      floatingActionButton: _filter == 'products' || _filter == 'all'
          ? FloatingActionButton.extended(
              onPressed: _addProduct,
              backgroundColor: kGreen,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: Text(_delivery ? 'منتج جديد' : 'خدمة جديدة',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800)),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: () async => setState(_reload),
        child: ListView(
          padding: EdgeInsets.fromLTRB(
              width < 360 ? 12 : 16, 12, width < 360 ? 12 : 16, 104),
          children: [
            if (_filter == 'all') ...[
              _productsShortcut(),
              const SizedBox(height: 14),
            ],
            if (_showInfo) ...[
              _shopPicker(),
              const SizedBox(height: 14),
              _shopInfoCard(),
              const SizedBox(height: 18),
            ],
            if (_showOrders) ...[
              const SectionTitle(
                title: 'طلبات التوصيل اللي جاتلك',
                subtitle:
                    'اختار القسم من القائمة الجانبية، والطلبات بتتحدث لوحدها',
              ),
              _orderList(),
              const SizedBox(height: 18),
            ] else if (!_delivery && _filter == 'all') ...[
              const SectionTitle(
                title: 'دليل فقط',
                subtitle:
                    'مكانك يظهر للعملاء بالتفاصيل والتقييمات، والتواصل مكالمة أو واتساب',
              ),
              const SizedBox(height: 18),
            ],
            if (_showProducts) ...[
              SectionTitle(
                title: _delivery ? 'صفحة المنتجات' : 'صفحة الخدمات',
                subtitle: _delivery
                    ? 'كل منتجاتك اللي ضفتها هنا، عدّل أو احذف أي منتج'
                    : 'كل خدماتك اللي ضفتها هنا، عدّل أو احذف أي خدمة',
              ),
              FilledButton.icon(
                onPressed: _addProduct,
                icon: const Icon(Icons.add_rounded),
                label: Text(_delivery ? 'إضافة منتج جديد' : 'إضافة خدمة جديدة'),
              ),
              const SizedBox(height: 12),
              _productList(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _productsShortcut() {
    return FutureBuilder<List<Product>>(
      future: _products,
      builder: (context, snap) {
        final count = snap.data?.length;
        return Material(
          color: kGreenDeep,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => setState(() => _filter = 'products'),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(Icons.shopping_bag_rounded,
                        color: Colors.white, size: 28),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_delivery ? 'صفحة المنتجات' : 'صفحة الخدمات',
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w900)),
                        const SizedBox(height: 3),
                        Text(
                          count == null
                              ? 'شوف اللي ضفته وعدّل أو احذف'
                              : '$count ${_delivery ? 'منتج' : 'خدمة'} • شوف وعدّل واحذف',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: kMint, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_left_rounded,
                      color: Colors.white, size: 30),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _ownerDrawer() {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final drawerWidth = screenWidth < 360 ? screenWidth * 0.86 : 320.0;
    return Drawer(
      width: drawerWidth,
      backgroundColor: kCream,
      child: SafeArea(
        child: FutureBuilder<List<Order>>(
          future: _orders,
          builder: (context, orderSnap) {
            final orders = (orderSnap.data ?? const <Order>[])
                .where((o) => o.shopId == shopId && o.delivery)
                .map((o) => _optimistic[o.id] ?? o)
                .toList();
            int count(bool Function(Order) test) =>
                orders.where(test).length;
            return FutureBuilder<List<Product>>(
              future: _products,
              builder: (context, productSnap) {
                final items = <({
                  String key,
                  String title,
                  String subtitle,
                  IconData icon,
                  int? badge,
                })>[
                  (
                    key: 'all',
                    title: 'كل الصفحة',
                    subtitle: 'الطلبات والمنتجات والبيانات',
                    icon: Icons.dashboard_outlined,
                    badge: null,
                  ),
                  if (_delivery) ...[
                    (
                      key: 'new',
                      title: 'طلبات جديدة',
                      subtitle: 'مستنية دليفري يقبلها',
                      icon: Icons.notifications_active_outlined,
                      badge: count((o) => o.status == 'pending'),
                    ),
                    (
                      key: 'preparing',
                      title: 'جاري التجهيز',
                      subtitle: 'الدليفري جاي يستلم',
                      icon: Icons.inventory_2_outlined,
                      badge: count((o) =>
                          o.status == 'accepted' ||
                          o.status == 'preparing'),
                    ),
                    (
                      key: 'out',
            title: 'خرجت للتوصيل',
                      subtitle: 'في الطريق للعميل',
                      icon: Icons.delivery_dining_outlined,
                      badge: count((o) => o.status == 'out_for_delivery'),
                    ),
                    (
                      key: 'delivered',
            title: 'تم تسليمها',
                      subtitle: 'طلبات خلصت',
                      icon: Icons.check_circle_outlined,
                      badge: count((o) => o.status == 'delivered'),
                    ),
                    (
                      key: 'rejected',
                      title: 'مرفوضة',
                      subtitle: 'غير متوفرة أو مرفوضة',
                      icon: Icons.cancel_outlined,
                      badge: count((o) => o.status == 'rejected'),
                    ),
                  ],
                  (
                    key: 'products',
                    title: _delivery ? 'صفحة المنتجات' : 'صفحة الخدمات',
                    subtitle: _delivery
                        ? 'كل منتجاتك: إضافة وتعديل وحذف'
                        : 'خدماتك المعروضة في الدليل',
                    icon: Icons.shopping_bag_outlined,
                    badge: productSnap.data?.length,
                  ),
                  (
                    key: 'info',
                    title: 'بيانات المحل',
                    subtitle: 'الاسم والتليفون والمنطقة',
                    icon: Icons.storefront_outlined,
                    badge: null,
                  ),
                ];
                return ListView(
                  padding: const EdgeInsets.fromLTRB(14, 16, 14, 24),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: kGreenDeep,
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: const Icon(Icons.storefront_rounded,
                                color: Colors.white, size: 26),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(currentShop?.name ?? 'محلك',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 17,
                                        fontWeight: FontWeight.w900)),
                                const SizedBox(height: 3),
                                Text(
                                    _delivery
                                        ? 'إدارة الطلبات والتوصيل'
                                        : 'إدارة بيانات الدليل',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        color: kMint,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    for (final item in items) ...[
                      _drawerItem(item),
                      const SizedBox(height: 8),
                    ],
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _drawerItem(
      ({String key, String title, String subtitle, IconData icon, int? badge})
          item) {
    final selected = _filter == item.key;
    return Material(
      color: selected ? kGreenSoft : Colors.white,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        borderRadius: BorderRadius.circular(17),
        onTap: () {
          setState(() => _filter = item.key);
          Navigator.of(context).pop();
        },
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            border: Border.all(
                color: selected ? kGreen.withValues(alpha: 0.45) : kLine),
          ),
          child: Row(
            children: [
              Icon(item.icon,
                  color: selected ? kGreenDark : kMuted, size: 24),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w900,
                            color: selected ? kGreenDark : kInk)),
                    Text(item.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12,
                            color: kMuted,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              if (item.badge != null) ...[
                const SizedBox(width: 8),
                Container(
                  constraints: const BoxConstraints(minWidth: 32),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: selected ? kGreen : kSand,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text('${item.badge}',
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      style: TextStyle(
                          color: selected ? Colors.white : kGreenDark,
                          fontWeight: FontWeight.w900)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _shopInfoCard() {
    final shop = currentShop;
    if (shop == null) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: kLine),
        boxShadow: kShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle(
            title: 'بيانات المحل',
            subtitle: 'البيانات اللي بتظهر للعملاء',
          ),
          _infoRow(Icons.storefront_outlined, shop.name),
          if (shop.description.isNotEmpty) ...[
            const SizedBox(height: 8),
            _infoRow(Icons.description_outlined, shop.description),
          ],
          if (shop.phone.isNotEmpty) ...[
            const SizedBox(height: 8),
            _infoRow(Icons.phone_outlined, shop.phone),
          ],
          if (shop.area.isNotEmpty) ...[
            const SizedBox(height: 8),
            _infoRow(Icons.location_on_outlined, shop.area),
          ],
          const SizedBox(height: 8),
          _infoRow(
            shop.delivery
                ? Icons.delivery_dining_outlined
                : Icons.menu_book_outlined,
            shop.delivery ? 'محل توصيل' : 'دليل فقط: مكالمة أو واتساب',
          ),
          const SizedBox(height: 8),
          _infoRow(
            shop.isOpen ? Icons.check_circle_outlined : Icons.schedule_outlined,
            shop.isOpen
                ? 'مفتوح دلوقتي • ${shop.hoursLabel}'
                : 'مقفل دلوقتي • مواعيدك ${shop.hoursLabel}',
          ),
          const SizedBox(height: 14),
          _hoursEditor(shop),
          if (shop.ratingCount > 0) ...[
            const SizedBox(height: 8),
            _infoRow(Icons.star_outline_rounded,
                'التقييم ${shop.rating.toStringAsFixed(1)} من ${shop.ratingCount} تقييم'),
          ],
        ],
      ),
    );
  }

  Future<void> _pickShopTime(Shop shop, {required bool opening}) async {
    final raw = opening ? shop.openingTime : shop.closingTime;
    final parts = raw.split(':');
    final initial = TimeOfDay(
      hour: int.tryParse(parts.first) ?? 9,
      minute: parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0,
    );
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null || !mounted) return;
    final value =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    try {
      final updated = await Api.updateShopHours(
        shop.id,
        openingTime: opening ? value : null,
        closingTime: opening ? null : value,
      );
      if (!mounted) return;
      setState(() {
        currentShop = updated;
        _shops = Api.shops();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('مواعيد المحل بقت ${updated.hoursLabel}')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  Future<void> _toggleManualOpen(Shop shop, bool value) async {
    try {
      final updated = await Api.updateShopHours(shop.id, manualOpen: value);
      if (!mounted) return;
      setState(() {
        currentShop = updated;
        _shops = Api.shops();
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  Widget _hoursEditor(Shop shop) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: kCream,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: kLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('مواعيد المحل',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          const SizedBox(height: 4),
          const Text('العميل ما يقدرش يطلب والمحل قافل. لو الفتح والقفل زي بعض يبقى 24 ساعة.',
              style: TextStyle(color: kMuted, height: 1.5, fontSize: 12.5)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pickShopTime(shop, opening: true),
                  icon: const Icon(Icons.schedule_outlined),
                  label: Text('بيفتح ${shop.openingTime}',
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pickShopTime(shop, opening: false),
                  icon: const Icon(Icons.schedule_outlined),
                  label: Text('بيقفل ${shop.closingTime}',
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('المحل شغال يدويًا',
                style: TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text(shop.manualOpen
                ? 'المواعيد هي اللي بتفتح وتقفل الطلبات'
                : 'مقفول يدويًا، مفيش طلبات حتى لو في المواعيد'),
            value: shop.manualOpen,
            onChanged: (value) => _toggleManualOpen(shop, value),
          ),
        ],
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
          String key,
          String title,
          String subtitle,
          IconData icon,
          Color color,
          Color soft,
          List<Order> orders,
        })>[
          (
            key: 'new',
            title: 'طلبات جديدة مستنية دليفري',
            subtitle: 'جهز الحاجة، وأول دليفري يقبل هييجي يستلم',
            icon: Icons.notifications_active_outlined,
            color: const Color(0xFF7A5A12),
            soft: kGoldSoft,
            orders: mine.where((o) => o.status == 'pending').toList(),
          ),
          (
            key: 'preparing',
            title: 'الدليفري قبل وجاي يستلم',
            subtitle: 'جهّز الطلب وسلمه للدليفري',
            icon: Icons.inventory_2_outlined,
            color: kGreenDark,
            soft: kGreenSoft,
            orders: mine
                .where((o) =>
                    o.status == 'accepted' || o.status == 'preparing')
                .toList(),
          ),
          (
            key: 'out',
            title: 'خرجت للتوصيل',
            subtitle: 'في الطريق للعميل دلوقتي',
            icon: Icons.delivery_dining_outlined,
            color: kEmerald,
            soft: kMintSoft,
            orders:
                mine.where((o) => o.status == 'out_for_delivery').toList(),
          ),
          (
            key: 'delivered',
            title: 'تم تسليمها',
            subtitle: 'طلبات خلصت ووصلت للعميل',
            icon: Icons.check_circle_outlined,
            color: kGreen,
            soft: kGreenSoft,
            orders: mine.where((o) => o.status == 'delivered').toList(),
          ),
          (
            key: 'rejected',
            title: 'مرفوضة / غير متوفرة',
            subtitle: 'طلبات اتقفلت ومفيش عليها عمولة',
            icon: Icons.cancel_outlined,
            color: kRed,
            soft: const Color(0xFFF9E3E0),
            orders: mine.where((o) => o.status == 'rejected').toList(),
          ),
        ];
        final visibleSections = sections
            .where((section) =>
                (_filter == 'all' || _filter == section.key) &&
                section.orders.isNotEmpty)
            .toList();
        if (visibleSections.isEmpty) {
          return EmptyState(
            icon: Icons.inbox_outlined,
            title: 'مفيش طلبات في القسم ده',
            subtitle: 'لما ييجي طلب في الحالة دي هيظهر هنا على طول',
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final section in visibleSections) ...[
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
          if (o.hasDriver) ...[
            _infoRow(Icons.delivery_dining_outlined,
                'الدليفري: ${o.deliveryName} • ${o.deliveryPhone}'),
            const SizedBox(height: 12),
          ],
          if (['pending', 'accepted', 'preparing'].contains(o.status)) ...[
            Row(
              children: [
                Expanded(
                  child: CallButton(
                    label: 'الاتصال بالعميل',
                    phone: o.customerPhone,
                    filled: false,
                  ),
                ),
                if (o.hasDriver && o.deliveryPhone.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: CallButton(
                      label: 'كلم الدليفري',
                      phone: o.deliveryPhone,
                      filled: false,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                if (o.total == null) ...[
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _busyOrders.contains(o.id)
                          ? null
                          : () => _acceptWithPrice(o),
                      icon: const Icon(Icons.payments_outlined),
                      label: const Text('حدد السعر',
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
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
                    label: const Text('غير متوفر',
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
              ],
            ),
            if (o.status == 'pending')
              const Padding(
                padding: EdgeInsets.only(top: 9),
                child: Text(
                  'جهز الحاجة، الطلب ظاهر للدليفري وأول واحد يقبله هييجي يستلم.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: kMuted, height: 1.5),
                ),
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
          if (o.delivery && o.status == 'out_for_delivery')
            const Text('الدليفري استلم الطلب وطالع للعميل',
                style: TextStyle(color: kGreenDark, fontWeight: FontWeight.w800)),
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
        if (snap.hasError) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'مش قادرين نجيب ${_delivery ? 'المنتجات' : 'الخدمات'} دلوقتي',
                style: const TextStyle(color: kRed, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => setState(_reload),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('جرّب تاني'),
              ),
            ],
          );
        }
        if (!snap.hasData) {
          return Padding(
            padding: const EdgeInsets.all(24),
            child: SkeletonList(
                message: 'بنجيب ${_delivery ? 'منتجاتك' : 'خدماتك'}...'),
          );
        }
        if (snap.data!.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: kLine),
            ),
            child: Text(
              _delivery
                  ? 'لسه ما ضفتش منتجات. اضغط «إضافة منتج جديد» وهيظهر هنا في صفحة المنتجات.'
                  : 'لسه ما ضفتش خدمات. اضغط «إضافة خدمة جديدة» وهتظهر هنا في صفحة الخدمات.',
              style: const TextStyle(color: kMuted, height: 1.6),
            ),
          );
        }
        return Column(
          children: [
            for (final product in snap.data!) ...[
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: kLine),
                ),
                padding: const EdgeInsets.all(13),
                child: Column(
                  children: [
                    Row(
                      children: [
                        ShopThumb(
                          imageUrl: product.imageUrl,
                          icon: _delivery
                              ? Icons.shopping_bag_outlined
                              : Icons.storefront_outlined,
                          size: 54,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(product.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w800)),
                        ),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 84),
                          child: Text(money(product.price),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.end,
                              style: const TextStyle(
                                  color: kGreen, fontWeight: FontWeight.w900)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 11),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _busyProducts.contains(product.id)
                                ? null
                                : () => _showProductForm(product: product),
                            icon: const Icon(Icons.edit_outlined, size: 19),
                            label: const Text('تعديل'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _busyProducts.contains(product.id)
                                ? null
                                : () => _deleteProduct(product),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: kRed,
                              side: const BorderSide(color: kRed),
                            ),
                            icon: _busyProducts.contains(product.id)
                                ? const InlineLoader(size: 18)
                                : const Icon(Icons.delete_outline_rounded,
                                    size: 19),
                            label: Text(_busyProducts.contains(product.id)
                                ? 'بيتحذف...'
                                : 'حذف'),
                          ),
                        ),
                      ],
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
