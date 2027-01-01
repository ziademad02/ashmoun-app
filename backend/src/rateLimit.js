const crypto = require('crypto');

// Rate limiter بسيط داخل الذاكرة لنقاط الدخول والتسجيل.
// على serverless كل instance لها عدادها، لكنه يوقف المحاولات السريعة
// المتكررة من نفس العميل، ويمكن استبداله لاحقًا بمخزن مشترك عند النمو.
function createRateLimiter({
  windowMs = 15 * 60 * 1000,
  max = 10,
  message = 'محاولات كتير، استنى شوية وجرّب تاني',
  keyGenerator,
} = {}) {
  const buckets = new Map();

  const defaultKey = (req) => {
    const ip = req.ip || req.socket?.remoteAddress || 'unknown';
    const identifier = String(
      req.body?.identifier || req.body?.phone || req.body?.email || '',
    ).trim().toLowerCase();
    // لا نخزن رقم الموبايل/الإيميل نفسه في مفتاح العداد.
    const idHash = identifier
      ? crypto.createHash('sha256').update(identifier).digest('hex').slice(0, 16)
      : 'anonymous';
    return `${ip}:${idHash}`;
  };

  function middleware(req, res, next) {
    const now = Date.now();
    const key = keyGenerator ? keyGenerator(req) : defaultKey(req);
    let bucket = buckets.get(key);
    if (!bucket || bucket.resetAt <= now) {
      bucket = { count: 0, resetAt: now + windowMs };
      buckets.set(key, bucket);
    }
    bucket.count += 1;

    // تنظيف خفيف حتى لا تكبر الذاكرة مع مفاتيح منتهية.
    if (buckets.size > 5000) {
      for (const [k, v] of buckets) if (v.resetAt <= now) buckets.delete(k);
    }

    const remaining = Math.max(0, max - bucket.count);
    const retryAfter = Math.max(1, Math.ceil((bucket.resetAt - now) / 1000));
    res.set('RateLimit-Limit', String(max));
    res.set('RateLimit-Remaining', String(remaining));
    res.set('RateLimit-Reset', String(retryAfter));

    if (bucket.count > max) {
      res.set('Retry-After', String(retryAfter));
      return res.status(429).json({ error: message });
    }
    return next();
  }

  middleware.reset = () => buckets.clear();
  middleware.buckets = buckets;
  return middleware;
}

module.exports = { createRateLimiter };
