const { commissionFor } = require('./commission');
// تخزين مؤقت للتجربة. في الإنتاج نفس الجداول في MySQL (database/schema.sql).
//
// قاعدة أساسية في المنتج:
// - أقسام التوصيل (سوبر ماركت / صيدلية / مطاعم): طلب + مكالمة + تتبع توصيل.
// - أقسام الحجز (رياضة وجيم / حلاقة / سباكة / كهرباء / تدريب): حجز أو استفسار
//   ومكالمة فقط. مفيش توصيل ومفيش تتبع ومفيش عنوان توصيل.
// كل محل عنده delivery flag صريحة، وهي اللي بتحدد نوع الطلب (order / booking)
// والحالات المسموحة له في الباك إند نفسه، مش الواجهة بس.
const categories = [
  { id: 1, name: 'سوبر ماركت', icon: 'cart', delivery: true },
  { id: 2, name: 'صيدلية', icon: 'pharmacy', delivery: true },
  { id: 3, name: 'مطاعم', icon: 'restaurant', delivery: true },
  { id: 4, name: 'رياضة وجيم', icon: 'gym', delivery: false },
  { id: 5, name: 'حلاقة وتجميل', icon: 'barber', delivery: false },
  { id: 6, name: 'سباكة', icon: 'plumber', delivery: false },
  { id: 7, name: 'كهرباء', icon: 'electrician', delivery: false },
  { id: 8, name: 'تدريب وكورسات', icon: 'training', delivery: false },
];
const shops = [
  { id: 1, categoryId: 1, name: 'سوبر ماركت النور', description: 'طلبات البيت اليومية ومنتجات غذائية', phone: '01000000000', imageUrl: null, delivery: true, isOpen: true, area: 'وسط البلد', etaMinutes: 30, deliveryFee: 15 },
  { id: 2, categoryId: 2, name: 'صيدلية الشفاء', description: 'أدوية ومستلزمات طبية وعناية شخصية', phone: '01000000001', imageUrl: null, delivery: true, isOpen: true, area: 'شارع الجمهورية', etaMinutes: 25, deliveryFee: 10 },
  { id: 3, categoryId: 4, name: 'جيم الأبطال', description: 'أجهزة حديثة ومدربين معتمدين واشتراكات شهرية', phone: '01000000002', imageUrl: null, delivery: false, isOpen: true, area: 'طريق أشمون الرئيسي' },
  { id: 4, categoryId: 6, name: 'سباك أشمون', description: 'صيانة وتركيب وتأسيس سباكة للمنازل', phone: '01000000003', imageUrl: null, delivery: false, isOpen: true, area: 'يغطي مدينة أشمون' },
  { id: 5, categoryId: 3, name: 'مطعم الشام', description: 'مشويات وسندويتشات ووجبات عائلية', phone: '01000000004', imageUrl: null, delivery: true, isOpen: true, area: 'ميدان المحطة', etaMinutes: 40, deliveryFee: 20 },
  { id: 6, categoryId: 5, name: 'صالون الأناقة', description: 'حلاقة رجالي وعناية بالشعر والبشرة بالحجز', phone: '01000000005', imageUrl: null, delivery: false, isOpen: true, area: 'شارع السوق' },
  { id: 7, categoryId: 7, name: 'كهربائي المدينة', description: 'أعطال كهرباء وتركيبات وصيانة منزلية', phone: '01000000006', imageUrl: null, delivery: false, isOpen: true, area: 'يغطي مدينة أشمون' },
  { id: 8, categoryId: 8, name: 'مركز النور للتدريب', description: 'كورسات لغة وحاسب آلي وتنمية مهارات', phone: '01000000007', imageUrl: null, delivery: false, isOpen: true, area: 'بجوار الإدارة التعليمية' },
  { id: 9, categoryId: 1, name: 'ماركت البركة', description: 'خضار وفاكهة ومنتجات ألبان طازجة', phone: '01000000008', imageUrl: null, delivery: true, isOpen: false, area: 'حي الزهور', etaMinutes: 35, deliveryFee: 15 },
  { id: 10, categoryId: 3, name: 'بيتزا روما', description: 'بيتزا وباستا على الطريقة الإيطالية', phone: '01000000009', imageUrl: null, delivery: true, isOpen: true, area: 'شارع الجمهورية', etaMinutes: 45, deliveryFee: 20 },
];
const products = [
  { id: 1, shopId: 1, name: 'سكر 1 كيلو', price: 35, imageUrl: null },
  { id: 2, shopId: 1, name: 'زيت 1 لتر', price: 90, imageUrl: null },
  { id: 3, shopId: 3, name: 'اشتراك شهري', price: 300, imageUrl: null },
  { id: 4, shopId: 1, name: 'شاي 250 جرام', price: 65, imageUrl: null },
  { id: 5, shopId: 1, name: 'أرز 1 كيلو', price: 32, imageUrl: null },
  { id: 6, shopId: 1, name: 'لبن 1 لتر', price: 40, imageUrl: null },
  { id: 7, shopId: 2, name: 'فيتامين سي', price: 85, imageUrl: null },
  { id: 8, shopId: 2, name: 'كحول مطهر', price: 30, imageUrl: null },
  { id: 9, shopId: 5, name: 'سندويتش شاورما', price: 70, imageUrl: null },
  { id: 10, shopId: 5, name: 'وجبة مشويات', price: 220, imageUrl: null },
  { id: 11, shopId: 3, name: 'حصة تدريب شخصي', price: 150, imageUrl: null },
  { id: 12, shopId: 6, name: 'قص شعر', price: 80, imageUrl: null },
  { id: 13, shopId: 6, name: 'قص شعر وذقن', price: 120, imageUrl: null },
  { id: 14, shopId: 4, name: 'زيارة صيانة', price: 150, imageUrl: null },
  { id: 15, shopId: 7, name: 'زيارة كشف أعطال', price: 120, imageUrl: null },
  { id: 16, shopId: 8, name: 'كورس لغة إنجليزية - شهر', price: 500, imageUrl: null },
  { id: 17, shopId: 10, name: 'بيتزا مارجريتا وسط', price: 160, imageUrl: null },
  { id: 18, shopId: 9, name: 'جبنة قريش 1 كيلو', price: 110, imageUrl: null },
];
const reviews = [
  { id: 1, shopId: 1, customerName: 'أحمد', stars: 5, comment: 'التوصيل وصل بسرعة والطلب كامل' },
  { id: 2, shopId: 1, customerName: 'سارة', stars: 4, comment: 'أسعار مناسبة وتعامل محترم' },
  { id: 3, shopId: 2, customerName: 'محمود', stars: 5, comment: 'بيردوا بسرعة وبيجهزوا الطلب على طول' },
  { id: 4, shopId: 5, customerName: 'نور', stars: 5, comment: 'الأكل ممتاز والتوصيل في معاده' },
  { id: 5, shopId: 3, customerName: 'كريم', stars: 5, comment: 'مكان نضيف والمدربين متابعين كويس' },
  { id: 6, shopId: 6, customerName: 'عمر', stars: 4, comment: 'الحجز سهل ومفيش انتظار' },
  { id: 7, shopId: 4, customerName: 'حسن', stars: 5, comment: 'وصل في معاده وصلح العطل من أول مرة' },
];
const orders = [];
const locations = {};
let nextOrderId = 1;
let nextProductId = 100;
let nextReviewId = 100;
// حالات التوصيل وحالات الحجز منفصلة تمامًا.
const DELIVERY_STATUSES = ['pending', 'accepted', 'rejected', 'preparing', 'out_for_delivery', 'delivered'];
const BOOKING_STATUSES = ['pending', 'accepted', 'rejected', 'completed'];
const STATUSES = [...new Set([...DELIVERY_STATUSES, ...BOOKING_STATUSES])];
// أسباب الرفض: not_available = المحل قال الحاجة مش متوفرة (بعد مكالمة العميل مثلًا).
const REJECT_REASONS = ['not_available', 'closed', 'other'];

