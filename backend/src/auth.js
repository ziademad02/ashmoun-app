const crypto = require('crypto');

// حسابات بأدوار: user (عميل عادي) / owner (صاحب محل) / admin (إدارة المنصة).
// كلمات السر متخزنة مهشّرة (scrypt + ملح لكل حساب)، مش نص صريح أبدًا.
// الحسابات التجريبية للتجربة فقط وتتغير قبل الإطلاق الحقيقي.
const ROLES = ['user', 'owner', 'admin'];
const hashPassword = (password, salt = crypto.randomBytes(16).toString('hex')) => ({
  salt,
  hash: crypto.scryptSync(String(password), salt, 64).toString('hex'),
});
const verifyPassword = (password, salt, hash) => {
  const candidate = crypto.scryptSync(String(password), salt, 64);
  const expected = Buffer.from(hash, 'hex');
  return candidate.length === expected.length && crypto.timingSafeEqual(candidate, expected);
};

let nextUserId = 100;
const users = [];
function seedUser({ id, name, phone, email, password, role, shopId = null, googleId = null, facebookId = null }) {
  const { salt, hash } = hashPassword(password);
  const user = { id, name, phone, email, role, shopId, googleId, facebookId, salt, passwordHash: hash };
  users.push(user);
  return user;
}
// حسابات التجربة (معروضة في شاشة الدخول في التطبيق):
seedUser({ id: 1, name: 'مستخدم أشمون', phone: '01011111111', email: 'user@ashmoun.app', password: '123456', role: 'user' });
seedUser({ id: 2, name: 'صاحب سوبر ماركت النور', phone: '01022222222', email: 'owner@ashmoun.app', password: '123456', role: 'owner', shopId: 1 });
seedUser({ id: 3, name: 'إدارة أشمون في جيبك', phone: '01033333333', email: 'admin@ashmoun.app', password: '123456', role: 'admin' });

const publicUser = (u) => ({
  id: u.id, name: u.name, phone: u.phone || '', email: u.email, role: u.role, shopId: u.shopId,
});

// توكن موقّع HMAC (JWT بسيط من غير مكتبات خارجية).
const secret = () => process.env.JWT_SECRET || 'ashmoun-dev-secret-change-in-production';
const b64 = (obj) => Buffer.from(JSON.stringify(obj)).toString('base64url');
function signToken(user) {
  const header = b64({ alg: 'HS256', typ: 'JWT' });
  const payload = b64({
    sub: user.id, role: user.role, shopId: user.shopId,
    exp: Math.floor(Date.now() / 1000) + 30 * 24 * 3600,
  });
  const sig = crypto.createHmac('sha256', secret()).update(`${header}.${payload}`).digest('base64url');
  return `${header}.${payload}.${sig}`;
}
function verifyToken(token) {
  const parts = String(token || '').split('.');
  if (parts.length !== 3) return null;
  const sig = crypto.createHmac('sha256', secret()).update(`${parts[0]}.${parts[1]}`).digest('base64url');
  if (sig.length !== parts[2].length || !crypto.timingSafeEqual(Buffer.from(sig), Buffer.from(parts[2]))) return null;
  try {
    const payload = JSON.parse(Buffer.from(parts[1], 'base64url').toString());
    if (!payload.exp || payload.exp < Math.floor(Date.now() / 1000)) return null;
    return users.find((u) => u.id === payload.sub) || null;
  } catch { return null; }
}

const normalizePhone = (v) => String(v || '').replace(/[^0-9]/g, '').replace(/^20(?=1)/, '0');
function findByIdentifier(identifier) {
  const raw = String(identifier || '').trim().toLowerCase();
  const phone = normalizePhone(identifier);
  return users.find((u) => u.email === raw || normalizePhone(u.phone) === phone) || null;
}

function login({ identifier, phone, email, password, role } = {}) {
  const user = findByIdentifier(identifier || phone || email);
  if (!user || !verifyPassword(password || '', user.salt, user.passwordHash)) {
    const err = new Error('رقم الموبايل أو كلمة السر غلط');
    err.status = 401;
    throw err;
  }
  if (role && ROLES.includes(role) && user.role !== role) {
    const err = new Error('الحساب ده مش من النوع اللي اخترته');
    err.status = 403;
    throw err;
  }
  return { token: signToken(user), user: publicUser(user) };
}

// إنشاء حساب جديد: عميل عادي فقط من التطبيق.
// حسابات صاحب المحل والإدارة بتتعمل من الإدارة بعد الاتفاق مع المحل.
function register({ name, phone, email, password } = {}) {
  if (!String(name || '').trim()) throw new Error('اكتب الاسم');
  if (normalizePhone(phone).length < 10) throw new Error('اكتب رقم موبايل صحيح');
  if (!password || String(password).length < 6) throw new Error('كلمة السر 6 حروف أو أرقام على الأقل');
  if (findByIdentifier(phone) || (email && findByIdentifier(email))) {
    throw new Error('في حساب مسجل بالبيانات دي، سجّل دخول');
  }
  const user = seedUser({
    id: nextUserId++, name: String(name).trim(), phone: normalizePhone(phone),
    email: email ? String(email).trim().toLowerCase() : null,
    password, role: 'user',
  });
  return { token: signToken(user), user: publicUser(user) };
}


