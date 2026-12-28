import { initializeApp, applicationDefault } from 'firebase-admin/app';
import { getMessaging } from 'firebase-admin/messaging';
import { mkdirSync } from 'node:fs';
import { dirname } from 'node:path';
import { service } from './api.mjs';

process.umask(0o077);
const {FIREBASE_PROJECT_ID:projectId,ADMIN_KEY:adminKey,DB_FILE:filename='./data/trips.sqlite',PORT='8787'}=process.env;
if(!projectId)throw new Error('Thiếu FIREBASE_PROJECT_ID');
const app=initializeApp({projectId,credential:applicationDefault()});
mkdirSync(dirname(filename),{recursive:true,mode:0o700});
const server=service({adminKey,filename,send:(msg,dry)=>getMessaging(app).send(msg,dry)});
server.listen(Number(PORT),'127.0.0.1',()=>console.log('ABC Trips API 127.0.0.1:'+PORT));
for(const sig of ['SIGTERM','SIGINT'])process.once(sig,()=>server.close());

