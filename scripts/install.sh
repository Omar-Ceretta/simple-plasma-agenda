#!/usr/bin/env bash
set -euo pipefail

APP_ID="com.simple.plasma.agenda"

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd)"

log()  { printf '\n==> %s\n' "$*"; }
warn() { printf '\nWARNING: %s\n' "$*" >&2; }
die()  { printf '\nERROR: %s\n' "$*" >&2; exit 1; }

if [[ -t 1 && "${TERM:-dumb}" != "dumb" ]]; then
    COLOR_GREEN=$'\033[32m'
    COLOR_BOLD=$'\033[1m'
    COLOR_RESET=$'\033[0m'
else
    COLOR_GREEN=''
    COLOR_BOLD=''
    COLOR_RESET=''
fi

KORGANIZER_CHECK_ERROR=''
KORGANIZER_LOG='/tmp/simple-plasma-agenda-korganizer.log'
PIMEVENTS_SELECTION_CHANGED=0

step() {
    local number="$1" total="$2" title="$3"
    printf '\n%s[%s/%s] %s%s\n' "$COLOR_BOLD" "$number" "$total" "$title" "$COLOR_RESET"
}

step_done() {
    local number="$1" total="$2" title="$3"
    printf '%s✓%s [%s/%s] %s\n' "$COLOR_GREEN" "$COLOR_RESET" "$number" "$total" "$title"
}

usage() {
    cat <<'USAGE'
Simple Plasma Agenda — assisted installer

Usage:
  ./scripts/install.sh
  ./scripts/install.sh --check
  ./scripts/install.sh --deps
  ./scripts/install.sh --widget
  ./scripts/install.sh --calendars
  ./scripts/install.sh --help

Run from a complete source checkout or extracted source archive.

Modes:
  (default)  Run the 5-step assisted setup: check the system, prepare KDE
             PIM/Akonadi, open KOrganizer for calendar setup, select the
             calendars, then build the native reader and install/update the widget.
  --check    Read-only preflight report.
  --deps     Check and, if needed, offer to install KDE PIM/Akonadi and native build dependencies.
  --widget     Build and install/update using the existing calendar selection.
               Requires a complete source checkout or archive.
  --calendars  Open the temporary Akonadi calendar selector and update the global
               KDE PIM calendar list used by Simple Plasma Agenda and the clock.

The script never configures calendar accounts, passwords or credentials.
Calendar selection is performed locally from Akonadi collection metadata only.
USAGE
}

load_os_release() {
    [[ -r /etc/os-release ]] || die "/etc/os-release not found"
    # shellcheck disable=SC1091
    . /etc/os-release
    OS_ID="${ID:-unknown}"
    OS_LIKE="${ID_LIKE:-}"
    OS_NAME="${PRETTY_NAME:-$OS_ID}"
}

is_debian_family() {
    [[ "$OS_ID" == "debian" || "$OS_ID" == "ubuntu" || "$OS_ID" == "kubuntu" || "$OS_ID" == "neon" || "$OS_ID" == "tuxedo" || " $OS_LIKE " == *" debian "* || " $OS_LIKE " == *" ubuntu "* ]]
}

is_tumbleweed() {
    [[ "$OS_ID" == "opensuse-tumbleweed" || "$OS_NAME" == *"Tumbleweed"* ]]
}

detect_package_manager() {
    load_os_release

    case "$OS_ID" in
        fedora|rhel|centos|rocky|almalinux)
            command -v dnf >/dev/null 2>&1 || die "This system looks Fedora/RHEL-based, but dnf was not found."
            PKG_MANAGER="dnf"
            ;;
        arch|manjaro|endeavouros)
            command -v pacman >/dev/null 2>&1 || die "This system looks Arch-based, but pacman was not found."
            PKG_MANAGER="pacman"
            ;;
        opensuse-tumbleweed|opensuse-leap|opensuse|sles)
            command -v zypper >/dev/null 2>&1 || die "This system looks openSUSE-based, but zypper was not found."
            PKG_MANAGER="zypper"
            ;;
        *)
            if is_debian_family; then
                command -v apt-get >/dev/null 2>&1 || die "This system looks Debian/Ubuntu-based, but apt-get was not found."
                PKG_MANAGER="apt"
            elif command -v dnf >/dev/null 2>&1; then
                PKG_MANAGER="dnf"
            elif command -v apt-get >/dev/null 2>&1; then
                PKG_MANAGER="apt"
            elif command -v pacman >/dev/null 2>&1; then
                PKG_MANAGER="pacman"
            elif command -v zypper >/dev/null 2>&1; then
                PKG_MANAGER="zypper"
            else
                die "No supported package manager found (dnf, apt, pacman, zypper)."
            fi
            ;;
    esac
}

