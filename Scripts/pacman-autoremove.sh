#!/usr/bin/env bash
set -euo pipefail

output_file=$(mktemp)
trap 'rm -f "$output_file"' EXIT

run_with_animation() {
    local label=$1
    shift
    local -a frames=( '⠋' '⠙' '⠹' '⠸' '⠼' '⠴' '⠦' '⠧' '⠇' '⠏' )
    local frame=0 start_time elapsed status pid

    : > "$output_file"
    "$@" >"$output_file" 2>&1 &
    pid=$!
    start_time=$(date +%s)

    if [[ -t 1 ]]; then
        while kill -0 "$pid" 2>/dev/null; do
            elapsed=$(( $(date +%s) - start_time ))
            printf '\r\033[36m%s\033[0m %s · %02d:%02d elapsed' \
                "${frames[frame]}" "$label" "$((elapsed / 60))" "$((elapsed % 60))"
            frame=$(( (frame + 1) % ${#frames[@]} ))
            sleep 0.1
        done
    fi

    if wait "$pid"; then
        if [[ "$label" == 'Searching for orphan packages' && ! -s "$output_file" ]]; then
            if [[ -t 1 ]]; then
                elapsed=$(( $(date +%s) - start_time ))
                printf '\r\033[32m✓\033[0m %s completed in %02d:%02d\n' \
                    "$label" "$((elapsed / 60))" "$((elapsed % 60))"
            fi
            return 0
        fi
        elapsed=$(( $(date +%s) - start_time ))
        if [[ -t 1 ]]; then
            printf '\r\033[32m✓\033[0m %s completed in %02d:%02d\n' \
                "$label" "$((elapsed / 60))" "$((elapsed % 60))"
        fi
        printf '%s\n' "$(<"$output_file")"
    else
        status=$?
        if [[ "$label" == 'Searching for orphan packages' && "$status" -eq 1 && ! -s "$output_file" ]]; then
            if [[ -t 1 ]]; then
                elapsed=$(( $(date +%s) - start_time ))
                printf '\r\033[32m✓\033[0m %s completed in %02d:%02d\n' \
                    "$label" "$((elapsed / 60))" "$((elapsed % 60))"
            fi
            return 0
        fi
        if [[ -t 1 ]]; then
            printf '\r\033[31m✗\033[0m %s failed (exit %d)\n' "$label" "$status"
        fi
        cat "$output_file"
        return "$status"
    fi

    if [[ ! -t 1 ]]; then
        printf '%s complete.\n' "$label"
    fi
}

run_with_animation 'Searching for orphan packages' pacman -Qdtq
mapfile -t orphan_packages < "$output_file"

if ((${#orphan_packages[@]} == 0)); then
    printf '\033[32m✓\033[0m No orphan packages found.\n'
    exit 0
fi

printf 'Removing orphan packages:\n'
printf '  %s\n' "${orphan_packages[@]}"
sudo -v
sudo pacman -Rns -- "${orphan_packages[@]}"
