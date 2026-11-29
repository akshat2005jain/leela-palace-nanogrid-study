#!/usr/bin/env python3
"""Independent verification audit script for Module 2 (02_baseline_and_phs/)."""
import csv, math, shutil, subprocess, pathlib, statistics, filecmp, json

src = pathlib.Path("/Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/02_baseline_and_phs")
tmp = pathlib.Path("/tmp/verify_mod2")
if tmp.exists():
    shutil.rmtree(tmp)
tmp.mkdir(parents=True)
shutil.copy2(src / "model_baseline_phs.py", tmp / "model_baseline_phs.py")

res = subprocess.run(["python3", str(tmp / "model_baseline_phs.py")], capture_output=True, text=True, check=True)
summary = json.loads(res.stdout)
print("=== 1. SCRIPT EXECUTION & DETERMINISTIC REPRODUCIBILITY ===")
csvs = [
    "Baseline_Load_Profile.csv",
    "Monthly_Load_Profile.csv",
    "Hourly_8760_Load_Profile.csv",
    "Meteorological_Data_or_Data_Extraction_Guide.csv",
    "PHS_Design_Calculations.csv",
]
for c in csvs:
    same = filecmp.cmp(src / c, tmp / c, shallow=False)
    print(f"  {c}: BYTE_IDENTICAL={same}")
    assert same, f"MISMATCH in {c}"

print("\n=== 2. CSV HYGIENE & 8760-HOUR CLOSURE ===")
with open(src / "Hourly_8760_Load_Profile.csv") as f:
    h_rows = list(csv.DictReader(f))
assert len(h_rows) == 8760
for idx, r in enumerate(h_rows):
    for k, v in r.items():
        assert v != "" and v.lower() not in ("nan", "inf", "none"), f"Bad cell row {idx} col {k}: {v}"

ann_kwh_8760 = sum(float(r["Load_kW"]) for r in h_rows)
peak_row = max(h_rows, key=lambda r: float(r["Load_kW"]))
min_row = min(h_rows, key=lambda r: float(r["Load_kW"]))
peak_8760 = float(peak_row["Load_kW"])
min_8760 = float(min_row["Load_kW"])
avg_8760 = ann_kwh_8760 / 8760.0
lf_8760 = avg_8760 / peak_8760
print(f"  8760h sum={ann_kwh_8760:.2f} kWh, avg={avg_8760:.4f} kW, daily={ann_kwh_8760/365:.2f} kWh/d")
print(f"  Peak={peak_8760:.2f} kW (M{peak_row['Month']} D{peak_row['Day']} H{peak_row['Hour']} T={peak_row['Ambient_Temp_C']} C)")
print(f"  Min={min_8760:.2f} kW (M{min_row['Month']} D{min_row['Day']} H{min_row['Hour']} T={min_row['Ambient_Temp_C']} C)")
print(f"  Annual LF={lf_8760:.6f}, Peak kVA(@0.98)={peak_8760/0.98:.2f}")

day_kwh = sum(float(r["Load_kW"]) for r in h_rows if 6 <= int(r["Hour"]) < 18)
night_kwh = ann_kwh_8760 - day_kwh
print(f"  Day(06-18)={day_kwh:.2f} ({100*day_kwh/ann_kwh_8760:.2f}%), Night={night_kwh:.2f} ({100*night_kwh/ann_kwh_8760:.2f}%)")

# Monthly closure
with open(src / "Monthly_Load_Profile.csv") as f:
    m_rows = list(csv.DictReader(f))
assert len(m_rows) == 12
for r in m_rows:
    for k, v in r.items():
        assert v != "" and v.lower() not in ("nan", "inf", "none")
ann_kwh_m = sum(float(r["Monthly_Energy_kWh"]) for r in m_rows)
ann_cdd_m = sum(float(r["Cooling_Degree_Days"]) for r in m_rows)
ann_bill_b = sum(float(r["Estimated_Bill_Base_INR"]) for r in m_rows)
ann_bill_a = sum(float(r["Estimated_Bill_Conservative_INR"]) for r in m_rows)
ann_bill_c = sum(float(r["Estimated_Bill_HighPPAC_INR"]) for r in m_rows)
ann_co2_m = sum(float(r["Grid_CO2_Tonnes"]) for r in m_rows)
print(f"  Monthly sum kWh={ann_kwh_m:.2f} (drift={ann_kwh_m-ann_kwh_8760:.6f}), CDD={ann_cdd_m:.1f}")
print(f"  Monthly sum Bills: Base={ann_bill_b:.2f} (${ann_bill_b/84.5:.2f}), Cons={ann_bill_a:.2f}, High={ann_bill_c:.2f}")
print(f"  Monthly sum CO2={ann_co2_m:.2f} vs exact={ann_kwh_8760*0.727/1000:.2f}")

