import 'package:flutter/material.dart';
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
      context, MaterialPageRoute(builder: (_) => AppShell(key: ValueKey('shell-${user.role}-${user.id}-${user.shopId}'), user: user)));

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
      final googleSignIn = GoogleSignIn(
        scopes: const ['email', 'profile'],
        serverClientId: serverClientId.isEmpty ? null : serverClientId,
      );
      // اقفل اختيار جوجل القديم عشان الحساب الجديد ما يدخلش تلقائيًا
      // بحساب الشخص اللي كان مسجل قبل كده على نفس الموبايل.
      await googleSignIn.signOut();
      final account = await googleSignIn.signIn();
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

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 360;
    return Scaffold(
      backgroundColor: kCream,
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.fromLTRB(narrow ? 14 : 20, 8, narrow ? 14 : 20, 22),
          children: [
            const Align(
              alignment: Alignment.centerRight,
              child: Text('تسجيل الدخول',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: kInk)),
            ),
            // مدينة أشمون مرسومة ورا الشعار زي المرجع، من غير صورة تقيلة.
            SizedBox(
              height: narrow ? 178 : 205,
              child: Stack(
                alignment: Alignment.topCenter,
                children: [
                  Positioned(
                    left: -24, right: -24, bottom: 0,
                    child: Opacity(
                      opacity: .34,
                      child: CitySkyline(height: narrow ? 112 : 132, color: const Color(0xFFB99B62), accent: kGreen),
                    ),
                  ),
                  Positioned(
                    left: 0, right: 0, bottom: 0, height: 58,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter, end: Alignment.bottomCenter,
                          colors: [kCream.withValues(alpha: 0), kCream],
                        ),
                      ),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppLogo(size: narrow ? 58 : 66, onGreen: false),
                      const SizedBox(height: 2),
                      Text('أشمون', textAlign: TextAlign.center,
                          style: TextStyle(fontSize: narrow ? 39 : 45, height: 1.05, fontWeight: FontWeight.w900, color: kGreenDeep)),
                      Text('في جيبك', textAlign: TextAlign.center,
                          style: TextStyle(fontSize: narrow ? 29 : 34, height: 1.05, fontWeight: FontWeight.w900, color: kGreen)),
                    ],
                  ),
                ],
              ),
            ),
            const Text('أهلاً بيك في أشمون', textAlign: TextAlign.center,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: kInk)),
            const SizedBox(height: 5),
            const Text('سجّل دخولك واطلب واتابع بسهولة\nمن أي مكان في المدينة',
                textAlign: TextAlign.center,
                style: TextStyle(color: kMuted, height: 1.55, fontSize: 14.5)),
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: busy ? null : google,
              icon: busyAction == 'google'
                  ? const InlineLoader(color: kGreen, size: 20)
                  : const GoogleMark(size: 24),
              label: const Text('المتابعة باستخدام Google',
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.white,
                minimumSize: const Size.fromHeight(56),
                side: const BorderSide(color: kLine),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: kInk),
              ),
            ),
            const SizedBox(height: 14),
            const Row(children: [
              Expanded(child: Divider()),
              Padding(padding: EdgeInsets.symmetric(horizontal: 14),
                  child: Text('أو', style: TextStyle(color: kMuted, fontWeight: FontWeight.w800))),
              Expanded(child: Divider()),
            ]),
            const SizedBox(height: 14),
            _rolePicker(),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: kLine),
                boxShadow: kShadow,
              ),
              child: Column(children: [
                if (registerMode) ...[
                  TextField(
                    controller: name,
                    textDirection: TextDirection.rtl, textAlign: TextAlign.right,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'الاسم',
                      prefixIcon: Icon(Icons.person_outline_rounded, color: kGreen),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: phone,
                  textDirection: TextDirection.rtl, textAlign: TextAlign.right,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: 'رقم الموبايل', hintText: '01xxxxxxxxx',
                    prefixIcon: const Icon(Icons.phone_outlined, color: kGreen),
                    suffixIcon: Padding(
                      padding: const EdgeInsetsDirectional.only(end: 12),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const _EgyptFlag(), const SizedBox(width: 6),
                        const Text('+20', style: TextStyle(fontWeight: FontWeight.w800)),
                      ]),
                    ),
                    suffixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: password, obscureText: obscure,
                  textDirection: TextDirection.rtl, textAlign: TextAlign.right,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: 'كلمة المرور',
                    prefixIcon: const Icon(Icons.lock_outline_rounded, color: kGreen),
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => obscure = !obscure),
                      icon: Icon(obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: kMuted),
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: busy ? null : () => ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('كلمنا واتساب وهنساعدك ترجع حسابك بأمان'))),
                    child: const Text('نسيت كلمة المرور؟',
                        style: TextStyle(fontWeight: FontWeight.w800, color: kGreenDark)),
                  ),
                ),
                CircularLoaderButton(
                  busy: busyAction == 'form',
                  onPressed: busy ? null : _submit,
                  label: registerMode ? 'إنشاء الحساب' : 'تسجيل الدخول',
                  busyLabel: registerMode ? 'جاري إنشاء الحساب' : 'جاري تسجيل الدخول',
                ),
              ]),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Text(error!, style: const TextStyle(color: kRed, height: 1.5), textAlign: TextAlign.center),
              ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: busy ? null : () => setState(() {
                registerMode = !registerMode;
                if (registerMode) role = 'user';
                error = null;
              }),
              child: Text(registerMode ? 'عندي حساب، تسجيل الدخول' : 'ليس لديك حساب؟ إنشاء حساب جديد',
                  maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: kGreenDark)),
            ),
            const SizedBox(height: 6),
            const Text('بمتابعتك أنت توافق على الشروط والأحكام\nوسياسة الخصوصية',
                textAlign: TextAlign.center,
                style: TextStyle(color: kMuted, fontSize: 12.5, height: 1.6)),
            const SizedBox(height: 16),
            _developersSection(),
          ],
        ),
      ),
    );
  }

  Widget _developersSection() {
    return Center(
      child: TextButton.icon(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const DevelopersScreen()),
        ),
        icon: const Icon(Icons.code_rounded, size: 19, color: kGold),
        label: const Text(
          'المطورون',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w900,
            color: kGreenDeep,
          ),
        ),
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ),
    );
  }

  Widget _rolePicker() {
    const roles = [
      ('user', 'عميل عادي', Icons.person_outline_rounded),
      ('owner', 'صاحب محل', Icons.storefront_outlined),
      ('delivery', 'دليفري', Icons.delivery_dining_outlined),
      ('admin', 'إدارة', Icons.admin_panel_settings_outlined),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final (value, label, icon) in roles)
              SizedBox(
                width: width,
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
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                            color: role == value && !registerMode ? kGreen : kLine),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(icon,
                              size: 20,
                              color: role == value && !registerMode
                                  ? Colors.white
                                  : kGreen),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: role == value && !registerMode
                                        ? Colors.white
                                        : kInk)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _EgyptFlag extends StatelessWidget {
  const _EgyptFlag();
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: SizedBox(
          width: 27, height: 18,
          child: Column(children: const [
            Expanded(child: ColoredBox(color: Color(0xFFCE1126))),
            Expanded(child: ColoredBox(color: Colors.white)),
            Expanded(child: ColoredBox(color: Colors.black)),
          ]),
        ),
      );
}
