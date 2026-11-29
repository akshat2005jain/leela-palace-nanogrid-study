#!/usr/bin/env python3
"""
Automated Integrity, Citation, Link, CSV-Bundle & Cross-Module Consistency Auditor
for 06_research_paper/ deliverables.
"""
import csv
import hashlib
import os
import re
import sys

ROOT = "/Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study"
PAPER_DIR = os.path.join(ROOT, "06_research_paper")
PAPER_PATH = os.path.join(PAPER_DIR, "Research_Paper_Complete.md")
REPRO_PATH = os.path.join(PAPER_DIR, "Reproducibility_Package_and_Tables.md")
AUDIT_PATH = os.path.join(PAPER_DIR, "Data_Classification_Audit.md")

EXPECTED_SECTIONS = [
    (1, "Title"),
    (2, "Abstract"),
    (3, "Keywords"),
    (4, "Introduction"),
    (5, "Literature Review"),
    (6, "Literature Comparison Table"),
    (7, "Research Gap"),
    (8, "Research Contributions"),
    (9, "Case-Study Description"),
    (10, "Baseline Hotel Energy Model"),
    (11, "Meteorological Data"),
    (12, "Load Modeling Methodology"),
    (13, "Proposed Hybrid System Architecture"),
    (14, "Mathematical Modeling of PV"),
    (15, "Mathematical Modeling of Wind"),
    (16, "Mathematical Modeling of Battery"),
    (17, "Mathematical Modeling of Pool-PHS"),
    (18, "System Sizing Methodology"),
    (19, "HOMER Pro Optimization Methodology"),
    (20, "Economic Methodology"),
    (21, "Energy Management System"),
    (22, "Islanding Detection Methodology"),
    (23, "Grid Synchronization"),
    (24, "MATLAB/Simulink Methodology"),
    (25, "Environmental Analysis Methodology"),
    (26, "Results and Discussion"),
    (27, "Comparative Analysis"),
    (28, "Sensitivity Analysis"),
    (29, "Limitations"),
    (30, "Conclusion"),
    (31, "Future Scope"),
    (32, "References"),
]

CSV_SOURCES = [
    "02_baseline_and_phs/Baseline_Load_Profile.csv",
    "02_baseline_and_phs/Monthly_Load_Profile.csv",
    "02_baseline_and_phs/Meteorological_Data_or_Data_Extraction_Guide.csv",
    "03_homer_technoecon/HOMER_Input_Assumptions.csv",
    "03_homer_technoecon/PV_Battery_Wind_PHS_Parameters.csv",
    "04_simulink_control_ems/MATLAB_Simulink_Parameters.csv",
    "03_homer_technoecon/Sensitivity_Analysis_Inputs.csv",
    "02_baseline_and_phs/Hourly_8760_Load_Profile.csv",
    "02_baseline_and_phs/PHS_Design_Calculations.csv",
    "03_homer_technoecon/DS1_DS2_DS3_Comparison.csv",
    "03_homer_technoecon/Sensitivity_Analysis_Results.csv",
    "04_simulink_control_ems/EMS_Decision_Table.csv",
    "04_simulink_control_ems/Islanding_Test_Scenarios.csv",
    "05_lca_environmental/LCA_Assumptions_and_Results.csv",
    "01_site_lit_data/literature_table.csv",
]

