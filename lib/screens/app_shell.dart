import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../api_service.dart';
import '../models.dart';
import '../theme.dart';
import 'admin_screen.dart';
import 'delivery_screen.dart';
import 'home_screen.dart';
import 'login_screen.dart';
import 'notifications_screen.dart';
import 'orders_screen.dart';
import 'shops_screen.dart';
import 'owner_screen.dart';

// التنقل حسب الدور:
// - عميل عادي: الرئيسية / المتاجر / طلباتي / حسابي
// - صاحب محل: لوحة محله (طلبات ومنتجات) / الرئيسية / حسابي
// - إدارة: لوحة الإدارة (كل المحلات والطلبات والعمولة) / المتاجر / الطلبات / حسابي
class AppShell extends StatefulWidget {
  final AppUser user;
  const AppShell({super.key, required this.user});
  @override
  State<AppShell> createState() => _State();
}

class _State extends State<AppShell> {
  int index = 0;

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final List<Widget> pages;
    final List<NavigationDestination> destinations;
    if (user.isOwner) {
      pages = [
        OwnerScreen(shopId: user.shopId ?? 1, lockShop: true),
        const HomeScreen(),
        AccountScreen(user: user),
      ];
      destinations = const [
        NavigationDestination(
          icon: Icon(Icons.storefront_outlined),
          selectedIcon: Icon(Icons.storefront_rounded),
          label: 'محلي',
        ),
        NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home_rounded),
          label: 'الرئيسية',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline_rounded),
          selectedIcon: Icon(Icons.person_rounded),
          label: 'حسابي',
        ),
      ];
    } else if (user.isDelivery) {
      pages = [
        const DeliveryScreen(),
        const HomeScreen(),
        AccountScreen(user: user),
      ];
      destinations = const [
        NavigationDestination(
          icon: Icon(Icons.delivery_dining_outlined),
          selectedIcon: Icon(Icons.delivery_dining_rounded),
          label: 'طلباتي',
        ),
        NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home_rounded),
          label: 'الرئيسية',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline_rounded),
          selectedIcon: Icon(Icons.person_rounded),
          label: 'حسابي',
        ),
      ];
    } else if (user.isAdmin) {
      pages = [
        const AdminScreen(),
        const ShopsScreen(),
        OrdersScreen(key: ValueKey('orders-${user.role}-${user.id}')),
        AccountScreen(user: user),
      ];
      destinations = const [
        NavigationDestination(
          icon: Icon(Icons.admin_panel_settings_outlined),
          selectedIcon: Icon(Icons.admin_panel_settings_rounded),
          label: 'الإدارة',
        ),
        NavigationDestination(
          icon: Icon(Icons.storefront_outlined),
          selectedIcon: Icon(Icons.storefront_rounded),
          label: 'المتاجر',
        ),
        NavigationDestination(
          icon: Icon(Icons.receipt_long_outlined),
          selectedIcon: Icon(Icons.receipt_long_rounded),
          label: 'الطلبات',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline_rounded),
          selectedIcon: Icon(Icons.person_rounded),
          label: 'حسابي',
        ),
      ];
    } else {
      pages = [
        const HomeScreen(),
        const ShopsScreen(),
        OrdersScreen(key: ValueKey('orders-${user.role}-${user.id}')),
        AccountScreen(user: user),
      ];
      destinations = const [
        NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home_rounded),
          label: 'الرئيسية',
        ),
        NavigationDestination(
          icon: Icon(Icons.storefront_outlined),
          selectedIcon: Icon(Icons.storefront_rounded),
          label: 'المتاجر',
        ),
        NavigationDestination(
          icon: Icon(Icons.receipt_long_outlined),
          selectedIcon: Icon(Icons.receipt_long_rounded),
          label: 'طلباتي',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline_rounded),
          selectedIcon: Icon(Icons.person_rounded),
          label: 'حسابي',
        ),
      ];
    }
    final safeIndex = index.clamp(0, pages.length - 1);
    return Scaffold(
      backgroundColor: kCream,
      body: SafeArea(
          child: IndexedStack(index: safeIndex, children: pages)),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: kLine)),
        ),
        child: NavigationBar(
          selectedIndex: safeIndex,
          onDestinationSelected: (i) => setState(() => index = i),
          destinations: destinations,
        ),
      ),
    );
  }
}

// حسابي: بيانات الحساب والدور، وروابط حسب الصلاحية، وتسجيل خروج.
class AccountScreen extends StatelessWidget {
  final AppUser user;
  const AccountScreen({super.key, required this.user});