package_list() {
    case "$PKG_MANAGER" in
        dnf) echo "akonadi-server kdepim-runtime kdepim-addons korganizer cmake gcc-c++ make qt6-qtbase-devel kf6-kconfig-devel kf6-kcalendarcore-devel akonadi-server-devel" ;;
        apt) echo "akonadi-server kdepim-runtime kdepim-addons korganizer cmake build-essential qt6-base-dev libkf6config-dev libkf6calendarcore-dev libakonadi-dev" ;;
        pacman) echo "akonadi kdepim-runtime kdepim-addons korganizer cmake gcc make qt6-base kconfig kcalendarcore" ;;
        zypper) echo "akonadi kdepim-runtime kdepim-addons korganizer cmake gcc-c++ make qt6-base-devel kf6-kconfig-devel kf6-kcalendarcore-devel akonadi-devel" ;;
        *) die "Unsupported package manager: $PKG_MANAGER" ;;
    esac
}

missing_packages() {
    local package
    for package in $(package_list); do
        case "$PKG_MANAGER" in
            dnf|zypper) rpm -q "$package" >/dev/null 2>&1 || printf '%s ' "$package" ;;
            apt) [[ "$(dpkg-query -W -f='${db:Status-Status}' "$package" 2>/dev/null || true)" == installed ]] || printf '%s ' "$package" ;;
            pacman) pacman -Q "$package" >/dev/null 2>&1 || printf '%s ' "$package" ;;
        esac
    done
    return 0
}

require_source() {
    [[ -f "$REPO_ROOT/native/CMakeLists.txt" && -f "$REPO_ROOT/native/reader.cpp" && -f "$REPO_ROOT/metadata.json" && -d "$REPO_ROOT/contents" ]] ||
        die "Complete source required. Download the GitHub source ZIP or clone https://github.com/Omar-Ceretta/simple-plasma-agenda."
}

find_pimevents() {
    local path
    for path in /usr/lib /usr/lib64 /usr/lib/x86_64-linux-gnu; do
        [[ -d "$path" ]] || continue
        find "$path" -type f -path '*/plasmacalendarplugins/pimevents.so' -print -quit 2>/dev/null || true
    done | head -n 1
}

pimevents_calendar_selection() {
    command -v kreadconfig6 >/dev/null 2>&1 || return 0
    kreadconfig6 --file plasmashellrc --group PIMEventsPlugin --key calendars 2>/dev/null || true
}

detect_pim_calendars_qml_module() {
    local root qt_root
    local -a roots=(
        /usr/lib64/qt6/qml
        /usr/lib/qt6/qml
        /usr/lib/x86_64-linux-gnu/qt6/qml
        /usr/lib/aarch64-linux-gnu/qt6/qml
    )

    if command -v qtpaths6 >/dev/null 2>&1; then
        qt_root="$(qtpaths6 --query QT_INSTALL_QML 2>/dev/null || true)"
        [[ -n "$qt_root" ]] && roots=("$qt_root" "${roots[@]}")
    fi

    for root in "${roots[@]}"; do
        [[ -d "$root" ]] || continue
        if [[ -f "$root/org/kde/plasma/PimCalendars/qmldir" ]]; then
            printf '%s\n' 'org.kde.plasma.PimCalendars'
            return 0
        fi
        if [[ -f "$root/org/kde/CalendarEventsPlugin/qmldir" ]]; then
            printf '%s\n' 'org.kde.CalendarEventsPlugin'
            return 0
        fi
    done

    return 1
}

plasmoid_installed() {
    command -v kpackagetool6 >/dev/null 2>&1 && \
        kpackagetool6 -t Plasma/Applet -s "$APP_ID" >/dev/null 2>&1
}

pim_components_present() {
    command -v akonadictl >/dev/null 2>&1 && \
        command -v korganizer >/dev/null 2>&1 && \
        [[ -n "$(find_pimevents)" ]]
}

korganizer_runtime_check() {
    KORGANIZER_CHECK_ERROR=''
    command -v korganizer >/dev/null 2>&1 || return 1

    local output
    if output="$(korganizer --version 2>&1)"; then
        return 0
    fi

    KORGANIZER_CHECK_ERROR="$output"
    return 1
}

pim_ready() {
    pim_components_present && korganizer_runtime_check
}

check_plasma() {
    command -v plasmashell >/dev/null 2>&1 || die "plasmashell not found. Simple Plasma Agenda requires KDE Plasma 6."
    command -v kpackagetool6 >/dev/null 2>&1 || die "kpackagetool6 not found. Simple Plasma Agenda requires KDE Plasma 6."

    local version
    version="$(plasmashell --version 2>/dev/null | head -n 1 || true)"
    [[ "$version" == *" 6."* ]] || die "Plasma 6 is required; detected: ${version:-unknown}."
}

