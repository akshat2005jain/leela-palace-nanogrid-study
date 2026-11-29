#!/usr/bin/env python3
"""Independent verification audit script for Module 3 (03_homer_technoecon/)."""
import csv, math, shutil, subprocess, pathlib, filecmp

study_root = pathlib.Path("/Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study")
src = study_root / "03_homer_technoecon"
tmp_root = pathlib.Path("/tmp/verify_mod3")
if tmp_root.exists():
    shutil.rmtree(tmp_root)
(tmp_root / "03_homer_technoecon").mkdir(parents=True)
(tmp_root / "02_baseline_and_phs").symlink_to(study_root / "02_baseline_and_phs")
shutil.copy2(src / "run_technoecon_sim.py", tmp_root / "03_homer_technoecon" / "run_technoecon_sim.py")

print("=== 1. ISOLATED SCRIPT EXECUTION & REPRODUCIBILITY ===")
res = subprocess.run(
    ["python3", str(tmp_root / "03_homer_technoecon" / "run_technoecon_sim.py")],
    capture_output=True, text=True, check=True,
)
print("  Exit code: 0")
csvs = [
    "HOMER_Input_Assumptions.csv",
    "PV_Battery_Wind_PHS_Parameters.csv",
    "DS1_DS2_DS3_Comparison.csv",
    "Sensitivity_Analysis_Inputs.csv",
    "Sensitivity_Analysis_Results.csv",
]
for c in csvs:
    same = filecmp.cmp(src / c, tmp_root / "03_homer_technoecon" / c, shallow=False)
    print(f"  {c}: BYTE_IDENTICAL={same}")
    assert same, f"MISMATCH in {c}"

figs = sorted((src / "figures").glob("*.png"))
print(f"  Figures count: {len(figs)} -> {[f.name for f in figs]}")
for f in figs:
    assert f.stat().st_size > 20000, f"Small/empty PNG: {f}"

print("\n=== 2. INDEPENDENT ECONOMIC CONSTANTS CHECK ===")
i_nom, f_inf, N = 0.0921, 0.0450, 25
i_real = (i_nom - f_inf) / (1.0 + f_inf)
crf = (i_real * (1 + i_real)**N) / ((1 + i_real)**N - 1)
pwf = 1.0 / crf
print(f"  i_real = {i_real:.10f} ({i_real*100:.4f}%)")
print(f"  CRF_25 = {crf:.10f} (round 6 = {crf:.6f})")
print(f"  PWF_25 = {pwf:.10f} (round 4 = {pwf:.4f})")

print("\n=== 3. DS1_DS2_DS3_Comparison.csv INDEPENDENT FORMULA & CONSERVATION AUDIT ===")
with open(src / "DS1_DS2_DS3_Comparison.csv") as fh:
    comp_rows = list(csv.DictReader(fh))
print(f"  Rows: {len(comp_rows)}, Columns: {len(comp_rows[0])}")
for idx, r in enumerate(comp_rows, 1):
    for k, v in r.items():
        assert v != "" and v.lower() not in ("nan", "inf", "none"), f"Bad cell row {idx} col {k}: {v}"
    e_pv = float(r["Annual_PV_Gen_kWh"])
    e_wt = float(r["Annual_Wind_Gen_kWh"])
    e_re = float(r["Annual_RE_Gen_kWh"])
    e_imp = float(r["Grid_Import_kWh"])
    e_exp = float(r["Grid_Export_kWh"])
    e_exc = float(r["Excess_Energy_kWh"])
    b_loss = float(r["Battery_Losses_AC_kWh"])
    p_loss = float(r["PHS_Losses_AC_kWh"])
    # Conservation: RE + Grid_Imp = Load(6184561.34) + Export + Excess + Bat_Loss + PHS_Loss
    load_tot = 6184561.34
    lhs = e_re + e_imp
    rhs = load_tot + e_exp + e_exc + b_loss + p_loss
    assert abs(e_pv + e_wt - e_re) < 0.05
    assert abs(lhs - rhs) < 0.05, f"Conservation drift row {idx}: {lhs} vs {rhs}"

    # Financial checks
    capex = float(r["Initial_CAPEX_INR"])
    rep_pv = float(r["Replacement_Cost_PV_INR"])
    om_ann = float(r["OM_Cost_Annual_INR"])
    om_pv = float(r["OM_Cost_PV_INR"])
    salv_pv = float(r["Salvage_PV_INR"])
    bill = float(r["Annual_Electricity_Bill_INR"])
    npc = float(r["NPC_INR"])
    lcoe = float(r["LCOE_INR_kWh"])
    rf = float(r["Renewable_Fraction_HOMER_pct"])
    co2 = float(r["CO2_Emissions_Gross_tCO2_yr"])

    npc_calc = capex + rep_pv + om_ann / crf + bill / crf - salv_pv
    lcoe_calc = (npc_calc * crf) / (load_tot + e_exp)
    rf_calc = (1.0 - e_imp / (load_tot + e_exp)) * 100.0
    co2_calc = e_imp * 0.727 / 1000.0
    om_pv_calc = om_ann / crf
    assert abs(om_pv - om_pv_calc) < 1.0, f"OM PV mismatch row {idx}: {om_pv} vs {om_pv_calc}"
    assert abs(npc - npc_calc) < 5.0, f"NPC mismatch row {idx}: {npc} vs {npc_calc}"
    assert abs(lcoe - lcoe_calc) < 1e-4, f"LCOE mismatch row {idx}: {lcoe} vs {lcoe_calc}"
    assert abs(rf - rf_calc) < 0.002, f"RF mismatch row {idx}: {rf} vs {rf_calc}"
    assert abs(co2 - co2_calc) < 0.02, f"CO2 mismatch row {idx}: {co2} vs {co2_calc}"
    # Check Simple Payback
    if r["Simple_Payback_yr"] != "N/A":
        spp_calc = capex / ((75156928.07 - bill) - om_ann)
        assert abs(float(r["Simple_Payback_yr"]) - spp_calc) < 0.015, f"SPP mismatch row {idx}: {r['Simple_Payback_yr']} vs {spp_calc}"
    print(f"  Row {idx:2d} ({r['Architecture'][:26]:26s}): cons_err={abs(lhs-rhs):.4f} kWh | NPC_err={abs(npc-npc_calc):.2f} INR | LCOE={lcoe:.4f} | CO2={co2:.2f}")

