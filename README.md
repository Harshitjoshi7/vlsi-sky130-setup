# 🔬 VLSI SKY130 Setup — WSL Ubuntu 24

> One-script installer for a complete open-source VLSI toolchain + SkyWater SKY130A PDK on **WSL Ubuntu 24**.

---

## ⚡ Quick Install (any PC)

```bash
# 1. Clone the repo in WSL Ubuntu
git clone https://github.com/Harshitjoshi7/vlsi-sky130-setup.git
cd vlsi-sky130-setup

# 2. Ensure Unix line endings & make executable
sed -i -e 's/\r$//' *.sh 2>/dev/null || true
chmod +x *.sh

# 3. Run the installer
./vlsi_setup.sh

# 4. Reload your environment
source ~/.bashrc
```

> **Requires:** WSL 2 with Ubuntu (22.04 or 24.04) on Windows 10/11.  
> The script is **100% idempotent** (safe to re-run anytime; skips what's already installed).  
> Detailed installation logs are written to `~/vlsi_install.log`.

---

## 🛠️ Tools Installed & Configured

| Tool | Version / Source | Purpose |
|------|------------------|---------|
| **Icarus Verilog** (`iverilog`) | Latest APT | Verilog IEEE-1364 simulation |
| **GTKWave** (`gtkwave`) | Latest APT | Digital VCD waveform viewer |
| **Yosys** (`yosys`) | Latest APT | RTL Synthesis & logic optimization |
| **KLayout** (`klayout`) | Latest APT / .deb | GDS II layout viewer & DRC editor |
| **Ngspice** (`ngspice`) | Latest (git build) | SPICE analog & digital co-simulator |
| **Magic VLSI** (`magic`) | Latest (git build) | IC layout editor, DRC & extraction |
| **Netgen** (`netgen`) | Latest (git build) | Layout vs Schematic (LVS) checker |
| **Xschem** (`xschem`) | Latest (git build) | Schematic capture (defaults + SKY130) |
| **OpenLane** (`openlane`) | Latest GitHub (`The-OpenROAD-Project`) | Automated RTL-to-GDS II flow |
| **Logisim Evolution** (`logisim`) | 3.9.0 | Educational digital logic GUI |
| **SKY130A PDK** | SkyWater 130nm | Via `volare` (pre-configured) |
| **xterm** (`xterm`) | Latest APT | Xschem interactive SPICE console |
| **Verilator** (`verilator`) | Latest APT | Verilog linter & fast simulator |

### 🆕 OpenLane — classic flow from GitHub + Docker

The script clones [`The-OpenROAD-Project/OpenLane`](https://github.com/The-OpenROAD-Project/OpenLane) directly into `~/vlsi-src/OpenLane`, pulls its matching Docker container image, and installs a convenient `openlane` command wrapper in `~/bin/openlane`.

```bash
# To update OpenLane later without re-running the full script:
cd ~/vlsi-src/OpenLane
git pull
make pull-openlane
```

---

## 📂 Repository Structure

```
vlsi-sky130-setup/
├── vlsi_setup.sh       ← Main installer script (fully idempotent)
├── verify.sh           ← Comprehensive 30+ health-check test suite
├── synth_sky130.sh     ← Quick Yosys + SKY130 synthesis & GUI schematic script
├── run_openlane.sh     ← OpenLane runner (synthesis or full RTL-to-GDS)
├── examples/
│   └── and_gate/       ← Ready-to-run AND gate design for OpenLane
│       ├── config.json
│       └── src/and_gate.v
├── README.md           ← Documentation
└── .gitignore
```

---

## 🚀 Running OpenLane (RTL to GDS II)

OpenLane automates the entire ASIC flow from Verilog RTL all the way to tape-out-ready GDS II.

An example `and_gate` design is already included under `examples/and_gate`.

### Option A: Using the helper script

```bash
# 1. Run Synthesis only
./run_openlane.sh examples/and_gate --synth

# 2. Run Full RTL to GDS II
./run_openlane.sh examples/and_gate
```

### Option B: Using the `openlane` command directly

```bash
# Full flow (Floorplanning, Placement, CTS, Routing, Signoff)
openlane -design examples/and_gate

# Synthesis only (stops right after Yosys)
openlane -design examples/and_gate -to synthesis
```

### Inspecting outputs
- All flow artifacts are placed in `examples/and_gate/runs/<timestamp_run>/`
- Synthesized gate-level netlist: `runs/<run>/results/synthesis/and_gate.v`
- Final GDS II layout: `runs/<run>/results/signoff/and_gate.gds`
- To view the final chip layout in KLayout:
  ```bash
  klayout examples/and_gate/runs/<run_tag>/results/signoff/and_gate.gds
  ```

---

### 🐳 Fix the Docker permission issue (if `openlane` says permission denied)

If you get a Docker permission error when running OpenLane, run these 4 steps:

**Step 1: Check whether Docker is running**
```bash
sudo docker ps
```
If it displays a table of containers without an error, Docker is running correctly.

**Step 2: Add your user to the Docker group**
```bash
sudo groupadd -f docker
sudo usermod -aG docker $USER
```

**Step 3: Apply the new permissions**
```bash
newgrp docker
```

**Step 4: Verify Docker without sudo**
```bash
docker ps
```

---

## 📋 Prerequisites

| Requirement | How to get it |
|-------------|--------------|
| Windows 10/11 | — |
| WSL 2 | `wsl --install` in PowerShell (Admin) |
| Ubuntu 24.04 | Microsoft Store → "Ubuntu 24.04 LTS" |
| Internet access | Required for downloads |
| ≥ 20 GB free disk | For tools + PDK |

---

## 🗂️ What Gets Installed Where

```
~/pdk/sky130A/          ← SkyWater SKY130A PDK (via volare)
~/vlsi-src/             ← Source build workspace
│   ├── ngspice-43/
│   ├── magic/
│   ├── netgen/
│   ├── xschem/
│   └── OpenLane/       ← OpenLane git clone (`The-OpenROAD-Project/OpenLane`)
~/bin/logisim           ← Logisim launcher script
~/.vlsi_env             ← All PDK env-vars (auto-sourced)
~/.magicrc              ← Magic SKY130A auto-load
~/.xschem/xschemrc      ← Xschem SKY130A symbols
~/.klayout/tech/        ← KLayout tech file symlink
```

---

## ✅ Post-Install Verification

```bash
source ~/.bashrc

echo $PDK_PATH           # → /home/<user>/pdk/sky130A
iverilog -V              # → Icarus Verilog version
yosys --version          # → Yosys version
ngspice -v               # → Ngspice version
magic --version          # → Magic version
xschem --version         # → Xschem version
openlane --help          # → OpenLane CLI help
logisim                  # → Launches Logisim GUI
```

---

## 🖥️ GUI / Display (WSL)

| Windows version | Setup needed |
|----------------|-------------|
| **Windows 11** | ✅ Nothing — WSLg handles it automatically |
| **Windows 10** | Install [VcXsrv](https://sourceforge.net/projects/vcxsrv/), then uncomment the `DISPLAY` lines in `~/.vlsi_env` |

---

## 🔄 Re-running / Updating

The script is **idempotent** for most steps:
- `git clone` steps will fail safely if the directory already exists (rename `~/vlsi-src/<tool>` to force a fresh build).
- For **OpenLane** specifically, re-running the script will `git pull` the latest and pull the matching Docker image.

---

## 📄 License

MIT — free to use, fork, and share.