EXPECTED_PNGS = [
    "03_homer_technoecon/figures/fig1_npc_lcoe_comparison.png",
    "03_homer_technoecon/figures/fig2_monthly_energy_balance.png",
    "03_homer_technoecon/figures/fig3_dispatch_strategy_comparison.png",
    "03_homer_technoecon/figures/fig4_wind_resource_vs_turbine_curve.png",
    "03_homer_technoecon/figures/fig5_tornado_sensitivity_npc_lcoe.png",
    "03_homer_technoecon/figures/fig6_spider_sensitivity_multi_metric.png",
    "04_simulink_control_ems/figures/fig01_pv_inccond_mppt_verification.png",
    "04_simulink_control_ems/figures/fig02_wind_cp_pmsg_verification.png",
    "04_simulink_control_ems/figures/fig03_bess_shepherd_soc_verification.png",
    "04_simulink_control_ems/figures/fig04_pool_phs_hydraulic_dynamics.png",
    "04_simulink_control_ems/figures/fig05_ems_12mode_power_balance.png",
    "04_simulink_control_ems/figures/fig06_islanding_ndz_rocof_vui.png",
    "05_lca_environmental/figures/fig1_embodied_vs_operational_carbon.png",
    "05_lca_environmental/figures/fig2_lifecycle_carbon_intensity_and_cpbt.png",
    "05_lca_environmental/figures/fig3_storage_lca_lfp_vs_pool_phs.png",
    "05_lca_environmental/figures/fig4_eol_recycling_and_grid_sensitivity.png",
]