function shopWithRating(shop) {
  const r = reviews.filter((x) => x.shopId === shop.id);
  const rating = r.length ? r.reduce((a, b) => a + b.stars, 0) / r.length : 0;
  return { ...shop, rating: Math.round(rating * 10) / 10, ratingCount: r.length };
}

function listShops({ categoryId, sort, delivery } = {}) {
  let list = shops.map(shopWithRating);
  if (categoryId) list = list.filter((s) => s.categoryId === Number(categoryId));
  if (delivery === 'true' || delivery === true) list = list.filter((s) => s.delivery);
  if (delivery === 'false' || delivery === false) list = list.filter((s) => !s.delivery);
  if (sort === 'rating') list.sort((a, b) => b.rating - a.rating || b.ratingCount - a.ratingCount);
  return list;
}

// الطلب من غير كتابة كل حاجة: العميل يضغط على المنتجات ويختار الكمية.
// items: [{ productId, quantity }] والسيرفر يحسب الإجمالي من أسعار المنتجات نفسها
// (مش من العميل) عشان محدش يلعب في السعر. note اختيارية لأي حاجة مش موجودة.
// التوافق القديم: text لوحدها لسه شغالة زي ما هي.
function buildOrderItems(shopId, rawItems) {
  if (!Array.isArray(rawItems)) return [];
  const items = [];
  for (const raw of rawItems) {
    const quantity = Math.floor(Number(raw && raw.quantity));
    if (!quantity || quantity < 1) continue;
    const product = products.find(
      (p) => p.id === Number(raw.productId) && p.shopId === Number(shopId),
    );
    if (!product) throw new Error('في منتج مش موجود في المحل ده');
    const existing = items.find((i) => i.productId === product.id);
    if (existing) {
      existing.quantity += quantity;
      existing.lineTotal = existing.quantity * existing.price;
    } else {
      items.push({
        productId: product.id,
        name: product.name,
        price: product.price,
        quantity,
        lineTotal: product.price * quantity,
      });
    }
  }
  return items;
}

