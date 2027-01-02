const { commissionFor } = require('./commission');
const { assertInsideAshmoun, isInsideAshmoun, ASHMOUN_BOUNDARY } = require('./geofence');
// تخزين مؤقت للعرض. في الإنتاج نفس الجداول في MySQL (database/schema.sql).
//
// قاعدة أساسية في المنتج:
// - التوصيل فقط لثلاثة أقسام: صيدليات / مطاعم / سوبر ماركت.
//   دول بس اللي فيهم طلب + مكالمة + تجهيز + تتبع توصيل.
// - أي قسم تاني (رياضة / حلاقة / سباكة / كهرباء / تدريب / أي حاجة تانية)
//   دليل فقط: عرض التفاصيل والتقييمات والتعليقات ومكالمة/واتساب.
//   مفيش حجز ومفيش طلب ومفيش عنوان ومفيش تتبع.
// القاعدة مفروضة هنا في الباك إند بقائمة سماح حسب اسم القسم،
// فحتى لو delivery flag غلط في أي محل، القسم هو اللي بيحكم.
const categories = [
  { id: 1, name: 'سوبر ماركت', icon: 'cart', delivery: true , imageUrl: 'https://images.unsplash.com/photo-1542838132-92c53300491e?auto=format&fit=crop&w=700&q=70' },
  { id: 2, name: 'صيدلية', icon: 'pharmacy', delivery: true , imageUrl: 'https://images.unsplash.com/photo-1587854692152-cbe660dbde88?auto=format&fit=crop&w=700&q=70' },
  { id: 3, name: 'مطاعم', icon: 'restaurant', delivery: true , imageUrl: 'https://images.unsplash.com/photo-1517248135467-4c7edcad34c4?auto=format&fit=crop&w=700&q=70' },
  { id: 4, name: 'رياضة وجيم', icon: 'gym', delivery: false , imageUrl: 'https://images.unsplash.com/photo-1534438327276-14e5300c3a48?auto=format&fit=crop&w=700&q=70' },
  { id: 5, name: 'حلاقة وتجميل', icon: 'barber', delivery: false , imageUrl: 'https://images.unsplash.com/photo-1503951914875-452162b0f3f1?auto=format&fit=crop&w=700&q=70' },
  { id: 6, name: 'سباكة', icon: 'plumber', delivery: false , imageUrl: 'https://images.unsplash.com/photo-1607472586893-edb57bdc0e39?auto=format&fit=crop&w=700&q=70' },
  { id: 7, name: 'كهرباء', icon: 'electrician', delivery: false , imageUrl: 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?auto=format&fit=crop&w=700&q=70' },
  { id: 8, name: 'تدريب وكورسات', icon: 'training', delivery: false , imageUrl: 'https://images.unsplash.com/photo-1524178232363-1fb2b075b655?auto=format&fit=crop&w=700&q=70' },
];
const shops = [
  { id: 1, categoryId: 1, ownerId: 2, name: 'سوبر ماركت النور', description: 'طلبات البيت اليومية ومنتجات غذائية', phone: '01000000000', imageUrl: 'https://images.unsplash.com/photo-1542838132-92c53300491e?auto=format&fit=crop&w=900&q=70', delivery: true, isOpen: true, openingTime: '08:00', closingTime: '23:00', manualOpen: true, area: 'وسط البلد', etaMinutes: 30, deliveryFee: 15, lat: 30.3042, lng: 30.9845 },
  { id: 2, categoryId: 2, name: 'صيدلية الشفاء', description: 'أدوية ومستلزمات طبية وعناية شخصية', phone: '01000000001', imageUrl: 'https://images.unsplash.com/photo-1587854692152-cbe660dbde88?auto=format&fit=crop&w=900&q=70', delivery: true, isOpen: true, openingTime: '00:00', closingTime: '00:00', manualOpen: true, area: 'شارع الجمهورية', etaMinutes: 25, deliveryFee: 10, lat: 30.3018, lng: 30.9812 },
  { id: 3, categoryId: 4, name: 'جيم الأبطال', description: 'أجهزة حديثة ومدربين معتمدين واشتراكات شهرية', phone: '01000000002', imageUrl: 'https://images.unsplash.com/photo-1534438327276-14e5300c3a48?auto=format&fit=crop&w=900&q=70', delivery: false, isOpen: true, openingTime: '10:00', closingTime: '23:00', manualOpen: true, area: 'طريق أشمون الرئيسي', lat: 30.298, lng: 30.99 },
  { id: 4, categoryId: 6, name: 'سباك أشمون', description: 'صيانة وتركيب وتأسيس سباكة للمنازل', phone: '01000000003', imageUrl: 'https://images.unsplash.com/photo-1607472586893-edb57bdc0e39?auto=format&fit=crop&w=900&q=70', delivery: false, isOpen: true, openingTime: '09:00', closingTime: '21:00', manualOpen: true, area: 'يغطي مدينة أشمون', lat: 30.305, lng: 30.976 },
  { id: 5, categoryId: 3, name: 'مطعم الشام', description: 'مشويات وسندويتشات ووجبات عائلية', phone: '01000000004', imageUrl: 'https://images.unsplash.com/photo-1555939594-58d7cb561ad1?auto=format&fit=crop&w=900&q=70', delivery: true, isOpen: true, openingTime: '11:00', closingTime: '23:59', manualOpen: true, area: 'ميدان المحطة', etaMinutes: 40, deliveryFee: 20, lat: 30.3005, lng: 30.987 },
  { id: 6, categoryId: 5, name: 'صالون الأناقة', description: 'حلاقة رجالي وعناية بالشعر والبشرة', phone: '01000000005', imageUrl: 'https://images.unsplash.com/photo-1503951914875-452162b0f3f1?auto=format&fit=crop&w=900&q=70', delivery: false, isOpen: true, openingTime: '10:00', closingTime: '22:00', manualOpen: true, area: 'شارع السوق', lat: 30.3028, lng: 30.979 },
  { id: 7, categoryId: 7, name: 'كهربائي المدينة', description: 'أعطال كهرباء وتركيبات وصيانة منزلية', phone: '01000000006', imageUrl: 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?auto=format&fit=crop&w=900&q=70', delivery: false, isOpen: true, openingTime: '09:00', closingTime: '21:00', manualOpen: true, area: 'يغطي مدينة أشمون', lat: 30.2975, lng: 30.983 },
  { id: 8, categoryId: 8, name: 'مركز النور للتدريب', description: 'كورسات لغة وحاسب آلي وتنمية مهارات', phone: '01000000007', imageUrl: 'https://images.unsplash.com/photo-1524178232363-1fb2b075b655?auto=format&fit=crop&w=900&q=70', delivery: false, isOpen: true, openingTime: '09:00', closingTime: '21:00', manualOpen: true, area: 'بجوار الإدارة التعليمية', lat: 30.306, lng: 30.989 },
  { id: 9, categoryId: 1, name: 'ماركت البركة', description: 'خضار وفاكهة ومنتجات ألبان طازجة', phone: '01000000008', imageUrl: 'https://images.unsplash.com/photo-1540420773420-3366772f4999?auto=format&fit=crop&w=900&q=70', delivery: true, isOpen: false, openingTime: '08:00', closingTime: '22:00', manualOpen: false, area: 'حي الزهور', etaMinutes: 35, deliveryFee: 15, lat: 30.295, lng: 30.978 },
  { id: 10, categoryId: 3, name: 'بيتزا روما', description: 'بيتزا وباستا على الطريقة الإيطالية', phone: '01000000009', imageUrl: 'https://images.unsplash.com/photo-1513104890138-7c749659a591?auto=format&fit=crop&w=900&q=70', delivery: true, isOpen: true, openingTime: '12:00', closingTime: '23:59', manualOpen: true, area: 'شارع الجمهورية', etaMinutes: 45, deliveryFee: 20, lat: 30.3035, lng: 30.992 },
];
const products = [
  { id: 1, shopId: 1, name: 'سكر 1 كيلو', price: 35, imageUrl: 'https://images.unsplash.com/photo-1581441363689-1790c1cbf35d?auto=format&fit=crop&w=700&q=70' },
  { id: 2, shopId: 1, name: 'زيت 1 لتر', price: 90, imageUrl: 'https://images.unsplash.com/photo-1474979266404-7eaacbcd87c5?auto=format&fit=crop&w=700&q=70' },
  { id: 3, shopId: 3, name: 'اشتراك شهري', price: 300, imageUrl: 'https://images.unsplash.com/photo-1571019613454-1cb2f99b2d8b?auto=format&fit=crop&w=700&q=70' },
  { id: 4, shopId: 1, name: 'شاي 250 جرام', price: 65, imageUrl: 'https://images.unsplash.com/photo-1564890369478-c89ca6d9cde9?auto=format&fit=crop&w=700&q=70' },
  { id: 5, shopId: 1, name: 'أرز 1 كيلو', price: 32, imageUrl: 'https://images.unsplash.com/photo-1586201375761-83865001e31c?auto=format&fit=crop&w=700&q=70' },
  { id: 6, shopId: 1, name: 'لبن 1 لتر', price: 40, imageUrl: 'https://images.unsplash.com/photo-1550583724-b2692b85b150?auto=format&fit=crop&w=700&q=70' },
  { id: 7, shopId: 2, name: 'فيتامين سي', price: 85, imageUrl: 'https://images.unsplash.com/photo-1471864190281-a93a3070b6de?auto=format&fit=crop&w=700&q=70' },
  { id: 8, shopId: 2, name: 'كحول مطهر', price: 30, imageUrl: 'https://images.unsplash.com/photo-1584744982491-665216d95f8b?auto=format&fit=crop&w=700&q=70' },
  { id: 9, shopId: 5, name: 'سندويتش شاورما', price: 70, imageUrl: 'https://images.unsplash.com/photo-1626700051175-6818013e1d4f?auto=format&fit=crop&w=700&q=70' },
  { id: 10, shopId: 5, name: 'وجبة مشويات', price: 220, imageUrl: 'https://images.unsplash.com/photo-1555939594-58d7cb561ad1?auto=format&fit=crop&w=700&q=70' },
  { id: 11, shopId: 3, name: 'حصة تدريب شخصي', price: 150, imageUrl: 'https://images.unsplash.com/photo-1571731956672-f2b94d7dd0cb?auto=format&fit=crop&w=700&q=70' },
  { id: 12, shopId: 6, name: 'قص شعر', price: 80, imageUrl: 'https://images.unsplash.com/photo-1599351431202-1e0f0137899a?auto=format&fit=crop&w=700&q=70' },
  { id: 13, shopId: 6, name: 'قص شعر وذقن', price: 120, imageUrl: 'https://images.unsplash.com/photo-1621605815971-fbc98d665033?auto=format&fit=crop&w=700&q=70' },
  { id: 14, shopId: 4, name: 'زيارة صيانة', price: 150, imageUrl: 'https://images.unsplash.com/photo-1607472586893-edb57bdc0e39?auto=format&fit=crop&w=700&q=70' },
  { id: 15, shopId: 7, name: 'زيارة كشف أعطال', price: 120, imageUrl: 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?auto=format&fit=crop&w=700&q=70' },
  { id: 16, shopId: 8, name: 'كورس لغة إنجليزية - شهر', price: 500, imageUrl: 'https://images.unsplash.com/photo-1546410531-bb4caa6b424d?auto=format&fit=crop&w=700&q=70' },
  { id: 17, shopId: 10, name: 'بيتزا مارجريتا وسط', price: 160, imageUrl: 'https://images.unsplash.com/photo-1513104890138-7c749659a591?auto=format&fit=crop&w=700&q=70' },
  { id: 19, shopId: 5, name: 'برجر كلاسيك', price: 95, imageUrl: 'https://images.unsplash.com/photo-1568901346375-23c9450c58cd?auto=format&fit=crop&w=700&q=70' },
  { id: 20, shopId: 5, name: 'بطاطس بالجبنة', price: 45, imageUrl: 'https://images.unsplash.com/photo-1573080496219-bb080dd4f877?auto=format&fit=crop&w=700&q=70' },
  { id: 21, shopId: 5, name: 'فراخ مشوية', price: 140, imageUrl: 'https://images.unsplash.com/photo-1598103442097-8b74394b95c6?auto=format&fit=crop&w=700&q=70' },
  { id: 22, shopId: 10, name: 'باستا بالصوص الأبيض', price: 120, imageUrl: 'https://images.unsplash.com/photo-1621996346565-e3dbc646d9a9?auto=format&fit=crop&w=700&q=70' },
  { id: 18, shopId: 9, name: 'جبنة قريش 1 كيلو', price: 110, imageUrl: 'https://images.unsplash.com/photo-1486297678162-eb2a19b0a32d?auto=format&fit=crop&w=700&q=70' },
];
const reviews = [
  { id: 1, shopId: 1, customerName: 'أحمد', stars: 5, comment: 'التوصيل وصل بسرعة والطلب كامل' },
  { id: 2, shopId: 1, customerName: 'سارة', stars: 4, comment: 'أسعار مناسبة وتعامل محترم' },
  { id: 3, shopId: 2, customerName: 'محمود', stars: 5, comment: 'بيردوا بسرعة وبيجهزوا الطلب على طول' },
  { id: 4, shopId: 5, customerName: 'نور', stars: 5, comment: 'الأكل ممتاز والتوصيل في معاده' },
  { id: 5, shopId: 3, customerName: 'كريم', stars: 5, comment: 'مكان نضيف والمدربين متابعين كويس' },
  { id: 6, shopId: 6, customerName: 'عمر', stars: 4, comment: 'تعامل محترم ومفيش انتظار' },
  { id: 7, shopId: 4, customerName: 'حسن', stars: 5, comment: 'وصل في معاده وصلح العطل من أول مرة' },
];
// طلب توصيل جاهز للتجربة على محل صاحب الحساب (سوبر ماركت النور، shopId=1)
// عشان صاحب المحل يشوف الطلبات اللي جاتله أول ما يدخل.
const orders = [{
  id: 1, shopId: 1, shopName: 'سوبر ماركت النور', shopPhone: '01000000000',
  shopLat: 30.3042, shopLng: 30.9845,
  delivery: true, type: 'order',
  customerUserId: 1, customerName: 'أحمد محمد', customerPhone: '01011111111',
  address: 'شارع الجمهورية، بجوار صيدلية الشفاء، أشمون',
  locationName: 'شارع الجمهورية، أشمون، المنوفية',
  customerLat: 30.3075, customerLng: 30.9905,
  items: [
    { productId: 1, name: 'سكر 1 كيلو', price: 35, quantity: 2, lineTotal: 70, imageUrl: products[0].imageUrl },
    { productId: 2, name: 'زيت 1 لتر', price: 90, quantity: 1, lineTotal: 90, imageUrl: products[1].imageUrl },
  ],
  note: 'من فضلك اتصل قبل ما توصل',
  text: 'سكر 1 كيلو ×2، زيت 1 لتر ×1',
  status: 'pending', rejectReason: null, total: 160, commission: 16, deliveryFee: 15,
  deliveryUserId: null, deliveryName: '', deliveryPhone: '', acceptedAt: null, pickedUpAt: null, deliveredAt: null,
  createdAt: new Date().toISOString(),
}];
const locations = {};
const notifications = [];
let nextOrderId = 2;
let nextProductId = 100;
let nextReviewId = 100;
let nextShopId = 100;
let nextNotificationId = 1;
// قائمة سماح التوصيل الوحيدة. أي قسم خارجها دليل فقط مهما كانت علامته.
const DELIVERY_CATEGORY_NAMES = new Set(['سوبر ماركت', 'صيدلية', 'صيدليات', 'مطاعم']);
const isDeliveryCategory = (cat) => !!cat && DELIVERY_CATEGORY_NAMES.has(String(cat.name || '').trim());
const categoryOf = (shop) => categories.find((c) => c.id === Number(shop && shop.categoryId));
// توصيل المحل مشتقة من قسمه دائمًا، مش من علامة ممكن تكون غلط.
const shopDelivery = (shop) => isDeliveryCategory(categoryOf(shop));
// تطبيع البيانات: علامات الأقسام والمحلات تتصلح من القاعدة نفسها.
for (const c of categories) c.delivery = isDeliveryCategory(c);
for (const s of shops) {
  s.delivery = shopDelivery(s);
  if (!s.delivery) { delete s.etaMinutes; delete s.deliveryFee; }
}
// حالات الطلب للتوصيل فقط. الدليل ملوش طلبات ولا حالات.
const DELIVERY_STATUSES = ['pending', 'accepted', 'rejected', 'preparing', 'out_for_delivery', 'delivered'];
const STATUSES = [...DELIVERY_STATUSES];
// أسباب الرفض: not_available = المحل قال الحاجة مش متوفرة (بعد مكالمة العميل مثلًا).
const REJECT_REASONS = ['not_available', 'closed', 'other'];


// مواعيد المحل بتوقيت مصر دائمًا، حتى لو السيرفر في بلد تانية.
// openingTime/closingTime بصيغة HH:MM. لو الإغلاق أصغر من الفتح
// يبقى المحل بيعدي نص الليل (مثال 18:00 إلى 02:00). تساويهما = 24 ساعة.
// manualOpen مفتاح طوارئ: لو مقفول يدويًا المحل مقفول مهما كانت المواعيد.
function parseTimeToMinutes(value) {
  const m = String(value || '').trim().match(/^([01]\d|2[0-3]):([0-5]\d)$/);
  if (!m) return null;
  return Number(m[1]) * 60 + Number(m[2]);
}
function normalizeShopTime(value, fallback) {
  if (value == null || value === '') return fallback;
  const minutes = parseTimeToMinutes(value);
  if (minutes == null) {
    const err = new Error('اكتب الوقت بصيغة صحيحة، مثال 09:00 أو 23:30');
    err.status = 400; throw err;
  }
  return String(value).trim();
}
// توقيت القاهرة يدويًا: Intl على Vercel رجّع UTC فالمحلات بانت قافلة
// الصبح وهي فاتحة. مصر UTC+2، وصيفي UTC+3 من آخر جمعة في أبريل
// (منتصف الليل محلي) لآخر خميس في أكتوبر (منتصف الليل محلي).
function cairoOffsetHours(date = new Date()) {
  if (!(date instanceof Date) || Number.isNaN(date.getTime())) date = new Date();
  const year = date.getUTCFullYear();
  const lastWeekdayUtc = (month, weekday) => {
    const d = new Date(Date.UTC(year, month + 1, 0));
    while (d.getUTCDay() !== weekday) d.setUTCDate(d.getUTCDate() - 1);
    return d.getUTCDate();
  };
  // بداية الصيفي: آخر جمعة أبريل 00:00 محلي (+2) = الخميس 22:00 UTC.
  const dstStart = Date.UTC(year, 3, lastWeekdayUtc(3, 5) - 1, 22, 0);
  // نهاية الصيفي: آخر خميس أكتوبر 24:00 محلي (+3) = الخميس 21:00 UTC.
  const dstEnd = Date.UTC(year, 9, lastWeekdayUtc(9, 4), 21, 0);
  const t = date.getTime();
  return t >= dstStart && t < dstEnd ? 3 : 2;
}
function cairoMinutes(date = new Date()) {
  const utc = date.getUTCHours() * 60 + date.getUTCMinutes();
  return (utc + cairoOffsetHours(date) * 60) % (24 * 60);
}
function cairoDateKey(date = new Date()) {
  const shifted = new Date(date.getTime() + cairoOffsetHours(date) * 3600000);
  const pad = (n) => String(n).padStart(2, '0');
  return `${shifted.getUTCFullYear()}-${pad(shifted.getUTCMonth() + 1)}-${pad(shifted.getUTCDate())}`;
}
function isShopOpenAt(shop, date = new Date()) {
  if (!shop) return false;
  const manual = shop.manualOpen != null ? shop.manualOpen : shop.isOpen;
  if (manual === false || manual === 0) return false;
  const open = parseTimeToMinutes(shop.openingTime);
  const close = parseTimeToMinutes(shop.closingTime);
  if (open == null || close == null) return true;
  if (open === close) return true; // 24 ساعة
  const now = cairoMinutes(date);
  // لحظة الفتح مفتوح، ولحظة الإغلاق مقفول.
  return close > open ? (now >= open && now < close) : (now >= open || now < close);
}
function shopHoursLabel(shop) {
  const open = parseTimeToMinutes(shop && shop.openingTime);
  const close = parseTimeToMinutes(shop && shop.closingTime);
  if (open == null || close == null) return '';
  if (open === close) return 'مفتوح 24 ساعة';
  return `من ${shop.openingTime} لحد ${shop.closingTime}`;
}
function updateShopHours(shopId, body = {}) {
  const shop = shops.find((x) => x.id === Number(shopId));
  if (!shop) { const e = new Error('المحل مش موجود'); e.status = 404; throw e; }
  if (body.openingTime !== undefined) shop.openingTime = normalizeShopTime(body.openingTime, shop.openingTime || '09:00');
  if (body.closingTime !== undefined) shop.closingTime = normalizeShopTime(body.closingTime, shop.closingTime || '23:00');
  if (body.manualOpen !== undefined) {
    if (typeof body.manualOpen !== 'boolean') { const e = new Error('حدد المحل مفتوح يدويًا ولا مقفول'); e.status = 400; throw e; }
    shop.manualOpen = body.manualOpen;
  }
  if (body.isOpen !== undefined && body.manualOpen === undefined) {
    if (typeof body.isOpen !== 'boolean') { const e = new Error('حدد المحل مفتوح ولا مقفول'); e.status = 400; throw e; }
    shop.manualOpen = body.isOpen;
  }
  shop.isOpen = isShopOpenAt(shop);
  return shopWithRating(shop);
}

function shopWithRating(shop, now = new Date()) {
  const r = reviews.filter((x) => x.shopId === shop.id);
  const rating = r.length ? r.reduce((a, b) => a + b.stars, 0) / r.length : 0;
  const delivery = shopDelivery(shop);
  const manualOpen = shop.manualOpen != null ? !!shop.manualOpen : shop.isOpen !== false;
  const openNow = isShopOpenAt(shop, now);
  const out = {
    ...shop, delivery, manualOpen, openNow, isOpen: openNow,
    openingTime: shop.openingTime || '09:00', closingTime: shop.closingTime || '23:00',
    hoursLabel: shopHoursLabel(shop),
    rating: Math.round(rating * 10) / 10, ratingCount: r.length,
  };
  if (!delivery) { delete out.etaMinutes; delete out.deliveryFee; }
  return out;
}

function listShops({ categoryId, sort, delivery } = {}) {
  let list = shops.map((shop) => shopWithRating(shop)); // map كانت بتمرر الـ index مكان الوقت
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
        imageUrl: product.imageUrl || null,
      });
    }
  }
  return items;
}

