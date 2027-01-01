double _num(dynamic v) => v == null ? 0 : (v as num).toDouble();
bool _bool(dynamic v) => v == true || v == 1;

class ShopCategory {
  final int id;
  final String name;
  final String icon;
  final bool delivery; // true: توصيل، false: حجز/استفسار فقط
  ShopCategory.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        name = j['name'],
        icon = j['icon'] ?? 'shop',
        delivery = _bool(j['delivery']);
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
  final String area;
  final int? etaMinutes;
  final double? deliveryFee;
  final double rating;
  final int ratingCount;
  Shop.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        categoryId = j['categoryId'],
        name = j['name'],
        description = j['description'] ?? '',
        phone = j['phone'] ?? '',
        imageUrl = j['imageUrl'],
        delivery = _bool(j['delivery']),
        isOpen = j['isOpen'] == null ? true : _bool(j['isOpen']),
        area = j['area'] ?? '',
        etaMinutes = j['etaMinutes'] == null ? null : (j['etaMinutes'] as num).toInt(),
        deliveryFee = j['deliveryFee'] == null ? null : _num(j['deliveryFee']),
        rating = _num(j['rating']),
        ratingCount = j['ratingCount'] ?? 0;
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
        imageUrl = j['imageUrl'];
}

class OrderItem {
  final int productId;
  final String name;
  final double price;
  final int quantity;
  final double lineTotal;
  OrderItem.fromJson(Map<String, dynamic> j)
      : productId = j['productId'] ?? 0,
        name = j['name'] ?? '',
        price = _num(j['price']),
        quantity = j['quantity'] ?? 1,
        lineTotal = _num(j['lineTotal']);
}

class Order {
  final int id;
  final int shopId;
  final String shopName;
  final String shopPhone;
  final bool delivery; // true: طلب توصيل، false: حجز/استفسار
  final String customerName;
  final String customerPhone;
  final String address;
  final String preferredTime;
  final String text;
  final String note;
  final List<OrderItem> items;
  final String status;
  final String? rejectReason;
  final double? total;
  final double commission;
  Order.fromJson(Map<String, dynamic> j)
      : id = j['id'],
        shopId = j['shopId'],
        shopName = j['shopName'] ?? '',
        shopPhone = j['shopPhone'] ?? '',
        delivery = j['delivery'] == null ? true : _bool(j['delivery']),
        customerName = j['customerName'] ?? '',
        customerPhone = j['customerPhone'] ?? '',
        address = j['address'] ?? '',
        preferredTime = j['preferredTime'] ?? '',
        text = j['text'] ?? '',
        note = j['note'] ?? '',
        items = ((j['items'] ?? []) as List)
            .map((e) => OrderItem.fromJson(e as Map<String, dynamic>))
            .toList(),
        status = j['status'] ?? 'pending',
        rejectReason = j['rejectReason'],
        total = j['total'] == null ? null : _num(j['total']),
        commission = _num(j['commission']);

  String get summary => items.isNotEmpty
      ? items.map((i) => '${i.name} ×${i.quantity}').join('، ')
      : text;
}
