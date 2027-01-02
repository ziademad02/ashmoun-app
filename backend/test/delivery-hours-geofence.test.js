const test = require('node:test');
const assert = require('node:assert');
const app = require('../src/app');
const store = require('../src/store');
const auth = require('../src/auth');
const db = require('../src/db');
const geofence = require('../src/geofence');

const suffix = String(Date.now()).slice(-7);
let phoneSeq = 0;
const nextPhone = () => `010${String(phoneSeq++).padStart(3, '0')}${suffix.slice(-5)}`;
const inside = { customerLat: 30.302, customerLng: 30.985 , address: 'شارع الجمهورية، أشمون' };

function makeShop(hours = {}) {
  const shop = store.createShop({
    categoryId: 1,
    name: `ماركت دليفري ${suffix}-${Math.random()}`,
    phone: nextPhone(),
    area: 'وسط أشمون',
    etaMinutes: 30,
    deliveryFee: 18,
    openingTime: '00:00',
    closingTime: '00:00',
    ...hours,
  });
  const product = store.addProduct(shop.id, { name: 'منتج اختبار', price: 100 });
  return { shop: store.shops.find((s) => s.id === shop.id), product };
}
function makeDriver() {
  const phone = nextPhone();
  const created = auth.createDelivery({
    name: 'دليفري اختبار', phone, password: 'Driver1234',
  });
  const login = auth.login({ phone, password: 'Driver1234', role: 'delivery' });
  return { ...created, phone, token: login.token, user: login.user };
}
function makeCustomer() {
  const phone = nextPhone();
  return auth.register({ name: 'عميل اختبار', phone, password: 'Customer1234' });
}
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

test('geofence: inside, edge, outside, missing and invalid GPS', () => {
  assert.equal(geofence.isInsideAshmoun(30.29858, 30.97692), true);
  assert.equal(geofence.isInsideAshmoun(30.3075, 30.9905), true);
  // منتصف ضلع من المضلع: على الحد = داخل.
  assert.equal(geofence.isInsideAshmoun(30.319, 30.98), true);
  assert.equal(geofence.isInsideAshmoun(30.0444, 31.2357), false); // القاهرة
  assert.equal(geofence.isInsideAshmoun(30.35, 30.98), false);
  assert.equal(geofence.isInsideAshmoun(null, null), false);
  assert.equal(geofence.isInsideAshmoun(0, 0), false);
  assert.equal(geofence.isInsideAshmoun('x', 30.98), false);
  assert.throws(() => geofence.assertInsideAshmoun(null, 30.98),
    (e) => e.code === 'LOCATION_REQUIRED' && /حدد موقع/.test(e.message));
  assert.throws(() => geofence.assertInsideAshmoun(30.0444, 31.2357),
    (e) => e.code === 'OUTSIDE_ASHMOUN' && e.status === 422 && /برّه أشمون/.test(e.message));
});

test('shop hours: normal, overnight, boundaries, manual close and 24h', () => {
  const at = (utcHour, minute = 0) => new Date(Date.UTC(2027, 0, 2, utcHour, minute));
  // مصر UTC+2 في يناير: 07:00Z = 09:00 القاهرة.
  const normal = { openingTime: '09:00', closingTime: '23:00', manualOpen: true };
  assert.equal(store.isShopOpenAt(normal, at(6, 59)), false);
  assert.equal(store.isShopOpenAt(normal, at(7, 0)), true, 'لحظة الفتح مفتوح');
  assert.equal(store.isShopOpenAt(normal, at(20, 59)), true);
  assert.equal(store.isShopOpenAt(normal, at(21, 0)), false, 'لحظة الإغلاق مقفول');
  const overnight = { openingTime: '18:00', closingTime: '02:00', manualOpen: true };
  assert.equal(store.isShopOpenAt(overnight, at(15, 59)), false); // 17:59 Cairo
  assert.equal(store.isShopOpenAt(overnight, at(16, 0)), true); // 18:00
  assert.equal(store.isShopOpenAt(overnight, at(23, 30)), true); // 01:30
  assert.equal(store.isShopOpenAt(overnight, at(0, 0)), false); // 02:00
  assert.equal(store.isShopOpenAt({ ...normal, manualOpen: false }, at(10)), false);
  assert.equal(store.isShopOpenAt(
    { openingTime: '00:00', closingTime: '00:00', manualOpen: true }, at(1)), true);
  assert.throws(() => store.updateShopHours(1, { openingTime: '25:00' }), /الوقت/);
  assert.throws(() => store.updateShopHours(1, { manualOpen: 'yes' }), /مفتوح/);
});

