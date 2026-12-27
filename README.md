# YosiML — Real-Time UART Temperature Packet Processor & Classifier ASIC (`yosiml_top` — SCL `OS0024`)

[![CI](https://github.com/Niranjan586/yosiml-asic-scl12u/actions/workflows/rtl-sim.yml/badge.svg)](https://github.com/Niranjan586/yosiml-asic-scl12u/actions/workflows/rtl-sim.yml)
![Technology](https://img.shields.io/badge/Foundry-SCL%201.2%C2%B5m%20C1D-1b365d)
![Die Size](https://img.shields.io/badge/Die%20Size-5mm%20%C3%97%205mm%20(52--Pad%20Frame)-0f766e)
![DRC](https://img.shields.io/badge/Core%20DRC-0%20Violations-16a34a)
![LVS](https://img.shields.io/badge/LVS%20%26%20Connectivity-100%25%20Verified-16a34a)
![STA](https://img.shields.io/badge/OpenSTA-Slack%20%2B37.33ns%20%40%2010MHz-2563eb)
![License](https://img.shields.io/badge/License-MIT-blue)

A **real-time, UART-interfaced multi-sample temperature packet processor and classifier ASIC** (`yosiml_top`) designed from **Verilog RTL → Icarus Verilog Verification → OpenLane/OpenROAD P&R → KLayout 52-pad 5×5 mm integration & physical signoff** on the **Semi-Conductor Laboratory (SCL) 1.2 µm CMOS Open-Source Digital PDK (`scl_c1d`)**.

---

## Key Highlights

- **Single-Clock Synchronous Pipeline (`10 MHz`, `9600 baud 8N1` UART, `CLKS_PER_BIT = 1042`)**:
  - **Stage 1 — `uart_rx`**: 2-FF input synchronizer, start/data/stop FSM, and 1-cycle `framing_error` flag.
  - **Stage 2 — `packet_parser`**: `0xA5` header synchronization, signed 16-bit payload reconstruction, XOR checksum validation, and signed 9-bit range checking (`−256` to `+255 °C`).
  - **Stage 3 — `temperature_sample_controller`**: Captures 5-sample temperature batches (`T1..T5`) and asserts `batch_ready`.
  - **Stage 4 — `temperature_classifier`**: Computes `min_temp` / `max_temp` and classifies into 6 codes (`COLD`, `NORMAL`, `HOT`, `VERY_HOT`, `ABNORMAL`, `SENSOR_FAULT`).
  - **Stage 5 — `display_formatter` + `uart_tx`**: Latches results and serializes formatted telemetry frames over `uart_tx`.
- **Full Silicon Signoff (`OS0024`)**:
  - **Core**: `1,580` synthesized standard cells (`281` flip-flops: `275× DFCL11`, `6× DFPR11`) + `22` CTS buffers (`1,602` active cells), macro die `4390.2 × 4390.2 µm`.
  - **Full Chip**: `5000.0 × 5000.0 µm` (`5 mm × 5 mm`, `25.00 mm²`), `52/52` connected pads (`frame5mmx5mm`: `3× IPAD00`, `7× OPAD02`, `22× PVDD01`, `20× PVSS01`), `OS0024_SN` at `(60.0, 135.0) µm` above `OS_SCL_logo`.
  - **Timing & Simulation**: OpenSTA setup slack `+37.33 ns` (`56.67 ns` arrival vs `94.0 ns` req.), hold slack `+1.60 ns`, WNS/TNS `0.00 ns`, total power `111 mW` (`345 nW` leakage); `16` pre-layout RTL testbenches, `5/5` gate-level checks, and `5/5` post-layout max-corner SDF checks PASS.

---

## Visual Results & Layout

### 1. Full-Chip GDSII Layout (`5.0 × 5.0 mm`, Top Cell `OS0024`)
<p align="center">
  <img src="assets/01_chip_full_layout.png" width="48%" alt="Full Chip GDSII Layout"/>
  <img src="assets/02_os0024_corner_detail.png" width="48%" alt="OS0024 Silicon Number and SCL Logo Corner Detail"/>
</p>

### 2. Core Standard-Cell Placement & OpenSTA / Cell Breakdown
<p align="center">
  <img src="assets/02b_yosiml_core_cells.png" width="44%" alt="Core Standard Cells & Routing"/>
  <img src="assets/07_timing_and_cell_breakdown.png" width="54%" alt="YosiML Synthesis & OpenSTA Breakdown"/>
</p>

### 3. Top-Level 5-Stage Architecture (`yosiml_top`)
<p align="center">
  <img src="assets/01_architecture_diagram.png" width="96%" alt="YosiML OS0024 Architecture Diagram"/>
</p>

### 4. Post-Layout Simulation Waveform
<p align="center">
  <img src="assets/04_postlayout_waveform.png" width="94%" alt="Post-Layout Waveform"/>
</p>

### 5. KLayout Physical Signoff (`DRC` & Full-Chip `LVS`)
<p align="center">
  <img src="assets/05_drc_lvs_terminal_verification.png" width="52%" alt="KLayout DRC and LVS Terminal Verification"/>
  <img src="assets/06_drc_lvs_marker_browser.png" width="45%" alt="KLayout Marker and Netlist Browser"/>
</p>

---

## Repository Structure

```text
yosiml-asic-scl12u/
├── .github/                  # GitHub Actions RTL simulation + MD5 CI & issue/PR templates
├── assets/                   # High-resolution layout, architecture, waveform, STA & DRC/LVS PNGs
├── docs/                     # Hardware Datasheet (PDF), Presentation (PPTX & PDF)
├── rtl/                      # Synthesizable Verilog RTL (yosiml_top.v & 6 submodules)
├── tb/
│   ├── prelayout/            # 16 standalone RTL unit & system testbenches
│   ├── gatelevel/            # Gate-level netlist testbench (tb_yosiml_sys.v)
│   └── postlayout/           # Post-layout SDF back-annotated testbench (tb_yosiml_post.v)
├── scripts/
│   ├── openlane/             # config.json, pin_order.cfg, SDC & OpenLane/OpenROAD TCL scripts
│   └── klayout/              # def2gds.py, verilog2spice.py, fix_drc_vias.py, integrate_padframe.py
├── layout/                   # Signoff & core GDSII (OS0024_YosiML_05122026_V0.gds, yosiml_top.gds), DRC & MD5
└── reports/                  # Yosys synthesis log, OpenSTA timing/power, DRC/LVS & simulation logs
```

---

## Quick Start (How to Use This Repo)

### 1. Run Top-Level RTL Simulation (Icarus Verilog)
```bash
# Prerequisites: sudo apt install iverilog
mkdir -p /tmp/yosiml_sim/sim
iverilog -g2001 -o /tmp/yosiml_sim/yosiml_top.vvp rtl/*.v tb/prelayout/yosiml_top_tb.v
cd /tmp/yosiml_sim && vvp yosiml_top.vvp
```
Expected result: `OVERALL RESULT: PASS`.

### 2. Inspect Signoff GDSII & Verify Checksum
```bash
cd layout
md5sum -c OS0024_YosiML_05122026_V0_md5.txt
klayout OS0024_YosiML_05122026_V0.gds
```

---

## Verification & Signoff Metrics Summary

| Stage / Metric | Verified Result | Artifact |
|---|---|---|
| **Technology / PDK** | SCL 1.2 µm CMOS (`scl_c1d`, 5.0 V, 2-Metal) | [config.json](scripts/openlane/config.json) |
| **Die / Core Footprint** | `5.00 × 5.00 mm` chip (`4390.2 × 4390.2 µm` core macro) | [OS0024_YosiML_05122026_V0.gds](layout/OS0024_YosiML_05122026_V0.gds) |
| **Pad Ring** | `52 / 52` pads connected (`3× IPAD00`, `7× OPAD02`, `22× PVDD01`, `20× PVSS01`) | [Datasheet](docs/OS0024_YosiML_Datasheet.pdf) |
| **Standard Cells** | `1,580` synth cells (`1,602` active incl. `22` CTS; `281` FFs) | [yosys_synthesis.log](reports/yosys_synthesis.log) |
| **OpenSTA (`100 ns` ref)** | Setup Slack **`+37.33 ns`**, Hold Slack **`+1.60 ns`**, WNS/TNS **`0.00 ns`** | [postlayout_timing_typ.txt](reports/sta/postlayout_timing_typ.txt) |
| **Power (`10 MHz`, `5.0 V`)** | **`111 mW`** total (`58.9 mW` seq., `52.5 mW` comb., `345 nW` leak.) | [postlayout_power_typ.txt](reports/sta/postlayout_power_typ.txt) |
| **Pre-Layout / Gate / SDF** | **`16` TBs PASS** / **`5/5` gate PASS** / **`5/5` max-corner SDF PASS** | [11_iverilog_postlayout_sdf_sim.log](reports/simulation/11_iverilog_postlayout_sdf_sim.log) |
| **KLayout DRC / LVS** | Core & interactive DRC **`0` violations**; full-chip LVS **`Congratulations! Netlists match.`** | [12_klayout_drc_lvs.log](reports/lvs/12_klayout_drc_lvs.log) |

---

## Classification Threshold Table

| `result_code[2:0]` | Class | Condition |
|---|---|---|
| `000` | `COLD` | all `T >= 0` & `max(T) <= 10 °C` |
| `001` | `NORMAL` | `10 < max(T) <= 40 °C` |
| `010` | `HOT` | `max(T) > 40 °C` & `min(T) <= 99 °C` |
| `011` | `VERY_HOT` | `min(T) >= 100 °C` |
| `100` | `ABNORMAL` | any `T_i < 0 °C` |
| `101` | `SENSOR_FAULT` | `T1..T5 == 0` |

---

## Documentation Package (`docs/`)

- **[Hardware Datasheet (PDF)](docs/OS0024_YosiML_Datasheet.pdf)** — Electrical/timing specifications, 52-pad pinout, classification truth table, and verification summary.
- **[Project Presentation (PPTX)](docs/OS0024_YosiML_Presentation.pptx)** & **[PDF](docs/OS0024_YosiML_Presentation.pdf)** — 5-slide eChipHub–SCL shuttle submission deck with architecture, layout, waveforms, and post-silicon bring-up plan.

---

## Author & Links

**Niranjan R** — K.S. Rangasamy College of Technology, Tiruchengode, Tamil Nadu, India  
*Designed and verified for the eChipHub–SCL Inaugural MPW Shuttle Program-I (MIT License).*

- **GitHub Profile:** [@Niranjan586](https://github.com/Niranjan586)
- **Sister Tape-Out ASIC:** [Lobbrish 4-Bit Synchronous Up/Down Counter (`counter_4bit` — SCL `OS0400`)](https://github.com/Niranjan586/lobbrish-counter-asic-scl08u)
