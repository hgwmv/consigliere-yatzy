# Guida semplice per pubblicare Consigliere Yatzy

Segui i passaggi in ordine. Il pacchetto contiene già l’indirizzo e la publishable key Supabase: non devi modificarli.

## Prima di iniziare

Ti servono:
- l’account GitHub in cui pubblicherai il sito;
- l’account Supabase che contiene il progetto `dpfiplgynctdxvugyysq`;
- il file `Consigliere_Yatzy_2.0_integrato.zip` scaricato e scompattato sul computer.

**Non incollare mai nel sito o su GitHub una chiave chiamata `service_role` o `secret`.** La chiave già inclusa nel progetto è la publishable key pubblica.

## 1. Pubblica i file su GitHub Pages

1. Scompatta lo ZIP in una cartella.
2. Apri su GitHub il repository dove vuoi mettere il gioco. Se non ne hai uno, creane uno nuovo, per esempio `consigliere-yatzy`.
3. Carica nella cartella principale del repository **tutto il contenuto** della cartella scompattata. Mantieni anche le cartelle `supabase` e `tests` e tutti i file `E*.b64.txt`.
4. Salva le modifiche con **Commit changes**.
5. Nel repository apri **Settings → Pages**.
6. In **Build and deployment**, scegli **Deploy from a branch**, poi la branch `main` e la cartella `/ (root)`. Salva.
7. Attendi che GitHub mostri l’indirizzo del sito. Sarà simile a `https://TUO-UTENTE.github.io/NOME-REPOSITORY/`. Copialo: ti servirà nei passaggi successivi.

Se hai già un sito collegato a questo repository, aggiorna i file esistenti con quelli dello ZIP mantenendo la stessa struttura.

## 2. Aggiorna gli indirizzi consentiti in Supabase

1. Apri il progetto Supabase `dpfiplgynctdxvugyysq`.
2. Vai in **Authentication → URL Configuration**.
3. Imposta **Site URL** sull’indirizzo GitHub Pages appena copiato, inclusa la barra finale, ad esempio `https://TUO-UTENTE.github.io/NOME-REPOSITORY/`.
4. Nella lista **Redirect URLs**, aggiungi lo stesso indirizzo.
5. Salva.

## 3. Applica il database aggiornato

1. Nel progetto Supabase apri **SQL Editor** e scegli **New query**.
2. Sul computer apri il file `supabase-schema.sql` contenuto nello ZIP.
3. Copia tutto il contenuto e incollalo nella nuova query.
4. Premi **Run**.
5. Verifica che Supabase mostri completamento senza errori. Se appare un errore, fermati e conserva il messaggio: non proseguire con la registrazione.

Questo passaggio abilita le tabelle, i punteggi, le stanze, i turni e le regole di accesso del database.

## 4. Crea il tuo account e rendilo amministratore

1. Apri il sito GitHub Pages e crea un account con la tua email e una password.
2. Se Supabase invia un'email di conferma, aprila e conferma l'account.
3. Torna in Supabase: **Authentication → Users**.
4. Trova il tuo account e copia il suo **UID**.
5. Apri **SQL Editor → New query** e incolla questa istruzione, sostituendo `INCOLLA-QUI-UID` con l’UID copiato:

```sql
update public.profiles
set is_admin = true
where id = 'INCOLLA-QUI-UID';
```

6. Premi **Run**. È il tuo account ad avere i comandi amministrativi; non inserire password nella query.

## 5. Attiva le funzioni amministrative

Questo passaggio serve per elencare account, creare link di recupero password e sospendere/riattivare utenti. Le password restano gestite da Supabase Auth.

1. Installa Node.js se sul computer non è già installato: [nodejs.org](https://nodejs.org/).
2. Apri **PowerShell** dentro la cartella scompattata dello ZIP. In Esplora file puoi aprire la cartella, fare clic sulla barra dell’indirizzo, scrivere `powershell` e premere Invio.
3. Digita questi comandi, uno alla volta:

```powershell
npx supabase login
npx supabase link --project-ref dpfiplgynctdxvugyysq
npx supabase functions deploy yatzy-admin
```

4. Il primo comando apre l’accesso Supabase: completa il login nel browser e torna a PowerShell.
5. Quando richiesto, conferma il collegamento al progetto corretto. Potrebbe chiederti la password del database: è la password del database Supabase, non quella del tuo account di gioco. Se non la ricordi, la puoi reimpostare dalle impostazioni del progetto Supabase.
6. Ora imposta l’indirizzo GitHub Pages nei due valori seguenti. Sostituisci l’esempio con l’indirizzo copiato al punto 1; per `PUBLIC_SITE_ORIGIN` usa solo la parte fino a `.github.io`, senza il nome repository e senza la barra finale.

```powershell
npx supabase secrets set PUBLIC_SITE_URL=https://TUO-UTENTE.github.io/NOME-REPOSITORY/ PUBLIC_SITE_ORIGIN=https://TUO-UTENTE.github.io
```

7. Non creare né incollare alcuna chiave `service_role`: Supabase fornisce alla funzione server le credenziali necessarie. Se PowerShell segnala un errore, copia il testo dell’errore e chiedi assistenza prima di riprovare.

## 6. Prova il gioco

1. Ricarica il sito GitHub Pages. Crea un secondo account in un altro browser oppure in una finestra privata.
2. Dal primo account crea una stanza. Prova una variante, una serie e la modalità a turni.
3. Dal secondo account entra nella stanza usando il codice.
4. Completa un turno e verifica che dadi, schede, punteggi e giocatore di turno si aggiornino anche nell’altro browser.
5. Ripeti con modalità libera e con una serie da 3, 5 o 7 partite.
6. Dal tuo account amministratore apri gli strumenti account e prova a generare un link di recupero. Il link va consegnato all’utente; l’amministratore non vede la sua password.

## Se qualcosa non funziona

- **Il sito non si apre:** ricontrolla **Settings → Pages** e attendi il completamento della pubblicazione.
- **La registrazione o l’accesso falliscono:** ricontrolla gli indirizzi in **Authentication → URL Configuration** e la conferma email.
- **Il database restituisce errori:** verifica di aver eseguito tutto `supabase-schema.sql` e condividi il messaggio d’errore.
- **Gli strumenti admin non funzionano:** verifica che il tuo UID abbia `is_admin = true` e che i tre comandi Supabase CLI siano terminati senza errori.
- **Il multiplayer non si aggiorna:** controlla che entrambi gli account siano nella stessa stanza e che lo schema SQL sia stato applicato.

I controlli automatici locali passano, ma l’integrazione non è ancora stata collaudata sul progetto remoto. La verifica con due account del punto 6 è quindi necessaria dopo la pubblicazione.

