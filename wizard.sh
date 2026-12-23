#!/usr/bin/env bash
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    echo "Run with sudo: sudo ./wizard.sh"
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SELF_NAME="$(basename "${BASH_SOURCE[0]}")"
BACKTITLE="vd2027 Setup Menu"

if ! command -v whiptail >/dev/null 2>&1; then
    apt-get update
    apt-get install -y whiptail
fi

get_label() {
    local file="$1"
    local desc
    desc=$(sed -n 's/^#[[:space:]]*DESC:[[:space:]]*//p' "$file" | head -n 1 || true)
    if [[ -n "$desc" ]]; then
        echo "$desc"
    else
        basename "$file"
    fi
}

load_scripts() {
    SCRIPTS=()
    LABELS=()
    shopt -s nullglob
    local path base
    for path in "${SCRIPT_DIR}"/*.sh; do
        base="$(basename "$path")"
        [[ "$base" == "$SELF_NAME" ]] && continue
        SCRIPTS+=("$path")
        LABELS+=("$(get_label "$path")")
    done
    shopt -u nullglob
}

run_script() {
    local target="$1"
    if [[ ! -f "$target" ]]; then
        whiptail --backtitle "$BACKTITLE" --title "Missing Script" \
            --msgbox "Could not find:\n${target}" 8 60
        return 0
    fi
    chmod +x "$target"
    clear
    "$target"
    echo ""
    read -r -p "Press Enter to return to menu..." _
}

while true; do
    load_scripts

    MENU_ARGS=()
    for i in "${!SCRIPTS[@]}"; do
        MENU_ARGS+=("$((i + 1))" "${LABELS[$i]}")
    done
    MENU_ARGS+=("Q" "Exit")

    CHOICE=$(whiptail --backtitle "$BACKTITLE" --title "vd2027" \
        --menu "Folder: ${SCRIPT_DIR}" 18 66 8 \
        "${MENU_ARGS[@]}" \
        3>&1 1>&2 2>&3) || exit 0

    [[ "$CHOICE" == "Q" ]] && exit 0

    IDX=$((CHOICE - 1))
    run_script "${SCRIPTS[$IDX]}"
done
