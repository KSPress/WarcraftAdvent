import { createHash, createHmac, timingSafeEqual } from "node:crypto";
const cookieName = "wa_invited";
const age = 7 * 24 * 3600;
const now = () => Math.floor(Date.now()/1000);
const hash = text => createHash("sha256").update(text).digest();
const same = (a,b) => timingSafeEqual(hash(a),hash(b));
const page = (error="") => `<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Warcraft Adventures — Private access</title><style>
:root{color-scheme:dark;font-family:system-ui,sans-serif;background:#151c24;color:#f2e7d7}body{margin:0;min-height:100dvh;display:grid;place-items:center}main{box-sizing:border-box;width:min(90%,420px);padding:32px;background:#242629;border:1px solid #987747;border-radius:14px}h1{font-family:Georgia,serif;font-size:32px;color:#eacb8b;margin:0 0 18px}label,input,button{display:block;width:100%;box-sizing:border-box}label{margin:18px 0 8px}input,button{font:inherit;border-radius:7px;padding:14px;border:1px solid #987747}button{margin-top:20px;background:#d8b477;color:#151c24;font-weight:700;cursor:pointer}.error{color:#ffb6ad}</style><main><h1>Warcraft Adventures</h1><p>Private tabletop campaign. Enter the access code supplied by your Game Master.</p>${error ? `<p class="error" role="alert">${error}</p>` : ""}<form method="post" action="/access"><label for="code">Campaign access code</label><input id="code" name="code" type="password" maxlength="128" autocomplete="current-password" required><button>Enter the world</button></form></main></html>`;

export function privateAccess(secret) {
  if (typeof secret !== "string" || secret.length < 32 || secret.length > 128) throw Error("Private access code must have 32–128 characters.");
  const signature = stamp => createHmac("sha256",secret).update(stamp).digest("hex");
  const limits = new Map();
  function issued(cookie) {
    const entry = (cookie ?? "").split(";").map(v=>v.trim()).find(v=>v.startsWith(cookieName+"="))?.slice(cookieName.length+1);
    const match = /^(\d{1,12})\.([a-f0-9]{64})$/.exec(entry ?? "");
    return Boolean(match && Number(match[1])>=now() && Number(match[1])<=now()+age && same(match[2],signature(match[1])));
  }
  function html(res,status,error="") {
    res.writeHead(status,{"Content-Type":"text/html; charset=utf-8","Cache-Control":"no-store","Content-Security-Policy":"default-src 'none'; style-src 'unsafe-inline'; form-action 'self'; base-uri 'none'; frame-ancestors 'none'"});
    res.end(page(error));
  }
  return async (req,res,path)=>{
    if (path==="/access" && req.method==="POST") {
      const remote=req.socket.remoteAddress??"local";
      const time=now();
      for (const [key,e] of limits) if(e.until<=time) limits.delete(key);
      const entry=limits.get(remote)??{n:0,until:time+60};
      if(limits.size>=4096 && !limits.has(remote)) {html(res,429,"Try again in a minute.");return true;}
      entry.n++;limits.set(remote,entry);
      if(entry.n>25){html(res,429,"Try again in a minute.");return true;}
      if (!req.headers["content-type"]?.startsWith("application/x-www-form-urlencoded")) {html(res,400,"Invalid request.");return true;}
      let bytes=0;const chunks=[];
      for await(const chunk of req.iterator({destroyOnReturn:false})){
        bytes+=chunk.length;
        if(bytes>2048){html(res,413,"Request too large.");return true;}
        chunks.push(chunk);
      }
      const value=new URLSearchParams(Buffer.concat(chunks).toString("utf8")).get("code")??"";
      if(!same(value,secret)){html(res,403,"Incorrect access code.");return true;}
      const stamp=String(now()+age);
      res.writeHead(303,{"Location":"/","Cache-Control":"no-store","Set-Cookie":`${cookieName}=${stamp}.${signature(stamp)}; Path=/; HttpOnly; Secure; SameSite=Lax; Max-Age=${age}`});res.end();return true;
    }
    if(path==="/access/logout" && req.method==="POST"){
      res.writeHead(303,{"Location":"/","Cache-Control":"no-store","Set-Cookie":`${cookieName}=; Path=/; HttpOnly; Secure; SameSite=Lax; Max-Age=0`});res.end();return true;
    }
    if(path==="/access" && req.method==="GET"){html(res,200);return true;}
    if(issued(req.headers.cookie)) return false;
    if((path==="/"||path==="/index.html") && req.method==="GET"){html(res,200);return true;}
    res.writeHead(401,{"Content-Type":"application/json","Cache-Control":"no-store"});
    res.end(JSON.stringify({error:"Private campaign access required. Open the website and enter your access code."}));return true;
  };
}
