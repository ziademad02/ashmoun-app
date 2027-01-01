const store = require('./store');
const auth = require('./auth');

// حفظ دائم في MySQL بـ mysql2 لما DATABASE_URL موجودة.
// - من غير DATABASE_URL: شغل في الذاكرة زي ما هو (تجربة محلية / Vercel من غير قاعدة).
// - مع DATABASE_URL: إنشاء الجداول تلقائيًا + بذرة أول مرة، تحميل البيانات
//   في الذاكرة عند أول طلب، وكتابة كل تعديل راجع للقاعدة (write-through).
// لو الاتصال فشل بنسجل الخطأ ونكمل في الذاكرة بدل ما التطبيق يقع.
let pool = null;
let initPromise = null;
let enabled = false;
let persistChain = Promise.resolve();

const CREATE_TABLES = [
  `CREATE TABLE IF NOT EXISTS categories (id INT PRIMARY KEY, name VARCHAR(100), icon VARCHAR(40), image_url TEXT, delivery TINYINT DEFAULT 0)`,
  `CREATE TABLE IF NOT EXISTS users (id INT PRIMARY KEY, name VARCHAR(150), phone VARCHAR(30) UNIQUE, email VARCHAR(190) UNIQUE, password_hash VARCHAR(255), password_salt VARCHAR(64), role VARCHAR(20) DEFAULT 'user', shop_id INT NULL, google_id VARCHAR(80) NULL, is_active TINYINT DEFAULT 1, seed_key VARCHAR(30) NULL, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP, INDEX(role), INDEX(shop_id))`,
  `CREATE TABLE IF NOT EXISTS shops (id INT PRIMARY KEY, category_id INT, owner_id INT NULL, name VARCHAR(200), description TEXT, phone VARCHAR(30), image_url TEXT, delivery TINYINT DEFAULT 0, is_open TINYINT DEFAULT 1, area VARCHAR(150), eta_minutes INT NULL, delivery_fee DECIMAL(10,2) NULL, lat DOUBLE NULL, lng DOUBLE NULL, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP)`,
  `CREATE TABLE IF NOT EXISTS products (id INT PRIMARY KEY, shop_id INT, name VARCHAR(200), price DECIMAL(10,2), image_url TEXT, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP, INDEX(shop_id))`,
  `CREATE TABLE IF NOT EXISTS reviews (id INT PRIMARY KEY, shop_id INT, user_id INT NULL, customer_name VARCHAR(100), stars INT, comment TEXT, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP, INDEX(shop_id))`,
  `CREATE TABLE IF NOT EXISTS orders (id INT PRIMARY KEY, shop_id INT, customer_user_id INT NULL, shop_name VARCHAR(200), shop_phone VARCHAR(30), type VARCHAR(20) DEFAULT 'order', delivery TINYINT DEFAULT 1, customer_name VARCHAR(100), customer_phone VARCHAR(30), address TEXT, location_name TEXT, customer_lat DOUBLE NULL, customer_lng DOUBLE NULL, shop_lat DOUBLE NULL, shop_lng DOUBLE NULL, order_text TEXT, note TEXT, status VARCHAR(30) DEFAULT 'pending', reject_reason VARCHAR(30) NULL, total DECIMAL(10,2) NULL, commission DECIMAL(10,2) DEFAULT 0, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP, INDEX(shop_id), INDEX(status))`,
  `CREATE TABLE IF NOT EXISTS order_items (id INT AUTO_INCREMENT PRIMARY KEY, order_id INT, product_id INT, product_name VARCHAR(200), price DECIMAL(10,2), quantity INT, line_total DECIMAL(10,2), image_url TEXT, INDEX(order_id))`,
  `CREATE TABLE IF NOT EXISTS notifications (id INT PRIMARY KEY, user_id INT NULL, phone VARCHAR(30), shop_id INT NULL, order_id INT NULL, type VARCHAR(40), title VARCHAR(200), body TEXT, status VARCHAR(30) NULL, read_at TIMESTAMP NULL, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP, INDEX(user_id), INDEX(phone), INDEX(shop_id), INDEX(order_id))`,
  `CREATE TABLE IF NOT EXISTS order_locations (order_id INT PRIMARY KEY, lat DOUBLE, lng DOUBLE, updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP)`,
];

