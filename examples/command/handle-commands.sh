#!/usr/bin/env bash
set -euo pipefail

FIFO="${WHISPER_FIFO:-/tmp/whisper.fifo}"

if [[ -e "$FIFO" && ! -p "$FIFO" ]]; then
    echo "error: $FIFO exists and is not a FIFO" >&2
    exit 1
fi
[[ -p "$FIFO" ]] || mkfifo -m 600 "$FIFO"
chmod 600 "$FIFO"

handle_command() {
    local raw="$1"
    # Lowercase and trim leading/trailing whitespace & punctuation for easier matching
    local norm
    norm="$(printf '%s' "$raw" | tr '[:upper:]' '[:lower:]' | sed -E 's/^[[:space:][:punct:]]+//; s/[[:space:][:punct:]]+$//')"

    [[ -z "$norm" ]] && return 0

    echo "[handler] received: '$raw' (normalized: '$norm')"

    case "$norm" in
        # Example 1: run a local program (backgrounded so slow commands don't stall the FIFO)
        "open terminal")
            x-terminal-emulator >/dev/null 2>&1 &
            ;;

        # Example 2: make an HTTP request with a timeout (backgrounded)
        "turn on the lights")
            curl -fsS --max-time 5 -X POST http://localhost:8080/api/lights/on >/dev/null 2>&1 &
            ;;

        "turn off the lights")
            curl -fsS --max-time 5 -X POST http://localhost:8080/api/lights/off >/dev/null 2>&1 &
            ;;

        # Fallback: log or forward to an HTTP endpoint
        *)
            echo "[handler] no action bound for: '$norm'"
            # Example: safely send raw text as JSON
            # if command -v jq >/dev/null 2>&1; then
            #     jq -n --arg text "$raw" '{command: $text}' \
            #       | curl -fsS --max-time 5 -X POST -H "Content-Type: application/json" -d @- \
            #         http://localhost:8080/api/command >/dev/null 2>&1 &
            # fi
            ;;
    esac
}

echo "[handler] listening on $FIFO ..."
while IFS= read -r cmd; do
    handle_command "$cmd"
done < "$FIFO"
echo "[handler] EOF received, exiting."
