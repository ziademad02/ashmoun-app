import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import '../location_service.dart';
import '../api_service.dart';
import '../geofence.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'location_picker_screen.dart';
import 'tracking_screen.dart';

// تأكيد طلب التوصيل فقط (صيدليات/مطاعم/سوبر ماركت).
// أماكن الدليل لا تصل هنا: تفاصيل وتقييمات ومكالمة/واتساب فقط.
class WriteOrderScreen extends StatefulWidget {
  final Shop shop;
  final List<({Product product, int quantity})> selected;
  final String initialNote;
  final String initialAddress;
  const WriteOrderScreen({
    super.key,
    required this.shop,
    this.selected = const [],
    this.initialNote = '',
    this.initialAddress = '',
  });

  @override
  State<WriteOrderScreen> createState() => _State();
}

class _State extends State<WriteOrderScreen> {
  final name = TextEditingController();
  final phone = TextEditingController();
  final address = TextEditingController();
  final note = TextEditingController();
  bool busy = false;
  double? customerLat;
  double? customerLng;
  bool locating = false;
  String? locationName;
  bool resolvingPlace = false;
  double? locationAccuracy;
  String? _autoAddress;
  bool _addressEdited = false;
  String? _locationError;

  bool get _delivery => widget.shop.delivery;

  double get _total => widget.selected
      .fold(0.0, (a, e) => a + e.product.price * e.quantity);

  late final int? _accountId = Api.currentUser.value?.id;

