#!/usr/bin/env bash
# ================================================================
#  run_openlane.sh — Run OpenLane (Synthesis or full RTL-to-GDS)
#
#  Usage:
#    ./run_openlane.sh [design_dir_or_config.json] [extra_flags]
#
#  Examples:
#    # 1. Full RTL to GDS II:
#    ./run_openlane.sh examples/and_gate
#
#    # 2. Run synthesis only:
#    ./run_openlane.sh examples/and_gate --synth
#    ./run_openlane.sh examples/and_gate -to synthesis
# ================================================================

source "$HOME/.vlsi_env" >/dev/null 2>&1

TARGET="${1:-examples/and_gate}"
shift || true

# Allow passing either design_dir or design_dir/config.json
if [ -f "$TARGET" ]; then
  DESIGN_DIR=$(dirname "$TARGET")
else
  DESIGN_DIR="$TARGET"
fi

if [ ! -d "$DESIGN_DIR" ] || [ ! -f "$DESIGN_DIR/config.json" ]; then
  echo "Error: Design directory '$DESIGN_DIR' (with config.json) not found."
  echo "Usage: $0 [path/to/design_dir] [flow.tcl options...]"
  exit 1
fi

EXTRA_ARGS=()
for arg in "$@"; do
  if [ "$arg" = "--synth" ]; then
    EXTRA_ARGS+=("-to" "synthesis")
  else
    EXTRA_ARGS+=("$arg")
  fi
done

echo "========================================================"
echo "  OpenLane Runner"
echo "  Design : $DESIGN_DIR"
echo "  PDK    : $PDK_PATH"
echo "  Engine : Docker container (The-OpenROAD-Project/OpenLane)"
echo "========================================================"

openlane -design "$DESIGN_DIR" "${EXTRA_ARGS[@]}"

echo ""
echo "========================================================"
echo "  Run completed! Check the 'runs/' folder inside $DESIGN_DIR"
echo "========================================================"
