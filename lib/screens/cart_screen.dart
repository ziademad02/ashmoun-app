import 'package:flutter/material.dart';
import '../api_service.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'write_order_screen.dart';

// كتابة الطلب / السلة زي المرجع (صفحة 6): منتجات بصور وكمية وحذف،
// ملحوظات وطريقة الدفع والإجمالي، والعنوان خانة واحدة في آخر خطوة.
// للتوصيل فقط: صيدليات/مطاعم/سوبر ماركت.
class CartScreen extends StatefulWidget {
  final Shop shop;
  final List<({Product product, int quantity})> selected;
  const CartScreen({super.key, required this.shop, this.selected = const []});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  late final Map<int, int> _quantities;
  late final Map<int, Product> _products;
  final _note = TextEditingController();

  late final int? _accountId = Api.currentUser.value?.id;

  void _onAccountChanged() {
    if (!mounted || Api.currentUser.value?.id == _accountId) return;
    setState(() {
      _quantities.clear();
      _products.clear();
      _note.clear();
    });
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  void initState() {
    super.initState();
    Api.currentUser.addListener(_onAccountChanged);
    _quantities = {
      for (final e in widget.selected) e.product.id: e.quantity,
    };
    _products = {for (final e in widget.selected) e.product.id: e.product};
  }

  @override
  void dispose() {
    Api.currentUser.removeListener(_onAccountChanged);
    _note.dispose();
    super.dispose();
  }

  List<({Product product, int quantity})> get _items => _quantities.entries
      .where((e) => e.value > 0)
      .map((e) => (product: _products[e.key]!, quantity: e.value))
      .toList();

  double get _subtotal =>
      _items.fold(0.0, (a, e) => a + e.product.price * e.quantity);

  void _change(Product p, int delta) {
    setState(() {
      final next = (_quantities[p.id] ?? 0) + delta;
      if (next <= 0) {
        _quantities.remove(p.id);
      } else {
        _quantities[p.id] = next;
      }
    });
  }

  void _confirm() {
    if (!widget.shop.isOpen) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('المحل قافل دلوقتي، مواعيده ${widget.shop.hoursLabel}')),
      );
      return;
    }
    if (Api.currentUser.value?.id != _accountId) {
      _onAccountChanged();
      return;
    }
    if (_items.isEmpty && _note.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اختر منتجًا أو اكتب طلبك في الملحوظة')),
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => WriteOrderScreen(
          shop: widget.shop,
          selected: _items,
          initialNote: _note.text.trim(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fee = widget.shop.deliveryFee ?? 0;
    return Scaffold(
      appBar: AppBar(title: const Text('طلبك جاهز؟')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 34),
        children: [
          if (!widget.shop.isOpen) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF7E3E1),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: kRed.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.schedule_outlined, color: kRed),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'المحل قافل دلوقتي، مواعيده ${widget.shop.hoursLabel}. الطلب هيتفتح لما المحل يفتح.',
                      style: const TextStyle(fontWeight: FontWeight.w700, height: 1.5),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (_items.isEmpty)
            const EmptyState(
              icon: Icons.shopping_bag_outlined,
              title: 'اكتب طلبك',
              subtitle: 'اكتب اللي محتاجه في الملحوظة تحت والمحل هيأكد معاك',
            )
          else
            _itemsCard(),
          const SizedBox(height: 18),
          const SectionTitle(title: 'ملحوظات للطلب (اختياري)'),
          TextField(
            controller: _note,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.right,
            keyboardType: TextInputType.multiline,
            textInputAction: TextInputAction.newline,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'اكتب أي تفاصيل إضافية...',
              prefixIcon: Icon(Icons.edit_note_outlined, color: kGreen),
            ),
          ),
          const SizedBox(height: 18),
          const SectionTitle(title: 'طريقة الدفع'),
          Row(
            children: [
              Expanded(child: _payOption(Icons.payments_outlined, 'الدفع نقدًا', true)),
              const SizedBox(width: 12),
              Expanded(
                  child: _payOption(
                      Icons.account_balance_wallet_outlined, 'محفظة إلكترونية', false)),
            ],
          ),
          const SizedBox(height: 18),
          _totalsCard(fee),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: widget.shop.isOpen ? _confirm : null,
            icon: const Icon(Icons.receipt_long_outlined),
            label: Text(widget.shop.isOpen ? 'أيوه، اطلب دلوقتي' : 'المحل قافل دلوقتي',
                maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );
  }

  Widget _itemsCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: kLine),
        boxShadow: kShadow,
      ),
      child: Column(
        children: [
          for (var i = 0; i < _items.length; i++) ...[
            if (i > 0) const Divider(height: 28),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ShopThumb(
                  imageUrl: _items[i].product.imageUrl,
                  icon: Icons.shopping_bag_outlined,
                  size: 48,
                  radius: 12,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_items[i].product.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 15.5)),
                      const SizedBox(height: 5),
                      Text(money(_items[i].product.price),
                          style: const TextStyle(color: kMuted)),
                      const SizedBox(height: 10),
                      QtyStepper(
                        quantity: _items[i].quantity,
                        onAdd: () => _change(_items[i].product, 1),
                        onRemove: () => _change(_items[i].product, -1),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    IconButton(
                      onPressed: () => setState(
                          () => _quantities.remove(_items[i].product.id)),
                      icon: const Icon(Icons.delete_outline_rounded,
                          color: kRed, size: 21),
                      tooltip: 'حذف',
                      constraints:
                          const BoxConstraints(minWidth: 38, minHeight: 38),
                      padding: EdgeInsets.zero,
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 76),
                      child: Text(
                        money(_items[i].product.price * _items[i].quantity),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, color: kGreen),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _payOption(IconData icon, String label, bool selected) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 15),
      decoration: BoxDecoration(
        color: selected ? kMintSoft : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: selected ? kGreen : kLine, width: selected ? 1.6 : 1),
      ),
      child: Column(
        children: [
          Icon(icon, color: selected ? kGreen : kMuted, size: 26),
          const SizedBox(height: 8),
          Text(label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: selected ? kGreenDeep : kMuted)),
          if (!selected)
            const Text('قريبًا',
                style: TextStyle(color: kMuted, fontSize: 11.5)),
        ],
      ),
    );
  }

  Widget _totalsCard(double fee) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: kLine),
        boxShadow: kShadow,
      ),
      child: Column(
        children: [
          _row('المجموع الفرعي', money(_subtotal)),
          const SizedBox(height: 9),
          _row('رسوم التوصيل', fee == 0 ? 'حسب المحل' : money(fee)),
          const SizedBox(height: 13),
          const Divider(),
          const SizedBox(height: 13),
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
                child: Text(money(_subtotal + fee),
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
        ],
      ),
    );
  }

  Widget _row(String label, String value) {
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
