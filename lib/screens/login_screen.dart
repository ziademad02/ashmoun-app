import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../api_service.dart';
import '../demo_data.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'app_shell.dart';

// تسجيل الدخول باختيار نوع الحساب: عميل عادي / صاحب محل / إدارة المنصة.
// حسابات التجربة ظاهرة تحت، دوس على أي حساب يدخلك على طول للتجربة.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool busy = false;
  bool obscure = true;
  bool registerMode = false;
  String role = 'user';
  String? error;
  final name = TextEditingController();
  final phone = TextEditingController();
  final password = TextEditingController();

  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    password.dispose();
    super.dispose();
  }

  void _enter(AppUser user) => Navigator.pushReplacement(
      context, MaterialPageRoute(builder: (_) => AppShell(user: user)));

  Future<void> _submit() async {
    if (phone.text.trim().isEmpty || password.text.isEmpty) {
      setState(() => error = 'اكتب رقم الموبايل وكلمة السر');
      return;
    }
    if (registerMode && name.text.trim().isEmpty) {
      setState(() => error = 'اكتب اسمك عشان نعمل الحساب');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final user = registerMode
          ? await Api.register(
              name: name.text, phone: phone.text, password: password.text)
          : await Api.login(
              phone: phone.text, password: password.text, role: role);
      if (mounted) _enter(user);
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  Future<void> _demoLogin(DemoAccount account) async {
    setState(() {
      role = account.role;
      registerMode = false;
      phone.text = account.phone;
      password.text = account.password;
    });
    await _submit();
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
      final result = await FirebaseAuth.instance.signInWithCredential(cred);
      final user = AppUser(
        id: 0,
        name: result.user?.displayName ?? account.displayName ?? 'عميل أشمون',
        phone: result.user?.phoneNumber ?? '',
        email: account.email,
        role: 'user',
      );
      Api.currentUser.value = user;
      if (mounted) _enter(user);
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          error = 'الدخول بجوجل لسه مش متربط، استخدم رقم الموبايل أو حساب تجربة تحت.';
        });
      }
    }
  }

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
                      fontSize: 15, fontWeight: FontWeight.w700, color: kMuted)),
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: Stack(
                children: [
                  Image.network(
                    'https://images.unsplash.com/photo-1441986300917-64674bd600d8?auto=format&fit=crop&w=1000&q=70',
                    height: 150,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      height: 150,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                            colors: [kMintSoft, kMint],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter),
                      ),
                      child: const CitySkyline(
                          height: 118, color: kGreen, accent: kGold),
                    ),
                  ),
                  const Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Colors.transparent, Color(0x6606402B)],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const Center(child: AppLogo(size: 58, onGreen: false)),
            const SizedBox(height: 8),
            const Text(
              'أشمون في جيبك',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  color: kGreenDeep,
                  height: 1.25),
            ),
            const SizedBox(height: 6),
            const Text(
              'أهلاً بيك في أشمون\nاختر نوع حسابك وسجّل دخولك',
              textAlign: TextAlign.center,
              style: TextStyle(color: kMuted, height: 1.6, fontSize: 14.5),
            ),
            const SizedBox(height: 22),
            OutlinedButton.icon(
              onPressed: busy ? null : google,
              icon: const GoogleMark(size: 23),
              label: const Text('المتابعة باستخدام Google (عميل)',
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
                textStyle: const TextStyle(
                    fontSize: 15.5, fontWeight: FontWeight.w700, color: kInk),
              ),
            ),
            const SizedBox(height: 18),
            const Row(
              children: [
                Expanded(child: Divider()),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 14),
                  child: Text('أو',
                      style: TextStyle(
                          color: kMuted, fontWeight: FontWeight.w700)),
                ),
                Expanded(child: Divider()),
              ],
            ),
            const SizedBox(height: 18),
            _rolePicker(),
            const SizedBox(height: 18),
            if (registerMode) ...[
              TextField(
                controller: name,
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.right,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'الاسم',
                  prefixIcon: Icon(Icons.person_outline_rounded, color: kGreen),
                ),
              ),
              const SizedBox(height: 14),
            ],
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
              onSubmitted: (_) => _submit(),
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
                onPressed: busy
                    ? null
                    : () => ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text(
                                  'كلمنا واتساب وهنرجعلك حسابك، أو جرّب حسابات التجربة تحت')),
                        ),
                child: const Text('نسيت كلمة السر؟',
                    style: TextStyle(
                        fontWeight: FontWeight.w700, color: kGreenDark)),
              ),
            ),
            const SizedBox(height: 6),
            FilledButton(
              onPressed: busy ? null : _submit,
              child: Text(
                  busy
                      ? 'جاري الدخول...'
                      : registerMode
                          ? 'إنشاء حساب عميل'
                          : 'تسجيل الدخول',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(error!,
                    style: const TextStyle(color: kRed, height: 1.5),
                    textAlign: TextAlign.center),
              ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: busy
                  ? null
                  : () => setState(() {
                        registerMode = !registerMode;
                        if (registerMode) role = 'user';
                        error = null;
                      }),
              child: Text(
                  registerMode
                      ? 'عندي حساب، تسجيل الدخول'
                      : 'ليس لديك حساب؟ إنشاء حساب عميل جديد',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, color: kGreenDark)),
            ),
            const SizedBox(height: 26),
            const SectionTitle(
              title: 'حسابات للتجربة',
              subtitle: 'دوس على أي حساب وهيدخلك على طول. كلمة السر للكل: 123456',
            ),
            for (final account in demoAccounts) ...[
              _demoCard(account),
              const SizedBox(height: 11),
            ],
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

  Widget _rolePicker() {
    const roles = [
      ('user', 'عميل عادي', Icons.person_outline_rounded),
      ('owner', 'صاحب محل', Icons.storefront_outlined),
      ('admin', 'إدارة', Icons.admin_panel_settings_outlined),
    ];
    return Row(
      children: [
        for (final (value, label, icon) in roles) ...[
          Expanded(
            child: Material(
              color: role == value && !registerMode ? kGreen : Colors.white,
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: busy
                    ? null
                    : () => setState(() {
                          role = value;
                          registerMode = false;
                          error = null;
                        }),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 13),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                        color: role == value && !registerMode ? kGreen : kLine),
                  ),
                  child: Column(
                    children: [
                      Icon(icon,
                          size: 25,
                          color: role == value && !registerMode
                              ? Colors.white
                              : kGreen),
                      const SizedBox(height: 7),
                      Text(label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: role == value && !registerMode
                                  ? Colors.white
                                  : kInk)),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (value != 'admin') const SizedBox(width: 10),
        ],
      ],
    );
  }

  Widget _demoCard(DemoAccount account) {
    final icon = switch (account.role) {
      'admin' => Icons.admin_panel_settings_outlined,
      'owner' => Icons.storefront_outlined,
      _ => Icons.person_outline_rounded,
    };
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: kLine),
        boxShadow: kShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: busy ? null : () => _demoLogin(account),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                    color: kGreenSoft, borderRadius: BorderRadius.circular(15)),
                child: Icon(icon, color: kGreenDark, size: 26),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(account.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 15.5)),
                    const SizedBox(height: 3),
                    Text('${account.phone}  •  كلمة السر ${account.password}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            const TextStyle(color: kMuted, fontSize: 13)),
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
