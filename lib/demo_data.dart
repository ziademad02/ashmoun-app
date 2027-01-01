import 'models.dart';

// بيانات تجريبية مدمجة في التطبيق: تظهر فورًا لو الباك إند مش متاح،
// عشان المستخدم ما يشوفش تحميل لا نهائي أبدًا. نفس بيانات الباك إند التجريبية.
Map<String, dynamic> _cat(int id, String name, String icon, bool delivery) =>
    {'id': id, 'name': name, 'icon': icon, 'delivery': delivery};

final demoCategories = <ShopCategory>[
  ShopCategory.fromJson(_cat(1, 'سوبر ماركت', 'cart', true)),
  ShopCategory.fromJson(_cat(2, 'صيدلية', 'pharmacy', true)),
  ShopCategory.fromJson(_cat(3, 'مطاعم', 'restaurant', true)),
  ShopCategory.fromJson(_cat(4, 'رياضة وجيم', 'gym', false)),
  ShopCategory.fromJson(_cat(5, 'حلاقة وتجميل', 'barber', false)),
  ShopCategory.fromJson(_cat(6, 'سباكة', 'plumber', false)),
  ShopCategory.fromJson(_cat(7, 'كهرباء', 'electrician', false)),
  ShopCategory.fromJson(_cat(8, 'تدريب وكورسات', 'training', false)),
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
  int? eta,
  double? fee,
  double rating = 0,
  int ratingCount = 0,
}) =>
    {
      'id': id,
      'categoryId': categoryId,
      'name': name,
      'description': description,
      'phone': phone,
      'imageUrl': null,
      'delivery': delivery,
      'isOpen': isOpen,
      'area': area,
      'etaMinutes': eta,
      'deliveryFee': fee,
      'rating': rating,
      'ratingCount': ratingCount,
    };

final demoShops = <Shop>[
  Shop.fromJson(_shop(1, 1, 'سوبر ماركت النور', 'طلبات البيت اليومية ومنتجات غذائية',
      '01000000000', true, 'وسط البلد',
      eta: 30, fee: 15, rating: 4.5, ratingCount: 2)),
  Shop.fromJson(_shop(2, 2, 'صيدلية الشفاء', 'أدوية ومستلزمات طبية وعناية شخصية',
      '01000000001', true, 'شارع الجمهورية',
      eta: 25, fee: 10, rating: 5, ratingCount: 1)),
  Shop.fromJson(_shop(3, 4, 'جيم الأبطال',
      'أجهزة حديثة ومدربين معتمدين واشتراكات شهرية', '01000000002', false,
      'طريق أشمون الرئيسي',
      rating: 5, ratingCount: 1)),
  Shop.fromJson(_shop(4, 6, 'سباك أشمون', 'صيانة وتركيب وتأسيس سباكة للمنازل',
      '01000000003', false, 'يغطي مدينة أشمون',
      rating: 5, ratingCount: 1)),
  Shop.fromJson(_shop(5, 3, 'مطعم الشام', 'مشويات وسندويتشات ووجبات عائلية',
      '01000000004', true, 'ميدان المحطة',
      eta: 40, fee: 20, rating: 5, ratingCount: 1)),
  Shop.fromJson(_shop(6, 5, 'صالون الأناقة',
      'حلاقة رجالي وعناية بالشعر والبشرة بالحجز', '01000000005', false,
      'شارع السوق',
      rating: 4, ratingCount: 1)),
  Shop.fromJson(_shop(7, 7, 'كهربائي المدينة',
      'أعطال كهرباء وتركيبات وصيانة منزلية', '01000000006', false,
      'يغطي مدينة أشمون')),
  Shop.fromJson(_shop(8, 8, 'مركز النور للتدريب',
      'كورسات لغة وحاسب آلي وتنمية مهارات', '01000000007', false,
      'بجوار الإدارة التعليمية')),
  Shop.fromJson(_shop(9, 1, 'ماركت البركة', 'خضار وفاكهة ومنتجات ألبان طازجة',
      '01000000008', true, 'حي الزهور',
      isOpen: false, eta: 35, fee: 15)),
  Shop.fromJson(_shop(10, 3, 'بيتزا روما', 'بيتزا وباستا على الطريقة الإيطالية',
      '01000000009', true, 'شارع الجمهورية',
      eta: 45, fee: 20)),
];

Map<String, dynamic> _product(int id, int shopId, String name, double price) =>
    {'id': id, 'shopId': shopId, 'name': name, 'price': price, 'imageUrl': null};

final demoProducts = <Product>[
  Product.fromJson(_product(1, 1, 'سكر 1 كيلو', 35)),
  Product.fromJson(_product(2, 1, 'زيت 1 لتر', 90)),
  Product.fromJson(_product(3, 3, 'اشتراك شهري', 300)),
  Product.fromJson(_product(4, 1, 'شاي 250 جرام', 65)),
  Product.fromJson(_product(5, 1, 'أرز 1 كيلو', 32)),
  Product.fromJson(_product(6, 1, 'لبن 1 لتر', 40)),
  Product.fromJson(_product(7, 2, 'فيتامين سي', 85)),
  Product.fromJson(_product(8, 2, 'كحول مطهر', 30)),
  Product.fromJson(_product(9, 5, 'سندويتش شاورما', 70)),
  Product.fromJson(_product(10, 5, 'وجبة مشويات', 220)),
  Product.fromJson(_product(11, 3, 'حصة تدريب شخصي', 150)),
  Product.fromJson(_product(12, 6, 'قص شعر', 80)),
  Product.fromJson(_product(13, 6, 'قص شعر وذقن', 120)),
  Product.fromJson(_product(14, 4, 'زيارة صيانة', 150)),
  Product.fromJson(_product(15, 7, 'زيارة كشف أعطال', 120)),
  Product.fromJson(_product(16, 8, 'كورس لغة إنجليزية - شهر', 500)),
  Product.fromJson(_product(17, 10, 'بيتزا مارجريتا وسط', 160)),
  Product.fromJson(_product(18, 9, 'جبنة قريش 1 كيلو', 110)),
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
    {'customerName': 'عمر', 'stars': 4, 'comment': 'الحجز سهل ومفيش انتظار'},
  ],
};