check_system() {
    detect_package_manager

    printf '\nSimple Plasma Agenda — preflight\n'
    printf '%-24s %s\n' "Distribution:" "$OS_NAME"
    printf '%-24s %s\n' "Package manager:" "$PKG_MANAGER"
    local missing
    missing="$(missing_packages)"
    printf '%-24s %s\n' "Missing packages:" "${missing:-none}"

    if command -v plasmashell >/dev/null 2>&1; then
        printf '%-24s %s\n' "Plasma:" "$(plasmashell --version 2>/dev/null | head -n 1 || true)"
    else
        printf '%-24s %s\n' "Plasma:" "MISSING"
    fi

    printf '%-24s %s\n' "kpackagetool6:" "$(command -v kpackagetool6 >/dev/null 2>&1 && printf OK || printf MISSING)"
    printf '%-24s %s\n' "busctl:" "$(command -v busctl >/dev/null 2>&1 && printf OK || printf MISSING)"
    if ! command -v korganizer >/dev/null 2>&1; then
        printf '%-24s %s\n' "KOrganizer:" "MISSING"
    elif korganizer_runtime_check; then
        printf '%-24s %s\n' "KOrganizer:" "OK"
    else
        printf '%-24s %s\n' "KOrganizer:" "BROKEN"
    fi

    if command -v akonadictl >/dev/null 2>&1; then
        local akonadi_status control_status server_status
        akonadi_status="$(akonadictl status 2>&1 || true)"
        control_status="$(printf '%s\n' "$akonadi_status" | sed -n 's/^Akonadi Control: //p' | head -n 1)"
        server_status="$(printf '%s\n' "$akonadi_status" | sed -n 's/^Akonadi Server: //p' | head -n 1)"
        printf '%-24s %s\n' "Akonadi Control:" "${control_status:-UNKNOWN}"
        printf '%-24s %s\n' "Akonadi Server:" "${server_status:-UNKNOWN}"
    else
        printf '%-24s %s\n' "Akonadi Control:" "MISSING"
        printf '%-24s %s\n' "Akonadi Server:" "MISSING"
    fi

    local pimevents pim_selection
    pimevents="$(find_pimevents)"
    printf '%-24s %s\n' "pimevents:" "${pimevents:-NOT FOUND}"
    pim_selection="$(pimevents_calendar_selection)"
    printf '%-24s %s\n' "PIM calendars:" "${pim_selection:-not configured}"

    if plasmoid_installed; then
        printf '%-24s %s\n' "Simple Agenda:" "installed"
    else
        printf '%-24s %s\n' "Simple Agenda:" "not installed"
    fi
}

confirm() {
    local prompt="$1" answer
    [[ -t 0 ]] || return 1
    printf '\n%s [y/N] ' "$prompt"
    read -r answer
    case "$answer" in
        y|Y|yes|YES|Yes) return 0 ;;
        *) return 1 ;;
    esac
}

confirm_default_yes() {
    local prompt="$1" answer
    [[ -t 0 ]] || return 1
    printf '\n%s [Y/n] ' "$prompt"
    read -r answer
    case "$answer" in
        n|N|no|NO|No) return 1 ;;
        *) return 0 ;;
    esac
}

launch_korganizer() {
    korganizer_runtime_check || return 1

    : > "$KORGANIZER_LOG"

    if command -v pgrep >/dev/null 2>&1 && pgrep -x korganizer >/dev/null 2>&1; then
        return 0
    fi

    # KOrganizer is single-instance on the tested Plasma systems. Give it a
    # few seconds before declaring success: a broken library stack can make the
    # process appear briefly and then exit before any window is shown.
    nohup korganizer >"$KORGANIZER_LOG" 2>&1 </dev/null &
    sleep 3

    if command -v pgrep >/dev/null 2>&1; then
        pgrep -x korganizer >/dev/null 2>&1 && return 0
    else
        return 0
    fi

    return 1
}

calendar_setup_wizard() {
    step 3 5 "Connect a calendar in KOrganizer"

    if ! launch_korganizer; then
        warn "KOrganizer was installed but did not stay open."
        if [[ -s "$KORGANIZER_LOG" ]]; then
            printf '\nKOrganizer output:\n' >&2
            tail -n 12 "$KORGANIZER_LOG" >&2 || true
        fi
        printf '\nSetup paused. Fix KOrganizer, then run the installer again.\n'
        return 1
    fi

    printf '%s✓%s KOrganizer is open.\n' "$COLOR_GREEN" "$COLOR_RESET"
    cat <<'CALENDAR_HINT'

To add Google Calendar:
  Settings -> Configure KOrganizer... -> General -> Calendars -> Add...
  Choose Google Groupware -> Configure
  Sign in in the browser, then return to KOrganizer and choose Apply / OK.

For another provider, choose the matching calendar resource.
Wait until the calendar is ready and its events appear in KOrganizer.
CALENDAR_HINT

    if ! confirm "Are calendar events visible in KOrganizer?"; then
        printf '\nSetup paused. Finish the calendar setup in KOrganizer, then run the installer again.\n'
        return 1
    fi

    step_done 3 5 "Calendar ready in KOrganizer"
    return 0
}

