import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../api_service.dart';
// تتبع الحالة + خريطة OpenStreetMap المجانية.
class TrackingScreen extends StatefulWidget { final int orderId; const TrackingScreen({super.key,required this.orderId}); @override State<TrackingScreen> createState()=>_State(); }
class _State extends State<TrackingScreen> {
  Timer? timer; LatLng? point; String status='pending';
  @override void initState(){super.initState(); _load(); timer=Timer.periodic(const Duration(seconds:10),(_)=>_load());}
  @override void dispose(){timer?.cancel();super.dispose();}
  Future<void> _load() async { try{ final orders=await Api.orders(); final o=orders.where((e)=>e.id==widget.orderId);
      final loc=await Api.orderLocation(widget.orderId);
      if(mounted) setState((){ if(o.isNotEmpty)status=o.first.status;
        if(loc!=null) point=LatLng((loc['lat'] as num).toDouble(),(loc['lng'] as num).toDouble()); });
    }catch(_){} }
  String get label=>{'pending':'مستني المحل يقبل','accepted':'المحل قبل الطلب','preparing':'بيتحضر','out_for_delivery':'خرج للتوصيل 🛵','delivered':'وصل ✅','rejected':'المحل رفض الطلب'}[status]??status;
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('متابعة الطلب')),
    body:Column(children:[
      Padding(padding:const EdgeInsets.all(20),child:Text(label,style:const TextStyle(fontSize:24,fontWeight:FontWeight.bold))),
      Expanded(child:FlutterMap(options:MapOptions(initialCenter:point??const LatLng(30.30,30.98),initialZoom:14),children:[
        TileLayer(urlTemplate:'https://tile.openstreetmap.org/{z}/{x}/{y}.png',userAgentPackageName:'com.ashmoun.app'),
        if(point!=null) MarkerLayer(markers:[Marker(point:point!,width:48,height:48,child:const Text('🛵',style:TextStyle(fontSize:36)))]),
      ])),
    ]));
}
