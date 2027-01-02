const express = require('express');
const cors = require('cors');
const store = require('./store');
const auth = require('./auth');
const db = require('./db');
const { searchAll } = require('./search');
const { createRateLimiter } = require('./rateLimit');
const { sendPrivacy } = require('./privacy');
const uiTheme = require('./uiTheme');
const app = express();
app.disable('x-powered-by');
app.set('trust proxy', 1);
const allowedOrigins = String(process.env.CORS_ORIGINS || '')
  .split(',').map((v) => v.trim()).filter(Boolean);
app.use(cors({
  origin(origin, callback) {
    // تطبيقات الموبايل لا ترسل Origin؛ المتصفحات في الإنتاج تحتاج allowlist.
    if (!origin || allowedOrigins.includes(origin) ||
        process.env.NODE_ENV !== 'production') return callback(null, true);
    return callback(null, false);
  },
}));
app.use((req, res, next) => {
  res.set('X-Content-Type-Options', 'nosniff');
  res.set('X-Frame-Options', 'DENY');
  res.set('Referrer-Policy', 'no-referrer');
  res.set('Permissions-Policy', 'camera=(), microphone=(), geolocation=()');
  if (req.path.startsWith('/api/auth/')) {
    res.set('Cache-Control', 'no-store, no-cache, must-revalidate');
  }
  next();
});
app.use(['/api/orders','/api/notifications','/api/delivery'], (req,res,next)=>{ res.set('Cache-Control','no-store, no-cache, must-revalidate'); next(); });
app.use(express.json({ limit: '2mb' }));
app.use((err, req, res, next) => {
  if (err?.type === 'entity.parse.failed' || err instanceof SyntaxError) {
    return res.status(400).json({ error: 'بيانات غير صحيحة' });
  }
  if (err?.type === 'entity.too.large') {
    return res.status(413).json({ error: 'حجم البيانات كبير' });
  }
  return next(err);
});
// صفحة عامة لمتاجر التطبيقات والمستخدمين، من غير تسجيل دخول أو قاعدة بيانات.
app.get('/privacy', sendPrivacy);
app.use(db.middleware);
app.use(auth.attachUser);
const loginLimiter = createRateLimiter({ windowMs: 15 * 60 * 1000, max: 10 });
const registerLimiter = createRateLimiter({
  windowMs: 60 * 60 * 1000,
  max: 5,
  message: 'محاولات إنشاء حساب كتير، استنى شوية وجرّب تاني',
});
const googleAuthLimiter = createRateLimiter({ windowMs: 15 * 60 * 1000, max: 20 });
const reviewLimiter = createRateLimiter({
  windowMs: 60 * 60 * 1000,
  max: 20,
  message: 'بعت تقييمات كتير، استنى شوية وجرّب تاني',
});
const percent = () => Number(process.env.COMMISSION_PERCENT || 10);
const wrap = fn => (req,res) => { try { res.json(fn(req)); } catch(e){ res.status(e.status||400).json({error:e.message}); } };
const wrapAsync = fn => async (req,res) => { try { res.json(await fn(req)); } catch(e){ res.status(e.status||400).json({error:e.message}); } };
app.get('/api/health', (req,res)=>res.json({ok:true,app:'أشمون في جيبك',database:db.enabled?'mysql':'memory'}));
// حسابات بأدوار: user / owner / admin / delivery.
app.post('/api/auth/login', loginLimiter, wrap(req=>auth.login(req.body||{})));
app.post('/api/auth/register', registerLimiter, wrap(req=>auth.register(req.body||{})));
// دخول جوجل: Flutter يبعت idToken وExpress يتحقق ويرجع JWT بتاعنا.
app.post('/api/auth/google', googleAuthLimiter, async (req,res)=>{ try { res.json(await auth.googleLogin(req.body||{})); } catch(e){ res.status(e.status||400).json({error:e.message}); } });
app.get('/api/auth/me', auth.requireRole('user','owner','admin','delivery'), wrap(req=>({user:auth.publicUser(req.user)})));
app.get('/api/auth/providers', wrap(()=>({
  google: !!String(process.env.GOOGLE_CLIENT_ID || '').trim(),
})));
// Server-driven UI: الثيم والبانر والألوان والزينة من السيرفر.
// الافتراضي عادي وبسيط؛ الأدمن يختار تلقائي/كريسماس/رمضان.
app.get('/api/ui-theme', wrap(()=>uiTheme.resolve()));
app.put('/api/admin/ui-theme', auth.requireRole('admin'), wrapAsync(async req=>{
  const previous = uiTheme.mode;
  const result = uiTheme.setMode((req.body || {}).mode);
  if (db.enabled && !(await db.persistUiTheme())) {
    uiTheme.restore(previous);
    const e=new Error('السيرفر ما قدرش يحفظ شكل التطبيق، جرّب تاني'); e.status=503; throw e;
  }
  return result;
}));
app.get('/api/categories', wrap(()=>store.categories));
app.get('/api/shops', wrap(req=>store.listShops(req.query)));
// بحث فوري: منتجات من كل المحلات + المحلات، بتطبيع عربي ذكي.
app.get('/api/search', wrap(req=>searchAll(store, req.query.q || '')));
app.get('/api/shops/:id/products', wrap(req=>store.products.filter(p=>p.shopId===Number(req.params.id))));
app.post('/api/shops/:id/products', auth.requireRole('owner','admin'), wrap(req=>{
  if (req.user.role==='owner' && Number(req.user.shopId)!==Number(req.params.id)) { const e=new Error('تقدر تدير منتجات محلك بس'); e.status=403; throw e; }
  return store.addProduct(req.params.id,req.body);
}));
const assertCanManageShopProducts = (req, shopId) => {
  if (req.user.role==='owner' && Number(req.user.shopId)!==Number(shopId)) {
    const e=new Error('تقدر تدير منتجات محلك بس'); e.status=403; throw e;
  }
};
app.patch('/api/shops/:id/products/:productId', auth.requireRole('owner','admin'), wrapAsync(async req=>{
  assertCanManageShopProducts(req, req.params.id);
  const existing = store.products.find(p=>p.id===Number(req.params.productId) && p.shopId===Number(req.params.id));
  const before = existing ? { ...existing } : null;
  const product = store.updateProduct(req.params.id, req.params.productId, req.body || {});
  if (db.enabled && !(await db.persistProduct(product.id))) {
    if (before) Object.assign(product, before);
    const e=new Error('السيرفر ما قدرش يحفظ تعديل المنتج، جرّب تاني'); e.status=503; throw e;
  }
  return product;
}));
app.delete('/api/shops/:id/products/:productId', auth.requireRole('owner','admin'), wrapAsync(async req=>{
  assertCanManageShopProducts(req, req.params.id);
  const index = store.products.findIndex(p=>p.id===Number(req.params.productId) && p.shopId===Number(req.params.id));
  const deleted = store.deleteProduct(req.params.id, req.params.productId);
  if (db.enabled && !(await db.deleteProduct(deleted.id))) {
    const { deleted: _deleted, ...product } = deleted;
    store.products.splice(Math.max(0, index), 0, product);
    const e=new Error('السيرفر ما قدرش يحذف المنتج، جرّب تاني'); e.status=503; throw e;
  }
  return deleted;
}));
// مواعيد المحل: صاحب المحل لمحله بس، والإدارة لأي محل.
// العميل ما يقدرش يطلب والمحل قافل (فحص في createOrder + transaction).
app.patch('/api/shops/:id/hours', auth.requireRole('owner','admin'), wrapAsync(async req=>{
  if (req.user.role==='owner' && Number(req.user.shopId)!==Number(req.params.id)) {
    const e=new Error('تقدر تعدل مواعيد محلك بس'); e.status=403; throw e;
  }
  const shop = store.updateShopHours(req.params.id, req.body || {});
  if (db.enabled && !(await db.persistShop(shop.id))) {
    await db.refresh();
    const e=new Error('السيرفر ما قدرش يحفظ المواعيد، جرّب تاني'); e.status=503; throw e;
  }
  return shop;
}));
app.get('/api/shops/:id/reviews', wrap(req=>store.listReviews(req.params.id)));
// التقييم للعميل المسجل بس، والاسم بييجي من حسابه مش من جسم الطلب.
app.post('/api/shops/:id/reviews', auth.requireRole('user'), reviewLimiter,
  wrap(req=>store.addReview(req.params.id, req.body || {}, req.user)));
