// Only the server's catalogue and saved inventories determine the transaction.
const MAX_COPPER = 2_000_000_000;
export function tradeError(status, message) {
  throw Object.assign(new Error(message), { status });
}
export function selectedHero(snapshot) {
  const actor = snapshot?.party?.[Number.isInteger(snapshot.active) ? snapshot.active : 0];
  return actor && (actor.kind ?? "Hero") === "Hero" && typeof actor.identity === "string" && actor.identity.length > 0 ? actor : null;
}
function hero(snapshot, identity) {
  if (typeof identity !== "string" || !identity.length) tradeError(409, "Select a character first.");
  const matches = snapshot?.party?.filter(actor => actor.identity === identity && (actor.kind ?? "Hero") === "Hero") ?? [];
  if (matches.length !== 1) tradeError(409, "The selected character is no longer available.");
  return matches[0];
}
function item(catalog, snapshot, id) {
  if (!Object.hasOwn(catalog, id) || Object.hasOwn(snapshot.imported_items ?? {}, id) || Object.hasOwn(snapshot.item_overrides ?? {}, id)) {
    tradeError(422, "Only unmodified catalogue items can be traded online.");
  }
  const row = catalog[id];
  if (!Number.isSafeInteger(row.stack) || row.stack < 1 || row.stack > 1000000) tradeError(422, "Invalid catalogue item.");
  return row;
}
function quantity(actor, id) {
  return actor.bag.filter(stack => stack?.id === id && Number.isSafeInteger(stack.qty) && stack.qty > 0).reduce((sum, stack) => sum + stack.qty, 0);
}
function checkAmount(n, max, label) {
  if (!Number.isSafeInteger(n) || n < 0 || n > max) tradeError(422, "Invalid " + label + ".");
}
function coin(actor) {
  checkAmount(actor.coin, MAX_COPPER, "coin balance");
  return actor.coin;
}
function capacity(catalog, snapshot, actor) {
  let slots = 16;
  for (const key of ["bag1", "bag2", "bag3", "bag4"]) {
    const id = actor.equip[key];
    if (typeof id === "string" && Object.hasOwn(catalog, id) &&
        !Object.hasOwn(snapshot.imported_items ?? {}, id) && !Object.hasOwn(snapshot.item_overrides ?? {}, id)) {
      slots += Math.max(0, Math.min(256, Number(catalog[id].bag) || 0));
    }
  }
  return slots;
}
export function validateOffer(catalog, source, target, offer) {
  const seller = hero(source, offer.fromHero);
  hero(target, offer.toHero);
  if (typeof offer.item !== "string" || offer.item.length > 100) tradeError(422, "Invalid item.");
  const row = item(catalog, source, offer.item);
  item(catalog, target, offer.item);
  checkAmount(offer.qty, 100000, "quantity");
  checkAmount(offer.price, MAX_COPPER, "price");
  if (offer.qty < 1 || quantity(seller, offer.item) < offer.qty) tradeError(409, "The sender does not have that quantity.");
  return row;
}
export function completeTrade(catalog, originalSource, originalTarget, offer) {
  const source = structuredClone(originalSource), target = structuredClone(originalTarget);
  const row = validateOffer(catalog, source, target, offer);
  const seller = hero(source, offer.fromHero), buyer = hero(target, offer.toHero);
  if (coin(buyer) < offer.price) tradeError(409, "The recipient does not have enough copper.");
  if (coin(seller) + offer.price > MAX_COPPER) tradeError(422, "The sender cannot hold that much copper.");
  let remaining = offer.qty;
  for (let i = seller.bag.length - 1; i >= 0 && remaining; i--) {
    const stack = seller.bag[i];
    if (stack?.id !== offer.item || !Number.isSafeInteger(stack.qty) || stack.qty < 1) continue;
    const n = Math.min(remaining, stack.qty);
    stack.qty -= n; remaining -= n;
    if (!stack.qty) seller.bag.splice(i, 1);
  }
  remaining = offer.qty;
  for (const stack of buyer.bag) {
    if (!remaining) break;
    if (stack?.id !== offer.item || !Number.isSafeInteger(stack.qty) || stack.qty < 1 || stack.qty >= row.stack) continue;
    const n = Math.min(remaining, row.stack - stack.qty);
    stack.qty += n; remaining -= n;
  }
  if (buyer.bag.length + Math.ceil(remaining / row.stack) > capacity(catalog, target, buyer)) {
    tradeError(409, "The recipient has insufficient backpack space.");
  }
  while (remaining > 0) {
    const n = Math.min(remaining, row.stack);
    buyer.bag.push({ id: offer.item, qty: n });
    remaining -= n;
  }
  seller.coin += offer.price; buyer.coin -= offer.price;
  source.trade_version = (source.trade_version ?? 0) + 1;
  target.trade_version = (target.trade_version ?? 0) + 1;
  return { source, target };
}
