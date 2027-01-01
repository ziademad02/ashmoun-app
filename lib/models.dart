class Category { final int id; final String name; final String icon; final bool delivery;
  Category.fromJson(Map<String,dynamic> j): id=j['id'], name=j['name'], icon=j['icon']??'🏪', delivery=j['delivery']==true||j['delivery']==1; }
class Shop { final int id; final int categoryId; final String name; final String description; final String phone; final String? imageUrl; final bool delivery; final double rating; final int ratingCount;
  Shop.fromJson(Map<String,dynamic> j): id=j['id'], categoryId=j['categoryId'], name=j['name'], description=j['description']??'', phone=j['phone']??'', imageUrl=j['imageUrl'], delivery=j['delivery']==true||j['delivery']==1, rating=(j['rating']??0).toDouble(), ratingCount=j['ratingCount']??0; }
class Product { final int id; final int shopId; final String name; final double price; final String? imageUrl;
  Product.fromJson(Map<String,dynamic> j): id=j['id'], shopId=j['shopId'], name=j['name'], price=(j['price']??0).toDouble(), imageUrl=j['imageUrl']; }
class Order { final int id; final int shopId; final String customerName; final String customerPhone; final String address; final String text; final String status; final double? total; final double commission;
  Order.fromJson(Map<String,dynamic> j): id=j['id'], shopId=j['shopId'], customerName=j['customerName']??'', customerPhone=j['customerPhone']??'', address=j['address']??'', text=j['text']??'', status=j['status']??'pending', total=j['total']==null?null:(j['total'] as num).toDouble(), commission=((j['commission']??0) as num).toDouble(); }
