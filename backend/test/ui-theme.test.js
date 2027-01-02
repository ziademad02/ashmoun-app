const test = require('node:test');
const assert = require('node:assert');
const uiTheme = require('../src/uiTheme');
const app = require('../src/app');

const at = (d) => new Date(`${d}T12:00:00Z`);

test('ui-theme: default is simple normal even in christmas season', () => {
  uiTheme._resetForTests();
  const r = uiTheme.resolve(at('2027-01-02'));
  assert.equal(r.mode, 'normal');
  assert.equal(r.theme, 'normal');
  assert.equal(r.source, 'default');
  assert.deepEqual(r.decorations, []);
  assert.equal(r.colors.primary, '#0B6B45');
});

test('ui-theme: auto dates christmas, ramadan, eid, normal', () => {
  assert.equal(uiTheme.autoThemeFor(at('2026-12-19')), 'normal');
  assert.equal(uiTheme.autoThemeFor(at('2026-12-20')), 'christmas');
  assert.equal(uiTheme.autoThemeFor(at('2026-12-25')), 'christmas');
  assert.equal(uiTheme.autoThemeFor(at('2027-01-07')), 'christmas');
  assert.equal(uiTheme.autoThemeFor(at('2027-01-08')), 'normal');
  // 1 رمضان 1447 حسابيًا = 18 فبراير 2026، وآخر أسبوع شعبان قبله.
  assert.deepEqual(uiTheme.hijriFromGregorian({ year: 2026, month: 2, day: 18 }),
    { year: 1447, month: 9, day: 1 });
  assert.equal(uiTheme.autoThemeFor(at('2026-02-12')), 'ramadan');
  assert.equal(uiTheme.autoThemeFor(at('2026-02-18')), 'ramadan');
  assert.equal(uiTheme.autoThemeFor(at('2026-03-19')), 'ramadan');
  assert.equal(uiTheme.autoThemeFor(at('2026-03-20')), 'eid'); // 1 شوال 1447 حسابيًا
  assert.equal(uiTheme.autoThemeFor(at('2026-03-22')), 'eid');
  assert.equal(uiTheme.autoThemeFor(at('2026-03-23')), 'normal');
  assert.equal(uiTheme.autoThemeFor(at('2026-05-27')), 'eid'); // عيد الأضحى حسابيًا
  assert.equal(uiTheme.autoThemeFor(at('2027-06-01')), 'normal');
});

test('ui-theme: admin modes and invalid mode', () => {
  uiTheme._resetForTests();
  assert.equal(uiTheme.setMode('christmas').theme, 'christmas');
  assert.ok(uiTheme.resolve().decorations.includes('snow'));
  assert.equal(uiTheme.setMode('ramadan').banner.title.includes('رمضان'), true);
  assert.equal(uiTheme.setMode('auto').mode, 'auto');
  const eid = uiTheme.setMode('eid');
  assert.equal(eid.theme, 'eid');
  assert.ok(eid.banner.title.includes('عيد'));
  assert.ok(eid.animation.heroUrl.startsWith('https://assets-v2.lottiefiles.com/'));
  assert.equal(eid.pattern, 'confetti');
  assert.throws(() => uiTheme.setMode('bogus'), /شكل التطبيق/);
  uiTheme.restore('bogus');
  assert.equal(uiTheme.mode, 'eid');
  uiTheme._resetForTests();
});

async function withServer(fn) {
  const server = app.listen(0);
  await new Promise((r) => server.once('listening', r));
  const base = `http://127.0.0.1:${server.address().port}/api`;
  try { await fn(base); } finally { server.close(); }
}
const call = async (base, path, { method = 'GET', token, body } = {}) => {
  const res = await fetch(`${base}${path}`, {
    method,
    headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    ...(body ? { body: JSON.stringify(body) } : {}),
  });
  return { status: res.status, body: await res.json() };
};

test('ui-theme api: public read, admin switch, customer forbidden', async () => {
  uiTheme._resetForTests();
  await withServer(async (base) => {
    const pub = await call(base, '/ui-theme');
    assert.equal(pub.status, 200);
    assert.equal(pub.body.theme, 'normal');
    assert.ok(pub.body.banner.title);
    assert.ok(pub.body.colors.background);

    const anon = await call(base, '/admin/ui-theme', { method: 'PUT', body: { mode: 'ramadan' } });
    assert.equal(anon.status, 401);

    const admin = await call(base, '/auth/login', {
      method: 'POST',
      body: { phone: '01033333333', password: '123456', role: 'admin' },
    });
    assert.equal(admin.status, 200);
    const set = await call(base, '/admin/ui-theme', {
      method: 'PUT', token: admin.body.token, body: { mode: 'ramadan' },
    });
    assert.equal(set.status, 200, JSON.stringify(set.body));
    assert.equal(set.body.theme, 'ramadan');
    assert.ok(set.body.decorations.includes('crescent'));
    assert.ok(set.body.animation.heroUrl.includes('lottiefiles.com'));

    const after = await call(base, '/ui-theme');
    assert.equal(after.body.theme, 'ramadan');
    assert.equal(after.body.source, 'admin');

    const customer = await call(base, '/auth/login', {
      method: 'POST',
      body: { phone: '01011111111', password: '123456', role: 'user' },
    });
    assert.equal(customer.status, 200);
    const forbidden = await call(base, '/admin/ui-theme', {
      method: 'PUT', token: customer.body.token, body: { mode: 'normal' },
    });
    assert.equal(forbidden.status, 403);

    const bad = await call(base, '/admin/ui-theme', {
      method: 'PUT', token: admin.body.token, body: { mode: 'bogus' },
    });
    assert.equal(bad.status, 400);

    const back = await call(base, '/admin/ui-theme', {
      method: 'PUT', token: admin.body.token, body: { mode: 'normal' },
    });
    assert.equal(back.body.theme, 'normal');
  });
  uiTheme._resetForTests();
});
