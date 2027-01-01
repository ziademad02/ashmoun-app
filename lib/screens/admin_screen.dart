import 'package:flutter/material.dart';
import '../api_service.dart';
import '../search_util.dart';
import '../theme.dart';
import '../widgets.dart';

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
  String section = 'orders'; // orders | shops | owners | products | users
  String statusFilter = 'all';
  String query = '';
  final _search = TextEditingController();

  static const _sections = [
    ('orders', 'الطلبات', Icons.receipt_long_outlined),
    ('shops', 'المحلات', Icons.storefront_outlined),
    ('owners', 'أصحاب المحلات', Icons.person_outline_rounded),
    ('products', 'المنتجات', Icons.shopping_bag_outlined),
    ('users', 'المستخدمين', Icons.people_outline_rounded),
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

  void _reload() => _overview = Api.adminOverview();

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
                _stats(_map(data['summary'])),
                const SizedBox(height: 14),
                _statusRow(_map(data['statusCounts'])),
                const SizedBox(height: 16),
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
      (Icons.people_outline_rounded, 'مستخدمين (عملاء / أصحاب محلات)',
          '${d['users'] ?? 0} (${d['customers'] ?? 0} / ${d['owners'] ?? 0})', false),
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
      case 'owners':
        return _ownerCards(_list(data['perOwner']));
      case 'products':
        return _productCards(_list(data['products']));
      case 'users':
        return _userCards(_list(data['users']));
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
              _str(o['locationName']).isNotEmpty
                  ? _str(o['locationName'])
                  : _str(o['address'])),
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
                        '${_str(s['categoryName'])} • ${_str(s['area'])} • ${s['isOpen'] == true || s['isOpen'] == 1 ? 'مفتوح' : 'مغلق'}',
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

  List<Widget> _productCards(List<Map<String, dynamic>> products) {
    final list = products
        .where((p) =>
            _match('${p['name']} ${p['shopName']} ${p['categoryName']}'))
        .toList();
    if (list.isEmpty) return [_empty('مفيش منتجات بالبحث ده')];
    return [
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
                        maxLines: 1,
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
        ]),
        const SizedBox(height: 10),
      ],
    ];
  }

  List<Widget> _userCards(List<Map<String, dynamic>> users) {
    const roleLabels = {
      'admin': 'إدارة المنصة',
      'owner': 'صاحب محل',
      'user': 'عميل',
    };
    final list = users
        .where((u) => _match(
            '${u['name']} ${u['phone']} ${u['email']} ${u['shopName']} ${roleLabels[u['role']] ?? ''}'))
        .toList();
    if (list.isEmpty) return [_empty('مفيش مستخدمين بالبحث ده')];
    return [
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
