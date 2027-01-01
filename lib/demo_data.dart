import 'models.dart';

// بيانات احتياطية مدمجة في التطبيق: تظهر فورًا لو الباك إند مش متاح،
// عشان المستخدم ما يشوفش تحميل لا نهائي أبدًا. نفس بيانات الباك إند.
Map<String, dynamic> _cat(int id, String name, String icon, bool delivery,
        [String? image]) =>
    {'id': id, 'name': name, 'icon': icon, 'delivery': delivery, 'imageUrl': image};

final demoCategories = <ShopCategory>[
  ShopCategory.fromJson(_cat(1, 'سوبر ماركت', 'cart', true, 'https://images.unsplash.com/photo-1542838132-92c53300491e?auto=format&fit=crop&w=700&q=70')),
  ShopCategory.fromJson(_cat(2, 'صيدلية', 'pharmacy', true, 'https://images.unsplash.com/photo-1587854692152-cbe660dbde88?auto=format&fit=crop&w=700&q=70')),
  ShopCategory.fromJson(_cat(3, 'مطاعم', 'restaurant', true, 'https://images.unsplash.com/photo-1517248135467-4c7edcad34c4?auto=format&fit=crop&w=700&q=70')),
  ShopCategory.fromJson(_cat(4, 'رياضة وجيم', 'gym', false, 'https://images.unsplash.com/photo-1534438327276-14e5300c3a48?auto=format&fit=crop&w=700&q=70')),
  ShopCategory.fromJson(_cat(5, 'حلاقة وتجميل', 'barber', false, 'https://images.unsplash.com/photo-1503951914875-452162b0f3f1?auto=format&fit=crop&w=700&q=70')),
  ShopCategory.fromJson(_cat(6, 'سباكة', 'plumber', false, 'https://images.unsplash.com/photo-1607472586893-edb57bdc0e39?auto=format&fit=crop&w=700&q=70')),
  ShopCategory.fromJson(_cat(7, 'كهرباء', 'electrician', false, 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?auto=format&fit=crop&w=700&q=70')),
  ShopCategory.fromJson(_cat(8, 'تدريب وكورسات', 'training', false, 'https://images.unsplash.com/photo-1524178232363-1fb2b075b655?auto=format&fit=crop&w=700&q=70')),
];

Map<String, dynamic> _shop(
  int id,
  int categoryId,
  String name,
  String description,
  String phone,
  bool delivery,
  String area, {
  bool isOpen = true,
  String openingTime = '09:00',
  String closingTime = '23:00',
  int? eta,
  double? fee,
  double rating = 0,
  int ratingCount = 0,
  String? image,
}) =>
    {
      'id': id,
      'categoryId': categoryId,
      'name': name,
      'description': description,
      'phone': phone,
      'imageUrl': image,
      'delivery': delivery,
      'isOpen': isOpen,
      'manualOpen': isOpen,
      'openNow': isOpen,
      'openingTime': openingTime,
      'closingTime': closingTime,
      'area': area,
      'etaMinutes': eta,
      'deliveryFee': fee,
      'rating': rating,
      'ratingCount': ratingCount,
    };

final demoShops = <Shop>[
  Shop.fromJson(_shop(1, 1, 'سوبر ماركت النور', 'طلبات البيت اليومية ومنتجات غذائية',
      '01000000000', true, 'وسط البلد',
      eta: 30, fee: 15, rating: 4.5, ratingCount: 2, image: 'https://images.unsplash.com/photo-1542838132-92c53300491e?auto=format&fit=crop&w=900&q=70')),
  Shop.fromJson(_shop(2, 2, 'صيدلية الشفاء', 'أدوية ومستلزمات طبية وعناية شخصية',
      '01000000001', true, 'شارع الجمهورية',
      eta: 25, fee: 10, rating: 5, ratingCount: 1, image: 'https://images.unsplash.com/photo-1587854692152-cbe660dbde88?auto=format&fit=crop&w=900&q=70')),
  Shop.fromJson(_shop(3, 4, 'جيم الأبطال',
      'أجهزة حديثة ومدربين معتمدين واشتراكات شهرية', '01000000002', false,
      'طريق أشمون الرئيسي',
      rating: 5, ratingCount: 1, image: 'https://images.unsplash.com/photo-1534438327276-14e5300c3a48?auto=format&fit=crop&w=900&q=70')),
  Shop.fromJson(_shop(4, 6, 'سباك أشمون', 'صيانة وتركيب وتأسيس سباكة للمنازل',
      '01000000003', false, 'يغطي مدينة أشمون',
      rating: 5, ratingCount: 1, image: 'https://images.unsplash.com/photo-1607472586893-edb57bdc0e39?auto=format&fit=crop&w=900&q=70')),
  Shop.fromJson(_shop(5, 3, 'مطعم الشام', 'مشويات وسندويتشات ووجبات عائلية',
      '01000000004', true, 'ميدان المحطة',
      eta: 40, fee: 20, rating: 5, ratingCount: 1, image: 'https://images.unsplash.com/photo-1555939594-58d7cb561ad1?auto=format&fit=crop&w=900&q=70')),
  Shop.fromJson(_shop(6, 5, 'صالون الأناقة',
      'حلاقة رجالي وعناية بالشعر والبشرة', '01000000005', false,
      'شارع السوق',
      rating: 4, ratingCount: 1, image: 'https://images.unsplash.com/photo-1503951914875-452162b0f3f1?auto=format&fit=crop&w=900&q=70')),
  Shop.fromJson(_shop(7, 7, 'كهربائي المدينة',
      'أعطال كهرباء وتركيبات وصيانة منزلية', '01000000006', false,
      'يغطي مدينة أشمون', image: 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?auto=format&fit=crop&w=900&q=70')),
  Shop.fromJson(_shop(8, 8, 'مركز النور للتدريب',
      'كورسات لغة وحاسب آلي وتنمية مهارات', '01000000007', false,
      'بجوار الإدارة التعليمية', image: 'https://images.unsplash.com/photo-1524178232363-1fb2b075b655?auto=format&fit=crop&w=900&q=70')),
  Shop.fromJson(_shop(9, 1, 'ماركت البركة', 'خضار وفاكهة ومنتجات ألبان طازجة',
      '01000000008', true, 'حي الزهور',
      isOpen: false, eta: 35, fee: 15, image: 'https://images.unsplash.com/photo-1540420773420-3366772f4999?auto=format&fit=crop&w=900&q=70')),
  Shop.fromJson(_shop(10, 3, 'بيتزا روما', 'بيتزا وباستا على الطريقة الإيطالية',
      '01000000009', true, 'شارع الجمهورية',
      eta: 45, fee: 20, image: 'https://images.unsplash.com/photo-1513104890138-7c749659a591?auto=format&fit=crop&w=900&q=70')),
];

Map<String, dynamic> _product(int id, int shopId, String name, double price,
        [String? image]) =>
    {'id': id, 'shopId': shopId, 'name': name, 'price': price, 'imageUrl': image};

final demoProducts = <Product>[
  Product.fromJson(_product(1, 1, 'سكر 1 كيلو', 35, 'https://images.unsplash.com/photo-1581441363689-1790c1cbf35d?auto=format&fit=crop&w=900&q=70')),
  Product.fromJson(_product(2, 1, 'زيت 1 لتر', 90, 'https://images.unsplash.com/photo-1474979266404-7eaacbcd87c5?auto=format&fit=crop&w=900&q=70')),
  Product.fromJson(_product(3, 3, 'اشتراك شهري', 300, 'https://images.unsplash.com/photo-1571019613454-1cb2f99b2d8b?auto=format&fit=crop&w=700&q=70')),
  Product.fromJson(_product(4, 1, 'شاي 250 جرام', 65, 'https://images.unsplash.com/photo-1564890369478-c89ca6d9cde9?auto=format&fit=crop&w=700&q=70')),
  Product.fromJson(_product(5, 1, 'أرز 1 كيلو', 32, 'https://images.unsplash.com/photo-1586201375761-83865001e31c?auto=format&fit=crop&w=900&q=70')),
  Product.fromJson(_product(6, 1, 'لبن 1 لتر', 40, 'https://images.unsplash.com/photo-1550583724-b2692b85b150?auto=format&fit=crop&w=900&q=70')),
  Product.fromJson(_product(7, 2, 'فيتامين سي', 85, 'https://images.unsplash.com/photo-1471864190281-a93a3070b6de?auto=format&fit=crop&w=700&q=70')),
  Product.fromJson(_product(8, 2, 'كحول مطهر', 30, 'https://images.unsplash.com/photo-1584744982491-665216d95f8b?auto=format&fit=crop&w=700&q=70')),
  Product.fromJson(_product(9, 5, 'سندويتش شاورما', 70, 'https://images.unsplash.com/photo-1626700051175-6818013e1d4f?auto=format&fit=crop&w=900&q=70')),
  Product.fromJson(_product(10, 5, 'وجبة مشويات', 220, 'https://images.unsplash.com/photo-1555939594-58d7cb561ad1?auto=format&fit=crop&w=900&q=70')),
  Product.fromJson(_product(11, 3, 'حصة تدريب شخصي', 150, 'https://images.unsplash.com/photo-1571731956672-f2b94d7dd0cb?auto=format&fit=crop&w=700&q=70')),
  Product.fromJson(_product(12, 6, 'قص شعر', 80, 'https://images.unsplash.com/photo-1599351431202-1e0f0137899a?auto=format&fit=crop&w=700&q=70')),
  Product.fromJson(_product(13, 6, 'قص شعر وذقن', 120, 'https://images.unsplash.com/photo-1621605815971-fbc98d665033?auto=format&fit=crop&w=700&q=70')),
  Product.fromJson(_product(14, 4, 'زيارة صيانة', 150, 'https://images.unsplash.com/photo-1607472586893-edb57bdc0e39?auto=format&fit=crop&w=700&q=70')),
  Product.fromJson(_product(15, 7, 'زيارة كشف أعطال', 120, 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?auto=format&fit=crop&w=700&q=70')),
  Product.fromJson(_product(16, 8, 'كورس لغة إنجليزية - شهر', 500, 'https://images.unsplash.com/photo-1546410531-bb4caa6b424d?auto=format&fit=crop&w=700&q=70')),
  Product.fromJson(_product(17, 10, 'بيتزا مارجريتا وسط', 160, 'https://images.unsplash.com/photo-1513104890138-7c749659a591?auto=format&fit=crop&w=900&q=70')),
  Product.fromJson(_product(19, 5, 'برجر كلاسيك', 95, 'https://images.unsplash.com/photo-1568901346375-23c9450c58cd?auto=format&fit=crop&w=900&q=70')),
  Product.fromJson(_product(20, 5, 'بطاطس بالجبنة', 45, 'https://images.unsplash.com/photo-1573080496219-bb080dd4f877?auto=format&fit=crop&w=900&q=70')),
  Product.fromJson(_product(21, 5, 'فراخ مشوية', 140, 'https://images.unsplash.com/photo-1598103442097-8b74394b95c6?auto=format&fit=crop&w=900&q=70')),
  Product.fromJson(_product(22, 10, 'باستا بالصوص الأبيض', 120, 'https://images.unsplash.com/photo-1621996346565-e3dbc646d9a9?auto=format&fit=crop&w=900&q=70')),
  Product.fromJson(_product(18, 9, 'جبنة قريش 1 كيلو', 110, 'https://images.unsplash.com/photo-1486297678162-eb2a19b0a32d?auto=format&fit=crop&w=700&q=70')),
];

final demoReviews = <int, List<Map<String, dynamic>>>{
  1: [
    {'customerName': 'أحمد', 'stars': 5, 'comment': 'التوصيل وصل بسرعة والطلب كامل'},
    {'customerName': 'سارة', 'stars': 4, 'comment': 'أسعار مناسبة وتعامل محترم'},
  ],
  2: [
    {'customerName': 'محمود', 'stars': 5, 'comment': 'بيردوا بسرعة وبيجهزوا الطلب على طول'},
  ],
  3: [
    {'customerName': 'كريم', 'stars': 5, 'comment': 'مكان نضيف والمدربين متابعين كويس'},
  ],
  4: [
    {'customerName': 'حسن', 'stars': 5, 'comment': 'وصل في معاده وصلح العطل من أول مرة'},
  ],
  5: [
    {'customerName': 'نور', 'stars': 5, 'comment': 'الأكل ممتاز والتوصيل في معاده'},
  ],
  6: [
    {'customerName': 'عمر', 'stars': 4, 'comment': 'تعامل محترم ومفيش انتظار'},
  ],
};


// بيانات وصفية احتياطية للعرض فقط. لا تحتوي كلمات سر، ولا تُستخدم
// لتجاوز تسجيل الدخول؛ الحسابات الحقيقية موجودة في الباك إند فقط.
class DemoAccount {
  final String role;
  final String title;
  final String name;
  final String phone;
  final int? shopId;
  const DemoAccount(this.role, this.title, this.name, this.phone,
      {this.shopId});
}

const demoAccounts = <DemoAccount>[
  DemoAccount('user', 'عميل عادي', 'مستخدم أشمون', '01011111111'),
  DemoAccount('owner', 'صاحب محل', 'صاحب سوبر ماركت النور', '01022222222',
      shopId: 1),
  DemoAccount('admin', 'إدارة المنصة', 'إدارة أشمون في جيبك', '01033333333'),
];
