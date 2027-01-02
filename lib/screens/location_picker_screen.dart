import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../geofence.dart';
import '../location_service.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

// اختيار موقع العميل بالضغط على الخريطة (بديل GPS لو الصلاحية اترفضت).
// بيرجع LatLng للشاشة اللي فتحته عشان يتحفظ مع الطلب.
class LocationPickerScreen extends StatefulWidget {
  final LatLng initial;
  final String title;
  const LocationPickerScreen({
    super.key,
    this.initial = const LatLng(30.3019, 30.9848), // وسط أشمون
    this.title = 'حدد مكانك على الخريطة',
  });

  @override
  State<LocationPickerScreen> createState() => _State();
}

class _State extends State<LocationPickerScreen> {
  late LatLng _picked = widget.initial;
  final _map = MapController();
  bool _locating = false;
  String? _placeName;
  bool _resolving = false;
  double? _accuracy;
  String? get _error => ashmounLocationError(_picked.latitude, _picked.longitude);

  @override
  void initState() {
    super.initState();
    _resolve(_picked);
  }

  Future<void> _resolve(LatLng point) async {
    setState(() => _resolving = true);
    final name = await LocationService.resolvePlaceName(point);
    if (!mounted) return;
    setState(() {
      _resolving = false;
      if (_picked == point) _placeName = name;
    });
  }

  void _pick(LatLng point) {
    setState(() => _picked = point);
    _resolve(point);
  }

  Future<void> _gps() async {
    setState(() => _locating = true);
    final result = await LocationService.currentPosition();
    if (!mounted) return;
    setState(() => _locating = false);
    if (result.ok) {
      _accuracy = result.accuracy;
      _pick(result.point!);
      if (result.placeName != null) {
        setState(() => _placeName = result.placeName);
      }
      _map.move(result.point!, 18);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.error ?? 'مش قادرين نحدد موقعك')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title,
            maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _map,
                  options: MapOptions(
                    initialCenter: _picked,
                    initialZoom: 17,
                    onTap: (_, point) => _pick(point),
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                    ),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.ashmoun.app',
                    ),
                    if (_accuracy != null)
                      CircleLayer(circles: [
                        CircleMarker(
                          point: _picked,
                          radius: _accuracy!,
                          useRadiusInMeter: true,
                          color: kGreen.withValues(alpha: 0.15),
                          borderColor: kGreen.withValues(alpha: 0.5),
                          borderStrokeWidth: 1.5,
                        ),
                      ]),
                    PolygonLayer(polygons: [
                      Polygon(
                        points: [
                          for (final point in ashmounBoundary)
                            LatLng(point.$1, point.$2),
                        ],
                        color: kGreen.withValues(alpha: 0.08),
                        borderColor: kGreen,
                        borderStrokeWidth: 2,
                      ),
                    ]),
                    MarkerLayer(markers: [
                      Marker(
                        point: _picked,
                        width: 56,
                        height: 56,
                        alignment: Alignment.topCenter,
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0.8, end: 1),
                          duration: const Duration(milliseconds: 350),
                          curve: Curves.easeOutBack,
                          builder: (context, scale, child) =>
                              Transform.scale(scale: scale, child: child),
                          child: const Icon(
                            Icons.location_on_rounded,
                            size: 52,
                            color: kGreen,
                          ),
                        ),
                      ),
                    ]),
                  ],
                ),
                Positioned(
                  top: 14,
                  right: 14,
                  left: 14,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.96),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: kLine),
                      boxShadow: kShadow,
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.touch_app_outlined, color: kGreen),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'اضغط على مكان بيتك داخل حدود أشمون الخضرا، والعنوان هيتملى لوحده.',
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(height: 1.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  bottom: 16,
                  left: 16,
                  child: FloatingActionButton.small(
                    heroTag: 'picker-gps',
                    backgroundColor: Colors.white,
                    foregroundColor: kGreen,
                    onPressed: _locating ? null : _gps,
                    child: _locating
                        ? const InlineLoader(color: kGreen, size: 20)
                        : const Icon(Icons.my_location_rounded),
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _error ??
                        (_resolving
                            ? 'بنجيب اسم المكان من الخريطة...'
                            : LocationService.isDetailedAddress(_placeName)
                                ? 'العنوان: $_placeName${_accuracy == null ? '' : ' (دقة ±${_accuracy!.round()} متر)'}'
                                : 'الموقع اتحدد على الخريطة، وهتكتب الشارع أو علامة مميزة في آخر خطوة'),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: _error == null ? kMuted : kRed, fontSize: 13, fontWeight: _error == null ? FontWeight.w500 : FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _error != null
                        ? null
                        : () async {
                            var name = _placeName;
                            if (name == null || _resolving) {
                              name = await LocationService.resolvePlaceName(_picked);
                            }
                            if (!context.mounted) return;
                            Navigator.pop(context,
                                (point: _picked, placeName: name, accuracy: _accuracy));
                          },
                    icon: const Icon(Icons.check_rounded),
                    label: Text(_error == null ? 'تأكيد الموقع ده' : 'الموقع برّه أشمون',
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// مركز أشمون الافتراضي لو مفيش إحداثيات محل.
final ashmounLatLng = LatLng(ashmounCenter.$1, ashmounCenter.$2);
