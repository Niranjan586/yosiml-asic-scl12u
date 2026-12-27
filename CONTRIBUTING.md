# Contributing

Contributions, documentation improvements, and additional testbenches are welcome.

1. Fork the repository and create a feature branch (`git checkout -b feat/my-change`).
2. Run the Icarus Verilog simulation and GDSII MD5 checks before opening a pull request:
   ```bash
   mkdir -p /tmp/yosiml_sim/sim
   iverilog -g2001 -o /tmp/yosiml_sim/yosiml_top.vvp rtl/*.v tb/prelayout/yosiml_top_tb.v
   cd /tmp/yosiml_sim && vvp yosiml_top.vvp
   ```
3. Open a pull request using the repository PR template.
