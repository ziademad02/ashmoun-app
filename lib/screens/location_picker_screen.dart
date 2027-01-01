import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../location_service.dart';
import '../models.dart';
import '../theme.dart';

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

  Future<void> _gps() async {
    setState(() => _locating = true);
    final result = await LocationService.currentPosition();
    if (!mounted) return;
    setState(() => _locating = false);
    if (result.ok) {
      setState(() => _picked = result.point!);
      _map.move(result.point!, 16);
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
                    initialZoom: 15,
                    onTap: (_, point) => setState(() => _picked = point),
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
                            'اضغط على مكان بيتك على الخريطة، وتقدر تحرك الخريطة وتكبرها.',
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
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          )
                        : const Icon(Icons.my_location_rounded),
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'الموقع المختار: ${_picked.latitude.toStringAsFixed(5)}, ${_picked.longitude.toStringAsFixed(5)}',
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: kMuted, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () => Navigator.pop(context, _picked),
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('تأكيد الموقع ده',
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
const ashmounLatLng = LatLng(ashmounCenter.$1, ashmounCenter.$2);