print("\n=== 3. INDEPENDENT TARIFF & TOD VERIFICATION ===")
norm_kwh = sum(float(r["Load_kW"]) for r in h_rows if r["ToD_Period"] == "Normal")
peak_kwh = sum(float(r["Load_kW"]) for r in h_rows if r["ToD_Period"] == "Peak")
offp_kwh = sum(float(r["Load_kW"]) for r in h_rows if r["ToD_Period"] == "Off-Peak")
pk_hrs = sum(1 for r in h_rows if r["ToD_Period"] == "Peak")
op_hrs = sum(1 for r in h_rows if r["ToD_Period"] == "Off-Peak")
print(f"  ToD hrs: Peak={pk_hrs} (exp 918), OffPeak={op_hrs} (exp 918)")
print(f"  ToD kWh: Normal={norm_kwh:.2f}, Peak={peak_kwh:.2f}, OffPeak={offp_kwh:.2f}")
base_e = 8.50 * 0.97 / 0.98
for name, reg, pens, ppac, tax in [("Cons", 0.08, 0.0, 0.0875, 0.05), ("Base", 0.08, 0.0, 0.22, 0.05), ("High", 0.08, 0.07, 0.35, 0.05)]:
    fix = 12 * 1200.0 * 250.0 * (1 + reg + pens + ppac)
    en_rate = base_e * (1 + reg + pens + ppac + tax)
    en = en_rate * (norm_kwh + 1.2 * peak_kwh + 0.8 * offp_kwh)
    print(f"  {name}: Fix={fix:.2f}, En={en:.2f}, Tot={fix+en:.2f} (${(fix+en)/84.5:.2f}), Blended={(fix+en)/ann_kwh_8760:.4f} INR/kWh")

print("\n=== 4. WEATHER CALIBRATION VS MODULE 1 ===")
mod1_ghi = [3.50, 4.45, 5.55, 6.35, 6.65, 5.95, 4.65, 4.50, 5.05, 4.95, 3.95, 3.45]
mod1_t = [13.80, 17.40, 22.75, 28.90, 32.85, 33.35, 31.55, 30.45, 29.55, 26.25, 20.70, 15.60]
mod1_w10 = [2.31, 2.61, 2.64, 2.78, 2.83, 2.94, 2.64, 2.44, 2.31, 1.86, 2.11, 2.14]
mod1_days = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
max_t_err = max_g_err = max_w_err = 0.0
for m in range(1, 13):
    mr = [r for r in h_rows if int(r["Month"]) == m]
    mt = statistics.fmean(float(r["Ambient_Temp_C"]) for r in mr)
    mg = sum(float(r["GHI_W_m2"]) for r in mr) / (1000.0 * mod1_days[m - 1])
    mw = statistics.fmean(float(r["Wind_10m_m_s"]) for r in mr)
    max_t_err = max(max_t_err, abs(mt - mod1_t[m - 1]))
    max_g_err = max(max_g_err, abs(mg - mod1_ghi[m - 1]))
    max_w_err = max(max_w_err, abs(mw - mod1_w10[m - 1]))
print(f"  Max monthly abs errs: Temp={max_t_err:.5f} C, GHI={max_g_err:.5f} kWh/m2/d, Wind10m={max_w_err:.5f} m/s")
ann_ghi = sum(float(r["GHI_W_m2"]) for r in h_rows) / 1000.0
ann_w10 = statistics.fmean(float(r["Wind_10m_m_s"]) for r in h_rows)
ann_w38 = statistics.fmean(float(r["Wind_Roof_m_s"]) for r in h_rows)
print(f"  Annual GHI={ann_ghi:.4f} (Mod1: 1794.35), W10={ann_w10:.4f} (Mod1: 2.47), W38={ann_w38:.4f} (Mod1: 3.58)")

print("\n=== 5. BASELINE 24H PROFILE CLOSURE ===")
with open(src / "Baseline_Load_Profile.csv") as f:
    b_rows = list(csv.DictReader(f))
assert len(b_rows) == 24
cats = [
    "HVAC_Chillers_kW", "Ventilation_AHU_TFA_kW", "Lighting_Indoor_Outdoor_kW", "Guest_Rooms_Plug_kW",
    "Kitchen_FB_kW", "Banquet_Events_kW", "Laundry_Housekeeping_kW", "Elevators_Transport_kW",
    "Water_Pumps_STP_kW", "DHW_HeatPumps_Aux_kW", "Pool_Filtration_Heating_kW", "Spa_Wellness_Fitness_kW",
    "IT_Servers_BMS_kW", "Admin_BOH_Parking_kW",
]
b_daily = sum(float(r["Total_kW"]) for r in b_rows)
max_row_diff = max(abs(sum(float(r[c]) for c in cats) - float(r["Total_kW"])) for r in b_rows)
print(f"  24h sum={b_daily:.3f} kWh/d (x365={b_daily*365:.2f} vs 8760h={ann_kwh_8760:.2f}), max row diff={max_row_diff:.6f}")

print("\n=== 6. INDEPENDENT POOL-PHS FIRST-PRINCIPLES VERIFICATION ===")
with open(src / "PHS_Design_Calculations.csv") as f:
    phs_csv = {r["Parameter_ID"]: r for r in csv.DictReader(f)}
