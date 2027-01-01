const crypto = require('crypto');

// حسابات بأدوار: user (عميل عادي) / owner (صاحب محل) / admin (إدارة المنصة).
// كلمات السر متخزنة مهشّرة (scrypt + ملح لكل حساب)، مش نص صريح أبدًا.
// الحسابات المزروعة للاختبار فقط، لا تظهر في التطبيق وتتغير قبل الإطلاق.
const ROLES = ['user', 'owner', 'admin'];
const hashPassword = (password, salt = crypto.randomBytes(16).toString('hex')) => ({
  salt,
  hash: crypto.scryptSync(String(password), salt, 64).toString('hex'),
});
const verifyPassword = (password, salt, hash) => {
  if (typeof password !== 'string' || password.length > 128) return false;
  if (!/^[a-f0-9]{32}$/i.test(String(salt || ''))) return false;
  if (!/^[a-f0-9]{128}$/i.test(String(hash || ''))) return false;
  const candidate = crypto.scryptSync(password, salt, 64);
  const expected = Buffer.from(hash, 'hex');
  return candidate.length === expected.length && crypto.timingSafeEqual(candidate, expected);
};
// Hash وهمي ثابت حتى لا يكشف زمن الرد إن الحساب غير موجود.
const DUMMY_PASSWORD = hashPassword('not-a-real-password');

let nextUserId = 100;
const users = [];
function seedUser({ id, name, phone, email, password, role, shopId = null, googleId = null, facebookId = null, seedKey = null, isActive = true }) {
  const { salt, hash } = hashPassword(password);
  const user = { id, name, phone, email, role, shopId, googleId, facebookId, seedKey, isActive, salt, passwordHash: hash };
  users.push(user);
  return user;
}
// حسابات البداية/الاختبار لا تعتمد على كلمة سر ثابتة في الإنتاج:
// - تطوير/اختبار: تعمل افتراضيًا لتسهيل التجربة، ويمكن إيقافها بـ SEED_TEST_ACCOUNTS=false.
// - إنتاج: مقفولة تلقائيًا ما لم تُضبط كلمة سر قوية لكل حساب في البيئة.
//   SEED_CUSTOMER_PASSWORD / SEED_OWNER_PASSWORD / SEED_ADMIN_PASSWORD
// ويمكن أيضًا تغيير الهاتف/الإيميل/الاسم بمتغيرات SEED_*_PHONE/EMAIL/NAME.
const SEED_ACCOUNTS = [
  { seedKey: 'customer', id: 1, name: 'مستخدم أشمون', phone: '01011111111', email: 'user@ashmoun.app', role: 'user', envPrefix: 'SEED_CUSTOMER' },
  { seedKey: 'owner', id: 2, name: 'صاحب سوبر ماركت النور', phone: '01022222222', email: 'owner@ashmoun.app', role: 'owner', shopId: 1, envPrefix: 'SEED_OWNER' },
  { seedKey: 'admin', id: 3, name: 'إدارة أشمون في جيبك', phone: '01033333333', email: 'admin@ashmoun.app', role: 'admin', envPrefix: 'SEED_ADMIN' },
];
for (const seed of SEED_ACCOUNTS) {
  seedUser({ ...seed, password: crypto.randomBytes(32).toString('hex') });
}

