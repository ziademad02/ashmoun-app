const { commissionFor } = require('./commission');
// تخزين مؤقت للتجربة. في الإنتاج نفس الجداول في MySQL (database/schema.sql).
const categories = [
  { id: 1, name: 'سوبر ماركت', icon: '🛒', delivery: true },
  { id: 2, name: 'صيدلية', icon: '💊', delivery: true },
  { id: 3, name: 'مطاعم', icon: '🍔', delivery: true },
  { id: 4, name: 'تدريب', icon: '🎓', delivery: false },
  { id: 5, name: 'رياضة', icon: '🏋️', delivery: false },
  { id: 6, name: 'خدمات', icon: '🔧', delivery: false },
];
const shops = [
  { id: 1, categoryId: 1, name: 'سوبر ماركت النور', description: 'كل طلبات البيت', phone: '01000000000', imageUrl: null, delivery: true, isOpen: true },
  { id: 2, categoryId: 2, name: 'صيدلية الشفاء', description: 'أدوية ومستلزمات', phone: '01000000001', imageUrl: null, delivery: true, isOpen: true },
  { id: 3, categoryId: 5, name: 'جيم الأبطال', description: 'تمرين وكباتن', phone: '01000000002', imageUrl: null, delivery: false, isOpen: true },
  { id: 4, categoryId: 6, name: 'سباك أشمون', description: 'صيانة وتركيب', phone: '01000000003', imageUrl: null, delivery: false, isOpen: true },
  { id: 5, categoryId: 3, name: 'مطعم الشام', description: 'مشويات وسندويتشات', phone: '01000000004', imageUrl: null, delivery: true, isOpen: true },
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
];
const reviews = [
  { id: 1, shopId: 1, customerName: 'أحمد', stars: 5, comment: 'توصيل سريع' },
  { id: 2, shopId: 1, customerName: 'سارة', stars: 4, comment: 'أسعار كويسة' },
  { id: 3, shopId: 2, customerName: 'محمود', stars: 5, comment: 'محترمين وبيردوا بسرعة' },
  { id: 4, shopId: 5, customerName: 'نور', stars: 5, comment: 'الأكل حلو والتوصيل سريع' },
];
const orders = [];
const locations = {};
let nextOrderId = 1;
let nextProductId = 100;
let nextReviewId = 100;
const STATUSES = ['pending', 'accepted', 'rejected', 'preparing', 'out_for_delivery', 'delivered'];
// أسباب الرفض: not_available = المحل قال الحاجة مش متوفرة (بعد مكالمة العميل مثلًا).
const REJECT_REASONS = ['not_available', 'closed', 'other'];

function shopWithRating(shop) {
  const r = reviews.filter((x) => x.shopId === shop.id);
  const rating = r.length ? r.reduce((a, b) => a + b.stars, 0) / r.length : 0;
  return { ...shop, rating: Math.round(rating * 10) / 10, ratingCount: r.length };
}

function listShops({ categoryId, sort } = {}) {
  let list = shops.map(shopWithRating);
  if (categoryId) list = list.filter((s) => s.categoryId === Number(categoryId));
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
  if (!items.length && !note && !text) throw new Error('اختار منتج واحد على الأقل أو اكتب طلبك');
  const itemsTotal = items.reduce((a, i) => a + i.lineTotal, 0);
  // لو فيه منتجات مختارة الإجمالي منها، ولو طلب مكتوب بس صاحب المحل يحدد السعر بعدين.
  const total = items.length ? itemsTotal : body.total == null ? null : Number(body.total);
  const summary = items.map((i) => `${i.name} ×${i.quantity}`).join('، ');
  const order = {
    id: nextOrderId++,
    shopId: shop.id,
    // الطلب بيتسجل الأول (عشان العمولة والتوصيل)، وبعدين العميل يكلم المحل
    // على الرقم ده من زرار «اتصل بالمحل». بنحفظ الاسم والرقم مع الطلب نفسه.
    shopName: shop.name,
    shopPhone: shop.phone || '',
    customerName: body.customerName,
    customerPhone: body.customerPhone,
    address: body.address || '',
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
function setOrderStatus(id, status, total, commissionPercent = 10, rejectReason) {
  if (!STATUSES.includes(status)) throw new Error('حالة غير صحيحة');
  const order = orders.find((o) => o.id === Number(id));
  if (!order) throw new Error('الطلب مش موجود');
  if (order.status === 'rejected') throw new Error('الطلب ده مقفول (اترفض)');
  if (order.status === 'delivered' && status !== 'delivered') {
    throw new Error('الطلب ده اتسلم وخلص');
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
    throw new Error('حدد سعر الطلب الأول عشان تقبله');
  }
  order.status = status;
  order.rejectReason = null;
  if (order.total != null) {
    order.commission = commissionFor(order.total, commissionPercent);
  }
  return order;
}

function adminSummary() {
  const active = orders.filter((o) => o.status !== 'rejected');
  return {
    orders: orders.length,
    rejectedOrders: orders.filter((o) => o.status === 'rejected').length,
    shops: shops.length,
    sales: active.reduce((a, o) => a + (o.total || 0), 0),
    commission: Math.round(active.reduce((a, o) => a + (o.commission || 0), 0) * 100) / 100,
  };
}

function addProduct(shopId, b) {
  if (!b.name || !String(b.name).trim()) throw new Error('اكتب اسم المنتج');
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
  REJECT_REASONS,
  listShops,
  shopWithRating,
  buildOrderItems,
  createOrder,
  setOrderStatus,
  adminSummary,
  addProduct,
  addReview,
};
