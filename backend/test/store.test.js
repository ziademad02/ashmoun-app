const test = require('node:test');
const assert = require('node:assert');
const store = require('../src/store');
const { commissionFor } = require('../src/commission');
const auth = require('../src/auth');

test('commission', () => assert.equal(commissionFor(200, 10), 20));

test('order flow + commission (text only, backward compatible)', () => {
  const o = store.createOrder(
    { shopId: 1, customerName: 'زياد', customerPhone: '0100', text: 'سكر وشاي' },
    10,
  );
  assert.equal(o.status, 'pending');
  assert.deepEqual(o.items, []);
  store.setOrderStatus(o.id, 'accepted', 200, 10);
  assert.equal(o.commission, 20);
  store.setOrderStatus(o.id, 'out_for_delivery');
  assert.equal(o.status, 'out_for_delivery');
});

test('tap-to-order: items total computed from product prices', () => {
  const o = store.createOrder(
    {
      shopId: 1,
      customerName: 'زياد',
      customerPhone: '0100',
      address: 'أشمون',
      items: [
        { productId: 1, quantity: 2 }, // سكر 35 ×2 = 70
        { productId: 4, quantity: 1 }, // شاي 65
      ],
      note: 'وعايز عيش بلدي لو موجود',
    },
    10,
  );
  assert.equal(o.total, 135);
  assert.equal(o.commission, 13.5);
  assert.equal(o.items.length, 2);
  assert.equal(o.items[0].lineTotal, 70);
  assert.ok(o.items[0].imageUrl.includes('http'));
  assert.match(o.text, /سكر 1 كيلو ×2/);
  assert.equal(o.note, 'وعايز عيش بلدي لو موجود');
});

test('duplicate items merge, bad quantities ignored', () => {
  const o = store.createOrder(
    {
      shopId: 1,
      customerName: 'أ',
      customerPhone: '0100',
      items: [
        { productId: 1, quantity: 1 },
        { productId: 1, quantity: 2 },
        { productId: 2, quantity: 0 },
      ],
    },
    10,
  );
  assert.equal(o.items.length, 1);
  assert.equal(o.items[0].quantity, 3);
  assert.equal(o.total, 105);
});

test('product from another shop is rejected', () => {
  assert.throws(() =>
    store.createOrder({
      shopId: 1,
      customerName: 'أ',
      customerPhone: '0100',
      items: [{ productId: 7, quantity: 1 }], // منتج الصيدلية
    }),
  );
});

test('empty order is rejected, note-only order works', () => {
  assert.throws(() =>
    store.createOrder({ shopId: 1, customerName: 'أ', customerPhone: '0100', items: [] }),
  );
  const o = store.createOrder({
    shopId: 1,
    customerName: 'أ',
    customerPhone: '0100',
    note: 'عايز عيش بلدي لو موجود',
  });
  assert.equal(o.total, null);
  assert.equal(o.note, 'عايز عيش بلدي لو موجود');
});

test('highest rated filter', () => {
  const list = store.listShops({ sort: 'rating' });
  assert.ok(list[0].rating >= list[1].rating);
});

test('reject bad status', () => assert.throws(() => store.setOrderStatus(1, 'nope')));

test('call flow: order carries shop name + phone for اتصل بالمحل', () => {
  const o = store.createOrder({
    shopId: 1,
    customerName: 'زياد',
    customerPhone: '0100',
    note: 'هكلمك أقولك عايز إيه',
  });
  assert.equal(o.shopName, 'سوبر ماركت النور');
  assert.equal(o.shopPhone, '01000000000');
  assert.equal(o.rejectReason, null);
});

test('accept needs a price, then commission is computed from it', () => {
  const o = store.createOrder(
    { shopId: 1, customerName: 'أ', customerPhone: '0100', note: 'طلب بالمكالمة' },
    10,
  );
  assert.throws(() => store.setOrderStatus(o.id, 'accepted', null, 10));
  assert.throws(() => store.setOrderStatus(o.id, 'accepted', 0, 10));
  store.setOrderStatus(o.id, 'accepted', 300, 10);
  assert.equal(o.total, 300);
  assert.equal(o.commission, 30);
});

