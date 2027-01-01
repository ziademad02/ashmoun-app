import 'package:flutter/material.dart';
import '../api_service.dart'; import '../models.dart'; import 'write_order_screen.dart';
class ShopScreen extends StatelessWidget { final Shop shop; const ShopScreen({super.key,required this.shop});
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(shop.name)),
    body:ListView(padding:const EdgeInsets.all(16),children:[
      Text(shop.description,style:const TextStyle(fontSize:17)),
      Text('⭐ ${shop.rating.toStringAsFixed(1)} من ${shop.ratingCount} تقييم • ${shop.phone}'),
      const SizedBox(height:16),
      const Text('المنتجات والخدمات',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
      FutureBuilder<List<Product>>(future:Api.products(shop.id),builder:(c,s){
        if(!s.hasData) return const Padding(padding:EdgeInsets.all(24),child:Center(child:CircularProgressIndicator()));
        if(s.data!.isEmpty) return const Text('صاحب المحل لسه مضافش منتجات. اكتب طلبك وهو يرد عليك.');
        return Column(children:s.data!.map((p)=>Card(child:ListTile(
          leading:p.imageUrl==null?const Icon(Icons.shopping_bag):Image.network(p.imageUrl!,width:56,height:56,fit:BoxFit.cover),
          title:Text(p.name), trailing:Text('${p.price.toStringAsFixed(0)} ج',style:const TextStyle(fontWeight:FontWeight.bold))))).toList());}),
      const SizedBox(height:16),
      const Text('آراء الناس',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
      FutureBuilder<List<dynamic>>(future:Api.reviews(shop.id),builder:(c,s){
        if(!s.hasData) return const SizedBox.shrink();
        return Column(children:s.data!.map((r)=>Card(child:ListTile(title:Text('${r['customerName']}  ⭐${r['stars']}'),subtitle:Text(r['comment']??'')))).toList());}),
      const SizedBox(height:24),
      FilledButton(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>WriteOrderScreen(shop:shop))),
        child:Text(shop.delivery?'اكتب طلبك':'احجز / استفسر')),
    ]));
}