show_dependency_plan() {
    local packages="$1"
    printf '\nSimple Plasma Agenda needs KDE PIM/Akonadi to receive calendar events.\n'
    printf 'Some required components are missing.\n\n'
    printf 'Detected system: %s\n' "$OS_NAME"
    printf 'Package manager: %s\n' "$PKG_MANAGER"
    printf 'Packages to ensure are installed:\n  %s\n' "$packages"

    case "$PKG_MANAGER" in
        pacman)
            printf '\nArch-based systems require a normal full repository upgrade;\n'
            printf 'the installer will use: pacman -Syu --needed ...\n'
            ;;
        apt)
            printf '\nThe installer will refresh APT package indexes before installing.\n'
            ;;
        zypper)
            if is_tumbleweed; then
                printf '\nopenSUSE Tumbleweed is a rolling release and must be kept on one\n'
                printf 'consistent repository snapshot. The installer will run a normal\n'
                printf 'distribution upgrade before installing KDE PIM:\n'
                printf '  zypper refresh && zypper dist-upgrade\n'
            else
                printf '\nThe installer will refresh zypper repositories before installing.\n'
            fi
            ;;
    esac

    printf '\nNo calendar account, password or credential will be configured by this script.\n'
}

system_update_command() {
    case "$PKG_MANAGER" in
        dnf)
            printf '%s\n' 'sudo dnf upgrade --refresh'
            ;;
        apt)
            printf '%s\n' 'sudo apt-get update && sudo apt-get full-upgrade'
            ;;
        pacman)
            printf '%s\n' 'sudo pacman -Syu'
            ;;
        zypper)
            if is_tumbleweed; then
                printf '%s\n' 'sudo zypper refresh && sudo zypper dist-upgrade'
            else
                printf '%s\n' 'sudo zypper refresh && sudo zypper update'
            fi
            ;;
    esac
}

run_system_update() {
    case "$PKG_MANAGER" in
        dnf)
            sudo dnf upgrade --refresh -y
            ;;
        apt)
            sudo apt-get update
            sudo apt-get full-upgrade -y
            ;;
        pacman)
            sudo pacman -Syu --noconfirm
            ;;
        zypper)
            sudo zypper --non-interactive refresh
            if is_tumbleweed; then
                sudo zypper --non-interactive dist-upgrade
            else
                sudo zypper --non-interactive update
            fi
            ;;
    esac
    hash -r
}

ensure_korganizer_runtime() {
    korganizer_runtime_check && return 0

    warn "KOrganizer is installed but cannot run with the current system libraries."
    if [[ -n "$KORGANIZER_CHECK_ERROR" ]]; then
        printf '\nKOrganizer output:\n%s\n' "$KORGANIZER_CHECK_ERROR" >&2
    fi

    local update_cmd
    update_cmd="$(system_update_command)"
    cat <<EOF

This can happen when an installed OS image and its current repositories are at
different package generations. A normal full system update is recommended:

  $update_cmd
EOF

    if ! confirm "Run the system update now?"; then
        printf '\nSetup paused. Update the system, then run the installer again.\n'
        return 2
    fi

    log "Updating the system package stack"
    run_system_update

    if ! korganizer_runtime_check; then
        warn "KOrganizer still cannot run after the system update."
        if [[ -n "$KORGANIZER_CHECK_ERROR" ]]; then
            printf '\nKOrganizer output:\n%s\n' "$KORGANIZER_CHECK_ERROR" >&2
        fi
        die "Cannot continue until KOrganizer starts correctly."
    fi

    log "KOrganizer runtime check passed."
}

