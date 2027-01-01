import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../api_service.dart'; import '../models.dart';
// صفحة صاحب المحل: زرارين كبار بس قبول/رفض + إضافة منتج بصورة واسم وسعر.
class OwnerScreen extends StatefulWidget { const OwnerScreen({super.key}); @override State<OwnerScreen> createState()=>_State(); }
class _State extends State<OwnerScreen> {
  int shopId=1;
  Future<void> addProduct() async {
    final name=TextEditingController(), price=TextEditingController(); String? imageUrl;
    await showDialog(context:context,builder:(c)=>AlertDialog(title:const Text('إضافة منتج'),content:Column(mainAxisSize:MainAxisSize.min,children:[
      TextField(controller:name,decoration:const InputDecoration(labelText:'اسم المنتج')),
      TextField(controller:price,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'السعر')),
      TextButton.icon(icon:const Icon(Icons.photo_camera),label:const Text('صورة المنتج'),onPressed:() async {
        final x=await ImagePicker().pickImage(source:ImageSource.gallery,imageQuality:60,maxWidth:800);
        // الصورة تترفع على Cloudinary من الباك إند وتتضغط هناك. هنا بنحفظ مكانها مؤقتًا للتجربة.
        if(x!=null) imageUrl=x.path; }),
    ]),actions:[FilledButton(onPressed:() async {
        await Api.addProduct(shopId,name.text,double.tryParse(price.text)??0,imageUrl);
        if(c.mounted)Navigator.pop(c); setState((){});
      },child:const Text('حفظ المنتج'))]));
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('صفحة صاحب المحل')),
    floatingActionButton:FloatingActionButton.extended(onPressed:addProduct,icon:const Icon(Icons.add),label:const Text('منتج جديد')),
    body:FutureBuilder<List<Order>>(future:Api.orders(),builder:(c,s){
      if(!s.hasData) return const Center(child:CircularProgressIndicator());
      final mine=s.data!.where((o)=>o.shopId==shopId).toList();
      if(mine.isEmpty) return const Center(child:Text('لسه مفيش طلبات'));
      return ListView.builder(padding:const EdgeInsets.all(16),itemCount:mine.length,itemBuilder:(c,i){final o=mine[i];
        return Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Text(o.text,style:const TextStyle(fontSize:19,fontWeight:FontWeight.bold)),
          Text('${o.customerName} • ${o.customerPhone}\n${o.address} • الحالة: ${o.status}'),
          const SizedBox(height:12),
          if(o.status=='pending') Row(children:[
            Expanded(child:FilledButton(onPressed:() async {await Api.setOrderStatus(o.id,'accepted');setState((){});},child:const Text('✅ قبول'))),
            const SizedBox(width:12),
            Expanded(child:OutlinedButton(onPressed:() async {await Api.setOrderStatus(o.id,'rejected');setState((){});},child:const Text('❌ رفض')))]),
          if(o.status=='accepted') FilledButton(onPressed:() async {await Api.setOrderStatus(o.id,'preparing');setState((){});},child:const Text('بيتحضر')),
          if(o.status=='preparing') FilledButton(onPressed:() async {await Api.setOrderStatus(o.id,'out_for_delivery');setState((){});},child:const Text('خرج للتوصيل 🛵')),
        ])));});}));
}
