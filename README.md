# Scylla

App iOS nativa SwiftUI con interfaccia **Liquid Glass** (iOS 26+) che **rivela automaticamente il JIT** e legge gli entitlement della firma, con build CI via GitHub Actions. Il progetto Xcode viene generato da `project.yml` con XcodeGen.

Il nome viene da Scilla, il mostro a più teste che sorveglia lo stretto: l'icona mostra due delle sue teste che emergono dal mare e sprigionano un fulmine, il JIT.

## Rilevamento JIT

Il JIT viene rilevato **da solo**, senza premere nulla:

- all'avvio Scylla esegue subito una scansione completa;
- mentre l'app è in primo piano ascolta in continuo (ogni secondo nei primi due minuti, poi ogni tre) finché il JIT non risulta attivo;
- quando torni su Scylla, per esempio dopo aver usato lo strumento che collega il debugger, ricontrolla all'istante;
- quando il JIT compare la scheda si illumina, il simbolo rimbalza e una vibrazione conferma; l'istante del rilevamento viene registrato.

Una volta attivo, il JIT resta tale finché il processo vive: l'ascolto si ferma. Il rilevamento automatico si può disattivare dalla scheda JIT.

### Le prove

Il verdetto non si basa su un solo indizio. Le prove pratiche hanno sempre la precedenza sugli indizi:

| Prova | Tecnica | Ruolo |
| --- | --- | --- |
| Processo in debug | `csops(CS_OPS_STATUS)` → `CS_DEBUGGED` | Indizio principale: il kernel lo imposta quando un debugger si collega e non lo toglie più |
| Memoria resa eseguibile | `mmap` RW → `mprotect` RX | **Prova decisiva**: una pagina appena scritta diventa eseguibile solo con il JIT attivo |
| Codice generato eseguito | `MOVZ W0, #casuale` · `RET` | Conferma finale: una funzione nativa scritta a runtime restituisce un valore casuale atteso |
| get-task-allow nella firma | entitlement | Prerequisito: senza, nessun debugger può collegarsi |
| Debugger collegato ora | `sysctl` → `P_TRACED` | Informativo: molti strumenti si scollegano dopo aver attivato il JIT |
| Regione MAP_JIT | `mmap` RWX con `MAP_JIT` | Informativo: richiede l'entitlement `dynamic-codesigning` |
| dynamic-codesigning | entitlement | Informativo: JIT senza debugger, riservato |

Verdetti possibili:

- **JIT attivo · verificato**: codice generato a runtime eseguito con il risultato atteso;
- **JIT attivo · non eseguito**: memoria eseguibile concessa, esecuzione non effettuata (per esempio perché sospesa);
- **JIT limitato**: `CS_DEBUGGED` presente ma il sistema nega la memoria eseguibile (su alcune combinazioni recenti di iOS e dispositivo collegare il debugger non basta);
- **JIT non attivo**: memoria eseguibile negata e processo mai collegato a un debugger;
- **Stato non determinabile**: letture fallite o risultato dell'esecuzione diverso da quello atteso. Un valore sbagliato non viene mai presentato come JIT attivo.

### Sicurezza della prova di esecuzione

- Il codice viene eseguito **solo dopo** che il kernel ha concesso la protezione eseguibile, una sola volta per avvio; le scansioni successive riusano l'esito.
- La pagina segue W^X (prima scrivibile, poi eseguibile, mai entrambe) e la cache istruzioni viene sincronizzata prima dell'esecuzione.
- Subito prima dell'esecuzione viene scritto un file sentinella, rimosso subito dopo. Se l'app venisse chiusa durante l'esecuzione, al riavvio la sentinella viene trovata e la prova resta **sospesa** finché non la riabiliti tu: un'esecuzione pericolosa non si ripete mai da sola.

### Rapporto

Il pulsante di condivisione nella scheda JIT produce un rapporto testuale completo (verdetto, flag di firma in esadecimale e decodificati, esito di ogni prova, modello, versione di iOS) da allegare a una segnalazione.

### Come attivare il JIT

1. Firma l'app con `get-task-allow` (firma di sviluppo).
2. Collega un debugger a Scylla con lo strumento che preferisci (ad esempio StikDebug, SideJITServer o Xcode).
3. Torna su Scylla: il resto è automatico.

## Entitlement

- Legge a runtime i valori firmati dell'app per un catalogo esteso di chiavi entitlement conosciute, inclusa la categoria **JIT ed esecuzione** (`get-task-allow`, `dynamic-codesigning`, chiavi dell'Hardened Runtime).
- Include `com.apple.developer.kernel.increased-memory-limit` nel catalogo visibile, controllandolo come valore booleano della firma; aggiungere la voce al catalogo non abilita né richiede automaticamente il privilegio.
- Distingue **Presente**, **Assente** ed **Errore di lettura**: un errore non viene riportato come entitlement assente.
- Filtra per stato e ricerca per chiave, servizio o categoria.
- Mostra o nasconde i valori firmati, con selezione e copia del testo.

## Identificativi e versioni

- Nome app, progetto Xcode, target e modulo Swift: `Scylla`
- Bundle identifier: `com.iamgasgass.scylla` (test: `com.iamgasgass.scylla.tests`)
- Versione marketing: `1.1.0`
- Build: `2`

Il bundle identifier è cambiato rispetto a `com.iamgasgass.gassimanager`: iOS installa Scylla come app nuova, accanto alla precedente Gass iManager, che puoi eliminare.

## Requisiti

