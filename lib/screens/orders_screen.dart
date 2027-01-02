import 'package:flutter/material.dart';
import '../api_service.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'tracking_screen.dart';

// طلبات توصيل العميل فقط. أماكن الدليل بلا طلبات.
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});
  @override
  State<OrdersScreen> createState() => _State();
}

class _State extends State<OrdersScreen> {
  late Future<List<Order>> _orders;

  @override
  void initState() {
    super.initState();
    Api.currentUser.addListener(_onAccountChanged);
    Api.ordersRevision.addListener(_onOrdersChanged);
    _orders = Api.orders();
  }

  void _onAccountChanged() {
    if (!mounted) return;
    setState(() => _orders = Api.orders());
  }

  // طلب جديد اتحفظ: حدّث القائمة فورًا حتى لو الشاشة كانت مفتوحة قبل كده.
  void _onOrdersChanged() {
    if (!mounted) return;
    setState(() => _orders = Api.orders());
  }

  @override
  void dispose() {
    Api.currentUser.removeListener(_onAccountChanged);
    Api.ordersRevision.removeListener(_onOrdersChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async {
        setState(() {
          _orders = Api.orders();
        });
      },
      child: FutureBuilder<List<Order>>(
        future: _orders,
        builder: (context, snap) {
          if (snap.hasError) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
              children: const [
                SectionTitle(title: 'طلباتي'),
                EmptyState(
                  icon: Icons.cloud_off_outlined,
                  title: 'تعذر الاتصال بالخادم',
                  subtitle: 'تأكد أن الباك إند يعمل ثم اسحب للأسفل للتحديث',
                ),
              ],
            );
          }
          if (!snap.hasData) {
            return const SkeletonList(message: 'بنجيب طلباتك...');
          }
          final orders = snap.data!;
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
            itemCount: orders.isEmpty ? 2 : orders.length + 1,
            itemBuilder: (_, i) {
              if (i == 0) {
                return const SectionTitle(
                  title: 'طلباتي',
                  subtitle: 'تابع طلبات التوصيل من الصيدليات والمطاعم والسوبر ماركت',
                );
              }
              if (orders.isEmpty) {
                return const EmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: 'لا توجد طلبات بعد',
                  subtitle: 'أول طلب توصيل تعمله هيظهر هنا',
                );
              }
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: RepaintBoundary(child: _orderCard(orders[i - 1])),
              );
            },
          );
        },
      ),
    );
  }

  Widget _orderCard(Order order) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kLine),
        boxShadow: kShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => TrackingScreen(orderId: order.id)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: kGreenSoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.delivery_dining_outlined,
                      color: kGreenDark,
                    ),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          order.shopName.isEmpty
                              ? 'طلب توصيل'
                              : order.shopName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          order.displayAddress.isEmpty
                              ? 'طلب توصيل'
                              : order.displayAddress,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                      child: StatusPill(
                          status: order.status, delivery: order.delivery)),
                ],
              ),
              const SizedBox(height: 14),
              OrderItemsList(order: order, compact: true),
              if (order.note.isNotEmpty) ...[
                const SizedBox(height: 5),
                Text(order.note,
                    style: const TextStyle(color: kMuted, height: 1.5)),
              ],
              if (order.total != null) ...[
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
                      child: Text(money(order.total!),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: kGreen,
                              fontSize: 17)),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
