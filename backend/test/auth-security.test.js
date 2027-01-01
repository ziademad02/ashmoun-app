const test = require('node:test');
const assert = require('node:assert');
const crypto = require('crypto');
const auth = require('../src/auth');
const { createRateLimiter } = require('../src/rateLimit');

const decode = (part) => JSON.parse(Buffer.from(part, 'base64url').toString());

test('seeded test accounts still login but public user leaks no secrets', () => {
  for (const [phone, role] of [
    ['01011111111', 'user'],
    ['01022222222', 'owner'],
    ['01033333333', 'admin'],
  ]) {
    const result = auth.login({ phone, password: '123456', role });
    assert.equal(result.user.role, role);
    assert.ok(result.token);
    assert.equal('password' in result.user, false);
    assert.equal('passwordHash' in result.user, false);
    assert.equal('salt' in result.user, false);
    assert.equal('googleId' in result.user, false);
    assert.equal('facebookId' in result.user, false);
  }
  assert.ok(auth.listUsers().every((u) => !u.passwordHash && !u.salt));
});

test('auth validation rejects malformed identifiers, roles and weak registration passwords', () => {
  assert.throws(
    () => auth.login({ phone: '123', password: '123456', role: 'user' }),
    /رقم موبايل أو إيميل صحيح/,
  );
  assert.throws(
    () => auth.login({ phone: '01011111111', password: '123456', role: 'root' }),
    /نوع الحساب غير صحيح/,
  );
  assert.throws(
    () => auth.register({ name: 'عميل', phone: '01088888888', password: '123456' }),
    /8 حروف/,
  );
  assert.throws(
    () => auth.register({ name: 'عميل', phone: '01388888888', password: 'Ashmoun123' }),
    /رقم موبايل مصري صحيح/,
  );
  assert.throws(
    () => auth.register({
      name: 'عميل', phone: '01088888888', email: 'bad-email', password: 'Ashmoun123',
    }),
    /إيميل صحيح/,
  );
});

test('registration normalizes Egyptian phone and enforces unique account', () => {
  const created = auth.register({
    name: '  عميل   آمن  ',
    phone: '+20 108 777 7777',
    password: 'Ashmoun123',
  });
  assert.equal(created.user.name, 'عميل آمن');
  assert.equal(created.user.phone, '01087777777');
  assert.throws(
    () => auth.register({ name: 'تكرار', phone: '01087777777', password: 'Ashmoun123' }),
    (err) => err.status === 409 && /مسجل/.test(err.message),
  );
});

test('token has bounded expiry and tampered or expired tokens are rejected', () => {
  const { token } = auth.login({ phone: '01033333333', password: '123456', role: 'admin' });
  const [headerPart, payloadPart, signature] = token.split('.');
  const header = decode(headerPart);
  const payload = decode(payloadPart);
  assert.equal(header.alg, 'HS256');
  assert.equal(payload.iss, 'ashmoun-app');
  assert.equal(payload.aud, 'ashmoun-mobile');
  assert.ok(payload.exp > payload.iat);
  assert.ok(payload.exp - payload.iat <= 30 * 24 * 3600);
  assert.equal(auth.verifyToken(token).role, 'admin');

  const tamperedPayload = Buffer.from(JSON.stringify({ ...payload, role: 'user' }))
    .toString('base64url');
  assert.equal(auth.verifyToken(`${headerPart}.${tamperedPayload}.${signature}`), null);

  const secret = process.env.JWT_SECRET?.length >= 32
    ? process.env.JWT_SECRET
    : 'ashmoun-dev-secret-change-in-production';
  const expiredPayload = Buffer.from(JSON.stringify({
    ...payload,
    iat: payload.iat - 8 * 24 * 3600,
    exp: payload.iat - 24 * 3600,
  })).toString('base64url');
  const expiredSig = crypto.createHmac('sha256', secret)
    .update(`${headerPart}.${expiredPayload}`).digest('base64url');
  assert.equal(auth.verifyToken(`${headerPart}.${expiredPayload}.${expiredSig}`), null);
});

test('auth rate limiter returns 429 after the configured attempts', () => {
  const limiter = createRateLimiter({ windowMs: 60_000, max: 2 });
  const headers = {};
  let status = 200;
  let body = null;
  let nextCalls = 0;
  const req = { ip: '127.0.0.1', body: { phone: '01011111111' } };
  const res = {
    set(name, value) { headers[name] = value; },
    status(code) { status = code; return this; },
    json(value) { body = value; return this; },
  };

  limiter(req, res, () => { nextCalls += 1; });
  limiter(req, res, () => { nextCalls += 1; });
  limiter(req, res, () => { nextCalls += 1; });

  assert.equal(nextCalls, 2);
  assert.equal(status, 429);
  assert.match(body.error, /محاولات كتير/);
  assert.ok(Number(headers['Retry-After']) > 0);
  assert.equal(headers['RateLimit-Limit'], '2');
  assert.equal(headers['RateLimit-Remaining'], '0');
});
