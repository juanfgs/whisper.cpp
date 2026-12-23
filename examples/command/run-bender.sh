#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd -- "$SCRIPT_DIR/../.." && pwd)"

FIFO="${WHISPER_FIFO:-/tmp/whisper.fifo}"
MODEL="${WHISPER_MODEL:-$ROOT_DIR/models/ggml-base.en.bin}"
BIN="${WHISPER_CMD_BIN:-$ROOT_DIR/build/bin/whisper-command}"

if [[ ! -x "$BIN" ]]; then
    echo "error: whisper-command binary not found at $BIN" >&2
    exit 1
fi

if [[ ! -f "$MODEL" ]]; then
    echo "error: model not found at $MODEL" >&2
    exit 1
fi

if [[ -e "$FIFO" && ! -p "$FIFO" ]]; then
    echo "error: $FIFO exists and is not a FIFO" >&2
    exit 1
fi
[[ -p "$FIFO" ]] || mkfifo -m 600 "$FIFO"
chmod 600 "$FIFO"

# Hold the FIFO open on an unused read-write FD (without reading from it) so:
# - whisper-command does not block on open() if the consumer starts later
# - whisper-command does not get SIGPIPE if the consumer restarts
# - no bytes are stolen from the real consumer (e.g. agent -daemon)
exec 8<>"$FIFO"
trap 'exec 8>&-' EXIT

"$BIN" -m "$MODEL" -ctx "Ok, Bender." -f "$FIFO" "$@" 8>&-
