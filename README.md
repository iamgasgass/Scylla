<div align="center">

<img src="Design/Readme/icon.png" width="168" alt="Icona di Scylla: due teste di drago marino che emergono dal mare attorno a un fulmine">

# Scylla

**Il JIT, rivelato da solo nell'istante in cui si accende.**<br>
Rilevatore JIT automatico e lettore degli entitlement firmati per iOS, in SwiftUI con Liquid Glass.

[![Build](https://github.com/iamgasgass/Gass-iManager/actions/workflows/build.yml/badge.svg)](https://github.com/iamgasgass/Gass-iManager/actions/workflows/build.yml)
[![Platform](https://img.shields.io/badge/platform-iOS%2026%2B-000000?logo=apple&logoColor=white)](#requisiti)
[![Devices](https://img.shields.io/badge/devices-iPhone%20%7C%20iPad-555555?logo=apple&logoColor=white)](#requisiti)
[![Xcode](https://img.shields.io/badge/Xcode-27.2-147EFB?logo=xcode&logoColor=white)](#compilare)
[![Swift](https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white)](#requisiti)
<br>
[![SwiftUI](https://img.shields.io/badge/SwiftUI-Liquid%20Glass-0A84FF?logo=swift&logoColor=white)](#funzionalità)
[![XcodeGen](https://img.shields.io/badge/project-XcodeGen-4B9CD3)](https://github.com/yonaskolb/XcodeGen)
[![JIT](https://img.shields.io/badge/JIT-rilevamento%20automatico-5BF0CF)](#rilevamento-jit)
[![Telemetry](https://img.shields.io/badge/telemetria-nessuna-2EA44F)](#privacy)
[![License](https://img.shields.io/badge/license-MIT-2EA44F)](LICENSE)

</div>

---

## Indice

- [Funzionalità](#funzionalità)
- [Rilevamento JIT](#rilevamento-jit)
- [Entitlement](#entitlement)
- [Requisiti](#requisiti)
- [Installazione](#installazione)
- [Compilare](#compilare)
- [Integrazione continua](#integrazione-continua)
- [Icona](#icona)
- [Struttura del progetto](#struttura-del-progetto)
- [Privacy](#privacy)
- [Licenza](#licenza)

## Funzionalità

| | |
| --- | --- |
| ⚡ **JIT automatico** | Scansione all'avvio, ascolto continuo in primo piano, ricontrollo immediato al ritorno nell'app, vibrazione quando il JIT si accende. |
| 🔬 **Sette prove** | Flag di firma del kernel, debugger collegato, entitlement, memoria eseguibile, `MAP_JIT` ed esecuzione reale di codice generato a runtime. |
| 🛡️ **Prova sicura** | L'esecuzione avviene solo dopo il permesso del kernel, una volta per avvio, protetta da una sentinella su disco contro i riavvii a ripetizione. |
| 🧾 **Rapporto** | Rapporto testuale completo da condividere: verdetto, flag in esadecimale e decodificati, esito di ogni prova, modello e versione di iOS. |
| 🔑 **Entitlement** | Catalogo di 75 chiavi note lette dalla firma, inclusa la categoria *JIT ed esecuzione*, con ricerca, filtri e valori copiabili. |
| 🪟 **Liquid Glass** | Interfaccia SwiftUI nativa con `glassEffect` e `GlassEffectContainer` di iOS 26. |

## Rilevamento JIT

Scylla non richiede di premere nulla:

1. **all'avvio** esegue subito una scansione completa;
2. **in primo piano** ascolta in continuo, ogni secondo per i primi due minuti di ascolto e poi ogni tre, finché il JIT non risulta attivo;
3. **al ritorno nell'app**, per esempio dopo aver usato lo strumento che collega il debugger, ricontrolla all'istante;
4. **quando il JIT compare** la scheda si illumina, il simbolo rimbalza, una vibrazione conferma e l'istante del rilevamento viene registrato.

Una volta attivo, il JIT resta tale finché il processo vive: l'ascolto si ferma da solo. Il rilevamento automatico si può disattivare dalla scheda **JIT**.

### Le prove

Il verdetto non si basa mai su un solo indizio, e le prove pratiche hanno sempre la precedenza sugli indizi.

| Prova | Tecnica | Ruolo |
| --- | --- | --- |
| Processo in debug | `csops(CS_OPS_STATUS)` → `CS_DEBUGGED` | Indizio principale: il kernel imposta il flag quando un debugger si collega e non lo toglie più |
| Memoria resa eseguibile | `mmap` RW → `mprotect` RX | **Prova decisiva**: una pagina appena scritta diventa eseguibile solo con il JIT attivo |
| Codice generato eseguito | `MOVZ W0, #casuale` · `RET` | Conferma finale: una funzione nativa scritta a runtime restituisce il valore casuale atteso |
| `get-task-allow` nella firma | entitlement | Prerequisito: senza questa chiave nessun debugger può collegarsi |
| Debugger collegato ora | `sysctl` → `P_TRACED` | Informativo: molti strumenti si scollegano dopo aver attivato il JIT |
| Regione `MAP_JIT` | `mmap` RWX con `MAP_JIT` | Informativo: richiede l'entitlement `dynamic-codesigning` |
| `dynamic-codesigning` | entitlement | Informativo: JIT senza debugger, riservato |

### Verdetti

| Verdetto | Significato |
| --- | --- |
| 🟢 **JIT attivo · verificato** | Codice generato a runtime eseguito con il risultato atteso. |
| 🟢 **JIT attivo · non eseguito** | Memoria eseguibile concessa; l'esecuzione non è stata effettuata (per esempio perché sospesa). |
| 🟠 **JIT limitato** | `CS_DEBUGGED` presente ma il sistema nega la memoria eseguibile: su alcune combinazioni recenti di iOS e dispositivo collegare il debugger non basta. |
| ⚪ **JIT non attivo** | Memoria eseguibile negata e processo mai collegato a un debugger. Scylla continua ad ascoltare. |
| 🟡 **Stato non determinabile** | Letture fallite, oppure il codice eseguito ha restituito un valore diverso da quello atteso. Un risultato sbagliato non viene mai presentato come JIT attivo. |

### Sicurezza della prova di esecuzione

- Il codice viene eseguito **solo dopo** che il kernel ha concesso la protezione eseguibile, e **una sola volta per avvio**: le scansioni successive riusano l'esito.
- La pagina rispetta W^X (prima scrivibile, poi eseguibile, mai entrambe) e la cache istruzioni viene sincronizzata con `sys_icache_invalidate` prima dell'esecuzione.
- Subito prima dell'esecuzione viene scritta una **sentinella** su disco, rimossa subito dopo. Se l'app venisse chiusa durante l'esecuzione, al riavvio la prova resta **sospesa** finché non la riabiliti: un'esecuzione problematica non si ripete mai da sola.
- I simboli di basso livello (`csops`, `sys_icache_invalidate`) sono risolti a runtime: se mancassero, la prova risulta non disponibile invece di impedire l'avvio.

### Come attivare il JIT

1. Firma l'app con `get-task-allow` (firma di sviluppo).
2. Collega un debugger a Scylla con lo strumento che preferisci, per esempio StikDebug, SideJITServer o Xcode.
3. Torna su Scylla: il resto è automatico.

## Entitlement

- Legge a runtime i valori firmati dell'app per un catalogo di **75 chiavi** note, raggruppate per categoria, inclusa **JIT ed esecuzione** (`get-task-allow`, `dynamic-codesigning`, chiavi dell'Hardened Runtime).
- Distingue **Presente**, **Assente** ed **Errore di lettura**: un errore non viene mai riportato come entitlement assente.
- Filtra per stato e cerca per chiave, servizio o categoria; mostra o nasconde i valori firmati, selezionabili e copiabili.
- Include `com.apple.developer.kernel.increased-memory-limit` come valore booleano della firma: la voce nel catalogo non abilita né richiede il privilegio.

Apple non offre alle app iOS un'API pubblica per enumerare ogni chiave possibile: il catalogo in [`EntitlementCatalog.swift`](Scylla/Services/EntitlementCatalog.swift) è esplicito e ampliabile. Una chiave fuori dal catalogo non può essere dichiarata assente solo perché non compare. La presenza di un entitlement non garantisce che il servizio sia configurato lato Apple, supportato dal dispositivo o autorizzato dall'utente.

## Requisiti

| | Versione |
| --- | --- |
| iOS / iPadOS | 26.0 o successivo |
| Dispositivi | iPhone, iPad |
| Xcode | 27 o successivo (verificato con **27.2**) |
| Swift | 6, concorrenza stretta (`complete`) |
| Generatore del progetto | [XcodeGen](https://github.com/yonaskolb/XcodeGen) |
| Dipendenze | [`AppEntitlements`](https://github.com/wiedem/app-entitlements) 2.x (Swift Package Manager) |

## Installazione

1. Apri la [pagina delle build](https://github.com/iamgasgass/Gass-iManager/actions/workflows/build.yml), scegli l'ultima esecuzione riuscita e scarica l'artefatto **Scylla-Unsigned-IPA**.
2. Firma l'IPA con il tuo strumento di sideload. Per attivare il JIT la firma deve includere `get-task-allow`.
3. Installa e apri Scylla.

> [!NOTE]
> L'IPA prodotto dalla CI non è firmato e non si installa così com'è. Il bundle identifier è `com.iamgasgass.scylla`: rispetto alla vecchia Gass iManager (`com.iamgasgass.gassimanager`) iOS lo installa come app nuova; la precedente si può eliminare.

## Compilare

```bash
brew install xcodegen
./Scripts/generate-project.sh
open Scylla.xcodeproj
```

Seleziona un iPhone con iOS 26 o successivo e premi **Run** (⌘R). Da terminale:

```bash
# build per il simulatore
xcodebuild build -project Scylla.xcodeproj -scheme Scylla \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO

# unit test
xcodebuild test -project Scylla.xcodeproj -scheme Scylla \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' CODE_SIGNING_ALLOWED=NO
```

La prima risoluzione dei pacchetti Swift richiede la rete.

| Identificativo | Valore |
| --- | --- |
| App, progetto, target, modulo | `Scylla` |
| Bundle identifier | `com.iamgasgass.scylla` |
| Test | `com.iamgasgass.scylla.tests` |
| Versione | `1.1.0` (build `2`) |

`Scylla/Scylla.entitlements` è volutamente vuoto: il progetto non presume capability come APNs, iCloud o App Groups. Abilita quelle che ti servono in Xcode e firma con il tuo Team ID.

## Integrazione continua

Il workflow [`build.yml`](.github/workflows/build.yml) gira sul runner GitHub **`xcode-27`** a ogni push su `main`, a ogni pull request e su richiesta:

1. sceglie **automaticamente l'Xcode stabile più recente** installato (oggi 27.2; beta e RC esclusi) e fallisce se fosse più vecchio di Xcode 27;
2. genera `Scylla.xcodeproj` con XcodeGen e compila la configurazione `Release` per `generic/platform=iOS`;
3. verifica nome, bundle identifier, versioni, **icona compilata nel bundle** e launch screen;
4. crea e carica `Scylla-Unsigned.ipa`;
5. esegue gli **unit test** sul simulatore iPhone numerato più recente con iOS 26 o successivo;
6. carica i log di build e test e scrive nel riepilogo della run toolchain e risultati dei test.

## Icona

<p align="center"><img src="Design/Readme/icon-variants.png" width="600" alt="Le tre varianti dell'icona: principale, scura e tinted"></p>
<p align="center"><sub>Principale · Scura · Tinted</sub></p>

Due delle teste di Scilla, draghi marini con corna, fauci aperte e lingua biforcuta, emergono dallo stretto e sprigionano un fulmine: il JIT. L'icona è disegnata in SVG e generata nelle tre varianti richieste da iOS: principale (RGB senza trasparenza, come richiede Apple), scura (sfondo trasparente, lo sfondo lo aggiunge il sistema) e tinted (scala di grigi).

```bash
cd Design/Icon
python3 make_icon_svg.py main dark tinted     # main.svg, dark.svg, tinted.svg
node render.js main.svg dark.svg tinted.svg   # PNG 1024×1024 (richiede Playwright)
```

`AppIcon.svg`, `AppIcon-Dark.svg` e `AppIcon-Tinted.svg` sono le copie versionate; i PNG finali sono in [`AppIcon.appiconset`](Scylla/Resources/Assets.xcassets/AppIcon.appiconset).

## Struttura del progetto

```text
.
├── .github/workflows/build.yml       CI: Xcode più recente, IPA, verifiche, unit test
├── Design/
│   ├── Icon/                         sorgenti SVG e generatore dell'icona
│   └── Readme/                       immagini di questo README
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
│   └── Resources/Assets.xcassets     icona, logo, colore d'accento
├── ScyllaTests/
│   ├── EntitlementCatalogTests.swift
│   └── JITDetectorTests.swift        verdetti, flag, codifica macchina, prove reali, sentinella
├── Scripts/generate-project.sh
├── project.yml                       definizione del progetto per XcodeGen
└── LICENSE
```

## Privacy

Tutto avviene sul dispositivo: nessun server, nessun analytics, nessuna telemetria. Il rapporto JIT lascia l'app solo se lo condividi tu.

## Licenza

Distribuito con licenza [MIT](LICENSE). La dipendenza [`AppEntitlements`](https://github.com/wiedem/app-entitlements) mantiene la propria licenza MIT e resta attribuita al suo autore.
