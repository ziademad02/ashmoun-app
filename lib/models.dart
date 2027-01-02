double _num(dynamic v) => v == null ? 0 : (v as num).toDouble();
bool _bool(dynamic v) => v == true || v == 1;

// قاعدة ثابتة: التوصيل فقط لصيدليات ومطاعم وسوبر ماركت.
// أي قسم تاني دليل فقط (تفاصيل وتقييمات ومكالمة/واتساب)، بلا حجز ولا طلب.
const deliveryCategoryNames = {'سوبر ماركت', 'صيدلية', 'صيدليات', 'مطاعم'};
const deliveryCategoryIds = {1, 2, 3};
bool isDeliveryCategoryName(String name) =>
    deliveryCategoryNames.contains(name.trim());


// صور احتياطية من جهة التطبيق: لو الباك إند لسه نسخة قديمة من غير صور،
// الواجهة تفضل بصور حقيقية بدل أيقونات فاضية.
const _categoryImages = {
  1: 'https://images.unsplash.com/photo-1542838132-92c53300491e?auto=format&fit=crop&w=700&q=70',
  2: 'https://images.unsplash.com/photo-1587854692152-cbe660dbde88?auto=format&fit=crop&w=700&q=70',
  3: 'https://images.unsplash.com/photo-1517248135467-4c7edcad34c4?auto=format&fit=crop&w=700&q=70',
  4: 'https://images.unsplash.com/photo-1534438327276-14e5300c3a48?auto=format&fit=crop&w=700&q=70',
  5: 'https://images.unsplash.com/photo-1503951914875-452162b0f3f1?auto=format&fit=crop&w=700&q=70',
  6: 'https://images.unsplash.com/photo-1607472586893-edb57bdc0e39?auto=format&fit=crop&w=700&q=70',
  7: 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?auto=format&fit=crop&w=700&q=70',
  8: 'https://images.unsplash.com/photo-1524178232363-1fb2b075b655?auto=format&fit=crop&w=700&q=70',
};
// مواقع المحلات في أشمون (احتياطي لو الباك إند لسه من غير إحداثيات).
const _shopCoords = <int, (double, double)>{
  1: (30.3042, 30.9845), 2: (30.3018, 30.9812), 3: (30.2980, 30.9900),
  4: (30.3050, 30.9760), 5: (30.3005, 30.9870), 6: (30.3028, 30.9790),
  7: (30.2975, 30.9830), 8: (30.3060, 30.9890), 9: (30.2950, 30.9780),
  10: (30.3035, 30.9920),
};
const ashmounCenter = (30.3020, 30.9850);
double? _coord(dynamic v) =>
    v == null || (v as num) == 0 ? null : (v as num).toDouble();

const _shopImages = {
  1: 'https://images.unsplash.com/photo-1542838132-92c53300491e?auto=format&fit=crop&w=900&q=70',
  2: 'https://images.unsplash.com/photo-1587854692152-cbe660dbde88?auto=format&fit=crop&w=900&q=70',
  3: 'https://images.unsplash.com/photo-1534438327276-14e5300c3a48?auto=format&fit=crop&w=900&q=70',
  4: 'https://images.unsplash.com/photo-1607472586893-edb57bdc0e39?auto=format&fit=crop&w=900&q=70',
  5: 'https://images.unsplash.com/photo-1555939594-58d7cb561ad1?auto=format&fit=crop&w=900&q=70',
  6: 'https://images.unsplash.com/photo-1503951914875-452162b0f3f1?auto=format&fit=crop&w=900&q=70',
  7: 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?auto=format&fit=crop&w=900&q=70',
  8: 'https://images.unsplash.com/photo-1524178232363-1fb2b075b655?auto=format&fit=crop&w=900&q=70',
  9: 'https://images.unsplash.com/photo-1540420773420-3366772f4999?auto=format&fit=crop&w=900&q=70',
  10: 'https://images.unsplash.com/photo-1513104890138-7c749659a591?auto=format&fit=crop&w=900&q=70',
};

class ShopCategory {
  final int id;
  final String name;
  final String icon;
  final String? imageUrl;
  final bool delivery; // true: توصيل، false: دليل فقط
  ShopCategory.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        name = j['name'],
        icon = j['icon'] ?? 'shop',
        imageUrl = j['imageUrl'] ?? _categoryImages[j['id']],
        delivery = isDeliveryCategoryName('${j['name'] ?? ''}');
}