test('not_available rejection closes order with zero commission', () => {
  const o = store.createOrder(
    {
      shopId: 1,
      customerName: 'أ',
      customerPhone: '0100',
      items: [{ productId: 1, quantity: 2 }],
    },
    10,
  );
  assert.ok(o.commission > 0);
  const before = store.adminSummary().commission;
  store.setOrderStatus(o.id, 'rejected', null, 10, 'not_available');
  assert.equal(o.status, 'rejected');
  assert.equal(o.rejectReason, 'not_available');
  assert.equal(o.commission, 0);
  assert.equal(store.adminSummary().commission, before - 7);
  // مقفول: ماينفعش يتقبل بعد الرفض
  assert.throws(() => store.setOrderStatus(o.id, 'accepted', 100, 10));
});

test('bad reject reason is rejected, plain reject defaults to other', () => {
  const o = store.createOrder({
    shopId: 2,
    customerName: 'أ',
    customerPhone: '0100',
    note: 'دواء',
  });
  assert.throws(() => store.setOrderStatus(o.id, 'rejected', null, 10, 'nope'));
  store.setOrderStatus(o.id, 'rejected');
  assert.equal(o.rejectReason, 'other');
  assert.equal(o.commission, 0);
});

test('categories: delivery only pharmacies/restaurants/supermarkets, rest listing', () => {
  const byName = Object.fromEntries(store.categories.map((c) => [c.name, c.delivery]));
  assert.equal(byName['سوبر ماركت'], true);
  assert.equal(byName['صيدلية'], true);
  assert.equal(byName['مطاعم'], true);
  for (const name of ['رياضة وجيم', 'حلاقة وتجميل', 'سباكة', 'كهرباء', 'تدريب وكورسات']) {
    assert.equal(byName[name], false, name);
  }
  // كل محل علامة التوصيل بتاعته ماشية مع قسمه
  for (const shop of store.shops) {
    const cat = store.categories.find((c) => c.id === shop.categoryId);
    assert.equal(shop.delivery, cat.delivery, shop.name);
  }
  assert.ok(store.listShops({ delivery: 'true' }).every((s) => s.delivery));
  assert.ok(store.listShops({ delivery: 'false' }).every((s) => !s.delivery));
});

test('listing shop: no order, no booking, no tracking', () => {
  // جيم / صالون / سباكة / كهرباء / تدريب: دليل فقط
  for (const shopId of [3, 6, 4, 7, 8]) {
    assert.throws(
      () => store.createOrder({ shopId, customerName: 'أ', customerPhone: '0100', note: 'عايز أحجز', address: 'أشمون' }),
      /دليل فقط/,
      `shop ${shopId}`,
    );
  }
  // حتى لو علامة محل دليل اتقلبت غلط، القسم يحكم
  const gym = store.shops.find((s) => s.id === 3);
  gym.delivery = true;
  assert.equal(store.shopDelivery(gym), false);
  assert.equal(store.listShops({ delivery: 'true' }).some((s) => s.id === 3), false);
  assert.throws(
    () => store.createOrder({ shopId: 3, customerName: 'أ', customerPhone: '0100', note: 'طلب' }),
    /دليل فقط/,
  );
  gym.delivery = false;
  assert.equal(store.adminSummary().listingShops, 5);
  assert.equal(store.adminSummary().deliveryShops, 5);
});

test('delivery order carries delivery flag and rejects non-delivery status', () => {
  const o = store.createOrder({
    shopId: 5, customerName: 'أ', customerPhone: '0100',
    address: 'أشمون',
    items: [{ productId: 9, quantity: 1 }],
  }, 10);
  assert.equal(o.delivery, true);
  assert.equal(o.type, 'order');
  assert.throws(() => store.setOrderStatus(o.id, 'completed'), /حالة غير صحيحة/);
  const loc = store.setOrderLocation(o.id, 30.3, 30.98);
  assert.equal(loc.lat, 30.3);
});

