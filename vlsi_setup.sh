#!/bin/bash
# ================================================================
#  VLSI Full Setup Script — WSL Ubuntu 24
#  Tools : Icarus Verilog, GTKWave, Yosys, KLayout, Ngspice,
#          Magic VLSI, Netgen, Xschem, OpenLane, Logisim
#  PDK   : SkyWater SKY130A via volare
#
#  Run   : chmod +x vlsi_setup.sh && ./vlsi_setup.sh
#  After : source ~/.bashrc
#
#  ✅ SAFE TO RE-RUN — skips anything already installed
#  ✅ IDEMPOTENT     — no errors if run multiple times
#  ✅ SCHOOL-READY   — works on any fresh or partial install
# ================================================================

# ── NO set -e  (we handle errors per-phase, never abort whole script) ──
LOGFILE="$HOME/vlsi_install.log"
exec > >(tee -a "$LOGFILE") 2>&1

# ── Colour helpers ────────────────────────────────────────────
GREEN="\033[0;32m"; YELLOW="\033[1;33m"; RED="\033[0;31m"; NC="\033[0m"
ok()   { echo -e "${GREEN}  ✓ $*${NC}"; }
skip() { echo -e "${YELLOW}  ⟳ $* — already installed, skipping${NC}"; }
warn() { echo -e "${RED}  ✗ $*${NC}"; }
phase(){ echo ""; echo "── $* ──────────────────────────────────────────"; }

# ── Helpers ───────────────────────────────────────────────────
has_cmd() { command -v "$1" &>/dev/null; }

# Clone a git repo OR pull if the directory already exists
# Usage: git_clone_or_pull <url> <dir>
git_clone_or_pull() {
  local url="$1" dir="$2"
  if [ -d "$dir/.git" ]; then
    echo "    Existing clone found → git pull"
    git -C "$dir" pull --ff-only 2>&1 || echo "    (pull skipped — no fast-forward)"
  elif [ -d "$dir" ]; then
    warn "$dir exists but is not a git repo — removing and re-cloning"
    rm -rf "$dir"
    git clone --depth=1 "$url" "$dir"
  else
    git clone --depth=1 "$url" "$dir"
  fi
}

# ── Global paths ──────────────────────────────────────────────
PDK_ROOT="$HOME/pdk"
TOOLS_SRC="$HOME/vlsi-src"
mkdir -p "$PDK_ROOT" "$TOOLS_SRC" "$HOME/bin"

echo "========================================================"
echo "  VLSI Tools + SKY130 PDK — WSL Ubuntu 24 Setup"
echo "  Log → $LOGFILE"
echo "========================================================"

# ================================================================
# PHASE 1 — System dependencies  (apt is always idempotent)
# ================================================================
phase "PHASE 1 : System dependencies"

# Prevent interactive prompts (e.g. needrestart pink screens) from blocking the script
export DEBIAN_FRONTEND=noninteractive
export NEEDRESTART_MODE=a

sudo DEBIAN_FRONTEND=noninteractive apt-get update -qq
sudo DEBIAN_FRONTEND=noninteractive apt-get upgrade -y -qq \
  -o Dpkg::Options::="--force-confdef" \
  -o Dpkg::Options::="--force-confold"

sudo DEBIAN_FRONTEND=noninteractive apt-get install -y \
  build-essential git curl wget dos2unix \
  python3 python3-pip python3-venv python3-dev python3-full python3-matplotlib \
  pipx \
  docker.io \
  m4 \
  tcl tcl-dev tk tk-dev \
  libx11-dev libxext-dev libxft-dev libxrender-dev libxpm-dev \
  libxaw7-dev libxmu-dev libxi-dev \
  libxcb1-dev libxcb-render0-dev \
  libgl1-mesa-dev libglu1-mesa-dev freeglut3-dev mesa-common-dev mesa-utils libgl1-mesa-dri \
  libcairo2-dev libgsl-dev \
  libreadline-dev libncurses-dev libncurses5-dev libncursesw5-dev \
  flex bison libfl2 libfl-dev \
  libffi-dev libssl-dev libsuitesparse-dev \
  autoconf automake libtool \
  gawk cmake \
  libboost-all-dev libeigen3-dev \
  libgtk-3-dev \
  default-jre \
  xdg-utils \
  graphviz xdot \
  fonts-urw-base35 \
  csh tcsh \
  gedit \
  xterm \
  verilator

