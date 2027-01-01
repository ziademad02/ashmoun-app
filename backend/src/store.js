const { commissionFor } = require('./commission');
// تخزين مؤقت للتجربة. في الإنتاج نفس الجداول في MySQL (database/schema.sql).
const categories = [
  {id:1,name:'سوبر ماركت',icon:'🛒',delivery:true},
  {id:2,name:'صيدلية',icon:'💊',delivery:true},
  {id:3,name:'مطاعم',icon:'🍔',delivery:true},
  {id:4,name:'تدريب',icon:'🎓',delivery:false},
  {id:5,name:'رياضة',icon:'🏋️',delivery:false},
  {id:6,name:'خدمات',icon:'🔧',delivery:false},
];
const shops = [
  {id:1,categoryId:1,name:'سوبر ماركت النور',description:'كل طلبات البيت',phone:'01000000000',imageUrl:null,delivery:true},
  {id:2,categoryId:2,name:'صيدلية الشفاء',description:'أدوية ومستلزمات',phone:'01000000001',imageUrl:null,delivery:true},
  {id:3,categoryId:5,name:'جيم الأبطال',description:'تمرين وكباتن',phone:'01000000002',imageUrl:null,delivery:false},
  {id:4,categoryId:6,name:'سباك أشمون',description:'صيانة وتركيب',phone:'01000000003',imageUrl:null,delivery:false},
];
const products = [
  {id:1,shopId:1,name:'سكر 1 كيلو',price:35,imageUrl:null},
  {id:2,shopId:1,name:'زيت 1 لتر',price:90,imageUrl:null},
  {id:3,shopId:3,name:'اشتراك شهري',price:300,imageUrl:null},
];
const reviews = [
  {id:1,shopId:1,customerName:'أحمد',stars:5,comment:'توصيل سريع'},
  {id:2,shopId:1,customerName:'سارة',stars:4,comment:'أسعار كويسة'},
];
const orders = []; const locations = {};
let nextOrderId = 1, nextProductId = 100, nextReviewId = 100;
const STATUSES = ['pending','accepted','rejected','preparing','out_for_delivery','delivered'];
function shopWithRating(shop){ const r=reviews.filter(x=>x.shopId===shop.id);
  const rating=r.length?r.reduce((a,b)=>a+b.stars,0)/r.length:0;
  return {...shop,rating:Math.round(rating*10)/10,ratingCount:r.length}; }
function listShops({categoryId,sort}={}){ let list=shops.map(shopWithRating);
  if(categoryId) list=list.filter(s=>s.categoryId===Number(categoryId));
  if(sort==='rating') list.sort((a,b)=>b.rating-a.rating||b.ratingCount-a.ratingCount);
  return list; }
function createOrder(body, commissionPercent=10){
  if(!body.shopId||!body.customerName||!body.customerPhone||!body.text) throw new Error('بيانات ناقصة');
  const shop=shops.find(s=>s.id===Number(body.shopId)); if(!shop) throw new Error('المحل مش موجود');
  const total=body.total==null?null:Number(body.total);
  const order={id:nextOrderId++,shopId:shop.id,customerName:body.customerName,customerPhone:body.customerPhone,
    address:body.address||'',text:body.text,status:'pending',total,
    commission:total==null?0:commissionFor(total,commissionPercent),createdAt:new Date().toISOString()};
  orders.unshift(order); return order; }
function setOrderStatus(id,status,total,commissionPercent=10){
  if(!STATUSES.includes(status)) throw new Error('حالة غير صحيحة');
  const order=orders.find(o=>o.id===Number(id)); if(!order) throw new Error('الطلب مش موجود');
  order.status=status;
  if(total!=null){ order.total=Number(total); order.commission=commissionFor(order.total,commissionPercent); }
  return order; }
function adminSummary(){ const delivered=orders.filter(o=>o.status!=='rejected');
  return {orders:orders.length,shops:shops.length,
    sales:delivered.reduce((a,o)=>a+(o.total||0),0),
    commission:Math.round(delivered.reduce((a,o)=>a+(o.commission||0),0)*100)/100}; }
module.exports={categories,shops,products,reviews,orders,locations,STATUSES,listShops,shopWithRating,createOrder,setOrderStatus,adminSummary,
  addProduct:(shopId,b)=>{const p={id:nextProductId++,shopId:Number(shopId),name:b.name,price:Number(b.price)||0,imageUrl:b.imageUrl||null};products.push(p);return p;},
  addReview:(shopId,b)=>{const r={id:nextReviewId++,shopId:Number(shopId),customerName:b.customerName,stars:Math.min(5,Math.max(1,Number(b.stars)||5)),comment:b.comment||''};reviews.push(r);return r;}};
