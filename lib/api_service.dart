import 'dart:convert';
import 'package:http/http.dart' as http;
import 'models.dart';
// غيّر الرابط ده لرابط السيرفر بعد النشر. للتجربة على موبايل حقيقي استخدم IP الكمبيوتر.
const String kApiBase = String.fromEnvironment('API_BASE', defaultValue: 'http://10.0.2.2:3000/api');
class Api {
  static Future<dynamic> _get(String p) async { final r=await http.get(Uri.parse('$kApiBase$p')); if(r.statusCode>=400) throw Exception('خطأ ${r.statusCode}'); return jsonDecode(utf8.decode(r.bodyBytes)); }
  static Future<dynamic> _post(String p, Map<String,dynamic> b) async { final r=await http.post(Uri.parse('$kApiBase$p'), headers:{'Content-Type':'application/json'}, body:jsonEncode(b)); if(r.statusCode>=400) throw Exception(utf8.decode(r.bodyBytes)); return jsonDecode(utf8.decode(r.bodyBytes)); }
  static Future<dynamic> _patch(String p, Map<String,dynamic> b) async { final r=await http.patch(Uri.parse('$kApiBase$p'), headers:{'Content-Type':'application/json'}, body:jsonEncode(b)); if(r.statusCode>=400) throw Exception(utf8.decode(r.bodyBytes)); return jsonDecode(utf8.decode(r.bodyBytes)); }
  static Future<List<Category>> categories() async => (await _get('/categories') as List).map((e)=>Category.fromJson(e)).toList();
  static Future<List<Shop>> shops({int? categoryId, bool topRated=false}) async { final q=<String>[]; if(categoryId!=null)q.add('categoryId=$categoryId'); if(topRated)q.add('sort=rating'); return (await _get('/shops${q.isEmpty?'':'?${q.join('&')}'}') as List).map((e)=>Shop.fromJson(e)).toList(); }
  static Future<List<Product>> products(int shopId) async => (await _get('/shops/$shopId/products') as List).map((e)=>Product.fromJson(e)).toList();
  static Future<List<dynamic>> reviews(int shopId) async => await _get('/shops/$shopId/reviews');
  static Future<void> addReview(int shopId,String name,int stars,String comment) => _post('/shops/$shopId/reviews',{'customerName':name,'stars':stars,'comment':comment});
  static Future<Order> createOrder(Map<String,dynamic> b) async => Order.fromJson(await _post('/orders',b));
  static Future<List<Order>> orders({String? status}) async => (await _get('/orders${status==null?'':'?status=$status'}') as List).map((e)=>Order.fromJson(e)).toList();
  static Future<void> setOrderStatus(int id,String status,{double? total}) => _patch('/orders/$id/status',{'status':status, if(total!=null)'total':total});
  static Future<void> sendLocation(int orderId,double lat,double lng) => _post('/orders/$orderId/location',{'lat':lat,'lng':lng});
  static Future<dynamic> orderLocation(int orderId) => _get('/orders/$orderId/location');
  static Future<void> addProduct(int shopId,String name,double price,String? imageUrl) => _post('/shops/$shopId/products',{'name':name,'price':price,'imageUrl':imageUrl});
  static Future<dynamic> adminSummary() => _get('/admin/summary');
}