install_dependencies() {
    detect_package_manager
    command -v sudo >/dev/null 2>&1 || die "sudo is required for automatic system-package installation."
    local packages
    packages="$(package_list)"

    show_dependency_plan "$packages"
    local install_prompt="Continue with system package installation using sudo?"
    if [[ "$PKG_MANAGER" == "zypper" ]] && is_tumbleweed; then
        install_prompt="Continue with the Tumbleweed distribution upgrade and package installation using sudo?"
    fi
    if ! confirm "$install_prompt"; then
        printf '\nNothing was installed. You can run this installer again later.\n'
        return 2
    fi

    log "Installing KDE PIM/Akonadi and native build dependencies"
    # Intentional word splitting: package_list returns trusted literal package names.
    # shellcheck disable=SC2086
    case "$PKG_MANAGER" in
        dnf)
            sudo dnf install -y $packages
            ;;
        apt)
            sudo apt-get update
            # shellcheck disable=SC2086
            sudo apt-get install -y $packages
            ;;
        pacman)
            # shellcheck disable=SC2086
            sudo pacman -Syu --needed --noconfirm $packages
            ;;
        zypper)
            if ! sudo zypper --non-interactive refresh; then
                warn "zypper repository refresh failed."
                return 1
            fi
            if is_tumbleweed; then
                log "Aligning openSUSE Tumbleweed to the current repository snapshot"
                if ! sudo zypper --non-interactive dist-upgrade; then
                    warn "The Tumbleweed distribution upgrade did not complete."
                    printf '\nNo widget files were installed. Resolve the zypper issue, then run the installer again.\n' >&2
                    return 1
                fi
                hash -r
            fi
            # shellcheck disable=SC2086
            if ! sudo zypper --non-interactive install $packages; then
                warn "KDE PIM/Akonadi package installation failed."
                printf '\nNo widget files were installed. Resolve the zypper issue, then run the installer again.\n' >&2
                return 1
            fi
            ;;
    esac
}

ensure_dependencies() {
    check_plasma
    detect_package_manager

    if ! command -v busctl >/dev/null 2>&1; then
        die "busctl is missing. It is required by Simple Agenda's refresh and KOrganizer integration."
    fi

    if pim_components_present && [[ -z "$(missing_packages)" ]]; then
        log "KDE PIM/Akonadi and native build dependencies are already available."
    else
        install_dependencies || return $?
        hash -r
        [[ -z "$(missing_packages)" ]] || die "Some required packages are still missing: $(missing_packages)"
    fi

    if ! pim_components_present; then
        warn "The package installation completed, but one or more required components are still missing."
        check_system
        die "Cannot continue automatically. See README.md for manual installation checks."
    fi

    ensure_korganizer_runtime || return $?
}

start_akonadi() {
    command -v akonadictl >/dev/null 2>&1 || return 0

    local status
    status="$(akonadictl status 2>&1 || true)"
    if printf '%s\n' "$status" | grep -q '^Akonadi Control: running$' && \
       printf '%s\n' "$status" | grep -q '^Akonadi Server: running$'; then
        log "Akonadi is already running."
        return 0
    fi

    log "Starting Akonadi for the current user"
    akonadictl start >/dev/null 2>&1 || warn "Akonadi did not start immediately; you can start it later with: akonadictl start"
}

calendar_selector_unavailable() {
    cat <<'FALLBACK'

The automatic Akonadi calendar selector could not be started on this system.
No calendar selection was changed.

Check the reported prerequisites, then retry calendar selection with:
  ./scripts/install.sh --calendars
FALLBACK
}

