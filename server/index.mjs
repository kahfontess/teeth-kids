import { serveLocalInterface } from './static.mjs';
import http from 'node:http';
import path from 'node:path';
import { pathToFileURL, fileURLToPath } from 'node:url';
import { openService, InputError, dentists } from './service.mjs';

const loopbacks = new Set(['localhost','127.0.0.1','[::1]','10.0.2.2']);
const allowedOrigin = value => { try { const url = new URL(value); return url.protocol === 'http:' && loopbacks.has(url.hostname); } catch { return false; } };
export function createApplication({ database = ':memory:', now, sessionLimit = 30, staticDirectory }  = {}) {
  const service = openService(database, now);
  const windows = new Map();
  const server = http.createServer(async (req, res) => {
    const security = { 'X-Content-Type-Options':'nosniff', 'Cache-Control':'no-store', 'Referrer-Policy':'no-referrer' };
    const json = (data, status = 200, extra = {}) => { res.writeHead(status, { ...security, 'Content-Type':'application/json; charset=utf-8', ...extra }); res.end(JSON.stringify(data)); };
    const host = req.headers.host || '';
    if (!/^(?:localhost|127\.0\.0\.1|\[::1\]|10\.0\.2\.2)(?::\d{1,5})?$/.test(host)) return json({error:'Endereço local inválido.'},403);
    const origin = req.headers.origin;
    if (origin && !allowedOrigin(origin)) return json({error:'Origem não permitida.'},403);
    if (origin) { res.setHeader('Access-Control-Allow-Origin',origin); res.setHeader('Vary','Origin'); }
    if (req.method === 'OPTIONS') {
      res.writeHead(204, { ...security, 'Access-Control-Allow-Methods':'GET, POST, DELETE, OPTIONS', 'Access-Control-Allow-Headers':'Authorization, Content-Type' });
      return res.end();
    }
    const url = new URL(req.url, 'http://localhost');
    if (serveLocalInterface(req,res,staticDirectory,url)) return;
    const read = async () => {
      if (!req.headers['content-type']?.startsWith('application/json')) throw new InputError('Use JSON.',415);
      let size=0; const chunks=[];
      for await (const chunk of req) { size += chunk.length; if (size <= 4.5 * 1024 * 1024) chunks.push(chunk); }
      if(size > 4.5 * 1024 * 1024) throw new InputError('Envio muito grande.',413);
      try { return JSON.parse(Buffer.concat(chunks).toString('utf8')); } catch { throw new InputError('JSON inválido.',400); }
    };
    try {
      if (req.method === 'GET' && url.pathname === '/api/health') return json({status:'ok',environment:'local-test'});
      if (req.method === 'POST' && url.pathname === '/api/sessions') {
        await read();
        const stamp = Date.now(), key=req.socket.remoteAddress;
        for (const [ip,window] of windows) if(stamp-window.start>600000) windows.delete(ip);
        const window=windows.get(key)||{start:stamp,count:0}; windows.set(key,window);
        if(++window.count>sessionLimit) return json({error:'Muitas sessões. Aguarde para tentar novamente.'},429,{'Retry-After':'600'});
        return json(service.createSession(),201);
      }
      if (!url.pathname.startsWith('/api/')) return json({error:'Recurso não encontrado.'},404);
      const session=service.authenticate(req.headers.authorization?.replace(/^Bearer /,''));
      if (req.method === 'DELETE' && url.pathname === '/api/session') { service.endSession(session); return json({ended:true}); }
      if (req.method === 'GET' && url.pathname === '/api/dentists') return json({dentists,environment:'local-test'});
      if (req.method === 'POST' && url.pathname === '/api/requests') {
        const result=service.createRequest(session,await read()); return json(result,result.created?201:200);
      }
      const requestMatch = url.pathname.match(/^\/api\/requests\/([A-Za-z0-9-]+)$/);
      if(requestMatch && req.method==='GET') return json({request:service.request(session,requestMatch[1])});
      const selectMatch=url.pathname.match(/^\/api\/requests\/([A-Za-z0-9-]+)\/selection$/);
      if(selectMatch && req.method==='POST') return json({request:service.selectDentist(session,selectMatch[1],(await read()).dentistId)});
      const reviewMatch=url.pathname.match(/^\/api\/requests\/([A-Za-z0-9-]+)\/review$/);
      if(reviewMatch && req.method==='POST') return json(service.review(session,reviewMatch[1],await read()));
      const photoMatch=url.pathname.match(/^\/api\/requests\/([A-Za-z0-9-]+)\/photos\/([A-Za-z0-9-]+)$/);
      if(photoMatch && req.method==='GET') { const photo=service.photo(session,photoMatch[1],photoMatch[2]); res.writeHead(200,{...security,'Content-Type':photo.type,'Content-Disposition':'inline'}); return res.end(photo.body); }
      return json({error:'Recurso não encontrado.'},404);
    } catch(error) { return json({error:error instanceof InputError?error.message:'Não foi possível concluir. Tente novamente.'}, error instanceof InputError?error.status:500); }
  });
  server.requestTimeout=15000;
  return { server, service, async close() { if(server.listening) await new Promise((resolve,reject)=>server.close(error=>error?reject(error):resolve())); service.close(); } };
}
if (process.argv[1] && import.meta.url === pathToFileURL(path.resolve(process.argv[1])).href) {
  const root=fileURLToPath(new URL('../',import.meta.url));
  const app=createApplication({database:process.env.TEETH_DATABASE || path.join(root,'.local/teeth-kids.sqlite'),staticDirectory:path.join(root,'.local/web')});
  app.server.listen(Number(process.env.PORT||18091),'127.0.0.1',()=>console.log(`Teeth Kids · API local de testes · http://127.0.0.1:${app.server.address().port}`));
  process.on('SIGINT',async()=>{await app.close();process.exit(0);});
  process.on('SIGTERM',async()=>{await app.close();process.exit(0);});
}
