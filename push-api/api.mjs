import { createServer } from 'node:http';
import { DatabaseSync } from 'node:sqlite';
import { createHash, randomBytes, timingSafeEqual } from 'node:crypto';

const hash = s => createHash('sha256').update(s).digest('hex');
const same = (a,b) => timingSafeEqual(Buffer.from(hash(a)),Buffer.from(hash(b)));
const token = () => randomBytes(32).toString('hex');
const idOK = s => typeof s === 'string' && /^[a-f0-9]{32}$/.test(s);
const keyOK = s => typeof s === 'string' && /^[a-f0-9]{64}$/.test(s);
const rideOK = s => typeof s === 'string' && /^[A-Za-z0-9_-]{1,64}$/.test(s);
function requireThat(ok,status,error){ if(!ok) throw Object.assign(new Error(error),{status}); }
const isText=(s,n)=> typeof s==='string' && s.trim().length>0 && s.length<=n && !/[\u0000-\u001f]/.test(s);

export function messageOf(body, fcm){
  const {title,body:text,url='https://abc.vn/taxi.html'}=body;
  requireThat(isText(title,80)&&isText(text,240)&&isText(url,1024),400,'invalid_message');
  let u;
  try {u=new URL(url);}catch{requireThat(false,400,'invalid_url');}
  requireThat(u.origin==='https://abc.vn'&&!u.username&&!u.password&&
    ['https://abc.vn/taxi.html','https://abc.vn/dat-xe-taxi.html'].includes(u.origin+u.pathname),400,'invalid_url');
  const msg={token:fcm,notification:{title:title.trim(),body:text.trim()},
    data:{url:u.href},
    android:{priority:'high',ttl:15*60*1000,notification:{channelId:'trips_high',icon:'ic_stat_taxi',color:'#13315B',sound:'default'}},
    apns:{headers:{'apns-priority':'10','apns-push-type':'alert','apns-expiration':String(Math.floor(Date.now()/1000)+900)},payload:{aps:{sound:'default'}}}};
  requireThat(Buffer.byteLength(JSON.stringify(msg))<3900,400,'message_too_large');
  return msg;
}
async function readBody(req){
  requireThat(req.headers['content-type']?.split(';')[0].trim()==='application/json',415,'json_only');
  let bytes=0; const chunks=[];
  for await(const chunk of req){
    bytes+=chunk.length; requireThat(bytes<=8192,413,'body_too_large'); chunks.push(chunk);
  }
  let input;
  try{input=JSON.parse(Buffer.concat(chunks).toString('utf8'));}catch{requireThat(false,400,'invalid_json');}
  requireThat(input&&typeof input==='object'&&!Array.isArray(input),400,'invalid_body');
  return input;
}

