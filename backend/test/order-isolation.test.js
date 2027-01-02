const test = require('node:test');
const assert = require('node:assert');
const app = require('../src/app');
const store = require('../src/store');
Object.assign(store.shops.find((x) => x.id === 1),
  { openingTime: '00:00', closingTime: '00:00', manualOpen: true });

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

test('orders are isolated per customer account', async () => {
  await withServer(async (base) => {
    const suffix = String(Date.now()).slice(-8);
    const register = (name, phone) => call(base, '/auth/register', {
      method: 'POST',
      body: { name, phone, password: 'Customer1234' },
    });
    const first = await register('عميل أول', `010${suffix}`);
    const second = await register('عميل تاني', `011${suffix}`);
    assert.equal(first.status, 200, JSON.stringify(first.body));
    assert.equal(second.status, 200, JSON.stringify(second.body));

    const unauthenticated = await call(base, '/orders', {
      method: 'POST',
      body: {
        shopId: 1, customerName: 'من غير حساب', customerPhone: '01099999999',
        address: 'شارع الجمهورية، أشمون', items: [{ productId: 2, quantity: 1 }],
      },
    });
    assert.equal(unauthenticated.status, 401);

    const created = await call(base, '/orders', {
      method: 'POST',
      token: first.body.token,
      body: {
        shopId: 1,
        // محاولة انتحال حساب تاني لازم تتجاهل ويتاخد الحساب من التوكن.
        customerUserId: second.body.user.id,
        customerName: 'عميل أول',
        customerPhone: `011${suffix}`, // رقم الحساب التاني عمدًا: لا يفتح له الطلب/الإشعار
        address: 'شارع الجمهورية، أشمون',
        locationName: 'محافظة المنوفية', customerLat: 30.302, customerLng: 30.985,
        items: [{ productId: 2, quantity: 1 }, { productId: 4, quantity: 1 }],
      },
    });
    assert.equal(created.status, 200, JSON.stringify(created.body));
    assert.equal(created.body.customerUserId, first.body.user.id);
    assert.equal(created.body.items.length, 2);

    const firstOrders = await call(base, '/orders', { token: first.body.token });
    assert.ok(firstOrders.body.some((o) => o.id === created.body.id));

    const secondOrders = await call(base, '/orders', { token: second.body.token });
    assert.equal(secondOrders.body.some((o) => o.id === created.body.id), false);

    const secondTracking = await call(base, `/orders/${created.body.id}`, {
      token: second.body.token,
    });
    assert.equal(secondTracking.status, 403);

    const secondLocation = await call(base, `/orders/${created.body.id}/location`, {
      token: second.body.token,
    });
    assert.equal(secondLocation.status, 403);

    const noTokenOrders = await call(base, '/orders');
    assert.equal(noTokenOrders.status, 401);

    const owner = await call(base, '/auth/login', {
      method: 'POST',
      body: { phone: '01022222222', password: '123456', role: 'owner' },
    });
    assert.equal(owner.status, 200);
    const rejected = await call(base, `/orders/${created.body.id}/status`, {
      method: 'PATCH',
      token: owner.body.token,
      body: { status: 'rejected', rejectReason: 'not_available' },
    });
    assert.equal(rejected.status, 200);
    assert.equal(rejected.body.status, 'rejected');

    const firstNotifications = await call(base, '/notifications', {
      token: first.body.token,
    });
    const rejectedNotification = firstNotifications.body.items.find(
      (n) => n.orderId === created.body.id && n.status === 'rejected',
    );
    assert.ok(rejectedNotification, 'صاحب الطلب يشوف إشعار الرفض');
    assert.equal(rejectedNotification.userId, first.body.user.id);
    assert.ok(firstNotifications.body.unread >= 1);

    const secondNotifications = await call(base, '/notifications', {
      token: second.body.token,
    });
    assert.equal(
      secondNotifications.body.items.some((n) => n.orderId === created.body.id),
      false,
      'حساب تاني لا يشوف إشعار الرفض حتى لو رقم موبايله مكتوب في الطلب',
    );
    assert.equal(secondNotifications.body.unread, 0);

    const secondMarkRead = await call(
      base, `/notifications/${rejectedNotification.id}/read`,
      { method: 'PATCH', token: second.body.token, body: {} },
    );
    assert.equal(secondMarkRead.status, 404);

    const secondReadAll = await call(base, '/notifications/read-all', {
      method: 'POST', token: second.body.token, body: {},
    });
    assert.equal(secondReadAll.status, 200);
    const firstAfter = await call(base, '/notifications', {
      token: first.body.token,
    });
    assert.ok(firstAfter.body.unread >= 1, 'تعليم الكل عند حساب تاني لا يمس إشعارات صاحب الطلب');
  });
});

test('first order for a new customer is saved and listed immediately', async () => {
  await withServer(async (base) => {
    const suffix = String(Date.now()).slice(-8);
    const customer = await call(base, '/auth/register', {
      method: 'POST',
      body: { name: 'عميل جديد', phone: `012${suffix}`, password: 'Customer1234' },
    });
    assert.equal(customer.status, 200, JSON.stringify(customer.body));

    const before = await call(base, '/orders', { token: customer.body.token });
    assert.equal(before.status, 200);
    assert.deepEqual(before.body, []);

    const created = await call(base, '/orders', {
      method: 'POST',
      token: customer.body.token,
      body: {
        shopId: 1,
        customerName: 'عميل جديد',
        customerPhone: `012${suffix}`,
        address: 'شارع الجلاء، أشمون',
        locationName: 'شارع الجلاء، أشمون',
        customerLat: 30.3075,
        customerLng: 30.9905,
        items: [{ productId: 2, quantity: 1 }],
      },
    });
    assert.equal(created.status, 200, JSON.stringify(created.body));
    assert.ok(created.body.id > 0);
    assert.equal(created.body.customerUserId, customer.body.user.id);

    const after = await call(base, '/orders', { token: customer.body.token });
    assert.equal(after.status, 200);
    assert.equal(after.body.length, 1);
    assert.equal(after.body[0].id, created.body.id);
    assert.equal(after.body[0].customerUserId, customer.body.user.id);
  });
});
