const test = require('node:test');
const assert = require('node:assert');
const store = require('../src/store');

const order = {
  id: 987654,
  shopId: 1,
  shopName: 'سوبر ماركت النور',
  shopPhone: '01000000000',
  customerUserId: 7001,
  customerPhone: '01070000001',
  deliveryName: 'دليفري اختبار',
  deliveryFee: 15,
  total: 122,
  status: 'pending',
};

test('customer notifications hide the global order number, staff keep it', () => {
  const owner = { id: 7002, phone: '01070000002', role: 'owner', shopId: 1 };
  const driver = { id: 7003, phone: '01070000003', role: 'delivery', isAvailable: true };
  const staffNotifications = store.notifyNewOrder(order, owner, [driver]);
  assert.match(staffNotifications[0].body, /طلب رقم 987654/);
  assert.match(staffNotifications[1].body, /طلب رقم 987654/);

  const claim = store.notifyDeliveryClaim({ ...order, status: 'accepted' }, owner);
  assert.equal(claim[0].title, 'الدليفري قبل طلبك');
  assert.doesNotMatch(`${claim[0].title} ${claim[0].body}`, /987654|رقم/);
  assert.match(claim[1].title, /طلب 987654/);

  for (const status of ['pending', 'accepted', 'preparing', 'out_for_delivery', 'delivered', 'rejected']) {
    const notification = store.notifyOrderStatus({ ...order, status });
    assert.doesNotMatch(`${notification.title} ${notification.body}`, /987654|رقم الطلب|طلبك رقم/);
  }
});

test('old customer notifications are sanitized on read without changing staff views', () => {
  const old = store.createNotification({
    userId: 7001,
    phone: order.customerPhone,
    shopId: 1,
    orderId: order.id,
    type: 'order_status',
    title: 'طلبك رقم 987654 تم توصيله',
    body: 'رقم الطلب #AS-987654 • الإجمالي 122 ج',
    status: 'delivered',
  });

  const customerView = store.listNotifications({ id: 7001, role: 'user', phone: order.customerPhone })
    .find((n) => n.id === old.id);
  assert.equal(customerView.title, 'طلبك تم توصيله');
  assert.doesNotMatch(`${customerView.title} ${customerView.body}`, /987654|رقم/);
  assert.match(customerView.body, /122 ج/);

  for (const role of ['admin', 'delivery', 'owner']) {
    const staffView = store.publicNotificationForUser(old, { id: 1, role });
    assert.match(`${staffView.title} ${staffView.body}`, /987654/);
  }
});
