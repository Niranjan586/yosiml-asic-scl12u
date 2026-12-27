"""Relocate FEOL-violating VIA12 drops in routed DEF to DRC-clean positions with valid M1/M2 bridges."""

import os
import re
import xml.etree.ElementTree as ET
import pya

PROJ = os.environ.get(
    "DESIGN_DIR",
    os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))),
)
RT_DEF = os.path.join(PROJ, "runs/RUN/results/routing/yosiml_rt.def")
CORE_GDS = os.path.join(PROJ, "5_klayout/lvs_drc/yosiml_top.gds")
CORE_DRC = os.path.join(PROJ, "5_klayout/lvs_drc/yosiml_top_drc.txt")


def find_bad_vias(core_gds, core_drc):
    """Identify unique VIA_VIA12 DBU centers overlapping items in yosiml_top_drc.txt."""
    tree = ET.parse(core_drc)
    ly = pya.Layout()
    ly.read(core_gds)
    top = ly.cell("yosiml_top")
    dbu = ly.dbu

    drc_boxes = []
    for it in tree.findall("./items/item"):
        vtxt = ET.tostring(it.find("values"), encoding="unicode")
        pts = [(float(x), float(y)) for x, y in re.findall(r"([-+]?\d+(?:\.\d+)?),([-+]?\d+(?:\.\d+)?)", vtxt)]
        if pts:
            xs, ys = [p[0] for p in pts], [p[1] for p in pts]
            drc_boxes.append((min(xs), min(ys), max(xs), max(ys)))

    vias = []
    for inst in top.each_inst():
        if inst.cell.name == "VIA_VIA12":
            b = inst.bbox()
            vias.append((int(round(0.5 * (b.left + b.right))), int(round(0.5 * (b.bottom + b.top))), b))

    bad_vias = []
    seen = set()
    for x0, y0, x1, y1 in drc_boxes:
        for vx, vy, b in vias:
            bx0, by0, bx1, by1 = b.left * dbu, b.bottom * dbu, b.right * dbu, b.top * dbu
            if not (x1 < bx0 - 0.5 or x0 > bx1 + 0.5 or y1 < by0 - 0.5 or y0 > by1 + 0.5):
                if (vx, vy) not in seen:
                    seen.add((vx, vy))
                    bad_vias.append((vx, vy))
    return ly, top, bad_vias


def ortho_segments(x0, y0, cx, cy, x1, y1):
    """Convert 0/1-bend Manhattan path to non-degenerate (xA, yA, xB, yB) segments."""
    segs = []
    for a, b, c, d in ((x0, y0, cx, cy), (cx, cy, x1, y1)):
        if (a, b) != (c, d):
            segs.append((a, b, c, d))
    return segs


