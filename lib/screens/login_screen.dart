import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../theme.dart';
import '../widgets.dart';
import 'app_shell.dart';

// تسجيل الدخول زي المرجع: أفق المدينة فوق، شعار، متابعة بجوجل
// (Firebase Auth)، أو رقم الموبايل وكلمة السر، وزرار أخضر كبير.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool busy = false;
  bool obscure = true;
  String? error;
  final phone = TextEditingController();
  final password = TextEditingController();

  @override
  void dispose() {
    phone.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> google() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final account = await GoogleSignIn().signIn();
      if (account == null) {
        if (mounted) setState(() => busy = false);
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
          error =
              'لسه Firebase مش متربط. اربط مشروعك أو دوس تسجيل الدخول للعرض.';
        });
      }
    }
  }

  void _enter() => Navigator.pushReplacement(
      context, MaterialPageRoute(builder: (_) => const AppShell()));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kCream,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
          children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: Text('تسجيل الدخول',
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: kMuted)),
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [kMintSoft, kMint],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                borderRadius: BorderRadius.circular(28),
              ),
              padding: const EdgeInsets.only(top: 10),
              child: const CitySkyline(
                height: 118,
                color: kGreen,
                accent: kGold,
              ),
            ),
            const SizedBox(height: 18),
            const Center(child: AppLogo(size: 58, onGreen: false)),
            const SizedBox(height: 8),
            const Text(
              'أشمون في جيبك',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w800,
                color: kGreenDeep,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'أهلاً بيك في أشمون\nسجّل دخولك واطلب بسهولة من أي مكان في المدينة',
              textAlign: TextAlign.center,
              style: TextStyle(color: kMuted, height: 1.6, fontSize: 14.5),
            ),
            const SizedBox(height: 26),
            OutlinedButton.icon(
              onPressed: busy ? null : google,
              icon: const GoogleMark(size: 23),
              label: Flexible(
                  child: Text(busy ? 'جاري الدخول...' : 'المتابعة باستخدام Google',
                      maxLines: 1, overflow: TextOverflow.ellipsis)),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(58),
                textStyle: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w700, color: kInk),
              ),
            ),
            const SizedBox(height: 20),
            const Row(
              children: [
                Expanded(child: Divider()),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 14),
                  child: Text('أو', style: TextStyle(color: kMuted)),
                ),
                Expanded(child: Divider()),
              ],
            ),
            const SizedBox(height: 20),
            TextField(
              controller: phone,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.right,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'رقم الموبايل',
                hintText: '01xxxxxxxxx',
                prefixIcon: Icon(Icons.phone_outlined, color: kGreen),
                suffixText: '+20',
                suffixStyle: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: password,
              obscureText: obscure,
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.right,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: 'كلمة السر',
                prefixIcon:
                    const Icon(Icons.lock_outline_rounded, color: kGreen),
                suffixIcon: IconButton(
                  onPressed: () => setState(() => obscure = !obscure),
                  icon: Icon(
                    obscure
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    color: kMuted,
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () {},
                child: const Text('نسيت كلمة السر؟',
                    style: TextStyle(
                        color: kGreen, fontWeight: FontWeight.w700)),
              ),
            ),
            FilledButton(
              onPressed: _enter,
              child: const Text('تسجيل الدخول',
                  maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(error!,
                    style: const TextStyle(color: kRed, height: 1.5),
                    textAlign: TextAlign.center),
              ),
            const SizedBox(height: 20),
            const Text(
              'ليس لديك حساب؟ إنشاء حساب جديد',
              textAlign: TextAlign.center,
              style:
                  TextStyle(fontWeight: FontWeight.w700, color: kGreenDark),
            ),
            const SizedBox(height: 10),
            const Text(
              'بمتابعتك أنت توافق على الشروط والأحكام والخصوصية',
              textAlign: TextAlign.center,
              style: TextStyle(color: kMuted, fontSize: 12.5),
            ),
          ],
        ),
      ),
    );
  }
}
