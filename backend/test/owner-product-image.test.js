const test = require('node:test');
const assert = require('node:assert');
const app = require('../src/app');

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

test('owner can add product with picked phone image as data URI', async () => {
  await withServer(async (base) => {
    const login = await call(base, '/auth/login', {
      method: 'POST',
      body: { phone: '01022222222', password: '123456', role: 'owner' },
    });
    assert.equal(login.status, 200, JSON.stringify(login.body));
    const shopId = login.body.user.shopId;
    const imageUrl = 'data:image/jpeg;base64,/9j/4AAQSkZJRg==';
    const added = await call(base, `/shops/${shopId}/products`, {
      method: 'POST', token: login.body.token,
      body: { name: 'منتج بصورة من الموبايل', price: 42, imageUrl },
    });
    assert.equal(added.status, 200, JSON.stringify(added.body));
    assert.equal(added.body.imageUrl, imageUrl);
    const products = await call(base, `/shops/${shopId}/products`);
    assert.ok(products.body.some((p) => p.id === added.body.id && p.imageUrl === imageUrl));

    const localPath = await call(base, `/shops/${shopId}/products`, {
      method: 'POST', token: login.body.token,
      body: { name: 'منتج مسار محلي', price: 1, imageUrl: '/data/user/0/cache/x.jpg' },
    });
    assert.equal(localPath.status, 400);
  });
});