function validCoord(v, min, max) {
  const n = Number(v);
  return v != null && Number.isFinite(n) && n >= min && n <= max && n !== 0 ? n : null;
}

// عنوان التوصيل لازم يكون شارع/منطقة/علامة، مش «أشمون» لوحدها.
// أشمون كبيرة، والدليفري محتاج يعرف فين بالظبط جوه المدينة.
function cleanAddressPart(value) {
  return String(value || '')
    .replace(/،?\s*نقطة التوصيل:\s*-?\d+\.\d+\s*,\s*-?\d+\.\d+/g, '')
    .replace(/^-?\d+\.\d+\s*,\s*-?\d+\.\d+$/, '')
    .replace(/\s+/g, ' ')
    .trim()
    .slice(0, 300);
}
function normalizeAddressText(value) {
  return cleanAddressPart(value)
    .replace(/[أإآ]/g, 'ا').replace(/ة/g, 'ه').replace(/ى/g, 'ي')
    .replace(/[،,؛;.\-_/()]/g, ' ')
    .replace(/\s+/g, ' ').trim();
}
const VAGUE_ADDRESSES = new Set([
  '', 'اشمون', 'مدينه اشمون', 'مركز اشمون', 'محافظه المنوفيه',
  'المنوفيه', 'مصر', 'موقعك المحدد في اشمون',
  'موقع العميل المحدد في اشمون', 'موقع العميل المحدد على الخريطه في اشمون',
]);
function isDetailedAddress(value) {
  const normalized = normalizeAddressText(value);
  if (VAGUE_ADDRESSES.has(normalized)) return false;
  const detail = normalized.split(' ')
    .filter((w) => !['اشمون', 'المنوفيه', 'محافظه', 'مصر', 'مركز', 'مدينه'].includes(w))
    .join(' ').trim();
  return detail.replace(/[\d\s]/g, '').length >= 3;
}
function mergeDetailedAddress(address, locationName) {
  const written = cleanAddressPart(address);
  const gps = cleanAddressPart(locationName);
  const writtenDetailed = isDetailedAddress(written);
  const gpsDetailed = isDetailedAddress(gps);
  let full = '';
  if (writtenDetailed && gpsDetailed) {
    const w = normalizeAddressText(written);
    const g = normalizeAddressText(gps);
    if (w.includes(g)) full = written;
    else if (g.includes(w)) full = gps;
    else full = `${written}، ${gps}`;
  } else if (writtenDetailed) full = written;
  else if (gpsDetailed) full = gps;
  if (full && !normalizeAddressText(full).includes('اشمون')) full = `${full}، أشمون`;
  return full.slice(0, 300);
}
function displayAddressForOrder(order) {
  const full = mergeDetailedAddress(order && order.address, order && order.locationName);
  if (full) return full;
  return order && order.customerLat != null && order.customerLng != null
    ? 'موقع العميل المحدد على الخريطة في أشمون'
    : 'أشمون';
}

