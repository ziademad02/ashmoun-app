const test = require('node:test');
const assert = require('node:assert/strict');
const store = require('../src/store');
const { normalizeArabic, matchScore, searchAll } = require('../src/search');

test('arabic normalization: ة/ه ي/ى همزات تشكيل أرقام عربية', () => {
  assert.equal(normalizeArabic('جبنة قريش'), normalizeArabic('جبنه قريش'));
  assert.equal(normalizeArabic('أرز'), normalizeArabic('ارز'));
  assert.equal(normalizeArabic('سُكَّر'), 'سكر');
  assert.equal(normalizeArabic('زيت ١ لتر'), 'زيت 1 لتر');
  assert.equal(normalizeArabic('إنجليزية'), normalizeArabic('انجليزيه'));
});

test('matchScore: بداية الاسم أقوى وكلمات بأي ترتيب', () => {
  assert.ok(matchScore('سكر', 'سكر 1 كيلو') > matchScore('سكر', 'حلويات سكرية'));
  assert.ok(matchScore('كيلو سكر', 'سكر 1 كيلو') > 0);
  assert.equal(matchScore('بطيخ', 'سكر 1 كيلو'), 0);
});

test('search finds products across shops with shop info', () => {
  const r = searchAll(store, 'سكر');
  assert.ok(r.products.length >= 1);
  assert.equal(r.products[0].name, 'سكر 1 كيلو');
  assert.equal(r.products[0].shopName, 'سوبر ماركت النور');
  assert.equal(r.products[0].delivery, true);
});

test('search with ة/ه and hamza variants still finds product', () => {
  assert.ok(searchAll(store, 'جبنه').products.some((p) => p.name.includes('جبنة')));
  assert.ok(searchAll(store, 'ارز').products.some((p) => p.name.includes('أرز')));
  assert.ok(searchAll(store, 'بيتزا').products.length >= 1);
  assert.ok(searchAll(store, 'فيتامين').products[0].shopName.includes('صيدلية'));
});

test('search also returns shops, directory product marked not delivery', () => {
  const r = searchAll(store, 'النور');
  assert.ok(r.shops.some((s) => s.name.includes('النور')));
  const gym = searchAll(store, 'اشتراك');
  assert.ok(gym.products.length >= 1);
  assert.equal(gym.products[0].delivery, false);
});

test('empty or nonsense search returns nothing', () => {
  assert.deepEqual(searchAll(store, '').products, []);
  assert.deepEqual(searchAll(store, 'بطيخخخ').products, []);
});