function createOrder(body, commissionPercent = 10) {
  const note = String(body.note || '').trim();
  const text = String(body.text || '').trim();
  if (!body.shopId || !body.customerName || !body.customerPhone) throw new Error('بيانات ناقصة');
  const shop = shops.find((s) => s.id === Number(body.shopId));
  if (!shop) throw new Error('المحل مش موجود');
  const items = buildOrderItems(shop.id, body.items);
  if (!items.length && !note && !text) {
    throw new Error(shop.delivery ? 'اختار منتج واحد على الأقل أو اكتب طلبك' : 'اختار خدمة أو اكتب الحجز أو الاستفسار');
  }
  const itemsTotal = items.reduce((a, i) => a + i.lineTotal, 0);
  // لو فيه منتجات/خدمات مختارة الإجمالي منها، ولو طلب مكتوب بس صاحب المحل يحدد السعر بعدين.
  const total = items.length ? itemsTotal : body.total == null ? null : Number(body.total);
  const summary = items.map((i) => `${i.name} ×${i.quantity}`).join('، ');
  const order = {
    id: nextOrderId++,
    shopId: shop.id,
    // الطلب بيتسجل الأول (عشان العمولة)، وبعدين العميل يكلم المحل
    // على الرقم ده من زرار «اتصل بالمحل». بنحفظ الاسم والرقم مع الطلب نفسه.
    shopName: shop.name,
    shopPhone: shop.phone || '',
    // نوع الطلب بييجي من المحل نفسه: توصيل ولا حجز/استفسار.
    delivery: shop.delivery === true,
    type: shop.delivery ? 'order' : 'booking',
    customerName: body.customerName,
    customerPhone: body.customerPhone,
    // العنوان للتوصيل بس، والميعاد المفضل للحجز بس.
    address: shop.delivery ? body.address || '' : '',
    preferredTime: shop.delivery ? '' : String(body.preferredTime || '').trim(),
    items,
    note,
    text: text || summary,
    status: 'pending',
    rejectReason: null,
    total,
    commission: total == null ? 0 : commissionFor(total, commissionPercent),
    createdAt: new Date().toISOString(),
  };
  orders.unshift(order);
  return order;
}

