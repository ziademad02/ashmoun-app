const test = require('node:test');
const assert = require('node:assert');
const db = require('../src/db');
const store = require('../src/store');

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
  for (const table of ['categories', 'users', 'shops', 'products', 'reviews', 'orders', 'order_items', 'order_locations']) {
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
    shopId: 1, customerName: 'زياد', customerPhone: '01011111111',
    items: [{ productId: 1, quantity: 1 }],
  }, 10);
  queries.length = 0;
  assert.equal(await db.persist(), true);
  assert.ok(queries.some((q) => q.sql.includes('INSERT INTO orders') && q.params[0] === order.id));
  assert.ok(queries.some((q) => q.sql.includes('INSERT INTO order_items')));
  db._resetForTests();
});