// إشعارات داخل التطبيق: صاحب المحل للطلب الجديد، والعميل لتغيّر الحالة.
app.get('/api/notifications', auth.requireRole('user','owner','admin','delivery'), wrap(req=>{
  const items = store.listNotifications(req.user, {
    unreadOnly: req.query.unread === 'true',
    limit: req.query.limit,
  });
  return { items, unread: store.listNotifications(req.user, { unreadOnly: true, limit: 200 }).length };
}));
app.patch('/api/notifications/:id/read', auth.requireRole('user','owner','admin','delivery'),
  wrap(req=>store.markNotificationRead(req.user, req.params.id)));
app.post('/api/notifications/read-all', auth.requireRole('user','owner','admin','delivery'),
  wrap(req=>store.markAllNotificationsRead(req.user)));
// عزل الحسابات: العميل يشوف طلباته بس، وصاحب المحل طلبات محله بس،
// والإدارة تشوف الكل. الطلبات القديمة من غير customerUserId بتتربط
// برقم موبايل صاحب الحساب، لكن أي طلب جديد بياخد id الحساب من التوكن.
const canAccessOrder = (user, order) => {
  if (!user || !order) return false;
  if (user.role === 'admin') return true;
  if (user.role === 'owner') return Number(user.shopId) === Number(order.shopId);
  if (user.role === 'delivery') return Number(order.deliveryUserId) === Number(user.id);
  if (user.role !== 'user') return false;
  if (order.customerUserId != null) {
    return Number(order.customerUserId) === Number(user.id);
  }
  return !!user.phone && !!order.customerPhone &&
    auth.normalizePhone(user.phone) === auth.normalizePhone(order.customerPhone);
};
const findAccessibleOrder = (req) => {
  const order = store.orders.find(o=>o.id===Number(req.params.id));
  if (!order) { const e=new Error('الطلب مش موجود'); e.status=404; throw e; }
  if (!canAccessOrder(req.user, order)) {
    const e=new Error('الطلب ده مش تابع لحسابك'); e.status=403; throw e;
  }
  return order;
};
app.get('/api/orders', auth.requireRole('user','owner','admin','delivery'), wrap(req=>{
  const shopId = req.user.role==='owner' ? req.user.shopId : req.query.shopId;
  return store.listOrders({shopId, status:req.query.status})
    .filter(order => canAccessOrder(req.user, order))
    .map(order => req.user.role === 'delivery'
      ? store.publicOrderForDelivery(order, req.user.id)
      : { ...order, address: store.displayAddressForOrder(order),
          locationName: store.displayAddressForOrder(order),
          displayAddress: store.displayAddressForOrder(order) });
}));
// طلب واحد مباشرة لشاشة متابعة العميل (polling كل 8 ثواني).
app.get('/api/orders/:id', auth.requireRole('user','owner','admin','delivery'),
  wrap(req=>{
    const order = findAccessibleOrder(req);
    return { ...order, address: store.displayAddressForOrder(order),
      locationName: store.displayAddressForOrder(order),
      displayAddress: store.displayAddressForOrder(order) };
  }));