function makePool(url) {
  const mysql = require('mysql2/promise');
  const needsSsl = process.env.DATABASE_SSL === 'true' ||
    /aiven|planetscale|railway|tidb|neon|supabase/i.test(url);
  return mysql.createPool({
    uri: url,
    waitForConnections: true,
    connectionLimit: 5,
    ...(needsSsl ? { ssl: { rejectUnauthorized: false } } : {}),
  });
}

async function upsertAll(p) {
  for (const c of store.categories) {
    await p.query(
      'INSERT INTO categories (id,name,icon,image_url,delivery) VALUES (?,?,?,?,?) ON DUPLICATE KEY UPDATE name=VALUES(name),icon=VALUES(icon),image_url=VALUES(image_url),delivery=VALUES(delivery)',
      [c.id, c.name, c.icon, c.imageUrl || null, c.delivery ? 1 : 0]);
  }
  for (const u of auth.users) {
    await p.query(
      'INSERT INTO users (id,name,phone,email,password_hash,password_salt,role,shop_id,google_id,is_active,seed_key) VALUES (?,?,?,?,?,?,?,?,?,?,?) ON DUPLICATE KEY UPDATE name=VALUES(name),phone=VALUES(phone),email=VALUES(email),password_hash=VALUES(password_hash),password_salt=VALUES(password_salt),role=VALUES(role),shop_id=VALUES(shop_id),google_id=VALUES(google_id),is_active=VALUES(is_active),seed_key=VALUES(seed_key)',
      [u.id, u.name, u.phone || null, u.email || null, u.passwordHash, u.salt, u.role, u.shopId || null, u.googleId || null, u.isActive === false ? 0 : 1, u.seedKey || null]);
  }
  for (const s of store.shops) {
    await p.query(
      'INSERT INTO shops (id,category_id,owner_id,name,description,phone,image_url,delivery,is_open,area,eta_minutes,delivery_fee,lat,lng) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?) ON DUPLICATE KEY UPDATE category_id=VALUES(category_id),owner_id=VALUES(owner_id),name=VALUES(name),description=VALUES(description),phone=VALUES(phone),image_url=VALUES(image_url),delivery=VALUES(delivery),is_open=VALUES(is_open),area=VALUES(area),eta_minutes=VALUES(eta_minutes),delivery_fee=VALUES(delivery_fee),lat=VALUES(lat),lng=VALUES(lng)',
      [s.id, s.categoryId, s.ownerId || null, s.name, s.description || '', s.phone || '', s.imageUrl || null,
       store.shopDelivery(s) ? 1 : 0, s.isOpen ? 1 : 0, s.area || '', s.etaMinutes ?? null, s.deliveryFee ?? null, s.lat ?? null, s.lng ?? null]);
  }
  for (const pr of store.products) {
    await p.query(
      'INSERT INTO products (id,shop_id,name,price,image_url) VALUES (?,?,?,?,?) ON DUPLICATE KEY UPDATE shop_id=VALUES(shop_id),name=VALUES(name),price=VALUES(price),image_url=VALUES(image_url)',
      [pr.id, pr.shopId, pr.name, pr.price, pr.imageUrl || null]);
  }
  for (const r of store.reviews) {
    await p.query(
      'INSERT INTO reviews (id,shop_id,user_id,customer_name,stars,comment) VALUES (?,?,?,?,?,?) ON DUPLICATE KEY UPDATE shop_id=VALUES(shop_id),user_id=VALUES(user_id),customer_name=VALUES(customer_name),stars=VALUES(stars),comment=VALUES(comment)',
      [r.id, r.shopId, r.userId || null, r.customerName, r.stars, r.comment || '']);
  }
  for (const o of store.orders) {
    await p.query(
      'INSERT INTO orders (id,shop_id,customer_user_id,shop_name,shop_phone,type,delivery,customer_name,customer_phone,address,location_name,customer_lat,customer_lng,shop_lat,shop_lng,order_text,note,status,reject_reason,total,commission) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?) ON DUPLICATE KEY UPDATE shop_id=VALUES(shop_id),customer_user_id=VALUES(customer_user_id),shop_name=VALUES(shop_name),shop_phone=VALUES(shop_phone),type=VALUES(type),delivery=VALUES(delivery),customer_name=VALUES(customer_name),customer_phone=VALUES(customer_phone),address=VALUES(address),status=VALUES(status),reject_reason=VALUES(reject_reason),total=VALUES(total),commission=VALUES(commission),note=VALUES(note),order_text=VALUES(order_text),location_name=VALUES(location_name),customer_lat=VALUES(customer_lat),customer_lng=VALUES(customer_lng),shop_lat=VALUES(shop_lat),shop_lng=VALUES(shop_lng)',
      [o.id, o.shopId, o.customerUserId || null, o.shopName || '', o.shopPhone || '', o.type || 'order', o.delivery ? 1 : 0,
       o.customerName, o.customerPhone, o.address || '', o.locationName || '', o.customerLat ?? null, o.customerLng ?? null, o.shopLat ?? null, o.shopLng ?? null, o.text || '', o.note || '', o.status,
       o.rejectReason || null, o.total ?? null, o.commission || 0]);
    await p.query('DELETE FROM order_items WHERE order_id=?', [o.id]);
    for (const item of o.items || []) {
      await p.query(
        'INSERT INTO order_items (order_id,product_id,product_name,price,quantity,line_total,image_url) VALUES (?,?,?,?,?,?,?) ON DUPLICATE KEY UPDATE product_name=VALUES(product_name),price=VALUES(price),quantity=VALUES(quantity),line_total=VALUES(line_total),image_url=VALUES(image_url)',
        [o.id, item.productId, item.name, item.price, item.quantity, item.lineTotal, item.imageUrl || null]);
    }
  }
  for (const n of store.notifications) {
    await p.query(
      'INSERT INTO notifications (id,user_id,phone,shop_id,order_id,type,title,body,status,read_at) VALUES (?,?,?,?,?,?,?,?,?,?) ON DUPLICATE KEY UPDATE user_id=VALUES(user_id),phone=VALUES(phone),shop_id=VALUES(shop_id),order_id=VALUES(order_id),type=VALUES(type),title=VALUES(title),body=VALUES(body),status=VALUES(status),read_at=VALUES(read_at)',
      [n.id, n.userId || null, n.phone || '', n.shopId || null, n.orderId || null, n.type, n.title, n.body, n.status || null, n.readAt ? new Date(n.readAt) : null]);
  }
  for (const [orderId, loc] of Object.entries(store.locations)) {
    await p.query(
      'INSERT INTO order_locations (order_id,lat,lng) VALUES (?,?,?) ON DUPLICATE KEY UPDATE lat=VALUES(lat),lng=VALUES(lng)',
      [Number(orderId), loc.lat, loc.lng]);
  }
}