# Fix Docker permission issue & ensure service is running
sudo groupadd -f docker 2>/dev/null || true
sudo usermod -aG docker "$USER" 2>/dev/null || true
sudo service docker start 2>/dev/null || true

# Install / update matplotlib via pip
pip3 install --break-system-packages matplotlib 2>/dev/null || true

pipx ensurepath
export PATH="$HOME/.local/bin:$HOME/bin:$PATH"
ok "Phase 1 complete"

# ================================================================
# PHASE 2 — APT-installable tools
# ================================================================
phase "PHASE 2 : APT tools (iverilog, gtkwave, yosys, klayout)"

if has_cmd iverilog; then
  skip "Icarus Verilog $(iverilog -V 2>&1 | head -1)"
else
  sudo apt install -y iverilog
  ok "Icarus Verilog : $(iverilog -V 2>&1 | head -1)"
fi

if has_cmd gtkwave; then
  skip "GTKWave"
else
  sudo apt install -y gtkwave
  ok "GTKWave : installed"
fi

if has_cmd yosys; then
  skip "Yosys $(yosys --version 2>&1 | head -1)"
else
  sudo apt install -y yosys
  ok "Yosys : $(yosys --version 2>&1 | head -1)"
fi

if has_cmd klayout; then
  skip "KLayout $(klayout -v 2>&1 | head -1)"
else
  if sudo apt install -y klayout 2>/dev/null; then
    ok "KLayout : $(klayout -v 2>&1 | head -1)"
  else
    echo "  klayout not in apt — downloading latest .deb..."
    KLAYOUT_DEB=$(curl -fsSL https://api.github.com/repos/KLayout/klayout/releases/latest \
      | grep "browser_download_url.*amd64.deb" | head -1 | cut -d'"' -f4)
    wget -q -O /tmp/klayout.deb "$KLAYOUT_DEB"
    sudo dpkg -i /tmp/klayout.deb || sudo apt-get install -f -y
    ok "KLayout : installed via .deb"
  fi
fi

ok "Phase 2 complete"

# ================================================================
# PHASE 3a — Ngspice from source
# ================================================================
phase "PHASE 3a : Ngspice (source build)"

if has_cmd ngspice; then
  skip "Ngspice : $(ngspice -v 2>&1 | head -1)"
else
  cd "$TOOLS_SRC"
  git_clone_or_pull https://github.com/ngspice/ngspice.git ngspice
  cd ngspice

  # autogen.sh needed for git clones (not for tarballs)
  if [ ! -f configure ]; then
    echo "  Running autogen.sh ..."
    ./autogen.sh 2>/dev/null || autoreconf -fi
  fi

  mkdir -p build_release && cd build_release
  ../configure \
    --with-x --with-readline=yes \
    --enable-xspice --enable-cider \
    --disable-debug \
    CFLAGS="-m64 -O2" LDFLAGS="-m64"
  make -j"$(nproc)"
  sudo make install
  sudo ldconfig
  ok "Ngspice : $(ngspice -v 2>&1 | head -1)"
fi

# ================================================================
# PHASE 3b — Magic VLSI from source
# ================================================================
phase "PHASE 3b : Magic VLSI (source build)"

if has_cmd magic; then
  skip "Magic : $(magic --version 2>&1 | head -1)"
else
  cd "$TOOLS_SRC"
  git_clone_or_pull https://github.com/RTimothyEdwards/magic.git magic
  cd magic
  ./configure
  make -j"$(nproc)"
  sudo make install
  ok "Magic : $(magic --version 2>&1 | head -1)"
fi

# ================================================================
# PHASE 3c — Netgen from source
# ================================================================
phase "PHASE 3c : Netgen (source build)"

if has_cmd netgen; then
  skip "Netgen"
else
  cd "$TOOLS_SRC"
  git_clone_or_pull https://github.com/RTimothyEdwards/netgen.git netgen
  cd netgen
  ./configure
  make -j"$(nproc)"
  sudo make install
  ok "Netgen : installed"
fi

# ================================================================
# PHASE 3d — Xschem from source
# ================================================================
phase "PHASE 3d : Xschem (source build)"

if has_cmd xschem; then
  skip "Xschem : $(xschem --version 2>&1 | head -1)"
else
  cd "$TOOLS_SRC"
  git_clone_or_pull https://github.com/StefanSchippers/xschem.git xschem
  cd xschem
  ./configure
  make -j"$(nproc)"
  sudo make install
  ok "Xschem : $(xschem --version 2>&1 | head -1)"
