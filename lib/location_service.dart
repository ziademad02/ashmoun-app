import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

// نتيجة تحديد الموقع: نجاح بإحداثيات، أو سبب واضح بالعربي للمستخدم.
class LocationResult {
  final LatLng? point;
  // اسم المكان/العنوان من OpenStreetMap، أو إحداثيات لو الاسم مجاش.
  final String? placeName;
  final String? error;
  final bool canOpenSettings;
  final bool serviceDisabled;
  const LocationResult.ok(this.point, {this.placeName})
      : error = null,
        canOpenSettings = false,
        serviceDisabled = false;
  const LocationResult.fail(this.error,
      {this.canOpenSettings = false, this.serviceDisabled = false})
      : point = null,
        placeName = null;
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
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
      final point = LatLng(pos.latitude, pos.longitude);
      return LocationResult.ok(point,
          placeName: await resolvePlaceName(point));
    } catch (_) {
      return const LocationResult.fail(
        'مش قادرين نحدد موقعك دلوقتي. جرّب تاني، أو حدد مكانك بالضغط على الخريطة، أو اكتب العنوان بس.',
      );
    }
  }

  // إحداثيات كنص بديل لو اسم المكان مجاش من الخريطة.
  static String coordsLabel(LatLng point) =>
      '${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}';

  // اسم المكان من إحداثيات GPS عبر OpenStreetMap Nominatim (مجاني).
  // بيرجع عنوان عربي قصير (شارع/حي/مدينة)، ولو فشل أو اتأخر بيرجع
  // الإحداثيات نفسها عشان الطلب ما يقفش أبدًا على اسم المكان.
  static Future<String> resolvePlaceName(LatLng point) async {
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
        'format': 'jsonv2',
        'lat': '${point.latitude}',
        'lon': '${point.longitude}',
        'zoom': '18',
        'addressdetails': '1',
        'accept-language': 'ar',
      });
      final r = await http.get(uri, headers: const {
        'User-Agent': 'AshmounInYourPocket/1.0 (com.ashmoun.app)',
        'Accept-Language': 'ar',
      }).timeout(const Duration(seconds: 6));
      if (r.statusCode != 200) return coordsLabel(point);
      final data =
          jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      final addr = (data['address'] as Map?)?.cast<String, dynamic>() ?? {};
      String part(List<String> keys) {
        for (final k in keys) {
          final v = addr[k]?.toString().trim() ?? '';
          if (v.isNotEmpty) return v;
        }
        return '';
      }

      final parts = <String>[
        part(['road', 'pedestrian', 'footway', 'path']),
        part(['neighbourhood', 'suburb', 'quarter', 'village', 'hamlet']),
        part(['city', 'town', 'municipality', 'county']),
        part(['state']),
      ].where((e) => e.isNotEmpty).toSet().toList();
      if (parts.isNotEmpty) return parts.join('، ');
      final display = data['display_name']?.toString().trim() ?? '';
      return display.isEmpty ? coordsLabel(point) : display;
    } catch (_) {
      return coordsLabel(point);
    }
  }

  static Future<bool> openAppSettings() => Geolocator.openAppSettings();
  static Future<bool> openLocationSettings() =>
      Geolocator.openLocationSettings();
}