def main():
    ly, top, bad_vias = find_bad_vias(CORE_GDS, CORE_DRC)
    print(f"Failing VIA_VIA12 count: {len(bad_vias)}", flush=True)

    poly = pya.Region(top.begin_shapes_rec(ly.find_layer(4, 0)))
    cont = pya.Region(top.begin_shapes_rec(ly.find_layer(7, 0)))
    diff = pya.Region(top.begin_shapes_rec(ly.find_layer(2, 0)))
    m1_all = pya.Region(top.begin_shapes_rec(ly.find_layer(8, 0)))
    m2_all = pya.Region(top.begin_shapes_rec(ly.find_layer(10, 0)))
    v1_all = pya.Region(top.begin_shapes_rec(ly.find_layer(9, 0)))

    # Index DEF NETS section cleanly (keep \nEND NETS separated)
    def_txt = open(RT_DEF).read()
    nets_start = def_txt.find("NETS ")
    nets_end = def_txt.find("\nEND NETS", nets_start)
    nets_body = def_txt[nets_start:nets_end]

    extra_m1 = pya.Region()
    extra_m2 = pya.Region()
    extra_v1 = pya.Region()

    moves = {}  # (vx, vy) -> (nx, ny, m1_segs, m2_segs)
    for vx, vy in bad_vias:
        found = None
        for rad in (14000, 40000):
            w = pya.Region(pya.Box(vx - rad - 6000, vy - rad - 6000, vx + rad + 6000, vy + rad + 6000))
            sw = pya.Region(pya.Box(vx - rad, vy - rad, vx + rad, vy + rad))

            lm1 = ((m1_all & w) | (extra_m1 & w)).merged()
            lm2 = ((m2_all & w) | (extra_m2 & w)).merged()
            lv1 = ((v1_all & w) | (extra_v1 & w)) - pya.Region(pya.Box(vx - 750, vy - 750, vx + 750, vy + 750))
            lp = poly & w
            lc = cont & w
            ld = diff & w

            pt = pya.Region(pya.Box(vx - 100, vy - 100, vx + 100, vy + 100))
            my_m1 = lm1.interacting(pt)
            my_m2 = lm2.interacting(pt)
            other_m1 = lm1 - my_m1
            other_m2 = lm2 - my_m2

            # Exterior Poly 1.2um separation allows vias strictly enclosed inside poly;
            # strict '<' DRC comparisons (1.2um poly, 1.5um cont/v1/m1, 1.7um m2) allow boundary equality (-1nm).
            loc_feol = (lp.sized(1949) - lp.sized(-750)) | lc.sized(2249) | (ld.sized(750) - ld.sized(-750))
            loc_v1_f = lv1.sized(2249)
            loc_m1_f = other_m1.sized(1499)
            loc_m2_f = other_m2.sized(1699)

            safe_m1 = (my_m1.sized(-1249) & sw) | (sw - loc_m1_f.sized(1249))
            safe_m2 = (my_m2.sized(-1249) & sw) | (sw - loc_m2_f.sized(1249))
            safe_centers = (safe_m1 & safe_m2) - loc_feol - loc_v1_f

            cands = []
            step = 200 if rad == 14000 else 500
            for p in safe_centers.each():
                b = p.bbox()
                xs = sorted(set(list(range(b.left, b.right + 1, step)) + [b.left, b.right, (b.left + b.right) // 2]))
                ys = sorted(set(list(range(b.bottom, b.top + 1, step)) + [b.bottom, b.top, (b.bottom + b.top) // 2]))
                for x in xs:
                    for y in ys:
                        x5 = int(round(x / 5.0)) * 5
                        y5 = int(round(y / 5.0)) * 5
                        if (x5, y5) != (vx, vy) and p.inside(pya.Point(x5, y5)):
                            cands.append(((x5 - vx) ** 2 + (y5 - vy) ** 2, x5, y5))
            cands.sort()

            def get_starts(reg, hw_req):
                st = [(vx, vy)]
                for mp in (reg & sw).sized(-hw_req).each():
                    mb = mp.bbox()
                    xs = sorted(set(list(range(mb.left, mb.right + 1, 1000)) + [mb.left, mb.right, (mb.left + mb.right) // 2]))
                    ys = sorted(set(list(range(mb.bottom, mb.top + 1, 1000)) + [mb.bottom, mb.top, (mb.bottom + mb.top) // 2]))
                    for sx in xs:
                        for sy in ys:
                            sx5 = int(round(sx / 5.0)) * 5
                            sy5 = int(round(sy / 5.0)) * 5
                            if mp.inside(pya.Point(sx5, sy5)):
                                st.append((sx5, sy5))
                return st

            m1_starts = get_starts(my_m1, 1195)
            m2_starts = get_starts(my_m2, 1245)

            def connect_ok(starts, existing_reg, loc_forbid, x1, y1, hw):
                pad = pya.Region(pya.Box(x1 - 1250, y1 - 1250, x1 + 1250, y1 + 1250))
                if (pad - existing_reg).is_empty():
                    # If shifting inside existing_reg, also bridge from (vx, vy) if contained in existing_reg
                    # so DEF wire endpoints at (vx, vy) stay connected even when old VIA12 pad moves
                    r0 = pya.Region()
                    r0.insert(pya.Box(min(vx, x1) - hw, min(vy, y1) - hw, max(vx, x1) + hw, max(vy, y1) + hw))
                    if (r0 - existing_reg).is_empty():
                        return pya.Region(), ortho_segments(vx, vy, x1, vy, x1, y1)
                    return pya.Region(), []
                for sx, sy in starts:
                    for cx, cy in ((x1, sy), (sx, y1)):
                        r = pya.Region()
                        r.insert(pya.Box(min(sx, cx) - hw, min(sy, cy) - hw, max(sx, cx) + hw, max(sy, cy) + hw))
                        r.insert(pya.Box(min(cx, x1) - hw, min(cy, y1) - hw, max(cx, x1) + hw, max(cy, y1) + hw))
                        if ((r - existing_reg) & loc_forbid).is_empty():
                            return (r | pad), ortho_segments(sx, sy, cx, cy, x1, y1)
                return None, None

            for _, nx, ny in cands[:1200]:
                rm1, m1_segs = connect_ok(m1_starts, my_m1, loc_m1_f, nx, ny, 1200)
                if rm1 is None:
                    continue
                rm2, m2_segs = connect_ok(m2_starts, my_m2, loc_m2_f, nx, ny, 1250)
                if rm2 is None:
                    continue
                found = (nx, ny, rm1, rm2, m1_segs, m2_segs)
                break
            if found:
                break

        if found:
            nx, ny, add_m1, add_m2, m1_segs, m2_segs = found
            extra_m1 |= add_m1
            extra_m2 |= add_m2
            extra_v1.insert(pya.Box(nx - 750, ny - 750, nx + 750, ny + 750))
            moves[(vx, vy)] = (nx, ny, m1_segs, m2_segs)

    print(f"Relocated {len(moves)}/{len(bad_vias)} VIA12 instances cleanly.", flush=True)

    # Rewrite NETS section in DEF
    blocks = nets_body.split("\n    - ")
    new_blocks = [blocks[0]]
    moved_in_def = 0
    for blk in blocks[1:]:
        add_lines = []
        out_lines = []
        for ln in blk.splitlines():
            m = re.match(r"^(\s+NEW metal1 \(\s*)(\d+)(\s+)(\d+)(\s*\) VIA12)(\s*;?\s*)$", ln)
            if m:
                vx, vy = int(m.group(2)), int(m.group(4))
                if (vx, vy) in moves:
                    nx, ny, m1_segs, m2_segs = moves[(vx, vy)]
                    moved_in_def += 1
                    ln = f"{m.group(1)}{nx}{m.group(3)}{ny}{m.group(5)}{m.group(6)}"
                    for a, b, c, d in m1_segs:
                        add_lines.append(f"      NEW metal1 ( {a} {b} ) ( {c} {d} )")
                    for a, b, c, d in m2_segs:
                        add_lines.append(f"      NEW metal2 ( {a} {b} ) ( {c} {d} )")
            out_lines.append(ln)
        if add_lines:
            if out_lines[-1].strip() == ";":
                out_lines = out_lines[:-1] + add_lines + [out_lines[-1]]
            else:
                last = out_lines[-1].rstrip()
                assert last.endswith(";"), f"Unexpected net end: {last}"
                out_lines[-1] = last[:-1].rstrip()
                out_lines.extend(add_lines)
                out_lines[-1] = out_lines[-1] + " ;"
        new_blocks.append("\n".join(out_lines))

    new_nets = "\n    - ".join(new_blocks)
    open(RT_DEF, "w").write(def_txt[:nets_start] + new_nets + def_txt[nets_end:])
    print(f"Updated {RT_DEF} ({moved_in_def} VIA12 locations rewritten).")


if __name__ == "__main__":
    main()