export function service({filename, adminKey, send, clock=Date.now}){
  requireThat(keyOK(adminKey),500,'ADMIN_KEY phải là 64 ký tự hex viết thường');
  const db=new DatabaseSync(filename);
  db.exec(`PRAGMA journal_mode=WAL; PRAGMA foreign_keys=ON; PRAGMA busy_timeout=5000;
  CREATE TABLE IF NOT EXISTS devices(
    id TEXT PRIMARY KEY, secret_hash TEXT NOT NULL, fcm TEXT UNIQUE NOT NULL,
    platform TEXT NOT NULL, updated INTEGER NOT NULL
  );
  CREATE TABLE IF NOT EXISTS tickets(
    digest TEXT PRIMARY KEY, device TEXT REFERENCES devices(id) ON DELETE CASCADE, expiry INTEGER NOT NULL
  );
  CREATE TABLE IF NOT EXISTS rides(
    id TEXT PRIMARY KEY, device TEXT REFERENCES devices(id) ON DELETE CASCADE, expiry INTEGER NOT NULL
  );
  CREATE INDEX IF NOT EXISTS ticket_exp ON tickets(expiry);
  CREATE INDEX IF NOT EXISTS ride_exp ON rides(expiry);`);
  const run=(sql,...args)=>db.prepare(sql).run(...args);
  const get=(sql,...args)=>db.prepare(sql).get(...args);
  const lookup=id=>get('SELECT * FROM devices WHERE id=?',id);
  function cleanup(){
    const t=clock();
    run('DELETE FROM tickets WHERE expiry<=?',t);
    run('DELETE FROM rides WHERE expiry<=?',t);
    run('DELETE FROM devices WHERE updated<?',t-90*86400000);
  }
  cleanup();
  const timer=setInterval(cleanup,3600000); timer.unref();
  const server=createServer(async(req,res)=>{
    const reply=(code,body)=>{
      res.writeHead(code,{'content-type':'application/json; charset=utf-8','cache-control':'no-store','x-content-type-options':'nosniff'});
      res.end(JSON.stringify(body));
    };
    try{
      const path=req.url,verb=req.method;
      if(verb==='GET'&&path==='/v1/health')return reply(200,{ok:true});
      const auth=req.headers.authorization?.match(/^Bearer ([a-f0-9]{64})$/)?.[1];
      const route=path.match(/^\/v1\/devices\/([a-f0-9]{32})(\/ticket)?$/);
      if(route){
        requireThat(auth&&!same(adminKey,auth),401,'device_auth');
        const id=route[1];
        const owns=row=>row&&same(row.secret_hash,hash(auth));
        if(verb==='PUT'&&!route[2]){
          const {token:fcm,platform}=await readBody(req);
          requireThat(isText(fcm,2048)&&fcm.length>=32&&!/\s/.test(fcm)&&['ios','android'].includes(platform),400,'invalid_device');
          const row=lookup(id);
          requireThat(!row||owns(row),403,'wrong_device_key');
          const other=get('SELECT id FROM devices WHERE fcm=?',fcm);
          requireThat(!other||other.id===id,409,'token_conflict');
          run(`INSERT INTO devices VALUES (?,?,?,?,?) ON CONFLICT(id) DO UPDATE SET
            fcm=excluded.fcm, platform=excluded.platform, updated=excluded.updated`,id,hash(auth),fcm,platform,clock());
          return reply(200,{ok:true,deviceId:id});
        }
        const row=lookup(id);
        if(verb==='DELETE'&&!route[2]&&!row)return reply(200,{ok:true});
        requireThat(owns(row),403,'wrong_device_key');
        if(verb==='DELETE'&&!route[2]){
          run('DELETE FROM devices WHERE id=?',id);
          return reply(200,{ok:true});
        }
        if(verb==='POST'&&route[2]){
          const ticket=token();
          run('DELETE FROM tickets WHERE device=? AND expiry<=?',id,clock());
          run('INSERT INTO tickets VALUES(?,?,?)',hash(ticket),id,clock()+3600000);
          return reply(201,{ticket,expiresIn:3600});
        }
      }
      requireThat(verb==='POST'&&['/v1/bookings/bind','/v1/send'].includes(path),404,'not_found');
      requireThat(auth&&same(adminKey,auth),401,'admin_auth');
      const input=await readBody(req);
      const {bookingId,deviceId,ticket}=input;
      if(path==='/v1/bookings/bind'){
        requireThat(rideOK(bookingId)&&keyOK(ticket),400,'invalid_binding');
        db.exec('BEGIN IMMEDIATE');
        try{
          const rec=get('SELECT device FROM tickets WHERE digest=? AND expiry>?',hash(ticket),clock());
          requireThat(rec,410,'ticket_invalid_or_expired');
          requireThat(!get('SELECT 1 FROM rides WHERE id=?',bookingId),409,'booking_already_bound');
          run('INSERT INTO rides VALUES(?,?,?)',bookingId,rec.device,clock()+30*86400000);
          run('DELETE FROM tickets WHERE digest=?',hash(ticket));
          db.exec('COMMIT');
        }catch(e){db.exec('ROLLBACK');throw e;}
        return reply(201,{ok:true,bookingId});
      }
      requireThat((idOK(deviceId)&&bookingId===undefined)||(rideOK(bookingId)&&deviceId===undefined),400,'one_target_required');
      requireThat(input.dryRun===undefined||typeof input.dryRun==='boolean',400,'dry_run_boolean');
      const target=deviceId?lookup(deviceId):get('SELECT d.* FROM devices d JOIN rides r ON d.id=r.device WHERE r.id=? AND r.expiry>?',bookingId,clock());
      requireThat(target,404,'unknown_target');
      const dry=input.dryRun===true;
      const msg=messageOf(input,target.fcm);
      try{
        const messageId=await send(msg,dry);
        return reply(200,{ok:true,dryRun:dry,messageId});
      }catch(e){
        if(['messaging/registration-token-not-registered','messaging/invalid-registration-token'].includes(e.code)){
          if(!dry)run('DELETE FROM devices WHERE id=? AND fcm=?',target.id,target.fcm);
          return reply(410,{error:'device_unregistered'});
        }
        const code=/^messaging\/[a-z-]+$/.test(e.code??'')?e.code:'fcm_error';
        return reply(502,{error:code});
      }
    }catch(e){
      const valid=Number.isInteger(e.status)&&e.status>=400&&e.status<500;
      reply(valid?e.status:500,{error:valid?e.message:'server_error'});
    }
  });
  server.requestTimeout=15000;
  server.headersTimeout=10000;
  server.on('close',()=>{clearInterval(timer);db.close();});
  return server;
}