const num = (v) => (v == null ? null : Number(v));
async function loadAll(p) {
  const [[cats], [users], [shops], [products], [reviews], [items], [orders], [notifications], [locs]] =
    await Promise.all([
      p.query('SELECT * FROM categories ORDER BY id'),
      p.query('SELECT * FROM users ORDER BY id'),
      p.query('SELECT * FROM shops ORDER BY id'),
      p.query('SELECT * FROM products ORDER BY id'),
      p.query('SELECT * FROM reviews ORDER BY id'),
      p.query('SELECT * FROM order_items ORDER BY id'),
      p.query('SELECT * FROM orders ORDER BY id DESC'),
      p.query('SELECT * FROM notifications ORDER BY id DESC'),
      p.query('SELECT * FROM order_locations'),
    ]);
  if (!cats.length) return false; // قاعدة فاضية: هنبذر من الذاكرة
  store.categories.splice(0, store.categories.length, ...cats.map((c) => ({
    id: c.id, name: c.name, icon: c.icon, imageUrl: c.image_url,
    delivery: store.isDeliveryCategory(c),
  })));
  if (users.length) {
    auth.users.splice(0, auth.users.length, ...users.map((u) => ({
      id: u.id, name: u.name, phone: u.phone, email: u.email,
      passwordHash: u.password_hash, salt: u.password_salt,
      role: u.role, shopId: u.shop_id, googleId: u.google_id || null, isActive: u.is_active == null ? true : !!u.is_active, seedKey: u.seed_key || null,
    })));
    if (auth.setNextUserId) auth.setNextUserId(Math.max(...users.map((u) => u.id)) + 1);
  }
  // قفل/تفعيل حسابات البداية حسب البيئة بعد كل تحميل من القاعدة.
  auth.applySeedAccountConfig();
  store.shops.splice(0, store.shops.length, ...shops.map((s) => {
    const shop = {
      id: s.id, categoryId: s.category_id, ownerId: s.owner_id, name: s.name,
      description: s.description || '', phone: s.phone || '', imageUrl: s.image_url,
      isOpen: !!s.is_open, area: s.area || '',
      etaMinutes: s.eta_minutes, deliveryFee: num(s.delivery_fee), lat: num(s.lat), lng: num(s.lng),
    };
    shop.delivery = store.shopDelivery(shop);
    if (!shop.delivery) { delete shop.etaMinutes; delete shop.deliveryFee; }
    return shop;
  }));
  store.products.splice(0, store.products.length, ...products.map((pr) => ({
    id: pr.id, shopId: pr.shop_id, name: pr.name, price: Number(pr.price), imageUrl: pr.image_url,
  })));
  store.reviews.splice(0, store.reviews.length, ...reviews.map((r) => ({
    id: r.id, shopId: r.shop_id, userId: r.user_id || null, customerName: r.customer_name, stars: r.stars, comment: r.comment || '', createdAt: r.created_at ? new Date(r.created_at).toISOString() : undefined,
  })));
  store.orders.splice(0, store.orders.length, ...orders.map((o) => ({
    id: o.id, shopId: o.shop_id, customerUserId: o.customer_user_id || null, shopName: o.shop_name || '', shopPhone: o.shop_phone || '',
    delivery: !!o.delivery, type: o.type || 'order',
    customerName: o.customer_name, customerPhone: o.customer_phone,
    address: o.address || '', locationName: o.location_name || '', customerLat: num(o.customer_lat), customerLng: num(o.customer_lng), shopLat: num(o.shop_lat), shopLng: num(o.shop_lng), text: o.order_text || '', note: o.note || '',
    // إزالة أي تكرار قديم في order_items (سباق كتابة بين نسخ serverless).
    items: [...new Map(items.filter((i) => i.order_id === o.id).map((i) => [i.product_id, {
      productId: i.product_id, name: i.product_name, price: Number(i.price),
      quantity: i.quantity, lineTotal: Number(i.line_total), imageUrl: i.image_url || (store.products.find((pr) => pr.id === i.product_id) || {}).imageUrl || null,
    }])).values()],
    status: o.status, rejectReason: o.reject_reason,
    total: num(o.total), commission: Number(o.commission || 0),
    createdAt: o.created_at ? new Date(o.created_at).toISOString() : undefined,
  })));
  store.notifications.splice(0, store.notifications.length, ...(Array.isArray(notifications) ? notifications : []).map((n) => ({
    id: n.id, userId: n.user_id || null, phone: n.phone || '', shopId: n.shop_id || null,
    orderId: n.order_id || null, type: n.type, title: n.title, body: n.body || '',
    status: n.status || null, readAt: n.read_at ? new Date(n.read_at).toISOString() : null,
    createdAt: n.created_at ? new Date(n.created_at).toISOString() : undefined,
  })));
  for (const key of Object.keys(store.locations)) delete store.locations[key];
  for (const l of locs) {
    store.locations[l.order_id] = { lat: l.lat, lng: l.lng, at: l.updated_at };
  }
  if (store.setNextIds) {
    store.setNextIds({
      order: (orders.length ? Math.max(...orders.map((o) => o.id)) : 0) + 1,
      product: Math.max(100, (products.length ? Math.max(...products.map((p) => p.id)) : 0) + 1),
      review: Math.max(100, (reviews.length ? Math.max(...reviews.map((r) => r.id)) : 0) + 1),
      shop: Math.max(100, (shops.length ? Math.max(...shops.map((s) => s.id)) : 0) + 1),
      notification: ((Array.isArray(notifications) && notifications.length) ? Math.max(...notifications.map((n) => n.id)) : 0) + 1,
    });
  }
  return true;
}

