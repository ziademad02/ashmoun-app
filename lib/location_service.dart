import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

// نتيجة تحديد الموقع: نجاح بإحداثيات، أو سبب واضح بالعربي للمستخدم.
class LocationResult {
  final LatLng? point;
  final String? error;
  final bool canOpenSettings;
  final bool serviceDisabled;
  const LocationResult.ok(this.point)
      : error = null,
        canOpenSettings = false,
        serviceDisabled = false;
  const LocationResult.fail(this.error,
      {this.canOpenSettings = false, this.serviceDisabled = false})
      : point = null;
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
      return LocationResult.ok(LatLng(pos.latitude, pos.longitude));
    } catch (_) {
      return const LocationResult.fail(
        'مش قادرين نحدد موقعك دلوقتي. جرّب تاني، أو حدد مكانك بالضغط على الخريطة، أو اكتب العنوان بس.',
      );
    }
  }

  static Future<bool> openAppSettings() => Geolocator.openAppSettings();
  static Future<bool> openLocationSettings() =>
      Geolocator.openLocationSettings();
}
