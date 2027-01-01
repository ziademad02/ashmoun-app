import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'models.dart';
import 'theme.dart';

// خريطة OpenStreetMap لطلب التوصيل: المحل والعميل (والدليفري لو خرج)
// مع خط مسار بينهم. بتتظبط لوحدها على النقط المعروضة.
class OrderMap extends StatefulWidget {
  final Order order;
  final LatLng? driverPoint;
  final double height;
  final bool showLegend;
  const OrderMap({
    super.key,
    required this.order,
    this.driverPoint,
    this.height = 280,
    this.showLegend = true,
  });

  @override
  State<OrderMap> createState() => _OrderMapState();
}

class _OrderMapState extends State<OrderMap> {
  final MapController _controller = MapController();
  bool _ready = false;

  Order get order => widget.order;
  LatLng? get driverPoint => widget.driverPoint;
  double get height => widget.height;
  bool get showLegend => widget.showLegend;

  LatLng get _shop => LatLng(order.shopLat, order.shopLng);
  LatLng get _customer => LatLng(order.customerLat, order.customerLng);

  // ما نرسمش نقطة متخيلة: المحل/العميل يظهروا بس لو إحداثياتهم
  // الحقيقية محفوظة مع الطلب، والدليفري بس لو بيشارك موقعه فعلًا.
  List<LatLng> get _route => <LatLng>[
        if (order.hasShopLocation) _shop,
        if (driverPoint != null) driverPoint!,
        if (order.hasCustomerLocation) _customer,
      ];
  LatLng get _center => _route.isEmpty
      ? const LatLng(30.3020, 30.9850)
      : _route.first;

  // نظبط الكاميرا بعد ما الخريطة تاخد مقاسها الحقيقي، عشان نقطتين
  // المحل والعميل (وماركراتهم) يبانوا جوه الخريطة مش على الحواف.
  void _fit() {
    if (!_ready || !mounted) return;
    final points = _route;
    if (points.isEmpty) {
      _controller.move(_center, 13);
      return;
    }
    if (points.length == 1) {
      _controller.move(points.first, 15);
      return;
    }
    var bounds = LatLngBounds.fromPoints(points);
    // لو النقط قريبة أوي/نفس المكان، نوسع الحدود حبة.
    if ((bounds.north - bounds.south).abs() < 0.002 ||
        (bounds.east - bounds.west).abs() < 0.002) {
      bounds = LatLngBounds(
        LatLng(bounds.south - 0.004, bounds.west - 0.004),
        LatLng(bounds.north + 0.004, bounds.east + 0.004),
      );
    }
    _controller.fitCamera(CameraFit.bounds(
      bounds: bounds,
      // حشو أكبر من نص عرض الماركر وارتفاعه عشان اللافتة ما تتقصش.
      padding: const EdgeInsets.fromLTRB(58, 54, 58, 34),
      maxZoom: 15,
    ));
  }

  @override
  void didUpdateWidget(OrderMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.order.shopLat != order.shopLat ||
        oldWidget.order.shopLng != order.shopLng ||
        oldWidget.order.customerLat != order.customerLat ||
        oldWidget.order.customerLng != order.customerLng ||
        oldWidget.driverPoint != driverPoint) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _fit());
    }
  }

  @override
  Widget build(BuildContext context) {
    final route = _route;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: kLine),
        boxShadow: kShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: height,
            child: FlutterMap(
              mapController: _controller,
              options: MapOptions(
                initialCenter: _center,
                initialZoom: 15,
                minZoom: 12,
                maxZoom: 17,
                backgroundColor: const Color(0xFFF3EFE3),
                onMapReady: () {
                  _ready = true;
                  _fit();
                },
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                ),
              ),
              children: [
                TileLayer(
                  urlTemplate:
                      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.ashmoun_app',
                  // Retina + عرض فوري: بلاطات أوضح ومن غير خط/بهتان
                  // بين البلاطات أثناء التحميل أو الزوم الكسري.
                  retinaMode: true,
                  maxNativeZoom: 19,
                  panBuffer: 2,
                  keepBuffer: 3,
                  tileDisplay: const TileDisplay.instantaneous(),
                ),
                if (route.length > 1)
                  PolylineLayer(polylines: [
                    Polyline(
                      points: route,
                      strokeWidth: 4.5,
                      color: kGreen,
                      borderStrokeWidth: 1.5,
                      borderColor: Colors.white,
                    ),
                  ]),
                MarkerLayer(markers: [
                  if (order.hasShopLocation)
                    _marker(_shop, Icons.storefront_rounded, kGreenDeep,
                        order.shopName.isEmpty ? 'المحل' : order.shopName),
                  if (order.hasCustomerLocation)
                    _marker(_customer, Icons.home_rounded, kGold, 'موقعك'),
                  if (driverPoint != null)
                    _marker(driverPoint!, Icons.delivery_dining_rounded,
                        kEmerald, 'الدليفري'),
                ]),
              ],
            ),
          ),
          if (showLegend)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (order.hasShopLocation)
                    _legend(Icons.storefront_rounded, kGreenDeep,
                        order.shopName.isEmpty ? 'المحل' : order.shopName),
                  const SizedBox(height: 5),
                  _legend(Icons.home_rounded, kGold,
                      'عنوان التوصيل: ${order.displayAddress}'),
                  if (driverPoint != null)
                    _legend(Icons.delivery_dining_rounded, kEmerald,
                        'موقع الدليفري دلوقتي'),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Marker _marker(LatLng point, IconData icon, Color color, String label) {
    return Marker(
      point: point,
      width: 104,
      height: 72,
      alignment: const Alignment(0, 0.22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: kLine),
              boxShadow: kShadow,
            ),
            child: Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 11, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 3),
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2.5),
              boxShadow: kShadow,
            ),
            child: Icon(icon, color: Colors.white, size: 19),
          ),
        ],
      ),
    );
  }

  Widget _legend(IconData icon, Color color, String text) {
    return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 5),
          Flexible(
            child: Text(text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: kMuted)),
          ),
        ],
    );
  }
}