function applySeedAccountConfig(env = process.env) {
  const production = env.NODE_ENV === 'production';
  const explicitlyEnabled = String(env.SEED_TEST_ACCOUNTS || '').toLowerCase() === 'true';
  const explicitlyDisabled = String(env.SEED_TEST_ACCOUNTS || '').toLowerCase() === 'false';
  for (const seed of SEED_ACCOUNTS) {
    let user = users.find((u) => u.seedKey === seed.seedKey) ||
      users.find((u) => Number(u.id) === seed.id && u.role === seed.role);
    if (!user) {
      user = seedUser({ ...seed, password: crypto.randomBytes(32).toString('hex') });
    }
    user.seedKey = seed.seedKey;
    const envPassword = String(env[`${seed.envPrefix}_PASSWORD`] || '');
    const envPhone = String(env[`${seed.envPrefix}_PHONE`] || '').trim();
    const envEmail = String(env[`${seed.envPrefix}_EMAIL`] || '').trim().toLowerCase();
    const envName = String(env[`${seed.envPrefix}_NAME`] || '').trim();
    if (envName) user.name = envName.slice(0, 80);
    if (envPhone && /^01[0125]\d{8}$/.test(envPhone.replace(/[^0-9]/g, ''))) {
      user.phone = envPhone.replace(/[^0-9]/g, '');
    }
    if (envEmail && /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(envEmail)) user.email = envEmail;

    let enabled = false;
    let password = '';
    if (!explicitlyDisabled) {
      if (envPassword) {
        // في الإنتاج لا نقبل كلمة سر قصيرة/ضعيفة لحساب مزروع.
        enabled = !production || (envPassword.length >= 12 && /[A-Za-z\u0600-\u06FF]/.test(envPassword) && /[0-9]/.test(envPassword));
        password = envPassword;
      } else if (!production) {
        enabled = true;
        password = '123456';
      } else if (explicitlyEnabled) {
        // تفعيل صريح وحده لا يكفي في الإنتاج من غير كلمة سر بيئة.
        enabled = false;
      }
    }
    user.isActive = enabled;
    if (enabled) {
      if (!verifyPassword(password, user.salt, user.passwordHash)) {
        const hashed = hashPassword(password);
        user.salt = hashed.salt;
        user.passwordHash = hashed.hash;
      }
    } else {
      // إبطال أي كلمة سر قديمة محفوظة في قاعدة البيانات فورًا.
      user.salt = 'disabled';
      user.passwordHash = 'disabled';
    }
  }
  return users.filter((u) => u.seedKey).map((u) => ({ seedKey: u.seedKey, isActive: !!u.isActive }));
}
applySeedAccountConfig();

// الرد العام لا يحتوي أبدًا passwordHash أو salt أو معرفات مزودي الدخول.
const publicUser = (u) => ({
  id: u.id,
  name: u.name,
  phone: u.phone || '',
  email: u.email || null,
  role: u.role,
  shopId: u.shopId ?? null,
  isActive: u.isActive !== false,
});

// توكن موقّع HMAC (JWT بسيط من غير مكتبات خارجية)، بصلاحية محدودة
// وبيانات إصدار/انتهاء يتم التحقق منها عند كل استخدام.
const TOKEN_ISSUER = 'ashmoun-app';
const TOKEN_AUDIENCE = 'ashmoun-mobile';
const tokenLifetimeSeconds = () => {
  const configured = Number(process.env.JWT_EXPIRES_SECONDS || 7 * 24 * 3600);
  if (!Number.isFinite(configured)) return 7 * 24 * 3600;
  return Math.min(30 * 24 * 3600, Math.max(3600, Math.floor(configured)));
};
const secret = () => {
  const value = process.env.JWT_SECRET || '';
  if (value.length >= 32) return value;
  if (process.env.NODE_ENV === 'production') {
    const err = new Error('إعدادات الأمان على السيرفر غير مكتملة');
    err.status = 500;
    throw err;
  }
  return 'ashmoun-dev-secret-change-in-production';
};
const b64 = (obj) => Buffer.from(JSON.stringify(obj)).toString('base64url');
function signToken(user) {
  const now = Math.floor(Date.now() / 1000);
  const header = b64({ alg: 'HS256', typ: 'JWT' });
  const payload = b64({
    sub: user.id,
    role: user.role,
    shopId: user.shopId ?? null,
    iss: TOKEN_ISSUER,
    aud: TOKEN_AUDIENCE,
    iat: now,
    exp: now + tokenLifetimeSeconds(),
  });
  const sig = crypto.createHmac('sha256', secret()).update(`${header}.${payload}`).digest('base64url');
  return `${header}.${payload}.${sig}`;
}
function verifyToken(token) {
  if (typeof token !== 'string' || token.length > 4096) return null;
  const parts = token.split('.');
  if (parts.length !== 3 || parts.some((part) => !/^[A-Za-z0-9_-]+$/.test(part))) return null;
  let expectedSig;
  try {
    expectedSig = crypto.createHmac('sha256', secret()).update(`${parts[0]}.${parts[1]}`).digest('base64url');
  } catch { return null; }
  if (expectedSig.length !== parts[2].length ||
      !crypto.timingSafeEqual(Buffer.from(expectedSig), Buffer.from(parts[2]))) return null;
  try {
    const header = JSON.parse(Buffer.from(parts[0], 'base64url').toString());
    const payload = JSON.parse(Buffer.from(parts[1], 'base64url').toString());
    const now = Math.floor(Date.now() / 1000);
    if (header.alg !== 'HS256' || header.typ !== 'JWT') return null;
    if (payload.iss !== TOKEN_ISSUER || payload.aud !== TOKEN_AUDIENCE) return null;
    if (!Number.isInteger(payload.sub) || !ROLES.includes(payload.role)) return null;
    if (!Number.isInteger(payload.iat) || !Number.isInteger(payload.exp)) return null;
    if (payload.iat > now + 60 || payload.exp <= now) return null;
    if (payload.exp - payload.iat > 30 * 24 * 3600) return null;
    const user = users.find((u) => u.id === payload.sub);
    if (!user || user.isActive === false || user.role !== payload.role) return null;
    if ((user.shopId ?? null) !== (payload.shopId ?? null)) return null;
    return user;
  } catch { return null; }
}

