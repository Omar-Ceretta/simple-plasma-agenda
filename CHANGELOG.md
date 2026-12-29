# Changelog

## Italiano

### 0.2.23 — 2026-12-29

- Lettore C++ nativo con API Akonadi; filtro per raccolta, colori, ricorrenze ed eventi giornalieri, indipendente dal modello eventi di Plasma.
- Corretto il mancato caricamento all'avvio mediante lettura indipendente, tentativi supplementari e aggiornamento della cache locale ogni minuto.
- Sincronizzazione Google aggiuntiva solo manuale; stati di caricamento/errore/assenza di calendari separati.
- Inclusi asset WAV e impostazioni dell'avviso sonoro opzionale; aggiornate traduzioni.
- Setup da sorgente: dipendenze native, compilazione, test pre-installazione, backup e selettore KDE PIM conservato; pacchetto sorgente anziché binario universale.
- Lettore e avvio a freddo verificati su Fedora 45. Setup integrato e altri sistemi da collaudare.

### 0.2.22 — 2026-08-27

- Rifiniti gli spazi della pagina **Aspetto**: messaggio introduttivo con margini e opzioni booleane leggermente rientrate.
- La sezione **Fonte del calendario** mostra ora un comando concreto e selezionabile: `./scripts/install.sh --calendars`.
- Nuovo default del raggio degli angoli: **12 px**.
- Titolo del widget opzionale; quando è nascosto resta la sola azione di refresh nella testata compatta.
- Sfondo traslucido con tre livelli: **Bassa / Media / Alta** trasparenza.
- Evidenziazione opzionale degli eventi che iniziano entro 15 minuti (colore neutro KDE) e di quelli in corso (colore positivo KDE), senza animazioni.
- Avviso sonoro discreto opzionale a **T−15 minuti** per gli eventi con orario: una sola riproduzione, nessun recupero tardivo dopo riavvio/sospensione e nessun suono per eventi “tutto il giorno”.
- Separatori settimanali ora opzionali.
- Tooltip del titolo traducibile e abbreviato a **«Clicca su un evento per aprirlo in KOrganizer»**.
- Rimossi i riferimenti al vecchio percorso di configurazione esterno dal widget e dal fallback dell'installer.
- Backend Akonadi/pimevents, sincronizzazione e apertura di KOrganizer invariati.
- Modifiche della 0.2.22 validate su **Fedora KDE 44 / Plasma 6.6.4**; nessun nuovo percorso distro-specifico introdotto.

### 0.2.21 — widget 2026-08-26; installer/documentazione aggiornati fino al 2026-08-27

- Dimensione iniziale ridotta a **19 × 21** unità Kirigami, con coefficienti responsive ricalibrati.
- Tooltip del titolo aggiornato a **«Clicca su un evento per aprirne il giorno su KOrganizer»**.
- Aggiunto `scripts/install.sh`, utilizzabile dal repository o come script standalone: rileva `dnf` / `apt` / `pacman` / `zypper`, chiede conferma prima di `sudo` e scarica l'asset stabile della release quando necessario.
- L'installer usa un wizard in 5 passaggi, verifica realmente KOrganizer, apre l'app per la configurazione dell'account e propone un aggiornamento completo se rileva librerie di sistema non allineate.
- Aggiunto un selettore temporaneo delle collection Akonadi (`--calendars`) che configura `PIMEventsPlugin/calendars` senza interrogare il database Akonadi; quando la selezione cambia, Plasma viene ricaricato solo su conferma e senza reboot.
- Su **openSUSE Tumbleweed** l'installer esegue `zypper refresh` + `zypper dist-upgrade` prima dell'installazione PIM; su **Leap** usa il normale percorso `zypper` stabile.
- `scripts/package.sh` genera sia l'artefatto versionato sia `Simple-Plasma-Agenda.plasmoid` con nome stabile per le release.
- Installer validato end-to-end su **Fedora KDE 44, Arch Linux, Kubuntu 26.04, openSUSE Tumbleweed e openSUSE Leap 16.0**; smoke test PASS su **TUXEDO OS Debian base**. Il plasmoide 0.2.21 è inoltre PASS su **KDE neon User Edition 24.04**.
- Documentazione snellita e riallineata al flusso di installazione realmente testato.

### 0.2.20 — 2026-08-26

- Prima riduzione della geometria iniziale da **22 × 26** a **21 × 24**.
- Versione in `metadata.json` riallineata alla versione di sviluppo.
- Build intermedia, sostituita dalla 0.2.21.

### 0.2.19 — 2026-08-25

