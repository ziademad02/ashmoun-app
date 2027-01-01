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
          'رفضت صلاحية الموقع، فمش هنقدر نحدد مكانك تلقائيًا. تقدر توافق عليها، أو تحدد مكانك بالضغط على الخريطة، أو تكتب العنوان بس.',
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
        'مش قادرين نحدد موقعك دلوقتي. جرّب تاني، أو حدد مكانك بالضغط على الخريطة، أو اكتب العنوان بس.',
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

  // تركيب عنوان دقيق من أجزاء Nominatim: رقم/شارع، مكان معروف،
  // حي/منطقة، مدينة، ومحافظة بس لو العنوان قصير. لو مفيش غير
  // المحافظة بنستخدم display_name الكامل بدل «محافظة كذا» لوحدها.
  static String composePlaceName(
      Map<String, dynamic> data, LatLng point) {
    final addr = (data['address'] as Map?)?.cast<String, dynamic>() ?? {};
    String part(List<String> keys) {
      for (final k in keys) {
        final v = addr[k]?.toString().trim() ?? '';
        if (v.isNotEmpty) return v;
      }
      return '';
    }

    final house = part(['house_number']);
    final road = part(
        ['road', 'pedestrian', 'footway', 'path', 'residential', 'cycleway']);
    final street = [house, road].where((e) => e.isNotEmpty).join(' ');
    final place = part([
      'amenity', 'building', 'shop', 'tourism', 'leisure', 'office',
      'industrial', 'commercial', 'retail',
    ]);
    final named = data['name']?.toString().trim() ?? '';
    final area = part([
      'neighbourhood', 'suburb', 'quarter', 'city_district', 'district',
      'borough', 'residential', 'allotments', 'village', 'hamlet',
    ]);
    final city = part(['city', 'town', 'municipality', 'county']);
    final state = part(['state', 'state_district', 'region']);

    final parts = <String>[
      street,
      if (place.isNotEmpty && place != road) place,
      if (named.isNotEmpty && named != road && named != place) named,
      area,
      city,
    ].where((e) => e.isNotEmpty).toSet().toList();

    // عنوان فيه شارع أو حي أو مدينة: نضيف المحافظة في الآخر بس لو قصير.
    if (parts.isNotEmpty && (street.isNotEmpty || area.isNotEmpty)) {
      if (state.isNotEmpty && parts.length < 3) parts.add(state);
      return parts.join('، ');
    }
    if (parts.length >= 2) return parts.join('، ');

    // مفيش غير مدينة/محافظة: display_name فيه تفاصيل أكتر غالبًا.
    final display = data['display_name']?.toString().trim() ?? '';
    if (display.isNotEmpty) {
      final segments = display
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toSet()
          .take(4)
          .toList();
      if (segments.length > 1) return segments.join('، ');
      // اسم عام لوحده (محافظة/بلد) مش عنوان؛ نضيف نقطة GPS الدقيقة.
      return '$display، نقطة التوصيل: ${coordsLabel(point)}';
    }
    if (parts.isNotEmpty) {
      return '${parts.join('، ')}، نقطة التوصيل: ${coordsLabel(point)}';
    }
    return coordsLabel(point);
  }

  // اسم المكان الدقيق من إحداثيات GPS عبر OpenStreetMap Nominatim.
  // zoom=18 + addressdetails عشان الشارع والحي، مش المحافظة بس.
  // لو فشل أو اتأخر بيرجع الإحداثيات عشان الطلب ما يقفش أبدًا.
  static Future<String> resolvePlaceName(LatLng point) async {
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
        'format': 'jsonv2',
        'lat': '${point.latitude}',
        'lon': '${point.longitude}',
        'zoom': '18',
        'addressdetails': '1',
        'namedetails': '1',
        'accept-language': 'ar',
      });
      final r = await http.get(uri, headers: const {
        'User-Agent': 'AshmounInYourPocket/1.0 (com.ashmoun.app)',
        'Accept-Language': 'ar',
      }).timeout(const Duration(seconds: 6));
      if (r.statusCode != 200) return coordsLabel(point);
      final data =
          jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      return composePlaceName(data, point);
    } catch (_) {
      return coordsLabel(point);
    }
  }

  static Future<bool> openAppSettings() => Geolocator.openAppSettings();
  static Future<bool> openLocationSettings() =>
      Geolocator.openLocationSettings();
}