// تهيئة مرة واحدة. options.pool للاختبارات بحقن pool وهمي.
async function init(options = {}) {
  if (initPromise && !options.pool) return initPromise;
  if (!options.pool && enabled && pool) return Promise.resolve({ enabled: true });
  const run = (async () => {
    const url = options.url ?? process.env.DATABASE_URL;
    if (!options.pool && !url) {
      enabled = false;
      return { enabled: false, reason: 'no DATABASE_URL, in-memory' };
    }
    try {
      pool = options.pool || makePool(url);
      for (const sql of CREATE_TABLES) await pool.query(sql);
      // أعمدة الخريطة لجداول موجودة من قبل (تتجاهل لو موجودة أصلًا).
      for (const sql of [
        'ALTER TABLE shops ADD COLUMN lat DOUBLE NULL',
        'ALTER TABLE shops ADD COLUMN lng DOUBLE NULL',
        'ALTER TABLE orders ADD COLUMN customer_lat DOUBLE NULL',
        'ALTER TABLE orders ADD COLUMN customer_lng DOUBLE NULL',
        'ALTER TABLE orders ADD COLUMN shop_lat DOUBLE NULL',
        'ALTER TABLE orders ADD COLUMN shop_lng DOUBLE NULL',
        'ALTER TABLE orders ADD COLUMN location_name TEXT',
        'ALTER TABLE users ADD COLUMN google_id VARCHAR(80) NULL',
        'ALTER TABLE users ADD COLUMN is_active TINYINT DEFAULT 1',
        'ALTER TABLE users ADD COLUMN seed_key VARCHAR(30) NULL',
        'ALTER TABLE orders ADD COLUMN customer_user_id INT NULL',
        'ALTER TABLE reviews ADD COLUMN user_id INT NULL',
        // حذف صفوف order_items المكررة ثم منع تكرارها مستقبلًا.
        'DELETE oi FROM order_items oi JOIN order_items keep ON oi.order_id=keep.order_id AND oi.product_id=keep.product_id AND oi.id>keep.id',
        'ALTER TABLE order_items ADD UNIQUE KEY uniq_order_product (order_id, product_id)',
        'ALTER TABLE order_items ADD COLUMN image_url TEXT',
      ]) { try { await pool.query(sql); } catch (_) {} }
      const loaded = await loadAll(pool);
      if (!loaded) await upsertAll(pool); // بذرة أول مرة
      enabled = true;
      return { enabled: true, seeded: !loaded };
    } catch (e) {
      console.error('MySQL init failed, falling back to in-memory:', e.message);
      enabled = false;
      pool = null;
      return { enabled: false, reason: e.message };
    }
  })();
  if (!options.pool) initPromise = run;
  return run;
}

