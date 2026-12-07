# Swimming Pool as Pumped Hydro Storage: Hybrid PV/Wind/Battery/Pool-PHS Nanogrid for Sustainable Hotel Electrification

**Case Study:** The Leela Palace, New Delhi, India (`28.5801° N, 77.1894° E`, `216 m AMSL`, `254` keys)

A complete, reproducible, independently verified techno-economic, control/islanding, and cradle-to-grave life-cycle assessment (LCA) research study evaluating a grid-connected **PV / Wind / LiFePO₄ Battery / Rooftop Swimming Pool Pumped-Hydro Storage (Pool-PHS)** hybrid nanogrid for luxury commercial hospitality in New Delhi.

---

## Executive Verdict

- **Recommended Practical Architecture (`DS1`):** `240 kWp` rooftop N-type TOPCon PV + `400 kWh / 200 kW` LiFePO₄ BESS under Proposed Hierarchical Priority Dispatch (`HPD`) cuts 25-year NPC by **`₹36.36M`** (`$430k`), achieves `LCOE = ₹11.7556/kWh`, `SPP = 5.16 yr`, `IRR = 18.43%`, shaves peak demand from `1,119.8 kW → 990.2 kW` (`1,200 → 1,075 kVA` NDMC contract demand), supplies `1.51 h` autonomous ride-through for the `185 kW` Tier-1 Critical Bus, and avoids `7,248.5 tCO₂-eq` over 25 years (`CPBT = 1.13 yr`).
- **Urban Rooftop Wind (`DS2`, `+15 kW` VAWT):** Unviable in inland New Delhi (`2.47 m/s` at `10 m`; `CF = 6.61%`, `8,691 kWh/yr`), adding **`+₹7.30M`** NPC penalty over `DS1`.
- **Rooftop Swimming Pool-PHS (`DS3`):** Physically, economically, and environmentally **unviable** at whole-hotel scale. Using the publicly verified `25.0 m × 9.0 m × 1.20 m` (`270.0 m³`) 11th-floor infinity pool with an amenity-safe overnight drawdown (`Δh = 0.40 m → 90.0 m³`, `H = 40.0 m`) yields only **`6.2157 kWh`** net electrical output per cycle (`4.973 kW` PAT / `11.328 kW` pump, `43.90%` RTE) — just **`0.0367%`** of daily hotel load (`31.7 s` whole-hotel autonomy). It incurs a **`+₹4.16M`** NPC penalty (`$5,712/kWh` = `16.6×` LiFePO₄ CAPEX) and a **double carbon penalty** (`+56.93 tCO₂-eq` vs. `DS2`; embodied intensity `1,257.0 gCO₂-eq/kWh_dis` = `13.80×` LiFePO₄).
- **Actionable Alternative:** Pair **`DS1`** with basement **Chilled-Water Thermal Energy Storage (TES)** using the same `90 m³` volume (`209.30 kWh_el` = `33.7×` Pool-PHS energy density at `20.3 gCO₂-eq/kWh_el` = `61.8×` lower embodied carbon) plus off-site Green Open Access PPAs.

---

## Repository Structure

| Directory | Contents |
| :--- | :--- |
| [`01_site_lit_data/`](01_site_lit_data/) | Publicly verified site profile, IMD/NASA POWER/PVGIS New Delhi climate & NDMC/DERC HT tariff schedule, 14-domain literature review (`literature_table.csv`), and master verified references. |
| [`02_baseline_and_phs/`](02_baseline_and_phs/) | Surrogate 14-category hotel load model (`model_baseline_phs.py`), 24h / monthly / 8,760h load profiles, multi-case grid-only baseline, and Colebrook–White/Darcy–Weisbach Pool-PHS feasibility model. |
| [`03_homer_technoecon/`](03_homer_technoecon/) | Deterministic 8,760h HOMER-Pro-equivalent optimization & 17-parameter sensitivity engine (`run_technoecon_sim.py`), `DS1`/`DS2`/`DS3` comparison tables, HOMER Pro GUI replication guide, and 6 figures. |
| [`04_simulink_control_ems/`](04_simulink_control_ems/) | PV/Wind/LiFePO₄/Pool-PHS ODE models, 3-layer 12-mode Hierarchical EMS, ROCOF + VUI islanding detection & IEEE 1547-2018 compliance gap analysis, DDSRF-PLL sync, `init_nanogrid_params.m`, `verify_control_models.py`, and 6 analytical verification figures. |
| [`05_lca_environmental/`](05_lca_environmental/) | ISO 14040/14044 25-year cradle-to-grave LCA model (`run_lca_model.py`), bottom-up Pool-PHS & VAWT BOMs, ReCiPe 2016 (H) framework & SimaPro 9.x protocol, and 4 figures. |
| [`06_research_paper/`](06_research_paper/) | Complete 32-section manuscript ([`Research_Paper_Complete.md`](06_research_paper/Research_Paper_Complete.md)), 25-item [`Reproducibility_Package_and_Tables.md`](06_research_paper/Reproducibility_Package_and_Tables.md), 6-category [`Data_Classification_Audit.md`](06_research_paper/Data_Classification_Audit.md), [`verify_paper_integrity.py`](06_research_paper/verify_paper_integrity.py), and single-folder [`csv_deliverables/`](06_research_paper/csv_deliverables/) bundle (all 15 CSVs). |
| [`07_verification/`](07_verification/) | Independent audit report ([`verification_report.md`](07_verification/verification_report.md), `7/7 PASS`, `0` errors) and reproducible verification scripts. |
| [`08_matlab_nanogrid_suite/`](08_matlab_nanogrid_suite/) | Complete MATLAB R2022b+ / GNU Octave 10.3.0 integrated PV + Wind VAWT + LiFePO₄ BESS + Swimming-Pool PHS suite: dynamic ODE/control/islanding subsystems (`T01`–`T15`), 8,760h techno-economic/LCA/Monte Carlo/PSO-GA-GWO-NSGA-II-AHP studies, programmatic 8-subsystem Simulink `.slx` builder (`dry_run` live-verified), 6 CSV tables, `.mat` bundle, and 12 publication-quality PNG figures ([`08_matlab_nanogrid_suite/README.md`](08_matlab_nanogrid_suite/README.md)). |
| [`09_supervisor_feedback_resolution/`](09_supervisor_feedback_resolution/) | Complete 5-point supervisor feedback resolution package (`5/5 PASS` live-verified in GNU Octave 10.3.0): HOMER `>50%` RF pathways & `LF_STORAGE_FIRST` EMS, exact Colebrook–White Pool-PHS sizing & constant-50%-SOC A/B fix, true `24 h` (`86,400 s, Ts = 180 s`) real-clock dynamic validation + `10 kHz` IEEE 1547 islanding + genuine `10 kHz` carrier-SPWM/LCL 10-cycle FFT (`TRD = 1.649%`), programmatic `24 h` Simulink builder (`dry_run` verified, `executed_in_simulink = false`), publication-grade SLD/Architecture/Workflow diagrams (`.svg`, 300-DPI `.png`, editable `.drawio` + Visio/Lucidchart spec), 3-pillar literature alignment (`Mojumder 2025`, `Liu 2022`, `Jurasz 2022`), and compiled [`Supervisor_Feedback_Resolution_Report.pdf`](09_supervisor_feedback_resolution/Supervisor_Feedback_Resolution_Report.pdf) ([`09_supervisor_feedback_resolution/README.md`](09_supervisor_feedback_resolution/README.md)). |