test('closed shop and outside/missing location cannot create order', () => {
  const { shop, product } = makeShop({ openingTime: '09:00', closingTime: '10:00' });
  const base = {
    shopId: shop.id, customerName: 'عميل', customerPhone: '01011111111', address: 'شارع الجمهورية، أشمون',
    items: [{ productId: product.id, quantity: 1 }],
  };
  // 12:00 القاهرة = 10:00Z، بعد الإغلاق.
  assert.throws(() => store.createOrder({ ...base, ...inside }, 10,
    new Date(Date.UTC(2027, 0, 2, 10, 0))), (e) => e.code === 'SHOP_CLOSED');
  const openShop = makeShop();
  const openBase = { ...base, shopId: openShop.shop.id,
    items: [{ productId: openShop.product.id, quantity: 1 }] };
  assert.throws(() => store.createOrder(openBase),
    (e) => e.code === 'LOCATION_REQUIRED');
  assert.throws(() => store.createOrder(
    { ...openBase, customerLat: 30.0444, customerLng: 31.2357 }),
  (e) => e.code === 'OUTSIDE_ASHMOUN');
  const ok = store.createOrder({ ...openBase, customerLat: 30.319, customerLng: 30.98 });
  assert.equal(ok.status, 'pending', 'نقطة على الحد تقبل');
});

test('delivery race: 20 drivers accept same order, exactly one wins', async () => {
  const { shop, product } = makeShop();
  const customer = makeCustomer();
  const drivers = Array.from({ length: 20 }, () => makeDriver());
  await withServer(async (base) => {
    const created = await call(base, '/orders', {
      method: 'POST', token: customer.token,
      body: {
        shopId: shop.id, customerName: 'عميل', customerPhone: customer.user.phone,
        address: 'شارع الجمهورية، أشمون', ...inside,
        items: [{ productId: product.id, quantity: 2 }],
      },
    });
    assert.equal(created.status, 200, JSON.stringify(created.body));
    assert.equal(created.body.deliveryFee, 18);

    // قبل القبول مفيش رقم/عنوان عميل في قائمة المتاح.
    const dashboard = await call(base, '/delivery/orders', { token: drivers[0].token });
    const available = dashboard.body.available.find((o) => o.id === created.body.id);
    assert.ok(available);
    assert.equal(available.customerPhone, '');
    assert.equal(available.address, '');
    assert.equal(available.customerLat, null);
    assert.equal(available.grandTotal, 218);

    const results = await Promise.all(drivers.map((d) => call(
      base, `/delivery/orders/${created.body.id}/accept`,
      { method: 'POST', token: d.token, body: {} })));
    assert.equal(results.filter((r) => r.status === 200).length, 1);
    assert.equal(results.filter((r) => r.status === 409).length, 19);
    assert.ok(results.filter((r) => r.status === 409)
      .every((r) => /اتاخد/.test(r.body.error)));
    const winnerIndex = results.findIndex((r) => r.status === 200);
    const winner = drivers[winnerIndex];
    const order = store.orders.find((o) => o.id === created.body.id);
    assert.equal(order.deliveryUserId, winner.id);
    assert.equal(order.status, 'accepted');

    // تكرار قبول الفائز آمن، وقبول الخاسر بعدها مرفوض.
    const again = await call(base, `/delivery/orders/${order.id}/accept`,
      { method: 'POST', token: winner.token, body: {} });
    assert.equal(again.status, 200);
    const loser = drivers.find((d) => d.id !== winner.id);
    assert.equal((await call(base, `/delivery/orders/${order.id}/accept`,
      { method: 'POST', token: loser.token, body: {} })).status, 409);
    // الخاسر ما يقدرش يحرك الطلب ولا يشوف تفاصيل العميل.
    assert.equal((await call(base, `/delivery/orders/${order.id}/arrived`,
      { method: 'POST', token: loser.token, body: {} })).status, 403);
    assert.equal((await call(base, `/orders/${order.id}`,
      { token: loser.token })).status, 403);

    // العميل شايف الدليفري في التتبع.
    const tracking = await call(base, `/orders/${order.id}`, { token: customer.token });
    assert.equal(tracking.body.deliveryUserId, winner.id);
    assert.equal(tracking.body.deliveryPhone, winner.phone);

    // مفيش قفز من accepted إلى delivered.
    assert.equal((await call(base, `/delivery/orders/${order.id}/delivered`,
      { method: 'POST', token: winner.token, body: {} })).status, 409);

    assert.equal((await call(base, `/delivery/orders/${order.id}/arrived`,
      { method: 'POST', token: winner.token, body: {} })).body.status, 'preparing');
    // تكرار arrived آمن.
    assert.equal((await call(base, `/delivery/orders/${order.id}/arrived`,
      { method: 'POST', token: winner.token, body: {} })).status, 200);
    assert.equal((await call(base, `/delivery/orders/${order.id}/pickup`,
      { method: 'POST', token: winner.token, body: {} })).body.status, 'out_for_delivery');
    // بعد الاستلام مفيش تحرير.
    assert.equal((await call(base, `/delivery/orders/${order.id}/release`,
      { method: 'POST', token: winner.token, body: {} })).status, 409);

    // موقع الدليفري: الفائز بس يبعت، العميل يقرأ.
    assert.equal((await call(base, `/orders/${order.id}/location`, {
      method: 'POST', token: loser.token, body: { lat: 30.302, lng: 30.985 },
    })).status, 403);
    assert.equal((await call(base, `/orders/${order.id}/location`, {
      method: 'POST', token: winner.token, body: { lat: 30.302, lng: 30.985 },
    })).status, 200);
    assert.equal((await call(base, `/orders/${order.id}/location`,
      { token: customer.token })).body.lat, 30.302);

    const deliveredResults = await Promise.all([0, 1].map(() => call(
      base, `/delivery/orders/${order.id}/delivered`,
      { method: 'POST', token: winner.token, body: {} })));
    assert.ok(deliveredResults.every((r) => r.status === 200));
    const dash = await call(base, '/delivery/orders', { token: winner.token });
    assert.equal(dash.body.earnings.today, 18);
    assert.equal(dash.body.earnings.todayCount, 1);
    assert.equal(dash.body.history[0].id, order.id);
  });
});

