#!/usr/bin/env bash
set -euo pipefail

# ============================================================
# Customize these two lines for any project
# ============================================================
APP_TITLE="vd2027 Setup Menu"
REQUIRE_ROOT=1   # Set to 0 if your scripts do not need sudo

if [[ "$REQUIRE_ROOT" == "1" && $EUID -ne 0 ]]; then
    echo "Run with sudo: sudo ${BASH_SOURCE[0]}"
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SELF_PATH="$(readlink -f "${BASH_SOURCE[0]}")"
BACKTITLE="$APP_TITLE"

if ! command -v whiptail >/dev/null 2>&1; then
    if [[ $EUID -eq 0 ]]; then
        apt-get update
        apt-get install -y whiptail
    else
        echo "whiptail is required. Install it with: sudo apt-get install -y whiptail"
        exit 1
    fi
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

dir_has_scripts() {
    local dir="$1"
    find "$dir" -type f -name '*.sh' ! -samefile "$SELF_PATH" ! -name 'vitadock.sh' ! -name '*.bak.sh' -print -quit | grep -q .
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
    "$target" || echo "Exited with status $?"
    echo ""
    read -r -p "Press Enter to return to menu..." _
}

browse_dir() {
    local current_dir="$1"
    local is_root="$2"
    local title
    if [[ "$is_root" == "1" ]]; then
        title="$APP_TITLE"
    else
        title="$(basename "$current_dir")"
    fi

    while true; do
        local TYPES=()
        local TARGETS=()
        local LABELS=()
        local setup_path=""
        local uninstall_path=""
        local entry base

        shopt -s nullglob
        for entry in "$current_dir"/*; do
            base="$(basename "$entry")"
            [[ "$base" == .* ]] && continue

            if [[ -d "$entry" ]]; then
                if dir_has_scripts "$entry"; then
                    TYPES+=("dir")
                    TARGETS+=("$entry")
                    LABELS+=("${base}/")
                fi
            elif [[ -f "$entry" && "$entry" == *.sh ]]; then
                [[ "$(readlink -f "$entry")" == "$SELF_PATH" ]] && continue
                [[ "$base" == "vitadock.sh" || "$base" == *.bak.sh ]] && continue
                if [[ "$is_root" == "1" && "$base" == "install.sh" ]]; then
                    setup_path="$entry"
                    continue
                fi
                if [[ "$is_root" == "1" && "$base" == "uninstall.sh" ]]; then
                    uninstall_path="$entry"
                    continue
                fi
                TYPES+=("file")
                TARGETS+=("$entry")
                LABELS+=("$(get_label "$entry")")
            fi
        done
        shopt -u nullglob

        if [[ -n "$setup_path" ]]; then
            TYPES=("file" "${TYPES[@]}")
            TARGETS=("$setup_path" "${TARGETS[@]}")
            LABELS=("$(get_label "$setup_path")" "${LABELS[@]}")
        fi

        if [[ -n "$uninstall_path" ]]; then
            TYPES+=("file")
            TARGETS+=("$uninstall_path")
            LABELS+=("Uninstall Vitadock")
        fi

        local MENU_ARGS=()
        local i
        for i in "${!TARGETS[@]}"; do
            MENU_ARGS+=("$((i + 1))" "${LABELS[$i]}")
        done

        if [[ "$is_root" == "1" ]]; then
            MENU_ARGS+=("Q" "Exit")
        else
            MENU_ARGS+=("B" "Back")
        fi

        local CHOICE
        CHOICE=$(whiptail --backtitle "$BACKTITLE" --title "$title" \
            --menu "Folder: ${current_dir}" 18 68 8 \
            "${MENU_ARGS[@]}" \
            3>&1 1>&2 2>&3) || return 0

        if [[ "$CHOICE" == "Q" || "$CHOICE" == "B" ]]; then
            return 0
        fi

        local idx=$((CHOICE - 1))
        if [[ "${TYPES[$idx]}" == "dir" ]]; then
            browse_dir "${TARGETS[$idx]}" "0"
        else
            run_script "${TARGETS[$idx]}"
        fi
    done
}

browse_dir "$SCRIPT_DIR" "1"
