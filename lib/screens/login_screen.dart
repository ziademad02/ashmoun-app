import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'home_screen.dart';
// تسجيل جوجل عبر Firebase Auth فقط. لازم تضيف google-services.json من مشروع Firebase بتاعك.
class LoginScreen extends StatefulWidget { const LoginScreen({super.key}); @override State<LoginScreen> createState()=>_LoginScreenState(); }
class _LoginScreenState extends State<LoginScreen> {
  bool busy=false; String? error;
  Future<void> google() async { setState((){busy=true;error=null;});
    try { final account=await GoogleSignIn().signIn(); if(account==null){setState(()=>busy=false);return;}
      final auth=await account.authentication;
      final cred=GoogleAuthProvider.credential(accessToken:auth.accessToken,idToken:auth.idToken);
      await FirebaseAuth.instance.signInWithCredential(cred);
      if(mounted) Navigator.pushReplacement(context,MaterialPageRoute(builder:(_)=>const HomeScreen()));
    } catch(e){ setState((){busy=false;error='لسه Firebase مش متربط. اربط مشروعك أو دوس دخول للتجربة.';}); } }
  @override Widget build(BuildContext context)=>Scaffold(body:SafeArea(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisAlignment:MainAxisAlignment.center,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    const Text('🛵',style:TextStyle(fontSize:72),textAlign:TextAlign.center),
    const Text('أشمون في جيبك',style:TextStyle(fontSize:34,fontWeight:FontWeight.bold),textAlign:TextAlign.center),
    const Text('كل محلات وخدمات أشمون في مكان واحد',textAlign:TextAlign.center),
    const SizedBox(height:32),
    FilledButton.icon(onPressed:busy?null:google,icon:const Text('G',style:TextStyle(fontWeight:FontWeight.bold,fontSize:20)),label:Text(busy?'جاري الدخول...':'تسجيل الدخول بجوجل')),
    const SizedBox(height:12),
    OutlinedButton(onPressed:()=>Navigator.pushReplacement(context,MaterialPageRoute(builder:(_)=>const HomeScreen())),child:const Text('دخول للتجربة')),
    if(error!=null) Padding(padding:const EdgeInsets.only(top:16),child:Text(error!,style:const TextStyle(color:Colors.red),textAlign:TextAlign.center)),
  ]))));
}
