const test = require('node:test');
const assert = require('node:assert');
const app = require('../src/app');

async function withServer(fn) {
  const server = app.listen(0);
  await new Promise((r) => server.once('listening', r));
  const base = `http://127.0.0.1:${server.address().port}/api`;
  try { await fn(base); } finally { server.close(); }
}
const json = async (res) => ({ status: res.status, body: await res.json() });

test('owner login token accepts order; no token gets 401', async () => {
  await withServer(async (base) => {
    const login = await json(await fetch(`${base}/auth/login`, {
      method: 'POST', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ phone: '01022222222', password: '123456', role: 'owner' }),
    }));
    assert.equal(login.status, 200);
    assert.ok(login.body.token);
    assert.equal(login.body.user.role, 'owner');
    assert.equal(login.body.user.shopId, 1);

    const customer = await json(await fetch(`${base}/auth/login`, {
      method: 'POST', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ phone: '01011111111', password: '123456', role: 'user' }),
    }));
    assert.equal(customer.status, 200);

    const created = await json(await fetch(`${base}/orders`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${customer.body.token}`,
      },
      body: JSON.stringify({
        shopId: 1, customerName: 'اختبار', customerPhone: '01011111111',
        address: 'أشمون', items: [{ productId: 1, quantity: 1 }],
      }),
    }));
    assert.equal(created.status, 200);

    const noToken = await json(await fetch(`${base}/orders/${created.body.id}/status`, {
      method: 'PATCH', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ status: 'accepted', total: created.body.total }),
    }));
    assert.equal(noToken.status, 401);

    const accepted = await json(await fetch(`${base}/orders/${created.body.id}/status`, {
      method: 'PATCH',
      headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${login.body.token}` },
      body: JSON.stringify({ status: 'accepted', total: created.body.total }),
    }));
    assert.equal(accepted.status, 200);
    assert.equal(accepted.body.status, 'accepted');
  });
});
