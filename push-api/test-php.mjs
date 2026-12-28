// Chỉ chạy trên máy phát triển, cổng 8787 phải trống. Không cần Firebase.
import { service } from './api.mjs';
import { randomBytes } from 'node:crypto';
import { once } from 'node:events';
import { execFile } from 'node:child_process';
import { promisify } from 'node:util';
import { fileURLToPath } from 'node:url';
import assert from 'node:assert/strict';

const hex=n=>randomBytes(n).toString('hex');
const adminKey=hex(32), secret=hex(32), device=hex(16);
const received=[];
const api=service({filename:':memory:', adminKey, send:async m=>{
  received.push(m);return 'mock-message';
}});
api.listen(8787,'127.0.0.1');
await once(api,'listening');
try {
  const headers={'Content-Type':'application/json',Authorization:'Bearer '+secret};
  const url='http://127.0.0.1:8787/v1/devices/'+device;
  const first=await fetch(url,{method:'PUT',headers,body:JSON.stringify({platform:'ios',token:hex(64)})});
  assert.equal(first.status,200);
  const ticket=await (await fetch(url+'/ticket',{method:'POST',headers})).json();
  assert.ok(ticket.ticket);
  const php=fileURLToPath(new URL('../website/private/integration.example.php',import.meta.url));
  await promisify(execFile)(process.env.PHP_BINARY || 'php', ['-r',
    `require $argv[1]; onNewTaxiBooking("ABC1", ["abc_push_ticket" => getenv("TEST_TICKET")]);
     onNewTaxiBooking("ABC2", []);
     if (!onTaxiArrived("ABC1")) exit(1);`,php],
    {env:{...process.env,TEST_TICKET:ticket.ticket,ABC_PUSH_ADMIN_KEY:adminKey}});
  assert.equal(received.length,2);
  for(const m of received) assert.equal(m.data.url,'https://abc.vn/taxi.html?trip=TX_ABC1');
  console.log('Đạt • PHP lưu liên kết, gửi xác nhận và báo xe tới. Không gửi cho khách thiếu ticket.');
}finally{api.close();}
