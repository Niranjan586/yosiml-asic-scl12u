import os
import sys
import pya

def split_list(value):
    if not value:
        return []
    for sep in (",", ";"):
        value = value.replace(sep, " ")
    return [v.strip() for v in value.split() if v.strip()]

def get_var(name, default=""):
    return globals().get(name, default)

def die(msg):
    sys.stderr.write("ERROR: " + msg + "\n")
    sys.exit(1)

def check_files_exist(paths, label):
    missing = [p for p in paths if p and not os.path.isfile(p)]
    if missing:
        die(f"{label} not found:\n  " + "\n  ".join(missing))

PDK_ROOT = os.environ.get("PDK_ROOT", "/home/niranjan-r/YosiML/OpenLane_PDK_overlay")
PDK = os.environ.get("PDK", "sclc1d")
LIB = "digital_c1d"

in_def = get_var("in_def", "")
if not in_def:
    die("you must pass -rd in_def=<path/to/design.def>")

default_tech_lef = f"{PDK_ROOT}/{PDK}/libs.ref/{LIB}/lef/tech_c1d.lef"
default_cell_lefs = ",".join([
    f"{PDK_ROOT}/{PDK}/libs.ref/{LIB}/lef/core_c1d.lef",
    f"{PDK_ROOT}/{PDK}/libs.ref/{LIB}/lef/io_c1d.lef",
    f"{PDK_ROOT}/{PDK}/libs.ref/{LIB}/lef/corner_c1d.lef",
])
default_in_gds = ",".join([
    f"{PDK_ROOT}/{PDK}/libs.ref/{LIB}/gds/core_c1d.gds",
    f"{PDK_ROOT}/{PDK}/libs.ref/{LIB}/gds/io_c1d.gds",
])
default_layer_map = f"{PDK_ROOT}/{PDK}/libs.tech/klayout/tech/scl_c1d.map"
default_out_gds = os.path.splitext(in_def)[0] + ".gds"

tech_lef = get_var("tech_lef", default_tech_lef)
cell_lefs = split_list(get_var("cell_lefs", default_cell_lefs))
in_gds_list = split_list(get_var("in_gds", default_in_gds))
layer_map = get_var("layer_map", default_layer_map)
out_gds = get_var("out_gds", default_out_gds)

check_files_exist([in_def], "DEF file")
check_files_exist([tech_lef], "Technology LEF")
check_files_exist(cell_lefs, "Cell LEF file")
check_files_exist(in_gds_list, "Cell GDS file")

out_dir = os.path.dirname(os.path.abspath(out_gds))
if out_dir and not os.path.isdir(out_dir):
    os.makedirs(out_dir)

config = pya.LEFDEFReaderConfiguration()
config.read_lef_with_def = False
config.lef_files = [tech_lef] + cell_lefs
config.macro_resolution_mode = 2
config.macro_layout_files = in_gds_list
if layer_map and os.path.isfile(layer_map):
    config.map_file = layer_map

options = pya.LoadLayoutOptions()
options.lefdef_config = config

layout = pya.Layout()
layout.read(in_def, options)

# Collapse contiguous runs of 0.01um FILLER5 instances into 1 centered FILLER5 per gap
# (FILLER5 physical GDS spans 8um in Boron/Nwell, so 1 centered instance bridges <1um gaps
# without 800x redundant overlapping shapes).
f5_cell = layout.cell("FILLER5")
if f5_cell:
    f5_idx = f5_cell.cell_index()
    for tc in layout.top_cells():
        by_row = {}
        for inst in tc.each_inst():
            if inst.cell_index == f5_idx:
                disp = inst.trans.disp
                by_row.setdefault(disp.y, []).append((disp.x, inst))
        kept = 0
        deleted = 0
        for y, items in by_row.items():
            items.sort(key=lambda t: t[0])
            run = []
            for x, inst in items:
                if not run or x - run[-1][0] <= 20:
                    run.append((x, inst))
                else:
                    mid = len(run) // 2
                    for idx, (_, r_inst) in enumerate(run):
                        if idx == mid:
                            kept += 1
                        else:
                            r_inst.delete()
                            deleted += 1
                    run = [(x, inst)]
            if run:
                mid = len(run) // 2
                for idx, (_, r_inst) in enumerate(run):
                    if idx == mid:
                        kept += 1
                    else:
                        r_inst.delete()
                        deleted += 1
        print(f"Collapsed FILLER5 runs in {tc.name}: kept {kept}, removed {deleted}")
    # Clear 50nm metal1 from FILLER5 since continuous 18um PDN followpins cover both VDD/VSS rails
    f5_cell.shapes(layout.layer(8, 0)).clear()

print("Top cell(s) after import:", [c.name for c in layout.top_cells()])
layout.write(out_gds)
print("Wrote", out_gds)