function createOrder(body, commissionPercent = 10, now = new Date()) {
  const note = String(body.note || '').trim();
  const text = String(body.text || '').trim();
  if (!body.shopId || !body.customerName || !body.customerPhone) throw new Error('بيانات ناقصة');
  const shop = shops.find((s) => s.id === Number(body.shopId));
  if (!shop) throw new Error('المحل مش موجود');
  // الدليل فقط: لا طلب ولا حجز. التواصل مكالمة/واتساب من صفحة المكان.
  if (!shopDelivery(shop)) {
    throw new Error('المكان ده دليل فقط، مفيهوش طلب ولا حجز. كلمه مكالمة أو واتساب');
  }
  // التوصيل داخل مدينة أشمون بس، ولازم نقطة GPS/خريطة للتأكد.
  assertInsideAshmoun(body.customerLat, body.customerLng);
  if (!isShopOpenAt(shop, now)) {
    const label = shopHoursLabel(shop);
    const err = new Error(`المحل قافل دلوقتي${label ? `، مواعيده ${label}` : ''}. اطلب لما يفتح`);
    err.status = 409; err.code = 'SHOP_CLOSED'; throw err;
  }
  const fullAddress = mergeDetailedAddress(body.address, body.locationName);
  if (!fullAddress) {
    const err = new Error('اكتب الشارع أو المنطقة أو علامة مميزة في عنوان التوصيل، «أشمون» لوحدها مش كفاية عشان الدليفري يوصلك');
    err.status = 400; err.code = 'ADDRESS_TOO_VAGUE'; throw err;
  }
  const items = buildOrderItems(shop.id, body.items);
  if (!items.length && !note && !text) {
    throw new Error('اختار منتج واحد على الأقل أو اكتب طلبك');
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
    // الطلبات موجودة لأقسام التوصيل الثلاثة فقط.
    delivery: true,
    type: 'order',
    customerUserId: Number(body.customerUserId) || null,
    customerName: body.customerName,
    customerPhone: body.customerPhone,
    // العنوان الكامل المحفوظ: الشارع المكتوب و/أو اسم مكان GPS الدقيق.
    // لو واحد فيهم «أشمون» بس والتاني فيه شارع، الشارع هو اللي يتحفظ ويظهر.
    address: fullAddress,
    displayAddress: fullAddress,
    locationName: isDetailedAddress(body.locationName)
      ? cleanAddressPart(body.locationName)
      : fullAddress,
    shopLat: shop.lat ?? null,
    shopLng: shop.lng ?? null,
    // موقع العميل لو التطبيق بعته، وإلا نقطة قريبة من المحل في أشمون للخريطة.
    customerLat: validCoord(body.customerLat, -90, 90),
    customerLng: validCoord(body.customerLng, -180, 180),
    items,
    note,
    text: text || summary,
    status: 'pending',
    rejectReason: null,
    total,
    commission: total == null ? 0 : commissionFor(total, commissionPercent),
    // أجر الدليفري بيتثبت وقت الطلب؛ تغيير رسوم المحل بعدين ما يغيرش أرباح طلب قديم.
    deliveryFee: Math.round(Number(shop.deliveryFee || 0) * 100) / 100,
    deliveryUserId: null, deliveryName: '', deliveryPhone: '',
    acceptedAt: null, pickedUpAt: null, deliveredAt: null,
    createdAt: now.toISOString(),
  };
  orders.unshift(order);
  return order;
}

