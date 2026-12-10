# Consigliere Yatzy

Piattaforma di Yatzy per gli amici: partite con il consiglio della strategia ottimale, allenamento per imparare le decisioni giuste, multiplayer a turni e profili con storico.

Sito: https://hgwmv.github.io/consigliere-yatzy/

## Modalità

- **Partita libera**: giochi normalmente, con il consiglio attivabile con l'interruttore.
- **Allenamento guidato**: il sistema propone situazioni, scegli la mossa e scopri la migliore con la spiegazione.
- **Esame**: niente aiuti, alla fine ricevi un voto (in centesimi) sulla qualità delle decisioni.
- **Multiplayer a turni**: stanze con 3, 5, 7 o un numero personalizzato di partite, oppure partita libera senza turni.
- **Inserisci dadi**: modalità secondaria per giocare con i dadi reali.

Le novità versione per versione sono in [CHANGELOG.md](CHANGELOG.md) e nella pagina [Novità](changelog.html) del sito.

## Struttura

- `index.html`: l'app (HTML, CSS e JavaScript in un unico file).
- `engine.js`, `stats.js`: motore di calcolo e statistiche.
- `E*.b64.txt`: tabelle della strategia caricate a runtime.
- `admin.html`: pannello admin dei profili.
- `changelog.html`: pagina delle novità.
- `backend/`: Cloudflare Worker (`worker.js`) con storage KV per profili e stanze multiplayer.

## Backend

Il Worker salva profili, storico e stanze su un namespace KV (`YATZY_KV`).

Dalla cartella `backend`:

```
npx wrangler kv namespace create YATZY_KV   # una volta sola, poi l'id va in wrangler.toml
npx wrangler secret put ADMIN_KEY           # chiave per il pannello admin
npx wrangler deploy
```

L'URL del Worker è nella costante `API` di `index.html`.

## Sviluppo locale

Per provare il backend in locale:

```
cd backend
npx wrangler dev --port 8787
```

e impostare `API` in `index.html` su `http://127.0.0.1:8787` (solo per le prove, da non pubblicare).

## Note

Il progetto è pensato per un gruppo di amici. Le password sono in chiaro e non c'è crittografia: non usarle per dati sensibili.
