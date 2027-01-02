// Server-driven UI: السيرفر يقرر الثيم والبانر والألوان والزينة،
// والتطبيق يعرضها من غير تحديث APK. الافتراضي بسيط وعادي دائمًا؛
// التلقائي (كريسماس/رمضان/عيد حسب التاريخ) اختيار صريح من الإدارة.
const MODES = ['normal', 'auto', 'christmas', 'ramadan', 'eid'];
let mode = 'normal';

const THEMES = {
  normal: {
    id: 'normal', name: 'العادي',
    colors: { primary: '#0B6B45', deep: '#06402B', accent: '#C79A3B', background: '#FBF6EA', surface: '#FFFFFF', soft: '#DFF0E4' },
    banner: { badge: 'أشمون في جيبك', title: 'محلات وخدمات أشمون في مكان واحد', subtitle: 'اطلب وتابع طلبك لحد باب البيت', action: 'اطلب دلوقتي' },
    decorations: [], pattern: 'none', animation: null,
  },
  christmas: {
    id: 'christmas', name: 'الكريسماس',
    colors: { primary: '#A61C1C', deep: '#14532D', accent: '#D4AF37', background: '#FFF8EE', surface: '#FFFFFF', soft: '#FDE8E8' },
    banner: { badge: 'موسم الأعياد', title: 'عيد ميلاد مجيد', subtitle: 'طلباتك وخدمات أشمون توصلك لحد البيت في الأعياد', action: 'اطلب دلوقتي' },
    decorations: ['snow', 'tree', 'star', 'gift', 'lights'],
    pattern: 'snowfall',
    animation: {
      heroUrl: 'https://assets-v2.lottiefiles.com/a/f6ff8ae4-1166-11ee-96a3-2702a3b4416e/Us0VrJPkUT.json',
      overlayUrl: null,
      sourceUrl: 'https://lottiefiles.com/free-animation/christmas-tree-t7sATvM27r',
      author: 'Tomislav', license: 'Lottie Simple License',
    },
  },
  ramadan: {
    id: 'ramadan', name: 'رمضان',
    colors: { primary: '#0F766E', deep: '#172554', accent: '#D4A017', background: '#FFF9E9', surface: '#FFFFFF', soft: '#E0F2F1' },
    banner: { badge: 'رمضان كريم', title: 'رمضان كريم من أشمون في جيبك', subtitle: 'فطارك وسحورك وحاجتك توصلك لحد باب البيت', action: 'اطلب دلوقتي' },
    decorations: ['crescent', 'lantern', 'star', 'hanging-lanterns'],
    pattern: 'lanterns',
    animation: {
      heroUrl: 'https://assets-v2.lottiefiles.com/a/5af7aa28-9a0f-40a3-bbae-cd6b71267eca/pVWVKo1DGh.json',
      overlayUrl: 'https://assets-v2.lottiefiles.com/a/e5ba4b71-7af1-44bc-8487-5aff49df4be0/kJc7y9uZhG.json',
      sourceUrl: 'https://lottiefiles.com/free-animation/ramadan-lantern-swinging-with-candle-glow-pVWVKo1DGh',
      author: 'Ashraf Ainia', license: 'Lottie Simple License',
    },
  },
  eid: {
    id: 'eid', name: 'العيد',
    colors: { primary: '#047857', deep: '#123524', accent: '#E8B84B', background: '#FFF8E8', surface: '#FFFFFF', soft: '#DDF3E4' },
    banner: { badge: 'عيد مبارك', title: 'عيد سعيد من أشمون في جيبك', subtitle: 'حلويات العيد وطلباتك وخدمات أشمون توصلك لحد البيت', action: 'اطلب دلوقتي' },
    decorations: ['crescent', 'star', 'confetti', 'fireworks'],
    pattern: 'confetti',
    animation: {
      heroUrl: 'https://assets-v2.lottiefiles.com/a/fd98aa48-1189-11ee-9775-b757c5dffc02/cWjbxunYrE.json',
      overlayUrl: 'https://assets-v2.lottiefiles.com/a/cdf5db66-116c-11ee-95fa-b3513980c3e9/N5xQRcxE6a.json',
      sourceUrl: 'https://lottiefiles.com/free-animation/eid-mubarak-MmMivrqoqi',
      author: 'Abdul Latif / LottieFiles', license: 'Lottie Simple License',
    },
  },
};