assert len(phs_csv) == 50

cases = [
    ("Case1_Base_Constrained_Pool_PHS", 90.0, 40.0, 0.15, 55.0, 0.02, 6.0, 0.80, 0.92, 0.96, 0.74, 0.91, 0.96),
    ("Case2_Zero_Amenity_BalanceTank", 25.0, 38.0, 0.10, 52.0, 0.01, 6.0, 0.76, 0.90, 0.95, 0.70, 0.89, 0.95),
    ("Case3_Augmented_MultiTank_Alt", 500.0, 45.0, 0.25, 65.0, 0.06, 6.5, 0.82, 0.93, 0.96, 0.77, 0.92, 0.96),
]
for col, V, H, D, L, Q, K, ep, em, evp, epat, eg, evt in cases:
    v = Q / (math.pi * D**2 / 4)
    re = v * D / 1.004e-6
    f_d = 0.02
    for _ in range(100):
        f_d = 1.0 / (-2.0 * math.log10((0.000015 / D) / 3.7 + 2.51 / (re * math.sqrt(f_d)))) ** 2
    hf = f_d * (L / D) * v**2 / (2 * 9.81)
    hm = K * v**2 / (2 * 9.81)
    hl = hf + hm
    Ht = H - hl
    Hp = H + hl
    Eg = 1000 * 9.81 * V * H / 3.6e6
    Ehyd = 1000 * 9.81 * V * Ht / 3.6e6
    Emech = Ehyd * epat
    Eout = Emech * eg * evt
    Ein = (1000 * 9.81 * V * Hp / 3.6e6) / (ep * em * evp)
    rte = 100 * Eout / Ein
    Pt = 1000 * 9.81 * Q * Ht * epat * eg * evt / 1000
    Pp = 1000 * 9.81 * Q * Hp / (1000 * ep * em * evp)
    t_h = V / (Q * 3600)
    tes = (1000 * V * 4.186 * 8.0 / 3600.0) / 4.0
    checks = [
        ("PHS-17", v, 1e-4), ("PHS-18", re, 0.2), ("PHS-19", f_d, 1e-5),
        ("PHS-20", hf, 1e-4), ("PHS-22", hm, 1e-4), ("PHS-23", hl, 1e-4),
        ("PHS-24", Ht, 1e-4), ("PHS-25", Hp, 1e-4), ("PHS-26", Ht/Hp, 1e-4),
        ("PHS-33", rte, 0.01), ("PHS-35", Eg, 1e-4), ("PHS-36", Ehyd, 1e-4),
        ("PHS-37", Emech, 1e-4), ("PHS-38", Eout, 1e-4), ("PHS-39", Ein, 1e-4),
        ("PHS-40", Pt, 1e-3), ("PHS-41", Pp, 1e-3), ("PHS-42", t_h, 1e-4),
        ("PHS-49", tes, 0.01), ("PHS-50", tes/Eout, 0.1),
    ]
    mismatches = []
    for pid, val, tol in checks:
        rep = float(phs_csv[pid][col])
        if abs(rep - val) > tol:
            mismatches.append((pid, val, rep))
    print(f"  {col}: mismatches={mismatches} (Eout={Eout:.4f} kWh, Ein={Ein:.4f} kWh, RTE={rte:.2f}%, Pt={Pt:.3f} kW, Pp={Pp:.3f} kW)")

print("\n=== 7. CHECK REPORT SURROGATE TABLE ARITHMETIC (Section 2.2) ===")
print(f"  Lower bound: 24810*200 + 17490*30 = {24810*200 + 17490*30:,.0f} kWh = {(24810*200 + 17490*30)/1e6:.3f} GWh (rep 5.49), daily={(24810*200+17490*30)/365:.0f} (rep 15032), dev={100*((24810*200+17490*30)/ann_kwh_8760 - 1):.1f}% (rep -11.3%)")
print(f"  Upper A (85/key/d): 254*85*365 = {254*85*365:,.0f} kWh = {254*85*365/1e6:.3f} GWh (rep 7.88), dev={100*(254*85*365/ann_kwh_8760 - 1):.1f}% (rep +27.4%)")
print(f"  Upper B (62985.83*146.21): {62985.83*(ann_kwh_8760/42300)/1e6:.3f} GWh (rep 9.21), daily={62985.83*(ann_kwh_8760/42300)/365:.0f} (rep 25230), dev={100*(62985.83/42300 - 1):.1f}% (rep +48.9%)")

print("\n=== 8. CHECK CATEGORY TABLE IN REPORT VS STDOUT ===")
for cat, d in summary["category_summary"].items():
    print(f"  {cat:28s}: {d['annual_kwh']:10.2f} kWh | avg={d['avg_kw']:6.2f} | peak={d['peak_kw']:6.2f} | min={d['min_kw']:6.2f} | share={d['share_pct']:5.2f}%")
print("  Sum of category kWh:", sum(d["annual_kwh"] for d in summary["category_summary"].values()))
print("  Sum of category shares:", sum(d["share_pct"] for d in summary["category_summary"].values()))