test('release returns order to pool; unavailable driver cannot claim', async () => {
  const { shop, product } = makeShop();
  const customer = makeCustomer();
  const first = makeDriver();
  const second = makeDriver();
  await withServer(async (base) => {
    const created = await call(base, '/orders', {
      method: 'POST', token: customer.token,
      body: { shopId: shop.id, customerName: 'عميل', customerPhone: customer.user.phone,
        ...inside, items: [{ productId: product.id, quantity: 1 }] },
    });
    assert.equal((await call(base, `/delivery/orders/${created.body.id}/accept`,
      { method: 'POST', token: first.token, body: {} })).status, 200);
    assert.equal((await call(base, `/delivery/orders/${created.body.id}/release`,
      { method: 'POST', token: first.token, body: {} })).body.status, 'pending');

    assert.equal((await call(base, '/delivery/availability', {
      method: 'POST', token: second.token, body: { isAvailable: false },
    })).status, 200);
    const dash = await call(base, '/delivery/orders', { token: second.token });
    assert.deepEqual(dash.body.available, []);
    assert.equal((await call(base, `/delivery/orders/${created.body.id}/accept`,
      { method: 'POST', token: second.token, body: {} })).status, 409);
    await call(base, '/delivery/availability', {
      method: 'POST', token: second.token, body: { isAvailable: true },
    });
    assert.equal((await call(base, `/delivery/orders/${created.body.id}/accept`,
      { method: 'POST', token: second.token, body: {} })).status, 200);
  });
});

test('admin creates delivery; customer cannot; hours endpoint permissions', async () => {
  const admin = auth.login({ phone: '01033333333', password: '123456', role: 'admin' });
  const customer = makeCustomer();
  const { shop } = makeShop();
  const ownerPhone = nextPhone();
  const owner = auth.createOwner({
    name: 'صاحب محل ساعات', phone: ownerPhone, password: 'Owner1234', shopId: shop.id,
  });
  const ownerLogin = auth.login({ phone: ownerPhone, password: 'Owner1234', role: 'owner' });
  await withServer(async (base) => {
    const phone = nextPhone();
    assert.equal((await call(base, '/admin/delivery', {
      method: 'POST', token: customer.token,
      body: { name: 'دليفري ممنوع', phone, password: 'Driver1234' },
    })).status, 403);
    const created = await call(base, '/admin/delivery', {
      method: 'POST', token: admin.token,
      body: { name: 'دليفري إدارة', phone, password: 'Driver1234' },
    });
    assert.equal(created.status, 200);
    assert.equal(created.body.role, 'delivery');
    assert.equal((await call(base, '/admin/delivery', {
      method: 'POST', token: admin.token,
      body: { name: 'تكرار', phone, password: 'Driver1234' },
    })).status, 409);
    assert.equal((await call(base, '/auth/login', {
      method: 'POST', body: { phone, password: 'Driver1234', role: 'user' },
    })).status, 403);

    const hours = await call(base, `/shops/${shop.id}/hours`, {
      method: 'PATCH', token: ownerLogin.token,
      body: { openingTime: '18:00', closingTime: '02:00', manualOpen: true },
    });
    assert.equal(hours.status, 200, JSON.stringify(hours.body));
    assert.equal(hours.body.hoursLabel, 'من 18:00 لحد 02:00');
    assert.equal((await call(base, `/shops/${shop.id + 9999}/hours`, {
      method: 'PATCH', token: ownerLogin.token, body: { manualOpen: false },
    })).status, 403);
    assert.equal((await call(base, `/shops/${shop.id}/hours`, {
      method: 'PATCH', token: customer.token, body: { manualOpen: false },
    })).status, 403);
    // رجع المحل 24 ساعة عشان ما يأثرش على اختبارات تانية في نفس الملف.
    await call(base, `/shops/${shop.id}/hours`, {
      method: 'PATCH', token: admin.token,
      body: { openingTime: '00:00', closingTime: '00:00', manualOpen: true },
    });
    assert.ok(owner.id);
  });
});

