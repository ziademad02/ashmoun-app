import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../api_service.dart'; import '../models.dart';
// تطبيق التوصيل: الطلب المقبول يظهر هنا، والدليفري يبعت مكانه كل 10 ثواني.
class DeliveryScreen extends StatefulWidget { const DeliveryScreen({super.key}); @override State<DeliveryScreen> createState()=>_State(); }
class _State extends State<DeliveryScreen> {
  Timer? timer; int? activeOrder;
  Future<void> start(int orderId) async {
    var perm=await Geolocator.checkPermission();
    if(perm==LocationPermission.denied) perm=await Geolocator.requestPermission();
    await Api.setOrderStatus(orderId,'out_for_delivery');
    setState(()=>activeOrder=orderId);
    timer?.cancel();
    timer=Timer.periodic(const Duration(seconds:10),(_) async {
      final pos=await Geolocator.getCurrentPosition();
      await Api.sendLocation(orderId,pos.latitude,pos.longitude); });
  }
  @override void dispose(){timer?.cancel();super.dispose();}
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('التوصيل')),
    body:FutureBuilder<List<Order>>(future:Api.orders(),builder:(c,s){
      if(!s.hasData) return const Center(child:CircularProgressIndicator());
      final list=s.data!.where((o)=>['accepted','preparing','out_for_delivery'].contains(o.status)).toList();
      if(list.isEmpty) return const Center(child:Text('مفيش طلبات توصيل دلوقتي'));
      return ListView.builder(padding:const EdgeInsets.all(16),itemCount:list.length,itemBuilder:(c,i){final o=list[i];
        return Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(o.text,style:const TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
          Text('${o.customerName} • ${o.customerPhone}\n${o.address}'),
          const SizedBox(height:12),
          if(activeOrder!=o.id) FilledButton(onPressed:()=>start(o.id),child:const Text('خرجت للتوصيل 🛵')),
          if(activeOrder==o.id) FilledButton(onPressed:() async {timer?.cancel();await Api.setOrderStatus(o.id,'delivered');setState(()=>activeOrder=null);},child:const Text('وصلت ✅')),
        ])));});}));
}