// تحديث طلب واحد بس (قبول/حالة صاحب المحل): UPDATE واحدة بدل حفظ كل
// البيانات (كان عشرات الـ queries المتسلسلة وبيخلي القبول بطيء جدًا).
async function persistOrderStatus(orderId) {
  if (!enabled || !pool) return false;
  const o = store.orders.find((x) => x.id === Number(orderId));
  if (!o) return false;
  const run = persistChain.then(async () => {
    try {
      await pool.query(
        'UPDATE orders SET status=?, reject_reason=?, total=?, commission=? WHERE id=?',
        [o.status, o.rejectReason || null, o.total ?? null, o.commission || 0, o.id]);
      return true;
    } catch (e) {
      console.error('MySQL persistOrderStatus failed:', e.message);
      return false;
    }
  });
  persistChain = run.catch(() => false);
  return run;
}

// حفظ طلب جديد بس (الطلب + منتجاته + إشعاره) بدل upsert لكل الجداول.
// الحفظ الكامل كان بياخد أكتر من مهلة التطبيق فالعميل يشوف فشل/طلب وهمي.
async function persistOrder(orderId) {
  if (!enabled || !pool) return false;
  const o = store.orders.find((x) => x.id === Number(orderId));
  if (!o) return false;
  const run = persistChain.then(async () => {
    try {
      await pool.query(
        'INSERT INTO orders (id,shop_id,customer_user_id,shop_name,shop_phone,type,delivery,customer_name,customer_phone,address,location_name,customer_lat,customer_lng,shop_lat,shop_lng,order_text,note,status,reject_reason,total,commission) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?) ON DUPLICATE KEY UPDATE shop_id=VALUES(shop_id),customer_user_id=VALUES(customer_user_id),shop_name=VALUES(shop_name),shop_phone=VALUES(shop_phone),type=VALUES(type),delivery=VALUES(delivery),customer_name=VALUES(customer_name),customer_phone=VALUES(customer_phone),address=VALUES(address),location_name=VALUES(location_name),customer_lat=VALUES(customer_lat),customer_lng=VALUES(customer_lng),shop_lat=VALUES(shop_lat),shop_lng=VALUES(shop_lng),order_text=VALUES(order_text),note=VALUES(note),status=VALUES(status),reject_reason=VALUES(reject_reason),total=VALUES(total),commission=VALUES(commission)',
        [o.id, o.shopId, o.customerUserId || null, o.shopName || '', o.shopPhone || '', o.type || 'order', o.delivery ? 1 : 0,
         o.customerName, o.customerPhone, o.address || '', o.locationName || '', o.customerLat ?? null, o.customerLng ?? null,
         o.shopLat ?? null, o.shopLng ?? null, o.text || '', o.note || '', o.status, o.rejectReason || null, o.total ?? null, o.commission || 0]);
      await pool.query('DELETE FROM order_items WHERE order_id=?', [o.id]);
      for (const item of o.items || []) {
        await pool.query(
          'INSERT INTO order_items (order_id,product_id,product_name,price,quantity,line_total,image_url) VALUES (?,?,?,?,?,?,?)',
          [o.id, item.productId, item.name, item.price, item.quantity, item.lineTotal, item.imageUrl || null]);
      }
      for (const n of store.notifications.filter((x) => x.orderId === o.id)) {
        await pool.query(
          'INSERT INTO notifications (id,user_id,phone,shop_id,order_id,type,title,body,status,read_at) VALUES (?,?,?,?,?,?,?,?,?,?) ON DUPLICATE KEY UPDATE user_id=VALUES(user_id),phone=VALUES(phone),shop_id=VALUES(shop_id),order_id=VALUES(order_id),type=VALUES(type),title=VALUES(title),body=VALUES(body),status=VALUES(status),read_at=VALUES(read_at)',
          [n.id, n.userId || null, n.phone || '', n.shopId || null, n.orderId || null, n.type, n.title, n.body, n.status || null, n.readAt ? new Date(n.readAt) : null]);
      }
      return true;
    } catch (e) {
      console.error('MySQL persistOrder failed:', e.message);
      return false;
    }
  });
  persistChain = run.catch(() => false);
  return run;
}

