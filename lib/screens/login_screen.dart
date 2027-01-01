import 'package:flutter/material.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../api_service.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'app_shell.dart';
import 'developers_screen.dart';

// تسجيل الدخول باختيار نوع الحساب: عميل عادي / صاحب محل / إدارة المنصة.
// حسابات الاختبار موجودة في الباك إند فقط، ولا تظهر بياناتها في التطبيق.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  String? busyAction;
  bool get busy => busyAction != null;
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
    if (busy) return;
    final latinPhone = phone.text.replaceAllMapped(
        RegExp(r'[٠-٩]'), (m) => '${'٠١٢٣٤٥٦٧٨٩'.indexOf(m.group(0)!)}');
    final cleanPhone = latinPhone.replaceAll(RegExp(r'[^0-9]'), '');
    final normalizedPhone = cleanPhone.startsWith('20') && cleanPhone.length == 12
        ? '0${cleanPhone.substring(2)}'
        : cleanPhone;
    if (!RegExp(r'^01[0125][0-9]{8}$').hasMatch(normalizedPhone)) {
      setState(() => error = 'اكتب رقم موبايل مصري صحيح من 11 رقم');
      return;
    }
    if (password.text.isEmpty || password.text.length > 128) {
      setState(() => error = 'اكتب كلمة السر');
      return;
    }
    if (registerMode && name.text.trim().length < 2) {
      setState(() => error = 'اكتب اسمك عشان نعمل الحساب');
      return;
    }
    if (registerMode &&
        (password.text.length < 8 ||
            !RegExp(r'[A-Za-z\u0600-\u06FF]').hasMatch(password.text) ||
            !RegExp(r'[0-9]').hasMatch(password.text))) {
      setState(() => error = 'كلمة السر 8 حروف على الأقل وفيها حرف ورقم');
      return;
    }
    setState(() {
      busyAction = 'form';
      error = null;
    });
    try {
      final user = registerMode
          ? await Api.register(
              name: name.text.trim(), phone: normalizedPhone, password: password.text)
          : await Api.login(
              phone: normalizedPhone, password: password.text, role: role);
      if (mounted) _enter(user);
    } catch (e) {
      if (mounted) {
        setState(() {
          busyAction = null;
          error = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  // دخول جوجل: google_sign_in يجيب idToken، وExpress يتحقق منه
  // ويرجع JWT بتاعنا. serverClientId هو Web OAuth Client ID نفسه
  // اللي في GOOGLE_CLIENT_ID على السيرفر:
  // flutter run --dart-define=GOOGLE_SERVER_CLIENT_ID=xxxx.apps.googleusercontent.com
  Future<void> google() async {
    setState(() {
      busyAction = 'google';
      error = null;
    });
    try {
      const serverClientId =
          String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID', defaultValue: '595380875883-qjo14mb7itkb4odhjfp6a1mgqpmn52u8.apps.googleusercontent.com');
      final account = await GoogleSignIn(
        scopes: const ['email', 'profile'],
        serverClientId: serverClientId.isEmpty ? null : serverClientId,
      ).signIn();
      if (account == null) {
        if (mounted) setState(() => busyAction = null);
        return;
      }
      final auth = await account.authentication;
      final idToken = auth.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw Exception(
            'جوجل مرجعش idToken، اتأكد من GOOGLE_SERVER_CLIENT_ID');
      }
      final user = await Api.googleLogin(idToken);
      if (mounted) _enter(user);
    } catch (e) {
      if (mounted) {
        setState(() {
          busyAction = null;
          error = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  // دخول فيسبوك: flutter_facebook_auth يجيب accessToken، وExpress
  // يتحقق منه عند Graph API ويرجع JWT بتاعنا.
  Future<void> facebook() async {
    setState(() {
      busyAction = 'facebook';
      error = null;
    });
    try {
      final result = await FacebookAuth.instance
          .login(permissions: const ['public_profile', 'email']);
      if (result.status == LoginStatus.cancelled) {
        if (mounted) setState(() => busyAction = null);
        return;
      }
      final token = result.accessToken?.tokenString;
      if (result.status != LoginStatus.success ||
          token == null ||
          token.isEmpty) {
        throw Exception(result.message ??
            'الدخول بفيسبوك لسه مش متربط، استخدم جوجل أو رقم الموبايل.');
      }
      final user = await Api.facebookLogin(token);
      if (mounted) _enter(user);
    } catch (e) {
      if (mounted) {
        setState(() {
          busyAction = null;
          error = e.toString().replaceFirst('Exception: ', '');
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
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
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
                    height: 128,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    cacheWidth: 900,
                    errorBuilder: (_, __, ___) => Container(
                      height: 128,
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
                  fontSize: 28,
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
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: busy ? null : google,
              icon: busyAction == 'google'
                  ? const InlineLoader(color: kGreen, size: 20)
                  : const GoogleMark(size: 23),
              label: const Text('المتابعة باستخدام Google (عميل)',
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
                textStyle: const TextStyle(
                    fontSize: 15.5, fontWeight: FontWeight.w700, color: kInk),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: busy ? null : facebook,
              icon: busyAction == 'facebook'
                  ? const InlineLoader(size: 20)
                  : const Icon(Icons.facebook_rounded, size: 24),
              label: const Text('المتابعة باستخدام Facebook (عميل)',
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF1877F2),
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(56),
                textStyle: const TextStyle(
                    fontSize: 15.5, fontWeight: FontWeight.w700),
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
                                  'كلمنا واتساب وهنساعدك ترجع حسابك بأمان')),
                        ),
                child: const Text('نسيت كلمة السر؟',
                    style: TextStyle(
                        fontWeight: FontWeight.w700, color: kGreenDark)),
              ),
            ),
            const SizedBox(height: 6),
            CircularLoaderButton(
              busy: busyAction == 'form',
              onPressed: busy ? null : _submit,
              label: registerMode ? 'إنشاء حساب عميل' : 'تسجيل الدخول',
              busyLabel: registerMode ? 'جاري إنشاء الحساب' : 'جاري تسجيل الدخول',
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
            const SizedBox(height: 14),
            const Text(
              'بمتابعتك أنت توافق على الشروط والأحكام والخصوصية',
              textAlign: TextAlign.center,
              style: TextStyle(color: kMuted, fontSize: 12.5),
            ),
            const SizedBox(height: 16),
            _developersSection(),
          ],
        ),
      ),
    );
  }

  Widget _developersSection() {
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
          MaterialPageRoute(builder: (_) => const DevelopersScreen()),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Row(
                children: [
                  Icon(Icons.code_rounded, color: kGold, size: 25),
                  SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      'المطورون',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: kGreenDeep,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 17,
                    color: kMuted,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const _DeveloperName(name: 'زياد عماد', initial: 'ز'),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Divider(height: 1),
              ),
              const _DeveloperName(name: 'محمد أشرف', initial: 'م'),
              const SizedBox(height: 10),
              const Text(
                'دوس هنا عشان تعرف فريق تطوير التطبيق',
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, color: kMuted, height: 1.5),
              ),
            ],
          ),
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

}

class _DeveloperName extends StatelessWidget {
  final String name;
  final String initial;

  const _DeveloperName({required this.name, required this.initial});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircleAvatar(
          radius: 20,
          backgroundColor: kGreenSoft,
          child: Text(
            initial,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: kGreenDark,
              height: 1,
            ),
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: kInk,
                  height: 1.25,
                ),
              ),
              const Text(
                'مطوّر تطبيق أشمون في جيبك',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: kMuted, height: 1.35),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