test('HTTP order rejects missing and outside GPS clearly', async () => {
  const { shop, product } = makeShop();
  const customer = makeCustomer();
  await withServer(async (base) => {
    const body = {
      shopId: shop.id, customerName: 'عميل', customerPhone: customer.user.phone,
      items: [{ productId: product.id, quantity: 1 }],
    };
    const missing = await call(base, '/orders',
      { method: 'POST', token: customer.token, body });
    assert.equal(missing.status, 400);
    assert.match(missing.body.error, /حدد موقع/);
    const outside = await call(base, '/orders', {
      method: 'POST', token: customer.token,
      body: { ...body, customerLat: 30.0444, customerLng: 31.2357 },
    });
    assert.equal(outside.status, 422);
    assert.match(outside.body.error, /برّه أشمون/);
  });
});

test('MySQL claim is conditional: concurrent claims have one winner', async () => {
  let row = { status: 'pending', delivery_user_id: null };
  const fakePool = {
    async query(sql, params) {
      const q = String(sql);
      if (/^SELECT/i.test(q.trim())) {
        if (/FROM orders WHERE id/.test(q)) return [[{ ...row }]];
        return [[]];
      }
      if (/UPDATE orders/.test(q) && /delivery_user_id IS NULL/.test(q)) {
        // محاكاة قفل MySQL: الفحص والتعيين خطوة واحدة.
        if (row.status === 'pending' && row.delivery_user_id == null) {
          row = { status: 'accepted', delivery_user_id: params[0] };
          return [{ affectedRows: 1 }];
        }
        return [{ affectedRows: 0 }];
      }
      return [{ affectedRows: 1, insertId: 1 }];
    },
  };
  db._resetForTests();
  try {
    await db.init({ pool: fakePool });
    const drivers = Array.from({ length: 20 }, (_, i) => ({
      id: 5000 + i, name: `دليفري ${i}`, phone: '01000000000', role: 'delivery',
    }));
    const results = await Promise.all(drivers.map((d) => db.claimOrderAtomic(123, d)));
    assert.equal(results.filter((r) => r === true).length, 1);
    assert.equal(results.filter((r) => r === false).length, 19);
    const winner = drivers[results.findIndex((r) => r === true)];
    assert.equal(await db.claimOrderAtomic(123, winner), 'already-mine');
  } finally {
    db._resetForTests();
  }
});

test('admin opens delivery screen read-only, customer cannot, admin cannot accept', async () => {
  const customer = makeCustomer();
  const adminLogin = auth.login({
    phone: '01033333333',
    password: '123456',
    role: 'admin',
  });
  await withServer(async (base) => {
    const dash = await call(base, '/delivery/orders', { token: adminLogin.token });
    assert.equal(dash.status, 200, JSON.stringify(dash.body));
    assert.equal(dash.body.readOnly, true);
    assert.ok(Array.isArray(dash.body.available));
    assert.ok(Array.isArray(dash.body.active));
    assert.ok(Array.isArray(dash.body.history));
    const forbidden = await call(base, '/delivery/orders', { token: customer.token });
    assert.equal(forbidden.status, 403);
    const accept = await call(base, '/delivery/orders/1/accept', {
      method: 'POST', token: adminLogin.token, body: {},
    });
    assert.equal(accept.status, 403);
  });
});