// النظام الجديد: المحل ما بيقبلش الطلب. الطلب يظهر لكل الدليفري،
// وأول واحد يقبله يتقفل عليه، يروح المحل يستلم، وبعدين يوصل للعميل.
// accepted = الدليفري قبل ورايح المحل
// preparing = وصل المحل وبيستلم/يراجع
// out_for_delivery = استلم وطالع للعميل
const ORDER_TRANSITIONS = {
  pending: ['accepted', 'rejected'],
  accepted: ['preparing', 'rejected', 'pending'],
  preparing: ['out_for_delivery', 'rejected', 'pending'],
  out_for_delivery: ['delivered'],
  delivered: [],
  rejected: [],
};
function orderError(message, status = 409) {
  const err = new Error(message); err.status = status; return err;
}
function findOrderOrThrow(id) {
  const order = orders.find((o) => o.id === Number(id));
  if (!order) throw orderError('الطلب مش موجود', 404);
  const shop = shops.find((x) => x.id === Number(order.shopId));
  if (!shopDelivery(shop)) throw orderError('المكان ده دليل فقط، مفيهوش طلب ولا حجز ولا توصيل', 400);
  return order;
}
function setOrderStatus(id, status, total, commissionPercent = 10, rejectReason, options = {}) {
  if (!STATUSES.includes(status)) throw orderError('حالة غير صحيحة', 400);
  const order = findOrderOrThrow(id);
  const actorRole = options.actorRole || null;
  // صاحب المحل ما بيقبلش ولا بيحرك التوصيل؛ يقدر بس يقول غير متوفر
  // قبل الاستلام، أو يحدد سعر طلب مكتوب من غير ما يغير الحالة.
  if (actorRole === 'owner' && status !== 'rejected' && status !== order.status) {
    throw orderError('الدليفري هو اللي بيقبل الطلب ويحركه، المحل يجهز الحاجة بس', 403);
  }
  if (actorRole === 'delivery') {
    if (Number(order.deliveryUserId) !== Number(options.actorId)) {
      throw orderError('الطلب ده مش معاك', 403);
    }
  }
  if (order.status === 'rejected') throw orderError('الطلب ده مقفول (اترفض)');
  if (order.status === 'delivered') {
    if (status === 'delivered') return order; // تكرار آمن
    throw orderError('الطلب ده اتسلم وخلص');
  }
  const sameStatus = status === order.status;
  if (!sameStatus && !(ORDER_TRANSITIONS[order.status] || []).includes(status)) {
    throw orderError(`ما ينفعش الطلب يروح من ${order.status} إلى ${status} على طول`);
  }
  if (status === 'rejected') {
    if (order.status === 'out_for_delivery') throw orderError('الطلب خرج للتوصيل وماينفعش يترفض');
    const reason = rejectReason || 'other';
    if (!REJECT_REASONS.includes(reason)) throw orderError('سبب رفض غير صحيح', 400);
    order.status = 'rejected';
    order.rejectReason = reason;
    order.commission = 0;
    return order;
  }
  if (total != null) {
    if (['out_for_delivery'].includes(order.status) && actorRole !== 'admin') {
      throw orderError('السعر اتقفل بعد استلام الطلب');
    }
    const price = Number(total);
    if (!Number.isFinite(price) || price <= 0) throw orderError('اكتب سعر الطلب صح', 400);
    order.total = Math.round(price * 100) / 100;
  }
  if (status === 'accepted' && !order.deliveryUserId && actorRole !== 'delivery' && !options.deliveryUser) {
    throw orderError('لازم دليفري يقبل الطلب الأول');
  }
  if (status === 'out_for_delivery' && order.total == null) {
    throw orderError('حدد سعر الطلب الأول قبل الاستلام');
  }
  if (!sameStatus) {
    order.status = status;
    if (status === 'pending') { // تحرير الطلب من الدليفري
      order.deliveryUserId = null; order.deliveryName = ''; order.deliveryPhone = '';
      order.acceptedAt = null; order.pickedUpAt = null;
    }
    if (status === 'accepted' && !order.acceptedAt) order.acceptedAt = new Date().toISOString();
    if (status === 'out_for_delivery' && !order.pickedUpAt) order.pickedUpAt = new Date().toISOString();
    if (status === 'delivered' && !order.deliveredAt) order.deliveredAt = new Date().toISOString();
  }
  order.rejectReason = null;
  if (order.total != null) order.commission = commissionFor(order.total, commissionPercent);
  return order;
}

