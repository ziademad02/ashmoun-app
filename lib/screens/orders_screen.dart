import 'package:flutter/material.dart';
import '../api_service.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'tracking_screen.dart';

// طلبات العميل وحجوزاته في مكان واحد، مع تمييز واضح بين التوصيل والحجز.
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
    _orders = Api.orders();
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async => setState(() => _orders = Api.orders()),
      child: FutureBuilder<List<Order>>(
        future: _orders,
        builder: (context, snap) {
          if (snap.hasError) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
              children: const [
                SectionTitle(title: 'طلباتي وحجوزاتي'),
                EmptyState(
                  icon: Icons.cloud_off_outlined,
                  title: 'تعذر الاتصال بالخادم',
                  subtitle: 'تأكد أن الباك إند يعمل ثم اسحب للأسفل للتحديث',
                ),
              ],
            );
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final orders = snap.data!;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
            children: [
              ValueListenableBuilder<bool>(
                valueListenable: Api.demoMode,
                builder: (_, demo, __) =>
                    demo ? const OfflineBanner() : const SizedBox.shrink(),
              ),
              const SectionTitle(
                title: 'طلباتي وحجوزاتي',
                subtitle: 'تابع طلبات التوصيل وحالة الحجوزات',
              ),
              if (orders.isEmpty)
                const EmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: 'لا توجد طلبات بعد',
                  subtitle: 'أول طلب أو حجز تعمله هيظهر هنا',
                )
              else
                for (final order in orders) ...[
                  _orderCard(order),
                  const SizedBox(height: 14),
                ],
            ],
          );
        },
      ),
    );
  }

  Widget _orderCard(Order order) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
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
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: order.delivery ? kGreenSoft : kGoldSoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      order.delivery
                          ? Icons.delivery_dining_outlined
                          : Icons.event_available_outlined,
                      color: order.delivery ? kGreenDark : const Color(0xFF7A5A12),
                    ),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          order.shopName.isEmpty
                              ? (order.delivery ? 'طلب توصيل' : 'حجز خدمة')
                              : order.shopName,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${order.delivery ? 'طلب' : 'حجز'} رقم ${order.id}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  StatusPill(status: order.status, delivery: order.delivery),
                ],
              ),
              const SizedBox(height: 14),
              Text(order.summary,
                  style: const TextStyle(height: 1.55)),
              if (order.note.isNotEmpty) ...[
                const SizedBox(height: 5),
                Text(order.note,
                    style: const TextStyle(color: kMuted, height: 1.5)),
              ],
              if (!order.delivery && order.preferredTime.isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(Icons.schedule_outlined,
                        size: 17, color: kGreen),
                    const SizedBox(width: 6),
                    Text('الميعاد المطلوب: ${order.preferredTime}',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ],
                ),
              ],
              if (order.total != null) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(order.delivery ? 'الإجمالي عند الاستلام' : 'الإجمالي',
                        style: const TextStyle(color: kMuted)),
                    const Spacer(),
                    Text(money(order.total!),
                        style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: kGreen,
                            fontSize: 17)),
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
