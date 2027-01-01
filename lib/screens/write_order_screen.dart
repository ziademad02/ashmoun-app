import 'package:flutter/material.dart';
import '../api_service.dart'; import '../models.dart'; import 'tracking_screen.dart';
// العميل يكتب طلبه بنفسه - مفيش سلة شراء.
class WriteOrderScreen extends StatefulWidget { final Shop shop; const WriteOrderScreen({super.key,required this.shop}); @override State<WriteOrderScreen> createState()=>_State(); }
class _State extends State<WriteOrderScreen> {
  final name=TextEditingController(), phone=TextEditingController(), address=TextEditingController(), text=TextEditingController();
  bool busy=false;
  Future<void> send() async { if(name.text.isEmpty||phone.text.isEmpty||text.text.isEmpty){_msg('اكتب الاسم ورقم الموبايل والطلب');return;}
    setState(()=>busy=true);
    try{ final order=await Api.createOrder({'shopId':widget.shop.id,'customerName':name.text,'customerPhone':phone.text,'address':address.text,'text':text.text});
      if(mounted) Navigator.pushReplacement(context,MaterialPageRoute(builder:(_)=>TrackingScreen(orderId:order.id)));
    }catch(e){ _msg('حصلت مشكلة، جرب تاني'); } finally{ if(mounted)setState(()=>busy=false);} }
  void _msg(String m)=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(m)));
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text('طلب من ${widget.shop.name}')),
    body:ListView(padding:const EdgeInsets.all(16),children:[
      TextField(controller:name,decoration:const InputDecoration(labelText:'اسمك')),
      const SizedBox(height:12), TextField(controller:phone,keyboardType:TextInputType.phone,decoration:const InputDecoration(labelText:'رقم الموبايل')),
      const SizedBox(height:12), TextField(controller:address,decoration:const InputDecoration(labelText:'العنوان')),
      const SizedBox(height:12), TextField(controller:text,maxLines:5,decoration:InputDecoration(labelText:widget.shop.delivery?'اكتب طلبك هنا':'اكتب الحجز أو الاستفسار',hintText:'مثال: عايز 2 كيلو سكر وعلبة شاي')),
      const SizedBox(height:20), FilledButton(onPressed:busy?null:send,child:Text(busy?'جاري الإرسال...':'إرسال الطلب')),
    ]));
}