fi

# ================================================================
# PHASE 4a — OpenLane (classic The-OpenROAD-Project/OpenLane)
# ================================================================
phase "PHASE 4a : OpenLane (latest from GitHub)"

# Remove OpenLane 2 if previously installed via pipx
if pipx list 2>/dev/null | grep -q "openlane"; then
  echo "  Removing OpenLane 2 (pipx)..."
  pipx uninstall openlane 2>/dev/null || true
fi
rm -rf "$TOOLS_SRC/openlane2" 2>/dev/null || true

OPENLANE_DIR="$TOOLS_SRC/OpenLane"
cd "$TOOLS_SRC"
git_clone_or_pull https://github.com/The-OpenROAD-Project/OpenLane.git OpenLane

# Pull the official OpenLane Docker image matching this repo commit
OPENLANE_TAG=$(cd "$OPENLANE_DIR" && python3 ./dependencies/get_tag.py 2>/dev/null || echo "")
if [ -n "$OPENLANE_TAG" ]; then
  OPENLANE_IMAGE="ghcr.io/the-openroad-project/openlane:${OPENLANE_TAG}"
else
  OPENLANE_IMAGE="ghcr.io/the-openroad-project/openlane:latest"
fi

if has_cmd docker; then
  if [ ! -d "$PDK_ROOT/sky130A/libs.tech" ]; then
    echo "  SKY130A PDK not found — running OpenLane 'make' (pulls OpenLane image + downloads SKY130 PDK)..."
    if docker info &>/dev/null; then
      (cd "$OPENLANE_DIR" && PDK_ROOT="$PDK_ROOT" PDK=sky130A make) || warn "OpenLane 'make' failed — will fall back to volare in Phase 5"
    elif sg docker -c "docker info" &>/dev/null; then
      sg docker -c "cd '$OPENLANE_DIR' && PDK_ROOT='$PDK_ROOT' PDK=sky130A make" || warn "OpenLane 'make' failed — will fall back to volare in Phase 5"
    else
      warn "Docker daemon not running — skipping OpenLane 'make' (run 'sudo docker ps' / 'newgrp docker' then 'cd $OPENLANE_DIR && PDK_ROOT=$PDK_ROOT make')"
    fi
  elif docker image inspect "$OPENLANE_IMAGE" &>/dev/null; then
    skip "OpenLane Docker image ($OPENLANE_TAG)"
  elif docker info &>/dev/null; then
    echo "  Pulling OpenLane Docker image: $OPENLANE_IMAGE"
    (cd "$OPENLANE_DIR" && make pull-openlane) || warn "Could not pull OpenLane Docker image (run 'cd $OPENLANE_DIR && make pull-openlane' later)"
  elif sg docker -c "docker info" &>/dev/null; then
    echo "  Pulling OpenLane Docker image (using docker group): $OPENLANE_IMAGE"
    sg docker -c "cd '$OPENLANE_DIR' && make pull-openlane" || warn "Could not pull OpenLane Docker image (run 'newgrp docker && cd $OPENLANE_DIR && make pull-openlane' later)"
  else
    warn "Docker daemon not running — skipping image pull (run 'sudo docker ps' / 'newgrp docker' then 'cd $OPENLANE_DIR && make pull-openlane')"
  fi
else
  warn "Docker not found — skipping OpenLane setup"
fi

# Create ~/bin/openlane launcher wrapping flow.tcl inside Docker
cat > "$HOME/bin/openlane" << 'OPENLANE_LAUNCHER'
#!/usr/bin/env bash
source "$HOME/.vlsi_env" >/dev/null 2>&1
OPENLANE_DIR="${OPENLANE_DIR:-$HOME/vlsi-src/OpenLane}"
PDK_ROOT="${PDK_ROOT:-$HOME/pdk}"

if [ ! -d "$OPENLANE_DIR" ]; then
  echo "Error: OpenLane directory not found at $OPENLANE_DIR"
  exit 1
fi

OPENLANE_TAG=$(cd "$OPENLANE_DIR" && python3 ./dependencies/get_tag.py 2>/dev/null || echo "latest")
OPENLANE_IMAGE="ghcr.io/the-openroad-project/openlane:${OPENLANE_TAG}"

if [ "${1:-}" = "--version" ] || [ "${1:-}" = "-v" ]; then
  echo "OpenLane ($OPENLANE_TAG) @ $OPENLANE_DIR"
  exit 0