// صاحب المحل بعد مكالمة العميل: يقبل بالسعر، أو يرفض / يقول مش متوفر.
// الطلب المرفوض بيقفل خالص وعمولته صفر، وماينفعش يتفتح تاني.
// حالات التوصيل (preparing / out_for_delivery / delivered) ممنوعة على الحجوزات،
// وحالة completed للحجوزات بس.
function setOrderStatus(id, status, total, commissionPercent = 10, rejectReason) {
  if (!STATUSES.includes(status)) throw new Error('حالة غير صحيحة');
  const order = orders.find((o) => o.id === Number(id));
  if (!order) throw new Error('الطلب مش موجود');
  const allowed = order.delivery ? DELIVERY_STATUSES : BOOKING_STATUSES;
  if (!allowed.includes(status)) {
    throw new Error(order.delivery ? 'الحالة دي مش لطلبات التوصيل' : 'الخدمة دي حجز فقط، مفيهاش توصيل');
  }
  if (order.status === 'rejected') throw new Error('الطلب ده مقفول (اترفض)');
  if (order.status === 'delivered' && status !== 'delivered') {
    throw new Error('الطلب ده اتسلم وخلص');
  }
  if (order.status === 'completed' && status !== 'completed') {
    throw new Error('الحجز ده اكتمل وخلص');
  }
  if (status === 'rejected') {
    const reason = rejectReason || 'other';
    if (!REJECT_REASONS.includes(reason)) throw new Error('سبب رفض غير صحيح');
    order.status = 'rejected';
    order.rejectReason = reason;
    order.commission = 0;
    return order;
  }
  if (total != null) {
    const price = Number(total);
    if (!Number.isFinite(price) || price <= 0) throw new Error('اكتب سعر الطلب صح');
    order.total = price;
  }
  if (status === 'accepted' && order.total == null) {
    throw new Error('حدد السعر الأول عشان تقبل');
  }
  order.status = status;
  order.rejectReason = null;
  if (order.total != null) {
    order.commission = commissionFor(order.total, commissionPercent);
  }
  return order;
}

// موقع الدليفري للتوصيل بس. الحجز ملوش تتبع.
function setOrderLocation(id, lat, lng) {
  const order = orders.find((o) => o.id === Number(id));
  if (!order) throw new Error('الطلب مش موجود');
  if (!order.delivery) throw new Error('الخدمة دي حجز فقط، مفيهاش تتبع توصيل');
  locations[order.id] = { lat, lng, at: new Date().toISOString() };
  return locations[order.id];
}

function adminSummary() {
  const active = orders.filter((o) => o.status !== 'rejected');
  return {
    orders: orders.length,
    deliveryOrders: orders.filter((o) => o.delivery).length,
    bookings: orders.filter((o) => !o.delivery).length,
    rejectedOrders: orders.filter((o) => o.status === 'rejected').length,
    shops: shops.length,
    deliveryShops: shops.filter((s) => s.delivery).length,
    bookingShops: shops.filter((s) => !s.delivery).length,
    sales: active.reduce((a, o) => a + (o.total || 0), 0),
    commission: Math.round(active.reduce((a, o) => a + (o.commission || 0), 0) * 100) / 100,
  };
}

function addProduct(shopId, b) {
  if (!b.name || !String(b.name).trim()) throw new Error('اكتب الاسم');
  const p = {
    id: nextProductId++,
    shopId: Number(shopId),
    name: String(b.name).trim(),
    price: Number(b.price) || 0,
    imageUrl: b.imageUrl || null,
  };
  products.push(p);
  return p;
}

function addReview(shopId, b) {
  const r = {
    id: nextReviewId++,
    shopId: Number(shopId),
    customerName: b.customerName,
    stars: Math.min(5, Math.max(1, Number(b.stars) || 5)),
    comment: b.comment || '',
  };
  reviews.push(r);
  return r;
}

module.exports = {
  categories,
  shops,
  products,
  reviews,
  orders,
  locations,
  STATUSES,
  DELIVERY_STATUSES,
  BOOKING_STATUSES,
  REJECT_REASONS,
  listShops,
  shopWithRating,
  buildOrderItems,
  createOrder,
  setOrderStatus,
  setOrderLocation,
  adminSummary,
  addProduct,
  addReview,
};
