import 'package:ashmoun_app/location_service.dart';
import 'package:ashmoun_app/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  const point = LatLng(30.3019, 30.9848);

  test('precise address: house, road, area, city', () {
    final name = LocationService.composePlaceName({
      'address': {
        'house_number': '12',
        'road': 'شارع الجمهورية',
        'neighbourhood': 'وسط البلد',
        'city': 'أشمون',
        'state': 'محافظة المنوفية',
      },
      'display_name': '12، شارع الجمهورية، وسط البلد، أشمون، محافظة المنوفية',
    }, point);
    expect(name, '12 شارع الجمهورية، وسط البلد، أشمون');
  });

  test('state only falls back to display_name, not governorate alone', () {
    final name = LocationService.composePlaceName({
      'address': {'state': 'محافظة المنوفية'},
      'display_name': 'المنطقة الصناعية، السادس من أكتوبر، محافظة المنوفية، مصر',
    }, point);
    expect(name, isNot('محافظة المنوفية'));
    expect(name, contains('المنطقة الصناعية'));
  });

  test('city only is not a detailed delivery address', () {
    expect(LocationService.isDetailedAddress('أشمون'), isFalse);
    expect(LocationService.isDetailedAddress('اشمون'), isFalse);
    expect(LocationService.isDetailedAddress('محافظة المنوفية'), isFalse);
    expect(LocationService.isDetailedAddress('شارع الجلاء اشمون'), isTrue);
  });

  test('written street is shown, vague GPS city does not hide it', () {
    final order = Order.fromJson({
      'id': 15,
      'shopId': 1,
      'shopName': 'سوبر ماركت النور',
      'delivery': true,
      'customerName': 'زياد',
      'customerPhone': '01070595588',
      'address': 'شارع الجلاء اشمون',
      'locationName': 'أشمون',
      'customerLat': 30.3025,
      'customerLng': 30.9835,
      'items': [],
      'text': 'زيت 1 لتر ×1',
      'status': 'pending',
      'total': 90,
      'deliveryFee': 15,
    });
    expect(order.displayAddress, 'شارع الجلاء اشمون');
  });

  test('nearest named road fallback picks closest street', () {
    final name = LocationService.nearestRoadName({
      'elements': [
        {
          'tags': {'name': 'شارع بعيد'},
          'center': {'lat': 30.3100, 'lon': 30.9900},
        },
        {
          'tags': {'name:ar': 'شارع الجلاء'},
          'center': {'lat': 30.3021, 'lon': 30.9849},
        },
      ],
    }, point);
    expect(name, 'شارع الجلاء، أشمون');
  });

  test('area and city without road', () {
    final name = LocationService.composePlaceName({
      'address': {'suburb': 'حي الزهور', 'town': 'أشمون', 'state': 'محافظة المنوفية'},
      'display_name': 'حي الزهور، أشمون، محافظة المنوفية',
    }, point);
    expect(name, 'حي الزهور، أشمون');
  });
}
