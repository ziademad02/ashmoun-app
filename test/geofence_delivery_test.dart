import 'package:ashmoun_app/geofence.dart';
import 'package:ashmoun_app/location_service.dart';
import 'package:ashmoun_app/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  group('Ashmoun geofence', () {
    test('inside Ashmoun is accepted', () {
      expect(isInsideAshmoun(30.3019, 30.9848), isTrue);
      expect(ashmounLocationError(30.3019, 30.9848), isNull);
    });

    test('boundary edge counts as inside', () {
      final a = ashmounBoundary.first;
      final b = ashmounBoundary[1];
      final lat = (a.$1 + b.$1) / 2;
      final lng = (a.$2 + b.$2) / 2;
      expect(isInsideAshmoun(lat, lng), isTrue);
      expect(ashmounLocationError(lat, lng), isNull);
    });

    test('outside Ashmoun is rejected clearly', () {
      expect(isInsideAshmoun(30.0444, 31.2357), isFalse);
      expect(ashmounLocationError(30.0444, 31.2357), contains('برّه أشمون'));
    });

    test('missing or zero GPS is rejected clearly', () {
      expect(ashmounLocationError(null, null), contains('حدد موقع التوصيل'));
      expect(ashmounLocationError(0, 0), contains('حدد موقع التوصيل'));
    });
  });

  group('auto address', () {
    const point = LatLng(30.3019, 30.9848);

    test('never returns governorate alone', () {
      final name = LocationService.composePlaceName({
        'address': {'state': 'محافظة المنوفية'},
        'display_name': 'محافظة المنوفية، مصر',
      }, point);
      expect(name, isNot('محافظة المنوفية'));
      expect(name, contains('أشمون'));
    });

    test('display segments give area and Ashmoun', () {
      final name = LocationService.composePlaceName({
        'address': {'state': 'محافظة المنوفية', 'county': 'مركز أشمون'},
        'display_name': 'حي الزهور، أشمون، مركز أشمون، محافظة المنوفية، مصر',
      }, point);
      expect(name, contains('حي الزهور'));
      expect(name, contains('أشمون'));
      expect(name, isNot(contains('المنوفية')));
    });
  });

  test('shop hours and driver fields parse', () {
    final shop = Shop.fromJson({
      'id': 1,
      'categoryId': 1,
      'name': 'محل',
      'description': '',
      'phone': '01000000000',
      'delivery': true,
      'openNow': false,
      'manualOpen': true,
      'openingTime': '18:00',
      'closingTime': '02:00',
      'hoursLabel': 'من 18:00 لحد 02:00',
      'area': 'أشمون',
    });
    expect(shop.isOpen, isFalse);
    expect(shop.hoursLabel, contains('18:00'));

    final order = Order.fromJson({
      'id': 9,
      'shopId': 1,
      'shopName': 'محل',
      'delivery': true,
      'customerName': 'عميل',
      'customerPhone': '01011111111',
      'address': 'شارع الجمهورية، أشمون',
      'items': [],
      'text': 'طلب',
      'status': 'accepted',
      'total': 100,
      'deliveryFee': 15,
      'grandTotal': 115,
      'deliveryUserId': 7,
      'deliveryName': 'دليفري',
      'deliveryPhone': '01022222222',
    });
    expect(order.hasDriver, isTrue);
    expect(order.grandTotal, 115);
  });
}