// قبول ذري في الذاكرة: الفحص والتعيين في نفس الخطوة المتزامنة،
// فلو دليفري كتير ضغطوا في نفس اللحظة واحد بس يكسب. في MySQL
// نفس الضمان بـ UPDATE مشروطة في db.js عبر النسخ المختلفة.
function claimOrder(id, driver) {
  if (!driver || driver.role !== 'delivery') throw orderError('الحساب ده مش حساب دليفري', 403);
  if (driver.isActive === false) throw orderError('حساب الدليفري موقوف', 403);
  if (driver.isAvailable === false) throw orderError('انت مش متاح دلوقتي، فعّل الاستقبال الأول', 409);
  const order = findOrderOrThrow(id);
  if (order.status === 'pending' && !order.deliveryUserId) {
    order.deliveryUserId = Number(driver.id);
    order.deliveryName = driver.name || '';
    order.deliveryPhone = driver.phone || '';
    order.status = 'accepted';
    order.acceptedAt = new Date().toISOString();
    order.rejectReason = null;
    return order;
  }
  if (Number(order.deliveryUserId) === Number(driver.id) &&
      ['accepted', 'preparing', 'out_for_delivery', 'delivered'].includes(order.status)) {
    return order; // ضغط قبول مرتين: نفس النتيجة من غير خطأ
  }
  throw orderError('الطلب اتاخد خلاص، دليفري تاني سبقك');
}

function advanceDeliveryOrder(id, driver, action, total, commissionPercent = 10) {
  if (!driver || driver.role !== 'delivery') throw orderError('الحساب ده مش حساب دليفري', 403);
  const order = findOrderOrThrow(id);
  if (Number(order.deliveryUserId) !== Number(driver.id)) throw orderError('الطلب ده مش معاك', 403);
  const target = {
    arrived: 'preparing',
    pickup: 'out_for_delivery',
    delivered: 'delivered',
    release: 'pending',
  }[action];
  if (!target) throw orderError('حركة غير صحيحة', 400);
  // تكرار نفس الحركة آمن لو النت قطع والدليفري ضغط تاني.
  if (action === 'arrived' && ['preparing', 'out_for_delivery', 'delivered'].includes(order.status)) return order;
  if (action === 'pickup' && ['out_for_delivery', 'delivered'].includes(order.status)) return order;
  if (action === 'delivered' && order.status === 'delivered') return order;
  if (action === 'release' && order.status === 'out_for_delivery') {
    throw orderError('استلمت الطلب خلاص، ماينفعش تسيبه. كلم الإدارة لو في مشكلة');
  }
  return setOrderStatus(id, target, total, commissionPercent, null,
    { actorRole: 'delivery', actorId: driver.id });
}

function publicOrderForDelivery(order, driverId) {
  const mine = Number(order.deliveryUserId) === Number(driverId);
  const shop = shops.find((x) => x.id === Number(order.shopId));
  const base = {
    ...order,
    address: displayAddressForOrder(order),
    locationName: displayAddressForOrder(order),
    displayAddress: displayAddressForOrder(order),
    shopArea: shop ? shop.area || '' : '',
    shopLat: order.shopLat ?? (shop ? shop.lat : null),
    shopLng: order.shopLng ?? (shop ? shop.lng : null),
    grandTotal: order.total == null ? null
      : Math.round((Number(order.total) + Number(order.deliveryFee || 0)) * 100) / 100,
  };
  if (mine) return base;
  // قبل القبول: الدليفري يشوف اللي يحتاجه للقرار بس، من غير رقم
  // العميل أو عنوانه الدقيق أو إحداثياته.
  return {
    ...base,
    customerName: '', customerPhone: '', address: '',
    locationName: shop ? shop.area || '' : '',
    displayAddress: shop ? shop.area || '' : '',
    customerLat: null, customerLng: null,
    deliveryName: '', deliveryPhone: '',
  };
}

function deliveryDashboard(driver, now = new Date()) {
  if (!driver || driver.role !== 'delivery') throw orderError('الحساب ده مش حساب دليفري', 403);
  const available = driver.isAvailable === false ? [] : orders
    .filter((o) => o.status === 'pending' && !o.deliveryUserId)
    .sort((a, b) => a.id - b.id)
    .map((o) => publicOrderForDelivery(o, driver.id));
  const mine = orders
    .filter((o) => Number(o.deliveryUserId) === Number(driver.id))
    .sort((a, b) => b.id - a.id);
  const active = mine.filter((o) => ['accepted', 'preparing', 'out_for_delivery'].includes(o.status))
    .map((o) => publicOrderForDelivery(o, driver.id));
  const history = mine.filter((o) => o.status === 'delivered')
    .map((o) => publicOrderForDelivery(o, driver.id));
  return {
    readOnly: false,
    isAvailable: driver.isAvailable !== false,
    available, active, history,
    earnings: deliveryEarnings(driver.id, now),
  };
}

// الإدارة تفتح نفس شاشة التوصيل للمتابعة فقط: تشوف كل الطلبات
// وحالاتها وأجور التوصيل، لكن القبول والتحريك للدليفري صاحب الطلب بس.
function adminDeliveryDashboard(now = new Date()) {
  const sorted = [...orders].sort((a, b) => b.id - a.id);
  const full = (o) => publicOrderForDelivery(o, o.deliveryUserId);
  return {
    readOnly: true,
    isAvailable: true,
    available: sorted.filter((o) => o.status === 'pending' && !o.deliveryUserId).map(full),
    active: sorted.filter((o) => o.deliveryUserId &&
      ['accepted', 'preparing', 'out_for_delivery'].includes(o.status)).map(full),
    history: sorted.filter((o) => o.status === 'delivered').map(full),
    earnings: deliveryEarnings(null, now),
  };
}

