"""Integrate full-cavity yosiml_top core + OS0024 silicon number into SCL C1D 5mmx5mm padframe per eChipHub/MPW rules."""

import os
import re
import pya

PROJ = os.environ.get(
    "DESIGN_DIR",
    os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))),
)
PADFRAME_GDS = os.path.join(
    PROJ, "pdk_padframe/pad_frame_gds/frame5mmx5mm.gds"
)
IOPAD_GDS = os.path.join(
    PROJ, "pdk_padframe/klayout/gds/io_pad_c1d.gds"
)
SILICON_NO_GDS = os.environ.get(
    "SILICON_NO_GDS",
    "/home/niranjan-r/.gemini/antigravity/brain/b65b88e9-1b49-456e-8b4d-891c376e5a20/.user_uploaded/media_1796412128207_50a36fb0.gds",
)
if not os.path.isfile(SILICON_NO_GDS):
    SILICON_NO_GDS = "/home/niranjan-r/Downloads/OS0024.gds"

SILICON_NO = os.environ.get("SILICON_NO", "OS0024")
DESIGN_LABEL = os.environ.get("DESIGN_LABEL", "YosiML")
DATE_TAG = os.environ.get("DATE_TAG", "05122026")
VERSION_TAG = os.environ.get("VERSION_TAG", "V0")
OUT_BASE = f"{SILICON_NO}_{DESIGN_LABEL}_{DATE_TAG}_{VERSION_TAG}"

CORE_GDS = os.path.join(PROJ, "5_klayout/lvs_drc/yosiml_top.gds")
RT_DEF = os.path.join(PROJ, "runs/RUN/results/routing/yosiml_rt.def")
OUT_GDS = os.path.join(PROJ, f"5_klayout/lvs_drc/{OUT_BASE}.gds")
OUT_CDL = os.path.join(PROJ, f"5_klayout/lvs_drc/{OUT_BASE}.cdl")

# Silicon number block (270 x 60 um) placed 10um directly above OS_SCL_logo ((225,60)..(275,125))
SN_X = 60.00
SN_Y = 135.00

# Core (4390.2 x 4390.2 um) fills frame5mmx5mm cavity (304.9..4695.1) edge-to-edge
CORE_X = 304.90
CORE_Y = 304.90
CAVITY_MIN = 304.90
CAVITY_MAX = 4695.10

# 10 active signal pad assignments: pad_label -> (core_pin_name, spice_net, is_output_opad02)
SIGNAL_PADS = {
    "PAD3":  ("result_code[2]", "RESULT_CODE[2]", True),
    "PAD5":  ("result_code[1]", "RESULT_CODE[1]", True),
    "PAD7":  ("result_valid",   "RESULT_VALID",   True),
    "PAD9":  ("result_code[0]", "RESULT_CODE[0]", True),
    "PAD17": ("uart_tx",        "UART_TX",        True),
    "PAD27": ("framing_error",  "FRAMING_ERROR",  True),
    "PAD29": ("packet_error",   "PACKET_ERROR",   True),
    "PAD38": ("uart_rx",        "PAD38_OUT",      False),
    "PAD40": ("rst_n",          "PAD40_OUT",      False),
    "PAD42": ("clk",            "PAD42_OUT",      False),
}

CORNER_PVDD_PADS = {"PAD1", "PAD11", "PAD12", "PAD22", "PAD23", "PAD33", "PAD34", "PAD44"}


def um_box(x0, y0, x1, y1):
    """Create integer DBU Box from micron coordinates (1 nm DBU)."""
    lx0, lx1 = sorted((int(round(x0 * 1000)), int(round(x1 * 1000))))
    ly0, ly1 = sorted((int(round(y0 * 1000)), int(round(y1 * 1000))))
    return pya.Box(lx0, ly0, lx1, ly1)


def add_via_array(cell, v1_lyr, m1_lyr, m2_lyr, x0, y0, x1, y1, pitch=3.5):
    """Place a DRC-clean 1.5x1.5um via1 grid inside (x0, y0)..(x1, y1)."""
    if x1 - x0 < 2.5 or y1 - y0 < 2.5:
        return
    x = x0 + 1.5
    while x <= x1 - 1.5 + 1e-6:
        y = y0 + 1.5
        while y <= y1 - 1.5 + 1e-6:
            cell.shapes(v1_lyr).insert(um_box(x - 0.75, y - 0.75, x + 0.75, y + 0.75))
            cell.shapes(m1_lyr).insert(um_box(x - 1.25, y - 1.25, x + 1.25, y + 1.25))
            cell.shapes(m2_lyr).insert(um_box(x - 1.25, y - 1.25, x + 1.25, y + 1.25))
            y += pitch
        x += pitch


