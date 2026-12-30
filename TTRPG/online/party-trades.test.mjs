import assert from "node:assert/strict";
import { completeTrade, validateOffer, selectedHero } from "./party-trades.mjs";
export function runTradeChecks() {
  const catalogue = { potion:{name:"Potion",stack:5,bag:0}, bag:{name:"Bag",stack:1,bag:4}, rock:{name:"Rock",stack:1,bag:0} };
  const hero = (identity,bag,coin=0,equip={})=>({identity,name:identity,kind:"Hero",bag,coin,equip});
  const source = {party:[hero("a",[{id:"potion",qty:4},{id:"potion",qty:3}],10)],active:0};
  const target = {party:[hero("b",[{id:"potion",qty:4}],100)],active:0};
  const offer = {fromHero:"a",toHero:"b",item:"potion",qty:6,price:20};
  const moved = completeTrade(catalogue,source,target,offer);
  assert.equal(moved.source.party[0].bag[0].qty,1);
  assert.equal(JSON.stringify(moved.target.party[0].bag),JSON.stringify([{id:"potion",qty:5},{id:"potion",qty:5}]));
  assert.equal(moved.source.party[0].coin,30);assert.equal(moved.target.party[0].coin,80);
  assert.equal(moved.source.trade_version,1);assert.equal(moved.target.trade_version,1);
  assert.equal(source.party[0].bag[0].qty,4);assert.equal(target.party[0].coin,100);
  assert.throws(()=>completeTrade(catalogue,source,target,{...offer,price:101}),/enough copper/);
  assert.throws(()=>completeTrade(catalogue,source,target,{...offer,qty:8}),/quantity/);
  assert.throws(()=>completeTrade(catalogue,source,target,{...offer,qty:-1}),/quantity/);
  assert.throws(()=>completeTrade(catalogue,source,target,{...offer,toHero:"other"}),/no longer available/);
  const full={party:[hero("b",Array.from({length:16},()=>({id:"rock",qty:1})),100)]};
  assert.throws(()=>completeTrade(catalogue,source,full,offer),/insufficient backpack/);
  full.party[0].equip.bag1="bag";
  assert.equal(completeTrade(catalogue,source,full,offer).target.party[0].bag.length,18);
  assert.throws(()=>validateOffer(catalogue,{...source,item_overrides:{potion:{}}},target,offer),/unmodified/);
  assert.throws(()=>validateOffer(catalogue,source,target,{...offer,item:"__proto__"}),/unmodified/);
  assert.equal(selectedHero({party:[{...source.party[0],kind:"Opponent"}]}),null);
  console.log("Party trade rules: all checks passed");
}
runTradeChecks();