app.post('/api/orders', auth.requireRole('user'), wrapAsync(async req=>{
  const body = { ...(req.body || {}) };
  // ما نثقش في customerUserId جاي من العميل؛ الحساب من التوكن بس.
  body.customerUserId = req.user.id;
  if (!String(body.customerName || '').trim()) body.customerName = req.user.name;
  if (!String(body.customerPhone || '').trim()) body.customerPhone = req.user.phone || '';
  const order = store.createOrder(body, percent());
  const shop = store.shops.find(s=>s.id===order.shopId);
  const owner = auth.users.find(u=>u.role==='owner' && u.isActive !== false &&
    (Number(u.shopId)===Number(order.shopId) || Number(u.id)===Number(shop && shop.ownerId)));
  const drivers = auth.users.filter(u=>u.role==='delivery' && u.isActive !== false && u.isAvailable !== false);
  const createdNotifications = store.notifyNewOrder(order, owner, drivers);
  try {
    await db.insertOrderAtomic(order, createdNotifications);
  } catch (e) {
    // الطلب ما اتحفظش: شيله من الذاكرة وإشعاراته عشان ما يظهرش وهمي.
    const oi = store.orders.indexOf(order);
    if (oi >= 0) store.orders.splice(oi, 1);
    for (const n of createdNotifications) {
      const ni = store.notifications.indexOf(n);
      if (ni >= 0) store.notifications.splice(ni, 1);
    }
    throw e;
  }
  return order;
}));
// صاحب المحل: رفض/غير متوفر أو تحديد سعر بس. الإدارة: تجاوز عند الحاجة.
// القبول والحركة للدليفري من /api/delivery.
app.patch('/api/orders/:id/status', auth.requireRole('owner','admin'), wrapAsync(async req=>{
  const order=store.orders.find(o=>o.id===Number(req.params.id));
  if (!order) { const e=new Error('الطلب مش موجود'); e.status=404; throw e; }
  if (req.user.role==='owner' && Number(req.user.shopId)!==Number(order.shopId)) { const e=new Error('الطلب ده مش لمحلك'); e.status=403; throw e; }
  const previousStatus = order.status;
  const updated = store.setOrderStatus(req.params.id,req.body.status,req.body.total,percent(),req.body.rejectReason,
    { actorRole: req.user.role, actorId: req.user.id });
  if (!(await db.transitionOrderAtomic(updated, previousStatus))) {
    await Promise.all([db.refreshOrders(), db.refreshNotifications()]);
    const e=new Error('حالة الطلب اتغيرت في نفس اللحظة، حدّث وشوف الحالة الجديدة'); e.status=409; throw e;
  }
  if (previousStatus !== updated.status) {
    const customer = auth.users.find(u=>Number(u.id)===Number(updated.customerUserId)) ||
      auth.users.find(u=>u.role==='user' && auth.normalizePhone(u.phone)===auth.normalizePhone(updated.customerPhone));
    const created = [store.notifyOrderStatus(updated, customer)];
    await db.insertNotificationRows(created);
  }
  return updated;
}));
// حسابات الدليفري: طلبات متاحة، قبول أول واحد، استلام، توصيل، أرباح.
app.get('/api/delivery/orders', auth.requireRole('delivery','admin'),
  wrap(req=>req.user.role === 'admin'
    ? store.adminDeliveryDashboard()
    : store.deliveryDashboard(req.user)));
