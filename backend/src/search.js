// بحث عربي ذكي: العميل يكتب زي ما بينطق ويلاقي الحاجة على طول.
// بنوحّد الحروف: ة/ه، ي/ى، أإآ/ا، ؤ/و، ئ/ي، نشيل التشكيل والتطويل،
// والأرقام العربية ٠١٢٣ تبقى 0123.
function normalizeArabic(value) {
  return String(value || '')
    .toLowerCase()
    .replace(/[٠-٩]/g, (d) => String('٠١٢٣٤٥٦٧٨٩'.indexOf(d)))
    .replace(/[ً-ٰٟ]/g, '')
    .replace(/ـ/g, '')
    .replace(/[أإآٱ]/g, 'ا')
    .replace(/ة/g, 'ه')
    .replace(/ى/g, 'ي')
    .replace(/ؤ/g, 'و')
    .replace(/ئ/g, 'ي')
    .replace(/[^a-z0-9؀-ۿ\s]/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

// درجة تطابق: بداية الاسم أقوى، وبعدها كلمة تبدأ بالبحث، وبعدها وجوده في النص.
// كل كلمة في البحث لازم تظهر (بأي ترتيب) عشان «كيلو سكر» تلاقي «سكر 1 كيلو».
function matchScore(query, text) {
  const q = normalizeArabic(query);
  const t = normalizeArabic(text);
  if (!q || !t) return 0;
  if (t === q) return 100;
  if (t.startsWith(q)) return 90;
  const words = t.split(' ');
  if (words.some((w) => w.startsWith(q))) return 80;
  if (t.includes(q)) return 70;
  const qWords = q.split(' ').filter(Boolean);
  if (qWords.length > 1 && qWords.every((w) => t.includes(w))) return 60;
  if (qWords.some((w) => w.length >= 2 && words.some((x) => x.startsWith(w)))) return 40;
  return 0;
}

// بحث واحد يرجّع منتجات من كل المحلات + المحلات نفسها، الأقرب الأول.
// منتج التوصيل ييجي قبل منتج الدليل، والمحل المفتوح قبل المقفول.
function searchAll(store, query, limit = 30) {
  const q = String(query || '').trim();
  if (normalizeArabic(q).length < 1) return { query: q, products: [], shops: [] };
  const shopById = new Map(store.shops.map((s) => [s.id, s]));
  const products = store.products
    .map((p) => {
      const shop = shopById.get(p.shopId);
      if (!shop) return null;
      const score = Math.max(
        matchScore(q, p.name),
        matchScore(q, shop.name) ? matchScore(q, shop.name) - 25 : 0,
      );
      if (!score) return null;
      const rated = store.shopWithRating(shop);
      return {
        ...p,
        shopName: shop.name,
        shopArea: shop.area || '',
        shopImageUrl: shop.imageUrl || null,
        delivery: rated.delivery,
        isOpen: rated.openNow !== false,
        openNow: rated.openNow !== false,
        hoursLabel: rated.hoursLabel || '',
        rating: rated.rating,
        _score: score + (rated.delivery ? 5 : 0) + (rated.openNow !== false ? 3 : 0),
      };
    })
    .filter(Boolean)
    .sort((a, b) => b._score - a._score || a.price - b.price)
    .slice(0, limit)
    .map(({ _score, ...rest }) => rest);
  const shops = store.listShops({})
    .map((s) => ({
      ...s,
      _score: Math.max(
        matchScore(q, s.name),
        matchScore(q, s.description) ? matchScore(q, s.description) - 20 : 0,
        matchScore(q, s.area) ? matchScore(q, s.area) - 30 : 0,
      ),
    }))
    .filter((s) => s._score > 0)
    .sort((a, b) => b._score - a._score || b.rating - a.rating)
    .slice(0, 10)
    .map(({ _score, ...rest }) => rest);
  return { query: q, products, shops };
}

module.exports = { normalizeArabic, matchScore, searchAll };
