const express = require('express');
const cors = require('cors');
const store = require('./store');
const auth = require('./auth');
const db = require('./db');
const { searchAll } = require('./search');
const { createRateLimiter } = require('./rateLimit');
const { sendPrivacy } = require('./privacy');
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
app.use(['/api/orders','/api/notifications'], (req,res,next)=>{ res.set('Cache-Control','no-store, no-cache, must-revalidate'); next(); });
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
app.get('/api/health', (req,res)=>res.json({ok:true,app:'أشمون في جيبك',database:db.enabled?'mysql':'memory'}));
// حسابات بأدوار: user / owner / admin (حسابات الاختبار في auth.js فقط).
app.post('/api/auth/login', loginLimiter, wrap(req=>auth.login(req.body||{})));
app.post('/api/auth/register', registerLimiter, wrap(req=>auth.register(req.body||{})));
// دخول جوجل: Flutter يبعت idToken وExpress يتحقق ويرجع JWT بتاعنا.
app.post('/api/auth/google', googleAuthLimiter, async (req,res)=>{ try { res.json(await auth.googleLogin(req.body||{})); } catch(e){ res.status(e.status||400).json({error:e.message}); } });
app.get('/api/auth/me', auth.requireRole('user','owner','admin'), wrap(req=>({user:auth.publicUser(req.user)})));
app.get('/api/auth/providers', wrap(()=>({
  google: !!String(process.env.GOOGLE_CLIENT_ID || '').trim(),
})));
app.get('/api/categories', wrap(()=>store.categories));
app.get('/api/shops', wrap(req=>store.listShops(req.query)));
// بحث فوري: منتجات من كل المحلات + المحلات، بتطبيع عربي ذكي.
app.get('/api/search', wrap(req=>searchAll(store, req.query.q || '')));
app.get('/api/shops/:id/products', wrap(req=>store.products.filter(p=>p.shopId===Number(req.params.id))));
app.post('/api/shops/:id/products', auth.requireRole('owner','admin'), wrap(req=>{
  if (req.user.role==='owner' && Number(req.user.shopId)!==Number(req.params.id)) { const e=new Error('تقدر تدير منتجات محلك بس'); e.status=403; throw e; }
  return store.addProduct(req.params.id,req.body);
}));
app.get('/api/shops/:id/reviews', wrap(req=>store.listReviews(req.params.id)));
// التقييم للعميل المسجل بس، والاسم بييجي من حسابه مش من جسم الطلب.
app.post('/api/shops/:id/reviews', auth.requireRole('user'), reviewLimiter,
  wrap(req=>store.addReview(req.params.id, req.body || {}, req.user)));
// إشعارات داخل التطبيق: صاحب المحل للطلب الجديد، والعميل لتغيّر الحالة.
app.get('/api/notifications', auth.requireRole('user','owner','admin'), wrap(req=>{
  const items = store.listNotifications(req.user, {
    unreadOnly: req.query.unread === 'true',
    limit: req.query.limit,
  });
  return { items, unread: store.listNotifications(req.user, { unreadOnly: true, limit: 200 }).length };
}));
app.patch('/api/notifications/:id/read', auth.requireRole('user','owner','admin'),
  wrap(req=>store.markNotificationRead(req.user, req.params.id)));
app.post('/api/notifications/read-all', auth.requireRole('user','owner','admin'),
  wrap(req=>store.markAllNotificationsRead(req.user)));
// عزل الحسابات: العميل يشوف طلباته بس، وصاحب المحل طلبات محله بس،
// والإدارة تشوف الكل. الطلبات القديمة من غير customerUserId بتتربط
// برقم موبايل صاحب الحساب، لكن أي طلب جديد بياخد id الحساب من التوكن.
const canAccessOrder = (user, order) => {
  if (!user || !order) return false;
  if (user.role === 'admin') return true;
  if (user.role === 'owner') return Number(user.shopId) === Number(order.shopId);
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
app.get('/api/orders', auth.requireRole('user','owner','admin'), wrap(req=>{
  const shopId = req.user.role==='owner' ? req.user.shopId : req.query.shopId;
  return store.listOrders({shopId, status:req.query.status})
    .filter(order => canAccessOrder(req.user, order));
}));
// طلب واحد مباشرة لشاشة متابعة العميل (polling كل 8 ثواني).
app.get('/api/orders/:id', auth.requireRole('user','owner','admin'),
  wrap(req=>findAccessibleOrder(req)));
app.post('/api/orders', auth.requireRole('user'), wrap(req=>{
  const body = { ...(req.body || {}) };
  // ما نثقش في customerUserId جاي من العميل؛ الحساب من التوكن بس.
  body.customerUserId = req.user.id;
  if (!String(body.customerName || '').trim()) body.customerName = req.user.name;
  if (!String(body.customerPhone || '').trim()) body.customerPhone = req.user.phone || '';
  const order = store.createOrder(body, percent());
  const shop = store.shops.find(s=>s.id===order.shopId);
  const owner = auth.users.find(u=>u.role==='owner' && u.isActive !== false &&
    (Number(u.shopId)===Number(order.shopId) || Number(u.id)===Number(shop && shop.ownerId)));
  store.notifyNewOrder(order, owner);
  return order;
}));
app.patch('/api/orders/:id/status', auth.requireRole('owner','admin'), wrap(req=>{
  const order=store.orders.find(o=>o.id===Number(req.params.id));
  if (req.user.role==='owner' && order && Number(req.user.shopId)!==Number(order.shopId)) { const e=new Error('الطلب ده مش لمحلك'); e.status=403; throw e; }
  const previousStatus = order && order.status;
  const updated = store.setOrderStatus(req.params.id,req.body.status,req.body.total,percent(),req.body.rejectReason);
  if (previousStatus !== updated.status) {
    const customer = auth.users.find(u=>Number(u.id)===Number(updated.customerUserId)) ||
      auth.users.find(u=>u.role==='user' && auth.normalizePhone(u.phone)===auth.normalizePhone(updated.customerPhone));
    store.notifyOrderStatus(updated, customer);
  }
  return updated;
}));
app.post('/api/orders/:id/location', auth.requireRole('owner','admin'), wrap(req=>{
  findAccessibleOrder(req);
  return store.setOrderLocation(req.params.id,req.body.lat,req.body.lng);
}));
app.get('/api/orders/:id/location', auth.requireRole('user','owner','admin'), wrap(req=>{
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
