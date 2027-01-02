const test = require('node:test');
const assert = require('node:assert');
const app = require('../src/app');
const auth = require('../src/auth');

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

test('admin creates real shop owner product; notifications flow owner and customer', async () => {
  await withServer(async (base) => {
    const admin = await call(base, '/auth/login', {
      method: 'POST',
      body: { phone: '01033333333', password: '123456', role: 'admin' },
    });
    assert.equal(admin.status, 200);

    const suffix = String(Date.now()).slice(-8);
    const ownerPhone = `010${suffix}`;
    const customerPhone = `011${suffix}`;
    const created = await call(base, '/admin/shops', {
      method: 'POST',
      token: admin.body.token,
      body: {
        categoryId: 1,
        name: `ماركت اختبار ${suffix}`,
        phone: `012${suffix}`,
        area: 'وسط أشمون',
        description: 'محل حقيقي من لوحة الإدارة',
        etaMinutes: 25,
        deliveryFee: 12,
        openingTime: '00:00', closingTime: '00:00',
        owner: {
          name: 'صاحب محل اختبار',
          phone: ownerPhone,
          password: 'Owner1234',
        },
      },
    });
    assert.equal(created.status, 200, JSON.stringify(created.body));
    assert.equal(created.body.shop.delivery, true);
    assert.equal(created.body.owner.role, 'owner');
    assert.equal(created.body.owner.shopId, created.body.shop.id);
    assert.equal('passwordHash' in created.body.owner, false);

    const product = await call(base, '/admin/products', {
      method: 'POST',
      token: admin.body.token,
      body: { shopId: created.body.shop.id, name: 'منتج اختبار', price: 55 },
    });
    assert.equal(product.status, 200);
    assert.equal(product.body.shopId, created.body.shop.id);

    const customer = await call(base, '/auth/register', {
      method: 'POST',
      body: { name: 'عميل إشعارات', phone: customerPhone, password: 'Customer1234' },
    });
    assert.equal(customer.status, 200);

    const forbidden = await call(base, '/admin/shops', {
      method: 'POST',
      token: customer.body.token,
      body: { categoryId: 1, name: 'محل ممنوع', phone: '01099999999' },
    });
    assert.equal(forbidden.status, 403);

    const order = await call(base, '/orders', {
      method: 'POST',
      token: customer.body.token,
      body: {
        shopId: created.body.shop.id,
        customerName: 'عميل إشعارات',
        customerPhone,
        address: 'شارع الجمهورية، أشمون', customerLat: 30.302, customerLng: 30.985,
        items: [{ productId: product.body.id, quantity: 2 }],
      },
    });
    assert.equal(order.status, 200, JSON.stringify(order.body));
    assert.equal(order.body.customerUserId, customer.body.user.id);

    const owner = await call(base, '/auth/login', {
      method: 'POST',
      body: { phone: ownerPhone, password: 'Owner1234', role: 'owner' },
    });
    assert.equal(owner.status, 200);
    const ownerNotifications = await call(base, '/notifications', { token: owner.body.token });
    assert.equal(ownerNotifications.status, 200);
    assert.ok(ownerNotifications.body.unread >= 1);
    assert.ok(ownerNotifications.body.items.some(
      (n) => n.type === 'new_order' && n.orderId === order.body.id,
    ));

    const driverCreated = await call(base, '/admin/delivery', {
      method: 'POST', token: admin.body.token,
      body: { name: 'دليفري إشعارات', phone: `015${suffix}`, password: 'Driver1234' },
    });
    assert.equal(driverCreated.status, 200, JSON.stringify(driverCreated.body));
    const driver = await call(base, '/auth/login', {
      method: 'POST',
      body: { phone: `015${suffix}`, password: 'Driver1234', role: 'delivery' },
    });
    assert.equal(driver.status, 200);
    const accepted = await call(base, `/delivery/orders/${order.body.id}/accept`, {
      method: 'POST', token: driver.body.token, body: {},
    });
    assert.equal(accepted.status, 200, JSON.stringify(accepted.body));
    assert.equal(accepted.body.status, 'accepted');

    const customerNotifications = await call(base, '/notifications', {
      token: customer.body.token,
    });
    const statusNotification = customerNotifications.body.items.find(
      (n) => n.type === 'order_status' && n.orderId === order.body.id,
    );
    assert.ok(statusNotification);
    assert.equal(statusNotification.status, 'accepted');

    const read = await call(base, `/notifications/${statusNotification.id}/read`, {
      method: 'PATCH',
      token: customer.body.token,
      body: {},
    });
    assert.equal(read.status, 200);
    assert.ok(read.body.readAt);

    const isolated = await call(base, `/notifications/${statusNotification.id}/read`, {
      method: 'PATCH',
      token: owner.body.token,
      body: {},
    });
    assert.equal(isolated.status, 404);
  });
});

test('seed accounts are disabled in production unless env passwords are strong', () => {
  try {
    auth.applySeedAccountConfig({ NODE_ENV: 'production' });
    assert.throws(
      () => auth.login({ phone: '01033333333', password: '123456', role: 'admin' }),
      /غلط/,
    );

    auth.applySeedAccountConfig({
      NODE_ENV: 'production',
      SEED_ADMIN_PASSWORD: 'StrongAdmin1234',
    });
    const admin = auth.login({
      phone: '01033333333',
      password: 'StrongAdmin1234',
      role: 'admin',
    });
    assert.equal(admin.user.role, 'admin');
    assert.throws(
      () => auth.login({ phone: '01022222222', password: '123456', role: 'owner' }),
      /غلط/,
    );
  } finally {
    auth.applySeedAccountConfig({ NODE_ENV: 'test' });
  }
  assert.ok(auth.login({ phone: '01033333333', password: '123456', role: 'admin' }).token);
});

test('auth providers exposes Google only and removed social endpoint is unavailable', async () => {
  await withServer(async (base) => {
    const providers = await call(base, '/auth/providers');
    assert.equal(providers.status, 200);
    assert.deepEqual(Object.keys(providers.body), ['google']);
    const removed = await fetch(`${base}/auth/facebook`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ accessToken: 'unused' }),
    });
    assert.equal(removed.status, 404);
  });
});