test('auth roles: seed user/owner/admin login, wrong password and role rejected', () => {
  const user = auth.login({ phone: '01011111111', password: '123456', role: 'user' });
  assert.equal(user.user.role, 'user'); assert.ok(user.token);
  const owner = auth.login({ identifier: 'owner@ashmoun.app', password: '123456' });
  assert.equal(owner.user.role, 'owner'); assert.equal(owner.user.shopId, 1);
  const admin = auth.login({ phone: '01033333333', password: '123456', role: 'admin' });
  assert.equal(admin.user.role, 'admin');
  assert.equal(auth.verifyToken(admin.token).role, 'admin');
  assert.throws(() => auth.login({ phone: '01011111111', password: 'wrong' }), /غلط/);
  assert.throws(() => auth.login({ phone: '01011111111', password: '123456', role: 'admin' }), /مش من النوع/);
  const fresh = auth.register({ name: 'عميل جديد', phone: '01099999999', password: 'Ashmoun123' });
  assert.equal(fresh.user.role, 'user');
  assert.throws(() => auth.register({ name: 'تكرار', phone: '01099999999', password: 'Ashmoun123' }), /مسجل/);
});

test('images: every category/shop/product has a real image URL', () => {
  for (const c of store.categories) assert.match(c.imageUrl, /^https:\/\/images\.unsplash\.com\//, c.name);
  for (const s of store.shops) assert.match(s.imageUrl, /^https:\/\/images\.unsplash\.com\//, s.name);
  for (const p of store.products) assert.match(p.imageUrl, /^https:\/\/images\.unsplash\.com\//, p.name);
});

test('owner shop has a seeded pending delivery order with map coords', () => {
  const mine = store.listOrders({ shopId: 1 });
  assert.ok(mine.length >= 1);
  const seed = mine.find((o) => o.id === 1);
  assert.ok(seed, 'seed order for owner shop 1');
  assert.equal(seed.status, 'pending');
  assert.equal(seed.delivery, true);
  assert.ok(seed.customerName && seed.customerPhone && seed.address);
  assert.ok(seed.items.length >= 1 && seed.total > 0);
  assert.ok(seed.shopLat && seed.shopLng && seed.customerLat && seed.customerLng);
  // فلتر المحل ما يجيبش طلبات محلات تانية
  assert.ok(mine.every((o) => o.shopId === 1));
  assert.equal(store.listOrders({ shopId: 2 }).some((o) => o.id === 1), false);
  // كل محل له إحداثيات للخريطة
  for (const s of store.shops) assert.ok(s.lat && s.lng, s.name);
});

test('new order carries shop/customer coords and full delivery flow to delivered', () => {
  const o = store.createOrder({
    shopId: 1, customerName: 'عميل', customerPhone: '01011111111',
    address: 'أشمون', customerLat: 30.31, customerLng: 30.99,
    items: [{ productId: 1, quantity: 1 }],
  }, 10);
  assert.equal(o.customerLat, 30.31);
  assert.ok(o.shopLat && o.shopLng);
  for (const status of ['accepted', 'preparing', 'out_for_delivery', 'delivered']) {
    store.setOrderStatus(o.id, status, status === 'accepted' ? o.total : null, 10);
    assert.equal(o.status, status);
  }
  assert.throws(() => store.setOrderStatus(o.id, 'pending'), /اتسلم/);
});

test('admin overview: summary, per shop/owner, orders, products, users, statuses', () => {
  const o = store.createOrder({
    shopId: 5, customerName: 'عميل إدارة', customerPhone: '01011111111',
    address: 'شارع السوق', locationName: 'شارع السوق، أشمون، المنوفية',
    customerLat: 30.302, customerLng: 30.985,
    items: [{ productId: 9, quantity: 2 }],
  }, 10);
  assert.equal(o.locationName, 'شارع السوق، أشمون، المنوفية');
  const ov = store.adminOverview(auth.users, 10);
  assert.ok(ov.summary.orders >= 2 && ov.summary.products >= 22);
  assert.ok(ov.summary.users >= 3 && ov.summary.owners >= 1);
  assert.ok(ov.summary.revenue >= o.total && ov.summary.commission >= o.commission);
  assert.equal(ov.summary.commissionPercent, 10);
  assert.ok(ov.statusCounts.pending >= 1);
  const shop5 = ov.perShop.find((s) => s.id === 5);
  assert.ok(shop5.orders >= 1 && shop5.sales >= o.total && shop5.products >= 1);
  assert.equal(shop5.categoryName, 'مطاعم');
  const owner = ov.perOwner.find((u) => u.shopId === 1);
  assert.ok(owner && owner.shopName && owner.orders >= 1);
  const enriched = ov.orders.find((x) => x.id === o.id);
  assert.equal(enriched.locationName, 'شارع السوق، أشمون، المنوفية');
  assert.equal(enriched.categoryName, 'مطاعم');
  assert.ok(ov.products.every((p) => p.shopName && p.categoryName));
  assert.ok(ov.users.every((u) => !u.passwordHash && !u.salt));
});

test('google login via Express: mock verifier creates customer and returns our JWT', async () => {
  const verify = async (idToken, clientIds) => {
    assert.equal(idToken, 'mock-id-token');
    return { sub: 'google-sub-1', email: 'ziad.google@example.com', email_verified: true, name: 'زياد جوجل' };
  };
  const first = await auth.googleLogin({ idToken: 'mock-id-token' }, verify);
  assert.equal(first.user.role, 'user');
  assert.equal(first.user.email, 'ziad.google@example.com');
  assert.equal(first.user.name, 'زياد جوجل');
  assert.ok(first.token.split('.').length === 3);
  assert.equal(auth.verifyToken(first.token).id, first.user.id);
  // تاني مرة نفس الحساب مش حساب جديد
  const second = await auth.googleLogin({ idToken: 'mock-id-token' }, verify);
  assert.equal(second.user.id, first.user.id);
  // إيميل مش موثق يترفض
  await assert.rejects(
    auth.googleLogin({ idToken: 'x' }, async () => ({ sub: 's', email: 'a@b.com', email_verified: false })),
    /مش موثق/);
  // توكن غلط يترفض
  await assert.rejects(
    auth.googleLogin({ idToken: 'bad' }, async () => { throw new Error('bad'); }),
    /توكن جوجل مش صحيح/);
});

test('facebook login via Express: mock Graph API creates customer and returns JWT', async () => {
  process.env.FACEBOOK_APP_ID = 'fb-app-1';
  process.env.FACEBOOK_APP_SECRET = 'fb-secret';
  const fetchFn = async (url) => {
    if (url.includes('debug_token')) {
      assert.match(url, /input_token=fb-token/);
      return { data: { is_valid: true, app_id: 'fb-app-1', user_id: 'fb-9' } };
    }
    assert.match(url, /graph\.facebook\.com\/me/);
    return { id: 'fb-9', name: 'زياد فيسبوك', email: 'ziad.fb@example.com' };
  };
  const first = await auth.facebookLogin({ accessToken: 'fb-token' }, fetchFn);
  assert.equal(first.user.role, 'user');
  assert.equal(first.user.email, 'ziad.fb@example.com');
  assert.equal(auth.verifyToken(first.token).id, first.user.id);
  const second = await auth.facebookLogin({ accessToken: 'fb-token' }, fetchFn);
  assert.equal(second.user.id, first.user.id);
  await assert.rejects(
    auth.facebookLogin({ accessToken: 'bad' }, async () => ({ data: { is_valid: false, app_id: 'fb-app-1' } })),
    /توكن فيسبوك مش صحيح/);
  delete process.env.FACEBOOK_APP_ID;
  delete process.env.FACEBOOK_APP_SECRET;
});
