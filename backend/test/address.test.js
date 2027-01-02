const test = require('node:test');
const assert = require('node:assert');
const store = require('../src/store');
const auth = require('../src/auth');

const shop = store.shops.find((s) => s.id === 1);
shop.openingTime = '00:00'; shop.closingTime = '00:00'; shop.manualOpen = true;
const inside = { customerLat: 30.3025, customerLng: 30.9835 };
const base = {
  shopId: 1, customerName: 'زياد', customerPhone: '01070595588', ...inside,
  items: [{ productId: 2, quantity: 1 }],
};

test('city-only address is rejected so driver knows where in Ashmoun', () => {
  for (const address of ['أشمون', 'اشمون', 'محافظة المنوفية', '']) {
    assert.throws(
      () => store.createOrder({ ...base, address, locationName: 'أشمون' }),
      (e) => e.code === 'ADDRESS_TOO_VAGUE' && /الشارع/.test(e.message),
      address || '(empty)',
    );
  }
});

test('written street wins over vague GPS name and is saved/shown full', () => {
  const order = store.createOrder({
    ...base, address: 'شارع الجلاء اشمون', locationName: 'أشمون',
  });
  assert.equal(order.address, 'شارع الجلاء اشمون');
  assert.equal(order.displayAddress, 'شارع الجلاء اشمون');
  assert.equal(order.locationName, 'شارع الجلاء اشمون');
  assert.equal(store.displayAddressForOrder(order), 'شارع الجلاء اشمون');

  const overviewOrder = store.adminOverview(auth.users, 10).orders
    .find((o) => o.id === order.id);
  assert.equal(overviewOrder.displayAddress, 'شارع الجلاء اشمون');
  assert.equal(overviewOrder.address, 'شارع الجلاء اشمون');
  assert.equal(overviewOrder.locationName, 'شارع الجلاء اشمون');

  const driver = { id: 9101, name: 'دليفري', phone: '01090000002', role: 'delivery', isAvailable: true };
  store.claimOrder(order.id, driver);
  const forDriver = store.publicOrderForDelivery(order, driver.id);
  assert.equal(forDriver.displayAddress, 'شارع الجلاء اشمون');
  assert.equal(forDriver.address, 'شارع الجلاء اشمون');
});

test('detailed GPS street is promoted when address field is city only', () => {
  const order = store.createOrder({
    ...base, address: 'أشمون', locationName: 'شارع الجلاء، أشمون',
  });
  assert.equal(order.address, 'شارع الجلاء، أشمون');
  assert.equal(order.displayAddress, 'شارع الجلاء، أشمون');
});

test('written landmark and detailed GPS merge without duplication', () => {
  assert.equal(
    store.mergeDetailedAddress('بجوار صيدلية الشفاء', 'شارع الجمهورية، أشمون'),
    'بجوار صيدلية الشفاء، شارع الجمهورية، أشمون',
  );
  assert.equal(
    store.mergeDetailedAddress('شارع الجلاء اشمون', 'شارع الجلاء، أشمون'),
    'شارع الجلاء اشمون',
  );
  assert.equal(store.isDetailedAddress('أشمون'), false);
  assert.equal(store.isDetailedAddress('شارع الجلاء، أشمون'), true);
});
