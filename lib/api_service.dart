import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'demo_data.dart';
import 'models.dart';
import 'search_util.dart';

// الباك إند المنشور مجانيًا على Vercel. كل نداءات التطبيق بتروح له.
// للتجربة المحلية: --dart-define=API_BASE=http://10.0.2.2:3000/api
const String kApiBase = String.fromEnvironment('API_BASE',
    defaultValue: 'https://ashmoun-backend.vercel.app/api');

// مهلة قصيرة: لو الباك إند مش شغال التطبيق يعرض البيانات الاحتياطية فورًا
// بدل ما يفضل في تحميل لا نهائي.
const Duration kApiTimeout = Duration(seconds: 5);
const Duration kAuthTimeout = Duration(seconds: 20);

class Api {
  // true لما الباك إند مش متاح وبنعرض البيانات الاحتياطية المدمجة.
  static final ValueNotifier<bool> demoMode = ValueNotifier<bool>(false);

  // المستخدم الحالي بعد الدخول (user / owner / admin) وتوكنه بيتبعت مع كل طلب.
  static final ValueNotifier<AppUser?> currentUser =
      ValueNotifier<AppUser?>(null);
  static final ValueNotifier<int> unreadNotifications = ValueNotifier<int>(0);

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

  // طلبات/حجوزات اتعملت محليًا في الوضع الاحتياطي، عشان الفلو يكمل من غير سيرفر.
  // طلب جاهز لمحل صاحب الحساب عشان يشوفه حتى من غير باك إند.
  static final List<Order> _demoOrders = [
    Order.fromJson({
      'id': 1, 'shopId': 1, 'shopName': 'سوبر ماركت النور',
      'shopPhone': '01000000000', 'delivery': true,
      'customerUserId': 1, 'customerName': 'أحمد محمد', 'customerPhone': '01011111111',
      'address': 'شارع الجمهورية، بجوار صيدلية الشفاء، أشمون',
      'locationName': 'شارع الجمهورية، أشمون، المنوفية',
      'customerLat': 30.3075, 'customerLng': 30.9905,
      'shopLat': 30.3042, 'shopLng': 30.9845,
      'items': [
        {'productId': 1, 'name': 'سكر 1 كيلو', 'price': 35, 'quantity': 2, 'lineTotal': 70, 'imageUrl': 'https://images.unsplash.com/photo-1581441363689-1790c1cbf35d?auto=format&fit=crop&w=700&q=70'},
        {'productId': 2, 'name': 'زيت 1 لتر', 'price': 90, 'quantity': 1, 'lineTotal': 90, 'imageUrl': 'https://images.unsplash.com/photo-1474979266404-7eaacbcd87c5?auto=format&fit=crop&w=700&q=70'},
      ],
      'note': 'من فضلك اتصل قبل ما توصل',
      'text': 'سكر 1 كيلو ×2، زيت 1 لتر ×1',
      'status': 'pending', 'total': 160, 'commission': 16,
    }),
  ];
  static int _nextDemoOrderId = 2;
  static final List<Product> _demoAddedProducts = [];
  static int _nextDemoProductId = 1000;