class Shop {
  final int id;
  final int categoryId;
  final String name;
  final String description;
  final String phone;
  final String? imageUrl;
  final bool delivery;
  final bool isOpen;
  final bool manualOpen;
  final String openingTime;
  final String closingTime;
  final String hoursLabel;
  final String area;
  final int? etaMinutes;
  final double? deliveryFee;
  final double rating;
  final int ratingCount;
  final double lat;
  final double lng;
  Shop.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        categoryId = j['categoryId'],
        name = j['name'],
        description = j['description'] ?? '',
        phone = j['phone'] ?? '',
        imageUrl = j['imageUrl'] ?? _shopImages[j['id']] ?? _categoryImages[j['categoryId']],
        // القسم يحكم: خارج الثلاثة لا توصيل حتى لو العلامة جت غلط.
        delivery = deliveryCategoryIds.contains(j['categoryId']),
        isOpen = j['openNow'] != null
            ? _bool(j['openNow'])
            : (j['isOpen'] == null ? true : _bool(j['isOpen'])),
        manualOpen = j['manualOpen'] == null
            ? (j['isOpen'] == null ? true : _bool(j['isOpen']))
            : _bool(j['manualOpen']),
        openingTime = j['openingTime']?.toString() ?? '09:00',
        closingTime = j['closingTime']?.toString() ?? '23:00',
        hoursLabel = j['hoursLabel']?.toString() ??
            ((j['openingTime'] ?? '09:00') == (j['closingTime'] ?? '23:00')
                ? 'مفتوح 24 ساعة'
                : 'من ${j['openingTime'] ?? '09:00'} لحد ${j['closingTime'] ?? '23:00'}'),
        area = j['area'] ?? '',
        etaMinutes = deliveryCategoryIds.contains(j['categoryId']) &&
                j['etaMinutes'] != null
            ? (j['etaMinutes'] as num).toInt()
            : null,
        deliveryFee = deliveryCategoryIds.contains(j['categoryId']) &&
                j['deliveryFee'] != null
            ? _num(j['deliveryFee'])
            : null,
        rating = _num(j['rating']),
        ratingCount = j['ratingCount'] ?? 0,
        lat = _coord(j['lat']) ?? _shopCoords[j['id']]?.$1 ?? ashmounCenter.$1,
        lng = _coord(j['lng']) ?? _shopCoords[j['id']]?.$2 ?? ashmounCenter.$2;
}

class Product {
  final int id;
  final int shopId;
  final String name;
  final double price;
  final String? imageUrl;
  Product.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        shopId = j['shopId'],
        name = j['name'],
        price = _num(j['price']),
        imageUrl = j['imageUrl'] ?? _shopImages[j['shopId']];
}

class OrderItem {
  final int productId;
  final String name;
  final double price;
  final int quantity;
  final double lineTotal;
  final String? imageUrl;
  OrderItem.fromJson(Map<String, dynamic> j)
      : productId = j['productId'] ?? 0,
        name = j['name'] ?? '',
        price = _num(j['price']),
        quantity = j['quantity'] ?? 1,
        lineTotal = _num(j['lineTotal']) == 0
            ? _num(j['price']) * ((j['quantity'] ?? 1) as num)
            : _num(j['lineTotal']),
        imageUrl = j['imageUrl'];
}

