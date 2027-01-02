import 'package:flutter/material.dart';
import '../api_service.dart';
import '../search_util.dart';
import '../theme.dart';
import '../widgets.dart';
import '../ui_theme.dart';

// لوحة إدارة المنصة كاملة وسهلة: ملخص وإيرادات وعمولة وحالات،
// وطلبات وتوصيل لكل محل ولكل صاحب محل، ومحلات ومنتجات ومستخدمين،
// مع بحث وفلاتر. كلها من /admin/overview (أو حساب محلي لو وقع).
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});
  @override
  State<AdminScreen> createState() => _State();
}

class _State extends State<AdminScreen> {
  late Future<Map<String, dynamic>> _overview;
  String section = 'orders'; // orders | shops | delivery | owners | products | users
  String roleFilter = 'all';
  String statusFilter = 'all';
  String query = '';
  final Set<int> _busyProducts = {};
  bool _themeBusy = false;
  final _search = TextEditingController();

  static const _sections = [
    ('orders', 'الطلبات', Icons.receipt_long_outlined),
    ('shops', 'المحلات', Icons.storefront_outlined),
    ('delivery', 'الدليفري', Icons.delivery_dining_outlined),
    ('owners', 'أصحاب المحلات', Icons.person_outline_rounded),
    ('products', 'صفحة المنتجات', Icons.shopping_bag_outlined),
    ('users', 'الحسابات', Icons.people_outline_rounded),
  ];
  static const _statuses = [
    ('all', 'الكل'),
    ('pending', 'جديد'),
    ('accepted', 'مقبول'),
    ('preparing', 'بيتجهز'),
    ('out_for_delivery', 'خرج للتوصيل'),
    ('delivered', 'اتسلم'),
    ('rejected', 'مرفوض'),
  ];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _overview = Api.adminOverview();
    Api.fetchUiTheme();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  // helpers للبيانات الديناميكية
  static List<Map<String, dynamic>> _list(dynamic v) => ((v ?? []) as List)
      .map((e) => (e as Map).cast<String, dynamic>())
      .toList();
  static Map<String, dynamic> _map(dynamic v) =>
      ((v ?? {}) as Map).cast<String, dynamic>();
  static double _num(dynamic v) => (v as num?)?.toDouble() ?? 0;
  static String _str(dynamic v) => v?.toString() ?? '';
  bool _match(String text) => query.isEmpty || matchesQuery(query, text);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('لوحة الإدارة')),
      body: RefreshIndicator(
        onRefresh: () async => setState(_reload),
        child: FutureBuilder<Map<String, dynamic>>(
          future: _overview,
          builder: (context, snap) {
            if (!snap.hasData) {
              return const SkeletonList(message: 'بنجيب لوحة الإدارة...');
            }
            final data = snap.data!;
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                _heading('شكل التطبيق', 'ثيم من السيرفر لكل العملاء من غير تحديث'),
                const SizedBox(height: 10),
                _uiThemeCard(),
                const SizedBox(height: 20),
                _heading('إنشاء سريع', 'اعمل حساب أو محل أو منتج من مكان واحد'),
                const SizedBox(height: 10),
                _createActions(data),
                const SizedBox(height: 20),
                _heading('ملخص المنصة', 'أهم الأرقام وحالات الطلبات'),
                const SizedBox(height: 10),
                _stats(_map(data['summary'])),
                const SizedBox(height: 12),
                _statusRow(_map(data['statusCounts'])),
                const SizedBox(height: 20),
                _heading('الأقسام', 'طلبات ومحلات وصفحة المنتجات ودليفري وحسابات'),
                const SizedBox(height: 10),
                _searchField(),
                const SizedBox(height: 12),
                _sectionChips(),
                const SizedBox(height: 14),
                ..._sectionBody(data),
              ],
            );
          },
        ),
      ),
    );
  }


  // تبديل ثيم التطبيق من السيرفر: عادي (الافتراضي البسيط) / تلقائي
  // حسب التاريخ / كريسماس / رمضان / عيد. بيطبق على كل العملاء عند فتح
  // التطبيق أو تحديث الرئيسية، من غير APK جديد.
  Widget _uiThemeCard() {
    return ValueListenableBuilder<ServerUiTheme>(
      valueListenable: Api.uiTheme,
      builder: (context, theme, _) {
        const options = [
          ('normal', 'العادي', Icons.home_outlined),
          ('auto', 'تلقائي', Icons.calendar_month_outlined),
          ('christmas', 'الكريسماس', Icons.park_outlined),
          ('ramadan', 'رمضان', Icons.lightbulb_outline_rounded),
          ('eid', 'العيد', Icons.celebration_outlined),
        ];
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: kLine),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Icon(Icons.palette_outlined, color: theme.primary, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'الشكل الحالي: ${theme.name}'
                    '${theme.mode == 'auto' ? ' (تلقائي حسب التاريخ)' : ''}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w900),
                  ),
                ),
                if (_themeBusy)
                  const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2.4)),
              ]),
              const SizedBox(height: 4),
              const Text(
                'التلقائي: كريسماس من 20 ديسمبر ل7 يناير، ورمضان في شهر رمضان وآخر أسبوع من شعبان، والعيد في الفطر والأضحى.',
                style: TextStyle(color: kMuted, fontSize: 12.5, height: 1.5),
              ),
              if (theme.isSeasonal) ...[
                const SizedBox(height: 8),
                Row(children: [
                  SizedBox(
                      width: 72,
                      height: 72,
                      child: SeasonalLottie(theme: theme, size: 72)),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'معاينة الأنيميشن اللي العميل هيشوفه في البانر، مع زينة متحركة حوالين الشاشة.',
                      style: TextStyle(color: kMuted, fontSize: 12.5, height: 1.5),
                    ),
                  ),
                ]),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (value, label, icon) in options)
                    ChoiceChip(
                      avatar: Icon(icon,
                          size: 17,
                          color: theme.mode == value
                              ? theme.primary
                              : kMuted),
                      label: Text(label,
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                      selected: theme.mode == value,
                      showCheckmark: false,
                      onSelected: _themeBusy
                          ? null
                          : (_) => _setUiTheme(value, label),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _setUiTheme(String mode, String label) async {
    if (Api.uiTheme.value.mode == mode) return;
    setState(() => _themeBusy = true);
    try {
      final theme = await Api.adminSetUiTheme(mode);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('شكل التطبيق بقى «${theme.name}» لكل العملاء')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', ''))));
    } finally {
      if (mounted) setState(() => _themeBusy = false);
    }
  }

  Widget _heading(String title, String subtitle) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 2),
          Text(subtitle, style: const TextStyle(color: kMuted, fontSize: 12.5)),
        ],
      );

  Widget _createActions(Map<String, dynamic> data) {
    Widget action(IconData icon, String label, VoidCallback onTap, {bool filled = false}) {
      final child = Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 25, color: filled ? Colors.white : kGreen),
        const SizedBox(height: 7),
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: filled ? Colors.white : kInk)),
      ]);
      return Expanded(child: filled
          ? FilledButton(onPressed: onTap, style: FilledButton.styleFrom(minimumSize: const Size(0, 76), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))), child: child)
          : OutlinedButton(onPressed: onTap, style: OutlinedButton.styleFrom(minimumSize: const Size(0, 76), backgroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))), child: child));
    }
    return Row(children: [
      action(Icons.person_add_alt_1_outlined, 'حساب جديد', () => _showAccountChooser(data), filled: true),
      const SizedBox(width: 9),
      action(Icons.add_business_outlined, 'محل جديد', () => _showShopForm(data)),
      const SizedBox(width: 9),
      action(Icons.add_shopping_cart_outlined, 'منتج / خدمة', () => _showProductForm(data)),
    ]);
  }

  Future<void> _showAccountChooser(Map<String, dynamic> data) async {
    final role = await showModalBottomSheet<String>(
      context: context, backgroundColor: kCream,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetContext) => SafeArea(child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('إنشاء حساب جديد', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          const Text('اختار نوع الحساب، وبعدها املأ الاسم والموبايل وكلمة السر.', style: TextStyle(color: kMuted, height: 1.5)),
          const SizedBox(height: 14),
          for (final (value, title, subtitle, icon) in [
            ('user', 'عميل', 'يطلب ويتابع طلباته', Icons.person_outline_rounded),
            ('delivery', 'دليفري', 'يستقبل الطلبات ويوصلها', Icons.delivery_dining_outlined),
            ('owner', 'صاحب محل', 'مرتبط بمحل موجود', Icons.storefront_outlined),
          ]) ...[
            ListTile(
              tileColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: kLine)),
              leading: CircleAvatar(backgroundColor: kGreenSoft, child: Icon(icon, color: kGreenDark)),
              title: Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
              subtitle: Text(subtitle),
              trailing: const Icon(Icons.chevron_left_rounded),
              onTap: () => Navigator.pop(sheetContext, value),
            ),
            const SizedBox(height: 9),
          ],
        ]),
      )),
    );
    if (!mounted || role == null) return;
    if (role == 'user') await _showCustomerForm();
    if (role == 'delivery') await _createDelivery();
    if (role == 'owner') await _showOwnerForm(data);
  }

  Future<void> _showCustomerForm() async {
    final name = TextEditingController();
    final phone = TextEditingController();
    final email = TextEditingController();
    final password = TextEditingController();
    try {
      await _openForm(
        title: 'إضافة عميل', sectionAfter: 'users', success: 'حساب العميل اتعمل',
        fields: (_) => [
          _formField(name, 'اسم العميل', icon: Icons.person_outline_rounded),
          _formField(phone, 'رقم الموبايل', icon: Icons.phone_outlined, keyboardType: TextInputType.phone),
          _formField(email, 'الإيميل (اختياري)', icon: Icons.mail_outline_rounded, keyboardType: TextInputType.emailAddress),
          _formField(password, 'كلمة السر (8+ حرف ورقم)', icon: Icons.lock_outline_rounded, obscure: true),
          const Text('العميل هيدخل برقم موبايله وكلمة السر دي ويختار «عميل».', style: TextStyle(color: kMuted, height: 1.5)),
          const SizedBox(height: 12),
        ],
        submit: () async => Api.adminCreateCustomer({
          'name': name.text.trim(), 'phone': phone.text.trim(),
          'email': email.text.trim(), 'password': password.text,
        }),
      );
    } finally {
      for (final c in [name, phone, email, password]) c.dispose();
    }
  }

  Widget _formField(
    TextEditingController controller,
    String label, {
    IconData icon = Icons.edit_outlined,
    TextInputType keyboardType = TextInputType.text,
    bool obscure = false,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        obscureText: obscure,
        maxLines: obscure ? 1 : maxLines,
        keyboardType: keyboardType,
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.right,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: kGreen),
        ),
      ),
    );
  }

  Future<void> _openForm({
    required String title,
    required List<Widget> Function(StateSetter setSheetState) fields,
    required Future<void> Function() submit,
    required String success,
    required String sectionAfter,
  }) async {
    var busy = false;
    String? error;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: kCream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              16,
              16,
              MediaQuery.viewInsetsOf(context).bottom + 18,
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 19, fontWeight: FontWeight.w900)),
                      ),
                      IconButton(
                        onPressed: busy ? null : () => Navigator.pop(sheetContext, false),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ...fields(setSheetState),
                  if (error != null) ...[
                    Text(error!,
                        style: const TextStyle(color: kRed, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 10),
                  ],
                  FilledButton(
                    onPressed: busy
                        ? null
                        : () async {
                            setSheetState(() {
                              busy = true;
                              error = null;
                            });
                            try {
                              await submit();
                              if (sheetContext.mounted) {
                                Navigator.pop(sheetContext, true);
                              }
                            } catch (e) {
                              setSheetState(() {
                                busy = false;
                                error = e.toString().replaceFirst('Exception: ', '');
                              });
                            }
                          },
                    child: busy
                        ? const InlineLoader(size: 20)
                        : const Text('حفظ'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (saved == true && mounted) {
      setState(() {
        section = sectionAfter;
        _reload();
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(success)));
    }
  }

  Future<void> _showShopForm(Map<String, dynamic> data) async {
    final categories = _list(data['categories']);
    var categoryId = categories.isEmpty ? null : (categories.first['id'] as num).toInt();
    final name = TextEditingController();
    final phone = TextEditingController();
    final area = TextEditingController();
    final description = TextEditingController();
    final image = TextEditingController();
    final eta = TextEditingController(text: '30');
    final fee = TextEditingController(text: '15');
    final ownerName = TextEditingController();
    final ownerPhone = TextEditingController();
    final ownerPassword = TextEditingController();
    final opening = TextEditingController(text: '09:00');
    final closing = TextEditingController(text: '23:00');
    try {
      await _openForm(
        title: 'إضافة محل حقيقي',
        sectionAfter: 'shops',
        success: 'المحل اتضاف بنجاح',
        fields: (setSheetState) => [
          DropdownButtonFormField<int>(
            value: categoryId,
            decoration: const InputDecoration(
              labelText: 'قسم المحل',
              prefixIcon: Icon(Icons.category_outlined, color: kGreen),
            ),
            items: [
              for (final c in categories)
                DropdownMenuItem<int>(
                  value: (c['id'] as num).toInt(),
                  child: Text('${c['name']}${c['delivery'] == true ? ' • توصيل' : ' • دليل فقط'}'),
                ),
            ],
            onChanged: (v) => setSheetState(() => categoryId = v),
          ),
          const SizedBox(height: 12),
          _formField(name, 'اسم المحل', icon: Icons.storefront_outlined),
          _formField(phone, 'رقم موبايل المحل', icon: Icons.phone_outlined, keyboardType: TextInputType.phone),
          _formField(area, 'المنطقة / العنوان المختصر', icon: Icons.location_on_outlined),
          _formField(description, 'وصف المحل', icon: Icons.notes_outlined, maxLines: 2),
          _formField(image, 'رابط صورة المحل (اختياري)', icon: Icons.image_outlined, keyboardType: TextInputType.url),
          Row(
            children: [
              Expanded(child: _formField(eta, 'وقت التوصيل بالدقيقة', icon: Icons.schedule_outlined, keyboardType: TextInputType.number)),
              const SizedBox(width: 10),
              Expanded(child: _formField(fee, 'رسوم التوصيل', icon: Icons.payments_outlined, keyboardType: TextInputType.number)),
            ],
          ),
          Row(
            children: [
              Expanded(child: _formField(opening, 'بيفتح الساعة (09:00)', icon: Icons.schedule_outlined)),
              const SizedBox(width: 10),
              Expanded(child: _formField(closing, 'بيقفل الساعة (23:00)', icon: Icons.schedule_outlined)),
            ],
          ),
          const Padding(
            padding: EdgeInsets.only(top: 4, bottom: 12),
            child: Text('حساب صاحب المحل (اختياري دلوقتي، لكن الأفضل تعمله مع المحل)',
                style: TextStyle(fontWeight: FontWeight.w900, color: kGreenDark)),
          ),
          _formField(ownerName, 'اسم صاحب المحل', icon: Icons.person_outline_rounded),
          _formField(ownerPhone, 'موبايل صاحب المحل', icon: Icons.phone_outlined, keyboardType: TextInputType.phone),
          _formField(ownerPassword, 'كلمة سر صاحب المحل (8+ حرف ورقم)', icon: Icons.lock_outline_rounded, obscure: true),
        ],
        submit: () async {
          if (categoryId == null) throw Exception('اختار قسم المحل');
          final hasOwner = ownerName.text.trim().isNotEmpty ||
              ownerPhone.text.trim().isNotEmpty ||
              ownerPassword.text.isNotEmpty;
          await Api.adminCreateShop({
            'categoryId': categoryId,
            'name': name.text.trim(),
            'phone': phone.text.trim(),
            'area': area.text.trim(),
            'description': description.text.trim(),
            'imageUrl': image.text.trim(),
            'etaMinutes': num.tryParse(eta.text.trim()),
            'deliveryFee': num.tryParse(fee.text.trim()),
            'openingTime': opening.text.trim(),
            'closingTime': closing.text.trim(),
            if (hasOwner)
              'owner': {
                'name': ownerName.text.trim(),
                'phone': ownerPhone.text.trim(),
                'password': ownerPassword.text,
              },
          });
        },
      );
    } finally {
      for (final c in [name, phone, area, description, image, eta, fee, ownerName, ownerPhone, ownerPassword, opening, closing]) {
        c.dispose();
      }
    }
  }

  Future<void> _showOwnerForm(Map<String, dynamic> data) async {
    final shops = _list(data['perShop']);
    var shopId = shops.isEmpty ? null : (shops.first['id'] as num).toInt();
    final name = TextEditingController();
    final phone = TextEditingController();
    final email = TextEditingController();
    final password = TextEditingController();
    try {
      await _openForm(
        title: 'إضافة صاحب محل',
        sectionAfter: 'owners',
        success: 'حساب صاحب المحل اتعمل',
        fields: (setSheetState) => [
          DropdownButtonFormField<int>(
            value: shopId,
            decoration: const InputDecoration(
              labelText: 'المحل',
              prefixIcon: Icon(Icons.storefront_outlined, color: kGreen),
            ),
            items: [
              for (final shop in shops)
                DropdownMenuItem<int>(
                  value: (shop['id'] as num).toInt(),
                  child: Text(_str(shop['name']), maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (v) => setSheetState(() => shopId = v),
          ),
          const SizedBox(height: 12),
          _formField(name, 'اسم صاحب المحل', icon: Icons.person_outline_rounded),
          _formField(phone, 'رقم الموبايل', icon: Icons.phone_outlined, keyboardType: TextInputType.phone),
          _formField(email, 'الإيميل (اختياري)', icon: Icons.mail_outline_rounded, keyboardType: TextInputType.emailAddress),
          _formField(password, 'كلمة السر (8+ حرف ورقم)', icon: Icons.lock_outline_rounded, obscure: true),
        ],
        submit: () async {
          if (shopId == null) throw Exception('اختار المحل');
          await Api.adminCreateOwner({
            'shopId': shopId,
            'name': name.text.trim(),
            'phone': phone.text.trim(),
            'email': email.text.trim(),
            'password': password.text,
          });
        },
      );
    } finally {
      for (final c in [name, phone, email, password]) {
        c.dispose();
      }
    }
  }

  Future<void> _showProductForm(Map<String, dynamic> data,
      {Map<String, dynamic>? product}) async {
    final shops = _list(data['perShop']);
    var shopId = product == null
        ? (shops.isEmpty ? null : (shops.first['id'] as num).toInt())
        : (product['shopId'] as num?)?.toInt();
    final existingImage = _str(product?['imageUrl']);
    final name = TextEditingController(text: _str(product?['name']));
    final price = TextEditingController(
        text: product == null ? '' : _num(product['price']).toStringAsFixed(
            _num(product['price']) == _num(product['price']).roundToDouble()
                ? 0
                : 2));
    final image = TextEditingController(
        text: existingImage.startsWith('http') ? existingImage : '');
    try {
      await _openForm(
        title: product == null ? 'إضافة منتج / خدمة' : 'تعديل منتج / خدمة',
        sectionAfter: 'products',
        success: product == null
            ? 'المنتج اتضاف في صفحة المنتجات'
            : 'اتحفظ تعديل المنتج',
        fields: (setSheetState) => [
          DropdownButtonFormField<int>(
            value: shopId,
            decoration: const InputDecoration(
              labelText: 'المحل',
              prefixIcon: Icon(Icons.storefront_outlined, color: kGreen),
            ),
            items: [
              for (final shop in shops)
                DropdownMenuItem<int>(
                  value: (shop['id'] as num).toInt(),
                  child: Text(_str(shop['name']), maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: product == null
                ? (v) => setSheetState(() => shopId = v)
                : null,
          ),
          const SizedBox(height: 12),
          _formField(name, 'اسم المنتج / الخدمة', icon: Icons.shopping_bag_outlined),
          _formField(price, 'السعر بالجنيه', icon: Icons.payments_outlined, keyboardType: const TextInputType.numberWithOptions(decimal: true)),
          _formField(image, 'رابط الصورة (اختياري)', icon: Icons.image_outlined, keyboardType: TextInputType.url),
        ],
        submit: () async {
          if (shopId == null) throw Exception('اختار المحل');
          final parsedPrice =
              double.tryParse(price.text.trim().replaceAll(',', '.'));
          if (name.text.trim().length < 2 || parsedPrice == null) {
            throw Exception('اكتب اسم المنتج وسعره صح');
          }
          final imageUrl =
              image.text.trim().isEmpty ? existingImage : image.text.trim();
          if (product == null) {
            await Api.adminCreateProduct({
              'shopId': shopId,
              'name': name.text.trim(),
              'price': parsedPrice,
              'imageUrl': imageUrl,
            });
          } else {
            await Api.updateProduct(shopId!, (product['id'] as num).toInt(),
                name.text.trim(), parsedPrice,
                imageUrl.isEmpty ? null : imageUrl);
          }
        },
      );
    } finally {
      for (final c in [name, price, image]) {
        c.dispose();
      }
    }
  }

  Future<void> _deleteProduct(Map<String, dynamic> product) async {
    final productId = (product['id'] as num?)?.toInt();
    final shopId = (product['shopId'] as num?)?.toInt();
    if (productId == null || shopId == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('حذف المنتج؟'),
        content: Text(
            'هيتشال «${_str(product['name'])}» من صفحة المنتجات ومش هيظهر للعملاء.'),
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
    if (confirmed != true || !mounted || _busyProducts.contains(productId)) {
      return;
    }
    setState(() => _busyProducts.add(productId));
    try {
      await Api.deleteProduct(shopId, productId);
      if (!mounted) return;
      setState(() {
        section = 'products';
        _reload();
      });
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('اتحذف المنتج')));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(e.toString().replaceFirst(
                'Exception: ', 'ما اتحذفش: '))));
      }
    } finally {
      if (mounted) setState(() => _busyProducts.remove(productId));
    }
  }

  Widget _searchField() {
    return TextField(
      controller: _search,
      onChanged: (v) => setState(() => query = v.trim()),
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.right,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        isDense: true,
        hintText: 'ابحث برقم طلب، محل، عميل، منتج، موبايل...',
        prefixIcon: const Icon(Icons.search_rounded, color: kGreen),
        suffixIcon: query.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => setState(() {
                  _search.clear();
                  query = '';
                }),
              ),
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: kLine),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: kLine),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: kGreen, width: 1.8),
        ),
      ),
    );
  }

  Widget _chipRow(List<Widget> chips) {
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (var i = 0; i < chips.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            chips[i],
          ],
        ],
      ),
    );
  }

  Widget _sectionChips() {
    return _chipRow([
      for (final (value, label, icon) in _sections)
        ChoiceChip(
          avatar: Icon(icon,
              size: 17, color: section == value ? Colors.white : kGreen),
          label: Text(label,
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
          selected: section == value,
          showCheckmark: false,
          selectedColor: kGreen,
          backgroundColor: Colors.white,
          labelStyle:
              TextStyle(color: section == value ? Colors.white : kInk),
          side: BorderSide(color: section == value ? kGreen : kLine),
          visualDensity: VisualDensity.compact,
          onSelected: (_) => setState(() => section = value),
        ),
    ]);
  }

  // حالات الطلبات بأعدادها، ضغطة تفتح الطلبات مفلترة بالحالة.
  Widget _statusRow(Map<String, dynamic> counts) {
    return _chipRow([
      for (final (value, label) in _statuses.skip(1))
        ActionChip(
          label: Text('$label: ${counts[value] ?? 0}',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          backgroundColor: Colors.white,
          side: const BorderSide(color: kLine),
          visualDensity: VisualDensity.compact,
          onPressed: () => setState(() {
            section = 'orders';
            statusFilter = value;
          }),
        ),
    ]);
  }

  Widget _stats(Map<String, dynamic> d) {
    final cards = <(IconData, String, String, bool)>[
      (Icons.payments_outlined, 'إيرادات الطلبات', money(_num(d['revenue'] ?? d['sales'])), false),
      (Icons.account_balance_wallet_outlined,
          'عمولتك (${_num(d['commissionPercent']).toStringAsFixed(0)}%)',
          money(_num(d['commission'])), true),
      (Icons.receipt_long_outlined, 'طلبات شغالة / اتسلمت',
          '${d['activeOrders'] ?? 0} / ${d['deliveredOrders'] ?? 0}', false),
      (Icons.storefront_outlined, 'محلات (توصيل / دليل)',
          '${d['shops'] ?? 0} (${d['deliveryShops'] ?? 0} / ${d['listingShops'] ?? 0})', false),
      (Icons.shopping_bag_outlined, 'منتجات وخدمات', '${d['products'] ?? 0}', false),
      (Icons.people_outline_rounded, 'مستخدمين (عملاء / محلات / دليفري)',
          '${d['users'] ?? 0} (${d['customers'] ?? 0} / ${d['owners'] ?? 0} / ${d['deliveryDrivers'] ?? 0})', false),
      (Icons.delivery_dining_outlined, 'دليفري متاح / طلبات مستنية',
          '${d['availableDeliveryDrivers'] ?? 0} / ${d['waitingDeliveryOrders'] ?? 0}', false),
    ];
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: MediaQuery.sizeOf(context).width < 360 ? 1.35 : 1.55,
      children: [
        for (final (icon, title, value, highlight) in cards)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: highlight ? kGreenDeep : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: highlight ? kGreenDeep : kLine),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 21, color: highlight ? kGoldSoft : kGreen),
                const SizedBox(height: 7),
                Text(value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: highlight ? Colors.white : kInk)),
                const SizedBox(height: 2),
                Text(title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: highlight ? Colors.white70 : kMuted,
                        fontSize: 12)),
              ],
            ),
          ),
      ],
    );
  }

  List<Widget> _sectionBody(Map<String, dynamic> data) {
    switch (section) {
      case 'shops':
        return _shopCards(_list(data['perShop']));
      case 'delivery':
        return _deliveryCards(_list(data['perDelivery']));
      case 'owners':
        return _ownerCards(_list(data['perOwner']));
      case 'products':
        return _productCards(_list(data['products']), data);
      case 'users':
        return _userCards(_list(data['users']), data);
      default:
        return [
          _chipRow([
            for (final (value, label) in _statuses)
              ChoiceChip(
                label: Text(label,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700)),
                selected: statusFilter == value,
                showCheckmark: false,
                selectedColor: kGreen,
                backgroundColor: Colors.white,
                labelStyle: TextStyle(
                    color: statusFilter == value ? Colors.white : kInk),
                side: BorderSide(
                    color: statusFilter == value ? kGreen : kLine),
                visualDensity: VisualDensity.compact,
                onSelected: (_) => setState(() => statusFilter = value),
              ),
          ]),
          const SizedBox(height: 12),
          ..._orderCards(_list(data['orders'])),
        ];
    }
  }

  Widget _empty(String title) => Padding(
        padding: const EdgeInsets.only(top: 24),
        child: EmptyState(
          icon: Icons.search_off_rounded,
          title: title,
          subtitle: 'جرّب كلمة تانية أو شيل الفلاتر',
        ),
      );

  Widget _card(List<Widget> children) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }

  Widget _line(IconData icon, String text, {bool bold = false}) {
    if (text.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: kGreen),
          const SizedBox(width: 7),
          Expanded(
            child: Text(text,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 13.5,
                    height: 1.45,
                    fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
                    color: bold ? kInk : kMuted)),
          ),
        ],
      ),
    );
  }

  Widget _moneyRow(Map<String, dynamic> m) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          Pill(text: 'طلبات ${m['orders'] ?? 0}', icon: Icons.receipt_long_outlined),
          Pill(text: 'شغال ${m['activeOrders'] ?? 0}', icon: Icons.schedule_outlined),
          Pill(text: 'اتسلم ${m['delivered'] ?? 0}', icon: Icons.check_circle_outlined),
          Pill(text: 'مبيعات ${money(_num(m['sales']))}', icon: Icons.payments_outlined),
          Pill(
              text: 'عمولة ${money(_num(m['commission']))}',
              icon: Icons.account_balance_wallet_outlined,
              bg: kGoldSoft,
              fg: const Color(0xFF7A5A12)),
        ],
      ),
    );
  }

  List<Widget> _orderCards(List<Map<String, dynamic>> orders) {
    final list = orders.where((o) {
      if (statusFilter != 'all' && o['status'] != statusFilter) return false;
      return _match(
          '${o['id']} ${o['shopName']} ${o['categoryName']} ${o['customerName']} ${o['customerPhone']} ${o['ownerName']} ${o['locationName']} ${o['address']} ${o['text']}');
    }).toList();
    if (list.isEmpty) return [_empty('مفيش طلبات بالفلتر ده')];
    return [
      for (final o in list) ...[
        _card([
          Row(
            children: [
              Expanded(
                child: Text('طلب ${o['id']} • ${_str(o['shopName'])}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 15.5, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 8),
              Flexible(
                  child: StatusPill(
                      status: _str(o['status']), delivery: true)),
            ],
          ),
          _line(Icons.category_outlined,
              '${_str(o['categoryName'])}${_str(o['ownerName']).isEmpty ? '' : ' • صاحب المحل: ${_str(o['ownerName'])} ${_str(o['ownerPhone'])}'}'),
          _line(Icons.person_outlined,
              '${_str(o['customerName'])} • ${_str(o['customerPhone'])}'),
          _line(Icons.location_on_outlined,
              _str(o['displayAddress']).isNotEmpty
                  ? _str(o['displayAddress'])
                  : (_str(o['address']).length >= _str(o['locationName']).length
                      ? _str(o['address'])
                      : _str(o['locationName']))),
          _line(Icons.shopping_bag_outlined, _str(o['text'])),
          if (_str(o['note']).isNotEmpty)
            _line(Icons.edit_note_outlined, _str(o['note'])),
          if (_str(o['createdAt']).isNotEmpty)
            _line(Icons.schedule_outlined,
                _str(o['createdAt']).replaceFirst('T', ' ').split('.').first),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                    o['total'] == null
                        ? 'السعر لسه متحددش'
                        : 'الإجمالي ${money(_num(o['total']))}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
              Flexible(
                child: Text('عمولتك ${money(_num(o['commission']))}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                        color: kGreen, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
          if (_str(o['customerPhone']).isNotEmpty ||
              _str(o['shopPhone']).isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                if (_str(o['customerPhone']).isNotEmpty)
                  Expanded(
                      child: CallButton(
                          label: 'كلم العميل',
                          phone: _str(o['customerPhone']),
                          filled: false)),
                if (_str(o['customerPhone']).isNotEmpty &&
                    _str(o['shopPhone']).isNotEmpty)
                  const SizedBox(width: 10),
                if (_str(o['shopPhone']).isNotEmpty)
                  Expanded(
                      child: CallButton(
                          label: 'كلم المحل', phone: _str(o['shopPhone']))),
              ],
            ),
          ],
        ]),
        const SizedBox(height: 10),
      ],
    ];
  }

  List<Widget> _shopCards(List<Map<String, dynamic>> shops) {
    final list = shops
        .where((s) => _match(
            '${s['name']} ${s['categoryName']} ${s['area']} ${s['phone']} ${_map(s['owner'])['name']}'))
        .toList();
    if (list.isEmpty) return [_empty('مفيش محلات بالبحث ده')];
    return [
      for (final s in list) ...[
        _card([
          Row(
            children: [
              ShopThumb(
                  imageUrl: _str(s['imageUrl']).isEmpty
                      ? null
                      : _str(s['imageUrl']),
                  size: 52,
                  radius: 12),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_str(s['name']),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 15.5, fontWeight: FontWeight.w800)),
                    Text(
                        '${_str(s['categoryName'])} • ${_str(s['area'])} • ${s['openNow'] == true || s['isOpen'] == true || s['isOpen'] == 1 ? 'مفتوح' : 'مغلق'} • ${_str(s['hoursLabel'])}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            const TextStyle(color: kMuted, fontSize: 12.5)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                  child: ServiceTypePill(delivery: s['delivery'] == true)),
            ],
          ),
          _line(Icons.phone_outlined, _str(s['phone'])),
          if (_map(s['owner']).isNotEmpty)
            _line(Icons.person_outlined,
                'صاحب المحل: ${_str(_map(s['owner'])['name'])} • ${_str(_map(s['owner'])['phone'])}'),
          _line(Icons.star_outline_rounded,
              'تقييم ${_num(s['rating']).toStringAsFixed(1)} (${s['ratingCount'] ?? 0}) • منتجات ${s['products'] ?? 0}'),
          _moneyRow(s),
          if (_str(s['phone']).isNotEmpty) ...[
            const SizedBox(height: 10),
            CallButton(label: 'كلم المحل', phone: _str(s['phone']), filled: false),
          ],
        ]),
        const SizedBox(height: 10),
      ],
    ];
  }

  List<Widget> _deliveryCards(List<Map<String, dynamic>> drivers) {
    final list = drivers
        .where((u) => _match('${u['name']} ${u['phone']} دليفري'))
        .toList();
    return [
      FilledButton.icon(
        onPressed: _createDelivery,
        icon: const Icon(Icons.person_add_alt_outlined),
        label: const Text('اعمل حساب دليفري جديد'),
      ),
      const SizedBox(height: 12),
      if (list.isEmpty)
        _empty('لسه مفيش حسابات دليفري')
      else
        for (final u in list) ...[
          _card([
            Row(
              children: [
                const CircleAvatar(
                  radius: 24,
                  backgroundColor: kGreenSoft,
                  child: Icon(Icons.delivery_dining_outlined, color: kGreenDark),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_str(u['name']),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 15.5, fontWeight: FontWeight.w800)),
                      Text(
                          '${u['isAvailable'] == true ? 'متاح دلوقتي' : 'مش متاح'} • ${_str(u['phone'])}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: kMuted, fontSize: 12.5)),
                    ],
                  ),
                ),
                Pill(
                  text: u['isAvailable'] == true ? 'متاح' : 'واقف',
                  icon: Icons.circle,
                  bg: u['isAvailable'] == true ? kMintSoft : kCream,
                  fg: u['isAvailable'] == true ? kGreenDark : kMuted,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                Pill(text: 'معاه ${u['activeOrders'] ?? 0}', icon: Icons.route_outlined),
                Pill(text: 'سلّم ${u['delivered'] ?? 0}', icon: Icons.check_circle_outlined),
                Pill(text: 'أرباح النهاردة ${money(_num(u['todayEarnings']))}',
                    icon: Icons.payments_outlined),
                Pill(text: 'كل الأرباح ${money(_num(u['earnings']))}',
                    icon: Icons.account_balance_wallet_outlined,
                    bg: kGoldSoft,
                    fg: const Color(0xFF7A5A12)),
              ],
            ),
            if (_str(u['phone']).isNotEmpty) ...[
              const SizedBox(height: 10),
              CallButton(label: 'كلم الدليفري', phone: _str(u['phone'])),
            ],
          ]),
          const SizedBox(height: 10),
        ],
    ];
  }

  Future<void> _createDelivery() async {
    final name = TextEditingController();
    final phone = TextEditingController();
    final password = TextEditingController();
    var busy = false;
    String? error;
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: kCream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
              20, 20, 20, 20 + MediaQuery.viewInsetsOf(sheetContext).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('حساب دليفري جديد',
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900)),
              const SizedBox(height: 5),
              const Text('الدليفري هيدخل برقم موبايله وكلمة السر دي ويختار «دليفري».',
                  style: TextStyle(color: kMuted, height: 1.55)),
              const SizedBox(height: 16),
              TextField(
                controller: name,
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.right,
                decoration: const InputDecoration(
                  labelText: 'اسم الدليفري',
                  prefixIcon: Icon(Icons.person_outlined, color: kGreen),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: phone,
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.right,
                decoration: const InputDecoration(
                  labelText: 'رقم الموبايل',
                  prefixIcon: Icon(Icons.phone_outlined, color: kGreen),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: password,
                obscureText: true,
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.right,
                decoration: const InputDecoration(
                  labelText: 'كلمة السر',
                  prefixIcon: Icon(Icons.lock_outline_rounded, color: kGreen),
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 10),
                Text(error!,
                    style: const TextStyle(
                        color: kRed, fontWeight: FontWeight.w700)),
              ],
              const SizedBox(height: 16),
              FilledButton(
                onPressed: busy
                    ? null
                    : () async {
                        setSheetState(() {
                          busy = true;
                          error = null;
                        });
                        try {
                          await Api.adminCreateDelivery({
                            'name': name.text.trim(),
                            'phone': phone.text.trim(),
                            'password': password.text,
                          });
                          if (sheetContext.mounted) {
                            Navigator.pop(sheetContext, true);
                          }
                        } catch (e) {
                          setSheetState(() {
                            busy = false;
                            error = e.toString().replaceFirst('Exception: ', '');
                          });
                        }
                      },
                child: Text(busy ? 'بيتعمل...' : 'اعمل الحساب'),
              ),
            ],
          ),
        ),
      ),
    );
    name.dispose();
    phone.dispose();
    password.dispose();
    if (created == true && mounted) {
      setState(() => section = 'delivery');
      _reload();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('حساب الدليفري اتعمل')),
      );
    }
  }

  List<Widget> _ownerCards(List<Map<String, dynamic>> owners) {
    final list = owners
        .where((u) => _match('${u['name']} ${u['phone']} ${u['shopName']}'))
        .toList();
    if (list.isEmpty) return [_empty('مفيش أصحاب محلات بالبحث ده')];
    return [
      for (final u in list) ...[
        _card([
          Row(
            children: [
              const CircleAvatar(
                radius: 24,
                backgroundColor: kGreenSoft,
                child: Icon(Icons.storefront_outlined, color: kGreenDark),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_str(u['name']),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 15.5, fontWeight: FontWeight.w800)),
                    Text('${_str(u['shopName'])} • ${_str(u['phone'])}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            const TextStyle(color: kMuted, fontSize: 12.5)),
                  ],
                ),
              ),
            ],
          ),
          _moneyRow(u),
          if (_str(u['phone']).isNotEmpty) ...[
            const SizedBox(height: 10),
            CallButton(label: 'كلم صاحب المحل', phone: _str(u['phone'])),
          ],
        ]),
        const SizedBox(height: 10),
      ],
    ];
  }

  List<Widget> _productCards(
      List<Map<String, dynamic>> products, Map<String, dynamic> data) {
    final list = products
        .where((p) =>
            _match('${p['name']} ${p['shopName']} ${p['categoryName']}'))
        .toList();
    return [
      _heading('صفحة المنتجات',
          '${products.length} منتج وخدمة • كل اللي اتضاف هنا وتقدر تعدّل أو تحذف'),
      const SizedBox(height: 10),
      FilledButton.icon(
        onPressed: () => _showProductForm(data),
        icon: const Icon(Icons.add_rounded),
        label: const Text('إضافة منتج / خدمة'),
      ),
      const SizedBox(height: 12),
      if (list.isEmpty)
        _empty(query.isEmpty
            ? 'لسه مفيش منتجات، ضيف أول منتج وهيظهر هنا'
            : 'مفيش منتجات بالبحث ده'),
      for (final p in list) ...[
        _card([
          Row(
            children: [
              ShopThumb(
                  imageUrl: _str(p['imageUrl']).isEmpty
                      ? null
                      : _str(p['imageUrl']),
                  icon: Icons.shopping_bag_outlined,
                  size: 52,
                  radius: 12),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_str(p['name']),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 15.5, fontWeight: FontWeight.w800)),
                    Text('${_str(p['shopName'])} • ${_str(p['categoryName'])}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            const TextStyle(color: kMuted, fontSize: 12.5)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(money(_num(p['price'])),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: kGreen,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800)),
              ),
            ],
          ),
          const SizedBox(height: 11),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busyProducts.contains((p['id'] as num?)?.toInt())
                      ? null
                      : () => _showProductForm(data, product: p),
                  icon: const Icon(Icons.edit_outlined, size: 19),
                  label: const Text('تعديل'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busyProducts.contains((p['id'] as num?)?.toInt())
                      ? null
                      : () => _deleteProduct(p),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: kRed,
                    side: const BorderSide(color: kRed),
                  ),
                  icon: _busyProducts.contains((p['id'] as num?)?.toInt())
                      ? const InlineLoader(size: 18)
                      : const Icon(Icons.delete_outline_rounded, size: 19),
                  label: Text(
                      _busyProducts.contains((p['id'] as num?)?.toInt())
                          ? 'بيتحذف...'
                          : 'حذف'),
                ),
              ),
            ],
          ),
        ]),
        const SizedBox(height: 10),
      ],
    ];
  }

  List<Widget> _userCards(List<Map<String, dynamic>> users, Map<String, dynamic> data) {
    const roleLabels = {
      'admin': 'إدارة المنصة',
      'owner': 'صاحب محل',
      'user': 'عميل',
      'delivery': 'دليفري',
    };
    final list = users
        .where((u) => roleFilter == 'all' || u['role'] == roleFilter)
        .where((u) => _match(
            '${u['name']} ${u['phone']} ${u['email']} ${u['shopName']} ${roleLabels[u['role']] ?? ''}'))
        .toList();
    return [
      FilledButton.icon(onPressed: () => _showAccountChooser(data), icon: const Icon(Icons.person_add_alt_1_outlined), label: const Text('اعمل حساب جديد')),
      const SizedBox(height: 12),
      _chipRow([
        for (final (value, label) in [('all','الكل'),('user','عملاء'),('delivery','دليفري'),('owner','أصحاب محلات'),('admin','إدارة')])
          ChoiceChip(label: Text(label), selected: roleFilter == value, showCheckmark: false,
            selectedColor: kGreen, backgroundColor: Colors.white,
            labelStyle: TextStyle(color: roleFilter == value ? Colors.white : kInk),
            side: BorderSide(color: roleFilter == value ? kGreen : kLine),
            onSelected: (_) => setState(() => roleFilter = value)),
      ]),
      const SizedBox(height: 12),
      if (list.isEmpty) _empty('مفيش حسابات بالفلتر ده'),
      for (final u in list) ...[
        _card([
          Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: kGreenSoft,
                child: Icon(
                    u['role'] == 'admin'
                        ? Icons.admin_panel_settings_outlined
                        : u['role'] == 'owner'
                            ? Icons.storefront_outlined
                            : u['role'] == 'delivery'
                                ? Icons.delivery_dining_outlined
                                : Icons.person_outline_rounded,
                    color: kGreenDark),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_str(u['name']),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 15.5, fontWeight: FontWeight.w800)),
                    Text(
                        '${roleLabels[u['role']] ?? u['role']}${_str(u['shopName']).isEmpty ? '' : ' • ${_str(u['shopName'])}'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            const TextStyle(color: kMuted, fontSize: 12.5)),
                  ],
                ),
              ),
            ],
          ),
          _line(Icons.phone_outlined, _str(u['phone'])),
          if (_str(u['email']).isNotEmpty)
            _line(Icons.mail_outline_rounded, _str(u['email'])),
          _line(Icons.receipt_long_outlined,
              'طلبات ${u['orders'] ?? 0} • مشتريات ${money(_num(u['sales']))}'),
          if (_str(u['phone']).isNotEmpty) ...[
            const SizedBox(height: 10),
            CallButton(label: 'اتصال', phone: _str(u['phone']), filled: false),
          ],
        ]),
        const SizedBox(height: 10),
      ],
    ];
  }
}
