import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'demo_data.dart';
import 'models.dart';
import 'search_util.dart';
import 'ui_theme.dart';

// الباك إند المنشور مجانيًا على Vercel. كل نداءات التطبيق بتروح له.
// للتجربة المحلية: --dart-define=API_BASE=http://10.0.2.2:3000/api
const String kApiBase = String.fromEnvironment('API_BASE',
    defaultValue: 'https://ashmoun-backend.vercel.app/api');

// مهلة قصيرة: لو الباك إند مش شغال التطبيق يعرض البيانات الاحتياطية فورًا
// بدل ما يفضل في تحميل لا نهائي.
const Duration kApiTimeout = Duration(seconds: 5);
const Duration kAuthTimeout = Duration(seconds: 20);
// إنشاء/جلب الطلبات بيعدي على MySQL، فمهلة 5 ثواني كانت بتقطع
// الطلب قبل الحفظ. الطلبات لها مهلة أطول ومفيش fallback محلي.
const Duration kOrderTimeout = Duration(seconds: 25);

class Api {
  // true لما الباك إند مش متاح وبنعرض البيانات الاحتياطية المدمجة.
  static final ValueNotifier<bool> demoMode = ValueNotifier<bool>(false);

  // المستخدم الحالي بعد الدخول (user / owner / admin) وتوكنه بيتبعت مع كل طلب.
  static final ValueNotifier<AppUser?> currentUser =
      ValueNotifier<AppUser?>(null);
  static final ValueNotifier<int> unreadNotifications = ValueNotifier<int>(0);
  // يزيد بعد حفظ طلب جديد عشان «طلباتي» تحدث فورًا من غير إعادة فتح.
  static final ValueNotifier<int> ordersRevision = ValueNotifier<int>(0);
  // ثيم السيرفر (Server-driven UI). الافتراضي العادي البسيط.
  static final ValueNotifier<ServerUiTheme> uiTheme =
      ValueNotifier<ServerUiTheme>(ServerUiTheme.normal);

  // رقم جيل الجلسة: أي طلب شبكة بدأ بحساب وخلص بعد تبديل الحساب
  // نتيجته بتترمي، عشان بيانات الحساب القديم ما تظهرش للحساب الجديد.
  static int _sessionGeneration = 0;
  static int get sessionGeneration => _sessionGeneration;
  static bool isCurrentSession(int generation, int? userId) =>
      generation == _sessionGeneration && currentUser.value?.id == userId;

  static bool canAccessOrder(Order order, [AppUser? user]) {
    final u = user ?? currentUser.value;
    if (u == null) return false;
    if (u.isAdmin) return true;
    if (u.isOwner) return u.shopId == order.shopId;
    if (u.isDelivery) return order.deliveryUserId == u.id;
    if (order.customerUserId != null) return order.customerUserId == u.id;
    return u.phone.isNotEmpty && order.customerPhone == u.phone;
  }

  static Map<String, String> _headersFor({bool authenticated = true}) => {
        'Content-Type': 'application/json',
        'Cache-Control': 'no-cache',
        'Pragma': 'no-cache',
        if (authenticated && (currentUser.value?.token ?? '').isNotEmpty)
          'Authorization': 'Bearer ${currentUser.value!.token}',
      };
  static Map<String, String> get _headers => _headersFor();

  // آخر طلبات أكد السيرفر حفظها في الجلسة دي. دي مش بيانات تجريبية:
  // بتندمج مع قائمة السيرفر عشان الطلب الجديد يظهر فورًا في «طلباتي»
  // حتى لو نسخة serverless تانية لسه ما شافتوش لحظة الجلب.
  static final List<Order> _savedOrders = [];
  static final List<Product> _demoAddedProducts = [];
  static int _nextDemoProductId = 1000;

  static void _rememberSavedOrder(Order order) {
    _savedOrders.removeWhere((o) => o.id == order.id);
    _savedOrders.insert(0, order);
    ordersRevision.value++;
  }

  static Future<dynamic> _get(String p,
      {Duration timeout = kApiTimeout}) async {
    final r = await http
        .get(Uri.parse('$kApiBase$p'), headers: _headers)
        .timeout(timeout);
    if (r.statusCode >= 400) throw Exception('خطأ ${r.statusCode}');
    demoMode.value = false;
    return jsonDecode(utf8.decode(r.bodyBytes));
  }

