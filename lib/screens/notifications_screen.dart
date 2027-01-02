import 'dart:async';
import 'package:flutter/material.dart';
import '../api_service.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'delivery_screen.dart';
import 'owner_screen.dart';
import 'tracking_screen.dart';

// إشعارات داخل التطبيق: طلب جديد لصاحب المحل، وتغيّر حالة الطلب للعميل.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _State();
}

class _State extends State<NotificationsScreen> {
  late Future<List<AppNotification>> _future;
  Timer? _timer;

  late final int? _accountId = Api.currentUser.value?.id;

  void _onAccountChanged() {
    if (!mounted || Api.currentUser.value?.id == _accountId) return;
    _timer?.cancel();
    setState(() => _future = Future.value(const <AppNotification>[]));
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  void initState() {
    super.initState();
    Api.currentUser.addListener(_onAccountChanged);
    _future = Api.notifications();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() => _future = Api.notifications());
    });
  }

  @override
  void dispose() {
    Api.currentUser.removeListener(_onAccountChanged);
    _timer?.cancel();
    super.dispose();
  }

  String _hideOrderNumber(String value) => value
      .replaceAll(RegExp(r'الدليفري قبل طلبك رقم \d+'), 'الدليفري قبل طلبك')
      .replaceAll(RegExp(r'طلبك رقم \d+\s*'), 'طلبك ')
      .replaceAll(RegExp(r'طلب رقم \d+'), 'طلبك')
      .replaceAll(RegExp(r'رقم الطلب\s*#?AS-?\d+', caseSensitive: false), 'طلبك')
      .replaceAll(RegExp(r'#AS-\d+', caseSensitive: false), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  String _displayTitle(AppNotification item) {
    if (!(Api.currentUser.value?.isUser ?? false)) return item.title;
    if (item.type == 'order_status') {
      return switch (item.status) {
        'pending' => 'طلبك مستني دليفري يقبله',
        'accepted' => 'الدليفري قبل طلبك',
        'preparing' => 'الدليفري بيستلم طلبك',
        'out_for_delivery' => 'طلبك خرج للتوصيل',
        'delivered' => 'طلبك تم توصيله',
        'rejected' => 'طلبك اترفض أو غير متوفر',
        _ => _hideOrderNumber(item.title),
      };
    }
    return _hideOrderNumber(item.title);
  }

  String _displayBody(AppNotification item) =>
      (Api.currentUser.value?.isUser ?? false)
          ? _hideOrderNumber(item.body)
          : item.body;

  Future<void> _refresh() async {
    setState(() => _future = Api.notifications());
    await _future;
  }

  Future<void> _open(AppNotification item) async {
    if (!item.isRead) {
      try {
        await Api.markNotificationRead(item.id);
      } catch (_) {}
    }
    if (!mounted) return;
    final user = Api.currentUser.value;
    if (item.orderId != null && user != null && user.isDelivery) {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const DeliveryScreen()),
      );
    } else if (item.orderId != null && user != null && user.isOwner) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => Scaffold(
            backgroundColor: kCream,
            body: SafeArea(
              child: OwnerScreen(shopId: user.shopId ?? item.shopId ?? 1, lockShop: true),
            ),
          ),
        ),
      );
    } else if (item.orderId != null) {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => TrackingScreen(orderId: item.orderId!)),
      );
    }
    if (mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kCream,
      appBar: AppBar(
        title: const Text('الإشعارات'),
        actions: [
          TextButton(
            onPressed: () async {
              try {
                await Api.markAllNotificationsRead();
                if (mounted) await _refresh();
              } catch (_) {}
            },
            child: const Text('تعليم الكل كمقروء'),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<List<AppNotification>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
              return const SkeletonList(message: 'بنجيب إشعاراتك...');
            }
            if (snap.hasError) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 80),
                  EmptyState(
                    icon: Icons.notifications_off_outlined,
                    title: 'مش قادرين نجيب الإشعارات',
                    subtitle: 'اتأكد من النت واسحب لتحت عشان تحدث',
                  ),
                ],
              );
            }
            final items = snap.data ?? const <AppNotification>[];
            if (items.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 80),
                  EmptyState(
                    icon: Icons.notifications_none_rounded,
                    title: 'مفيش إشعارات لسه',
                    subtitle: 'طلب جديد أو تغيير حالة طلبك هيظهر هنا',
                  ),
                ],
              );
            }
            return ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final item = items[i];
                final isNewOrder = item.type == 'new_order';
                return Material(
                  color: item.isRead ? Colors.white : kMintSoft,
                  borderRadius: BorderRadius.circular(18),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => _open(item),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: item.isRead ? kLine : kMint),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: isNewOrder ? kGoldSoft : kGreenSoft,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              isNewOrder
                                  ? Icons.receipt_long_rounded
                                  : Icons.local_shipping_outlined,
                              color: isNewOrder ? kGold : kGreenDark,
                            ),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _displayTitle(item),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    height: 1.45,
                                    fontWeight: item.isRead ? FontWeight.w700 : FontWeight.w900,
                                    color: kInk,
                                  ),
                                ),
                                if (_displayBody(item).isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    _displayBody(item),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: kMuted, height: 1.45),
                                  ),
                                ],
                                if (item.createdAt.isNotEmpty) ...[
                                  const SizedBox(height: 5),
                                  Text(
                                    item.createdAt.replaceFirst('T', ' ').split('.').first,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: kMuted, fontSize: 12),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (!item.isRead)
                            Container(
                              width: 10,
                              height: 10,
                              margin: const EdgeInsets.only(top: 5),
                              decoration: const BoxDecoration(color: kRed, shape: BoxShape.circle),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

// جرس إشعارات بشارة عدد غير المقروء، يحدث نفسه كل 15 ثانية.
class NotificationBell extends StatefulWidget {
  const NotificationBell({super.key});
  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> {
  Timer? _timer;
  void _onAccountChanged() => Api.refreshUnreadNotifications();

  @override
  void initState() {
    super.initState();
    Api.currentUser.addListener(_onAccountChanged);
    Api.refreshUnreadNotifications();
    _timer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => Api.refreshUnreadNotifications(),
    );
  }

  @override
  void dispose() {
    Api.currentUser.removeListener(_onAccountChanged);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: Api.unreadNotifications,
      builder: (context, unread, _) => Stack(
        clipBehavior: Clip.none,
        children: [
          Material(
            color: Colors.white,
            shape: const CircleBorder(side: BorderSide(color: kLine)),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const NotificationsScreen()),
                );
                Api.refreshUnreadNotifications();
              },
              child: const SizedBox(
                width: 42,
                height: 42,
                child: Icon(Icons.notifications_none_rounded, color: kGreenDark, size: 22),
              ),
            ),
          ),
          if (unread > 0)
            Positioned(
              top: -4,
              left: -4,
              child: Container(
                constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: kRed,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                child: Text(
                  unread > 99 ? '99+' : '$unread',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
