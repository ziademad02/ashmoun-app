const test = require('node:test');
const assert = require('node:assert');
const db = require('../src/db');
const store = require('../src/store');
Object.assign(store.shops.find((x) => x.id === 1),
  { openingTime: '00:00', closingTime: '00:00', manualOpen: true });

test('mysql: fallback to memory without DATABASE_URL', async () => {
  db._resetForTests();
  const result = await db.init({ url: '' });
  assert.equal(result.enabled, false);
  assert.equal(db.enabled, false);
  assert.equal(await db.persist(), false);
});

test('mysql: auto-create tables and seed with injected pool', async () => {
  const queries = [];
  const fakePool = {
    async query(sql, params) {
      queries.push({ sql: String(sql), params });
      if (/^SELECT/i.test(String(sql).trim())) return [[]]; // قاعدة فاضية
      return [{ affectedRows: 1 }];
    },
  };
  const result = await db.init({ pool: fakePool });
  assert.equal(result.enabled, true);
  assert.equal(result.seeded, true);
  const sql = queries.map((q) => q.sql).join('\n');
  for (const table of ['categories', 'users', 'shops', 'products', 'reviews', 'orders', 'order_items', 'notifications', 'order_locations']) {
    assert.match(sql, new RegExp(`CREATE TABLE IF NOT EXISTS ${table}`), table);
  }
  // بذرة الحسابات الثلاثة بأدوارها
  const userInserts = queries.filter((q) => q.sql.includes('INSERT INTO users'));
  assert.deepEqual(userInserts.map((q) => q.params[6]).sort(), ['admin', 'owner', 'user']);
  // بذرة المحلات والمنتجات بصورها
  assert.ok(queries.some((q) => q.sql.includes('INSERT INTO shops')));
  assert.ok(queries.some((q) => q.sql.includes('INSERT INTO products')));

  // كتابة طلب جديد تتحفظ في القاعدة
  const order = store.createOrder({
    shopId: 1, customerName: 'زياد', customerPhone: '01011111111', address: 'شارع الجمهورية، أشمون', customerLat: 30.302, customerLng: 30.985,
    items: [{ productId: 1, quantity: 1 }],
  }, 10);
  queries.length = 0;
  assert.equal(await db.persist(), true);
  assert.ok(queries.some((q) => q.sql.includes('INSERT INTO orders') && q.params[0] === order.id));
  assert.ok(queries.some((q) => q.sql.includes('INSERT INTO order_items')));
  db._resetForTests();
});

test('sync: refresh picks owner status change from MySQL, dedupes items, persist awaited before response', async () => {
  const queries = [];
  let dbStatus = 'preparing';
  const fakePool = {
    async query(sql, params) {
      const q = String(sql);
      queries.push({ sql: q, params });
      if (/FROM categories/.test(q)) return [[{ id: 1, name: 'سوبر ماركت', icon: 'cart', image_url: null, delivery: 1 }]];
      if (/FROM users/.test(q)) return [[]];
      if (/FROM shops/.test(q)) return [[{ id: 1, category_id: 1, owner_id: 2, name: 'سوبر ماركت النور', description: '', phone: '01000000000', image_url: null, delivery: 1, is_open: 1, area: '', eta_minutes: 30, delivery_fee: 15, lat: 30.3042, lng: 30.9845 }]];
      if (/FROM products/.test(q)) return [[]];
      if (/FROM reviews/.test(q)) return [[]];
      if (/FROM order_items/.test(q)) return [[
        { id: 1, order_id: 1, product_id: 1, product_name: 'سكر 1 كيلو', price: 35, quantity: 2, line_total: 70 },
        { id: 2, order_id: 1, product_id: 1, product_name: 'سكر 1 كيلو', price: 35, quantity: 2, line_total: 70 },
      ]];
      if (/FROM orders/.test(q)) return [[{ id: 1, shop_id: 1, shop_name: 'سوبر ماركت النور', shop_phone: '01000000000', type: 'order', delivery: 1, customer_name: 'أحمد محمد', customer_phone: '01011111111', address: 'أشمون', location_name: 'شارع الجمهورية، أشمون', customer_lat: 30.3075, customer_lng: 30.9905, shop_lat: 30.3042, shop_lng: 30.9845, order_text: 'سكر 1 كيلو ×2', note: '', status: dbStatus, reject_reason: null, total: 160, commission: 16, created_at: new Date() }]];
      if (/FROM notifications/.test(q)) return [[]];
      if (/FROM order_locations/.test(q)) return [[]];
      return [{ affectedRows: 1 }];
    },
  };
  db._resetForTests();
  const result = await db.init({ pool: fakePool });
  assert.equal(result.enabled, true);
  // العميل كان شايف pending، صاحب المحل غيّرها preparing في القاعدة:
  assert.equal(store.orders.find((o) => o.id === 1).status, 'preparing');
  assert.equal(store.orders.find((o) => o.id === 1).items.length, 1, 'duplicate items deduped');

  // تغيير جديد في القاعدة يظهر بعد refresh (poll العميل).
  dbStatus = 'out_for_delivery';
  assert.equal(await db.refresh(), true);
  assert.equal(store.orders.find((o) => o.id === 1).status, 'out_for_delivery');

  // الحفظ يخلص قبل ما رد الكتابة يطلع.
  queries.length = 0;
  let sent = null;
  const req = { method: 'PATCH' };
  const res = { statusCode: 200, json(body) { sent = body; return this; } };
  await new Promise((resolve) => {
    db.middleware(req, res, () => {
      store.orders.find((o) => o.id === 1).status = 'delivered';
      res.json({ ok: true });
      assert.equal(sent, null, 'response waits for persist');
      setTimeout(resolve, 50);
    });
  });
  assert.deepEqual(sent, { ok: true });
  const orderInsert = queries.find((q) => q.sql.includes('INSERT INTO orders'));
  assert.ok(orderInsert, 'persist ran');
  assert.equal(orderInsert.params[17], 'delivered');
  assert.equal(store.orders.find((o) => o.id === 1).locationName, 'شارع الجمهورية، أشمون');
  db._resetForTests();
});

