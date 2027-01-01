const express = require('express');
const cors = require('cors');
const store = require('./store');
const app = express();
app.use(cors()); app.use(express.json({limit:'2mb'}));
const percent = () => Number(process.env.COMMISSION_PERCENT || 10);
const wrap = fn => (req,res) => { try { res.json(fn(req)); } catch(e){ res.status(400).json({error:e.message}); } };
app.get('/api/health', (req,res)=>res.json({ok:true,app:'أشمون في جيبك'}));
app.get('/api/categories', wrap(()=>store.categories));
app.get('/api/shops', wrap(req=>store.listShops(req.query)));
app.get('/api/shops/:id/products', wrap(req=>store.products.filter(p=>p.shopId===Number(req.params.id))));
app.post('/api/shops/:id/products', wrap(req=>store.addProduct(req.params.id,req.body)));
app.get('/api/shops/:id/reviews', wrap(req=>store.reviews.filter(r=>r.shopId===Number(req.params.id))));
app.post('/api/shops/:id/reviews', wrap(req=>store.addReview(req.params.id,req.body)));
app.get('/api/orders', wrap(req=>req.query.status?store.orders.filter(o=>o.status===req.query.status):store.orders));
app.post('/api/orders', wrap(req=>store.createOrder(req.body,percent())));
app.patch('/api/orders/:id/status', wrap(req=>store.setOrderStatus(req.params.id,req.body.status,req.body.total,percent(),req.body.rejectReason)));
app.post('/api/orders/:id/location', wrap(req=>{store.locations[req.params.id]={lat:req.body.lat,lng:req.body.lng,at:new Date().toISOString()};return store.locations[req.params.id];}));
app.get('/api/orders/:id/location', wrap(req=>store.locations[req.params.id]||null));
app.get('/api/admin/summary', wrap(()=>store.adminSummary()));
// رفع صورة مضغوطة على Cloudinary المجاني (يحتاج مفاتيحك في .env)
app.post('/api/upload', async (req,res)=>{
  if(!process.env.CLOUDINARY_CLOUD_NAME) return res.status(501).json({error:'Cloudinary لسه مش متربط'});
  try{ const cloudinary=require('cloudinary').v2;
    cloudinary.config({cloud_name:process.env.CLOUDINARY_CLOUD_NAME,api_key:process.env.CLOUDINARY_API_KEY,api_secret:process.env.CLOUDINARY_API_SECRET});
    const r=await cloudinary.uploader.upload(req.body.image,{folder:'ashmoun',transformation:[{width:800,crop:'limit',quality:'auto',fetch_format:'auto'}]});
    res.json({url:r.secure_url});
  }catch(e){ res.status(500).json({error:'رفع الصورة فشل'}); }});
module.exports = app;