fi

if [ "${1:-}" = "--help" ] || [ "${1:-}" = "-h" ] || [ $# -eq 0 ]; then
  echo "OpenLane CLI Wrapper ($OPENLANE_DIR)"
  echo "Usage: openlane -design <design_dir> [flow.tcl options...]"
  echo "       openlane -design examples/and_gate"
  echo "       openlane -design examples/and_gate -to synthesis"
  exit 0
fi

# Resolve design path if -design is passed as a relative path
ARGS=()
while [ $# -gt 0 ]; do
  if [ "$1" = "-design" ] && [ -n "${2:-}" ]; then
    DESIGN_PATH=$(realpath "$2" 2>/dev/null || echo "$2")
    ARGS+=("-design" "$DESIGN_PATH")
    shift 2
  else
    ARGS+=("$1")
    shift
  fi
done

DOCKER_GUI_OPTS=""
if [ -n "${DISPLAY:-}" ] && [ -d /tmp/.X11-unix ]; then
  DOCKER_GUI_OPTS="-e DISPLAY=$DISPLAY -v /tmp/.X11-unix:/tmp/.X11-unix --network host --security-opt seccomp=unconfined"
fi

exec docker run --rm \
  -u "$(id -u):$(id -g)" \
  -v "$OPENLANE_DIR:/openlane" \
  -v "$OPENLANE_DIR/designs:/openlane/install" \
  -v "$HOME:$HOME" \
  -v "$PDK_ROOT:$PDK_ROOT" \
  -v "$(pwd):$(pwd)" \
  -w "$(pwd)" \
  -e "PDK_ROOT=$PDK_ROOT" \
  -e "PDK=${PDK:-sky130A}" \
  -e "STD_CELL_LIBRARY=${STD_CELL_LIBRARY:-sky130_fd_sc_hd}" \
  $DOCKER_GUI_OPTS \
  "$OPENLANE_IMAGE" \
  /openlane/flow.tcl "${ARGS[@]}"
OPENLANE_LAUNCHER
chmod +x "$HOME/bin/openlane"
ok "OpenLane ($OPENLANE_TAG) → ~/bin/openlane"

# ================================================================
# PHASE 4b — Logisim Evolution
# ================================================================
phase "PHASE 4b : Logisim Evolution"

LOGISIM_JAR="$HOME/bin/logisim-evolution.jar"
if [ -f "$LOGISIM_JAR" ] && has_cmd logisim; then
  skip "Logisim Evolution"
else
  LOGISIM_VER="3.9.0"
  wget -q --show-progress -O "$LOGISIM_JAR" \
    "https://github.com/logisim-evolution/logisim-evolution/releases/download/v${LOGISIM_VER}/logisim-evolution-${LOGISIM_VER}-all.jar"

  cat > "$HOME/bin/logisim" << 'LOGISIM_LAUNCHER'
#!/bin/bash
java -jar "$HOME/bin/logisim-evolution.jar" "$@"
LOGISIM_LAUNCHER
  chmod +x "$HOME/bin/logisim"
  ok "Logisim Evolution $LOGISIM_VER → ~/bin/logisim"
fi

ok "Phase 4 complete"

# ================================================================
# PHASE 5 — SKY130A PDK via volare
# ================================================================
phase "PHASE 5 : SKY130A PDK via volare"
export PDK_ROOT="$HOME/pdk"

# Install volare via pipx (safe on Ubuntu 24.04)
if has_cmd volare; then
  skip "volare already installed"
else
  pipx install volare
fi

# Check if PDK already installed
if [ -d "$PDK_ROOT/sky130A/libs.tech" ]; then
  skip "SKY130A PDK already at $PDK_ROOT/sky130A"
else
  echo "  Fetching latest SKY130 version..."
  LATEST_VER=$(volare ls-remote --pdk sky130 --pdk-root "$PDK_ROOT" 2>/dev/null \
    | grep -v "^#\|^$" | head -1 | awk '{print $1}')

  if [ -z "$LATEST_VER" ]; then
    LATEST_VER="c6d73a35f524070e85faff4a6a9eef49553ebc2b"
    echo "  Auto-detect failed — using known stable version"
  fi

  echo "  Enabling SKY130A : $LATEST_VER"
  volare enable --pdk sky130 --pdk-root "$PDK_ROOT" "$LATEST_VER"
  ok "PDK installed at $PDK_ROOT/sky130A"
fi

# Configure OpenLane to use the volare SKY130A PDK
if [ -f "$PDK_ROOT/sky130A/libs.tech/openlane/config.tcl" ]; then
  ok "OpenLane SKY130A PDK config verified ($PDK_ROOT/sky130A/libs.tech/openlane/config.tcl)"
else
  warn "OpenLane PDK config missing at $PDK_ROOT/sky130A/libs.tech/openlane/config.tcl"
fi

ok "Phase 5 complete"

# ================================================================
# PHASE 6 — ~/.vlsi_env
# ================================================================
phase "PHASE 6 : Creating ~/.vlsi_env"

cat > "$HOME/.vlsi_env" << 'VLSI_ENV_EOF'
# ================================================================
#  ~/.vlsi_env  — VLSI Environment + SKY130A
#  Auto-sourced by ~/.bashrc on every WSL session
# ================================================================

export PDK_ROOT="$HOME/pdk"
export PDK="sky130A"
export PDK_PATH="$PDK_ROOT/$PDK"
export STD_CELL_LIBRARY="sky130_fd_sc_hd"
export PROCESS="sky130"
export PDKPATH="$PDK_ROOT"

# Auto-detect actual SPICE model file (path varies by PDK version)
_NG=$(find "$PDK_PATH/libs.tech/ngspice" -maxdepth 2 -name "*.lib.spice" 2>/dev/null | head -1)
export NGSPICE_MODELS="${_NG:-$PDK_PATH/libs.tech/ngspice/sky130.lib.spice}"

export XSCHEM_SKY130="$PDK_PATH/libs.tech/xschem"
export KLAYOUT_PATH="$PDK_PATH/libs.tech/klayout:${KLAYOUT_PATH:-}"
export LIBERTY="$PDK_PATH/libs.ref/sky130_fd_sc_hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib"
export NETGEN_SETUP="$PDK_PATH/libs.tech/netgen/sky130A_setup.tcl"
export OPENLANE_PDK_ROOT="$PDK_ROOT"
export OPENLANE_DIR="$HOME/vlsi-src/OpenLane"
export PATH="$HOME/bin:$HOME/.local/bin:$PATH"

# Windows 11 (WSLg)  → GUI works automatically, nothing needed
# Windows 10 (VcXsrv) → uncomment:
# export DISPLAY=$(grep -m1 nameserver /etc/resolv.conf | awk '{print $2}'):0.0
# export LIBGL_ALWAYS_INDIRECT=1

echo "[VLSI] SKY130A loaded → $PDK_PATH"
VLSI_ENV_EOF

ok "~/.vlsi_env created"

# ================================================================
# PHASE 7 — Per-tool config files
# ================================================================
phase "PHASE 7 : Per-tool config files"

# Magic — load default Magic startup, then override with SKY130A tech
cat > "$HOME/.magicrc" << 'MAGICRC_EOF'
# ================================================================
#  Magic VLSI Startup — Default + SKY130A Technology
#  Generated by vlsi_setup.sh
# ================================================================

# Ensure PDK_ROOT is set even if launched outside a sourced shell
if {![info exists env(PDK_ROOT)]} {
    set env(PDK_ROOT) "$env(HOME)/pdk"
}

# Load SKY130A PDK technology if present
if {[file exists $env(PDK_ROOT)/sky130A/libs.tech/magic/sky130A.magicrc]} {
    source $env(PDK_ROOT)/sky130A/libs.tech/magic/sky130A.magicrc
}

# Optional: set default grid snap for SKY130
snap internal
MAGICRC_EOF
ok "~/.magicrc → Magic default + sky130A.magicrc"

# Xschem — Default generic libs (devices, ipin, opin, etc.) + SKY130A PDK
mkdir -p "$HOME/.xschem"
cat > "$HOME/.xschem/xschemrc" << 'XSCHEMRC_EOF'
# ================================================================
#  Xschem Startup — Default Libraries + SKY130A PDK
#  Generated by vlsi_setup.sh
# ================================================================

set XSCHEM_SHAREDIR /usr/local/share/xschem
set xschem_doc_dir /usr/local/share/doc/xschem

# Terminal emulator for interactive simulation console
set terminal {xterm -geometry 100x35 -bg black -fg white -fn 9x15}

# Fallback for PDK_PATH if launched outside a sourced shell
if {![info exists env(PDK_PATH)]} {
    set env(PDK_PATH) "$env(HOME)/pdk/sky130A"
}
if {![info exists env(PDK_ROOT)]} {
    set env(PDK_ROOT) "$env(HOME)/pdk"
}

# SkyWater 130 variables (Required by corner.sym and stdcells)
set SKYWATER_MODELS "$env(PDK_PATH)/libs.tech/ngspice"
set ::SKYWATER_MODELS "$env(PDK_PATH)/libs.tech/ngspice"
set SKYWATER_STDCELLS "$env(PDK_PATH)/libs.ref/sky130_fd_sc_hd/spice"
set ::SKYWATER_STDCELLS "$env(PDK_PATH)/libs.ref/sky130_fd_sc_hd/spice"

# Build library search path: Default devices FIRST, then SKY130 PDK
set XSCHEM_LIBRARY_PATH [list]
lappend XSCHEM_LIBRARY_PATH /usr/local/share/xschem/xschem_library/devices
lappend XSCHEM_LIBRARY_PATH /usr/local/share/doc/xschem/examples
lappend XSCHEM_LIBRARY_PATH /usr/local/share/doc/xschem/logic
lappend XSCHEM_LIBRARY_PATH /usr/local/share/doc/xschem/ngspice

if {[file isdirectory $env(PDK_PATH)/libs.tech/xschem]} {
    lappend XSCHEM_LIBRARY_PATH $env(PDK_PATH)/libs.tech/xschem
}

if {[file isdirectory $env(HOME)/.xschem/xschem_library]} {
    lappend XSCHEM_LIBRARY_PATH $env(HOME)/.xschem/xschem_library
}

set XSCHEM_LIBRARY_PATH [join $XSCHEM_LIBRARY_PATH :]

# Ngspice models path
if {[file isdirectory $env(PDK_PATH)/libs.tech/ngspice]} {
    set ngspice_models "$env(PDK_PATH)/libs.tech/ngspice"
}

# Simulator command: batch execution generating raw data
set sim_command {ngspice -b -r "$n.raw" "$N"}
XSCHEMRC_EOF
ok "~/.xschem/xschemrc → Default devices (ipin/opin/etc.) + SKY130A PDK"

# KLayout — find the .lyt file dynamically (path varies by PDK version)
mkdir -p "$HOME/.klayout/tech"
KLAYOUT_LYT=$(find "$PDK_ROOT/sky130A/libs.tech/klayout" \
  -maxdepth 3 -name "*.lyt" 2>/dev/null | head -1)
if [ -n "$KLAYOUT_LYT" ]; then
  ln -sf "$KLAYOUT_LYT" "$HOME/.klayout/tech/sky130A.lyt" 2>/dev/null || true
  ok "~/.klayout/tech/sky130A.lyt → $KLAYOUT_LYT"
else
  warn "KLayout .lyt not found yet — will be linked after PDK install"
fi

ok "Phase 7 complete"

# ================================================================
# PHASE 8 — Shell configuration (~/.bashrc, ~/.zshrc)
# ================================================================
phase "PHASE 8 : Updating shell configs (~/.bashrc, ~/.zshrc)"

BASHRC_TAG="# VLSI Tools — SKY130 Auto-Detect"
for rcfile in "$HOME/.bashrc" "$HOME/.zshrc"; do
  if [ -f "$rcfile" ] || [ "$(basename "$rcfile")" = ".bashrc" ]; then
    touch "$rcfile"
    if ! grep -qF "$BASHRC_TAG" "$rcfile"; then
      { echo ""; echo "$BASHRC_TAG"; echo 'source "$HOME/.vlsi_env"'; } >> "$rcfile"
      ok "Added source line to $rcfile"
    else
      skip "$rcfile already patched"
    fi
  fi
done

# ================================================================
# DONE — Summary
# ================================================================
echo ""
echo "========================================================"
echo -e "${GREEN}  ✅  Setup Complete! ${NC}"
echo "========================================================"
echo ""
echo "  NEXT STEP :  source ~/.bashrc"
echo ""
echo "  QUICK VERIFY:"
echo "    iverilog -V        → Icarus Verilog"
echo "    yosys --version    → Yosys"
echo "    ngspice -v         → Ngspice"
echo "    magic --version    → Magic VLSI"
echo "    xschem --version   → Xschem"
echo "    openlane --help    → OpenLane"
echo "    logisim            → Logisim GUI"
echo ""
echo "  PDK  : $PDK_ROOT/sky130A"
echo "  Log  : $LOGFILE"
echo ""