  // أي شاشة تتفتح من هنا لازم Scaffold كريمي: شاشات زي «طلباتي» مفيهاش
  // Scaffold أصلًا (عايشة جوه الشل)، ومن غيره الخلفية سودا والنص مسطر أصفر.
  void _push(BuildContext context, Widget screen) => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => Scaffold(
            backgroundColor: kCream,
            body: SafeArea(child: screen),
          ),
        ),
      );

  Future<void> _logout(BuildContext context) async {
    // نستنى مسح الجلسة قبل فتح الدخول، عشان حساب جديد ما يتكتبش
    // وبعدين يتمسح بعملية خروج قديمة لسه شغالة.
    await Api.logout();
    try {
      await GoogleSignIn().signOut();
    } catch (_) {}
    if (!context.mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final roleIcon = switch (user.role) {
      'admin' => Icons.admin_panel_settings_outlined,
      'owner' => Icons.storefront_outlined,
      'delivery' => Icons.delivery_dining_outlined,
      _ => Icons.person_outline_rounded,
    };
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
      children: [
        Text('حسابي', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 18),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: const LinearGradient(
              colors: [kGreenDeep, kGreen],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            boxShadow: kShadow,
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Positioned.fill(
                child: Image.network(
                  'https://images.unsplash.com/photo-1441986300917-64674bd600d8?auto=format&fit=crop&w=1000&q=70',
                  fit: BoxFit.cover,
                  cacheWidth: 900,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xE606402B), Color(0x990B6B45)],
                      begin: Alignment.centerRight,
                      end: Alignment.centerLeft,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: Colors.white.withValues(alpha: 0.35)),
                      ),
                      child: Icon(roleIcon, color: Colors.white, size: 31),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(user.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800)),
                          const SizedBox(height: 4),
                          Text(
                            '${user.roleLabel}${user.phone.isEmpty ? '' : ' • ${user.phone}'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 13.5),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        if (user.isOwner)
          _entry(
            context,
            icon: Icons.storefront_outlined,
            title: 'لوحة محلي',
            subtitle: 'طلبات التوصيل ومنتجات محلك',
            onTap: () => _push(
                context, OwnerScreen(shopId: user.shopId ?? 1, lockShop: true)),
          ),
        if (user.isAdmin) ...[
          _entry(
            context,
            icon: Icons.admin_panel_settings_outlined,
            title: 'لوحة الإدارة',
            subtitle: 'كل المحلات والطلبات والمبيعات والعمولة',
            onTap: () => _push(context, const AdminScreen()),
          ),
          const SizedBox(height: 13),
          _entry(
            context,
            icon: Icons.delivery_dining_outlined,
            title: 'التوصيل',
            subtitle: 'متابعة طلبات الدليفري وحالاتها',
            onTap: () => _push(context, const DeliveryScreen()),
          ),
        ],
        if (user.isDelivery)
          _entry(
            context,
            icon: Icons.delivery_dining_outlined,
            title: 'طلبات التوصيل وأرباحي',
            subtitle: 'الطلبات المتاحة واللي معاك وأرباحك',
            onTap: () => _push(context, const DeliveryScreen()),
          ),
        if (user.isUser)
          _entry(
            context,
            icon: Icons.receipt_long_outlined,
            title: 'طلباتي',
            subtitle: 'طلبات التوصيل وحالتها وتتبعها',
            onTap: () => _push(context, const OrdersScreen()),
          ),
        const SizedBox(height: 13),
        _entry(
          context,
          icon: Icons.notifications_none_rounded,
          title: 'الإشعارات',
          subtitle: user.isOwner
              ? 'الطلبات الجديدة اللي جات لمحلك'
              : 'تغيّر حالة طلباتك أول بأول',
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const NotificationsScreen()),
          ),
        ),
        const SizedBox(height: 13),
        _entry(
          context,
          icon: Icons.logout_rounded,
          title: 'تسجيل الخروج',
          subtitle: 'ارجع لشاشة الدخول واختر حسابًا آخر',
          danger: true,
          onTap: () => _logout(context),
        ),
      ],
    );
  }

  Widget _entry(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    bool danger = false,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: kLine),
        boxShadow: kShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: danger ? const Color(0xFFF7E3E1) : kGreenSoft,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(icon,
                    size: 27, color: danger ? kRed : kGreenDark),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              const Icon(Icons.arrow_back_ios_new_rounded,
                  size: 17, color: kMuted),
            ],
          ),
        ),
      ),
    );
  }
}
