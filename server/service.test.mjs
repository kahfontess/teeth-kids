import test from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { request as httpRequest } from 'node:http';
import { createApplication } from './index.mjs';

const picture='iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aJLkAAAAASUVORK5CYII=';
const draft=(extra={})=>({submissionId:randomUUID(),name:'Pessoa fictícia',address:'Endereço de teste 123',phone:'(202) 555-0100',photos:[],...extra});
async function fixture(t,options={}) {
  const app=createApplication(options);
  await new Promise(resolve=>app.server.listen(0,'127.0.0.1',resolve));
  const base=`http://127.0.0.1:${app.server.address().port}`;
  t.after(()=>app.close());
  const call=async(method,url,body,token,extra={})=>fetch(base+url,{method,headers:{...(body!==undefined?{'Content-Type':'application/json'}:{}),...(token?{Authorization:`Bearer ${token}`} :{}),...extra},body:body===undefined?undefined:JSON.stringify(body)});
  const session=async()=>{const response=await call('POST','/api/sessions',{});assert.equal(response.status,201);return(await response.json()).token;};
  const submit=async(token,payload=draft())=>{const response=await call('POST','/api/requests',payload,token);assert.equal(response.status,201);return(await response.json()).request;};
  return{app,base,call,session,submit};
}

test('a API exige sessão, expira e encerra tokens sem revelar detalhes internos',async t=>{
  let now=Date.now();const f=await fixture(t,{now:()=>now});
  assert.equal((await f.call('GET','/api/dentists')).status,401);
  const token=await f.session();assert.equal((await f.call('GET','/api/dentists',undefined,token)).status,200);
  now+=8*60*60*1000+1;assert.equal((await f.call('GET','/api/dentists',undefined,token)).status,401);
  const another=await f.session();await f.call('DELETE','/api/session',undefined,another);
  const response=await f.call('GET','/api/dentists',undefined,another);assert.equal(response.status,401);assert.ok(!(await response.text()).includes(another));
});
test('somente dados válidos chegam ao registro e a imagem tem tamanho/formato controlados',async t=>{
  const f=await fixture(t),token=await f.session();
  for(const patch of [{name:''},{address:'x'},{phone:'123'},{submissionId:'../../unsafe'},{photos:[{base64:Buffer.from('not an image').toString('base64')}]},{photos:Array(4).fill({base64:picture})},{photos:[{base64:Buffer.alloc(1024*1024+1).toString('base64')}]}]) {
    const response=await f.call('POST','/api/requests',draft(patch),token);assert.equal(response.status,422);
  }
});
test('reenvios simultâneos são idempotentes e não sobrescrevem uma solicitação com dados diferentes',async t=>{
  const f=await fixture(t),token=await f.session(),payload=draft();
  const responses=await Promise.all([f.call('POST','/api/requests',payload,token),f.call('POST','/api/requests',payload,token)]);
  assert.deepEqual(responses.map(x=>x.status).sort(),[200,201]);const results=await Promise.all(responses.map(x=>x.json()));
  assert.equal(results[0].request.id,results[1].request.id);
  assert.equal((await f.call('POST','/api/requests',{...payload,name:'Outro nome fictício'},token)).status,409);
});
test('uma sessão não consulta, escolhe referência ou avalia registros e fotos de outra',async t=>{
  const f=await fixture(t),owner=await f.session(),other=await f.session();
  const request=await f.submit(owner,draft({photos:[{base64:picture}]}));
  const photo=`/api/requests/${request.id}/photos/${request.photos[0].id}`;
  for(const [method,url,body] of [['GET',`/api/requests/${request.id}`],['GET',photo],['POST',`/api/requests/${request.id}/selection`,{dentistId:'teste-a'}],['POST',`/api/requests/${request.id}/review`,{dentistRating:5,appRating:4}]])assert.equal((await f.call(method,url,body,other)).status,404);
  const image=await f.call('GET',photo,undefined,owner);assert.equal(image.status,200);assert.equal(image.headers.get('content-type'),'image/png');assert.equal(image.headers.get('cache-control'),'no-store');
});
test('o fluxo de seleção e avaliação é validado no servidor e a repetição não duplica feedback',async t=>{
  const f=await fixture(t),token=await f.session(),request=await f.submit(token);
  const url=`/api/requests/${request.id}`,rating={dentistRating:5,appRating:4,dentistComment:'Teste fictício',appComment:'Fluxo de teste'};
  assert.equal((await f.call('POST',url+'/review',rating,token)).status,409);
  assert.equal((await f.call('POST',url+'/selection',{dentistId:'unknown'},token)).status,422);
  assert.equal((await f.call('POST',url+'/selection',{dentistId:'teste-a'},token)).status,200);
  for(const patch of [{appRating:0},{dentistRating:6},{dentistRating:2.5},{appComment:'x'.repeat(1001)}])assert.equal((await f.call('POST',url+'/review',{...rating,...patch},token)).status,422);
  const response=await f.call('POST',url+'/review',rating,token);assert.equal(response.status,200);assert.equal((await response.json()).duplicate,false);
  assert.equal((await(await f.call('POST',url+'/review',rating,token)).json()).duplicate,true);
  assert.equal((await f.call('POST',url+'/review',{...rating,appRating:1},token)).status,409);
  assert.equal((await f.call('POST',url+'/selection',{dentistId:'teste-b'},token)).status,409);
  assert.equal((await(await f.call('GET',url,undefined,token)).json()).request.status,'reviewed');
});
test('os registros continuam disponíveis após reiniciar o serviço local',async()=>{
  const dir=await mkdtemp(path.join(tmpdir(),'teeth-kids-test-'));let app;
  try{
    const file=path.join(dir,'test.sqlite');app=createApplication({database:file});
    const token=app.service.createSession().token,session=app.service.authenticate(token),first=app.service.createRequest(session,draft()).request;
    await app.close();app=createApplication({database:file});
    const next=app.service.authenticate(token);assert.equal(app.service.request(next,first.id).name,'Pessoa fictícia');
  }finally{
    if(app)await app.close();assert.equal(path.dirname(path.resolve(dir)),path.resolve(tmpdir()));assert.ok(path.basename(dir).startsWith('teeth-kids-test-'));await rm(dir,{recursive:true});
  }
});
test('host, origem, formato, corpo excessivo e tentativas de sessão são limitados',async t=>{
  const f=await fixture(t,{sessionLimit:2});
  // Node fetch normalizes Host; use an actual HTTP request for this boundary.
  const wrongHost=await new Promise((resolve,reject)=>{const req=httpRequest(new URL('/api/health',f.base),{headers:{Host:'outro.example'}},res=>{res.resume();res.on('end',()=>resolve(res.statusCode));});req.on('error',reject);req.end();});
  assert.equal(wrongHost,403);
  assert.equal((await f.call('POST','/api/sessions',{},undefined,{Origin:'https://evil.example'})).status,403);
  assert.equal((await fetch(f.base+'/api/sessions',{method:'POST',headers:{'Content-Type':'text/plain'},body:'{}'})).status,415);
  assert.equal((await fetch(f.base+'/api/sessions',{method:'POST',headers:{'Content-Type':'application/json'},body:'{broken'})).status,400);
  const preflight=await fetch(f.base+'/api/requests',{method:'OPTIONS',headers:{Origin:'http://localhost:9000'}});assert.equal(preflight.status,204);assert.equal(preflight.headers.get('access-control-allow-origin'),'http://localhost:9000');
  const token=await f.session();await f.session();assert.equal((await f.call('POST','/api/sessions',{})).status,429);
  assert.equal((await f.call('POST','/api/requests',{padding:'x'.repeat(4.5*1024*1024+1)},token)).status,413);
  assert.equal((await f.call('GET','/.local/teeth-kids.sqlite',undefined,token)).status,404);
});