def add_via12(cell, v1_lyr, m1_lyr, m2_lyr, cx, cy):
    """Place a single standard 1.5x1.5um VIA12 with 2.5x2.5um M1/M2 pads."""
    cell.shapes(v1_lyr).insert(um_box(cx - 0.75, cy - 0.75, cx + 0.75, cy + 0.75))
    cell.shapes(m1_lyr).insert(um_box(cx - 1.25, cy - 1.25, cx + 1.25, cy + 1.25))
    cell.shapes(m2_lyr).insert(um_box(cx - 1.25, cy - 1.25, cx + 1.25, cy + 1.25))


def parse_def_geometry(def_path):
    """Extract global core signal pin locations and global followpin/ring coordinates from DEF."""
    txt = open(def_path).read()

    pins_sec = txt[txt.find("PINS "):txt.find("END PINS")]
    pins = {}
    for blk in pins_sec.split("\n    - ")[1:]:
        name = blk.split()[0]
        if name in ("VDD", "VSS"):
            continue
        m_lyr = re.search(r"LAYER (\S+)", blk)
        m_loc = re.search(r"(?:PLACED|FIXED) \( (-?\d+) (-?\d+) \)", blk)
        if m_lyr and m_loc:
            pins[name] = (
                m_lyr.group(1),
                CORE_X + int(m_loc.group(1)) / 1000.0,
                CORE_Y + int(m_loc.group(2)) / 1000.0,
            )

    sp = txt[txt.find("SPECIALNETS"):txt.find("END SPECIALNETS")]
    vdd_sec = sp[sp.find("- VDD"):sp.find("- VSS")]
    vss_sec = sp[sp.find("- VSS"):]

    vdd_fp = sorted(set(CORE_Y + int(y) / 1000.0 for _, y in re.findall(r"FOLLOWPIN \( (\d+) (\d+) \)", vdd_sec)))
    vss_fp = sorted(set(CORE_Y + int(y) / 1000.0 for _, y in re.findall(r"FOLLOWPIN \( (\d+) (\d+) \)", vss_sec)))

    def parse_rings(sec):
        rings = {"M1_H": [], "M2_V": []}
        for m in re.finditer(r"(\S+) (\d+) \+ SHAPE RING \( (\d+) (\d+) \) \( (\d+) (\d+) \)", sec):
            lyr, w = m.group(1), int(m.group(2)) / 1000.0
            x0, y0 = int(m.group(3)) / 1000.0, int(m.group(4)) / 1000.0
            x1, y1 = int(m.group(5)) / 1000.0, int(m.group(6)) / 1000.0
            if lyr == "metal1":
                rings["M1_H"].append((CORE_X + min(x0, x1) - w / 2, CORE_Y + y0 - w / 2, CORE_X + max(x0, x1) + w / 2, CORE_Y + y0 + w / 2))
            elif lyr == "metal2":
                rings["M2_V"].append((CORE_X + x0 - w / 2, CORE_Y + min(y0, y1) - w / 2, CORE_X + x0 + w / 2, CORE_Y + max(y0, y1) + w / 2))
        rings["M1_H"].sort(key=lambda r: r[1])
        rings["M2_V"].sort(key=lambda r: r[0])
        return rings

    return pins, vdd_fp, vss_fp, parse_rings(vdd_sec), parse_rings(vss_sec)


def best_pvss_y_band(tab_y0, tab_y1, all_fp_ys, half_h=7.0):
    """Pick a 2*half_h tall Y-band inside [tab_y0, tab_y1] farthest from all VDD/VSS followpins."""
    best_yc = None
    best_clr = -1.0
    yc = tab_y0 + half_h + 1.0
    while yc <= tab_y1 - half_h - 1.0 + 1e-6:
        clr = min(abs(yc - fy) - 4.5 - half_h for fy in all_fp_ys)
        if clr > best_clr:
            best_clr = clr
            best_yc = yc
        yc += 0.5
    assert best_yc is not None and best_clr >= 8.0, f"Followpin clearance too small: {best_clr} in [{tab_y0},{tab_y1}]"
    return best_yc - half_h, best_yc + half_h