// توقيت القاهرة (نفس قاعدة المحلات: +2، وصيفي +3 آخر جمعة أبريل
// لآخر خميس أكتوبر) عشان حدود الموسم تبقى بتاريخ مصر مش السيرفر.
function cairoParts(date = new Date()) {
  const year = date.getUTCFullYear();
  const lastWeekday = (month, weekday) => {
    const d = new Date(Date.UTC(year, month + 1, 0));
    while (d.getUTCDay() !== weekday) d.setUTCDate(d.getUTCDate() - 1);
    return d.getUTCDate();
  };
  const dstStart = Date.UTC(year, 3, lastWeekday(3, 5) - 1, 22, 0);
  const dstEnd = Date.UTC(year, 9, lastWeekday(9, 4), 21, 0);
  const offset = date.getTime() >= dstStart && date.getTime() < dstEnd ? 3 : 2;
  const shifted = new Date(date.getTime() + offset * 3600000);
  return { year: shifted.getUTCFullYear(), month: shifted.getUTCMonth() + 1, day: shifted.getUTCDate() };
}

// تحويل ميلادي لهجري حسابيًا (تقويم جدولي) من غير اعتماد على Intl،
// اللي رجّع نتائج غلط على Vercel قبل كده. ممكن يفرق يوم عن الرؤية،
// وعشان كده الإدارة تقدر تفرض رمضان يدويًا في أي لحظة.
function hijriFromGregorian({ year, month, day }) {
  const a = Math.floor((14 - month) / 12);
  const y = year + 4800 - a;
  const m = month + 12 * a - 3;
  const jdn = day + Math.floor((153 * m + 2) / 5) + 365 * y +
    Math.floor(y / 4) - Math.floor(y / 100) + Math.floor(y / 400) - 32045;
  let l = jdn - 1948440 + 10632;
  const n = Math.floor((l - 1) / 10631);
  l = l - 10631 * n + 354;
  const j = (Math.floor((10985 - l) / 5316) * Math.floor((50 * l) / 17719)) +
    (Math.floor(l / 5670) * Math.floor((43 * l) / 15238));
  l = l - Math.floor((30 - j) / 15) * Math.floor((17719 * j) / 50) -
    Math.floor(j / 16) * Math.floor((15238 * j) / 43) + 29;
  const hMonth = Math.floor((24 * l) / 709);
  const hDay = l - Math.floor((709 * hMonth) / 24);
  const hYear = 30 * n + j - 30;
  return { year: hYear, month: hMonth, day: hDay };
}

function autoThemeFor(date = new Date()) {
  const p = cairoParts(date);
  // موسم الكريسماس في مصر: من 20 ديسمبر لعيد الميلاد القبطي 7 يناير.
  if ((p.month === 12 && p.day >= 20) || (p.month === 1 && p.day <= 7)) return 'christmas';
  const h = hijriFromGregorian(p);
  // العيد: الفطر 1-3 شوال، والأضحى 10-13 ذي الحجة.
  if ((h.month === 10 && h.day <= 3) || (h.month === 12 && h.day >= 10 && h.day <= 13)) return 'eid';
  // رمضان كله + آخر أسبوع من شعبان (داخلين على رمضان).
  if (h.month === 9 || (h.month === 8 && h.day >= 24)) return 'ramadan';
  return 'normal';
}

function resolve(date = new Date()) {
  const effective = mode === 'auto' ? autoThemeFor(date) : mode;
  const p = cairoParts(date);
  const pad = (n) => String(n).padStart(2, '0');
  return {
    mode,
    theme: effective,
    source: mode === 'auto' ? 'auto' : (mode === 'normal' ? 'default' : 'admin'),
    date: `${p.year}-${pad(p.month)}-${pad(p.day)}`,
    ...structuredClone(THEMES[effective]),
    id: effective,
  };
}

function setMode(value) {
  const next = String(value || '').trim().toLowerCase();
  if (!MODES.includes(next)) {
    const e = new Error('اختار شكل التطبيق: عادي أو تلقائي أو كريسماس أو رمضان أو العيد');
    e.status = 400; throw e;
  }
  mode = next;
  return resolve();
}

module.exports = {
  MODES, THEMES, cairoParts, hijriFromGregorian, autoThemeFor, resolve, setMode,
  get mode() { return mode; },
  // للتحميل من قاعدة البيانات من غير ما قيمة غلط توقع السيرفر.
  restore(value) { if (MODES.includes(String(value || '').trim().toLowerCase())) mode = String(value).trim().toLowerCase(); },
  _resetForTests() { mode = 'normal'; },
};