function deliveryEarnings(driverId, now = new Date()) {
  const delivered = orders.filter((o) =>
    (driverId == null || Number(o.deliveryUserId) === Number(driverId)) &&
    o.status === 'delivered');
  const sum = (list) => Math.round(list.reduce((a, o) => a + Number(o.deliveryFee || 0), 0) * 100) / 100;
  const todayKey = cairoDateKey(now);
  const inDays = (days) => delivered.filter((o) => {
    const at = new Date(o.deliveredAt || o.createdAt || now);
    return now - at < days * 24 * 3600 * 1000 && at <= now;
  });
  const today = delivered.filter((o) => cairoDateKey(new Date(o.deliveredAt || o.createdAt || now)) === todayKey);
  return {
    today: sum(today), todayCount: today.length,
    last7Days: sum(inDays(7)), last7DaysCount: inDays(7).length,
    last30Days: sum(inDays(30)), last30DaysCount: inDays(30).length,
    total: sum(delivered), totalCount: delivered.length,
    cashCollected: Math.round(delivered.reduce((a, o) =>
      a + Number(o.total || 0) + Number(o.deliveryFee || 0), 0) * 100) / 100,
    shopAmount: Math.round(delivered.reduce((a, o) => a + Number(o.total || 0), 0) * 100) / 100,
  };
}

// موقع الدليفري لطلبات التوصيل بس. الدليل ملوش تتبع.
function setOrderLocation(id, lat, lng) {
  const order = orders.find((o) => o.id === Number(id));
  if (!order) throw new Error('الطلب مش موجود');
  const shop = shops.find((s) => s.id === Number(order.shopId));
  if (!shopDelivery(shop)) throw new Error('المكان ده دليل فقط، مفيهوش تتبع توصيل');
  locations[order.id] = { lat, lng, at: new Date().toISOString() };
  return locations[order.id];
}

// طلبات صاحب محل معين (أو كل الطلبات للإدارة). الأحدث أولًا.
function listOrders({ shopId, status } = {}) {
  let list = [...orders];
  if (shopId != null && shopId !== '') list = list.filter((o) => o.shopId === Number(shopId));
  if (status) list = list.filter((o) => o.status === status);
  return list.sort((a, b) => b.id - a.id);
}

function adminSummary() {
  const active = orders.filter((o) => o.status !== 'rejected');
  return {
    orders: orders.length,
    deliveryOrders: orders.length,
    rejectedOrders: orders.filter((o) => o.status === 'rejected').length,
    shops: shops.length,
    deliveryShops: shops.filter((s) => shopDelivery(s)).length,
    listingShops: shops.filter((s) => !shopDelivery(s)).length,
    sales: active.reduce((a, o) => a + (o.total || 0), 0),
    commission: Math.round(active.reduce((a, o) => a + (o.commission || 0), 0) * 100) / 100,
  };
}

// لوحة الإدارة كاملة في رد واحد: ملخص + حالات + لكل محل + لكل راجل
// (صاحب محل) + طلبات ومنتجات ومستخدمين. users بتتبعت من auth عشان
// store مايعرفش كلمات السر ولا يلمسها.
function adminOverview(users = [], commissionPercent = 10) {
  const round2 = (n) => Math.round(n * 100) / 100;
  const active = orders.filter((o) => o.status !== 'rejected');
  const delivered = orders.filter((o) => o.status === 'delivered');
  const statusCounts = {};
  for (const st of DELIVERY_STATUSES) {
    statusCounts[st] = orders.filter((o) => o.status === st).length;
  }
  const ownerOf = (shop) =>
    users.find((u) => u.role === 'owner' && Number(u.shopId) === Number(shop.id)) ||
    users.find((u) => Number(u.id) === Number(shop.ownerId)) || null;
  const shopStats = (shop) => {
    const mine = orders.filter((o) => o.shopId === shop.id);
    const mineActive = mine.filter((o) => o.status !== 'rejected');
    return {
      orders: mine.length,
      activeOrders: mine.filter((o) => !['delivered', 'rejected'].includes(o.status)).length,
      delivered: mine.filter((o) => o.status === 'delivered').length,
      rejected: mine.filter((o) => o.status === 'rejected').length,
      sales: round2(mineActive.reduce((a, o) => a + (o.total || 0), 0)),
      commission: round2(mineActive.reduce((a, o) => a + (o.commission || 0), 0)),
      products: products.filter((p) => p.shopId === shop.id).length,
    };
  };
  const perShop = shops.map((shop) => {
    const owner = ownerOf(shop);
    return {
      ...shopWithRating(shop),
      categoryName: (categoryOf(shop) || {}).name || '',
      owner: owner ? { id: owner.id, name: owner.name, phone: owner.phone } : null,
      ...shopStats(shop),
    };
  }).sort((a, b) => b.sales - a.sales || b.orders - a.orders);
  // كل راجل صاحب محل: محله وطلباته ومبيعاته وعمولته المستحقة عليه.
  const perOwner = users.filter((u) => u.role === 'owner').map((u) => {
    const shop = shops.find((s) => s.id === Number(u.shopId)) || null;
    const stats = shop ? shopStats(shop) : { orders: 0, activeOrders: 0, delivered: 0, rejected: 0, sales: 0, commission: 0, products: 0 };
    return {
      id: u.id, name: u.name, phone: u.phone, email: u.email || null,
      shopId: shop ? shop.id : u.shopId, shopName: shop ? shop.name : '',
      ...stats,
    };
  }).sort((a, b) => b.sales - a.sales);
  const perDelivery = users.filter((u) => u.role === 'delivery').map((u) => {
    const mine = orders.filter((o) => Number(o.deliveryUserId) === Number(u.id));
    const earnings = deliveryEarnings(u.id);
    return {
      id: u.id, name: u.name, phone: u.phone, email: u.email || null,
      isAvailable: u.isAvailable !== false, isActive: u.isActive !== false,
      activeOrders: mine.filter((o) => ['accepted', 'preparing', 'out_for_delivery'].includes(o.status)).length,
      delivered: mine.filter((o) => o.status === 'delivered').length,
      earnings: earnings.total, earningsToday: earnings.today, todayEarnings: earnings.today,
      cashCollected: earnings.cashCollected,
    };
  }).sort((a, b) => b.earnings - a.earnings);
  const enrichedOrders = listOrders({}).map((o) => {
    const shop = shops.find((s) => s.id === o.shopId);
    const owner = shop ? ownerOf(shop) : null;
    return {
      ...o,
      categoryName: shop ? ((categoryOf(shop) || {}).name || '') : '',
      ownerName: owner ? owner.name : '',
      ownerPhone: owner ? owner.phone : '',
      address: displayAddressForOrder(o),
      locationName: displayAddressForOrder(o),
      displayAddress: displayAddressForOrder(o),
    };
  });
  const enrichedProducts = products.map((p) => {
    const shop = shops.find((s) => s.id === p.shopId);
    return {
      ...p,
      shopName: shop ? shop.name : '',
      categoryName: shop ? ((categoryOf(shop) || {}).name || '') : '',
      delivery: shop ? shopDelivery(shop) : false,
    };
  });
  const publicUsers = users.map((u) => {
    const shop = shops.find((s) => s.id === Number(u.shopId));
    const mine = orders.filter((o) => o.customerPhone === u.phone && o.status !== 'rejected');
    return {
      id: u.id, name: u.name, phone: u.phone, email: u.email || null,
      role: u.role, shopId: u.shopId ?? null, shopName: shop ? shop.name : '',
      orders: mine.length,
      sales: round2(mine.reduce((a, o) => a + (o.total || 0), 0)),
    };
  });
  const sales = round2(active.reduce((a, o) => a + (o.total || 0), 0));
  return {
    summary: {
      ...adminSummary(),
      activeOrders: orders.filter((o) => !['delivered', 'rejected'].includes(o.status)).length,
      deliveredOrders: delivered.length,
      products: products.length,
      users: users.length,
      customers: users.filter((u) => u.role === 'user').length,
      owners: users.filter((u) => u.role === 'owner').length,
      deliveryDrivers: users.filter((u) => u.role === 'delivery').length,
      availableDeliveryDrivers: users.filter((u) => u.role === 'delivery' && u.isAvailable !== false && u.isActive !== false).length,
      waitingDeliveryOrders: orders.filter((o) => o.status === 'pending' && !o.deliveryUserId).length,
      availableOrders: orders.filter((o) => o.status === 'pending' && !o.deliveryUserId).length,
      assignedOrders: orders.filter((o) => o.deliveryUserId && ['accepted', 'preparing', 'out_for_delivery'].includes(o.status)).length,
      admins: users.filter((u) => u.role === 'admin').length,
      revenue: sales,
      deliveredRevenue: round2(delivered.reduce((a, o) => a + (o.total || 0), 0)),
      averageOrder: active.length ? round2(sales / active.length) : 0,
      commissionPercent,
    },
    statusCounts,
    perShop,
    perOwner,
    perDelivery,
    orders: enrichedOrders,
    products: enrichedProducts,
    users: publicUsers,
    categories: categories.map((c) => ({
      ...c,
      shops: shops.filter((s) => s.categoryId === c.id).length,
      orders: orders.filter((o) => {
        const shop = shops.find((s) => s.id === o.shopId);
        return shop && shop.categoryId === c.id;
      }).length,
    })),
  };
}

