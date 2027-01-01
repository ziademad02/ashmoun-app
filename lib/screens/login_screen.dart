import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../theme.dart';
import 'app_shell.dart';

// تسجيل جوجل عبر Firebase Auth فقط. لازم تضيف google-services.json من مشروع Firebase بتاعك.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool busy = false;
  String? error;

  Future<void> google() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final account = await GoogleSignIn().signIn();
      if (account == null) {
        setState(() => busy = false);
        return;
      }
      final auth = await account.authentication;
      final cred = GoogleAuthProvider.credential(
          accessToken: auth.accessToken, idToken: auth.idToken);
      await FirebaseAuth.instance.signInWithCredential(cred);
      if (mounted) _enter();
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          error = 'لسه Firebase مش متربط. اربط مشروعك أو دوس دخول للتجربة.';
        });
      }
    }
  }

  void _enter() => Navigator.pushReplacement(
      context, MaterialPageRoute(builder: (_) => const AppShell()));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          Expanded(
            flex: 5,
            child: Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [kGreenDeep, kGreenDark, kGreen],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
              ),
              child: Stack(
                children: [
                  Positioned(
                    top: -70,
                    left: -40,
                    child: Container(
                      width: 210,
                      height: 210,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white10, width: 36),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: -84,
                    right: -24,
                    child: Container(
                      width: 220,
                      height: 220,
                      decoration: const BoxDecoration(
                        color: Color(0x1AC79A3B),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(28, 36, 28, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: Colors.white12,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: Colors.white24),
                            ),
                            child: const Icon(Icons.location_city_outlined,
                                size: 32, color: kGoldSoft),
                          ),
                          const Spacer(),
                          const Text(
                            'أشمون\nفي جيبك',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 42,
                              fontWeight: FontWeight.w800,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'محلات التوصيل وخدمات الحجز في مدينة أشمون، في تطبيق واحد بسيط وواضح.',
                            style: TextStyle(
                                color: Colors.white70,
                                fontSize: 15.5,
                                height: 1.65),
                          ),
                          const SizedBox(height: 22),
                          const Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              _Feature(
                                  icon: Icons.delivery_dining_outlined,
                                  text: 'طلب وتتبع توصيل'),
                              _Feature(
                                  icon: Icons.event_available_outlined,
                                  text: 'حجز خدمات'),
                              _Feature(
                                  icon: Icons.star_outline_rounded,
                                  text: 'تقييمات وتعليقات'),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(26, 30, 26, 30),
            decoration: const BoxDecoration(
              color: kCream,
              borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'أهلاً بيك',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                      color: kInk),
                ),
                const SizedBox(height: 8),
                const Text(
                  'سجّل دخولك عشان تطلب وتحجز وتتابع طلباتك',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: kMuted, height: 1.55),
                ),
                const SizedBox(height: 26),
                OutlinedButton.icon(
                  onPressed: busy ? null : google,
                  icon: const Text('G',
                      style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF4285F4))),
                  label: Text(busy ? 'جاري الدخول...' : 'تسجيل الدخول بجوجل'),
                ),
                const SizedBox(height: 14),
                const Row(
                  children: [
                    Expanded(child: Divider()),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12),
                      child: Text('أو', style: TextStyle(color: kMuted)),
                    ),
                    Expanded(child: Divider()),
                  ],
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: _enter,
                  child: const Text('دخول للتجربة'),
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Text(error!,
                        style: const TextStyle(color: kRed),
                        textAlign: TextAlign.center),
                  ),
                const SizedBox(height: 18),
                const Text(
                  'بالدخول أنت موافق على شروط الاستخدام وسياسة الخصوصية',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: kMuted, fontSize: 12.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Feature extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Feature({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white10,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: kGoldSoft),
          const SizedBox(width: 6),
          Text(text,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