  static Future<dynamic> _send(Future<http.Response> Function() run,
      {Duration timeout = kApiTimeout}) async {
    final r = await run().timeout(timeout);
    final body = utf8.decode(r.bodyBytes);
    if (r.statusCode >= 400) {
      try {
        throw Exception((jsonDecode(body) as Map)['error'] ?? body);
      } on FormatException {
        throw Exception(body);
      }
    }
    demoMode.value = false;
    return jsonDecode(body);
  }

  static Future<dynamic> _post(String p, Map<String, dynamic> b,
          {Duration timeout = kApiTimeout, bool authenticated = true}) =>
      _send(
        () => http.post(Uri.parse('$kApiBase$p'),
            headers: _headersFor(authenticated: authenticated),
            body: jsonEncode(b)),
        timeout: timeout,
      );

  static const _sessionKey = 'ashmoun_session_v1';

  static Future<void> _setSession(AppUser user) async {
    if ((user.token ?? '').isEmpty) {
      throw Exception('السيرفر مرجعش توكن دخول، جرّب تسجل دخول تاني');
    }
    final previousId = currentUser.value?.id;
    if (previousId != null && previousId != user.id) {
      _savedOrders.removeWhere((o) => o.customerUserId == previousId);
    }
    _sessionGeneration++;
    unreadNotifications.value = 0;
    currentUser.value = user;
    demoMode.value = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sessionKey, jsonEncode(user.toJson()));
  }

  // استرجاع الجلسة المحفوظة عند فتح التطبيق، والتحقق من التوكن لو السيرفر متاح.
  static Future<AppUser?> restoreSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_sessionKey);
      if (raw == null || raw.isEmpty) return null;
      final user = AppUser.fromJson(
          (jsonDecode(raw) as Map).cast<String, dynamic>());
      if ((user.token ?? '').isEmpty) {
        await prefs.remove(_sessionKey);
        return null;
      }
      _sessionGeneration++;
      unreadNotifications.value = 0;
      currentUser.value = user;
      try {
        final data = await _get('/auth/me');
        final serverUser = AppUser.fromJson(
            ((data as Map)['user'] as Map).cast<String, dynamic>(),
            token: user.token);
        if (serverUser.id != user.id ||
            serverUser.role != user.role ||
            serverUser.shopId != user.shopId) {
          await logout();
          return null;
        }
        currentUser.value = serverUser;
        await prefs.setString(_sessionKey, jsonEncode(serverUser.toJson()));
      } catch (e) {
        if (e.toString().contains('سجّل دخول') ||
            e.toString().contains('خطأ 401')) {
          await logout();
          return null;
        }
        // أوفلاين: خلي الجلسة زي ما هي، التوكن هيتبعت لما النت يرجع.
      }
      return currentUser.value;
    } catch (_) {
      return null;
    }
  }

  // نداء دخول بمهلة أطول وإعادة محاولة، عشان أول تشغيل للسيرفر
  // ما يوقعش صاحب المحل في حساب محلي من غير توكن.
  static Future<dynamic> _authPost(String path, Map<String, dynamic> body) async {
    Object? last;
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        return await _post(path, body, timeout: kAuthTimeout, authenticated: false);
      } catch (e) {
        last = e;
        if (!_isConnectionError(e)) rethrow;
      }
    }
    throw last!;
  }

  static Future<dynamic> _patch(String p, Map<String, dynamic> b,
          {Duration timeout = kApiTimeout}) =>
      _send(
        () => http.patch(Uri.parse('$kApiBase$p'),
            headers: _headers, body: jsonEncode(b)),
        timeout: timeout,
      );

  static Future<dynamic> _put(String p, Map<String, dynamic> b,
          {Duration timeout = kApiTimeout}) =>
      _send(
        () => http.put(Uri.parse('$kApiBase$p'),
            headers: _headers, body: jsonEncode(b)),
        timeout: timeout,
      );

  static Future<dynamic> _delete(String p,
          {Duration timeout = kApiTimeout}) =>
      _send(
        () => http.delete(Uri.parse('$kApiBase$p'), headers: _headers),
        timeout: timeout,
      );


  // دخول بحساب ودور: user / owner / admin.
  // لا يوجد دخول محلي احتياطي؛ لازم الباك إند يتحقق ويرجع توكن.
  static Future<AppUser> login({
    required String phone,
    required String password,
    required String role,
  }) async {
    try {
      final data = await _authPost('/auth/login',
          {'phone': phone.trim(), 'password': password, 'role': role});
      final user = AppUser.fromJson(
          (data['user'] as Map).cast<String, dynamic>(),
          token: data['token']?.toString());
      await _setSession(user);
      return user;
    } catch (e) {
      if (_isConnectionError(e)) {
        throw Exception('مش قادرين نوصل للسيرفر، اتأكد من النت وجرّب تاني');
      }
      rethrow;
    }
  }

  // إنشاء حساب عميل عادي جديد من الباك إند فقط.
  static Future<AppUser> register({
    required String name,
    required String phone,
    required String password,
  }) async {
    try {
      final data = await _authPost('/auth/register',
          {'name': name.trim(), 'phone': phone.trim(), 'password': password});
      final user = AppUser.fromJson(
          (data['user'] as Map).cast<String, dynamic>(),
          token: data['token']?.toString());
      await _setSession(user);
      return user;
    } catch (e) {
      if (_isConnectionError(e)) {
        throw Exception('مش قادرين نوصل للسيرفر، اتأكد من النت وجرّب تاني');
      }
      rethrow;
    }
  }

  // دخول جوجل من غير Firebase: idToken بيروح Express يتحقق منه
  // بـ GOOGLE_CLIENT_ID ويرجع JWT بتاعنا وحساب العميل.
  static Future<AppUser> googleLogin(String idToken) async {
    final data = await _authPost('/auth/google', {'idToken': idToken});
    final user = AppUser.fromJson(
        (data['user'] as Map).cast<String, dynamic>(),
        token: data['token']);
    await _setSession(user);
    return user;
  }

  static Future<void> logout() async {
    final previousId = currentUser.value?.id;
    if (previousId != null) {
      _savedOrders.removeWhere((o) => o.customerUserId == previousId);
    }
    _sessionGeneration++;
    currentUser.value = null;
    unreadNotifications.value = 0;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionKey);
  }

  static Future<List<ShopCategory>> categories() async {
    try {
      return (await _get('/categories') as List)
          .map((e) => ShopCategory.fromJson(e))
          .toList();
    } catch (_) {
      demoMode.value = true;
      return demoCategories;
    }
  }

  static Future<List<Shop>> shops(
      {int? categoryId, bool topRated = false}) async {
    try {
      final q = <String>[];
      if (categoryId != null) q.add('categoryId=$categoryId');
      if (topRated) q.add('sort=rating');
      final path = '/shops${q.isEmpty ? '' : '?${q.join('&')}'}';
      return (await _get(path) as List).map((e) => Shop.fromJson(e)).toList();
    } catch (_) {
      demoMode.value = true;
      var list = demoShops
          .where((s) => categoryId == null || s.categoryId == categoryId)
          .toList();
      if (topRated) {
        list.sort((a, b) => b.rating.compareTo(a.rating));
      }
      return list;
    }
  }

  // بحث فوري في كل المنتجات والمحلات. الباك إند الأول،
  // ولو وقع أو لسه نسخة قديمة من غير /search نبحث محليًا على طول.
  static Future<SearchResults> search(String query) async {
    final q = query.trim();
    if (q.isEmpty) return const SearchResults([], []);
    try {
      final data = await _get('/search?q=${Uri.encodeQueryComponent(q)}')
          as Map<String, dynamic>;
      final shops = ((data['shops'] ?? []) as List)
          .map((e) => Shop.fromJson((e as Map).cast<String, dynamic>()))
          .toList();
      final shopById = {for (final s in shops) s.id: s};
      final allShops = await Api.shops();
      for (final s in allShops) {
        shopById.putIfAbsent(s.id, () => s);
      }
      final hits = <ProductHit>[];
      for (final raw in ((data['products'] ?? []) as List)) {
        final j = (raw as Map).cast<String, dynamic>();
        final product = Product.fromJson(j);
        final shop = shopById[product.shopId];
        if (shop != null) hits.add(ProductHit(product, shop));
      }
      return SearchResults(hits, shops);
    } catch (_) {
      demoMode.value = true;
      return searchLocally(q, shops: demoShops, products: [
        ...demoProducts,
        ..._demoAddedProducts,
      ]);
    }
  }

  static Future<List<Product>> products(int shopId) async {
    try {
      return (await _get('/shops/$shopId/products') as List)
          .map((e) => Product.fromJson(e))
          .toList();
    } catch (_) {
      demoMode.value = true;
      return [
        ...demoProducts.where((p) => p.shopId == shopId),
        ..._demoAddedProducts.where((p) => p.shopId == shopId),
      ];
    }
  }

  static Future<List<dynamic>> reviews(int shopId) async {
    try {
      return await _get('/shops/$shopId/reviews') as List<dynamic>;
    } catch (_) {
      demoMode.value = true;
      return demoReviews[shopId] ?? const [];
    }
  }

  // إرسال تقييم العميل المسجل. السيرفر ياخد الاسم من الحساب،
  // وأي خطأ تحقق/دخول يرجع للواجهة بدل ما يتخزن محليًا بالغلط.
  static Future<Map<String, dynamic>> addReview(
      int shopId, int stars, String comment) async {
    final user = currentUser.value;
    if (user == null || (user.token ?? '').isEmpty) {
      throw Exception('سجّل دخول الأول عشان تقيّم المحل');
    }
    if (!user.isUser) {
      throw Exception('التقييم متاح للعملاء بس');
    }
    try {
      final data = await _post('/shops/$shopId/reviews',
          {'stars': stars, 'comment': comment.trim()});
      return (data as Map).cast<String, dynamic>();
    } catch (e) {
      if (_isConnectionError(e)) {
        throw Exception('مش قادرين نوصل للسيرفر، اتأكد من النت وجرّب تاني');
      }
      rethrow;
    }
  }

  // items: منتجات/خدمات مختارة بالضغط [{productId, quantity}]، وnote اختيارية.
  static Future<Order> createOrder(Map<String, dynamic> b) async {
    final user = currentUser.value;
    if (user == null || !user.isUser || (user.token ?? '').isEmpty) {
      throw Exception('سجّل دخول كعميل الأول عشان تعمل طلب');
    }
    final generation = _sessionGeneration;
    try {
      // لا نثق في أي customerUserId من الواجهة؛ السيرفر ياخده من التوكن.
      final payload = Map<String, dynamic>.from(b)..remove('customerUserId');
      final order = Order.fromJson(
          await _post('/orders', payload, timeout: kOrderTimeout));
      if (!isCurrentSession(generation, user.id)) {
        throw Exception('الحساب اتغير أثناء إرسال الطلب، راجع طلباتك من الحساب الصح');
      }
      if (order.id <= 0 || order.customerUserId != user.id) {
        throw Exception('السيرفر ما أكدش حفظ الطلب لحسابك، جرّب تاني');
      }
      _rememberSavedOrder(order);
      return order;
    } catch (e) {
      if (_isConnectionError(e)) {
        // ممنوع اختراع رقم طلب محلي: لو الحفظ ما تأكدش، العميل يعرف
        // إن الطلب ما اتبعتش بدل ما يشوف AS-2 وهمي و«طلباتي» فاضية.
        throw Exception(
            'مش قادرين نوصل للسيرفر، الطلب ما اتسجلش. اتأكد من النت وجرّب تاني');
      }
      rethrow;
    }
  }

  static bool _isConnectionError(Object e) {
    final s = e.toString();
    return e is TimeoutException ||
        s.contains('SocketException') ||
        s.contains('Failed host lookup') ||
        s.contains('Connection refused') ||
        s.contains('ClientException');
  }

  static Future<List<Order>> orders({String? status, int? shopId}) async {
    final user = currentUser.value;
    if (user == null || (user.token ?? '').isEmpty) return const [];
    final generation = _sessionGeneration;
    bool matches(Order o) =>
        o.delivery &&
        canAccessOrder(o, user) &&
        (status == null || o.status == status) &&
        (shopId == null || o.shopId == shopId);
    try {
      final q = <String>[
        if (status != null) 'status=$status',
        if (shopId != null) 'shopId=$shopId',
        't=${DateTime.now().millisecondsSinceEpoch}',
      ];
      final server = (await _get('/orders?${q.join('&')}',
                  timeout: kOrderTimeout) as List)
          .map((e) => Order.fromJson(e))
          .where(matches)
          .toList();
      if (!isCurrentSession(generation, user.id)) return const [];
      // الطلب اللي السيرفر أكد حفظه يظهر فورًا حتى لو القائمة اتأخرت.
      final byId = <int, Order>{
        for (final o in _savedOrders.where(matches)) o.id: o,
        for (final o in server) o.id: o,
      };
      return byId.values.toList()..sort((a, b) => b.id.compareTo(a.id));
    } catch (e) {
      if (!isCurrentSession(generation, user.id)) return const [];
      final saved = _savedOrders.where(matches).toList();
      if (saved.isNotEmpty) return saved;
      if (_isConnectionError(e)) {
        throw Exception('مش قادرين نوصل للسيرفر، اتأكد من النت واسحب للتحديث');
      }
      rethrow;
    }
  }

  // طلب واحد مباشرة من الباك إند لشاشة المتابعة، مع كسر أي كاش.
  // لو الباك إند وقع نرجع للنسخة المحلية بنفس الرقم.
  static Future<Order?> order(int id) async {
    final user = currentUser.value;
    if (user == null || (user.token ?? '').isEmpty) return null;
    final generation = _sessionGeneration;
    try {
      final bust = DateTime.now().millisecondsSinceEpoch;
      final data = await _get('/orders/$id?t=$bust', timeout: kOrderTimeout);
      if (!isCurrentSession(generation, user.id)) return null;
      final order = Order.fromJson((data as Map).cast<String, dynamic>());
      return canAccessOrder(order, user) ? order : null;
    } catch (_) {
      if (!isCurrentSession(generation, user.id)) return null;
      try {
        final list = await orders();
        final found = list.where((o) => o.id == id);
        if (found.isNotEmpty) return found.first;
      } catch (_) {}
      final local =
          _savedOrders.where((o) => o.id == id && canAccessOrder(o, user));
      return local.isEmpty ? null : local.first;
    }
  }

  // قبول بالسعر: total. رفض: rejectReason = not_available / closed / other.
  static Future<void> setOrderStatus(int id, String status,
      {double? total, String? rejectReason}) async {
    if ((currentUser.value?.token ?? '').isEmpty) {
      throw Exception('سجّل دخول الأول عشان تغيّر حالة الطلب');
    }
    try {
      final data = await _patch('/orders/$id/status', {
        'status': status,
        if (total != null) 'total': total,
        if (rejectReason != null) 'rejectReason': rejectReason,
      }, timeout: kOrderTimeout);
      final updated =
          Order.fromJson((data as Map).cast<String, dynamic>());
      _rememberSavedOrder(updated);
    } catch (e) {
      if (_isConnectionError(e)) {
        throw Exception('مش قادرين نوصل للسيرفر، الحالة ما اتغيرتش. جرّب تاني');
      }
      rethrow;
    }
  }

  static Future<void> sendLocation(int orderId, double lat, double lng) async {
    try {
      await _post('/orders/$orderId/location', {'lat': lat, 'lng': lng});
    } catch (_) {
      demoMode.value = true;
    }
  }

  static Future<dynamic> orderLocation(int orderId) async {
    try {
      return await _get('/orders/$orderId/location');
    } catch (_) {
      demoMode.value = true;
      return null;
    }
  }

  static Future<Product> addProduct(
      int shopId, String name, double price, String? imageUrl) async {
    // لا fallback محلي هنا: لو السيرفر رفض، صاحب المحل لازم يشوف السبب
    // بدل ما المنتج يظهر لحظة ويختفي بعد التحديث.
    return Product.fromJson(await _post(
        '/shops/$shopId/products',
        {'name': name, 'price': price, 'imageUrl': imageUrl},
        timeout: kOrderTimeout));
  }

  static Future<Product> updateProduct(
      int shopId, int productId, String name, double price,
      String? imageUrl) async {
    return Product.fromJson(await _patch(
        '/shops/$shopId/products/$productId',
        {'name': name, 'price': price, 'imageUrl': imageUrl},
        timeout: kOrderTimeout));
  }

  static Future<void> deleteProduct(int shopId, int productId) async {
    await _delete('/shops/$shopId/products/$productId',
        timeout: kOrderTimeout);
  }

  // إشعارات داخل التطبيق: طلب جديد لصاحب المحل وتغيّر حالة للعميل.
  static Future<List<AppNotification>> notifications() async {
    final user = currentUser.value;
    if (user == null || (user.token ?? '').isEmpty) return const [];
    final generation = _sessionGeneration;
    final data = await _get('/notifications');
    if (!isCurrentSession(generation, user.id)) return const [];
    final map = (data as Map).cast<String, dynamic>();
    unreadNotifications.value = (map['unread'] as num?)?.toInt() ?? 0;
    return ((map['items'] ?? []) as List)
        .map((e) => AppNotification.fromJson((e as Map).cast<String, dynamic>()))
        // دفاع إضافي: إشعار مربوط بحساب تاني لا يظهر أبدًا هنا.
        .where((n) => n.userId == null || n.userId == user.id ||
            (user.isOwner && n.type == 'new_order' && n.shopId == user.shopId))
        .toList();
  }

  static Future<void> refreshUnreadNotifications() async {
    try {
      await notifications();
    } catch (_) {
      // الشارة اختيارية؛ لا نعطل التطبيق لو السيرفر بطيء.
    }
  }

  static Future<void> markNotificationRead(int id) async {
    final user = currentUser.value;
    if (user == null) return;
    final generation = _sessionGeneration;
    await _patch('/notifications/$id/read', {});
    if (!isCurrentSession(generation, user.id)) return;
    if (unreadNotifications.value > 0) unreadNotifications.value--;
  }

  static Future<void> markAllNotificationsRead() async {
    final user = currentUser.value;
    if (user == null) return;
    final generation = _sessionGeneration;
    await _post('/notifications/read-all', {});
    if (!isCurrentSession(generation, user.id)) return;
    unreadNotifications.value = 0;
  }

  // حساب الدليفري: متاح/نشط/سجل/أرباح في رد واحد.
  static Future<Map<String, dynamic>> deliveryDashboard() async {
    final data = await _get('/delivery/orders', timeout: kOrderTimeout);
    return (data as Map).cast<String, dynamic>();
  }

  static Future<bool> setDeliveryAvailability(bool isAvailable) async {
    final data = await _post('/delivery/availability',
        {'isAvailable': isAvailable}, timeout: kOrderTimeout);
    final user = currentUser.value;
    if (user != null && user.isDelivery) {
      final updated = AppUser(
        id: user.id, name: user.name, phone: user.phone, email: user.email,
        role: user.role, shopId: user.shopId,
        isAvailable: isAvailable, token: user.token,
      );
      currentUser.value = updated;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_sessionKey, jsonEncode(updated.toJson()));
    }
    return (data as Map)['isAvailable'] == true;
  }

  static Future<Order> deliveryAction(int orderId, String action,
      {double? total}) async {
    try {
      final data = await _post('/delivery/orders/$orderId/$action',
          {if (total != null) 'total': total}, timeout: kOrderTimeout);
      final order = Order.fromJson((data as Map).cast<String, dynamic>());
      _rememberSavedOrder(order);
      return order;
    } catch (e) {
      if (_isConnectionError(e)) {
        throw Exception('مش قادرين نوصل للسيرفر، الحالة ما اتغيرتش. جرّب تاني');
      }
      rethrow;
    }
  }

  static Future<Shop> updateShopHours(int shopId,
      {String? openingTime, String? closingTime, bool? manualOpen}) async {
    final data = await _patch('/shops/$shopId/hours', {
      if (openingTime != null) 'openingTime': openingTime,
      if (closingTime != null) 'closingTime': closingTime,
      if (manualOpen != null) 'manualOpen': manualOpen,
    }, timeout: kOrderTimeout);
    return Shop.fromJson((data as Map).cast<String, dynamic>());
  }

  // جلب ثيم السيرفر. لو وقع، نفضل على العادي البسيط من غير ما نعطل التطبيق.
  static Future<ServerUiTheme> fetchUiTheme() async {
    try {
      final data = await _get('/ui-theme');
      final theme =
          ServerUiTheme.fromJson((data as Map).cast<String, dynamic>());
      uiTheme.value = theme;
      return theme;
    } catch (_) {
      return uiTheme.value;
    }
  }

  // الأدمن يبدل شكل التطبيق: normal | auto | christmas | ramadan | eid.
  static Future<ServerUiTheme> adminSetUiTheme(String mode) async {
    final data = await _put('/admin/ui-theme', {'mode': mode},
        timeout: kAuthTimeout);
    final theme =
        ServerUiTheme.fromJson((data as Map).cast<String, dynamic>());
    uiTheme.value = theme;
    return theme;
  }

  // إنشاء بيانات حقيقية من لوحة الإدارة (بدون fallback محلي).
  static Future<Map<String, dynamic>> adminCreateShop(
      Map<String, dynamic> body) async {
    final data = await _post('/admin/shops', body, timeout: kAuthTimeout);
    return (data as Map).cast<String, dynamic>();
  }

  static Future<Map<String, dynamic>> adminCreateOwner(
      Map<String, dynamic> body) async {
    final data = await _post('/admin/owners', body, timeout: kAuthTimeout);
    return (data as Map).cast<String, dynamic>();
  }

  static Future<Map<String, dynamic>> adminCreateCustomer(
      Map<String, dynamic> body) async {
    final data = await _post('/admin/customers', body, timeout: kAuthTimeout);
    return (data as Map).cast<String, dynamic>();
  }

  static Future<Map<String, dynamic>> adminCreateDelivery(
      Map<String, dynamic> body) async {
    final data = await _post('/admin/delivery', body, timeout: kAuthTimeout);
    return (data as Map).cast<String, dynamic>();
  }

  static Future<Product> adminCreateProduct(
      Map<String, dynamic> body) async {
    final data = await _post('/admin/products', body, timeout: kAuthTimeout);
    return Product.fromJson((data as Map).cast<String, dynamic>());
  }

  static Future<dynamic> adminSummary() async {
    try {
      return await _get('/admin/summary');
    } catch (_) {
      demoMode.value = true;
      final active = _savedOrders.where((o) => o.status != 'rejected');
      return {
        'orders': _savedOrders.length,
        'deliveryOrders': _savedOrders.where((o) => o.delivery).length,
        'listingShops': demoShops.where((s) => !s.delivery).length,
        'deliveryShops': demoShops.where((s) => s.delivery).length,
        'rejectedOrders':
            _savedOrders.where((o) => o.status == 'rejected').length,
        'shops': demoShops.length,
        'sales': active.fold<double>(0, (a, o) => a + (o.total ?? 0)),
        'commission': active.fold<double>(0, (a, o) => a + o.commission),
      };
    }
  }

  // لوحة الإدارة كاملة من الباك إند، ولو النسخة قديمة/واقعة بنحسبها
  // محليًا من الطلبات والمحلات والمنتجات عشان اللوحة تشتغل دايمًا.
  static Future<Map<String, dynamic>> adminOverview() async {
    try {
      final data = await _get('/admin/overview');
      return (data as Map).cast<String, dynamic>();
    } catch (_) {
      demoMode.value = true;
      final allOrders = await orders();
      final allShops = await shops();
      final cats = await categories();
      final catName = {for (final c in cats) c.id: c.name};
      final allProducts = <Product>[];
      for (final shop in allShops) {
        allProducts.addAll(await products(shop.id));
      }
      double salesOf(Iterable<Order> list) =>
          list.fold(0.0, (a, o) => a + (o.total ?? 0));
      double commissionOf(Iterable<Order> list) =>
          list.fold(0.0, (a, o) => a + o.commission);
      Map<String, dynamic> statsFor(int shopId) {
        final mine = allOrders.where((o) => o.shopId == shopId);
        final active = mine.where((o) => o.status != 'rejected');
        return {
          'orders': mine.length,
          'activeOrders': mine
              .where((o) => o.status != 'delivered' && o.status != 'rejected')
              .length,
          'delivered': mine.where((o) => o.status == 'delivered').length,
          'rejected': mine.where((o) => o.status == 'rejected').length,
          'sales': salesOf(active),
          'commission': commissionOf(active),
          'products': allProducts.where((p) => p.shopId == shopId).length,
        };
      }

      final active = allOrders.where((o) => o.status != 'rejected');
      final delivered = allOrders.where((o) => o.status == 'delivered');
      final shopById = {for (final s in allShops) s.id: s};
      return {
        'summary': {
          'orders': allOrders.length,
          'activeOrders': allOrders
              .where((o) => o.status != 'delivered' && o.status != 'rejected')
              .length,
          'deliveredOrders': delivered.length,
          'rejectedOrders':
              allOrders.where((o) => o.status == 'rejected').length,
          'shops': allShops.length,
          'deliveryShops': allShops.where((s) => s.delivery).length,
          'listingShops': allShops.where((s) => !s.delivery).length,
          'products': allProducts.length,
          'users': demoAccounts.length,
          'customers': demoAccounts.where((a) => a.role == 'user').length,
          'owners': demoAccounts.where((a) => a.role == 'owner').length,
          'deliveryDrivers': 0,
          'admins': demoAccounts.where((a) => a.role == 'admin').length,
          'sales': salesOf(active),
          'revenue': salesOf(active),
          'deliveredRevenue': salesOf(delivered),
          'commission': commissionOf(active),
          'averageOrder': active.isEmpty ? 0 : salesOf(active) / active.length,
          'commissionPercent': 10,
        },
        'statusCounts': {
          for (final st in [
            'pending', 'accepted', 'preparing',
            'out_for_delivery', 'delivered', 'rejected'
          ])
            st: allOrders.where((o) => o.status == st).length,
        },
        'perShop': [
          for (final shop in allShops)
            {
              'id': shop.id, 'name': shop.name, 'phone': shop.phone,
              'area': shop.area, 'imageUrl': shop.imageUrl,
              'delivery': shop.delivery, 'isOpen': shop.isOpen,
              'rating': shop.rating, 'ratingCount': shop.ratingCount,
              'categoryId': shop.categoryId,
              'categoryName': catName[shop.categoryId] ?? '',
              'owner': null,
              ...statsFor(shop.id),
            },
        ],
        'perDelivery': const [],
        'perOwner': [
          for (final a in demoAccounts.where((a) => a.role == 'owner'))
            {
              'id': demoAccounts.indexOf(a) + 1, 'name': a.name,
              'phone': a.phone, 'shopId': a.shopId,
              'shopName': shopById[a.shopId]?.name ?? '',
              ...statsFor(a.shopId ?? -1),
            },
        ],
        'orders': [
          for (final o in allOrders)
            {
              'id': o.id, 'shopId': o.shopId, 'shopName': o.shopName,
              'shopPhone': o.shopPhone, 'delivery': o.delivery,
              'customerName': o.customerName,
              'customerPhone': o.customerPhone, 'address': o.address,
              'locationName': o.displayAddress, 'note': o.note,
              'text': o.text, 'status': o.status,
              'rejectReason': o.rejectReason, 'total': o.total,
              'commission': o.commission, 'createdAt': o.createdAt,
              'categoryName': catName[shopById[o.shopId]?.categoryId] ?? '',
              'ownerName': '', 'ownerPhone': '',
              'items': o.items
                  .map((i) => {
                        'name': i.name, 'price': i.price,
                        'quantity': i.quantity, 'lineTotal': i.lineTotal, 'imageUrl': i.imageUrl,
                      })
                  .toList(),
            },
        ],
        'products': [
          for (final p in allProducts)
            {
              'id': p.id, 'shopId': p.shopId, 'name': p.name,
              'price': p.price, 'imageUrl': p.imageUrl,
              'shopName': shopById[p.shopId]?.name ?? '',
              'categoryName': catName[shopById[p.shopId]?.categoryId] ?? '',
              'delivery': shopById[p.shopId]?.delivery ?? false,
            },
        ],
        'users': [
          for (final a in demoAccounts)
            {
              'id': demoAccounts.indexOf(a) + 1, 'name': a.name,
              'phone': a.phone, 'role': a.role, 'shopId': a.shopId,
              'shopName': shopById[a.shopId]?.name ?? '',
              'orders': allOrders
                  .where((o) =>
                      o.customerPhone == a.phone && o.status != 'rejected')
                  .length,
              'sales': salesOf(allOrders.where((o) =>
                  o.customerPhone == a.phone && o.status != 'rejected')),
            },
        ],
        'categories': [
          for (final c in cats)
            {
              'id': c.id, 'name': c.name, 'delivery': c.delivery,
              'shops': allShops.where((s) => s.categoryId == c.id).length,
              'orders': allOrders
                  .where((o) => shopById[o.shopId]?.categoryId == c.id)
                  .length,
            },
        ],
      };
    }
  }
}