const arabicDigits = (v) => String(v || '').replace(/[٠-٩]/g, (d) => '٠١٢٣٤٥٦٧٨٩'.indexOf(d));
const normalizePhone = (v) => {
  let digits = arabicDigits(v).replace(/[^0-9]/g, '');
  if (digits.startsWith('0020')) digits = digits.slice(2);
  if (digits.startsWith('20') && digits.length === 12) digits = `0${digits.slice(2)}`;
  return digits;
};
const isEgyptianMobile = (v) => /^01[0125]\d{8}$/.test(normalizePhone(v));
const normalizeEmail = (v) => String(v || '').trim().toLowerCase();
const isEmail = (v) => {
  const email = normalizeEmail(v);
  return email.length <= 254 && /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email);
};
const validationError = (message) => {
  const err = new Error(message);
  err.status = 400;
  return err;
};
function validatePassword(password, { registration = false } = {}) {
  if (typeof password !== 'string' || !password || password.length > 128) {
    throw validationError('اكتب كلمة السر');
  }
  if (registration &&
      (password.length < 8 || !/[A-Za-z\u0600-\u06FF]/.test(password) || !/[0-9]/.test(password))) {
    throw validationError('كلمة السر 8 حروف على الأقل وفيها حرف ورقم');
  }
}
function findByIdentifier(identifier) {
  const raw = normalizeEmail(identifier);
  const phone = normalizePhone(identifier);
  return users.find((u) =>
    (raw && normalizeEmail(u.email) === raw) ||
    (phone && normalizePhone(u.phone) === phone)) || null;
}

function login({ identifier, phone, email, password, role } = {}) {
  const id = identifier || phone || email;
  if (typeof id !== 'string' || (!isEgyptianMobile(id) && !isEmail(id))) {
    throw validationError('اكتب رقم موبايل أو إيميل صحيح');
  }
  validatePassword(password);
  if (role !== undefined && role !== null && role !== '' && !ROLES.includes(role)) {
    throw validationError('نوع الحساب غير صحيح');
  }
  const user = findByIdentifier(id);
  // نفذ نفس تكلفة التحقق حتى لو الحساب غير موجود.
  const passwordOk = verifyPassword(
    password,
    user?.salt || DUMMY_PASSWORD.salt,
    user?.passwordHash || DUMMY_PASSWORD.hash,
  );
  if (!user || user.isActive === false || !passwordOk) {
    const err = new Error('رقم الموبايل أو كلمة السر غلط');
    err.status = 401;
    throw err;
  }
  if (role && user.role !== role) {
    const err = new Error('الحساب ده مش من النوع اللي اخترته');
    err.status = 403;
    throw err;
  }
  return { token: signToken(user), user: publicUser(user) };
}