// حفظ مستخدم واحد بس (تسجيل/جوجل) بدل upsert لكل الجداول.
// الحفظ الكامل كان بيخلي الدخول والتسجيل 12-18 ثانية على TiDB.
async function persistUser(userId) {
  if (!enabled || !pool) return false;
  const u = auth.users.find((x) => x.id === Number(userId));
  if (!u) return false;
  const run = persistChain.then(async () => {
    try {
      await pool.query(
        'INSERT INTO users (id,name,phone,email,password_hash,password_salt,role,shop_id,google_id,is_active,seed_key) VALUES (?,?,?,?,?,?,?,?,?,?,?) ON DUPLICATE KEY UPDATE name=VALUES(name),phone=VALUES(phone),email=VALUES(email),password_hash=VALUES(password_hash),password_salt=VALUES(password_salt),role=VALUES(role),shop_id=VALUES(shop_id),google_id=VALUES(google_id),is_active=VALUES(is_active),seed_key=VALUES(seed_key)',
        [u.id, u.name, u.phone || null, u.email || null, u.passwordHash, u.salt, u.role, u.shopId || null, u.googleId || null, u.isActive === false ? 0 : 1, u.seedKey || null]);
      return true;
    } catch (e) {
      console.error('MySQL persistUser failed:', e.message);
      return false;
    }
  });
  persistChain = run.catch(() => false);
  return run;
}

// حفظ تقييم واحد بس بدل كل الجداول.
async function persistReview(reviewId) {
  if (!enabled || !pool) return false;
  const r = store.reviews.find((x) => x.id === Number(reviewId));
  if (!r) return false;
  const run = persistChain.then(async () => {
    try {
      await pool.query(
        'INSERT INTO reviews (id,shop_id,user_id,customer_name,stars,comment) VALUES (?,?,?,?,?,?) ON DUPLICATE KEY UPDATE shop_id=VALUES(shop_id),user_id=VALUES(user_id),customer_name=VALUES(customer_name),stars=VALUES(stars),comment=VALUES(comment)',
        [r.id, r.shopId, r.userId || null, r.customerName, r.stars, r.comment || '']);
      return true;
    } catch (e) {
      console.error('MySQL persistReview failed:', e.message);
      return false;
    }
  });
  persistChain = run.catch(() => false);
  return run;
}

