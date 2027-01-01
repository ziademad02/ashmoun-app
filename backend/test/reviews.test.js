const test = require('node:test');
const assert = require('node:assert');
const app = require('../src/app');

async function withServer(fn) {
  const server = app.listen(0);
  await new Promise((r) => server.once('listening', r));
  const base = `http://127.0.0.1:${server.address().port}/api`;
  try { await fn(base); } finally { server.close(); }
}

const json = async (res) => ({ status: res.status, body: await res.json() });
const post = (base, path, body, token) => fetch(`${base}${path}`, {
  method: 'POST',
  headers: {
    'Content-Type': 'application/json',
    ...(token ? { Authorization: `Bearer ${token}` } : {}),
  },
  body: JSON.stringify(body),
});
const login = async (base, phone, role) => {
  const result = await json(await post(base, '/auth/login', {
    phone, password: '123456', role,
  }));
  assert.equal(result.status, 200);
  return result.body;
};

test('customer review requires auth, validates input, and appears first', async () => {
  await withServer(async (base) => {
    const unauthenticated = await json(await post(base, '/shops/1/reviews', {
      stars: 5, comment: 'من غير دخول',
    }));
    assert.equal(unauthenticated.status, 401);

    const owner = await login(base, '01022222222', 'owner');
    const ownerReview = await json(await post(base, '/shops/1/reviews', {
      stars: 5, comment: 'صاحب المحل',
    }, owner.token));
    assert.equal(ownerReview.status, 403);

    const customer = await login(base, '01011111111', 'user');
    for (const body of [
      { stars: 0, comment: 'صفر' },
      { stars: 6, comment: 'ستة' },
      { stars: 4.5, comment: 'كسري' },
      { stars: '5', comment: 'نص' },
      { stars: 5, comment: 123 },
      { stars: 5, comment: 'أ'.repeat(501) },
    ]) {
      const invalid = await json(await post(base, '/shops/1/reviews', body, customer.token));
      assert.equal(invalid.status, 400, JSON.stringify(body));
    }

    const missingShop = await json(await post(base, '/shops/999999/reviews', {
      stars: 5, comment: 'محل مش موجود',
    }, customer.token));
    assert.equal(missingShop.status, 404);

    const comment = `تقييم اختبار ${Date.now()}`;
    const created = await json(await post(base, '/shops/1/reviews', {
      stars: 5,
      comment: `  ${comment}  `,
      customerName: 'اسم مزيف',
    }, customer.token));
    assert.equal(created.status, 200);
    assert.equal(created.body.shopId, 1);
    assert.equal(created.body.userId, customer.user.id);
    assert.equal(created.body.customerName, customer.user.name);
    assert.equal(created.body.stars, 5);
    assert.equal(created.body.comment, comment);
    assert.ok(created.body.createdAt);

    const listed = await json(await fetch(`${base}/shops/1/reviews`));
    assert.equal(listed.status, 200);
    assert.equal(listed.body[0].id, created.body.id);
    assert.equal(listed.body[0].comment, comment);
  });
});