// إشعارات داخل التطبيق (in-app): طلب جديد لصاحب المحل، وتغيّر حالة للعميل.
// ليست Push خارجية؛ التطبيق يجلبها ويعرض شارة غير المقروء.
const ORDER_STATUS_AR = {
  pending: 'مستني دليفري يقبله',
  accepted: 'الدليفري قبله ورايح المحل',
  preparing: 'الدليفري وصل المحل وبيستلم',
  out_for_delivery: 'الدليفري استلم وطالع ليك',
  delivered: 'تم توصيله',
  rejected: 'اترفض أو غير متوفر',
};
// العميل ما يشوفش رقم الطلب العام؛ الرقم للإدارة والدليفري وصاحب المحل بس.
const CUSTOMER_ORDER_TITLE_AR = {
  pending: 'طلبك مستني دليفري يقبله',
  accepted: 'الدليفري قبل طلبك',
  preparing: 'الدليفري بيستلم طلبك',
  out_for_delivery: 'طلبك خرج للتوصيل',
  delivered: 'طلبك تم توصيله',
  rejected: 'طلبك اترفض أو غير متوفر',
};
function hideOrderNumberForCustomer(value) {
  return String(value || '')
    .replace(/الدليفري قبل طلبك رقم \d+/g, 'الدليفري قبل طلبك')
    .replace(/طلبك رقم \d+\s*/g, 'طلبك ')
    .replace(/طلب رقم \d+/g, 'طلبك')
    .replace(/رقم الطلب\s*#?AS-?\d+/gi, 'طلبك')
    .replace(/#AS-\d+/gi, '')
    .replace(/\s+/g, ' ')
    .trim();
}
function publicNotificationForUser(notification, user) {
  if (!notification || !user || user.role !== 'user') return notification;
  const title = notification.type === 'order_status' && CUSTOMER_ORDER_TITLE_AR[notification.status]
    ? CUSTOMER_ORDER_TITLE_AR[notification.status]
    : hideOrderNumberForCustomer(notification.title);
  return {
    ...notification,
    title,
    body: hideOrderNumberForCustomer(notification.body),
  };
}
const normalizePhoneDigits = (v) => {
  let d = String(v || '').replace(/[٠-٩]/g, (x) => '٠١٢٣٤٥٦٧٨٩'.indexOf(x)).replace(/[^0-9]/g, '');
  if (d.startsWith('20') && d.length === 12) d = `0${d.slice(2)}`;
  return d;
};
function createNotification({ userId = null, phone = '', shopId = null, orderId = null, type, title, body, status = null }) {
  const notification = {
    id: nextNotificationId++,
    userId: Number(userId) || null,
    phone: normalizePhoneDigits(phone),
    shopId: Number(shopId) || null,
    orderId: Number(orderId) || null,
    type,
    title,
    body,
    status,
    readAt: null,
    createdAt: new Date().toISOString(),
  };
  notifications.unshift(notification);
  return notification;
}
function notifyNewOrder(order, ownerUser = null, deliveryUsers = []) {
  const created = [createNotification({
    userId: ownerUser && ownerUser.id,
    phone: (ownerUser && ownerUser.phone) || order.shopPhone,
    shopId: order.shopId,
    orderId: order.id,
    type: 'new_order',
    title: 'طلب توصيل جديد',
    body: `طلب رقم ${order.id} في ${order.shopName}، جهز الحاجة والدليفري هييجي يستلم`,
    status: order.status,
  })];
  for (const driver of deliveryUsers) {
    if (!driver || driver.role !== 'delivery' || driver.isActive === false) continue;
    created.push(createNotification({
      userId: driver.id, phone: driver.phone, shopId: order.shopId,
      orderId: order.id, type: 'delivery_available',
      title: 'طلب جديد متاح للتوصيل',
      body: `طلب رقم ${order.id} من ${order.shopName} • أجر التوصيل ${order.deliveryFee || 0} ج`,
      status: order.status,
    }));
  }
  return created;
}
function notifyDeliveryClaim(order, ownerUser = null) {
  const created = [createNotification({
    userId: order.customerUserId, phone: order.customerPhone,
    shopId: order.shopId, orderId: order.id, type: 'order_status',
    title: 'الدليفري قبل طلبك',
    body: `${order.deliveryName || 'الدليفري'} رايح ${order.shopName} يستلم طلبك`,
    status: order.status,
  })];
  if (ownerUser) created.push(createNotification({
    userId: ownerUser.id, phone: ownerUser.phone, shopId: order.shopId,
    orderId: order.id, type: 'delivery_claimed',
    title: `دليفري جاي يستلم طلب ${order.id}`,
    body: `${order.deliveryName || 'الدليفري'} قبل الطلب ورايح محلك`,
    status: order.status,
  }));
  return created;
}
function notifyOrderStatus(order, customerUser = null) {
  return createNotification({
    userId: order.customerUserId || (customerUser && customerUser.id),
    phone: order.customerPhone,
    shopId: order.shopId,
    orderId: order.id,
    type: 'order_status',
    title: CUSTOMER_ORDER_TITLE_AR[order.status] || `طلبك ${ORDER_STATUS_AR[order.status] || order.status}`,
    body: `${order.shopName}${order.total != null ? ` • الإجمالي ${order.total} ج` : ''}`,
    status: order.status,
  });
}
function notificationBelongsTo(notification, user) {
  if (!user) return false;
  // صاحب المحل الحالي يشوف إشعارات طلبات محله.
  if (user.role === 'owner' && ['new_order', 'delivery_claimed'].includes(notification.type) &&
      Number(notification.shopId) === Number(user.shopId)) return true;
  // لو الإشعار مربوط بحساب، الحساب ده بس يشوفه. رقم الموبايل المكتوب
  // في الطلب ممكن يكون رقم شخص تاني، فلا يفتح الإشعار لحساب مختلف.
  if (notification.userId != null) {
    return Number(notification.userId) === Number(user.id);
  }
  // إشعارات قديمة من غير userId: العميل صاحب الرقم بس، ولحالة طلبه بس.
  if (user.role !== 'user' || notification.type !== 'order_status') return false;
  const userPhone = normalizePhoneDigits(user.phone);
  return !!userPhone && !!notification.phone && notification.phone === userPhone;
}
function listNotifications(user, { unreadOnly = false, limit = 100 } = {}) {
  return notifications
    .filter((n) => notificationBelongsTo(n, user))
    .filter((n) => !unreadOnly || !n.readAt)
    .sort((a, b) => b.id - a.id)
    .slice(0, Math.min(200, Math.max(1, Number(limit) || 100)))
    .map((n) => publicNotificationForUser(n, user));
}
function markNotificationRead(user, id) {
  const notification = notifications.find((n) => n.id === Number(id));
  if (!notification || !notificationBelongsTo(notification, user)) {
    const err = new Error('الإشعار مش موجود');
    err.status = 404;
    throw err;
  }
  if (!notification.readAt) notification.readAt = new Date().toISOString();
  return publicNotificationForUser(notification, user);
}
function markAllNotificationsRead(user) {
  let count = 0;
  for (const notification of notifications) {
    if (notificationBelongsTo(notification, user) && !notification.readAt) {
      notification.readAt = new Date().toISOString();
      count += 1;
    }
  }
  return { updated: count, unread: 0 };
}

// إنشاء محل حقيقي من لوحة الإدارة. التوصيل مشتق من القسم دائمًا.
function createShop(body = {}, ownerId = null) {
  const category = categories.find((c) => c.id === Number(body.categoryId));
  if (!category) throw new Error('اختار قسم المحل');
  const name = String(body.name || '').trim().replace(/\s+/g, ' ');
  if (name.length < 2 || name.length > 120) throw new Error('اكتب اسم المحل');
  const phone = normalizePhoneDigits(body.phone);
  if (!/^01[0125]\d{8}$/.test(phone)) throw new Error('اكتب رقم موبايل المحل صحيح');
  const imageUrl = String(body.imageUrl || '').trim();
  if (imageUrl && !/^https?:\/\//i.test(imageUrl)) throw new Error('رابط صورة المحل غير صحيح');
  const delivery = isDeliveryCategory(category);
  const eta = body.etaMinutes == null || body.etaMinutes === '' ? 30 : Number(body.etaMinutes);
  const fee = body.deliveryFee == null || body.deliveryFee === '' ? 0 : Number(body.deliveryFee);
  if (delivery && (!Number.isFinite(eta) || eta < 5 || eta > 240)) throw new Error('اكتب وقت التوصيل المتوقع بالدقائق');
  if (delivery && (!Number.isFinite(fee) || fee < 0 || fee > 1000)) throw new Error('اكتب رسوم التوصيل صح');
  const lat = validCoord(body.lat, -90, 90);
  const lng = validCoord(body.lng, -180, 180);
  const shop = {
    id: nextShopId++,
    categoryId: category.id,
    ownerId: Number(ownerId) || null,
    name,
    description: String(body.description || '').trim().slice(0, 500),
    phone,
    imageUrl: imageUrl || category.imageUrl || null,
    delivery,
    openingTime: normalizeShopTime(body.openingTime, '09:00'),
    closingTime: normalizeShopTime(body.closingTime, '23:00'),
    manualOpen: body.manualOpen === false || body.isOpen === false || body.isOpen === 0 ? false : true,
    isOpen: true,
    area: String(body.area || '').trim().slice(0, 150),
    ...(delivery ? { etaMinutes: Math.round(eta), deliveryFee: Math.round(fee * 100) / 100 } : {}),
    lat,
    lng,
  };
  shop.isOpen = isShopOpenAt(shop);
  shops.push(shop);
  return shopWithRating(shop);
}

function validateProductFields(b = {}, current = {}) {
  const name = String(b.name ?? current.name ?? '').trim().replace(/\s+/g, ' ');
  if (name.length < 2 || name.length > 120) throw new Error('اكتب اسم المنتج أو الخدمة');
  const price = Number(b.price ?? current.price);
  if (!Number.isFinite(price) || price < 0 || price > 1000000) throw new Error('اكتب السعر صح');
  const imageUrl = String(
    Object.prototype.hasOwnProperty.call(b, 'imageUrl') ? (b.imageUrl || '') : (current.imageUrl || ''),
  ).trim();
  const isDataImage = /^data:image\/(jpeg|jpg|png|webp);base64,[A-Za-z0-9+/=\s]+$/i.test(imageUrl);
  if (imageUrl && !/^https?:\/\//i.test(imageUrl) && !isDataImage) throw new Error('رابط صورة المنتج غير صحيح');
  if (isDataImage && imageUrl.length > 220000) throw new Error('صورة المنتج كبيرة، اختار صورة أصغر');
  return { name, price: Math.round(price * 100) / 100, imageUrl: imageUrl || null };
}

function addProduct(shopId, b = {}) {
  const shop = shops.find((s) => s.id === Number(shopId));
  if (!shop) {
    const e = new Error('المحل مش موجود'); e.status = 404; throw e;
  }
  const p = {
    id: nextProductId++,
    shopId: Number(shopId),
    ...validateProductFields(b),
  };
  products.push(p);
  return p;
}

function findProduct(shopId, productId) {
  const product = products.find((p) =>
    p.id === Number(productId) && p.shopId === Number(shopId));
  if (!product) {
    const e = new Error('المنتج مش موجود في المحل ده'); e.status = 404; throw e;
  }
  return product;
}

function updateProduct(shopId, productId, b = {}) {
  const product = findProduct(shopId, productId);
  Object.assign(product, validateProductFields(b, product));
  return product;
}

function deleteProduct(shopId, productId) {
  const product = findProduct(shopId, productId);
  products.splice(products.indexOf(product), 1);
  return { ...product, deleted: true };
}

function listReviews(shopId) {
  const id = Number(shopId);
  if (!Number.isInteger(id) || !shops.some((shop) => shop.id === id)) {
    const err = new Error('المحل مش موجود');
    err.status = 404;
    throw err;
  }
  return reviews
    .filter((review) => review.shopId === id)
    .sort((a, b) => b.id - a.id);
}

function addReview(shopId, b = {}, user = null) {
  if (!user) {
    const err = new Error('سجّل دخول الأول عشان تقيّم المحل');
    err.status = 401;
    throw err;
  }
  if (user.role !== 'user') {
    const err = new Error('التقييم متاح للعملاء بس');
    err.status = 403;
    throw err;
  }
  const id = Number(shopId);
  if (!Number.isInteger(id) || !shops.some((shop) => shop.id === id)) {
    const err = new Error('المحل مش موجود');
    err.status = 404;
    throw err;
  }
  if (!b || typeof b !== 'object' || Array.isArray(b) ||
      !Number.isInteger(b.stars) || b.stars < 1 || b.stars > 5) {
    const err = new Error('اختار تقييم من نجمة لخمس نجوم');
    err.status = 400;
    throw err;
  }
  if (b.comment !== undefined && b.comment !== null && typeof b.comment !== 'string') {
    const err = new Error('اكتب التعليق بشكل صحيح');
    err.status = 400;
    throw err;
  }
  const comment = String(b.comment || '').trim();
  if (comment.length > 500) {
    const err = new Error('التعليق طويل، خليه 500 حرف أو أقل');
    err.status = 400;
    throw err;
  }
  const customerName = String(user.name || 'عميل أشمون').trim().slice(0, 100) || 'عميل أشمون';
  const r = {
    id: nextReviewId++,
    shopId: id,
    userId: Number(user.id) || null,
    customerName,
    stars: b.stars,
    comment,
    createdAt: new Date().toISOString(),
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
  notifications,
  STATUSES,
  DELIVERY_STATUSES,
  DELIVERY_CATEGORY_NAMES,
  isDeliveryCategory,
  shopDelivery,
  REJECT_REASONS,
  listShops,
  shopWithRating,
  buildOrderItems,
  listOrders,
  createOrder,
  setOrderStatus,
  setOrderLocation,
  adminSummary,
  adminOverview,
  addProduct,
  updateProduct,
  deleteProduct,
  listReviews,
  addReview,
  createShop,
  parseTimeToMinutes, cairoMinutes, cairoDateKey, isShopOpenAt, shopHoursLabel, updateShopHours,
  ORDER_TRANSITIONS, ASHMOUN_BOUNDARY, isInsideAshmoun, assertInsideAshmoun, claimOrder, advanceDeliveryOrder, publicOrderForDelivery, deliveryDashboard, adminDeliveryDashboard, deliveryEarnings,
  isDetailedAddress, mergeDetailedAddress, displayAddressForOrder,
  createNotification,
  notifyNewOrder,
  notifyDeliveryClaim,
  notifyOrderStatus,
  listNotifications,
  publicNotificationForUser,
  markNotificationRead,
  markAllNotificationsRead,
  ORDER_STATUS_AR,
  setNextIds({ order, product, review, shop, notification } = {}) {
    if (order) nextOrderId = Math.max(nextOrderId, order);
    if (product) nextProductId = Math.max(nextProductId, product);
    if (review) nextReviewId = Math.max(nextReviewId, review);
    if (shop) nextShopId = Math.max(nextShopId, shop);
    if (notification) nextNotificationId = Math.max(nextNotificationId, notification);
  },
};
