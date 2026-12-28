import { test } from 'node:test';
import assert from 'node:assert/strict';
import { once } from 'node:events';
import { service } from './api.mjs';

const device='ab'.repeat(16),key='01'.repeat(32),admin='02'.repeat(32),fcm='test_'.repeat(22);
const path='/v1/devices/'+device;
const notice={title:'ABC Trips',body:'Tài xế đang tới',bookingId:'T_120',url:'https://abc.vn/taxi.html?trip=T_120'};
async function start(t){
 let now=1e8;
 const sent=[];
 const s=service({filename:':memory:',adminKey:admin,clock:()=>now,send:async(m,dry)=>{
  if(m.notification.title==='expired')throw Object.assign(new Error('expired'),{code:'messaging/registration-token-not-registered'});
  sent.push({m,dry}); return 'test/message';
 }});
 s.listen(0,'127.0.0.1');await once(s,'listening');
 t.after(()=>s.close());
 async function call(method,url,auth,body,code=200){
  const res=await fetch('http://127.0.0.1:'+s.address().port+url,{method,headers:{'content-type':'application/json',authorization:'Bearer '+auth},body:body?JSON.stringify(body):undefined});
  const j=await res.json();assert.equal(res.status,code,JSON.stringify(j));return j;
 }
 await call('PUT',path,key,{platform:'android',token:fcm});
 return {call,sent,advance:()=>now+=3600001};
}
test('Thiết bị, liên kết đơn, cập nhật token và thu hồi',async t=>{
 const {call,sent}=await start(t);
 const {ticket}=await call('POST',path+'/ticket',key,{},201);
 const order={bookingId:notice.bookingId,ticket};
 await call('POST','/v1/bookings/bind',key,order,401);
 await call('POST','/v1/bookings/bind',admin,order,201);
 await call('POST','/v1/bookings/bind',admin,order,410);
 await call('POST','/v1/send',admin,{...notice,dryRun:true});
 assert.equal(sent[0].dry,true);assert.equal(sent[0].m.token,fcm);
 assert.equal(sent[0].m.data.url,notice.url);
 assert.equal(sent[0].m.android.notification.channelId,'trips_high');
 assert.equal(sent[0].m.apns.headers['apns-push-type'],'alert');
 await call('PUT',path,key,{platform:'ios',token:fcm+'2'});
 await call('POST','/v1/send',admin,notice);
 assert.equal(sent[1].m.token,fcm+'2');
 await call('DELETE',path,key);
 await call('POST','/v1/send',admin,notice,404);
});
test('Chặn sai khóa, trùng thiết bị và URL ngoài',async t=>{
 const {call,sent}=await start(t);
 await call('PUT',path,'bb'.repeat(32),{platform:'ios',token:fcm},403);
 await call('PUT','/v1/devices/'+'00'.repeat(16),key,{platform:'ios',token:fcm},409);
 await call('POST','/v1/send',key,notice,401);
 await call('POST','/v1/send',admin,{...notice,deviceId:device},400);
 const toDevice={...notice,deviceId:device,bookingId:undefined};
 for(const url of ['https://other.org/taxi.html','javascript:alert(1)','https://abc.vn/private','http://abc.vn/taxi.html'])await call('POST','/v1/send',admin,{...toDevice,url},400);
 assert.equal(sent.length,0);
 await call('POST','/v1/send',admin,toDevice);
 assert.equal(sent[0].dry,false);
});
test('Mã hết hạn và token bị Firebase thu hồi',async t=>{
 const {call,advance}=await start(t);
 const {ticket}=await call('POST',path+'/ticket',key,{},201);
 advance();
 await call('POST','/v1/bookings/bind',admin,{ticket,bookingId:'q'},410);
 const input={title:'expired',deviceId:device,body:notice.body};
 await call('POST','/v1/send',admin,input,410);
 await call('POST','/v1/send',admin,input,404);
});