  void _onAccountChanged() {
    if (!mounted || Api.currentUser.value?.id == _accountId) return;
    setState(() {
      name.clear();
      phone.clear();
      address.clear();
      note.clear();
      customerLat = null;
      customerLng = null;
      locationName = null;
    });
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  void initState() {
    super.initState();
    Api.currentUser.addListener(_onAccountChanged);
    final user = Api.currentUser.value;
    if (user != null) {
      name.text = user.name;
      phone.text = user.phone;
    }
    note.text = widget.initialNote;
    address.text = widget.initialAddress;
    address.addListener(() {
      if (address.text != _autoAddress) _addressEdited = true;
    });
    // العنوان يتملى لوحده من GPS أول ما الشاشة تفتح، والعميل يقدر يعدله.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && customerLat == null) _locateGps(auto: true);
    });
  }

  @override
  void dispose() {
    Api.currentUser.removeListener(_onAccountChanged);
    name.dispose();
    phone.dispose();
    address.dispose();
    note.dispose();
    super.dispose();
  }

  Future<void> send() async {
    if (Api.currentUser.value?.id != _accountId) {
      _onAccountChanged();
      return;
    }
    if (name.text.trim().isEmpty || phone.text.trim().isEmpty) {
      _msg('اكتب اسمك ورقم موبايلك');
      return;
    }
    if (widget.selected.isEmpty && note.text.trim().isEmpty) {
      _msg('اختر منتجًا أو اكتب طلبك في الملحوظة');
      return;
    }
    if (!widget.shop.isOpen) {
      _msg('المحل قافل دلوقتي، مواعيده ${widget.shop.hoursLabel}');
      return;
    }
    final locationError = ashmounLocationError(customerLat, customerLng);
    if (locationError != null) {
      setState(() => _locationError = locationError);
      _msg(locationError);
      return;
    }
    if (!LocationService.isDetailedAddress(address.text) &&
        LocationService.isDetailedAddress(locationName)) {
      // GPS جاب الشارع والخانة فيها «أشمون» بس: الشارع هو العنوان.
      address.text = locationName!.trim();
    }
    if (!LocationService.isDetailedAddress(address.text)) {
      _msg('اكتب الشارع أو المنطقة أو علامة مميزة، «أشمون» لوحدها مش كفاية عشان الدليفري يوصلك');
      return;
    }
    setState(() => busy = true);
    try {
      final order = await Api.createOrder({
        'shopId': widget.shop.id,
        'customerName': name.text.trim(),
        'customerPhone': phone.text.trim(),
        'address': address.text.trim(),
        if (locationName != null) 'locationName': locationName,
        if (customerLat != null) 'customerLat': customerLat,
        if (customerLng != null) 'customerLng': customerLng,
        'items': widget.selected
            .map((e) => {'productId': e.product.id, 'quantity': e.quantity})
            .toList(),
        'note': note.text.trim(),
      });
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
              builder: (_) =>
                  TrackingScreen(orderId: order.id, shop: widget.shop)),
        );
      }
    } catch (e) {
      _msg(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _msg(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  void _setPoint(LatLng point, {String? placeName, double? accuracy}) {
    setState(() {
      customerLat = point.latitude;
      customerLng = point.longitude;
      locationAccuracy = accuracy;
      _locationError = ashmounLocationError(point.latitude, point.longitude);
      if (placeName != null) locationName = placeName;
    });
    if (_locationError != null) _msg(_locationError!);
    if (placeName != null) _applyAutoAddress(placeName);
    if (placeName == null) _resolvePlace(point);
  }

  // العنوان التلقائي يتحدث مع كل تحديد أدق، بس ما نمسحش عنوان كتبه العميل.
  void _applyAutoAddress(String name) {
    // ما نملاش الخانة بعنوان عام؛ العميل يكتب الشارع/علامة بنفسه.
    if (!LocationService.isDetailedAddress(name)) {
      if (address.text == _autoAddress) address.clear();
      return;
    }
    if (!_addressEdited || address.text.trim().isEmpty || address.text == _autoAddress) {
      _autoAddress = name;
      address.text = name;
      address.selection = TextSelection.collapsed(offset: address.text.length);
    }
  }

  // اسم المكان من OpenStreetMap، ويتحط في خانة العنوان لو فاضية.
  Future<void> _resolvePlace(LatLng point) async {
    setState(() => resolvingPlace = true);
    final name = await LocationService.resolvePlaceName(point);
    if (!mounted) return;
    setState(() {
      resolvingPlace = false;
      // لو العميل حرّك النقطة تاني ما نكتبش اسم النقطة القديمة.
      if (customerLat == point.latitude && customerLng == point.longitude) {
        locationName = name;
        _applyAutoAddress(name);
      }
    });
  }

  // GPS: صلاحية + موقع حالي. لو اترفضت نشرح ونعرض البدائل.
  Future<void> _locateGps({bool auto = false}) async {
    setState(() => locating = true);
    final result = await LocationService.currentPosition();
    if (!mounted) return;
    setState(() => locating = false);
    if (result.ok) {
      _setPoint(result.point!,
          placeName: result.placeName, accuracy: result.accuracy);
      if (!auto) {
        _msg('تم تحديد موقعك: ${result.placeName ?? ''}'
            '${result.accuracy == null ? '' : ' (دقة ±${result.accuracy!.round()} متر)'}');
      }
      return;
    }
    if (auto) return; // من غير إزعاج: العميل يقدر يضغط GPS أو الخريطة بنفسه.
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تحديد الموقع'),
        content: Text(result.error ?? 'مش قادرين نحدد موقعك',
            style: const TextStyle(height: 1.6)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('إلغاء'),
          ),
          if (result.canOpenSettings || result.serviceDisabled)
            TextButton(
              onPressed: () async {
                Navigator.pop(dialogContext);
                if (result.serviceDisabled) {
                  await LocationService.openLocationSettings();
                } else {
                  await LocationService.openAppSettings();
                }
              },
              child: const Text('افتح الإعدادات'),
            ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              _pickOnMap();
            },
            child: const Text('اختر من الخريطة'),
          ),
        ],
      ),
    );
  }

  // بديل GPS: العميل يضغط على مكان بيته في الخريطة.
  Future<void> _pickOnMap() async {
    final initial = (customerLat != null && customerLng != null)
        ? LatLng(customerLat!, customerLng!)
        : LatLng(widget.shop.lat, widget.shop.lng);
    final picked =
        await Navigator.push<({LatLng point, String? placeName, double? accuracy})>(
      context,
      MaterialPageRoute(
        builder: (_) => LocationPickerScreen(initial: initial),
      ),
    );
    if (picked != null && mounted) {
      _setPoint(picked.point,
          placeName: picked.placeName, accuracy: picked.accuracy);
      if (picked.placeName == null) {
        _msg('تم اختيار موقعك من الخريطة، بنجيب اسم المكان...');
      }
    }
  }

  // خانة عربية مضمونة: اتجاه RTL ومحاذاة يمين وكيبورد نصي.
  Widget _field({
    required TextEditingController controller,
    required String label,
    String? hint,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
  }) {
    return TextField(
      controller: controller,
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.right,
      // Flutter requires TextInputType.multiline when a multiline field
      // uses TextInputAction.newline; TextInputType.text asserts.
      keyboardType:
          maxLines > 1 ? TextInputType.multiline : keyboardType,
      textInputAction:
          maxLines > 1 ? TextInputAction.newline : TextInputAction.next,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon, color: kGreen),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shop = widget.shop;
    if (!_delivery) {
      return Scaffold(
        appBar: AppBar(
            title: Text(shop.name,
                maxLines: 1, overflow: TextOverflow.ellipsis)),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 32),
          children: [
            const EmptyState(
              icon: Icons.storefront_outlined,
              title: 'دليل فقط',
              subtitle: 'المكان ده للعرض والتواصل فقط، مفيهوش طلب ولا حجز',
            ),
            const SizedBox(height: 20),
            Row(children: [
              Expanded(child: CallButton(label: 'اتصال', phone: shop.phone)),
              const SizedBox(width: 12),
              Expanded(child: WhatsAppButton(phone: shop.phone)),
            ]),
          ],
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('آخر خطوة'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 34),
        children: [
          _shopSummary(shop),
          const SizedBox(height: 18),
          if (widget.selected.isNotEmpty) ...[
            const SectionTitle(title: 'مراجعة طلبك'),
            _selectedCard(),
            const SizedBox(height: 18),
          ],
          const SectionTitle(title: 'بيانات التواصل'),
          _field(
            controller: name,
            label: 'الاسم',
            icon: Icons.person_outlined,
          ),
          const SizedBox(height: 13),
          _field(
            controller: phone,
            label: 'رقم الموبايل',
            icon: Icons.phone_outlined,
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: 13),
          _field(
            controller: address,
            label: 'عنوان التوصيل في أشمون',
            hint: 'بيتملى من موقعك، وتقدر تعدله وتزود علامة مميزة',
            icon: Icons.location_on_outlined,
          ),
          const SizedBox(height: 13),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: locating ? null : _locateGps,
                  icon: locating
                      ? const InlineLoader(color: kGreen, size: 19)
                      : Icon(customerLat == null
                          ? Icons.my_location_outlined
                          : Icons.check_circle_outlined),
                  label: Text(
                    locating ? 'جاري التحديد...' : 'موقعي GPS',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickOnMap,
                  icon: const Icon(Icons.map_outlined),
                  label: const Text('اختر من الخريطة',
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 400),
            child: Text(
              _locationError != null
                  ? _locationError!
                  : customerLat == null
                  ? 'بنحدد موقعك عشان العنوان يتملى لوحده ونتأكد إنه داخل أشمون. لو GPS مش شغال اختر مكانك من الخريطة.'
                  : resolvingPlace
                      ? 'بنجيب اسم مكانك من الخريطة...'
                      : LocationService.isDetailedAddress(locationName)
                          ? 'موقعك: $locationName${locationAccuracy == null ? '' : ' (دقة ±${locationAccuracy!.round()} متر)'} وهيتحفظ مع الطلب.${(locationAccuracy ?? 0) > 100 ? ' الدقة ضعيفة، اختر مكانك من الخريطة أدق.' : ''}'
                          : 'حددنا موقعك على الخريطة، اكتب الشارع أو علامة مميزة في العنوان عشان الدليفري يوصلك.',
              key: ValueKey('$customerLat-$locationName-$resolvingPlace-$_locationError'),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _locationError != null ? kRed : customerLat == null ? kMuted : kGreenDark,
                fontSize: 13,
                height: 1.55,
                fontWeight:
                    customerLat == null ? FontWeight.w500 : FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 18),
          SectionTitle(
            title: widget.selected.isEmpty ? 'اكتب طلبك' : 'إضافة أخرى؟ (اختياري)',
            subtitle: widget.selected.isEmpty
                ? null
                : 'أي منتج غير موجود في القائمة اكتبه هنا',
          ),
          _field(
            controller: note,
            label: 'تفاصيل الطلب',
            hint: 'مثال: وأريد خبزًا بلديًا إن كان متوفرًا',
            icon: Icons.edit_note_outlined,
            maxLines: 3,
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: busy ? null : send,
            icon: busy
                ? const InlineLoader(size: 21)
                : const Icon(Icons.send_outlined),
            label: Text(busy ? 'جاري الإرسال...' : 'ابعت الطلب دلوقتي',
                    maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          const SizedBox(height: 12),
          Text(
            'بعد ما تبعت، الطلب هيظهر للدليفري وأول واحد يقبله هيروح المحل يستلمه ويوصله ليك.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: kMuted, fontSize: 13.5, height: 1.6),
          ),
        ],
      ),
    );
  }

  Widget _shopSummary(Shop shop) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: kGreenDeep,
        borderRadius: BorderRadius.circular(24),
        boxShadow: kShadow,
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: Colors.white12,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white24),
            ),
            child: Icon(
              Icons.delivery_dining_outlined,
              color: kGoldSoft,
              size: 27,
            ),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(shop.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(
                  'طلب توصيل${shop.etaMinutes == null ? '' : ' • ${shop.etaMinutes} دقيقة تقريبًا'}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, height: 1.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _selectedCard() {
    final fee = widget.shop.deliveryFee ?? 0;
    return Container(
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: kLine),
        boxShadow: kShadow,
      ),
      child: Column(
        children: [
          for (final e in widget.selected)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                children: [
                  ShopThumb(
                    imageUrl: e.product.imageUrl,
                    icon: Icons.shopping_bag_outlined,
                    size: 54,
                    radius: 14,
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(e.product.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style:
                                const TextStyle(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 3),
                        Text('${money(e.product.price)} × ${e.quantity}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: kMuted, fontSize: 13)),
                      ],
                    ),
                  ),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 84),
                    child: Text(money(e.product.price * e.quantity),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
          const Divider(),
          const SizedBox(height: 12),
          _totalRow('المجموع الفرعي', money(_total)),
          const SizedBox(height: 8),
          _totalRow('رسوم التوصيل', fee == 0 ? 'حسب المحل' : money(fee)),
          const SizedBox(height: 12),
          Row(
            children: [
              const Expanded(
                child: Text('الإجمالي',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              ),
              Flexible(
                child: Text(money(_total + fee),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: kGreen)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: kMintSoft,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: kMint),
            ),
            child: Row(
              children: [
                const Icon(Icons.payments_outlined, color: kGreen, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'طريقة الدفع: نقدًا عند الاستلام',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                const Icon(Icons.check_circle_rounded,
                    color: kEmerald, size: 21),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _totalRow(String label, String value) {
    return Row(
      children: [
        Expanded(
            child: Text(label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: kMuted))),
        Flexible(
            child: Text(value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: const TextStyle(fontWeight: FontWeight.w600))),
      ],
    );
  }
}