async function persistNotifications() {
  if (!enabled || !pool) return false;
  try {
    for (const n of store.notifications) {
      await pool.query(
        'INSERT INTO notifications (id,user_id,phone,shop_id,order_id,type,title,body,status,read_at) VALUES (?,?,?,?,?,?,?,?,?,?) ON DUPLICATE KEY UPDATE read_at=VALUES(read_at)',
        [n.id, n.userId || null, n.phone || '', n.shopId || null, n.orderId || null, n.type, n.title, n.body, n.status || null, n.readAt ? new Date(n.readAt) : null]);
    }
    return true;
  } catch (e) {
    console.error('MySQL persistNotifications failed:', e.message);
    return false;
  }
}

async function refreshNotifications() {
  if (!enabled || !pool) return false;
  try {
    const [rows] = await pool.query('SELECT * FROM notifications ORDER BY id DESC');
    store.notifications.splice(0, store.notifications.length, ...(Array.isArray(rows) ? rows : []).map((n) => ({
      id: n.id, userId: n.user_id || null, phone: n.phone || '', shopId: n.shop_id || null,
      orderId: n.order_id || null, type: n.type, title: n.title, body: n.body || '',
      status: n.status || null, readAt: n.read_at ? new Date(n.read_at).toISOString() : null,
      createdAt: n.created_at ? new Date(n.created_at).toISOString() : undefined,
    })));
    if (store.setNextIds && Array.isArray(rows) && rows.length) {
      store.setNextIds({ notification: Math.max(...rows.map((n) => n.id)) + 1 });
    }
    return true;
  } catch (e) {
    console.error('MySQL refreshNotifications failed:', e.message);
    return false;
  }
}

async function persistOrderLocation(orderId) {
  if (!enabled || !pool) return false;
  const loc = store.locations[orderId];
  if (!loc) return false;
  try {
    await pool.query(
      'INSERT INTO order_locations (order_id,lat,lng) VALUES (?,?,?) ON DUPLICATE KEY UPDATE lat=VALUES(lat),lng=VALUES(lng)',
      [Number(orderId), loc.lat, loc.lng]);
    return true;
  } catch (e) {
    console.error('MySQL persistOrderLocation failed:', e.message);
    return false;
  }
}

// تحميل الطلبات بس قبل تغيير حالة: queryين بالتوازي بدل 8 جداول.
async function refreshOrders() {
  if (!enabled || !pool) return false;
  try {
    const [[items], [orders]] = await Promise.all([
      pool.query('SELECT * FROM order_items ORDER BY id'),
      pool.query('SELECT * FROM orders ORDER BY id DESC'),
    ]);
    if (!orders.length) return false;
    store.orders.splice(0, store.orders.length, ...orders.map((o) => ({
      id: o.id, shopId: o.shop_id, customerUserId: o.customer_user_id || null, shopName: o.shop_name || '', shopPhone: o.shop_phone || '',
      delivery: !!o.delivery, type: o.type || 'order',
      customerName: o.customer_name, customerPhone: o.customer_phone,
      address: o.address || '', locationName: o.location_name || '',
      customerLat: num(o.customer_lat), customerLng: num(o.customer_lng),
      shopLat: num(o.shop_lat), shopLng: num(o.shop_lng),
      text: o.order_text || '', note: o.note || '',
      items: [...new Map(items.filter((i) => i.order_id === o.id).map((i) => [i.product_id, {
        productId: i.product_id, name: i.product_name, price: Number(i.price),
        quantity: i.quantity, lineTotal: Number(i.line_total), imageUrl: i.image_url || (store.products.find((pr) => pr.id === i.product_id) || {}).imageUrl || null,
      }])).values()],
      status: o.status, rejectReason: o.reject_reason,
      total: num(o.total), commission: Number(o.commission || 0),
      createdAt: o.created_at ? new Date(o.created_at).toISOString() : undefined,
    })));
    return true;
  } catch (e) {
    console.error('MySQL refreshOrders failed:', e.message);
    return false;
  }
}

