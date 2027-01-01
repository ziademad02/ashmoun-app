// حدود توصيل مدينة أشمون (مضلع تقريبي للمدينة وأطرافها القريبة).
// النقطة على الحد نفسه تعتبر داخل. لو التوصيل اتوسع لقرى المركز
// بعدين، وسّع المضلع ده بس وكل الفحوصات هتتحدث معاه.
const ASHMOUN_BOUNDARY = [
  [30.3200, 30.9700],
  [30.3180, 30.9900],
  [30.3100, 31.0020],
  [30.2980, 31.0040],
  [30.2860, 30.9980],
  [30.2800, 30.9840],
  [30.2840, 30.9680],
  [30.2960, 30.9600],
  [30.3100, 30.9620],
];

function validCoordinates(lat, lng) {
  const la = Number(lat);
  const ln = Number(lng);
  return lat != null && lng != null && lat !== '' && lng !== '' &&
    Number.isFinite(la) && Number.isFinite(ln) &&
    la >= -90 && la <= 90 && ln >= -180 && ln <= 180 &&
    !(la === 0 && ln === 0);
}

function pointOnSegment(lat, lng, a, b) {
  const [y1, x1] = a;
  const [y2, x2] = b;
  const cross = (lng - x1) * (y2 - y1) - (lat - y1) * (x2 - x1);
  if (Math.abs(cross) > 1e-10) return false;
  const dot = (lat - y1) * (lat - y2) + (lng - x1) * (lng - x2);
  return dot <= 1e-10;
}

function isInsideAshmoun(lat, lng) {
  if (!validCoordinates(lat, lng)) return false;
  const y = Number(lat);
  const x = Number(lng);
  let inside = false;
  for (let i = 0, j = ASHMOUN_BOUNDARY.length - 1;
       i < ASHMOUN_BOUNDARY.length; j = i++) {
    const a = ASHMOUN_BOUNDARY[i];
    const b = ASHMOUN_BOUNDARY[j];
    if (pointOnSegment(y, x, a, b)) return true;
    const [yi, xi] = a;
    const [yj, xj] = b;
    const intersects = (yi > y) !== (yj > y) &&
      x < ((xj - xi) * (y - yi)) / (yj - yi) + xi;
    if (intersects) inside = !inside;
  }
  return inside;
}

function assertInsideAshmoun(lat, lng) {
  if (!validCoordinates(lat, lng)) {
    const err = new Error('حدد موقع التوصيل على الخريطة الأول، لازم نتأكد إنه داخل أشمون');
    err.status = 400;
    err.code = 'LOCATION_REQUIRED';
    throw err;
  }
  if (!isInsideAshmoun(lat, lng)) {
    const err = new Error('الموقع ده برّه أشمون، والتوصيل داخل مدينة أشمون بس. حرّك النقطة لمكانك داخل أشمون');
    err.status = 422;
    err.code = 'OUTSIDE_ASHMOUN';
    throw err;
  }
  return true;
}

module.exports = {
  ASHMOUN_BOUNDARY,
  validCoordinates,
  isInsideAshmoun,
  assertInsideAshmoun,
};
