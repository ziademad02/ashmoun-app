import 'package:ashmoun_app/location_service.dart';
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

  test('area and city without road', () {
    final name = LocationService.composePlaceName({
      'address': {'suburb': 'حي الزهور', 'town': 'أشمون', 'state': 'محافظة المنوفية'},
      'display_name': 'حي الزهور، أشمون، محافظة المنوفية',
    }, point);
    expect(name, 'حي الزهور، أشمون');
  });
}
