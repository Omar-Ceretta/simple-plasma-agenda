# Simple Plasma Agenda

**0.2.23 — native Akonadi reader** · KDE Plasma 6

[Italiano](#italiano) · [English](#english) · [Changelog](CHANGELOG.md) · [Testing](TESTING.md)

## Italiano

Simple Plasma Agenda è un plasmoide leggero per il desktop di KDE Plasma 6. Mostra gli appuntamenti in arrivo dei calendari configurati in KDE PIM / Akonadi, senza sostituire KOrganizer.

### Novità della 0.2.23

Il lettore C++ nativo interroga Akonadi direttamente attraverso le API KDE, invece di usare il modello di eventi di Plasma. Questo risolve sul sistema Fedora 45 del manutentore il problema per cui gli appuntamenti non comparivano al primo accesso alla sessione e richiedevano il riavvio di Plasma.

- Rispetta rigorosamente la selezione dei calendari locali, conservando colori, orari, eventi giornalieri e ricorrenze.
- Ritenta automaticamente quando Akonadi non è pronto: stato di caricamento, errore temporaneo e assenza reale di eventi sono distinti.
- Aggiorna la cache locale ogni minuto, con tre tentativi supplementari durante l'avvio e nuovi tentativi in caso di errore.
- Il pulsante di aggiornamento legge anche la cache e richiede la sincronizzazione delle risorse Google; niente sincronizzazione remota automatica aggiuntiva da parte del widget. Akonadi continua a gestire la propria sincronizzazione.
- Ripristina nel pacchetto il file audio e le impostazioni introdotte nella versione locale precedente; mantiene e aggiorna la traduzione italiana.

### Caratteristiche

- Intervallo selezionabile: 1, 3, 5, 7, 14, 21 o 28 giorni; oggi, domani e date successive.
- Settimana da lunedì/domenica, separatori settimanali e titolo opzionali.
- Sfondo solido/traslucido, tre livelli di trasparenza, colori di sistema/chiari/scuri, angoli, densità e dimensione del testo configurabili.
- Evidenziazione semantica degli appuntamenti imminenti (15 minuti) e in corso; attenuazione degli eventi conclusi.
- Avviso sonoro facoltativo a 15 minuti dall'inizio di un evento con orario, senza ripetizioni o recupero tardivo; disattivato di default (richiede uno tra `pw-play`, `paplay`, `aplay`).
- Clic sull'evento per aprire il giorno corrispondente in KOrganizer; navigazione da tastiera.
- Interfaccia inglese e italiana.

### Installazione e aggiornamento

**Prerequisiti:** una sessione KDE Plasma 6, accesso ai repository della distribuzione e KDE PIM/Akonadi. Occorrono inoltre CMake, compilatore C++, Qt 6 e librerie di sviluppo KDE Frameworks 6 / Akonadi. Il setup rileva il gestore pacchetti e propone le dipendenze; chiede conferma prima di usare sudo. Arch e Tumbleweed possono richiedere un aggiornamento generale del sistema, esplicitamente indicato dal setup.

Scarica il codice sorgente completo da GitHub (Code → Download ZIP, poi estrai) oppure:

```bash
git clone https://github.com/Omar-Ceretta/simple-plasma-agenda.git
cd simple-plasma-agenda
bash scripts/install.sh
```

Dalla cartella estratta, il comando è lo stesso: `bash scripts/install.sh` (senza sudo).

Il setup:
1. Controlla Plasma 6 e la distribuzione.
2. Verifica e, previa conferma, installa le dipendenze di sistema.
3. Apre KOrganizer per configurare il proprio account o calendario locale, se necessario.
4. Mostra il selettore grafico dei calendari Akonadi (uno o più).
5. Compila e verifica il lettore per il PC in uso; salva una copia del precedente widget, installa la nuova versione e propone un solo riavvio di Plasma.

Aggiungi poi **Simple Plasma Agenda** al desktop tramite la modalità modifica di Plasma. Per un aggiornamento su un PC con KDE PIM e calendari già configurati:

```bash
bash scripts/install.sh --widget
```

Non è sufficiente copiare la directory del widget da un'altra distribuzione: il binario nativo deve essere compatibile con le librerie del nuovo PC. Il setup non richiede un account Google: è possibile usare qualsiasi risorsa Akonadi che esponga eventi.

### Comandi utili

| Comando | Funzione |
|---|---|
| `bash scripts/install.sh --check` | Diagnostica preliminare, senza installare nulla |
| `bash scripts/install.sh --deps` | Verifica e propone le dipendenze |
| `bash scripts/install.sh --calendars` | Cambia la selezione dei calendari |
| `bash scripts/install.sh --widget` | Compila, verifica e aggiorna usando la selezione esistente |
| `bash scripts/package.sh` | Crea in `dist/` lo ZIP sorgente distribuibile |

La selezione usa la configurazione KDE PIM `PIMEventsPlugin/calendars` condivisa con l'orologio di Plasma; si può cambiare anche nella configurazione dell'orologio. Le modifiche vengono lette dal plasmoide al successivo aggiornamento, senza riavviare Plasma. Gli ID delle raccolte sono specifici del PC. Il modulo PIM di Plasma rimane necessario al selettore grafico, ma non al lettore degli eventi del plasmoide.

### Compatibilità e collaudo

| Distribuzione | Percorso setup | Stato 0.2.23 |
|---|---|---|
| Fedora KDE 45 | dnf | Lettore nativo e avvio a freddo verificati; nuovo setup integrato da collaudare |
| Debian / Ubuntu / Kubuntu / derivate con Plasma 6 e KDE PIM 6 | apt | Previsto, da collaudare |
| Arch Linux / derivate | pacman | Previsto, da collaudare |
| openSUSE Tumbleweed / Leap con Plasma 6 | zypper | Previsto, da collaudare |

Le versioni precedenti del setup erano state provate su varie distribuzioni; il nuovo lettore richiede una nuova verifica. Su distribuzioni con componenti KDE meno recenti, la compilazione potrebbe non riuscire. Vedi [TESTING.md](TESTING.md).

### Diagnostica e privacy

Se gli appuntamenti non appaiono: verifica che siano visibili in KOrganizer, esegui `bash scripts/install.sh --calendars` e poi aggiorna il widget. Il lettore installato può essere verificato senza stampare il contenuto privato degli eventi:

```bash
"${XDG_DATA_HOME:-$HOME/.local/share}/plasma/plasmoids/com.simple.plasma.agenda/contents/bin/simple-agenda-reader" --check --days 7
```

Account e credenziali rimangono in KDE PIM. Il lettore usa solo la cache Akonadi e la configurazione locale, non interroga il database direttamente e non comunica con servizi remoti. Backup del widget in `${XDG_DATA_HOME:-$HOME/.local/share}/simple-agenda/backups/`; le impostazioni delle istanze Plasma non vengono cancellate dal setup.

---

## English

Simple Plasma Agenda is a lightweight KDE Plasma 6 desktop widget that displays upcoming events from calendars configured in KDE PIM / Akonadi. It is an agenda, not a replacement for KOrganizer.

### What's new in 0.2.23

A native C++ reader uses KDE's Akonadi APIs directly instead of Plasma's calendar events model. On the maintainer's Fedora 45 system, it fixes the cold-login problem that previously required restarting Plasma to see events.

- Strict filtering by selected local calendars, retaining calendar colours, times, all-day events and recurring occurrences.
- Automatic retries when Akonadi is not ready; loading, temporary failure and an empty calendar are distinct states.
- Local polling every minute, three extra startup attempts and retries on errors.
- Manual refresh reads the cache and requests a Google resource synchronization. No additional automatic remote synchronization; Akonadi keeps its own sync schedule.
- Includes the previously missing sound asset, associated settings and updated Italian translations.

### Features

- Selectable 1, 3, 5, 7, 14, 21 or 28-day range; today, tomorrow and subsequent dates.
- Monday/Sunday start, optional weekly dividers and title.
- Solid/translucent backgrounds, three transparency levels, system/light/dark colours, adjustable corners, density and text size.
- Semantic highlighting of imminent (15 minutes) and ongoing events; dimming of finished events.
- Optional sound at T−15 minutes for timed events only, no late catch-up or repetition; off by default (requires one of `pw-play`, `paplay`, `aplay`).
- Click an event to open its day in KOrganizer; keyboard navigation.
- English and Italian interface.

### Installation and updates

**Requirements:** KDE Plasma 6, distribution package repositories, KDE PIM/Akonadi, and native build dependencies (CMake, C++ compiler, Qt 6, KDE Frameworks 6 and Akonadi development libraries). The installer detects the package manager and requests confirmation before sudo. On Arch and Tumbleweed, a full system update may be needed and is explicitly announced.

Download the complete source ZIP (Code → Download ZIP and extract), or:

```bash
git clone https://github.com/Omar-Ceretta/simple-plasma-agenda.git
cd simple-plasma-agenda
bash scripts/install.sh
```

Run as your regular Plasma user, not root. The installer checks the system, offers to install dependencies, opens KOrganizer for calendar setup, shows a graphical calendar picker, builds and tests the native reader, backs up the old widget, installs the new version and offers a one-time Plasma restart.

Add **Simple Plasma Agenda** via Plasma desktop Edit Mode → Add Widgets. On a PC with KDE PIM and calendars already configured, update with:

```bash
bash scripts/install.sh --widget
```

Copying the installed widget directory across distributions is not a reliable installation method: the reader must match the target system libraries. A Google account is not required.

| Command | Purpose |
|---|---|
| `bash scripts/install.sh --check` | Read-only preflight |
| `bash scripts/install.sh --deps` | Check and offer dependencies |
| `bash scripts/install.sh --calendars` | Change the calendar selection |
| `bash scripts/install.sh --widget` | Build/test/update using the current selection |
| `bash scripts/package.sh` | Generate a redistributable source ZIP in `dist/` |

The calendar picker shares KDE PIM's local `PIMEventsPlugin/calendars` selection with the Plasma clock. The widget reads changes on its next update without a Plasma restart. Collection IDs are local to the computer. The PIM configuration module is still needed for the graphical picker, not for rendering events.

### Compatibility

| Distribution | Installer path | 0.2.23 status |
|---|---|---|
| Fedora KDE 45 | dnf | Native reader and cold login verified; integrated installer pending |
| Debian / Ubuntu / Kubuntu / derivatives with Plasma 6 and KDE PIM 6 | apt | Intended, pending test |
| Arch / derivatives | pacman | Intended, pending test |
| openSUSE Tumbleweed / Leap with Plasma 6 | zypper | Intended, pending test |

Historical multi-distribution tests concern previous versions. Older KDE stacks may not provide compatible development libraries. See [TESTING.md](TESTING.md).

### Diagnostics and privacy

If events do not appear, check KOrganizer first, run `bash scripts/install.sh --calendars`, then refresh the widget. To check the installed reader without printing private event details:

```bash
"${XDG_DATA_HOME:-$HOME/.local/share}/plasma/plasmoids/com.simple.plasma.agenda/contents/bin/simple-agenda-reader" --check --days 7
```

Accounts and credentials remain with KDE PIM. The reader accesses the local Akonadi cache and configuration only, not the database directly or remote services. Widget backups are under `${XDG_DATA_HOME:-$HOME/.local/share}/simple-agenda/backups/`. The installer does not delete existing Plasma widget instance settings.

## License / Licenza

GPL-3.0 — see [LICENSE](LICENSE), [NOTICE.md](NOTICE.md) and [AI_ASSISTED_DEVELOPMENT.md](AI_ASSISTED_DEVELOPMENT.md).