// دخول جوجل من غير Firebase: التطبيق يبعت Google ID token، وExpress
// يتحقق منه بـ google-auth-library مقابل GOOGLE_CLIENT_ID (Web client ID
// من Google Cloud المجاني). ممكن أكتر من client id مفصولين بفاصلة
// (Android/iOS/Web). بعد التحقق بنعمل/نلاقي حساب العميل ونرجع JWT بتاعنا.
async function verifyGoogleIdToken(idToken, verifyFn) {
  const clientIds = String(process.env.GOOGLE_CLIENT_ID || '')
    .split(',').map((v) => v.trim()).filter(Boolean);
  if (!verifyFn && !clientIds.length) {
    const err = new Error('الدخول بجوجل لسه مش متربط على السيرفر (GOOGLE_CLIENT_ID)');
    err.status = 501;
    throw err;
  }
  if (!idToken || typeof idToken !== 'string') {
    const err = new Error('ابعت Google ID token');
    err.status = 400;
    throw err;
  }
  try {
    if (verifyFn) return await verifyFn(idToken, clientIds);
    const { OAuth2Client } = require('google-auth-library');
    const client = new OAuth2Client(clientIds[0]);
    const ticket = await client.verifyIdToken({
      idToken,
      audience: clientIds,
    });
    return ticket.getPayload();
  } catch (e) {
    if (e.status) throw e;
    const err = new Error('توكن جوجل مش صحيح أو منتهي، جرّب تسجل دخول تاني');
    err.status = 401;
    throw err;
  }
}

async function googleLogin({ idToken } = {}, verifyFn) {
  const payload = await verifyGoogleIdToken(idToken, verifyFn);
  const email = String(payload && payload.email || '').trim().toLowerCase();
  const googleId = String(payload && payload.sub || '').trim();
  const emailVerified = payload && (payload.email_verified === true || payload.email_verified === 'true');
  if (!googleId || !email || !emailVerified) {
    const err = new Error('حساب جوجل ده مش موثق بالإيميل');
    err.status = 401;
    throw err;
  }
  let user = users.find((u) => u.googleId === googleId) ||
    users.find((u) => String(u.email || '').toLowerCase() === email);
  if (!user) {
    user = seedUser({
      id: nextUserId++,
      name: String(payload.name || '').trim() || 'عميل أشمون',
      phone: null,
      email,
      password: crypto.randomBytes(32).toString('hex'),
      role: 'user',
      googleId,
    });
  } else if (!user.googleId) {
    user.googleId = googleId;
  }
  return { token: signToken(user), user: publicUser(user) };
}


// دخول فيسبوك مجانًا من Express: التطبيق يبعت Facebook access token،
// وExpress يتحقق منه عند Graph API (debug_token ببيانات التطبيق
// FACEBOOK_APP_ID/SECRET) ثم يجيب بيانات المستخدم من /me، ويعمل/يلاقي
// حساب العميل ويرجع JWT بتاعنا. fetchFn للحقن في الاختبارات.
async function facebookLogin({ accessToken } = {}, fetchFn) {
  const appId = process.env.FACEBOOK_APP_ID || '';
  const appSecret = process.env.FACEBOOK_APP_SECRET || '';
  if (!fetchFn && (!appId || !appSecret)) {
    const err = new Error('الدخول بفيسبوك لسه مش متربط على السيرفر (FACEBOOK_APP_ID/SECRET)');
    err.status = 501;
    throw err;
  }
  if (!accessToken || typeof accessToken !== 'string') {
    const err = new Error('ابعت Facebook access token');
    err.status = 400;
    throw err;
  }
  const getJson = fetchFn || (async (url) => {
    const r = await fetch(url);
    return r.json();
  });
  let profile;
  try {
    const debug = await getJson(
      'https://graph.facebook.com/debug_token?input_token=' +
      encodeURIComponent(accessToken) +
      '&access_token=' + encodeURIComponent(`${appId}|${appSecret}`));
    const data = debug && debug.data;
    if (!data || data.is_valid !== true || String(data.app_id) !== String(appId)) {
      const err = new Error('توكن فيسبوك مش صحيح أو مش للتطبيق ده');
      err.status = 401;
      throw err;
    }
    profile = await getJson(
      'https://graph.facebook.com/me?fields=id,name,email&access_token=' +
      encodeURIComponent(accessToken));
  } catch (e) {
    if (e.status) throw e;
    const err = new Error('مش قادرين نتحقق من حساب فيسبوك دلوقتي');
    err.status = 401;
    throw err;
  }
  const facebookId = String(profile && profile.id || '').trim();
  const email = String(profile && profile.email || '').trim().toLowerCase() || null;
  if (!facebookId) {
    const err = new Error('حساب فيسبوك ده مش واضح');
    err.status = 401;
    throw err;
  }
  let user = users.find((u) => u.facebookId === facebookId) ||
    (email && users.find((u) => String(u.email || '').toLowerCase() === email));
  if (!user) {
    user = seedUser({
      id: nextUserId++,
      name: String(profile.name || '').trim() || 'عميل أشمون',
      phone: null,
      email,
      password: crypto.randomBytes(32).toString('hex'),
      role: 'user',
      facebookId,
    });
  } else if (!user.facebookId) {
    user.facebookId = facebookId;
  }
  return { token: signToken(user), user: publicUser(user) };
}

// Middleware: يقرأ التوكن لو موجود ويحط المستخدم في req.user (من غير ما يرفض).
function attachUser(req, res, next) {
  const header = req.headers.authorization || '';
  req.user = header.startsWith('Bearer ') ? verifyToken(header.slice(7)) : null;
  next();
}
function requireRole(...roles) {
  return (req, res, next) => {
    if (!req.user) return res.status(401).json({ error: 'سجّل دخول الأول' });
    if (!roles.includes(req.user.role)) return res.status(403).json({ error: 'الحساب ده ملوش صلاحية هنا' });
    next();
  };
}

const listUsers = () => users.map(publicUser);
module.exports = {
  ROLES, users, publicUser, listUsers, login, register, googleLogin, verifyGoogleIdToken, facebookLogin, verifyToken, attachUser, requireRole,
  setNextUserId(n) { nextUserId = Math.max(nextUserId, n); },
};
