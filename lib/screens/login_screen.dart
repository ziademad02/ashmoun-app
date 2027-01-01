import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../theme.dart';
import '../widgets.dart';
import 'home_screen.dart';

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
      if (mounted) {
        Navigator.pushReplacement(
            context, MaterialPageRoute(builder: (_) => const HomeScreen()));
      }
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
      context, MaterialPageRoute(builder: (_) => const HomeScreen()));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          const StreetIllustration(height: 300),
          Expanded(
            child: Transform.translate(
              offset: const Offset(0, -28),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(24, 30, 24, 24),
                decoration: const BoxDecoration(
                  color: kCream,
                  borderRadius:
                      BorderRadius.vertical(top: Radius.circular(32)),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'أهلاً بيك في أشمون في جيبك',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 27,
                            fontWeight: FontWeight.w800,
                            color: kInk),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'كل محلات وخدمات أشمون في مكان واحد،\nاطلب وتابع التوصيل لحد باب البيت',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: kMuted, height: 1.5),
                      ),
                      const SizedBox(height: 30),
                      OutlinedButton.icon(
                        onPressed: busy ? null : google,
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          side: const BorderSide(color: kLine),
                          foregroundColor: kInk,
                        ),
                        icon: const Text('G',
                            style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF4285F4))),
                        label:
                            Text(busy ? 'جاري الدخول...' : 'تسجيل الدخول بجوجل'),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          const Expanded(child: Divider(color: kLine)),
                          Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 12),
                            child: Text('أو',
                                style: TextStyle(color: kMuted)),
                          ),
                          const Expanded(child: Divider(color: kLine)),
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
              ),
            ),
          ),
        ],
      ),
    );
  }
}