app.post('/api/delivery/availability', auth.requireRole('delivery'), wrapAsync(async req=>{
  const user = auth.setDeliveryAvailability(req.user, (req.body || {}).isAvailable);
  if (db.enabled && !(await db.persistUser(req.user.id))) {
    const e=new Error('السيرفر ما قدرش يحفظ حالة الاستقبال، جرّب تاني'); e.status=503; throw e;
  }
  return { user, isAvailable: user.isAvailable };
}));
app.post('/api/delivery/orders/:id/accept', auth.requireRole('delivery'), wrapAsync(async req=>{
  const driver = req.user;
  if (driver.isAvailable === false) {
    const e=new Error('انت مش متاح دلوقتي، فعّل الاستقبال الأول'); e.status=409; throw e;
  }
  const existing = store.orders.find(o=>o.id===Number(req.params.id));
  if (!existing) { const e=new Error('الطلب مش موجود'); e.status=404; throw e; }
  const claimed = await db.claimOrderAtomic(req.params.id, driver);
  if (claimed === false) {
    await db.refreshOrders();
    const e=new Error('الطلب اتاخد خلاص، دليفري تاني سبقك'); e.status=409; throw e;
  }
  const wasMine = Number(existing.deliveryUserId) === Number(driver.id);
  const order = store.claimOrder(req.params.id, driver);
  if (!wasMine && claimed !== 'already-mine') {
    const shop = store.shops.find(s=>s.id===order.shopId);
    const owner = auth.users.find(u=>u.role==='owner' && u.isActive !== false &&
      (Number(u.shopId)===Number(order.shopId) || Number(u.id)===Number(shop && shop.ownerId)));
    await db.insertNotificationRows(store.notifyDeliveryClaim(order, owner));
  }
  return store.publicOrderForDelivery(order, driver.id);
}));
const deliveryAction = (action) => wrapAsync(async req=>{
  const order = store.orders.find(o=>o.id===Number(req.params.id));
  if (!order) { const e=new Error('الطلب مش موجود'); e.status=404; throw e; }
  const previousStatus = order.status;
  const updated = store.advanceDeliveryOrder(
    req.params.id, req.user, action, (req.body || {}).total, percent());
  if (updated.status !== previousStatus || (req.body || {}).total != null) {
    if (!(await db.transitionOrderAtomic(updated, previousStatus, req.user.id))) {
      await Promise.all([db.refreshOrders(), db.refreshNotifications()]);
      const fresh = store.orders.find(o=>o.id===Number(req.params.id));
      // لو الحركة اتسجلت فعلًا (تكرار بعد قطع نت) رجع الحالة الحالية.
      if (fresh && Number(fresh.deliveryUserId)===Number(req.user.id) &&
          fresh.status === updated.status) {
        return store.publicOrderForDelivery(fresh, req.user.id);
      }
      const e=new Error('حالة الطلب اتغيرت في نفس اللحظة، حدّث وشوف الحالة الجديدة'); e.status=409; throw e;
    }
    if (updated.status !== previousStatus) {
      const created = action === 'release'
        ? auth.users
            .filter(u=>u.role==='delivery' && u.isActive !== false && u.isAvailable !== false && u.id !== req.user.id)
            .map(driver=>store.createNotification({
              userId: driver.id, phone: driver.phone, shopId: updated.shopId,
              orderId: updated.id, type: 'delivery_available',
              title: 'طلب متاح للتوصيل',
              body: `طلب رقم ${updated.id} من ${updated.shopName} • أجر التوصيل ${updated.deliveryFee || 0} ج`,
              status: updated.status,
            }))
        : [store.notifyOrderStatus(updated, null)];
      await db.insertNotificationRows(created);
    }
  }
  return store.publicOrderForDelivery(updated, req.user.id);
});
app.post('/api/delivery/orders/:id/arrived', auth.requireRole('delivery'), deliveryAction('arrived'));
app.post('/api/delivery/orders/:id/pickup', auth.requireRole('delivery'), deliveryAction('pickup'));
app.post('/api/delivery/orders/:id/delivered', auth.requireRole('delivery'), deliveryAction('delivered'));
app.post('/api/delivery/orders/:id/release', auth.requireRole('delivery'), deliveryAction('release'));
app.post('/api/orders/:id/location', auth.requireRole('delivery','admin'), wrap(req=>{
  const order = findAccessibleOrder(req);
  if (req.user.role === 'delivery' &&
      !['accepted','preparing','out_for_delivery'].includes(order.status)) {
    const e=new Error('مشاركة الموقع أثناء التوصيل بس'); e.status=409; throw e;
  }
  const lat = Number(req.body.lat); const lng = Number(req.body.lng);
  if (!Number.isFinite(lat) || lat < -90 || lat > 90 || !Number.isFinite(lng) || lng < -180 || lng > 180) {
    const e=new Error('إحداثيات الموقع غير صحيحة'); e.status=400; throw e;
  }
  return store.setOrderLocation(req.params.id,lat,lng);
}));
app.get('/api/orders/:id/location', auth.requireRole('user','owner','admin','delivery'), wrap(req=>{
  findAccessibleOrder(req);
  return store.locations[req.params.id]||null;
}));
// إنشاء محلات حقيقية وأصحابها ومنتجاتها من لوحة الإدارة.
app.post('/api/admin/shops', auth.requireRole('admin'), wrap(req=>{
  const body = req.body || {};
  const ownerBody = body.owner && typeof body.owner === 'object' ? body.owner : null;
  // تحقق من صاحب المحل قبل إنشاء المحل حتى لا نترك محلًا يتيمًا عند الخطأ.
  if (ownerBody) {
    if (!ownerBody.name || !auth.isEgyptianMobile(ownerBody.phone)) {
      const e = new Error('اكتب اسم ورقم موبايل صاحب المحل صح'); e.status = 400; throw e;
    }
    if (!ownerBody.password || String(ownerBody.password).length < 8 ||
        !/[A-Za-z\u0600-\u06FF]/.test(String(ownerBody.password)) ||
        !/[0-9]/.test(String(ownerBody.password))) {
      const e = new Error('كلمة سر صاحب المحل 8 حروف على الأقل وفيها حرف ورقم'); e.status = 400; throw e;
    }
    if (auth.users.some(u=>auth.normalizePhone(u.phone)===auth.normalizePhone(ownerBody.phone) ||
        (ownerBody.email && String(u.email || '').toLowerCase()===String(ownerBody.email).toLowerCase()))) {
      const e = new Error('في حساب مسجل برقم موبايل أو إيميل صاحب المحل'); e.status = 409; throw e;
    }
  }
  const shop = store.createShop(body);
  let owner = null;
  if (ownerBody) {
    owner = auth.createOwner({ ...ownerBody, shopId: shop.id });
    const savedShop = store.shops.find(s=>s.id===shop.id);
    if (savedShop) savedShop.ownerId = owner.id;
  }
  return { shop: store.shopWithRating(store.shops.find(s=>s.id===shop.id)), owner };
}));
app.post('/api/admin/owners', auth.requireRole('admin'), wrap(req=>{
  const shop = store.shops.find(s=>s.id===Number(req.body && req.body.shopId));
  if (!shop) { const e = new Error('المحل مش موجود'); e.status = 404; throw e; }
  const owner = auth.createOwner(req.body || {});
  shop.ownerId = owner.id;
  return owner;
}));
app.post('/api/admin/customers', auth.requireRole('admin'), wrap(req=>auth.createCustomer(req.body || {})));
app.post('/api/admin/delivery', auth.requireRole('admin'), wrap(req=>auth.createDelivery(req.body || {})));
app.get('/api/admin/delivery', auth.requireRole('admin'),
  wrap(()=>store.adminOverview(auth.users, percent()).perDelivery));