run_calendar_selector() {
    command -v plasmawindowed >/dev/null 2>&1 || return 10
    command -v kreadconfig6 >/dev/null 2>&1 || return 10
    command -v kwriteconfig6 >/dev/null 2>&1 || return 10

    local qml_module
    qml_module="$(detect_pim_calendars_qml_module)" || return 10

    local probe_id="com.simple.plasma.agenda.calendarprobe"
    local probe_dir="$HOME/.local/share/plasma/plasmoids/$probe_id"
    local tmp selection_file helper_file log_file initial_csv initial_js
    tmp="$(mktemp -d)"
    selection_file="$tmp/selection"
    helper_file="$tmp/save-selection.sh"
    log_file="$tmp/plasmawindowed.log"
    initial_csv="$(pimevents_calendar_selection)"
    initial_js=""

    if [[ -n "$initial_csv" ]]; then
        if [[ "$initial_csv" =~ ^[0-9]+(,[0-9]+)*$ ]]; then
            initial_js="$initial_csv"
        else
            warn "Ignoring an unexpected existing PIM Events calendar value: $initial_csv"
        fi
    fi

    rm -rf "$probe_dir"
    mkdir -p "$probe_dir/contents/ui"

    cat > "$probe_dir/metadata.json" <<'EOF'
{
    "KPlugin": {
        "Id": "com.simple.plasma.agenda.calendarprobe",
        "Name": "Simple Agenda Calendar Selector",
        "Version": "1.0"
    },
    "KPackageStructure": "Plasma/Applet",
    "X-Plasma-API-Minimum-Version": "6.0"
}
EOF

    cat > "$helper_file" <<EOF
#!/usr/bin/env bash
set -euo pipefail
value="\${1:-}"
if [[ "\$value" == "CANCEL" ]]; then
    printf '%s\n' CANCEL > '$selection_file'
    exit 0
fi
[[ "\$value" =~ ^[0-9]+(,[0-9]+)*\$ ]] || exit 2
printf '%s\n' "\$value" > '$selection_file'
EOF
    chmod +x "$helper_file"

    cat > "$probe_dir/contents/ui/main.qml" <<EOF
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import $qml_module
import org.kde.kitemmodels
import org.kde.plasma.plasma5support as Plasma5Support

PlasmoidItem {
    id: root
    width: 640
    height: 520

    property bool italian: Qt.locale().name.toLowerCase().startsWith("it")
    property var selected: ({})
    property var initialIds: [$initial_js]
    property string helperPath: "$helper_file"
    property string statusText: ""

    function isSelected(id) {
        return selected[id.toString()] === true;
    }

    function setSelected(id, checked) {
        var copy = {};
        for (var key in selected) {
            copy[key] = selected[key];
        }
        if (checked) {
            copy[id.toString()] = true;
        } else {
            delete copy[id.toString()];
        }
        selected = copy;
    }

    function selectedCount() {
        var count = 0;
        for (var key in selected) {
            if (selected[key] === true) count++;
        }
        return count;
    }

    function selectedCsv() {
        var ids = [];
        for (var key in selected) {
            if (selected[key] === true) ids.push(Number(key));
        }
        ids.sort(function(a, b) { return a - b; });
        return ids.join(",");
    }

    function submit(value) {
        statusText = italian ? "Salvataggio selezione…" : "Saving selection…";
        commandRunner.connectSource(helperPath + " " + value);
    }

    Component.onCompleted: {
        var copy = {};
        for (var i = 0; i < initialIds.length; ++i) {
            copy[initialIds[i].toString()] = true;
        }
        selected = copy;
    }

    PimCalendarsModel {
        id: calendarModel
    }

    KDescendantsProxyModel {
        id: flatModel
        model: calendarModel
    }

    Plasma5Support.DataSource {
        id: commandRunner
        engine: "executable"
        connectedSources: []
        onNewData: function(source, data) {
            disconnectSource(source);
            if (data["exit code"] !== 0) {
                root.statusText = root.italian ? "Impossibile salvare la selezione." : "Could not save the selection.";
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 10

        QQC2.Label {
            Layout.fillWidth: true
            text: root.italian
                ? "Calendari da mostrare in Simple Plasma Agenda"
                : "Calendars to show in Simple Plasma Agenda"
            font.bold: true
            font.pointSize: 13
            wrapMode: Text.WordWrap
        }

        QQC2.Label {
            Layout.fillWidth: true
            text: root.italian
                ? "Seleziona solo le sorgenti che vuoi vedere nell’agenda."
                : "Select only the sources you want in the agenda."
            wrapMode: Text.WordWrap
        }

        ListView {
            id: calendarList
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            model: flatModel
            spacing: 2

            delegate: QQC2.CheckBox {
                required property int collectionId
                required property string name
                required property bool isEnabled

                width: ListView.view.width
                visible: isEnabled
                height: visible ? implicitHeight + 6 : 0
                enabled: isEnabled
                text: name + "   (ID " + collectionId + ")"
                checked: root.isSelected(collectionId)
                onToggled: root.setSelected(collectionId, checked)
            }
        }

        QQC2.Label {
            Layout.fillWidth: true
            visible: root.statusText.length > 0
            text: root.statusText
        }

        RowLayout {
            Layout.fillWidth: true
            Item { Layout.fillWidth: true }

            QQC2.Button {
                text: root.italian ? "Annulla" : "Cancel"
                onClicked: root.submit("CANCEL")
            }

            QQC2.Button {
                text: root.italian ? "Conferma" : "Confirm"
                enabled: root.selectedCount() > 0
                highlighted: true
                onClicked: root.submit(root.selectedCsv())
            }
        }
    }
}
EOF

    log "Opening the Akonadi calendar selector"
    plasmawindowed "$probe_id" >"$log_file" 2>&1 &
    local probe_pid=$!

    while kill -0 "$probe_pid" 2>/dev/null; do
        [[ -s "$selection_file" ]] && break
        sleep 0.2
    done

    local selection=""
    if [[ -s "$selection_file" ]]; then
        selection="$(head -n 1 "$selection_file")"
        kill "$probe_pid" >/dev/null 2>&1 || true
        wait "$probe_pid" 2>/dev/null || true
    else
        wait "$probe_pid" 2>/dev/null || true
    fi

    if [[ -z "$selection" ]]; then
        warn "The calendar selector closed without returning a selection."
        if [[ -s "$log_file" ]]; then
            printf '\nSelector log (last lines):\n' >&2
            tail -n 12 "$log_file" >&2 || true
        fi
        rm -rf "$probe_dir" "$tmp"
        return 10
    fi

    rm -rf "$probe_dir" "$tmp"

    if [[ "$selection" == "CANCEL" ]]; then
        return 2
    fi
    [[ "$selection" =~ ^[0-9]+(,[0-9]+)*$ ]] || die "The calendar selector returned an invalid value."

    kwriteconfig6 --file plasmashellrc --group PIMEventsPlugin --key calendars "$selection"

    local saved
    saved="$(pimevents_calendar_selection)"
    [[ "$saved" == "$selection" ]] || die "Could not verify the PIM Events calendar configuration."

    if [[ "$saved" != "$initial_csv" ]]; then
        PIMEVENTS_SELECTION_CHANGED=1
    else
        PIMEVENTS_SELECTION_CHANGED=0
    fi

    log "PIM Events calendar selection saved: $selection"
    return 0
}

configure_pimevents_calendars() {
    local rc=0
    PIMEVENTS_SELECTION_CHANGED=0
    run_calendar_selector || rc=$?
    if [[ $rc -eq 0 ]]; then
        return 0
    fi

    if [[ $rc -eq 2 ]]; then
        printf '\nCalendar selection cancelled.\n'
        return 2
    fi

    warn "The automatic Akonadi calendar selector is unavailable."
    calendar_selector_unavailable
    return 2
}

reload_plasma_shell() {
    command -v plasmashell >/dev/null 2>&1 || return 1

    local old_pid new_pid i
    old_pid="$(pgrep -n -x plasmashell 2>/dev/null || true)"

    if command -v systemctl >/dev/null 2>&1 && \
       systemctl --user show plasma-plasmashell.service -p LoadState --value 2>/dev/null | grep -qx loaded && \
       systemctl --user is-active --quiet plasma-plasmashell.service; then
        systemctl --user restart plasma-plasmashell.service || return 1
    else
        nohup plasmashell --replace >/tmp/simple-plasma-agenda-plasmashell.log 2>&1 </dev/null &
    fi

    for i in {1..40}; do
        new_pid="$(pgrep -n -x plasmashell 2>/dev/null || true)"
        if [[ -n "$new_pid" && "$new_pid" != "$old_pid" ]]; then
            if command -v systemctl >/dev/null 2>&1 && \
               systemctl --user show plasma-plasmashell.service -p LoadState --value 2>/dev/null | grep -qx loaded; then
                systemctl --user is-active --quiet plasma-plasmashell.service || { sleep 0.25; continue; }
            fi
            return 0
        fi
        sleep 0.25
    done

    return 1
}

apply_pimevents_selection_runtime() {
    [[ $PIMEVENTS_SELECTION_CHANGED -eq 1 ]] || return 0
    log "Selection saved. Simple Plasma Agenda reads it on its next local update."
    printf 'The Plasma clock may require a reload to see the new selection.\n'
}

find_package_dir() {
    local base="$1"

    if [[ -f "$base/metadata.json" && -d "$base/contents" ]]; then
        printf '%s\n' "$base"
        return 0
    fi

    if [[ -f "$base/$APP_ID/metadata.json" && -d "$base/$APP_ID/contents" ]]; then
        printf '%s\n' "$base/$APP_ID"
        return 0
    fi

    return 1
}

stage_package() {
    local source_dir="$1" stage_root="$2" staged
    staged="$stage_root/$APP_ID"
    mkdir -p "$staged"
    cp -a "$source_dir/metadata.json" "$staged/"
    cp -a "$source_dir/contents" "$staged/"
    [[ -f "$source_dir/LICENSE" ]] && cp -a "$source_dir/LICENSE" "$staged/"
    [[ -f "$source_dir/NOTICE.md" ]] && cp -a "$source_dir/NOTICE.md" "$staged/"
    printf '%s\n' "$staged"
}

install_widget() (
    set -e
    check_plasma
    require_source

    local tmp package_path reader result target backup
    tmp="$(mktemp -d)"
    trap 'rm -rf -- "$tmp"' EXIT

    log "Building the native Akonadi reader for this computer"
    cmake -S "$REPO_ROOT/native" -B "$tmp/build" -DCMAKE_BUILD_TYPE=Release || die "CMake configuration failed. No widget files changed."
    cmake --build "$tmp/build" --parallel 2 || die "Native compilation failed. No widget files changed."
    reader="$tmp/build/simple-agenda-reader"
    timeout -k 3s 45s "$reader" --self-test || die "Native self-test failed. No widget files changed."
    result="$(timeout -k 3s 45s "$reader" --check --days 7)" || die "Akonadi check failed. Verify the calendar selection and retry. No widget files changed."
    printf '%s\n' "$result"
    [[ "$result" =~ ^AKONADI\ OK\ \| ]] || die "Unexpected Akonadi response."
    if [[ "$result" =~ Appuntamenti\ nel\ periodo:\ 0$ ]]; then
        confirm "No events in the next 7 days. Is this expected? Continue installing?" || die "Installation stopped before changing any widget files."
    fi

    package_path="$(stage_package "$REPO_ROOT" "$tmp/stage")"
    install -D -m 755 -- "$reader" "$package_path/contents/bin/simple-agenda-reader"
    target="${XDG_DATA_HOME:-$HOME/.local/share}/plasma/plasmoids/$APP_ID"
    if [[ -d "$target" ]]; then
        backup="${XDG_DATA_HOME:-$HOME/.local/share}/simple-agenda/backups/$APP_ID-$(date +%Y%m%d-%H%M%S)-$$"
        mkdir -p "$(dirname "$backup")"
        cp -a -- "$target" "$backup"
        printf 'Previous widget backup: %s\n' "$backup"
        kpackagetool6 -t Plasma/Applet -u "$package_path" || die "Widget update failed. Backup: $backup"
    elif plasmoid_installed; then
        kpackagetool6 -t Plasma/Applet -u "$package_path" || die "Widget update failed."
    else
        kpackagetool6 -t Plasma/Applet -i "$package_path" || die "Widget installation failed."
    fi
    reader="$target/contents/bin/simple-agenda-reader"
    [[ -x "$reader" ]] || die "Installed reader missing or not executable: $reader"
    timeout -k 3s 45s "$reader" --self-test || die "Installed reader self-test failed."
    log "Native reader and widget installed."
    if confirm_default_yes "Reload Plasma once now to load the new version?"; then
        reload_plasma_shell || warn "Plasma reload failed. Log out and back in once."
    else
        printf 'Log out and back in once to load the new version.\n'
    fi
)

print_next_steps() {
    cat <<'NEXT'

+--------------------------------------------------------------+
|  ✓ Simple Plasma Agenda is installed!                       |
+--------------------------------------------------------------+

Now add it to your desktop:

  Desktop
    -> Enter Edit Mode
    -> Add or Manage Widgets
    -> Simple Plasma Agenda
    -> Exit Edit Mode

Your agenda is ready.

To change which Akonadi calendars Simple Plasma Agenda receives later, run:
  ./scripts/install.sh --calendars
from the source directory.

NEXT
}

full_install() {
    require_source
    printf '\n%sSimple Plasma Agenda — assisted setup%s\n' "$COLOR_BOLD" "$COLOR_RESET"

    step 1 5 "Check Plasma and the system"
    check_plasma
    detect_package_manager
    command -v busctl >/dev/null 2>&1 || die "busctl is missing. It is required by Simple Agenda's refresh and KOrganizer integration."
    printf 'Detected: %s (%s)\n' "$OS_NAME" "$PKG_MANAGER"
    step_done 1 5 "Plasma/system check complete"

    step 2 5 "Prepare KDE PIM/Akonadi and native build dependencies"
    if ! ensure_dependencies; then
        return 1
    fi
    start_akonadi
    step_done 2 5 "KDE PIM/Akonadi ready"

    if ! calendar_setup_wizard; then
        return 0
    fi

    step 4 5 "Choose calendars for Simple Plasma Agenda"
    if ! configure_pimevents_calendars; then
        printf '\nWidget installation skipped because no calendar selection was confirmed.\n'
        return 1
    fi
    apply_pimevents_selection_runtime
    step_done 4 5 "Calendar selection saved"

    step 5 5 "Install Simple Plasma Agenda"
    install_widget
    step_done 5 5 "Simple Plasma Agenda installed"

    print_next_steps
}

main() {
    case "${1:-}" in
        --help|-h|help)
            usage
            return 0
            ;;
    esac

    [[ ${EUID:-$(id -u)} -ne 0 ]] || die "Do not run this installer as root. Run it as your normal Plasma user; sudo will be requested only when needed."

    case "${1:-}" in
        "")
            full_install
            ;;
        --check)
            check_system
            ;;
        --deps)
            check_system
            if ensure_dependencies; then
                start_akonadi
                check_system
            fi
            ;;
        --widget)
            require_source
            ensure_dependencies || return $?
            start_akonadi
            [[ -n "$(pimevents_calendar_selection)" ]] || die "Choose calendars first: ./scripts/install.sh --calendars"
            install_widget
            ;;
        --calendars)
            check_plasma
            pim_ready || die "KDE PIM/Akonadi and pimevents must be installed before calendar selection."
            start_akonadi
            if configure_pimevents_calendars; then
                apply_pimevents_selection_runtime
            fi
            ;;
        *)
            usage
            die "Unknown option: $1"
            ;;
    esac
}

main "$@"