- Prima sincronizzazione Google automatica ritardata da 1,5 a **20 secondi** dopo l'avvio del plasmoide.
- Refresh manuale ancora immediato; auto-refresh successivi ogni 5 minuti.
- PASS su Kubuntu 26.04, Arch Linux e openSUSE Tumbleweed.

### 0.2.18 — 2026-08-25

- Migliorata la portabilità del clic evento: avvio esplicito di KOrganizer prima dell'attivazione finestra via KWin.

### 0.2.17 — 2026-08-25

- Sostituiti i comandi Qt-specifici `qdbus` con `busctl --user`.
- Aggiunti hover, focus da tastiera, attivazione Invio/Spazio e metadati di accessibilità.

---

## English

### 0.2.23 — 2026-12-29

- Native C++ Akonadi API reader with collection filtering, colours, occurrences and all-day events, independent of Plasma's event model.
- Fixed missing events at login through independent reads, startup retries and one-minute local polling.
- Additional Google synchronization is manual only; distinct loading, error and missing-selection states.
- Included optional sound alert WAV and settings; updated translations.
- Source installer builds and checks the reader locally, backs up the old widget and retains the KDE PIM calendar picker; source archives replace generic binary packages.
- Native reader and cold login validated on Fedora 45. Integrated installer and other systems pending testing.

### 0.2.22 — 2026-08-27

- Refined **Appearance** page spacing: the introductory message now has margins and boolean options are slightly indented.
- **Calendar source** now shows a concrete, selectable command: `./scripts/install.sh --calendars`.
- New default corner radius: **12 px**.
- Optional widget title; when hidden, only the refresh action remains in the compact header.
- Translucent background now offers **Low / Medium / High** transparency.
- Optional semantic highlighting for events starting within 15 minutes (KDE neutral color) and events in progress (KDE positive color), with no animation.
- Optional subtle **T−15 minute** sound for timed events: one playback only, no late catch-up after restart/suspend, and no sound for all-day events.
- Week separators are now optional.
- The title tooltip is translatable and shortened to **“Click an event to open it in KOrganizer”**.
- Removed references to the old external configuration path from the widget and the installer fallback.
- Akonadi/pimevents backend, synchronization and KOrganizer opening logic are unchanged.
- 0.2.22 changes validated on **Fedora KDE 44 / Plasma 6.6.4**; no new distro-specific path was introduced.

### 0.2.21 — widget 2026-08-26; installer/docs updated through 2026-08-27

- Reduced the initial size to **19 × 21** Kirigami grid units and recalibrated responsive coefficients.
- Updated the title tooltip to **“Clicca su un evento per aprirne il giorno su KOrganizer”**.
- Added `scripts/install.sh`, usable from a checkout or standalone: it detects `dnf` / `apt` / `pacman` / `zypper`, asks before `sudo`, and downloads the stable release asset when needed.
- The installer uses a 5-step wizard, performs a real KOrganizer runtime check, opens the app for account setup, and offers a full system update when it detects out-of-sync libraries.
- Added a temporary Akonadi collection selector (`--calendars`) that configures `PIMEventsPlugin/calendars` without querying the Akonadi database; when the selection changes, Plasma is reloaded only after confirmation and without a reboot.
- On **openSUSE Tumbleweed** the installer runs `zypper refresh` + `zypper dist-upgrade` before PIM installation; on **Leap** it uses the normal stable `zypper` path.
- `scripts/package.sh` now creates both the versioned artifact and the stable `Simple-Plasma-Agenda.plasmoid` release name.
- Installer validated end-to-end on **Fedora KDE 44, Arch Linux, Kubuntu 26.04, openSUSE Tumbleweed and openSUSE Leap 16.0**; smoke test PASS on **TUXEDO OS, Debian base**. The 0.2.21 widget is also PASS on **KDE neon User Edition 24.04**.
- Documentation was trimmed and aligned with the installation flow actually tested.

### 0.2.20 — 2026-08-26

- First reduction of the initial geometry from **22 × 26** to **21 × 24**.
- Aligned `metadata.json` with the development version.
- Intermediate build superseded by 0.2.21.

### 0.2.19 — 2026-08-25

- Delayed the first automatic Google synchronization from 1.5 to **20 seconds** after widget startup.
- Manual refresh remains immediate; later automatic refreshes remain every 5 minutes.
- PASS on Kubuntu 26.04, Arch Linux and openSUSE Tumbleweed.

### 0.2.18 — 2026-08-25

- Improved event-click portability by explicitly launching KOrganizer before KWin window activation.

### 0.2.17 — 2026-08-25

- Replaced Qt-specific `qdbus` commands with `busctl --user`.
- Added hover, keyboard focus, Enter/Space activation and accessibility metadata.
