# Consigliere Yatzy

Strategia ottimale esatta per lo Yatzy con le regole di casa (15 caselle, coppia e doppia coppia,
tris e poker sommano tutti i dadi, full 25, scale 30 e 40, bonus 35 a 63, seconda Yatzy da 100 in Chance
solo con la prima da 50).

- `index.html` – la pagina: consigli, allenamento, modalità senza consigli con voto e fortuna, profili, partita live
- `engine.js` – motore della strategia (stessa programmazione dinamica del solver in C)
- `E*.b64.txt` – tabelle dei valori attesi per ogni variante (gzip + base64): regole di casa, Yatzy scandinavo, Yahtzee classico, Yatzy forzato, Maxi Yatzy (approssimata)
- `stats.js` – statistiche di un milione di partite simulate per variante

La partita live sincronizza i telefoni tramite il servizio pubblico ntfy.sh, con un argomento casuale per stanza.
