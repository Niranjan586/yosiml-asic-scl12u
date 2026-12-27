# Changelog

## v1.0.0-signoff (2026-12-05)
- Completed full RTL-to-GDSII implementation of `yosiml_top` on the SCL 1.2 µm CMOS open-source PDK (`scl_c1d`, `frame5mmx5mm` 52-pad frame).
- Integrated official SCL Silicon Number `OS0024` (`OS0024_SN`) at `(60.0, 135.0) µm` above `OS_SCL_logo` with top cell `OS0024`.
- Verified `0` core DRC violations (`yosiml_top_drc.txt`), `0` interactive KLayout DRC markers (`scl_drc.txt`), and clean full-chip LVS match (`OS0024` vs `OS0024.cdl`).
- Passed 16 pre-layout RTL testbenches, 5/5 gate-level checks, and 5/5 post-layout max-corner SDF checks.
- Added final tape-out GDSII (`OS0024_YosiML_05122026_V0.gds`), MD5 report, OpenRCX/OpenSTA signoff reports, and presentation deck.
