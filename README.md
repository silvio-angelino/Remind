# IMPORTANTE — QA v19.1

**Correzione della struttura distribuita con v19**: ripristinati i file di progetto Android/iOS mancanti nel precedente ZIP. Prima di eseguire Flutter, leggi `qa/ISTRUZIONI_RISOLUZIONE_FLUTTER.md` e usa una cartella **fuori da Downloads**. I test Flutter non sono stati eseguiti in questo ambiente.

# Remind 1.0 - progetto sorgente QA v19

**Stato: versione di pre-collaudo, non distribuita su Supabase.** Preparata dalla copia ZIP originale e dal parser `padlet-sync` v18 corretto.

## Cosa cambia in v19

- `supabase/functions/padlet-sync/index.ts`: parser originale ottobre (48 assegnazioni nel test), aggiornamento gruppi tramite nuova **RPC transazionale** (evita cancellazioni parziali), verifica dei PDF con zero incarichi e controllo dei duplicati **senza eliminarli automaticamente**.
- `supabase/functions/push-reminder/index.ts`: blocca i ritentativi di notifiche quando l'esito Firebase è incerto; priorità alla regola “al massimo una notifica per incarico/opzione/dispositivo”.
- `lib/screens/admin_padlet_sync_screen.dart`: lo stato `partial`, i PDF illeggibili e i duplicati vengono visualizzati come problemi, non come successo.
- `lib/models/assignment.dart`: conferma per tutti gli incarichi tranne pulizie (già incluso nella precedente copia QA).
- `qa/`: test automatici, SQL di verifica, funzione SQL per gruppi atomici e guida per Windows.

## Per proseguire

Leggi **`qa/PROCEDURA_DEPLOY_V19.md` PRIMA di modificare Supabase**. L'ordine è importante: controllare lo schema, preparare la RPC dei gruppi, solo dopo distribuire il nuovo TypeScript. Non cancellare incarichi.

Per verificare tutto il possibile sul proprio PC Windows con Flutter installato:

```powershell
powershell -ExecutionPolicy Bypass -File .\qa\VERIFICA_COMPLETA_WINDOWS.ps1
```

Per eseguire soltanto i test QA JavaScript:

```powershell
cd qa
npm install
npm test
```

La relazione `qa/RELAZIONE_COLLAUDO.md` indica i test **effettivamente eseguiti** e i blocchi ancora aperti. **I test locali non certificano il funzionamento su Supabase/Padlet reale**. Il progetto può richiedere la ripresa di file privati di firma o di configurazione dalla copia originale.
