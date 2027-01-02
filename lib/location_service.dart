import 'dart:async';
import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

// نتيجة تحديد الموقع: نجاح بإحداثيات ودقة بالمتر، أو سبب واضح بالعربي.
class LocationResult {
  final LatLng? point;
  // اسم المكان/العنوان الدقيق من OpenStreetMap، أو إحداثيات لو الاسم مجاش.
  final String? placeName;
  // دقة GPS بالمتر (أصغر = أدق).
  final double? accuracy;
  final String? error;
  final bool canOpenSettings;
  final bool serviceDisabled;
  const LocationResult.ok(this.point, {this.placeName, this.accuracy})
      : error = null,
        canOpenSettings = false,
        serviceDisabled = false;
  const LocationResult.fail(this.error,
      {this.canOpenSettings = false, this.serviceDisabled = false})
      : point = null,
        placeName = null,
        accuracy = null;
  bool get ok => point != null;
}

// GPS بصلاحياته كاملة:
// 1) التأكد إن خدمة الموقع شغالة في الموبايل.
// 2) طلب صلاحية الموقع لو لسه ما اتطلبتش.
// 3) لو اترفضت نهائيًا نوضح للمستخدم يفتح الإعدادات أو يختار من الخريطة.
// صلاحيات أندرويد في android/app/src/main/AndroidManifest.xml:
// ACCESS_FINE_LOCATION + ACCESS_COARSE_LOCATION.
class LocationService {
  static Future<LocationResult> currentPosition() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        return const LocationResult.fail(
          'خدمة الموقع (GPS) مقفولة في موبايلك. شغّلها من الإعدادات، أو حدد مكانك بالضغط على الخريطة.',
          serviceDisabled: true,
        );
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        return const LocationResult.fail(
          'رفضت صلاحية الموقع، فمش هنقدر نحدد مكانك تلقائيًا. تقدر توافق عليها، أو تحدد مكانك بالضغط على الخريطة.',
        );
      }
      if (permission == LocationPermission.deniedForever) {
        return const LocationResult.fail(
          'صلاحية الموقع مرفوضة نهائيًا من إعدادات الموبايل. افتح إعدادات التطبيق وفعّل «الموقع»، أو حدد مكانك بالضغط على الخريطة.',
          canOpenSettings: true,
        );
      }
      final pos = await _precisePosition();
      final point = LatLng(pos.latitude, pos.longitude);
      return LocationResult.ok(point,
          placeName: await resolvePlaceName(point), accuracy: pos.accuracy);
    } catch (_) {
      return const LocationResult.fail(
        'مش قادرين نحدد موقعك دلوقتي. جرّب تاني، أو حدد مكانك بالضغط على الخريطة.',
      );
    }
  }

  // أدق قراءة ممكنة: نسمع GPS لحد ما الدقة تبقى 25 متر أو أقل،
  // أو 12 ثانية وناخد أفضل قراءة وصلت. قراءة واحدة سريعة غالبًا
  // بتكون من الشبكة ودقتها مئات الأمتار فالعنوان يطلع محافظة بس.
  static Future<Position> _precisePosition() async {
    Position? best;
    try {
      final stream = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.bestForNavigation,
          distanceFilter: 0,
        ),
      );
      await for (final pos in stream.timeout(const Duration(seconds: 12))) {
        if (best == null || pos.accuracy < best.accuracy) best = pos;
        if (pos.accuracy <= 25) break;
      }
    } catch (_) {
      // timeout أو خطأ stream: نكمل بأفضل قراءة أو قراءة مباشرة.
    }
    if (best != null) return best;
    return Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.bestForNavigation,
      timeLimit: const Duration(seconds: 12),
    );
  }

  // إحداثيات كنص بديل لو اسم المكان مجاش من الخريطة.
  static String coordsLabel(LatLng point) =>
      '${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}';

  // تركيب عنوان دقيق من أجزاء Nominatim: شارع، منطقة، أشمون.
  // ممنوع يرجع «محافظة المنوفية» لوحدها؛ المحافظة والبلد بيتحذفوا،
  // ولو مفيش شارع بناخد المنطقة/المدينة من display_name ونضيف أشمون.
  static String composePlaceName(
      Map<String, dynamic> data, LatLng point) {
    final addr = (data['address'] as Map?)?.cast<String, dynamic>() ?? {};
    String part(List<String> keys) {
      for (final k in keys) {
        final v = addr[k]?.toString().trim() ?? '';
        if (v.isNotEmpty && !_isGenericPlace(v)) return v;
      }
      return '';
    }

    final house = part(['house_number']);
    final road = part([
      'road', 'pedestrian', 'footway', 'path', 'residential', 'cycleway',
      'service', 'track',
    ]);
    final street = [house, road].where((e) => e.isNotEmpty).join(' ');
    final place = part([
      'amenity', 'building', 'shop', 'tourism', 'leisure', 'office',
      'industrial', 'commercial', 'retail',
    ]);
    final namedetails =
        (data['namedetails'] as Map?)?.cast<String, dynamic>() ?? {};
    var named = namedetails['name:ar']?.toString().trim() ?? '';
    if (named.isEmpty) named = data['name']?.toString().trim() ?? '';
    if (_isGenericPlace(named)) named = '';
    final area = part([
      'neighbourhood', 'suburb', 'quarter', 'city_district', 'district',
      'borough', 'allotments', 'village', 'hamlet', 'residential',
    ]);
    var city = part(['city', 'town', 'municipality']);
    if (city.isEmpty) {
      final county = part(['county']);
      if (county.contains('أشمون')) city = 'أشمون';
    }

    final parts = <String>[];
    void add(String value) {
      final clean = value.trim();
      if (clean.isEmpty || _isGenericPlace(clean)) return;
      if (parts.any((e) => e == clean || e.contains(clean) || clean.contains(e))) {
        return;
      }
      parts.add(clean);
    }

    add(street);
    if (place != road) add(place);
    if (named != road && named != place) add(named);
    add(area);
    add(city);

    if (parts.length < 2) {
      final display = data['display_name']?.toString().trim() ?? '';
      for (final segment in display.split(RegExp(r'[,،]'))) {
        final clean = segment.trim();
        if (clean.isEmpty || _isGenericPlace(clean)) continue;
        if (RegExp(r'^\d{4,}$').hasMatch(clean)) continue; // postcode
        add(clean);
        if (parts.length >= 3) break;
      }
    }

    if (!parts.any((e) => e.contains('أشمون'))) parts.add('أشمون');
    // لو كل اللي عرفناه «أشمون» بس، دي مش معلومة كفاية للعنوان؛
    // العميل يقدر يعدل الخانة ويكتب الشارع/علامة مميزة.
    return parts.take(3).join('، ');
  }

  static bool _isGenericPlace(String value) {
    final clean = value.trim();
    return clean.isEmpty ||
        clean == 'مصر' ||
        clean == 'Egypt' ||
        clean == 'المنوفية' ||
        clean == 'محافظة المنوفية' ||
        clean == 'Menofia Governorate' ||
        clean == 'Monufia Governorate';
  }

  static bool _isVaguePlaceName(String name) => !isDetailedAddress(name);

  // عنوان ينفع الدليفري يوصل بيه: شارع/منطقة/علامة، مش مدينة بس.
  static bool isDetailedAddress(String? value) {
    final normalized = (value ?? '')
        .trim()
        .replaceAll(RegExp(r'[أإآ]'), 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll(RegExp(r'[،,؛;.\-_/()]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    const vague = {
      '', 'اشمون', 'مدينه اشمون', 'مركز اشمون', 'محافظه المنوفيه',
      'المنوفيه', 'مصر', 'موقعك المحدد في اشمون',
      'موقع العميل المحدد في اشمون',
      'موقع العميل المحدد على الخريطه في اشمون',
    };
    if (vague.contains(normalized)) return false;
    final detail = normalized
        .split(' ')
        .where((w) =>
            !{'اشمون', 'المنوفيه', 'محافظه', 'مصر', 'مركز', 'مدينه'}.contains(w))
        .join(' ')
        .replaceAll(RegExp(r'[\d\s]'), '');
    return detail.length >= 3;
  }

  // أقرب شارع مسمى من OpenStreetMap لو Nominatim رجع المدينة بس.
  static String? nearestRoadName(Map<String, dynamic> data, LatLng point) {
    String? bestName;
    var bestDistance = double.infinity;
    for (final raw in (data['elements'] as List? ?? const [])) {
      if (raw is! Map) continue;
      final element = raw.cast<String, dynamic>();
      final tags = (element['tags'] as Map?)?.cast<String, dynamic>() ?? {};
      final name = (tags['name:ar'] ?? tags['name'] ?? '').toString().trim();
      if (!isDetailedAddress(name)) continue;
      final center = (element['center'] as Map?)?.cast<String, dynamic>();
      final lat = (center?['lat'] as num?)?.toDouble() ??
          (element['lat'] as num?)?.toDouble();
      final lng = (center?['lon'] as num?)?.toDouble() ??
          (element['lon'] as num?)?.toDouble();
      if (lat == null || lng == null) continue;
      final dLat = lat - point.latitude;
      final dLng = lng - point.longitude;
      final distance = dLat * dLat + dLng * dLng;
      if (distance < bestDistance) {
        bestDistance = distance;
        bestName = name;
      }
    }
    if (bestName == null) return null;
    return bestName.contains('أشمون') || bestName.contains('اشمون')
        ? bestName
        : '$bestName، أشمون';
  }

  // اسم المكان الدقيق من إحداثيات GPS عبر OpenStreetMap Nominatim.
  // zoom=18 للشارع، ولو رجع اسم عام بنجرب zoom=16 للمنطقة.
  static Future<String> resolvePlaceName(LatLng point) async {
    for (final zoom in [18, 16]) {
      try {
        final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
          'format': 'jsonv2',
          'lat': '${point.latitude}',
          'lon': '${point.longitude}',
          'zoom': '$zoom',
          'addressdetails': '1',
          'namedetails': '1',
          'extratags': '1',
          'accept-language': 'ar',
        });
        final r = await http.get(uri, headers: const {
          'User-Agent': 'AshmounInYourPocket/1.0 (com.ashmoun.app)',
          'Accept-Language': 'ar',
        }).timeout(const Duration(seconds: 6));
        if (r.statusCode != 200) continue;
        final data =
            jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
        final name = composePlaceName(data, point);
        if (!_isVaguePlaceName(name)) return name;
      } catch (_) {
        continue;
      }
    }
    // Nominatim ساعات يرجع «أشمون» بس. نجرب أقرب شارع مسمى حوالين
    // النقطة من OpenStreetMap قبل ما نطلب من العميل يكتب العنوان بنفسه.
    try {
      final query = '[out:json][timeout:5];'
          'way["highway"]["name"](around:300,${point.latitude},${point.longitude});'
          'out tags center 20;';
      final r = await http
          .post(Uri.https('overpass-api.de', '/api/interpreter'),
              headers: const {
                'User-Agent': 'AshmounInYourPocket/1.0 (com.ashmoun.app)',
                'Content-Type': 'application/x-www-form-urlencoded',
              },
              body: {'data': query})
          .timeout(const Duration(seconds: 8));
      if (r.statusCode == 200) {
        final data =
            jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
        final road = nearestRoadName(data, point);
        if (road != null) return road;
      }
    } catch (_) {
      // العميل يقدر يكتب الشارع/علامة مميزة في خانة العنوان.
    }
    return 'أشمون';
  }

  static Future<bool> openAppSettings() => Geolocator.openAppSettings();
  static Future<bool> openLocationSettings() =>
      Geolocator.openLocationSettings();
}
