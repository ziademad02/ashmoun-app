import 'package:flutter/material.dart';
import '../api_service.dart'; import '../models.dart';
// داشبورد زياد: كل الطلبات والنسبة.
class AdminScreen extends StatelessWidget { const AdminScreen({super.key});
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('لوحة الإدارة')),
    body:ListView(padding:const EdgeInsets.all(16),children:[
      FutureBuilder<dynamic>(future:Api.adminSummary(),builder:(c,s){
        if(!s.hasData) return const Center(child:CircularProgressIndicator());
        final d=s.data;
        return Wrap(spacing:12,runSpacing:12,children:[
          _stat('كل الطلبات','${d['orders']}'), _stat('المحلات','${d['shops']}'),
          _stat('إجمالي المبيعات','${d['sales']} ج'), _stat('نسبتي','${d['commission']} ج')]);}),
      const SizedBox(height:20),
      const Text('آخر الطلبات',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
      FutureBuilder<List<Order>>(future:Api.orders(),builder:(c,s){
        if(!s.hasData) return const SizedBox.shrink();
        return Column(children:s.data!.map((o)=>Card(child:ListTile(
          title:Text('#${o.id} ${o.text}'), subtitle:Text('محل ${o.shopId} • ${o.status} • النسبة ${o.commission.toStringAsFixed(0)} ج')))).toList());}),
    ]));
  Widget _stat(String t,String v)=>SizedBox(width:160,child:Card(child:Padding(padding:const EdgeInsets.all(16),
    child:Column(children:[Text(v,style:const TextStyle(fontSize:24,fontWeight:FontWeight.bold)),Text(t)]))));
}
