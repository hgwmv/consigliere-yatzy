# Consigliere Yatzy 2.0

Gioco Yatzy statico per GitHub Pages, con motore e cinque varianti originali, profili Supabase Auth, stanze Realtime, serie di partite e pannello di riepilogo.

## File e sicurezza

- `index.html`, `engine.js`, `stats.js` e i cinque file `E*.b64.txt`: interfaccia e motore originale.
- `supabase-config.js`: URL del progetto e publishable key, entrambe configurazioni pubbliche.
- `supabase-client.js`: Auth, RPC e Realtime; il browser non contiene chiavi segrete.
- `supabase-schema.sql`: tabelle, RLS e funzioni transazionali per stanze, turni, punteggi e serie.
- `supabase/functions/yatzy-admin/index.ts`: gestione admin server-side. Legge la service-role key solo da un secret della Edge Function; non legge né restituisce password.

La tabella `game_players` conserva una scheda per ciascun account. Le policy consentono ai partecipanti di leggere lo stato della stanza, ma le modifiche passano da RPC che verificano membership, turno, variante e caselle già segnate. In modalità a turni, il database ruota al giocatore successivo dopo ogni casella. In modalità libera non blocca le mosse degli altri. I risultati di ogni match restano in `game_results`.

## 1. Aggiorna lo schema Supabase

Il progetto può avere già lo schema iniziale. Esegui di nuovo l’intero `supabase-schema.sql` da **Supabase → SQL Editor → New query**. Lo script è ripetibile e non elimina tabelle o dati; aggiunge i risultati delle serie, sostituisce le policy permissive con policy di lettura e revoca le scritture dirette dal browser. Controlla che la query termini senza errori.

L’amministratore va abilitato dopo aver creato il tuo account: da **Authentication → Users** copia il tuo UID e, nel SQL Editor, esegui:

```sql
update public.profiles set is_admin = true where id = 'IL-TUO-UID';
```

Il flag non è modificabile dall’interfaccia. Non usare la service-role key nel sito, in GitHub o in questo SQL.

## 2. Autenticazione e indirizzi

In **Authentication → URL Configuration** aggiungi come Site URL e Redirect URL l’indirizzo GitHub Pages, per esempio `https://hgwmv.github.io/consigliere-yatzy/`. La conferma email segue l’impostazione Email del progetto; se resta attiva, il nuovo utente deve confermare l’indirizzo prima di accedere. Usa indirizzi email validi.

`supabase-config.js` contiene già il Project URL e la publishable key forniti. La publishable key è fatta per il browser: la sicurezza dipende da RLS, RPC e dal controllo server-side dell’admin.

## 3. Attiva le funzioni amministrative

Da un ambiente con Supabase CLI collegato al progetto:

```sh
supabase functions deploy yatzy-admin
supabase secrets set PUBLIC_SITE_URL=https://hgwmv.github.io/consigliere-yatzy/ PUBLIC_SITE_ORIGIN=https://hgwmv.github.io
```

Le Edge Functions ricevono dal progetto Supabase le chiavi publishable e secret lato server; il codice usa la secret soltanto nell’ambiente server e non la salva nel pacchetto. Non aggiungere manualmente una variabile `SUPABASE_*`: quel prefisso è riservato da Supabase. Se il progetto usa ancora le chiavi legacy, la funzione supporta anche `SUPABASE_SERVICE_ROLE_KEY` già iniettata dal runtime. Le azioni disponibili sono elenco account, generazione di un link monouso di recupero e disattivazione/riattivazione. L’amministratore consegna il link di reset alla persona; non riceve la password. In **Authentication → URL Configuration**, consenti il redirect al sito.

## 4. Pubblica su GitHub Pages

Carica nella radice del repository i file e le cartelle di questo pacchetto, mantenendo la struttura. In particolare non omettere i cinque file `E*.b64.txt` e `supabase/functions/yatzy-admin/index.ts`. Poi verifica in **Settings → Pages** che il sito venga pubblicato dalla branch/cartella corretta.

Il client Supabase JS viene caricato dal CDN jsDelivr. Quando il sito viene pubblicato, il browser deve poter raggiungere Supabase e jsDelivr.

## 5. Verifiche e prova manuale dopo la configurazione

In locale, dalla cartella del progetto, esegui:

```sh
node --test tests/*.test.cjs
```

Dopo aver applicato lo schema, esegui anche `tests/rls-and-rpc.sql` nel SQL Editor: controlla i privilegi, RLS, RPC e alcuni punteggi originali senza modificare dati.

1. Crea due o tre account da browser distinti e accedi.
2. Crea una stanza, scegli variante, serie (3/5/7/custom), stessi dadi e modalità a turni o libera.
3. Apri il link/codice dagli altri account. In modalità a turni prova a lanciare dal client inattivo: il pulsante resta disabilitato e l’RPC rifiuta comunque la richiesta.
4. Completa un match e verifica la rotazione, i risultati in classifica, il riepilogo e l’avvio del match successivo.
5. Ripeti in modalità libera e con le varianti desiderate. Controlla **Database → Policies** e i log della Edge Function.

## Limiti verificati

- L’integrazione frontend, le funzioni SQL e la Edge Function sono presenti nel pacchetto, ma la query aggiornata non è stata eseguita sul progetto remoto e la funzione admin non è stata distribuita da questa sessione.
- Non è stata eseguita una partita reale con due account/browser collegati al progetto. Il collaudo Realtime e la verifica delle policy remote richiedono i passaggi sopra dopo il deploy.
- La disattivazione account e il reset passano dalla Edge Function; senza deploy della funzione i comandi admin non sono disponibili.
- Il link reset richiede un indirizzo email raggiungibile e le impostazioni Auth corrette. Le password non vengono visualizzate, salvate nell’app o passate alla funzione admin.
- La pagina mantiene alcune statistiche/achievement storici in `localStorage` del browser; i risultati delle partite online, invece, sono salvati per account in Supabase.
- Maxi Yatzy mantiene l’approssimazione strategica già dichiarata dal motore originale.