test('fast status: PATCH refreshes orders/notifications; handler persists atomically', async () => {
  const queries = [];
  const fakePool = {
    async query(sql, params) {
      const q = String(sql);
      queries.push({ sql: q, params });
      if (/FROM categories/.test(q)) return [[{ id: 1, name: 'سوبر ماركت', icon: 'cart', image_url: null, delivery: 1 }]];
      if (/FROM shops/.test(q)) return [[{ id: 1, category_id: 1, owner_id: 2, name: 'سوبر ماركت النور', description: '', phone: '01000000000', image_url: null, delivery: 1, is_open: 1, area: '', eta_minutes: 30, delivery_fee: 15, lat: 30.3042, lng: 30.9845 }]];
      if (/FROM order_items/.test(q)) return [[]];
      if (/FROM orders/.test(q)) return [[{ id: 1, shop_id: 1, shop_name: 'سوبر ماركت النور', shop_phone: '01000000000', type: 'order', delivery: 1, customer_name: 'أحمد', customer_phone: '01011111111', address: '', location_name: '', order_text: '', note: '', status: 'pending', reject_reason: null, total: 155, commission: 15.5, created_at: new Date() }]];
      return [[]];
    },
  };
  db._resetForTests();
  await db.init({ pool: fakePool });
  queries.length = 0;
  let sent = null;
  const req = { method: 'PATCH', url: '/api/orders/1/status' };
  const res = { statusCode: 200, json(body) { sent = body; return this; } };
  await new Promise((resolve) => {
    db.middleware(req, res, () => {
      store.orders.find((o) => o.id === 1).status = 'accepted';
      res.json({ ok: true });
      setTimeout(resolve, 30);
    });
  });
  assert.deepEqual(sent, { ok: true });
  const selects = queries.filter((q) => /^SELECT/i.test(q.sql.trim()));
  assert.equal(selects.length, 3, 'orders + items + notifications refreshed');
  const writes = queries.filter((q) => /^(UPDATE|INSERT|DELETE)/i.test(q.sql.trim()));
  assert.equal(writes.length, 0, 'middleware does not full-upsert; route handler writes conditionally');
  db._resetForTests();
});

test('fast auth: login persists nothing, register persists only the user', async () => {
  const queries = [];
  const fakePool = {
    async query(sql, params) {
      const q = String(sql);
      queries.push({ sql: q, params });
      if (/FROM categories/.test(q)) return [[{ id: 1, name: 'سوبر ماركت', icon: 'cart', image_url: null, delivery: 1 }]];
      if (/FROM shops/.test(q)) return [[{ id: 1, category_id: 1, owner_id: 2, name: 'سوبر ماركت النور', description: '', phone: '01000000000', image_url: null, delivery: 1, is_open: 1, area: '', eta_minutes: 30, delivery_fee: 15, lat: 30.3042, lng: 30.9845 }]];
      return [[]];
    },
  };
  db._resetForTests();
  await db.init({ pool: fakePool });
  const runMiddleware = (method, url, body) => new Promise((resolve) => {
    let sent = null;
    const req = { method, url };
    const res = { statusCode: 200, json(b) { sent = b; return this; } };
    db.middleware(req, res, () => { res.json(body); setTimeout(() => resolve(sent), 30); });
  });
  queries.length = 0;
  const loginSent = await runMiddleware('POST', '/api/auth/login', { token: 'x', user: { id: 1 } });
  assert.deepEqual(loginSent, { token: 'x', user: { id: 1 } });
  assert.equal(queries.filter((q) => /^(UPDATE|INSERT|DELETE)/i.test(q.sql.trim())).length, 0,
    'login must not upsert all tables');
  queries.length = 0;
  const auth = require('../src/auth');
  const reg = auth.register({ name: 'عميل سرعة', phone: '01098765432', password: 'Test1234' });
  const regSent = await runMiddleware('POST', '/api/auth/register', reg);
  assert.equal(regSent.user.id, reg.user.id);
  const writes = queries.filter((q) => /^(UPDATE|INSERT|DELETE)/i.test(q.sql.trim()));
  assert.equal(writes.length, 1, 'register writes one row only');
  assert.match(writes[0].sql, /INSERT INTO users/);
  db._resetForTests();
});

