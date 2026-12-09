// Motore della strategia ottimale (stesse regole del solver in C).
(function (root) {
  const NC = 15, BON = 35, CH = 13, YZ = 14;
  const NAMES = ["Uno","Due","Tre","Quattro","Cinque","Sei","Coppia","Doppia coppia","Tris","Poker","Scala piccola","Scala grande","Full","Chance","Yatzy"];
  const key = c => { let k = 0; for (let i = 5; i >= 0; i--) k = k * 6 + c[i]; return k; };
  const fact = n => { let f = 1; for (let i = 2; i <= n; i++) f *= i; return f; };
  const multP = (c, n) => { let p = fact(n); for (let i = 0; i < 6; i++) p /= fact(c[i]); return p / 6 ** n; };
  function multisets(n) { const out = []; const c = [0,0,0,0,0,0];
    (function rec(pos, left) { if (pos === 5) { c[5] = left; out.push(c.slice()); return; }
      for (let x = 0; x <= left; x++) { c[pos] = x; rec(pos + 1, left - x); } })(0, n);
    return out; }
  function score(cat, c) {
    let s = 0; for (let i = 0; i < 6; i++) s += c[i] * (i + 1);
    if (cat <= 5) return c[cat] * (cat + 1);
    switch (cat) {
      case 6: for (let i = 5; i >= 0; i--) if (c[i] >= 2) return 2 * (i + 1); return 0;
      case 7: { const v = []; for (let i = 5; i >= 0; i--) if (c[i] >= 2) v.push(i + 1); return v.length >= 2 ? 2 * v[0] + 2 * v[1] : 0; }
      case 8: return c.some(x => x >= 3) ? s : 0;
      case 9: return c.some(x => x >= 4) ? s : 0;
      case 10: for (let i = 0; i < 3; i++) if (c[i] && c[i+1] && c[i+2] && c[i+3]) return 30; return 0;
      case 11: for (let i = 0; i < 2; i++) if (c[i] && c[i+1] && c[i+2] && c[i+3] && c[i+4]) return 40; return 0;
      case 12: return c.includes(3) && c.includes(2) ? 25 : 0;
      case 13: return s;
      case 14: return c.includes(5) ? 50 : 0;
    }
  }
  const rolls = multisets(5), keyR = new Int32Array(46656).fill(-1), keyK = new Int32Array(46656).fill(-1);
  rolls.forEach((c, i) => keyR[key(c)] = i);
  const rollP = rolls.map(c => multP(c, 5)), rollYz = rolls.map(c => c.includes(5));
  const keeps = []; for (let n = 0; n <= 5; n++) for (const c of multisets(n)) { keyK[key(c)] = keeps.length; keeps.push(c); }
  const trS = [], trR = [], trP = [];
  keeps.forEach(k => { trS.push(trR.length); const m = 5 - k.reduce((a, b) => a + b, 0);
    for (const add of multisets(m)) { trR.push(keyR[key(k.map((x, i) => x + add[i]))]); trP.push(multP(add, m)); } });
  trS.push(trR.length);
  const skS = [], sk = [];
  rolls.forEach(c => { skS.push(sk.length); const d = [0,0,0,0,0,0];
    (function rec(i) { if (i === 6) { sk.push(keyK[key(d)]); return; } for (d[i] = 0; d[i] <= c[i]; d[i]++) rec(i + 1); d[i] = 0; })(0); });
  skS.push(sk.length);
  const sc = []; for (let cat = 0; cat < NC; cat++) sc.push(rolls.map(c => score(cat, c)));

  let E = null; // Uint16Array, valore*100
  const ev = (mask, up, yf) => E[(((mask << 6) | up) << 1) | yf] / 100;

  function catValue(st, cat, r) {
    let p = sc[cat][r], nyf = st.yf, nup = st.up, b = 0;
    if (cat === CH && rollYz[r] && st.yf && (st.mask >> YZ & 1)) p = 100;
    if (cat === YZ) nyf = p === 50 ? 1 : 0;
    if (cat <= 5) { nup = Math.min(63, st.up + p); if (st.up < 63 && nup >= 63) b = BON; }
    return { pts: p, val: p + b + ev(st.mask | (1 << cat), nup, nyf) };
  }
  function turn(st) {
    const R = rolls.length, K = keeps.length;
    const V3 = new Float64Array(R), K2 = new Float64Array(K), V2 = new Float64Array(R), K1 = new Float64Array(K);
    for (let r = 0; r < R; r++) { let b = -1; for (let c = 0; c < NC; c++) if (!(st.mask >> c & 1)) { const v = catValue(st, c, r).val; if (v > b) b = v; } V3[r] = b; }
    const exp = (V, out) => { for (let k = 0; k < K; k++) { let s = 0; for (let t = trS[k]; t < trS[k + 1]; t++) s += trP[t] * V[trR[t]]; out[k] = s; } };
    const best = (Kx, out) => { for (let r = 0; r < R; r++) { let b = -1; for (let s = skS[r]; s < skS[r + 1]; s++) if (Kx[sk[s]] > b) b = Kx[sk[s]]; out[r] = b; } };
    exp(V3, K2); best(K2, V2); exp(V2, K1);
    return { V3, K2, V2, K1 };
  }
  // dadi (array di 5 valori 1..6) -> indice lancio
  const countsOf = d => { const c = [0,0,0,0,0,0]; d.forEach(x => c[x - 1]++); return c; };
  const rollIdx = d => keyR[key(countsOf(d))];
  const keepIdx = d => keyK[key(countsOf(d))];
  // tutte le tenute distinte per un lancio, con valore atteso; n = lancio attuale (1 o 2)
  function keepOptions(T, dice, n) {
    const r = rollIdx(dice), Kx = n === 1 ? T.K1 : T.K2, out = [];
    for (let s = skS[r]; s < skS[r + 1]; s++) { const k = sk[s]; const c = keeps[k]; const vals = [];
      c.forEach((x, i) => { for (let j = 0; j < x; j++) vals.push(i + 1); });
      out.push({ keep: vals, val: Kx[k] }); }
    return out.sort((a, b) => b.val - a.val);
  }
  function catOptions(st, dice) {
    const r = rollIdx(dice), out = [];
    for (let c = 0; c < NC; c++) if (!(st.mask >> c & 1)) { const v = catValue(st, c, r); out.push({ cat: c, pts: v.pts, val: v.val }); }
    return out.sort((a, b) => b.val - a.val);
  }
  const api = { NAMES, NC, BON, setTable: t => { E = t; }, ev, turn, keepOptions, catOptions, catValue, rollIdx, keepIdx, score, countsOf };
  if (typeof module !== "undefined") module.exports = api; else root.YZ = api;
})(this);
