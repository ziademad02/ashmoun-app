const test = require('node:test');
const assert = require('node:assert');
const app = require('../src/app');

test('privacy policy is public Arabic HTML', async () => {
  const server = app.listen(0);
  await new Promise((resolve) => server.once('listening', resolve));
  try {
    const res = await fetch(`http://127.0.0.1:${server.address().port}/privacy`);
    const body = await res.text();

    assert.equal(res.status, 200);
    assert.match(res.headers.get('content-type') || '', /text\/html/);
    assert.match(body, /<html lang="ar" dir="rtl">/);
    assert.match(body, /سياسة الخصوصية/);
    assert.match(body, /رقم الهاتف/);
    assert.match(body, /إحداثيات GPS/);
    assert.match(body, /بيانات الطلب/);
    assert.match(body, /الدخول باستخدام Google/);
    assert.match(body, /ziademad3456@gmail\.com/);
  } finally {
    server.close();
  }
});
