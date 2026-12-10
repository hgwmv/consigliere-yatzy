# Changelog

Tutte le modifiche rilevanti di Consigliere Yatzy.

## 2.0.0

Il progetto diventa una piattaforma di Yatzy per gli amici, con profili, multiplayer e allenamento a tre modalità.

### Multiplayer
- Stanze a turni con 3, 5, 7 partite o un numero personalizzato (1–30).
- Partita libera senza turni: ognuno gioca le proprie partite e la serie si chiude quando tutti hanno finito.
- Multiplayer disponibile per tutte le varianti, inclusa Maxi.
- Punteggio di serie per ogni giocatore e vincitore a fine serie.
- Le partite multiplayer finite finiscono nello storico del profilo, con posizione e vittoria.

### Modalità di gioco
- **Partita libera**: giochi normalmente e il Consigliere ti aiuta quando attivi l'interruttore.
- **Allenamento guidato**: il sistema propone situazioni, tu scegli la mossa e scopri se era la migliore, con la spiegazione.
- **Esame**: niente aiuti e voto sulla qualità delle decisioni, in centesimi.
- Inserimento manuale dei dadi come funzione secondaria.
- Spiegazione testuale di ogni mossa: perché è giusta o sbagliata e cosa avresti dovuto fare.

### Fine partita
- Voto della partita, fortuna rispetto alle probabilità, errori più costosi, occasioni sfruttate, miglior mossa per turno.

### Profili
- Profili permanenti per Cosimo, Samuele e Niccolò, protetti da password scelta al primo accesso.
- Storico delle partite, record personali, media dei punteggi, percentuale di vittorie (solo multiplayer), achievement e progressi.
- Dati salvati sul server, consultabili da più dispositivi.
- Pannello admin per rimuovere le password o azzerare lo storico.

### Interfaccia
- Schermata iniziale con le modalità e lo stato della partita in corso.
- Layout di gioco: dadi a sinistra e foglietto a destra su desktop; dadi sopra e foglietto sotto su telefono, senza scorrere.
- Statistiche spostate fuori dalla partita.

### Correzioni
- Con il consiglio spento non vengono più evidenziati i dadi da tenere né la casella migliore.
- Nell'esame non si possono più inserire i dadi a mano né annullare le mosse, così il voto non si può alterare.
- Dopo un cambio di variante «Annulla» non ripristina più una partita di un'altra variante.
- Il testo che spiega quanti dadi tenere ora è coerente con il consiglio.
- Il confronto di fine partita in una stanza live compare anche se il risultato dell'altro giocatore arriva dopo.
- Il live funziona correttamente anche con la variante Maxi (6 dadi, 20 caselle).
- In una stanza live la variante è bloccata a quella scelta alla creazione.

## 1.0.0

Versione iniziale: ottimizzatore Yatzy con strategia ottimale, varianti di casa e statistiche.
