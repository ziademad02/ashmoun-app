import 'package:flutter/material.dart';
import '../api_service.dart'; import '../models.dart';
import 'shop_screen.dart'; import 'owner_screen.dart'; import 'delivery_screen.dart'; import 'admin_screen.dart';
class HomeScreen extends StatefulWidget { const HomeScreen({super.key}); @override State<HomeScreen> createState()=>_HomeScreenState(); }
class _HomeScreenState extends State<HomeScreen> {
  int? categoryId; bool topRated=false;
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('أشمون في جيبك'),actions:[
      IconButton(tooltip:'صاحب محل',icon:const Icon(Icons.store),onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const OwnerScreen()))),
      IconButton(tooltip:'التوصيل',icon:const Icon(Icons.delivery_dining),onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const DeliveryScreen()))),
      IconButton(tooltip:'الإدارة',icon:const Icon(Icons.admin_panel_settings),onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const AdminScreen()))),
    ]),
    body:Column(children:[
      SizedBox(height:110,child:FutureBuilder<List<Category>>(future:Api.categories(),builder:(c,s){
        if(!s.hasData) return const Center(child:CircularProgressIndicator());
        return ListView(scrollDirection:Axis.horizontal,padding:const EdgeInsets.all(12),children:[
          _chip(null,'الكل','⭐'), ...s.data!.map((e)=>_chip(e.id,e.name,e.icon))]);})),
      Padding(padding:const EdgeInsets.symmetric(horizontal:16),child:Row(children:[
        const Text('المحلات والخدمات',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)), const Spacer(),
        FilterChip(label:const Text('الأعلى تقييمًا'),selected:topRated,onSelected:(v)=>setState(()=>topRated=v)) ])),
      Expanded(child:FutureBuilder<List<Shop>>(future:Api.shops(categoryId:categoryId,topRated:topRated),builder:(c,s){
        if(s.hasError) return Center(child:Text('مش قادر أوصل للسيرفر\n${s.error}',textAlign:TextAlign.center));
        if(!s.hasData) return const Center(child:CircularProgressIndicator());
        if(s.data!.isEmpty) return const Center(child:Text('لسه مفيش محلات في القسم ده'));
        return ListView.builder(padding:const EdgeInsets.all(16),itemCount:s.data!.length,itemBuilder:(c,i){final shop=s.data![i];
          return Card(child:ListTile(contentPadding:const EdgeInsets.all(16),
            leading:CircleAvatar(radius:28,child:Text(shop.delivery?'🛵':'📅',style:const TextStyle(fontSize:24))),
            title:Text(shop.name,style:const TextStyle(fontWeight:FontWeight.bold,fontSize:18)),
            subtitle:Text('${shop.description}\n⭐ ${shop.rating.toStringAsFixed(1)} (${shop.ratingCount}) ${shop.delivery?'• توصيل':'• حجز / استفسار'}'),
            isThreeLine:true, trailing:const Icon(Icons.arrow_forward_ios),
            onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>ShopScreen(shop:shop)))));});})),
    ]));
  Widget _chip(int? id,String name,String icon)=>Padding(padding:const EdgeInsets.only(left:8),child:ChoiceChip(
    label:Text('$icon $name',style:const TextStyle(fontSize:16)),selected:categoryId==id,
    onSelected:(_)=>setState(()=>categoryId=id)));
}
