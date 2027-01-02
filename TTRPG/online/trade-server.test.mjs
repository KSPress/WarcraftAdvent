// Handler-level smoke test with a temporary SQLite database; no TCP socket needed.
import assert from "node:assert/strict";
import { Readable } from "node:stream";
import { mkdtemp, mkdir, rm, writeFile } from "node:fs/promises";
import { join } from "node:path";
import { createGameHost } from "./server.mjs";
export async function verifyTradeHost(temporaryRoot) {
  const directory=await mkdtemp(join(temporaryRoot,"wa-trade-test-"));
  const web=join(directory,"web");
  await mkdir(web);await writeFile(join(web,"index.html"),"Warcraft Adventures");
  const secret="fixture-private-access-code-123456789";
  const server=await createGameHost({database:join(directory,"private","db.sqlite"),web,inviteSecret:secret,
    tradeCatalog:{potion:{name:"Potion",stack:5,bag:0}}});
  let cookie="";
  async function call(path,method="GET",data,token,anonymous=false,form=false) {
    const body=data===undefined?"":form?new URLSearchParams(data).toString():JSON.stringify(data);
    const req=Readable.from(body?[Buffer.from(body)]:[]);
    Object.assign(req,{url:path,method,socket:{remoteAddress:"127.0.0.1"},headers:{"content-type":form?"application/x-www-form-urlencoded":"application/json"}});
    if(cookie&&!anonymous) req.headers.cookie=cookie;
    if(token) req.headers.authorization="Bearer "+token;
    return await new Promise(resolve=>{
      const res={headers:{},statusCode:200,headersSent:false,
        setHeader(k,v){this.headers[k]=v;},writeHead(status,headers={}){this.statusCode=status;Object.assign(this.headers,headers);this.headersSent=true;return this;},
        end(payload=""){let json;try{json=JSON.parse(payload.toString());}catch{json={text:payload.toString()};}resolve({...json,code:this.statusCode,headers:this.headers});},
        destroy(){resolve({code:500});}};
      server.emit("request",req,res);
    });
  }
  try {
    assert.equal((await call("/api/health","GET",undefined,undefined,true)).code,401);
    assert.equal((await call("/")).code,200);
    assert.equal((await call("/access","POST",{code:"wrong"},undefined,true,true)).code,403);
    const access=await call("/access","POST",{code:secret},undefined,true,true);
    assert.equal(access.code,303);
    cookie=access.headers["Set-Cookie"].split(";")[0];assert.match(access.headers["Set-Cookie"],/HttpOnly; Secure/);
    assert.equal((await call("/api/health")).code,200);
    const auth=async username=>await call("/api/auth/register","POST",{username,password:"test-password-123456"});
    const a=await auth("alice"), b=await auth("bobby"), outsider=await auth("outsider");
    assert.equal(a.code,200);assert.equal(b.code,200);
    const character=(name,identity,bag,coin)=>({name,identity,race:"Human",class:"Warrior",kind:"Hero",stats:{},bag,equip:{},hp:10,coin});
    const snapshotA={party:[character("Alice","hero-a",[{id:"potion",qty:4}],5)],active:0,trade_version:0};
    const snapshotB={party:[character("Bob","hero-b",[],50),character("Alt","hero-alt",[],25),
      {...character("Pet","pet",[],0),kind:"Companion"}],active:1,trade_version:0};
    async function save(token,snapshot,revision){return call("/api/chronicle","PUT",{revision,snapshot},token);}
    assert.equal((await save(a.token,snapshotA,0)).revision,1);
    assert.equal((await save(b.token,snapshotB,0)).revision,1);
    const party=await call("/api/party","POST",{name:"First party"},a.token);
    assert.equal((await call("/api/party/join","POST",{invite:party.party.invite},b.token)).code,200);
    const offerData={recipient:"bobby",fromHero:"hero-a",toHero:"hero-b",item:"potion",qty:2,price:10,revision:1};
    assert.equal((await call("/api/trade","POST",{...offerData,recipient:"outsider"},a.token)).code,403);
    const roster=(await call("/api/party","GET",undefined,a.token)).party.members.find(m=>m.username==="bobby");
    assert.deepEqual(roster.characters,[{identity:"hero-b",name:"Bob",class:"Warrior"},{identity:"hero-alt",name:"Alt",class:"Warrior"}]);
    assert.equal(roster.trade_hero,"hero-alt");
    for (const toHero of ["pet","missing",undefined]) {
      assert.equal((await call("/api/trade","POST",{...offerData,toHero},a.token)).code,409);
    }
    const offer=await call("/api/trade","POST",offerData,a.token);assert.equal(offer.code,200);
    const id=offer.party.trades[0].id;
    const retry=await call("/api/trade","POST",offerData,a.token);
    assert.deepEqual(retry.party.trades.map(t=>t.id),[id]);
    const incoming=await call("/api/party","GET",undefined,b.token);assert.equal(incoming.party.trades[0].incoming,true);
    assert.equal((await call("/api/trade/respond","POST",{id,decision:"accept",revision:1},outsider.token)).code,404);
    assert.equal((await call("/api/trade/respond","POST",{id,decision:"accept",revision:1},a.token)).code,403);
    assert.equal((await call("/api/trade/respond","POST",{id,decision:"accept",revision:1},b.token)).code,409);
    snapshotB.active=0;
    assert.equal((await save(b.token,snapshotB,1)).revision,2);
    const accepted=await call("/api/trade/respond","POST",{id,decision:"accept",revision:2},b.token);
    assert.deepEqual(accepted.snapshot.party[1],snapshotB.party[1]);
    assert.equal(accepted.code,200);assert.equal(accepted.revision,3);
    assert.equal(accepted.snapshot.party[0].coin,40);assert.equal(accepted.snapshot.party[0].bag[0].qty,2);
    assert.equal((await call("/api/trade/respond","POST",{id,decision:"accept",revision:3},b.token)).code,409);
    const seller=await call("/api/chronicle","GET",undefined,a.token);
    assert.equal(seller.revision,2);assert.equal(seller.snapshot.party[0].coin,15);assert.equal(seller.snapshot.party[0].bag[0].qty,2);
    assert.equal((await save(a.token,snapshotA,2)).code,409);
    assert.equal((await call("/api/chronicle/status","GET",undefined,a.token)).revision,2);
    const cancelled=await call("/api/trade","POST",{...offerData,revision:2},a.token);
    const cid=cancelled.party.trades.find(t=>t.status==="pending").id;
    assert.equal((await call("/api/trade/respond","POST",{id:cid,decision:"cancel",revision:2},a.token)).code,200);
    assert.equal((await call("/api/trade/respond","POST",{id:cid,decision:"accept",revision:3},b.token)).code,409);
    console.log("Trade, database, access gate and stale-save handler checks passed.");
  }finally{server.emit("close");await rm(directory,{recursive:true,force:true});}
}
