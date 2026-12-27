# YosiML — Real-Time UART Temperature Packet Processor & Classifier ASIC (`yosiml_top` — SCL `OS0024`)

[![CI](https://github.com/Niranjan586/yosiml-asic-scl12u/actions/workflows/rtl-sim.yml/badge.svg)](https://github.com/Niranjan586/yosiml-asic-scl12u/actions/workflows/rtl-sim.yml)
![Technology](https://img.shields.io/badge/Foundry-SCL%201.2%C2%B5m%20C1D-1b365d)
![Die Size](https://img.shields.io/badge/Die%20Size-5mm%20%C3%97%205mm%20(52--Pad%20Frame)-0f766e)
![DRC](https://img.shields.io/badge/Core%20DRC-0%20Violations-16a34a)
![LVS](https://img.shields.io/badge/Full--Chip%20LVS-Netlists%20Match-16a34a)
![STA](https://img.shields.io/badge/OpenSTA-Slack%20%2B37.33ns%20%40%2010MHz-2563eb)
![License](https://img.shields.io/badge/License-MIT-blue)

A **real-time, UART-interfaced multi-sample temperature packet processor and classifier ASIC** (`yosiml_top`) implemented end-to-end from **Verilog RTL → Icarus Verilog Verification → OpenLane/OpenROAD P&R → KLayout 52-pad 5 × 5 mm integration & physical signoff** on the **Semi-Conductor Laboratory (SCL) 1.2 µm CMOS Open-Source Digital PDK (`scl_c1d`)** for the **eChipHub–SCL MPW Shuttle Program-I (`OS0024`)**.

---

## Key Highlights

- **5-Stage Synchronous Pipeline** (`10 MHz` system clock, `9600 baud 8N1` UART, `CLKS_PER_BIT = 1042`):
  - **Stage 1 — `uart_rx`**: 2-FF input synchronizer, start/data/stop FSM, and 1-cycle `framing_error` flag.
  - **Stage 2 — `packet_parser`**: `0xA5` header synchronization, signed 16-bit payload reconstruction, XOR checksum validation, and signed 9-bit range checking (`−256` to `+255 °C`).
  - **Stage 3 — `temperature_sample_controller`**: Captures 5-sample temperature batches (`T1..T5`) and drives `batch_ready`.
  - **Stage 4 — `temperature_classifier`**: Computes `min_temp` / `max_temp` and outputs 3-bit `result_code[2:0]` across 6 classes (`COLD`, `NORMAL`, `HOT`, `VERY_HOT`, `ABNORMAL`, `SENSOR_FAULT`).
  - **Stage 5 — `display_formatter` + `uart_tx`**: Latches results and serializes formatted telemetry frames over `uart_tx`.
- **Full Silicon Signoff (`OS0024`)**:
  - **Core**: `1,580` synthesized standard cells (`281` flip-flops: `275× DFCL11`, `6× DFPR11`) + `22` CTS buffers (`1,602` active cells), macro die `4390.2 × 4390.2 µm`.
  - **Full Chip**: `5000.0 × 5000.0 µm` (`5 mm × 5 mm`, `25.00 mm²`), `52/52` connected pads (`frame5mmx5mm`), `OS0024_SN` at `(60.0, 135.0) µm` above `OS_SCL_logo`.
  - **DRC & LVS**: `0` core DRC violations (`yosiml_top_drc.txt`), `0` interactive KLayout DRC markers (`scl_drc.txt`), and full-chip batch DRC only inside foundry cells (`OS_SCL_logo`: 275, `frame5mmx5mm`: 4); full-chip LVS `Congratulations! Netlists match.`
  - **Timing & Power (OpenSTA / OpenRCX, 100 ns period, 5.0 V typ)**: Setup slack `+37.33 ns`, Hold slack `+1.60 ns`, WNS/TNS `0.00 ns`, total power `111 mW` (`58.9 mW` sequential, `52.5 mW` combinational, `345 nW` leakage).
  - **Verification**: `16` pre-layout RTL testbenches PASS, `5/5` gate-level checks PASS, and `5/5` post-layout max-corner SDF checks PASS.

---

## Visual Results & Layout

### 1. Top-Level Architecture & Signal Flow (`OS0024`)
<p align="center">
  <img src="assets/01_architecture_diagram.png" width="92%" alt="YosiML OS0024 Architecture Diagram"/>
</p>

### 2. Full-Chip GDSII Layout (`5.0 × 5.0 mm`, Top Cell `OS0024`)
<p align="center">
  <img src="assets/02_chip_full_layout_annotated.png" width="49%" alt="Annotated Full Chip GDSII Layout"/>
  <img src="assets/03_klayout_layout_view.png" width="49%" alt="KLayout Full Chip Layout View"/>
</p>

### 3. Post-Layout Simulation Waveform & Physical Verification (DRC / LVS)
<p align="center">
  <img src="assets/04_postlayout_waveform.png" width="92%" alt="Post-Layout Waveform"/>
</p>
<p align="center">
  <img src="assets/05_drc_lvs_terminal_verification.png" width="52%" alt="KLayout DRC and LVS Terminal Verification"/>
  <img src="assets/06_drc_lvs_marker_browser.png" width="46%" alt="KLayout Marker and Netlist Browser"/>
</p>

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

## Pad Ring Summary (`frame5mmx5mm`, 52/52 Pads Connected)

| Side | Pad(s) | Signal | Pad Cell | Direction |
|---|---|---|---|---|
| West | `PAD42`, `PAD40`, `PAD38` | `clk`, `rst_n`, `uart_rx` | `IPAD00` | Input |
| East | `PAD17` | `uart_tx` | `OPAD02` | Output |
| South | `PAD3`, `PAD5`, `PAD9`, `PAD7` | `result_code[2:0]`, `result_valid` | `OPAD02` | Output |
| North | `PAD27`, `PAD29` | `framing_error`, `packet_error` | `OPAD02` | Output |
| All sides | `22× PVDD01`, `20× PVSS01` | `5.0 V VDD`, `0.0 V VSS` | Power | Supply |

---

## Repository Structure

```text
yosiml-asic-scl12u/
├── .github/                  # GitHub Actions RTL simulation + MD5 CI & issue/PR templates
├── assets/                   # Architecture, full-chip layout, waveform, and DRC/LVS PNGs
├── docs/                     # OS0024_YosiML_Presentation.pptx
├── rtl/                      # Synthesizable Verilog RTL (yosiml_top.v & 6 submodules)
├── tb/
│   ├── prelayout/            # 16 standalone RTL unit & system testbenches
│   ├── gatelevel/            # Gate-level netlist testbench (tb_yosiml_sys.v)
│   └── postlayout/           # Post-layout SDF back-annotated testbench (tb_yosiml_post.v)
├── scripts/
│   ├── openlane/             # config.json, pin_order.cfg, SDC & OpenLane/OpenROAD TCL scripts
│   └── klayout/              # def2gds.py, verilog2spice.py, fix_drc_vias.py, integrate_padframe.py
├── layout/                   # Signoff GDSII (OS0024_YosiML_05122026_V0.gds) & MD5 reports
└── reports/                  # Yosys synthesis log, OpenSTA/power, DRC/LVS, and simulation logs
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

### 2. Verify Signoff GDSII MD5 Checksum
```bash
cd layout && md5sum -c OS0024_YosiML_05122026_V0_md5.txt
```
Expected result: `OS0024_YosiML_05122026_V0.gds: OK` (`cc1da68a78b9f1042a514c0c719d0142`).

### 3. Open Signoff GDSII in KLayout
```bash
klayout layout/OS0024_YosiML_05122026_V0.gds
```

---

## Signoff Summary

| Metric | Value |
|---|---|
| Foundry / PDK | SCL 1.2 µm CMOS (`scl_c1d`, 2-Metal, 5.0 V) |
| Silicon No. / Top Cell | `OS0024` |
| Total Die Size | `5.0 × 5.0 mm` (`25.00 mm²`, `frame5mmx5mm`) |
| Synthesized Cells | `1,580` (`1,602` active incl. 22 CTS buffers; `281` FFs) |
| OpenSTA Setup / Hold Slack | `+37.33 ns` / `+1.60 ns` (`100 ns` period, WNS/TNS `0.00 ns`) |
| Total Core Power | `111 mW` @ `10 MHz` (`345 nW` leakage) |
| Core / Interactive DRC | `0` violations (`drc.lydrc` v1.1) |
| Full-Chip LVS | `PASS` — Netlists match |
| GDSII MD5 | `cc1da68a78b9f1042a514c0c719d0142` |

---

## Author & Acknowledgments

- **Designer**: **Niranjan R** — K.S. Rangasamy College of Technology (Academia, India)
- **Program**: eChipHub–SCL Inaugural MPW Shuttle Program-I (NIELIT / Semi-Conductor Laboratory)

## License

This project is licensed under the **MIT License** — see the [LICENSE](LICENSE) file for details.
