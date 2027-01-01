const test=require('node:test'); const assert=require('node:assert'); const app=require('../src/app');
async function withServer(fn){const server=app.listen(0);await new Promise(r=>server.once('listening',r));const base=`http://127.0.0.1:${server.address().port}/api`;try{await fn(base)}finally{server.close()}}
const call=async(base,path,{method='GET',token,body}={})=>{const res=await fetch(`${base}${path}`,{method,headers:{'Content-Type':'application/json',...(token?{Authorization:`Bearer ${token}`}:{})},...(body?{body:JSON.stringify(body)}:{})});return{status:res.status,body:await res.json()}};
test('admin dashboard creates customer delivery owner and overview is organized',async()=>{await withServer(async base=>{
 const admin=await call(base,'/auth/login',{method:'POST',body:{phone:'01033333333',password:'123456',role:'admin'}});assert.equal(admin.status,200);
 const suffix=String(Date.now()).slice(-8);
 const customer=await call(base,'/admin/customers',{method:'POST',token:admin.body.token,body:{name:'عميل من الإدارة',phone:`010${suffix}`,password:'Customer1234'}});
 assert.equal(customer.status,200,JSON.stringify(customer.body));assert.equal(customer.body.role,'user');assert.equal('passwordHash'in customer.body,false);
 const dup=await call(base,'/admin/customers',{method:'POST',token:admin.body.token,body:{name:'عميل مكرر',phone:`010${suffix}`,password:'Customer1234'}});assert.equal(dup.status,409);
 const login=await call(base,'/auth/login',{method:'POST',body:{phone:`010${suffix}`,password:'Customer1234',role:'user'}});assert.equal(login.status,200);
 const forbidden=await call(base,'/admin/customers',{method:'POST',token:login.body.token,body:{name:'ممنوع',phone:`011${suffix}`,password:'Customer1234'}});assert.equal(forbidden.status,403);
 const delivery=await call(base,'/admin/delivery',{method:'POST',token:admin.body.token,body:{name:'دليفري داشبورد',phone:`015${suffix}`,password:'Driver1234'}});assert.equal(delivery.status,200);assert.equal(delivery.body.role,'delivery');
 const owner=await call(base,'/admin/owners',{method:'POST',token:admin.body.token,body:{shopId:1,name:'صاحب داشبورد',phone:`012${suffix}`,password:'Owner1234'}});assert.equal(owner.status,200,JSON.stringify(owner.body));assert.equal(owner.body.role,'owner');
 const overview=await call(base,'/admin/overview',{token:admin.body.token});assert.equal(overview.status,200);
 for(const key of ['summary','statusCounts','perShop','perOwner','perDelivery','orders','products','users','categories']) assert.ok(key in overview.body,key);
 assert.ok(overview.body.summary.customers>=1);assert.ok(overview.body.summary.deliveryDrivers>=1);assert.ok(overview.body.summary.owners>=1);
 assert.equal(typeof overview.body.summary.availableDeliveryDrivers,'number');assert.equal(typeof overview.body.summary.waitingDeliveryOrders,'number');
 assert.ok(overview.body.users.some(u=>u.id===customer.body.id&&u.role==='user'));
 assert.ok(overview.body.perDelivery.some(u=>u.id===delivery.body.id&&'todayEarnings'in u));
})});