def insert_vias_inside_region(cell, v1_lyr, m1_lyr, m2_lyr, reg, existing_v1_keepout, x0, y0, x1, y1, pitch=4.0):
    """Place VIA12 inside `reg` clipped to [x0..x1, y0..y1] while avoiding all existing vias."""
    safe = ((reg & pya.Region(um_box(x0, y0, x1, y1))) - existing_v1_keepout).sized(-1250)
    for poly in safe.each():
        b = poly.bbox()
        bx0, by0 = b.left / 1000.0, b.bottom / 1000.0
        bx1, by1 = b.right / 1000.0, b.top / 1000.0
        x = bx0
        while x <= bx1 + 1e-6:
            y = by0
            while y <= by1 + 1e-6:
                if poly.inside(pya.Point(int(round(x * 1000)), int(round(y * 1000)))):
                    add_via12(cell, v1_lyr, m1_lyr, m2_lyr, x, y)
                y += pitch
            x += pitch


def build():
    core_pins, vdd_fp, vss_fp, vdd_rings, vss_rings = parse_def_geometry(RT_DEF)
    all_fp_ys = vdd_fp + vss_fp

    vdd_south, vdd_north = vdd_rings["M1_H"][0], vdd_rings["M1_H"][-1]
    vdd_west,  vdd_east  = vdd_rings["M2_V"][0], vdd_rings["M2_V"][-1]
    vss_south, vss_north = vss_rings["M1_H"][0], vss_rings["M1_H"][-1]
    vss_west,  vss_east  = vss_rings["M2_V"][0], vss_rings["M2_V"][-1]

    ly = pya.Layout()
    ly.dbu = 0.001
    ly.read(PADFRAME_GDS)
    pf_top = ly.cell("frame5mmx5mm")
    assert pf_top is not None, "frame5mmx5mm top cell not found"

    io_ly = pya.Layout()
    io_ly.read(IOPAD_GDS)
    for cname in ("OPAD02", "PVDD01", "PVSS01"):
        if ly.cell(cname) is None:
            src = io_ly.cell(cname)
            assert src is not None, f"{cname} not found in io_pad_c1d.gds"
            ly.create_cell(cname).copy_tree(src)

    cell_opad02 = ly.cell("OPAD02")
    cell_pvdd01 = ly.cell("PVDD01")
    cell_pvss01 = ly.cell("PVSS01")

    l10_7 = ly.layer(10, 7)

    # Identify all 44 PAD* texts and map each pad instance
    pad_texts = []
    for s in pf_top.shapes(l10_7).each():
        if s.is_text() and not s.text.string.endswith("_OUT") and s.text.string.startswith("PAD"):
            pad_texts.append(s)

    unused_noncorner = []
    pad_inst_by_name = {}
    pwr_insts = []
    for inst in pf_top.each_inst():
        cn = inst.cell.name
        if cn == "OS_SCL_logo":
            continue
        bb = pya.DBox(inst.bbox().left / 1000.0, inst.bbox().bottom / 1000.0, inst.bbox().right / 1000.0, inst.bbox().top / 1000.0)
        matched = [s for s in pad_texts if bb.contains(pya.DPoint(s.text.x / 1000.0, s.text.y / 1000.0))]
        if matched:
            pname = matched[0].text.string
            pad_inst_by_name[pname] = (inst, bb, matched[0])
            if pname not in SIGNAL_PADS and pname not in CORNER_PVDD_PADS:
                unused_noncorner.append((int(pname[3:]), pname))
        elif cn in ("PVDD01", "PVSS01"):
            pwr_insts.append((cn, inst))

    unused_noncorner.sort()
    cdl_idx_roles = {}
    strip_boxes = []
    all_pvdd = []
    all_pvss = []

    for idx_num in range(1, 45):
        pname = f"PAD{idx_num}"
        inst, bb, _ = pad_inst_by_name[pname]
        if pname in SIGNAL_PADS:
            _, net_name, is_opad = SIGNAL_PADS[pname]
            if is_opad:
                inst.cell = cell_opad02
                cdl_idx_roles[idx_num] = f"x{idx_num} VSS {pname} {net_name} VDD OPAD02"
            else:
                cdl_idx_roles[idx_num] = f"x{idx_num} VSS {pname} {net_name} VDD IPAD00"
        else:
            strip_boxes.append(bb)
            if pname in CORNER_PVDD_PADS:
                role = "PVDD01"
            else:
                pos = [p[1] for p in unused_noncorner].index(pname)
                role = "PVDD01" if (pos % 5 in (1, 3)) else "PVSS01"
            if role == "PVDD01":
                inst.cell = cell_pvdd01
                all_pvdd.append(inst)
                cdl_idx_roles[idx_num] = f"x{idx_num} VDD VSS PVDD01"
            else:
                inst.cell = cell_pvss01
                all_pvss.append(inst)
                cdl_idx_roles[idx_num] = f"x{idx_num} VSS VDD PVSS01"

    for cn, inst in pwr_insts:
        if cn == "PVDD01":
            all_pvdd.append(inst)
        else:
            all_pvss.append(inst)

    # Strip stale PAD* / PAD*_OUT labels on converted power pads
    for s in list(pf_top.shapes(l10_7).each()):
        if not s.is_text():
            continue
        pt = pya.DPoint(s.text.x / 1000.0, s.text.y / 1000.0)
        if s.text.string.endswith("_OUT"):
            parent_pad = s.text.string[:-4]
            if parent_pad not in SIGNAL_PADS:
                s.delete()
        elif any(b.contains(pt) for b in strip_boxes):
            s.delete()

    print(f"Pad configuration: {len(SIGNAL_PADS)} signal + {len(all_pvdd)} PVDD01 + {len(all_pvss)} PVSS01 = {len(SIGNAL_PADS)+len(all_pvdd)+len(all_pvss)}/52 pads.")

    core_ly = pya.Layout()
    core_ly.read(CORE_GDS)
    src_core = core_ly.cell("yosiml_top")
    assert src_core is not None, "yosiml_top not found in CORE_GDS"
    dst_core = ly.create_cell("yosiml_top")
    dst_core.copy_tree(src_core)

    # Import OS0024 silicon number block as OS0024_SN so top cell strictly uses SILICON_NO ("OS0024")
    sn_ly = pya.Layout()
    sn_ly.read(SILICON_NO_GDS)
    src_sn = sn_ly.cell(SILICON_NO)
    assert src_sn is not None, f"{SILICON_NO} cell not found in {SILICON_NO_GDS}"
    sn_cell = ly.create_cell(f"{SILICON_NO}_SN")
    sn_cell.copy_tree(src_sn)

    top = ly.create_cell(SILICON_NO)
    top.insert(pya.CellInstArray(pf_top.cell_index(), pya.Trans(0, 0)))
    core_trans = pya.Trans(int(round(CORE_X * 1000)), int(round(CORE_Y * 1000)))
    top.insert(pya.CellInstArray(dst_core.cell_index(), core_trans))
    top.insert(pya.CellInstArray(sn_cell.cell_index(), pya.Trans(int(round(SN_X * 1000)), int(round(SN_Y * 1000)))))

    m1 = ly.layer(8, 0)
    v1 = ly.layer(9, 0)
    m2 = ly.layer(10, 0)

    non_vdd_m1 = pya.Region()
    non_vdd_m2 = pya.Region()

    # ------------------------------------------------------------------
    # 1. Connect ALL PVSS01 pads radially to inner VSS core rings
    # ------------------------------------------------------------------
    for inst in all_pvss:
        t = inst.dcplx_trans
        ang = int(round(t.angle)) % 360
        mir = t.is_mirror()
        if ang == 0 and mir:  # South: M2 over VDD M1 -> VIA12 on VSS M1 ring
            b = t * pya.DBox(30.25, 0.0, 91.55, 90.70)
            x0, x1 = b.left + 8.0, b.right - 8.0
            rbox = um_box(x0, b.top - 10.0, x1, vss_south[3])
            top.shapes(m2).insert(rbox)
            add_via_array(top, v1, m1, m2, x0 + 0.5, vss_south[1] + 1.0, x1 - 0.5, vss_south[3] - 1.0)
            non_vdd_m2.insert(um_box(b.left, b.bottom, b.right, vss_south[3]))
        elif ang == 0 and not mir:  # North: M2 over VDD M1 -> VIA12 on VSS M1 ring
            b = t * pya.DBox(30.25, 0.0, 91.55, 90.70)
            x0, x1 = b.left + 8.0, b.right - 8.0
            rbox = um_box(x0, vss_north[1], x1, b.bottom + 10.0)
            top.shapes(m2).insert(rbox)
            add_via_array(top, v1, m1, m2, x0 + 0.5, vss_north[1] + 1.0, x1 - 0.5, vss_north[3] - 1.0)
            non_vdd_m2.insert(um_box(b.left, vss_north[1], b.right, b.top))
        elif ang == 90 and not mir:  # West: VIA12 in 304.9..vdd_west[0] -> M1 under VDD M2 -> VIA12 on VSS M2
            b = t * pya.DBox(30.25, 0.0, 91.55, 50.0)
            y0, y1 = best_pvss_y_band(b.bottom, b.top, all_fp_ys, half_h=7.0)
            vx0, vx1 = CAVITY_MIN + 2.5, vdd_west[0] - 2.6
            m2b = um_box(b.right - 10.0, y0, vx1 + 0.5, y1)
            m1b = um_box(vx0 - 0.5, y0, vss_west[2], y1)
            top.shapes(m2).insert(m2b)
            add_via_array(top, v1, m1, m2, vx0, y0 + 0.5, vx1, y1 - 0.5)
            top.shapes(m1).insert(m1b)
            add_via_array(top, v1, m1, m2, vss_west[0] + 1.0, y0 + 0.5, vss_west[2] - 1.0, y1 - 0.5)
            non_vdd_m1.insert(m1b)
            non_vdd_m2.insert(um_box(b.left, b.bottom, vx1 + 0.5, b.top))
        elif ang == 90 and mir:  # East: VIA12 in vdd_east[2]..4695.1 -> M1 under VDD M2 -> VIA12 on VSS M2
            b = t * pya.DBox(30.25, 0.0, 91.55, 50.0)
            y0, y1 = best_pvss_y_band(b.bottom, b.top, all_fp_ys, half_h=7.0)
            vx0, vx1 = vdd_east[2] + 2.6, CAVITY_MAX - 2.5
            m2b = um_box(vx0 - 0.5, y0, b.left + 10.0, y1)
            m1b = um_box(vss_east[0], y0, vx1 + 0.5, y1)
            top.shapes(m2).insert(m2b)
            add_via_array(top, v1, m1, m2, vx0, y0 + 0.5, vx1, y1 - 0.5)
            top.shapes(m1).insert(m1b)
            add_via_array(top, v1, m1, m2, vss_east[0] + 1.0, y0 + 0.5, vss_east[2] - 1.0, y1 - 0.5)
            non_vdd_m1.insert(m1b)
            non_vdd_m2.insert(um_box(vx0 - 0.5, b.bottom, b.right, b.top))

    # ------------------------------------------------------------------
    # 2. Connect ALL 10 active signal pads straight to aligned core pins
    # ------------------------------------------------------------------
    for pname, (core_pin, _, is_opad) in SIGNAL_PADS.items():
        inst, _, _ = pad_inst_by_name[pname]
        t = inst.dcplx_trans
        _, cx, cy = core_pins[core_pin]
        if is_opad:
            pb = t * pya.DBox(181.45, -4.20, 183.95, 21.75)
        else:
            pb = t * pya.DBox(168.85, 0.00, 171.35, 99.85)
        px = 0.5 * (pb.left + pb.right)
        py = 0.5 * (pb.bottom + pb.top)

        ang = int(round(t.angle)) % 360
        mir = t.is_mirror()
        if ang == 0 and mir:  # South: flat M2 bar connecting core M2 pin directly to OPAD02 IN1
            xm0, xm1 = min(cx, px) - 1.25, max(cx, px) + 1.25
            ym0, ym1 = pb.bottom + 5.0, max(pb.top, cy + 1.25)
            sb = um_box(xm0, ym0, xm1, ym1)
            top.shapes(m2).insert(sb)
            non_vdd_m2.insert(sb)
        elif ang == 0 and not mir:  # North: flat M2 bar connecting core M2 pin directly to OPAD02 IN1
            xm0, xm1 = min(cx, px) - 1.25, max(cx, px) + 1.25
            ym0, ym1 = min(pb.bottom, cy - 1.25), pb.top - 5.0
            sb = um_box(xm0, ym0, xm1, ym1)
            top.shapes(m2).insert(sb)
            non_vdd_m2.insert(sb)
        elif ang == 90 and not mir:  # West: M2 OUT1 -> flat M2 to VIA12 at (cx, cy) on M1 core pin
            ym0, ym1 = min(py, cy) - 1.25, max(py, cy) + 1.25
            sb = um_box(pb.right - 5.0, ym0, cx + 1.25, ym1)
            top.shapes(m2).insert(sb)
            add_via12(top, v1, m1, m2, cx, cy)
            non_vdd_m1.insert(um_box(cx - 2.0, cy - 2.0, cx + 2.0, cy + 2.0))
            non_vdd_m2.insert(sb)
        elif ang == 90 and mir:  # East: M1 core pin -> VIA12 at (cx, cy) -> flat M2 bar to OPAD02 IN1
            ym0, ym1 = min(py, cy) - 1.25, max(py, cy) + 1.25
            add_via12(top, v1, m1, m2, cx, cy)
            sb = um_box(cx - 1.25, ym0, pb.left + 5.0, ym1)
            top.shapes(m2).insert(sb)
            non_vdd_m1.insert(um_box(cx - 2.0, cy - 2.0, cx + 2.0, cy + 2.0))
            non_vdd_m2.insert(sb)

    # ------------------------------------------------------------------
    # 3. Collect ALL non-VDD Metal1/Metal2 shapes inside core & padframe for automatic keepout
    # ------------------------------------------------------------------
    core_m1_all = pya.Region(dst_core.begin_shapes_rec(m1)).transformed(core_trans)
    core_m2_all = pya.Region(dst_core.begin_shapes_rec(m2)).transformed(core_trans)

    known_core_vdd_m1 = pya.Region()
    known_core_vdd_m1.insert(um_box(*vdd_south))
    known_core_vdd_m1.insert(um_box(*vdd_north))
    for fy in vdd_fp:
        known_core_vdd_m1.insert(um_box(vdd_west[0], fy - 4.6, vdd_east[2], fy + 4.6))

    known_core_vdd_m2 = pya.Region()
    known_core_vdd_m2.insert(um_box(*vdd_west))
    known_core_vdd_m2.insert(um_box(*vdd_east))

    non_vdd_m1 |= (core_m1_all - known_core_vdd_m1)
    non_vdd_m2 |= (core_m2_all - known_core_vdd_m2)

    # Include non-PVDD01 padframe Metal2 shapes (e.g., OPAD02 IN1, PVSS01 VSS, IPAD00 OUT1) near cavity edge
    for inst in pf_top.each_inst():
        if inst.cell.name != "PVDD01":
            non_vdd_m2 |= pya.Region(inst.cell.begin_shapes_rec(m2)).transformed(inst.trans)

    # ------------------------------------------------------------------
    # 4. Build Zero-Gap VDD M1 & M2 Aprons fused edge-to-edge into frame5mmx5mm
    # ------------------------------------------------------------------
    # Ideal outer apron spans from inside frame5mmx5mm VDD edge (295..4705 M1, 304.9..4695.1 M2)
    # straight into our outer VDD PDN rings (vdd_west..vdd_east, vdd_south..vdd_north)
    core_interior = pya.Region(um_box(vdd_west[2], vdd_south[3], vdd_east[0], vdd_north[1]))

    ideal_vdd_m1 = pya.Region(um_box(CAVITY_MIN - 5.0, CAVITY_MIN - 5.0, CAVITY_MAX + 5.0, CAVITY_MAX + 5.0)) - core_interior
    # Keep 3.5um clearance around all non-VDD M1 shapes; smooth away <3.0um slivers/notches
    vdd_apron_m1 = (ideal_vdd_m1 - non_vdd_m1.sized(3500)).sized(-1500).sized(1500)
    # Clip strictly outside core_interior + keep minimum ring overlap clean
    vdd_apron_m1 = vdd_apron_m1 - core_interior
    top.shapes(m1).insert(vdd_apron_m1)

    ideal_vdd_m2 = pya.Region(um_box(CAVITY_MIN, CAVITY_MIN, CAVITY_MAX, CAVITY_MAX)) - core_interior
    # Re-include PVDD01 M2 pad inner overlap on all 4 sides cleanly
    for inst in all_pvdd:
        t = inst.dcplx_trans
        ang = int(round(t.angle)) % 360
        mir = t.is_mirror()
        if ang == 0 and mir:
            b = t * pya.DBox(12.90, 0.35, 113.00, 50.0)
            ideal_vdd_m2.insert(um_box(b.left, b.bottom, b.right, vdd_south[3]))
        elif ang == 0 and not mir:
            b = t * pya.DBox(12.90, 0.35, 113.00, 50.0)
            ideal_vdd_m2.insert(um_box(b.left, vdd_north[1], b.right, b.top))
        elif ang == 90 and not mir:
            b = t * pya.DBox(12.90, 0.35, 113.00, 50.0)
            ideal_vdd_m2.insert(um_box(b.left, b.bottom, vdd_west[2], b.top))
        elif ang == 90 and mir:
            b = t * pya.DBox(12.90, 0.35, 113.00, 50.0)
            ideal_vdd_m2.insert(um_box(vdd_east[0], b.bottom, b.right, b.top))

    vdd_apron_m2 = (ideal_vdd_m2 - non_vdd_m2.sized(3500)).sized(-1500).sized(1500) - core_interior
    top.shapes(m2).insert(vdd_apron_m2)

    # Stitch VDD M1 & M2 aprons solidly together without touching existing PDN/pad vias
    existing_v1 = (
        pya.Region(dst_core.begin_shapes_rec(v1)).transformed(core_trans)
        | pya.Region(pf_top.begin_shapes_rec(v1))
        | pya.Region(top.shapes(v1))
    ).sized(2500)
    overlap_vdd = vdd_apron_m1 & vdd_apron_m2
    insert_vias_inside_region(top, v1, m1, m2, overlap_vdd, existing_v1, vdd_west[0], vdd_south[1], vdd_west[2], vdd_north[3], pitch=4.0)
    insert_vias_inside_region(top, v1, m1, m2, overlap_vdd, existing_v1, vdd_east[0], vdd_south[1], vdd_east[2], vdd_north[3], pitch=4.0)
    insert_vias_inside_region(top, v1, m1, m2, overlap_vdd, existing_v1, vdd_west[2], vdd_south[1], vdd_east[0], vdd_south[3], pitch=5.0)
    insert_vias_inside_region(top, v1, m1, m2, overlap_vdd, existing_v1, vdd_west[2], vdd_north[1], vdd_east[0], vdd_north[3], pitch=5.0)

    ly.write(OUT_GDS)
    print(f"Wrote {OUT_GDS} (top cell: {SILICON_NO}, silicon number {SILICON_NO}_SN at ({SN_X}, {SN_Y}))")

    # Write matching top-level CDL (.SUBCKT <SILICON_NO>)
    cdl = [
        f"* Full-Chip Tapeout CDL for {DESIGN_LABEL} ({SILICON_NO}) in SCL 1.2um C1D (all 52 pads connected)",
        ".INCLUDE yosiml_top.cdl",
        "",
        f".SUBCKT {SILICON_NO} PAD3 PAD5 PAD7 PAD9 PAD17 PAD27 PAD29 PAD38 PAD40 PAD42 VDD VSS",
        "",
    ]
    for i in range(1, 45):
        cdl.append(cdl_idx_roles[i])
    cdl.extend([
        "",
        "x45 VDD VSS PVDD01",
        "x46 VSS VDD PVSS01",
        "x47 VDD VSS PVDD01",
        "x48 VSS VDD PVSS01",
        "x49 VDD VSS PVDD01",
        "x50 VSS VDD PVSS01",
        "x51 VDD VSS PVDD01",
        "x52 VSS VDD PVSS01",
        "",
        "XCORE VDD VSS PAD42_OUT FRAMING_ERROR PACKET_ERROR RESULT_VALID PAD40_OUT PAD38_OUT UART_TX RESULT_CODE[0] RESULT_CODE[1] RESULT_CODE[2] YOSIML_TOP",
        "",
        f".ENDS {SILICON_NO}",
        "",
    ])
    open(OUT_CDL, "w").write("\n".join(cdl))
    print(f"Wrote {OUT_CDL}")

    # Provide <SILICON_NO>.cdl symlink alongside OUT_CDL so KLayout GUI LVS (Tools -> LVS)
    # automatically resolves schematic("#{source.cell_name}.cdl") without manual -rd schematic1.
    gui_cdl = os.path.join(os.path.dirname(OUT_CDL), f"{SILICON_NO}.cdl")
    if os.path.abspath(gui_cdl) != os.path.abspath(OUT_CDL):
        if os.path.islink(gui_cdl) or os.path.exists(gui_cdl):
            os.remove(gui_cdl)
        os.symlink(os.path.basename(OUT_CDL), gui_cdl)
        print(f"Linked {gui_cdl} -> {os.path.basename(OUT_CDL)}")


if __name__ == "__main__":
    build()
