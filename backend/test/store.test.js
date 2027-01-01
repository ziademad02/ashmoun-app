const test = require('node:test');
const assert = require('node:assert');
const store = require('../src/store');
const { commissionFor } = require('../src/commission');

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
    shopId: 4,
    customerName: 'أ',
    customerPhone: '0100',
    note: 'الحنفية بتسرب، عايز أصلحها بكرة',
  });
  assert.equal(o.total, null);
  assert.equal(o.note, 'الحنفية بتسرب، عايز أصلحها بكرة');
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

test('categories: delivery vs booking are explicit and correct', () => {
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

test('booking shop: type booking, no address, preferred time kept', () => {
  const o = store.createOrder({
    shopId: 3, // جيم الأبطال - حجز فقط
    customerName: 'أ',
    customerPhone: '0100',
    address: 'عنوان المفروض يتشال',
    preferredTime: 'بكرة الساعة 6 مساءً',
    items: [{ productId: 3, quantity: 1 }],
  }, 10);
  assert.equal(o.delivery, false);
  assert.equal(o.type, 'booking');
  assert.equal(o.address, '');
  assert.equal(o.preferredTime, 'بكرة الساعة 6 مساءً');
  assert.equal(o.total, 300);
});

test('booking cannot enter delivery statuses or tracking', () => {
  const o = store.createOrder({
    shopId: 6, customerName: 'أ', customerPhone: '0100', note: 'عايز أحجز قص شعر',
  }, 10);
  store.setOrderStatus(o.id, 'accepted', 80, 10);
  for (const status of ['preparing', 'out_for_delivery', 'delivered']) {
    assert.throws(() => store.setOrderStatus(o.id, status), /حجز فقط/);
  }
  assert.throws(() => store.setOrderLocation(o.id, 30.3, 30.98), /حجز فقط/);
  store.setOrderStatus(o.id, 'completed');
  assert.equal(o.status, 'completed');
  assert.throws(() => store.setOrderStatus(o.id, 'accepted', 80, 10));
});

test('delivery order carries delivery flag and rejects booking-only status', () => {
  const o = store.createOrder({
    shopId: 5, customerName: 'أ', customerPhone: '0100',
    address: 'أشمون', preferredTime: 'المفروض يتشال',
    items: [{ productId: 9, quantity: 1 }],
  }, 10);
  assert.equal(o.delivery, true);
  assert.equal(o.type, 'order');
  assert.equal(o.preferredTime, '');
  assert.throws(() => store.setOrderStatus(o.id, 'completed'));
  const loc = store.setOrderLocation(o.id, 30.3, 30.98);
  assert.equal(loc.lat, 30.3);
});