app.post('/api/admin/products', auth.requireRole('admin'), wrap(req=>{
  const shopId = Number(req.body && req.body.shopId);
  if (!store.shops.some(s=>s.id===shopId)) { const e = new Error('المحل مش موجود'); e.status = 404; throw e; }
  return store.addProduct(shopId, req.body || {});
}));
app.get('/api/admin/summary', auth.requireRole('admin'), wrap(()=>store.adminSummary()));
app.get('/api/admin/shops', auth.requireRole('admin'), wrap(()=>store.listShops({})));
// لوحة الإدارة كاملة: ملخص وحالات ولكل محل/صاحب محل وطلبات ومنتجات ومستخدمين.
app.get('/api/admin/overview', auth.requireRole('admin'), wrap(()=>store.adminOverview(auth.users, percent())));
app.get('/api/admin/users', auth.requireRole('admin'), wrap(()=>auth.listUsers()));
app.get('/api/admin/products', auth.requireRole('admin'), wrap(()=>store.adminOverview(auth.users, percent()).products));
// رفع صورة مضغوطة على Cloudinary المجاني (يحتاج مفاتيحك في .env)
app.post('/api/upload', auth.requireRole('owner','admin'), async (req,res)=>{
  if(!process.env.CLOUDINARY_CLOUD_NAME) return res.status(501).json({error:'Cloudinary لسه مش متربط'});
  try{ const cloudinary=require('cloudinary').v2;
    cloudinary.config({cloud_name:process.env.CLOUDINARY_CLOUD_NAME,api_key:process.env.CLOUDINARY_API_KEY,api_secret:process.env.CLOUDINARY_API_SECRET});
    const r=await cloudinary.uploader.upload(req.body.image,{folder:'ashmoun',transformation:[{width:800,crop:'limit',quality:'auto',fetch_format:'auto'}]});
    res.json({url:r.secure_url});
  }catch(e){ res.status(500).json({error:'رفع الصورة فشل'}); }});
app.use((err, req, res, next) => {
  if (res.headersSent) return next(err);
  return res.status(err.status || 500).json({
    error: err.status ? err.message : 'حدث خطأ في السيرفر',
  });
});
module.exports = app;