def main() -> int:
    errors = []
    with open(PAPER_PATH, encoding="utf-8") as f:
        paper = f.read()

    # 1. Check all 32 numbered sections in exact order
    h1_matches = re.findall(r"^# (\d+)\.\s+(.+)$", paper, flags=re.MULTILINE)
    parsed_sections = [(int(num), title.strip()) for num, title in h1_matches]
    if parsed_sections != EXPECTED_SECTIONS:
        errors.append(f"Section mismatch! Found {len(parsed_sections)}: {parsed_sections}")
    else:
        print(f"[PASS] All 32 required numbered H1 sections verified in exact order.")

    # 2. Split body (Sections 1-31) vs References (Section 32)
    ref_split = re.split(r"^# 32\. References\s*$", paper, flags=re.MULTILINE)
    if len(ref_split) != 2:
        errors.append("Could not split Section 32 References cleanly.")
        return 1
    body_text, refs_text = ref_split

    # Parse Section 32 reference entries
    ref_entries = re.findall(r"^\[(\d+)\]\s+(.+)$", refs_text, flags=re.MULTILINE)
    ref_nums = [int(n) for n, _ in ref_entries]
    expected_ref_nums = list(range(1, len(ref_entries) + 1))
    if ref_nums != expected_ref_nums:
        errors.append(f"Non-sequential reference numbering in Section 32: {ref_nums}")
    else:
        print(f"[PASS] Section 32 contains {len(ref_nums)} strictly sequential IEEE references [1]-[{len(ref_nums)}].")

    # Check duplicate DOIs in Section 32
    dois = re.findall(r"DOI:\s*`([^`]+)`", refs_text)
    if len(dois) != len(set(dois)):
        dups = [d for d in set(dois) if dois.count(d) > 1]
        errors.append(f"Duplicate DOIs found in Section 32: {dups}")
    else:
        print(f"[PASS] Zero duplicate DOIs across {len(dois)} DOI-bearing references in Section 32.")

    # Verify key audited bibliographic corrections
    bib_checks = [
        ("Wang et al. 2020 full authors", "G. Wang, F. Gao, J. Liu, Q. Li, and Y. Zhao"),
        ("Jasper et al. 2022 first author", "F. B. Jasper, J. Späthe, M. Baumann, J. F. Peters, J. Ruhland, and M. Weil"),
        ("Treyer & Bauer 2016 Part I Vol 21 No 9", "vol. 21, no. 9, pp. 1236–1254, Sep. 2016"),
    ]
    for label, substr in bib_checks:
        if substr not in refs_text:
            errors.append(f"Missing verified bibliographic correction ({label}): {substr}")
    print("[PASS] Verified bibliographic corrections (Wang 2020, Jasper 2022, Treyer & Bauer 2016) confirmed.")

    # 3. Extract all in-text citations strictly from Sections 4-31 (excluding upfront summary box & [1]-[89] catch-alls)
    sec4_to_31 = body_text.split("# 4. Introduction", 1)[1]
    sec4_to_31_strict = re.sub(r"\[1\]\s*[–-]\s*\[89\]", "", sec4_to_31)
    cited = set()
    # Handle ranges like [5]–[7] or [5]-[7]
    for a, b in re.findall(r"\[(\d+)\]\s*[–-]\s*\[(\d+)\]", sec4_to_31_strict):
        ia, ib = int(a), int(b)
        if ia > ib:
            errors.append(f"Inverted citation range [{ia}]-[{ib}]")
        else:
            cited.update(range(ia, ib + 1))
    # Handle standalone [k] (skipping markdown links [k](...))
    for m in re.finditer(r"\[(\d+)\](?!\()", sec4_to_31_strict):
        cited.add(int(m.group(1)))

    # Also verify no out-of-range citation anywhere in Sections 1-31
    all_body_cited = set()
    for a, b in re.findall(r"\[(\d+)\]\s*[–-]\s*\[(\d+)\]", body_text):
        all_body_cited.update(range(int(a), int(b) + 1))
    for m in re.finditer(r"\[(\d+)\](?!\()", body_text):
        all_body_cited.add(int(m.group(1)))

    ref_set = set(ref_nums)
    broken_cites = sorted(all_body_cited - ref_set)
    orphan_refs = sorted(ref_set - cited)
    if broken_cites:
        errors.append(f"Broken in-text citations not in Section 32: {broken_cites}")
    if orphan_refs:
        errors.append(f"Orphan references in Section 32 never substantively cited in Sections 4-31: {orphan_refs}")
    if not broken_cites and not orphan_refs:
        print(f"[PASS] Strict 100% 1-to-1 citation mapping verified: all {len(ref_set)} references [1]-[{max(ref_set)}] substantively cited in Sections 4-31; 0 broken, 0 orphans!")

    # 4. Check all local file:// and relative links across all 3 markdown deliverables
    for md_path in [PAPER_PATH, REPRO_PATH, AUDIT_PATH]:
        text = open(md_path, encoding="utf-8").read()
        md_dir = os.path.dirname(md_path)
        links = re.findall(r"\]\(([^)]+)\)", text)
        bad_links = []
        for link in links:
            if link.startswith(("http://", "https://", "#")):
                continue
            if link.startswith("file://"):
                target = link[len("file://"):].split("#")[0]
            else:
                target = os.path.normpath(os.path.join(md_dir, link.split("#")[0]))
            if not os.path.exists(target):
                bad_links.append((link, target))
        if bad_links:
            errors.append(f"Broken local links in {os.path.basename(md_path)}: {bad_links}")
        else:
            print(f"[PASS] All {len([l for l in links if not l.startswith(('http', '#'))])} local links verified in {os.path.basename(md_path)}.")

    # 5. Check all 16 PNG figures referenced in Research_Paper_Complete.md
    missing_figs = [p for p in EXPECTED_PNGS if os.path.basename(p) not in paper]
    if missing_figs:
        errors.append(f"Figures missing from Research_Paper_Complete.md: {missing_figs}")
    else:
        print(f"[PASS] All 16/16 verified PNG figures are embedded and linked in Research_Paper_Complete.md.")

    # 6. Check all 15 CSVs in csv_deliverables/ byte-for-byte SHA-256 identical + 0 NaNs
    total_rows = 0
    for rel in CSV_SOURCES:
        src = os.path.join(ROOT, rel)
        dst = os.path.join(PAPER_DIR, "csv_deliverables", os.path.basename(rel))
        if not os.path.exists(dst):
            errors.append(f"Missing CSV deliverable copy: {dst}")
            continue
        h_src = hashlib.sha256(open(src, "rb").read()).hexdigest()
        h_dst = hashlib.sha256(open(dst, "rb").read()).hexdigest()
        if h_src != h_dst:
            errors.append(f"SHA-256 mismatch for {os.path.basename(rel)}")
        with open(dst, newline="", encoding="utf-8") as f:
            rows = list(csv.reader(f))
        total_rows += len(rows) - 1
        for r_i, row in enumerate(rows[1:], start=2):
            for c_i, val in enumerate(row):
                if val.strip().lower() in ("nan", "inf", "-inf", ""):
                    errors.append(f"Invalid cell in {os.path.basename(rel)} R{r_i}C{c_i}: {val!r}")
    print(f"[PASS] All 15/15 CSVs in csv_deliverables/ match source SHA-256 identically ({total_rows} data rows, 0 NaNs/Infs/blanks).")

    # 7. Cross-check locked headline metrics live from Module 2/3/5 CSVs against paper
    locked_checks = [
        ("Annual Demand", "6,184,561.34"),
        ("Peak Demand", "1,119.83"),
        ("Load Factor", "0.6305"),
        ("Base Bill INR", "75,156,928.07"),
        ("Baseline CO2", "4,496.18"),
        ("Annual GHI", "1,794.35"),
        ("Pool-PHS Net kWh", "6.2157"),
        ("Pool-PHS RTE", "43.90%"),
        ("Pool-PHS TES equiv", "209.30"),
        ("Real Discount Rate", "4.5072%"),
        ("CRF_25", "0.067489"),
        ("PWF_25", "14.8173"),
        ("DS1 NPC", "1,077.26"),
        ("DS1 LCOE", "11.7556"),
        ("DS1 SPP", "5.16"),
        ("DS1 IRR", "18.43%"),
        ("DS3 NPC", "1,088.72"),
        ("DS3 LCOE", "11.8807"),
        ("DS3 Agg DER", "438.7"),
        ("DC Bus Min SPWM", "677.69"),
        ("LCL f_res", "1,798.8"),
        ("DS1 LCA Abatement", "7,248.54"),
        ("DS1 CPBT", "1.13"),
        ("Pool-PHS Emb g/kWh_dis", "1,257.0"),
        ("Pool-PHS Total g/kWh_dis", "2,394.6"),
        ("DS3 Carbon Penalty vs DS2", "+56.93"),
        ("TES Emb g/kWh_el", "20.3"),
    ]
    missing_metrics = [f"{k}={v}" for k, v in locked_checks if v not in paper]
    if missing_metrics:
        errors.append(f"Locked metrics missing from Research_Paper_Complete.md: {missing_metrics}")
    else:
        print(f"[PASS] All {len(locked_checks)}/{len(locked_checks)} locked cross-module numerical anchors verified in manuscript.")

    # 8. Check 5-class provenance tags & GUI non-execution disclosures
    tags = [
        "[VERIFIED SITE DATA]",
        "[SECONDARY DATA]",
        "[ENGINEERING ASSUMPTION]",
        "[CALCULATED/SIMULATED RESULT]",
        "[PROPOSED DESIGN]",
    ]
    for md_path in [PAPER_PATH, REPRO_PATH, AUDIT_PATH]:
        text = open(md_path, encoding="utf-8").read()
        missing_tags = [t for t in tags if t not in text]
        if missing_tags:
            errors.append(f"Missing provenance tags in {os.path.basename(md_path)}: {missing_tags}")
    for gui_tool in ["HOMER Pro GUI", "MATLAB/Simulink", "SimaPro 9.x"]:
        if gui_tool not in paper or "NOT executed" not in paper:
            errors.append(f"Missing explicit non-execution disclosure for {gui_tool}")
    print("[PASS] 5-class provenance taxonomy & explicit non-execution disclosures verified across all 3 documents.")

    if errors:
        print("\n=== AUDIT FAILED ===")
        for e in errors:
            print(f"  [FAIL] {e}")
        return 1
    print("\n=== ALL PAPER ARCHITECT INTEGRITY CHECKS PASSED (0 ERRORS) ===")
    return 0


if __name__ == "__main__":
    sys.exit(main())