class Order {
  final int id;
  final int shopId;
  final int? customerUserId;
  final String shopName;
  final String shopPhone;
  final bool delivery; // الطلبات للتوصيل فقط
  final String customerName;
  final String customerPhone;
  final String address;
  // اسم مكان GPS من OpenStreetMap (أو إحداثيات لو الاسم مجاش).
  final String locationName;
  final String text;
  final String note;
  final List<OrderItem> items;
  final String status;
  final String? rejectReason;
  final double? total;
  final double commission;
  final double deliveryFee;
  final int? deliveryUserId;
  final String deliveryName;
  final String deliveryPhone;
  final String? acceptedAt;
  final String? pickedUpAt;
  final String? deliveredAt;
  final double shopLat;
  final double shopLng;
  final double customerLat;
  final double customerLng;
  final bool hasShopLocation;
  final bool hasCustomerLocation;
  final String createdAt;
  Order.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        shopId = j['shopId'],
        customerUserId = (j['customerUserId'] as num?)?.toInt(),
        shopName = j['shopName'] ?? '',
        shopPhone = j['shopPhone'] ?? '',
        delivery = _bool(j['delivery']),
        customerName = j['customerName'] ?? '',
        customerPhone = j['customerPhone'] ?? '',
        address = j['address'] ?? '',
        locationName = j['locationName'] ?? '',
        text = j['text'] ?? '',
        note = j['note'] ?? '',
        // إزالة تكرار المنتجات لو وصلت مكررة من القاعدة.
        items = {
          for (final e in ((j['items'] ?? []) as List))
            (e as Map<String, dynamic>)['productId']:
                OrderItem.fromJson(e)
        }.values.toList(),
        status = (j['status'] ?? 'pending').toString().trim().toLowerCase(),
        rejectReason = j['rejectReason'],
        total = j['total'] == null ? null : _num(j['total']),
        commission = _num(j['commission']),
        deliveryFee = _num(j['deliveryFee']),
        deliveryUserId = (j['deliveryUserId'] as num?)?.toInt(),
        deliveryName = j['deliveryName'] ?? '',
        deliveryPhone = j['deliveryPhone'] ?? '',
        acceptedAt = j['acceptedAt']?.toString(),
        pickedUpAt = j['pickedUpAt']?.toString(),
        deliveredAt = j['deliveredAt']?.toString(),
        shopLat = _coord(j['shopLat']) ??
            _shopCoords[j['shopId']]?.$1 ??
            ashmounCenter.$1,
        shopLng = _coord(j['shopLng']) ??
            _shopCoords[j['shopId']]?.$2 ??
            ashmounCenter.$2,
        customerLat = _coord(j['customerLat']) ??
            ((_coord(j['shopLat']) ??
                    _shopCoords[j['shopId']]?.$1 ??
                    ashmounCenter.$1) +
                0.0033),
        customerLng = _coord(j['customerLng']) ??
            ((_coord(j['shopLng']) ??
                    _shopCoords[j['shopId']]?.$2 ??
                    ashmounCenter.$2) +
                0.006),
        hasShopLocation = _coord(j['shopLat']) != null && _coord(j['shopLng']) != null,
        hasCustomerLocation =
            _coord(j['customerLat']) != null && _coord(j['customerLng']) != null,
        createdAt = j['createdAt'] ?? '';