---

## Data Integrity & Epistemic Transparency

All parameters and results strictly follow a 5-class provenance taxonomy (`[VERIFIED SITE DATA]`, `[SECONDARY DATA]`, `[ENGINEERING ASSUMPTION]`, `[CALCULATED/SIMULATED RESULT]`, `[PROPOSED DESIGN]`):
- No proprietary hotel utility bills, smart-meter logs, structural slab capacities, or citations are fabricated.
- Commercial GUI tools (**HOMER Pro GUI**, **MATLAB/Simulink GUI**, and **SimaPro 9.x / ecoinvent 3.10**) were **not executed locally**; all core manuscript numerical results come from open, deterministic Python 3 standard-library scripts archived in `02_`–`06_` (`37` SHA-256-locked deliverables), accompanied by exact GUI replication inputs (`csv_deliverables/` and `init_nanogrid_params.m`). Additionally, [`08_matlab_nanogrid_suite/`](08_matlab_nanogrid_suite/) provides a cross-verified MATLAB R2022b+ / GNU Octave 10.3.0 numerical and control implementation (`21/21 PASS` live-executed in GNU Octave 10.3.0) plus a programmatic Simulink `.slx` model builder ready for MATLAB R2022b+ with Simulink & Simscape Electrical.

---

## Reproducing All Results (Python 3 Stdlib Only)

```bash
python3 02_baseline_and_phs/model_baseline_phs.py
python3 03_homer_technoecon/run_technoecon_sim.py
python3 04_simulink_control_ems/verify_control_models.py
python3 05_lca_environmental/run_lca_model.py
python3 06_research_paper/verify_paper_integrity.py
```

## Reproducing the MATLAB / GNU Octave Nanogrid Suite (`08_matlab_nanogrid_suite/`)

```bash
# Run all 15 subsystem/control tests (T01-T15) + 6 system/Simulink checks (21/21 PASS)
octave-cli --no-gui --quiet --eval "addpath('08_matlab_nanogrid_suite'); startup_nanogrid(true); run_all_nanogrid_tests();"

# Generate all 12 publication-quality PNG figures in 08_matlab_nanogrid_suite/results/figures/
octave-cli --no-gui --quiet --eval "addpath('08_matlab_nanogrid_suite'); startup_nanogrid(true); generate_all_matlab_plots();"
```
See [`08_matlab_nanogrid_suite/README.md`](08_matlab_nanogrid_suite/README.md) for full MATLAB R2022b+ and programmatic Simulink `.slx` builder instructions.

## Reproducing Supervisor Feedback Verification (`09_supervisor_feedback_resolution/`)

```bash
# Run all 5 supervisor feedback checks (5/5 PASS) and export supervisor_checks_summary.csv
octave-cli --no-gui --quiet --eval "addpath('09_supervisor_feedback_resolution/matlab'); run_all_supervisor_checks();"
```
See [`09_supervisor_feedback_resolution/README.md`](09_supervisor_feedback_resolution/README.md) and [`Supervisor_Feedback_Resolution_Report.pdf`](09_supervisor_feedback_resolution/Supervisor_Feedback_Resolution_Report.pdf) for complete Point 1–5 documentation, editable `.drawio`/Visio diagrams, and verified literature alignment.