print("\n=== 4. CHECK LIFECYCLE COMPONENT PV INDEPENDENTLY FOR DS3 (HPD) ===")
# PV=240, WT=15, Bat=400, PCS=200, PHS=Case1
c_pv = 240 * 42000
c_wt = 15 * 371800
c_bat = 400 * 22815
c_pcs = 200 * 12675
c_phs = 3000000
tot_cap_indep = c_pv + c_wt + c_bat + c_pcs + c_phs
# Replacements:
# PV inv @ Yr 15: 240*5500 = 1,320,000; rem=5/15=1/3 -> salv=440,000
# WT @ Yr 20: 0.8*5,577,000 = 4,461,600; rem=15/20=0.75 -> salv=3,346,200
# Bat @ Yr 15: 0.75*9,126,000 = 6,844,500; rem=5/15=1/3 -> salv=2,281,500
# PCS @ Yr 15: 2,535,000; rem=5/15=1/3 -> salv=845,000
# PHS elec @ Yr 15: 420,000; rem=5/15=1/3 -> salv=140,000
rep_15 = (240*5500) + (0.75*c_bat) + c_pcs + 420000
rep_20 = 0.80 * c_wt
rep_pv_indep = rep_15 / (1 + i_real)**15 + rep_20 / (1 + i_real)**20
salv_25 = rep_15 * (5.0 / 15.0) + rep_20 * (15.0 / 20.0)
salv_pv_indep = salv_25 / (1 + i_real)**25
om_indep = 240*650 + 0.03*c_wt + 0.015*c_bat + 0.015*c_pcs + 0.02*c_phs
ds3 = comp_rows[6]
print(f"  DS3 CAPEX: indep={tot_cap_indep:,.2f} vs csv={float(ds3['Initial_CAPEX_INR']):,.2f}")
print(f"  DS3 RepPV: indep={rep_pv_indep:,.2f} vs csv={float(ds3['Replacement_Cost_PV_INR']):,.2f}")
print(f"  DS3 SalvPV: indep={salv_pv_indep:,.2f} vs csv={float(ds3['Salvage_PV_INR']):,.2f}")
print(f"  DS3 OM_ann: indep={om_indep:,.2f} vs csv={float(ds3['OM_Cost_Annual_INR']):,.2f}")
assert abs(tot_cap_indep - float(ds3["Initial_CAPEX_INR"])) < 0.01
assert abs(rep_pv_indep - float(ds3["Replacement_Cost_PV_INR"])) < 0.05
assert abs(salv_pv_indep - float(ds3["Salvage_PV_INR"])) < 0.05
assert abs(om_indep - float(ds3["OM_Cost_Annual_INR"])) < 0.01

print("\n=== 5. SENSITIVITY CSV HYGIENE & S16 OUTAGE CHECK ===")
with open(src / "Sensitivity_Analysis_Inputs.csv") as fh:
    si = list(csv.DictReader(fh))
with open(src / "Sensitivity_Analysis_Results.csv") as fh:
    sr = list(csv.DictReader(fh))
print(f"  Sensitivity Inputs: {len(si)} params | Results: {len(sr)} runs")
assert len(si) == 17
pids = sorted(set(r["Parameter_ID"] for r in sr))
assert pids == [f"S{i:02d}" for i in range(1, 18)]
for idx, r in enumerate(sr, 1):
    for k, v in r.items():
        assert v != "" and v.lower() not in ("nan", "inf", "none"), f"Bad cell sens row {idx} col {k}: {v}"
print("  S16 Outage Rows (Inspecting Monotonicity):")
for r in [x for x in sr if x["Parameter_ID"] == "S16"]:
    print(f"    {r['Sweep_Value']:5s} | NPC={float(r['NPC_INR'])/1e6:8.3f}M | dNPC={float(r['Delta_NPC_vs_Base_DS3_INR'])/1e6:+6.2f}M | Peak={r['Peak_Grid_Demand_kW']} kW | Bill={float(r['Annual_Grid_Bill_INR'])/1e6:6.3f}M | UnmetCrit={r['Unmet_Critical_Load_kWh']}")
print("  S14 PHS RTE Base Row Check:")
for r in [x for x in sr if x["Parameter_ID"] == "S14"]:
    print(f"    {r['Sweep_Value']:6s} | NPC={float(r['NPC_INR'])/1e6:8.3f}M | dNPC={float(r['Delta_NPC_vs_Base_DS3_INR']):+9.2f} INR")