  // العنوان اللي يظهر للعميل والدليفري والمحل والإدارة: الشارع الكامل.
  // «أشمون» لوحدها عنوان عام وما تغطيش أبدًا على شارع مكتوب أو GPS دقيق.
  String get displayAddress {
    String clean(String value) => value
        .replaceAll(RegExp(r'،?\s*نقطة التوصيل:\s*-?\d+\.\d+\s*,\s*-?\d+\.\d+'), '')
        .replaceAll(RegExp(r'^-?\d+\.\d+\s*,\s*-?\d+\.\d+$'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    String normalize(String value) => clean(value)
        .replaceAll(RegExp(r'[أإآ]'), 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll(RegExp(r'[،,؛;.\-_/()]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    bool detailed(String value) {
      final n = normalize(value);
      const vague = {
        '', 'اشمون', 'مدينه اشمون', 'مركز اشمون', 'محافظه المنوفيه',
        'المنوفيه', 'مصر', 'موقعك المحدد في اشمون',
        'موقع العميل المحدد في اشمون',
        'موقع العميل المحدد على الخريطه في اشمون',
      };
      if (vague.contains(n)) return false;
      final detail = n
          .split(' ')
          .where((w) => !{'اشمون', 'المنوفيه', 'محافظه', 'مصر', 'مركز', 'مدينه'}.contains(w))
          .join(' ')
          .replaceAll(RegExp(r'[\d\s]'), '');
      return detail.length >= 3;
    }

    final written = clean(address);
    final gps = clean(locationName);
    String full = '';
    if (detailed(written) && detailed(gps)) {
      final w = normalize(written);
      final g = normalize(gps);
      if (w.contains(g)) {
        full = written;
      } else if (g.contains(w)) {
        full = gps;
      } else {
        full = '$written، $gps';
      }
    } else if (detailed(written)) {
      full = written;
    } else if (detailed(gps)) {
      full = gps;
    }
    if (full.isNotEmpty) {
      return normalize(full).contains('اشمون') ? full : '$full، أشمون';
    }
    return hasCustomerLocation
        ? 'موقع العميل المحدد على الخريطة في أشمون'
        : 'أشمون';
  }

  Order copyWith({String? status, double? total, String? rejectReason}) {
    return Order.fromJson({
      'id': id, 'shopId': shopId, 'customerUserId': customerUserId,
      'shopName': shopName,
      'shopPhone': shopPhone, 'delivery': delivery,
      'customerName': customerName, 'customerPhone': customerPhone,
      'address': address, 'locationName': locationName,
      'shopLat': hasShopLocation ? shopLat : null,
      'shopLng': hasShopLocation ? shopLng : null,
      'customerLat': hasCustomerLocation ? customerLat : null,
      'customerLng': hasCustomerLocation ? customerLng : null,
      'createdAt': createdAt,
      'items': items.map((i) => {
            'productId': i.productId, 'name': i.name, 'price': i.price,
            'quantity': i.quantity, 'lineTotal': i.lineTotal, 'imageUrl': i.imageUrl,
          }).toList(),
      'note': note, 'text': text,
      'status': status ?? this.status,
      'rejectReason': rejectReason ?? this.rejectReason,
      'total': total ?? this.total,
      'commission': commission,
      'deliveryFee': deliveryFee,
      'deliveryUserId': deliveryUserId,
      'deliveryName': deliveryName,
      'deliveryPhone': deliveryPhone,
      'acceptedAt': acceptedAt,
      'pickedUpAt': pickedUpAt,
      'deliveredAt': deliveredAt,
    });
  }

  double? get grandTotal => total == null ? null : total! + deliveryFee;
  bool get hasDriver => deliveryUserId != null;

  String get summary => items.isNotEmpty
      ? items.map((i) => '${i.name} ×${i.quantity}').join('، ')
      : text;
}


// حسابات بأدوار: user عميل / owner صاحب محل / admin إدارة / delivery دليفري.
class AppUser {
  final int id;
  final String name;
  final String phone;
  final String? email;
  final String role; // user | owner | admin | delivery
  final int? shopId; // لصاحب المحل: رقم محله
  final bool isAvailable; // للدليفري: بيستقبل طلبات ولا لا
  final String? token;
  const AppUser({
    required this.id,
    required this.name,
    required this.phone,
    this.email,
    required this.role,
    this.shopId,
    this.isAvailable = true,
    this.token,
  });
  factory AppUser.fromJson(Map<String, dynamic> j, {String? token}) => AppUser(
        id: (j['id'] as num?)?.toInt() ?? 0,
        name: j['name'] ?? '',
        phone: j['phone'] ?? '',
        email: j['email'],
        role: j['role'] ?? 'user',
        shopId: (j['shopId'] as num?)?.toInt(),
        isAvailable: j['isAvailable'] == null ? true : _bool(j['isAvailable']),
        token: token ?? j['token'],
      );
  Map<String, dynamic> toJson() => {
        'id': id, 'name': name, 'phone': phone, 'email': email,
        'role': role, 'shopId': shopId, 'isAvailable': isAvailable, 'token': token,
      };
  bool get isUser => role == 'user';
  bool get isOwner => role == 'owner';
  bool get isAdmin => role == 'admin';
  bool get isDelivery => role == 'delivery';
  String get roleLabel => switch (role) {
        'admin' => 'إدارة المنصة',
        'owner' => 'صاحب محل',
        'delivery' => 'دليفري',
        _ => 'عميل',
      };
}


class AppNotification {
  final int id;
  final int? userId;
  final int? shopId;
  final int? orderId;
  final String type;
  final String title;
  final String body;
  final String? status;
  final String? readAt;
  final String createdAt;
  const AppNotification({
    required this.id,
    this.userId,
    this.shopId,
    this.orderId,
    required this.type,
    required this.title,
    required this.body,
    this.status,
    this.readAt,
    this.createdAt = '',
  });
  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
        id: (j['id'] as num?)?.toInt() ?? 0,
        userId: (j['userId'] as num?)?.toInt(),
        shopId: (j['shopId'] as num?)?.toInt(),
        orderId: (j['orderId'] as num?)?.toInt(),
        type: j['type']?.toString() ?? '',
        title: j['title']?.toString() ?? '',
        body: j['body']?.toString() ?? '',
        status: j['status']?.toString(),
        readAt: j['readAt']?.toString(),
        createdAt: j['createdAt']?.toString() ?? '',
      );
  bool get isRead => readAt != null && readAt!.isNotEmpty;
  AppNotification copyWith({String? readAt}) => AppNotification(
        id: id,
        userId: userId,
        shopId: shopId,
        orderId: orderId,
        type: type,
        title: title,
        body: body,
        status: status,
        readAt: readAt ?? this.readAt,
        createdAt: createdAt,
      );
}
