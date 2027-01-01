// حدود توصيل مدينة أشمون، نفس مضلع الباك إند بالضبط.
// النقطة على الحد تعتبر داخل.
const ashmounBoundary = <(double, double)>[
  (30.3200, 30.9700),
  (30.3180, 30.9900),
  (30.3100, 31.0020),
  (30.2980, 31.0040),
  (30.2860, 30.9980),
  (30.2800, 30.9840),
  (30.2840, 30.9680),
  (30.2960, 30.9600),
  (30.3100, 30.9620),
];

bool _onSegment(double lat, double lng, (double, double) a, (double, double) b) {
  final cross = (lng - a.$2) * (b.$1 - a.$1) - (lat - a.$1) * (b.$2 - a.$2);
  if (cross.abs() > 1e-10) return false;
  final dot = (lat - a.$1) * (lat - b.$1) + (lng - a.$2) * (lng - b.$2);
  return dot <= 1e-10;
}

bool isInsideAshmoun(double? lat, double? lng) {
  if (lat == null || lng == null || (lat == 0 && lng == 0)) return false;
  var inside = false;
  for (var i = 0, j = ashmounBoundary.length - 1;
      i < ashmounBoundary.length;
      j = i++) {
    final a = ashmounBoundary[i];
    final b = ashmounBoundary[j];
    if (_onSegment(lat, lng, a, b)) return true;
    final intersects = (a.$1 > lat) != (b.$1 > lat) &&
        lng < ((b.$2 - a.$2) * (lat - a.$1)) / (b.$1 - a.$1) + a.$2;
    if (intersects) inside = !inside;
  }
  return inside;
}

String? ashmounLocationError(double? lat, double? lng) {
  if (lat == null || lng == null) {
    return 'حدد موقع التوصيل على الخريطة الأول، لازم نتأكد إنه داخل أشمون';
  }
  if (!isInsideAshmoun(lat, lng)) {
    return 'الموقع ده برّه أشمون، والتوصيل داخل مدينة أشمون بس. حرّك النقطة لمكانك داخل أشمون';
  }
  return null;
}