  static Future<dynamic> _get(String p) async {
    final r = await http.get(Uri.parse('$kApiBase$p'), headers: _headers).timeout(kApiTimeout);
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
      _demoOrders.removeWhere((o) => o.customerUserId == previousId);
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

  static Future<dynamic> _patch(String p, Map<String, dynamic> b) => _send(
        () => http.patch(Uri.parse('$kApiBase$p'),
            headers: _headers, body: jsonEncode(b)),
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
      _demoOrders.removeWhere((o) => o.customerUserId == previousId);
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
      final order = Order.fromJson(await _post('/orders', b));
      if (!isCurrentSession(generation, user.id)) {
        throw Exception('الحساب اتغير أثناء إرسال الطلب، راجع طلباتك من الحساب الصح');
      }
      if (!canAccessOrder(order, user)) {
        throw Exception('الطلب اتسجل لحساب تاني، سجّل دخول من جديد وجرّب');
      }
      return order;
    } catch (e) {
      // خطأ تحقق من السيرفر (رسالة عربية) يظهر للمستخدم،
      // أما انقطاع الاتصال فيكمل محليًا في الوضع الاحتياطي.
      if (e is Exception && !_isConnectionError(e)) rethrow;
      demoMode.value = true;
      return _createDemoOrder(b);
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

  static Order _createDemoOrder(Map<String, dynamic> b) {
    final shop = demoShops.firstWhere(
      (s) => s.id == b['shopId'],
      orElse: () => demoShops.first,
    );
    // الدليل فقط: لا طلب ولا حجز حتى في الوضع الاحتياطي.
    if (!shop.delivery) {
      throw Exception('المكان ده دليل فقط، مفيهوش طلب ولا حجز. كلمه مكالمة أو واتساب');
    }
    final rawItems = (b['items'] as List?) ?? const [];
    final items = <Map<String, dynamic>>[];
    var total = 0.0;
    for (final raw in rawItems) {
      final product = [...demoProducts, ..._demoAddedProducts]
          .where((p) => p.id == raw['productId'] && p.shopId == shop.id);
      if (product.isEmpty) continue;
      final p = product.first;
      final qty = (raw['quantity'] as num).toInt();
      total += p.price * qty;
      items.add({
        'productId': p.id,
        'name': p.name,
        'price': p.price,
        'quantity': qty,
        'lineTotal': p.price * qty, 'imageUrl': p.imageUrl,
      });
    }
    final note = (b['note'] ?? '').toString();
    final order = Order.fromJson({
      'id': _nextDemoOrderId++,
      'shopId': shop.id,
      'shopName': shop.name,
      'shopPhone': shop.phone,
      'delivery': shop.delivery,
      'customerUserId': currentUser.value?.id,
      'customerName': b['customerName'] ?? '',
      'customerPhone': b['customerPhone'] ?? '',
      'address': b['address'] ?? '',
      'locationName': b['locationName'] ?? '',
      'shopLat': shop.lat, 'shopLng': shop.lng,
      'customerLat': b['customerLat'], 'customerLng': b['customerLng'],
      'items': items,
      'note': note,
      'text': items.isEmpty
          ? note
          : items.map((i) => '${i['name']} ×${i['quantity']}').join('، '),
      'status': 'pending',
      'total': items.isEmpty ? null : total,
      'commission': items.isEmpty ? 0 : total * 0.1,
    });
    _demoOrders.insert(0, order);
    return order;
  }

  static Future<List<Order>> orders({String? status, int? shopId}) async {
    final user = currentUser.value;
    if (user == null || (user.token ?? '').isEmpty) return const [];
    final generation = _sessionGeneration;
    try {
      final q = <String>[
        if (status != null) 'status=$status',
        if (shopId != null) 'shopId=$shopId',
      ];
      final list = (await _get('/orders${q.isEmpty ? '' : '?${q.join('&')}'}')
              as List)
          .map((e) => Order.fromJson(e))
          .toList();
      if (!isCurrentSession(generation, user.id)) return const [];
      return list
          .where((o) => o.delivery && canAccessOrder(o, user))
          .toList();
    } catch (_) {
      if (!isCurrentSession(generation, user.id)) return const [];
      demoMode.value = true;
      return _demoOrders
          .where((o) => o.delivery && canAccessOrder(o, user))
          .where((o) => status == null || o.status == status)
          .where((o) => shopId == null || o.shopId == shopId)
          .toList();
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
      final data = await _get('/orders/$id?t=$bust');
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
          _demoOrders.where((o) => o.id == id && canAccessOrder(o, user));
      return local.isEmpty ? null : local.first;
    }
  }

  // قبول بالسعر: total. رفض: rejectReason = not_available / closed / other.
  static Future<void> setOrderStatus(int id, String status,
      {double? total, String? rejectReason}) async {
    // حساب محلي من غير توكن (السيرفر كان واقع وقت الدخول):
    // نفذ محليًا بدل ما نبعت طلب من غير Authorization ويترد 401.
    if ((currentUser.value?.token ?? '').isEmpty) {
      demoMode.value = true;
      _setDemoOrderStatus(id, status, total: total, rejectReason: rejectReason);
      return;
    }
    try {
      await _patch('/orders/$id/status', {
        'status': status,
        if (total != null) 'total': total,
        if (rejectReason != null) 'rejectReason': rejectReason,
      });
    } catch (e) {
      if (e is Exception && !_isConnectionError(e)) rethrow;
      demoMode.value = true;
      _setDemoOrderStatus(id, status, total: total, rejectReason: rejectReason);
    }
  }

  static void _setDemoOrderStatus(int id, String status,
      {double? total, String? rejectReason}) {
    if (status == 'completed') {
      throw Exception('الحالة دي مش لطلبات التوصيل');
    }
    final index = _demoOrders.indexWhere((o) => o.id == id);
    if (index < 0) return;
    final o = _demoOrders[index];
    _demoOrders[index] = Order.fromJson({
      'id': o.id,
      'shopId': o.shopId,
      'shopName': o.shopName,
      'shopPhone': o.shopPhone,
      'delivery': o.delivery,
      'customerUserId': o.customerUserId,
      'customerName': o.customerName,
      'customerPhone': o.customerPhone,
      'address': o.address,
      'locationName': o.locationName,
      'shopLat': o.shopLat, 'shopLng': o.shopLng,
      'customerLat': o.customerLat, 'customerLng': o.customerLng,
      'createdAt': o.createdAt,
      'items': o.items
          .map((i) => {
                'productId': i.productId,
                'name': i.name,
                'price': i.price,
                'quantity': i.quantity,
                'lineTotal': i.lineTotal, 'imageUrl': i.imageUrl,
              })
          .toList(),
      'note': o.note,
      'text': o.text,
      'status': status,
      'rejectReason': status == 'rejected' ? (rejectReason ?? 'other') : null,
      'total': total ?? o.total,
      'commission': status == 'rejected'
          ? 0
          : ((total ?? o.total) == null ? 0 : (total ?? o.total)! * 0.1),
    });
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
    try {
      return Product.fromJson(await _post('/shops/$shopId/products',
          {'name': name, 'price': price, 'imageUrl': imageUrl}));
    } catch (_) {
      demoMode.value = true;
      final product = Product.fromJson({
        'id': _nextDemoProductId++,
        'shopId': shopId,
        'name': name,
        'price': price,
        'imageUrl': null,
      });
      _demoAddedProducts.add(product);
      return product;
    }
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
      final active = _demoOrders.where((o) => o.status != 'rejected');
      return {
        'orders': _demoOrders.length,
        'deliveryOrders': _demoOrders.where((o) => o.delivery).length,
        'listingShops': demoShops.where((s) => !s.delivery).length,
        'deliveryShops': demoShops.where((s) => s.delivery).length,
        'rejectedOrders':
            _demoOrders.where((o) => o.status == 'rejected').length,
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
                        'quantity': i.quantity, 'lineTotal': i.lineTotal, 'imageUrl': i.imageUrl, 'imageUrl': i.imageUrl,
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