- macOS con Xcode 26 o superiore.
- iOS 26+ per eseguire l'app con Liquid Glass nativo.
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`.

## Generare e aprire il progetto

```bash
brew install xcodegen
./Scripts/generate-project.sh
open Scylla.xcodeproj
```

Poi seleziona un iPhone con iOS 26 o successivo e premi **Run**. Per una build locale da terminale:

```bash
xcodebuild -resolvePackageDependencies -project Scylla.xcodeproj -scheme Scylla
xcodebuild build -project Scylla.xcodeproj -scheme Scylla \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO
```

Test (⌘U in Xcode, oppure):

```bash
xcodebuild test -project Scylla.xcodeproj -scheme Scylla \
  -destination 'platform=iOS Simulator,name=iPhone 17' CODE_SIGNING_ALLOWED=NO
```

La dipendenza `AppEntitlements` (`wiedem/app-entitlements`) usa Swift Package Manager e analizza la firma Mach-O a runtime senza API private. La prima risoluzione dei pacchetti richiede rete.

## GitHub Actions

Il workflow `.github/workflows/build.yml` genera `Scylla.xcodeproj`, compila la configurazione `Release` per `generic/platform=iOS`, verifica nome, bundle identifier, versioni, **icona compilata nel bundle** e launch screen, crea `Scylla-Unsigned.ipa`, lo carica come artefatto ed esegue gli **unit test** su un simulatore iPhone con iOS 26 o successivo. I log di build e test vengono caricati come artefatto. La build non richiede certificati perché la firma è disabilitata.

**Nota:** l'IPA prodotto non è firmato e non può essere installato direttamente su un dispositivo. Per distribuirlo è necessaria una successiva firma con un certificato e un provisioning profile validi; per attivare il JIT la firma deve includere `get-task-allow`.

## Icona

L'icona è disegnata in SVG e generata in tre varianti richieste da iOS 18+: principale, scura (sfondo trasparente, lo sfondo scuro lo aggiunge il sistema) e tinted (scala di grigi). I sorgenti sono in `Design/Icon/`:

```bash
cd Design/Icon
python3 make_icon_svg.py main dark tinted   # genera main.svg, dark.svg, tinted.svg
node render.js main.svg dark.svg tinted.svg # PNG 1024×1024 (richiede Playwright)
```

`AppIcon.svg`, `AppIcon-Dark.svg` e `AppIcon-Tinted.svg` sono le copie versionate di questi tre file.

I PNG finali stanno in `Scylla/Resources/Assets.xcassets/AppIcon.appiconset` (l'icona principale è RGB senza trasparenza, come richiede Apple).

## Come vengono letti gli entitlement

Apple codifica gli entitlement nella firma del codice; Xcode combina il file `.entitlements`, le capacità dell'App ID e i dati di provisioning quando firma il prodotto. L'app usa `AppEntitlements` per leggere i valori delle chiavi elencate in `Scylla/Services/EntitlementCatalog.swift`.

**Limite iOS:** Apple non fornisce alle app iOS un'API pubblica per enumerare ogni chiave di entitlement immaginabile. Per questo il progetto ha un catalogo esplicito e ampliabile di chiavi note. Se utilizzi un entitlement proprietario o introdotto da una nuova versione di sistema, aggiungi la chiave al catalogo con il tipo corretto (`string`, `boolean` o `stringArray`). Una chiave che non è nel catalogo non può essere dichiarata assente solo perché non compare nella schermata.

La schermata misura la presenza del valore nella firma dell'eseguibile corrente, non l'esito di tutte le API collegate: un entitlement presente non implica che il servizio sia configurato lato Apple, che il dispositivo lo supporti o che l'utente abbia concesso i relativi permessi.

## Firma e distribuzione

`Scylla/Scylla.entitlements` è volutamente vuoto: il progetto non presume che tu possieda capability come APNs, iCloud o App Groups. Abilita le capacità necessarie in Xcode/Apple Developer e firma con il tuo Team ID. Il workflow CI verifica la compilazione senza certificati di distribuzione; non produce una build App Store firmata.

## Struttura

```text
.
├── .github/workflows/build.yml
├── Design/Icon/                      sorgenti SVG e generatore dell'icona
├── Scylla/
│   ├── ScyllaApp.swift
│   ├── Scylla.entitlements
│   ├── Models/
│   │   ├── EntitlementDefinition.swift
│   │   └── JITModels.swift           flag di firma, esiti delle prove, verdetto, rapporto
│   ├── Services/
│   │   ├── EntitlementCatalog.swift
│   │   ├── EntitlementScanner.swift
│   │   ├── JITDetector.swift         prove di basso livello
│   │   └── JITMonitor.swift          rilevamento automatico
│   ├── Views/
│   │   ├── RootView.swift            schede JIT ed Entitlement
│   │   ├── JITView.swift
│   │   ├── JITComponents.swift
│   │   ├── EntitlementsView.swift
│   │   ├── EntitlementRow.swift
│   │   ├── AboutView.swift
│   │   └── AppGlassBackground.swift
│   └── Resources/Assets.xcassets     icona (principale, scura, tinted), logo, colore d'accento
├── ScyllaTests/
│   ├── EntitlementCatalogTests.swift
│   └── JITDetectorTests.swift
├── Scripts/generate-project.sh
├── project.yml
└── README.md
```

## Licenza

MIT. Vedi [`LICENSE`](LICENSE). La dipendenza `AppEntitlements` mantiene la propria licenza MIT e resta attribuita al relativo autore.