// كتابة التعديلات راجعة للقاعدة بعد أي عملية كتابة. من غير قاعدة: لا شيء.
async function persist() {
  if (!enabled || !pool) return false;
  // تسلسل الحفظ داخل نفس النسخة عشان كتابتين ما يتداخلوش.
  const run = persistChain.then(async () => {
    try {
      await upsertAll(pool);
      return true;
    } catch (e) {
      console.error('MySQL persist failed:', e.message);
      return false;
    }
  });
  persistChain = run.catch(() => false);
  return run;
}

// إعادة تحميل أحدث حالة من MySQL قبل كل طلب.
// ضروري على Vercel: كل نسخة serverless عندها ذاكرة لوحدها، ومن غير
// إعادة التحميل العميل يفضل شايف pending حتى لو صاحب المحل غيّر الحالة
// على نسخة تانية، وكتابة نسخة قديمة ممكن ترجع الحالة لورا.
async function refresh() {
  if (!enabled || !pool) return false;
  try {
    return await loadAll(pool);
  } catch (e) {
    console.error('MySQL refresh failed:', e.message);
    return false;
  }
}

// Middleware: تهيئة + إعادة تحميل أحدث حالة قبل كل طلب، وحفظ أي كتابة
// ناجحة وانتظار الحفظ قبل ما الرد يطلع (مش fire-and-forget بعد finish،
// لأن Vercel ممكن يجمد النسخة بعد الرد فالحفظ ما يكملش).
function middleware(req, res, next) {
  (async () => {
    await init();
    const path = String(req.url || '').split('?')[0];
    const statusMatch = req.method === 'PATCH' && path.match(/^\/api\/orders\/(\d+)\/status$/);
    const locationMatch = req.method === 'POST' && path.match(/^\/api\/orders\/(\d+)\/location$/);
    // قبول صاحب المحل: الطلبات بس، مش كل الجداول.
    if (statusMatch) await Promise.all([refreshOrders(), refreshNotifications()]);
    else if (locationMatch) await refreshOrders();
    else await refresh();
    if (req.method !== 'GET') {
      const originalJson = res.json.bind(res);
      let sent = false;
      res.json = (body) => {
        if (sent) return res;
        sent = true;
        const done = () => originalJson(body);
        if (res.statusCode < 400) {
          const createOrder = req.method === 'POST' && path === '/api/orders';
          // الدخول لا يغيّر أي بيانات: من غير حفظ خالص (كان upsert لكل
          // الجداول وبياخد 12-18 ثانية). التسجيل/جوجل: المستخدم بس.
          // التقييم: التقييم بس. قراءة الإشعارات: الإشعارات بس.
          const isLogin = req.method === 'POST' && path === '/api/auth/login';
          const isRegisterOrGoogle = req.method === 'POST' &&
            (path === '/api/auth/register' || path === '/api/auth/google');
          const isReview = req.method === 'POST' && /^\/api\/shops\/\d+\/reviews$/.test(path);
          const isNotificationRead = path.startsWith('/api/notifications');
          const save = isLogin ? Promise.resolve(true)
            : isRegisterOrGoogle ? persistUser(body && body.user && body.user.id)
            : isReview ? persistReview(body && body.id)
            : isNotificationRead ? persistNotifications()
            : statusMatch ? Promise.all([persistOrderStatus(statusMatch[1]), persistNotifications()]).then((r) => r.every(Boolean))
            : locationMatch ? persistOrderLocation(locationMatch[1])
            : createOrder ? persistOrder(body && body.id)
            : persist();
          save.then((ok) => {
            if (ok === false && enabled) {
              // ما نقولش «اتحفظ» لو MySQL رفضت الحفظ.
              res.statusCode = 503;
              return originalJson({ error: 'السيرفر ما قدرش يحفظ الطلب، جرّب تاني' });
            }
            return done();
          }, () => {
            if (!enabled) return done();
            res.statusCode = 503;
            return originalJson({ error: 'السيرفر ما قدرش يحفظ الطلب، جرّب تاني' });
          });
        } else {
          done();
        }
        return res;
      };
    }
    next();
  })().catch(() => next());
}

module.exports = {
  init, persist, persistUser, persistReview, persistOrder, persistOrderStatus, persistOrderLocation, persistNotifications, refresh, refreshOrders, refreshNotifications, middleware, CREATE_TABLES,
  get enabled() { return enabled; },
  _resetForTests() { pool = null; initPromise = null; enabled = false; persistChain = Promise.resolve(); },
};