test('order save: explicit ids (TiDB rejects AUTO_INCREMENT alter), dup id retries with MAX+1', async () => {
  const queries = [];
  let orderInsertAttempts = 0;
  const conn = {
    async beginTransaction() {}, async commit() {}, async rollback() {}, release() {},
    async query(sql, params) {
      const q = String(sql);
      queries.push({ sql: q, params });
      if (/FROM shops WHERE id=\? FOR UPDATE/.test(q)) {
        return [[{ id: 1, is_open: 1, opening_time: '00:00', closing_time: '00:00', delivery_fee: 15 }]];
      }
      if (/MAX\(id\).*FROM orders/.test(q)) return [[{ nextId: 41 }]];
      if (/MAX\(id\).*FROM notifications/.test(q)) return [[{ nextId: 101 }]];
      if (/INSERT INTO orders/.test(q)) {
        orderInsertAttempts++;
        // أول محاولة: نسخة تانية خدت نفس الرقم.
        if (orderInsertAttempts === 1) {
          const e = new Error("Duplicate entry '14' for key 'PRIMARY'");
          e.code = 'ER_DUP_ENTRY'; e.errno = 1062; throw e;
        }
        return [{ affectedRows: 1 }];
      }
      return [{ affectedRows: 1 }];
    },
  };
  const fakePool = {
    async query(sql, params) {
      const q = String(sql);
      queries.push({ sql: q, params });
      if (/FROM categories/.test(q)) return [[{ id: 1, name: 'سوبر ماركت', icon: 'cart', image_url: null, delivery: 1 }]];
      if (/FROM shops/.test(q)) return [[{ id: 1, category_id: 1, owner_id: 2, name: 'سوبر ماركت النور', description: '', phone: '01000000000', image_url: null, delivery: 1, is_open: 1, opening_time: '00:00', closing_time: '00:00', area: '', eta_minutes: 30, delivery_fee: 15, lat: 30.3042, lng: 30.9845 }]];
      if (/information_schema/.test(q)) return [[{ t: 'orders', c: 'id' }]];
      return [[]];
    },
    async getConnection() { return conn; },
  };
  db._resetForTests();
  await db.init({ pool: fakePool });
  if (!store.products.some((p) => p.id === 1)) {
    store.products.push({ id: 1, shopId: 1, name: 'سكر 1 كيلو', price: 35, imageUrl: null });
  }
  const order = store.createOrder({
    shopId: 1, customerName: 'زياد', customerPhone: '01011111111',
    address: 'شارع الجلاء اشمون', customerLat: 30.3025, customerLng: 30.9835,
    items: [{ productId: 1, quantity: 1 }],
  }, 10);
  const notifications = [{ id: 7, userId: 2, phone: '01000000000', shopId: 1, orderId: order.id, type: 'new_order', title: 'طلب توصيل جديد', body: `طلب رقم ${order.id}`, status: 'pending' }];
  queries.length = 0;
  assert.equal(await db.insertOrderAtomic(order, notifications), true);
  assert.equal(orderInsertAttempts, 2, 'retried after duplicate id');
  assert.equal(order.id, 41, 'order id recomputed from MAX(id)+1');
  assert.equal(notifications[0].id, 101);
  assert.equal(notifications[0].orderId, 41);
  const orderInserts = queries.filter((q) => /INSERT INTO orders/.test(q.sql));
  assert.match(orderInserts[0].sql, /INSERT INTO orders \(id,/);
  assert.equal(orderInserts[1].params[0], 41, 'explicit id sent, no AUTO_INCREMENT reliance');
  const notifInsert = queries.find((q) => /INSERT INTO notifications/.test(q.sql));
  assert.match(notifInsert.sql, /INSERT INTO notifications \(id,/);
  assert.equal(notifInsert.params[0], 101);
  db._resetForTests();
});
