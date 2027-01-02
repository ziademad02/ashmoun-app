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
    headers: {
      'Content-Type': 'application/json',
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
    },
    ...(body ? { body: JSON.stringify(body) } : {}),
  });
  return { status: res.status, body: await res.json() };
};
const login = (base, phone, role) => call(base, '/auth/login', {
  method: 'POST', body: { phone, password: '123456', role },
});

test('owner and admin can edit/delete products; other roles/shops cannot', async () => {
  await withServer(async (base) => {
    const owner = await login(base, '01022222222', 'owner');
    const admin = await login(base, '01033333333', 'admin');
    const customer = await login(base, '01011111111', 'user');
    assert.equal(owner.status, 200);
    assert.equal(admin.status, 200);
    assert.equal(customer.status, 200);
    const shopId = owner.body.user.shopId;

    const added = await call(base, `/shops/${shopId}/products`, {
      method: 'POST', token: owner.body.token,
      body: { name: 'منتج إدارة مؤقت', price: 10 },
    });
    assert.equal(added.status, 200, JSON.stringify(added.body));

    const wrongShop = await call(
      base, `/shops/${shopId + 1}/products/${added.body.id}`,
      { method: 'PATCH', token: owner.body.token, body: { price: 11 } });
    assert.equal(wrongShop.status, 403);

    const customerEdit = await call(
      base, `/shops/${shopId}/products/${added.body.id}`,
      { method: 'PATCH', token: customer.body.token, body: { price: 11 } });
    assert.equal(customerEdit.status, 403);

    const edited = await call(
      base, `/shops/${shopId}/products/${added.body.id}`,
      {
        method: 'PATCH', token: owner.body.token,
        body: { name: 'منتج إدارة معدل', price: 12.5 },
      });
    assert.equal(edited.status, 200, JSON.stringify(edited.body));
    assert.equal(edited.body.name, 'منتج إدارة معدل');
    assert.equal(edited.body.price, 12.5);

    let products = await call(base, `/shops/${shopId}/products`);
    assert.ok(products.body.some(
      (p) => p.id === added.body.id && p.name === 'منتج إدارة معدل'));

    const adminEdited = await call(
      base, `/shops/${shopId}/products/${added.body.id}`,
      { method: 'PATCH', token: admin.body.token, body: { price: 13 } });
    assert.equal(adminEdited.status, 200);
    assert.equal(adminEdited.body.price, 13);

    const overview = await call(base, '/admin/overview', {
      token: admin.body.token,
    });
    assert.ok(overview.body.products.some(
      (p) => p.id === added.body.id && p.shopId === shopId));

    const customerDelete = await call(
      base, `/shops/${shopId}/products/${added.body.id}`,
      { method: 'DELETE', token: customer.body.token });
    assert.equal(customerDelete.status, 403);

    const deleted = await call(
      base, `/shops/${shopId}/products/${added.body.id}`,
      { method: 'DELETE', token: admin.body.token });
    assert.equal(deleted.status, 200, JSON.stringify(deleted.body));
    assert.equal(deleted.body.deleted, true);

    products = await call(base, `/shops/${shopId}/products`);
    assert.equal(products.body.some((p) => p.id === added.body.id), false);

    const missing = await call(
      base, `/shops/${shopId}/products/${added.body.id}`,
      { method: 'DELETE', token: owner.body.token });
    assert.equal(missing.status, 404);
  });
});
