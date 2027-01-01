import 'package:ashmoun_app/api_service.dart';
import 'package:ashmoun_app/location_service.dart';
import 'package:ashmoun_app/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

Order orderFor(int userId, {String phone = '01111111111'}) => Order.fromJson({
      'id': 3,
      'shopId': 1,
      'customerUserId': userId,
      'shopName': 'سوبر ماركت النور',
      'delivery': true,
      'customerName': 'عميل',
      'customerPhone': phone,
      'address': 'شارع الجمهورية، أشمون',
      'locationName': 'محافظة المنوفية',
      'customerLat': 30.3019,
      'customerLng': 30.9848,
      'shopLat': 30.3042,
      'shopLng': 30.9845,
      'items': [],
      'text': 'زيت 1 لتر ×1، شاي 250 جرام ×1',
      'status': 'rejected',
      'total': 155,
    });

void main() {
  test('order belongs only to its account, not matching phone', () {
    const first = AppUser(
        id: 10, name: 'أول', phone: '01011111111', role: 'user', token: 'a');
    const second = AppUser(
        id: 11, name: 'تاني', phone: '01111111111', role: 'user', token: 'b');
    final order = orderFor(first.id, phone: second.phone);
    expect(Api.canAccessOrder(order, first), isTrue);
    expect(Api.canAccessOrder(order, second), isFalse);
  });

  test('vague governorate does not hide written address', () {
    final order = orderFor(10);
    expect(order.displayAddress, contains('شارع الجمهورية'));
    expect(order.displayAddress, isNot(contains('30.30190')));
    expect(order.displayAddress, isNot(contains('نقطة التوصيل')));
    expect(order.displayAddress, isNot('محافظة المنوفية'));
  });

  test('governorate-only reverse geocode includes precise point', () {
    final name = LocationService.composePlaceName({
      'address': {'state': 'محافظة المنوفية'},
      'display_name': 'محافظة المنوفية',
    }, const LatLng(30.3019, 30.9848));
    expect(name, isNot(contains('30.30190')));
    expect(name, isNot('محافظة المنوفية'));
  });
}