// إنشاء حساب جديد: عميل عادي فقط من التطبيق.
// حسابات صاحب المحل والإدارة بتتعمل من الإدارة بعد الاتفاق مع المحل.
function register({ name, phone, email, password } = {}) {
  const cleanName = String(name || '').replace(/[\u0000-\u001f\u007f]/g, ' ').trim().replace(/\s+/g, ' ');
  if (cleanName.length < 2 || cleanName.length > 80) {
    throw validationError('اكتب الاسم من حرفين إلى 80 حرف');
  }
  if (!isEgyptianMobile(phone)) throw validationError('اكتب رقم موبايل مصري صحيح');
  const cleanEmail = email ? normalizeEmail(email) : null;
  if (cleanEmail && !isEmail(cleanEmail)) throw validationError('اكتب إيميل صحيح');
  validatePassword(password, { registration: true });
  if (findByIdentifier(phone) || (cleanEmail && findByIdentifier(cleanEmail))) {
    const err = new Error('في حساب مسجل بالبيانات دي، سجّل دخول');
    err.status = 409;
    throw err;
  }
  const user = seedUser({
    id: nextUserId++, name: cleanName, phone: normalizePhone(phone),
    email: cleanEmail,
    password, role: 'user',
  });
  return { token: signToken(user), user: publicUser(user) };
}

// إنشاء صاحب محل حقيقي من لوحة الإدارة فقط (لا تسجيل ذاتي لأصحاب المحلات).
function createOwner({ name, phone, email, password, shopId } = {}) {
  const cleanName = String(name || '').replace(/[\u0000-\u001f\u007f]/g, ' ').trim().replace(/\s+/g, ' ');
  if (cleanName.length < 2 || cleanName.length > 80) throw validationError('اكتب اسم صاحب المحل');
  if (!isEgyptianMobile(phone)) throw validationError('اكتب رقم موبايل صاحب المحل صحيح');
  const cleanEmail = email ? normalizeEmail(email) : null;
  if (cleanEmail && !isEmail(cleanEmail)) throw validationError('اكتب إيميل صاحب المحل صحيح');
  validatePassword(password, { registration: true });
  const cleanShopId = Number(shopId);
  if (!Number.isInteger(cleanShopId) || cleanShopId <= 0) throw validationError('اختار المحل اللي هيرتبط بيه صاحب المحل');
  if (findByIdentifier(phone) || (cleanEmail && findByIdentifier(cleanEmail))) {
    const err = new Error('في حساب مسجل برقم الموبايل أو الإيميل ده');
    err.status = 409;
    throw err;
  }
  const user = seedUser({
    id: nextUserId++, name: cleanName, phone: normalizePhone(phone),
    email: cleanEmail, password, role: 'owner', shopId: cleanShopId,
  });
  return publicUser(user);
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
  if (!idToken || typeof idToken !== 'string' || idToken.length > 8192) {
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
  } else if (user.isActive === false) {
    const err = new Error('الحساب ده موقوف، كلم إدارة المنصة');
    err.status = 403;
    throw err;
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
  if (!accessToken || typeof accessToken !== 'string' || accessToken.length > 8192) {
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
    const expiresAt = Number(data && data.expires_at || 0);
    if (!data || data.is_valid !== true || String(data.app_id) !== String(appId) ||
        (expiresAt > 0 && expiresAt * 1000 <= Date.now())) {
      const err = new Error('توكن فيسبوك مش صحيح أو منتهي أو مش للتطبيق ده');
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
  } else if (user.isActive === false) {
    const err = new Error('الحساب ده موقوف، كلم إدارة المنصة');
    err.status = 403;
    throw err;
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
  ROLES, users, publicUser, listUsers, applySeedAccountConfig, createOwner, normalizePhone, isEgyptianMobile, tokenLifetimeSeconds, login, register, googleLogin, verifyGoogleIdToken, facebookLogin, verifyToken, attachUser, requireRole,
  setNextUserId(n) { nextUserId = Math.max(nextUserId, n); },
};
