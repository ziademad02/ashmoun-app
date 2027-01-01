import 'package:flutter/material.dart';
import '../theme.dart';
import 'admin_screen.dart';
import 'delivery_screen.dart';
import 'home_screen.dart';
import 'orders_screen.dart';
import 'owner_screen.dart';

// الهيكل الرئيسي: شريط تنقل سفلي واضح (الرئيسية / طلباتي / المزيد).
class AppShell extends StatefulWidget {
  const AppShell({super.key});
  @override
  State<AppShell> createState() => _State();
}

class _State extends State<AppShell> {
  int index = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      const HomeScreen(),
      const HomeScreen(),
      const OrdersScreen(),
      const MoreScreen(),
    ];
    return Scaffold(
      body: SafeArea(child: IndexedStack(index: index, children: pages)),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: kLine)),
        ),
        child: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (i) => setState(() => index = i),
          destinations: const [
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
          ],
        ),
      ),
    );
  }
}

// المزيد: دخول صاحب المحل والتوصيل والإدارة، منفصلة عن تجربة العميل.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  void _push(BuildContext context, Widget screen) => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => screen),
      );

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
      children: [
        Text('المزيد', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 6),
        const Text('أقسام تشغيل المنصة لأصحاب المحلات وفريق التوصيل والإدارة',
            style: TextStyle(color: kMuted, height: 1.55)),
        const SizedBox(height: 26),
        _entry(
          context,
          icon: Icons.storefront_outlined,
          title: 'صفحة صاحب المحل',
          subtitle: 'استقبال الطلبات والحجوزات وإدارة المنتجات والخدمات',
          onTap: () => _push(context, const OwnerScreen()),
        ),
        const SizedBox(height: 14),
        _entry(
          context,
          icon: Icons.delivery_dining_outlined,
          title: 'التوصيل',
          subtitle: 'طلبات التوصيل المقبولة فقط ومشاركة الموقع أثناء التوصيل',
          onTap: () => _push(context, const DeliveryScreen()),
        ),
        const SizedBox(height: 14),
        _entry(
          context,
          icon: Icons.admin_panel_settings_outlined,
          title: 'لوحة الإدارة',
          subtitle: 'كل الطلبات والحجوزات والمبيعات والعمولة',
          onTap: () => _push(context, const AdminScreen()),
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
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: kGreenSoft,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(icon, size: 27, color: kGreenDark),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(subtitle,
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
