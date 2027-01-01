const express = require('express');
const cors = require('cors');
const store = require('./store');
const auth = require('./auth');
const db = require('./db');
const { searchAll } = require('./search');
const { createRateLimiter } = require('./rateLimit');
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
app.use('/api/orders', (req,res,next)=>{ res.set('Cache-Control','no-store, no-cache, must-revalidate'); next(); });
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
app.use(db.middleware);
app.use(auth.attachUser);
const loginLimiter = createRateLimiter({ windowMs: 15 * 60 * 1000, max: 10 });
const registerLimiter = createRateLimiter({
  windowMs: 60 * 60 * 1000,
  max: 5,
  message: 'محاولات إنشاء حساب كتير، استنى شوية وجرّب تاني',
});
const socialAuthLimiter = createRateLimiter({ windowMs: 15 * 60 * 1000, max: 20 });
const percent = () => Number(process.env.COMMISSION_PERCENT || 10);
const wrap = fn => (req,res) => { try { res.json(fn(req)); } catch(e){ res.status(e.status||400).json({error:e.message}); } };
app.get('/api/health', (req,res)=>res.json({ok:true,app:'أشمون في جيبك',database:db.enabled?'mysql':'memory'}));
// حسابات بأدوار: user / owner / admin (حسابات الاختبار في auth.js فقط).
app.post('/api/auth/login', loginLimiter, wrap(req=>auth.login(req.body||{})));
app.post('/api/auth/register', registerLimiter, wrap(req=>auth.register(req.body||{})));
// دخول جوجل: Flutter يبعت idToken وExpress يتحقق ويرجع JWT بتاعنا.
app.post('/api/auth/google', socialAuthLimiter, async (req,res)=>{ try { res.json(await auth.googleLogin(req.body||{})); } catch(e){ res.status(e.status||400).json({error:e.message}); } });
// دخول فيسبوك: Flutter يبعت accessToken وExpress يتحقق عند Graph API.
app.post('/api/auth/facebook', socialAuthLimiter, async (req,res)=>{ try { res.json(await auth.facebookLogin(req.body||{})); } catch(e){ res.status(e.status||400).json({error:e.message}); } });
app.get('/api/auth/me', auth.requireRole('user','owner','admin'), wrap(req=>({user:auth.publicUser(req.user)})));
app.get('/api/categories', wrap(()=>store.categories));
app.get('/api/shops', wrap(req=>store.listShops(req.query)));
// بحث فوري: منتجات من كل المحلات + المحلات، بتطبيع عربي ذكي.
app.get('/api/search', wrap(req=>searchAll(store, req.query.q || '')));
app.get('/api/shops/:id/products', wrap(req=>store.products.filter(p=>p.shopId===Number(req.params.id))));
app.post('/api/shops/:id/products', auth.requireRole('owner','admin'), wrap(req=>{
  if (req.user.role==='owner' && Number(req.user.shopId)!==Number(req.params.id)) { const e=new Error('تقدر تدير منتجات محلك بس'); e.status=403; throw e; }
  return store.addProduct(req.params.id,req.body);
}));
app.get('/api/shops/:id/reviews', wrap(req=>store.reviews.filter(r=>r.shopId===Number(req.params.id))));
app.post('/api/shops/:id/reviews', wrap(req=>store.addReview(req.params.id,req.body)));
// صاحب المحل يشوف طلبات محله بس (حتى لو طلب shopId تاني)، والإدارة/العميل حسب الفلتر.
app.get('/api/orders', wrap(req=>{
  const shopId = req.user && req.user.role==='owner' ? req.user.shopId : req.query.shopId;
  return store.listOrders({shopId, status:req.query.status});
}));
// طلب واحد مباشرة لشاشة متابعة العميل (polling كل 5 ثواني).
app.get('/api/orders/:id', wrap(req=>{
  const order = store.orders.find(o=>o.id===Number(req.params.id));
  if (!order) { const e=new Error('الطلب مش موجود'); e.status=404; throw e; }
  if (req.user && req.user.role==='owner' && Number(req.user.shopId)!==Number(order.shopId)) {
    const e=new Error('الطلب ده مش لمحلك'); e.status=403; throw e;
  }
  return order;
}));
app.post('/api/orders', wrap(req=>store.createOrder(req.body,percent())));
app.patch('/api/orders/:id/status', auth.requireRole('owner','admin'), wrap(req=>{
  const order=store.orders.find(o=>o.id===Number(req.params.id));
  if (req.user.role==='owner' && order && Number(req.user.shopId)!==Number(order.shopId)) { const e=new Error('الطلب ده مش لمحلك'); e.status=403; throw e; }
  return store.setOrderStatus(req.params.id,req.body.status,req.body.total,percent(),req.body.rejectReason);
}));
app.post('/api/orders/:id/location', wrap(req=>store.setOrderLocation(req.params.id,req.body.lat,req.body.lng)));
app.get('/api/orders/:id/location', wrap(req=>store.locations[req.params.id]||null));
app.get('/api/admin/summary', auth.requireRole('admin'), wrap(()=>store.adminSummary()));
app.get('/api/admin/shops', auth.requireRole('admin'), wrap(()=>store.listShops({})));
// لوحة الإدارة كاملة: ملخص وحالات ولكل محل/صاحب محل وطلبات ومنتجات ومستخدمين.
app.get('/api/admin/overview', auth.requireRole('admin'), wrap(()=>store.adminOverview(auth.users, percent())));
app.get('/api/admin/users', auth.requireRole('admin'), wrap(()=>auth.listUsers()));
app.get('/api/admin/products', auth.requireRole('admin'), wrap(()=>store.adminOverview(auth.users, percent()).products));
// رفع صورة مضغوطة على Cloudinary المجاني (يحتاج مفاتيحك في .env)
app.post('/api/upload', async (req,res)=>{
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
