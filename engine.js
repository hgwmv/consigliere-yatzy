// Motore della strategia: varianti a 5 dadi (esatte) e Maxi Yatzy a 6 dadi (valori futuri approssimati).
(function (root) {
  const fact = n => { let f = 1; for (let i = 2; i <= n; i++) f *= i; return f; };
  const key = c => { let k = 0; for (let i = 5; i >= 0; i--) k = k * 7 + c[i]; return k; };
  const multP = (c, n) => { let p = fact(n); for (let i = 0; i < 6; i++) p /= fact(c[i]); return p / 6 ** n; };
  function multisets(n) { const out = [], c = [0,0,0,0,0,0];
    (function rec(pos, left) { if (pos === 5) { c[5] = left; out.push(c.slice()); return; }
      for (let x = 0; x <= left; x++) { c[pos] = x; rec(pos + 1, left - x); } })(0, n);
    return out; }
  const sumOf = c => c.reduce((a, x, i) => a + x * (i + 1), 0);

  // ---- punteggi ----
  function scoreHouse(cat, c, scan) {
    const s = sumOf(c);
    if (cat <= 5) return c[cat] * (cat + 1);
    switch (cat) {
      case 6: for (let i = 5; i >= 0; i--) if (c[i] >= 2) return 2 * (i + 1); return 0;
      case 7: { const v = []; for (let i = 5; i >= 0; i--) if (c[i] >= 2) v.push(i + 1); return v.length >= 2 ? 2 * v[0] + 2 * v[1] : 0; }
      case 8: for (let i = 0; i < 6; i++) if (c[i] >= 3) return scan ? 3 * (i + 1) : s; return 0;
      case 9: for (let i = 0; i < 6; i++) if (c[i] >= 4) return scan ? 4 * (i + 1) : s; return 0;
      case 10: if (scan) return c[0] === 1 && c[1] === 1 && c[2] === 1 && c[3] === 1 && c[4] === 1 ? 15 : 0;
        for (let i = 0; i < 3; i++) if (c[i] && c[i+1] && c[i+2] && c[i+3]) return 30; return 0;
      case 11: if (scan) return c[1] === 1 && c[2] === 1 && c[3] === 1 && c[4] === 1 && c[5] === 1 ? 20 : 0;
        for (let i = 0; i < 2; i++) if (c[i] && c[i+1] && c[i+2] && c[i+3] && c[i+4]) return 40; return 0;
      case 12: return c.includes(3) && c.includes(2) ? (scan ? s : 25) : 0;
      case 13: return s;
      case 14: return c.includes(5) ? 50 : 0;
    }
  }
  function scoreMaxi(cat, c) {
    const s = sumOf(c);
    if (cat <= 5) return c[cat] * (cat + 1);
    switch (cat) {
      case 6: for (let i = 5; i >= 0; i--) if (c[i] >= 2) return 2 * (i + 1); return 0;
      case 7: { const v = []; for (let i = 5; i >= 0; i--) if (c[i] >= 2) v.push(i + 1); return v.length >= 2 ? 2 * (v[0] + v[1]) : 0; }
      case 8: return c.filter(x => x >= 2).length >= 3 ? s : 0;
      case 9: for (let i = 5; i >= 0; i--) if (c[i] >= 3) return 3 * (i + 1); return 0;
      case 10: for (let i = 5; i >= 0; i--) if (c[i] >= 4) return 4 * (i + 1); return 0;
      case 11: for (let i = 5; i >= 0; i--) if (c[i] >= 5) return 5 * (i + 1); return 0;
      case 12: return c[0] && c[1] && c[2] && c[3] && c[4] ? 15 : 0;
      case 13: return c[1] && c[2] && c[3] && c[4] && c[5] ? 20 : 0;
      case 14: return c.every(x => x) ? 21 : 0;
      case 15: { let b = 0; for (let i = 0; i < 6; i++) if (c[i] >= 3) for (let j = 0; j < 6; j++) if (j !== i && c[j] >= 2) b = Math.max(b, 3 * (i + 1) + 2 * (j + 1)); return b; }
      case 16: return c.filter(x => x === 3).length === 2 ? s : 0;
      case 17: return c.includes(4) && c.includes(2) ? s : 0;
      case 18: return s;
      case 19: return c.includes(6) ? 100 : 0;
    }
  }
  const N15 = ["Uno","Due","Tre","Quattro","Cinque","Sei","Coppia","Doppia coppia","Tris","Poker","Scala piccola","Scala grande","Full","Chance","Yatzy"];
  const VARIANTS = {
    casa:    { id: 'casa', name: 'Regole di casa', rule: 0, nd: 5, nc: 15, names: N15, hidden: [], upT: 63, bonus: 35, yz: 14, table: 'E.b64.txt', kind: 'full' },
    scan:    { id: 'scan', name: 'Yatzy scandinavo', rule: 2, nd: 5, nc: 15, names: N15, hidden: [], upT: 63, bonus: 50, yz: 14, table: 'E_scan.b64.txt', kind: 'full' },
    yahtzee: { id: 'yahtzee', name: 'Yahtzee classico', rule: 3, nd: 5, nc: 15, names: N15.slice(0, 14).concat('Yahtzee'), hidden: [6, 7], upT: 63, bonus: 35, yz: 14, table: 'E_yahtzee.b64.txt', kind: 'yahtzee' },
    forced:  { id: 'forced', name: 'Yatzy forzato', rule: 4, nd: 5, nc: 15, names: N15, hidden: [], upT: 42, bonus: 50, yz: 14, table: 'E_forced.b64.txt', kind: 'forced' },
    maxi:    { id: 'maxi', name: 'Maxi Yatzy', rule: 5, nd: 6, nc: 20, names: ["Uno","Due","Tre","Quattro","Cinque","Sei","Coppia","Doppia coppia","Tre coppie","Tris","Poker","Cinque uguali","Scala piccola","Scala grande","Scala completa","Full","Castello","Torre","Chance","Maxi Yatzy"], hidden: [], upT: 84, bonus: 100, yz: 19, table: 'E_maxi.b64.txt', kind: 'maxi' }
  };
  Object.values(VARIANTS).forEach(V => { V.full = (1 << V.nc) - 1; V.start = V.hidden.reduce((m, c) => m | 1 << c, 0); V.turns = V.nc - V.hidden.length; });

  // ---- strutture dei dadi (per 5 o 6 dadi) ----
  const DS = {};
  function dice(nd) {
    if (DS[nd]) return DS[nd];
    const rolls = multisets(nd), keyR = new Int32Array(117649).fill(-1), keyK = new Int32Array(117649).fill(-1);
    rolls.forEach((c, i) => keyR[key(c)] = i);
    const keeps = []; for (let n = 0; n <= nd; n++) for (const c of multisets(n)) { keyK[key(c)] = keeps.length; keeps.push(c); }
    const trS = [], trR = [], trP = [];
    keeps.forEach(k => { trS.push(trR.length); const m = nd - k.reduce((a, b) => a + b, 0);
      for (const add of multisets(m)) { trR.push(keyR[key(k.map((x, i) => x + add[i]))]); trP.push(multP(add, m)); } });
    trS.push(trR.length);
    const skS = [], sk = [];
    rolls.forEach(c => { skS.push(sk.length); const d = [0,0,0,0,0,0];
      (function rec(i) { if (i === 6) { sk.push(keyK[key(d)]); return; } for (d[i] = 0; d[i] <= c[i]; d[i]++) rec(i + 1); d[i] = 0; })(0); });
    skS.push(sk.length);
    return DS[nd] = { nd, rolls, keyR, keyK, keeps, trS: Int32Array.from(trS), trR: Int32Array.from(trR), trP: Float64Array.from(trP), skS: Int32Array.from(skS), sk: Int32Array.from(sk),
      yz: rolls.map(c => c.indexOf(nd)), sum: rolls.map(sumOf) };
  }

  let V = VARIANTS.casa, D = null, SC = null; const TABLES = {}; let E = null;
  function use(id) {
    V = VARIANTS[id] || VARIANTS.casa; D = dice(V.nd);
    SC = []; for (let cat = 0; cat < V.nc; cat++) SC.push(D.rolls.map(c => V.kind === 'maxi' ? scoreMaxi(cat, c) : scoreHouse(cat, c, V.rule === 2 || V.rule === 4)));
    E = TABLES[V.id] || null; return V;
  }
  function setTable(id, u16) { TABLES[id] = u16; if (V.id === id) E = u16; }
  const hasTable = id => !!TABLES[id];

  function ev(mask, up, yf) {
    if (mask === V.full) return 0;
    switch (V.kind) {
      case 'full': return E[(((mask << 6) | up) << 1) | yf] / 100;
      case 'yahtzee': { const m = (mask & 63) | ((mask >> 8) << 6); return E[(((m << 6) | up) << 1) | yf] / 100; }
      case 'forced': { let k = 0; while (mask >> k & 1) k++; return E[((k * 64 + up) << 1) | yf] / 100; }
      case 'maxi': { const l = mask >> 6; let pc = 0; for (let x = l; x; x &= x - 1) pc++; return (E[l] + E[16384 + (pc * 64 + (mask & 63)) * 85 + up]) / 100; }
    }
  }
  // opzioni consentite per un lancio finale: [{cat, pts, extra}]
  function options(st, r) {
    const out = [], free = c => !(st.mask >> c & 1);
    if (V.kind === 'forced') { for (let c = 0; c < V.nc; c++) if (free(c)) { out.push({ cat: c, pts: SC[c][r], extra: 0 }); break; } return out; }
    const f = D.yz[r];
    if (V.kind === 'yahtzee' && f >= 0 && !free(14)) {
      const ex = st.yf ? 100 : 0;
      if (free(f)) return [{ cat: f, pts: SC[f][r], extra: ex }];
      for (const c of [8, 9, 10, 11, 12, 13]) if (free(c)) out.push({ cat: c, pts: c === 12 ? 25 : c === 10 ? 30 : c === 11 ? 40 : D.sum[r], extra: ex });
      if (out.length) return out;
      for (let c = 0; c < 6; c++) if (free(c)) out.push({ cat: c, pts: 0, extra: ex });
      return out;
    }
    for (let c = 0; c < V.nc; c++) if (free(c)) {
      let p = SC[c][r];
      if (V.rule === 0 && c === 13 && f >= 0 && st.yf && !free(14)) p = 100;
      out.push({ cat: c, pts: p, extra: 0 });
    }
    return out;
  }
  function after(st, o) {
    let nyf = st.yf, nup = st.up, b = 0;
    if ((V.rule === 0 || V.rule === 3) && o.cat === 14) nyf = o.pts === 50 ? 1 : 0;
    if (o.cat <= 5) { nup = Math.min(V.upT, st.up + o.pts); if (st.up < V.upT && nup >= V.upT) b = V.bonus; }
    return o.pts + o.extra + b + ev(st.mask | (1 << o.cat), nup, nyf);
  }
  function turn(st) {
    const R = D.rolls.length, K = D.keeps.length;
    const V3 = new Float64Array(R), K2 = new Float64Array(K), V2 = new Float64Array(R), K1 = new Float64Array(K);
    for (let r = 0; r < R; r++) { let b = -1e9; for (const o of options(st, r)) { const v = after(st, o); if (v > b) b = v; } V3[r] = b; }
    const exp = (Vx, out) => { for (let k = 0; k < K; k++) { let s = 0; for (let t = D.trS[k]; t < D.trS[k + 1]; t++) s += D.trP[t] * Vx[D.trR[t]]; out[k] = s; } };
    const best = (Kx, out) => { for (let r = 0; r < R; r++) { let b = -1e9; for (let s = D.skS[r]; s < D.skS[r + 1]; s++) if (Kx[D.sk[s]] > b) b = Kx[D.sk[s]]; out[r] = b; } };
    exp(V3, K2); best(K2, V2); exp(V2, K1);
    return { V3, K2, V2, K1 };
  }
  const countsOf = d => { const c = [0,0,0,0,0,0]; d.forEach(x => c[x - 1]++); return c; };
  const rollIdx = d => D.keyR[key(countsOf(d))];
  function keepOptions(T, dice, n) {
    const r = rollIdx(dice), Kx = n === 1 ? T.K1 : T.K2, out = [];
    for (let s = D.skS[r]; s < D.skS[r + 1]; s++) { const k = D.sk[s], c = D.keeps[k], vals = [];
      c.forEach((x, i) => { for (let j = 0; j < x; j++) vals.push(i + 1); });
      out.push({ keep: vals, val: Kx[k] }); }
    return out.sort((a, b) => b.val - a.val);
  }
  function catOptions(st, dice) {
    const r = rollIdx(dice);
    return options(st, r).map(o => ({ cat: o.cat, pts: o.pts, extra: o.extra, val: after(st, o) })).sort((a, b) => b.val - a.val);
  }
  function catValue(st, cat, r) {
    const o = options(st, r).find(o => o.cat === cat);
    if (!o) return null;
    return { pts: o.pts, extra: o.extra, val: after(st, o) };
  }
  const api = { VARIANTS, use, setTable, hasTable, ev, turn, keepOptions, catOptions, catValue, rollIdx, countsOf, get V() { return V; } };
  if (typeof module !== "undefined") module.exports = api; else root.YZ = api;
})(this);
