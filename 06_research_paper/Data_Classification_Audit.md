# Data Provenance Classification Audit & Executive Feasibility Verdict

**Study Title:** *Swimming Pool as Pumped Hydro Storage: Techno-Economic Optimization, Hierarchical Power Management, and Islanding Detection of a PV/Wind/Battery/Pumped-Hydro Nanogrid for Sustainable Hotel Electrification — Case Study: The Leela Palace, New Delhi, India*  
**Companion Manuscript:** [`Research_Paper_Complete.md`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/06_research_paper/Research_Paper_Complete.md)  
**Companion Reproducibility Package:** [`Reproducibility_Package_and_Tables.md`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/06_research_paper/Reproducibility_Package_and_Tables.md)

---

## 1. Standalone Executive Feasibility & Honest Pool-PHS Verdict

> **Bottom-Line Engineering Verdict for The Leela Palace, New Delhi**
>
> 1. **Rooftop Swimming Pool as Pumped Hydro Storage (`Pool-PHS` in `DS3` & `DS3-Ext`) — `NOT FEASIBLE` (Physical, Economic & Environmental Failure):**  
>    Even reusing the publicly verified 11th-floor rooftop infinity pool shell (`25.0 m × 9.0 m × 1.20 m = 270.0 m³`) with a generous overnight `0.40 m` drawdown (`90.0 m³`, `40.0 m` static head to Basement B3, `150 mm` SS 316L riser), fundamental gravitational physics ($E = \rho g V H$) yields only **`6.2157 kWh/cycle`** net electrical output (**`0.0367%`** of daily hotel electricity demand; **`31.7 seconds`** whole-hotel autonomy) at **`43.90%` round-trip efficiency**. Economically, its specific retrofit CAPEX (**`₹482,649/kWh` = `$5,712/kWh`**, **`16.6×`** commercial LiFePO₄ BESS) and negative DERC ToD arbitrage (`43.90%` RTE `< 66.67%` break-even → `-₹6,756/yr` operating loss) impose a **`+₹4.16M`** 25-year NPC penalty in `DS3` (`+₹24.56M` in `DS3-Ext`). Environmentally, the hygienic M30 concrete B3 sump and SS 316L riser create a **double carbon penalty**: **`1,257.0 gCO₂-eq/kWh_dis`** embodied (**`13.80×`** LiFePO₄ BESS and **`41.2%` dirtier than India's coal-heavy grid**) plus `1,137.6 gCO₂-eq/kWh_dis` grid RTE losses (`2,394.6 gCO₂-eq/kWh_dis` total), increasing 25-year hotel GHG emissions by **`+56.93 tCO₂-eq`** over `DS2` (`CPBT = ∞`). Operationally, it clashes with infinity-weir aesthetics (`±2 mm` crest), IS 1893 Seismic Zone IV slab fatigue, `4 bar` flood risk, luxury-suite acoustics, and NBC Part 4 fire-tank laws.
> 2. **Urban Rooftop Wind (`15 kW` VAWT in `DS2`) — `ECONOMICALLY UNVIABLE`:**  
>    New Delhi's Chanakyapuri urban wind regime (`2.47 m/s` at 10 m → `3.685 m/s` at 42 m hub, `-25%` turbulence) limits `3 × 5 kW` VAWTs to **`6.61%` capacity factor** (`8,691 kWh/yr`, LCOE `~₹65/kWh`), imposing a **`+₹7.30M`** NPC penalty over `DS1`. Although marginally carbon-positive against coal power (`-175.74 tCO₂-eq` / 25 yr), its abatement cost (`₹41,546/tCO₂e` = `$492/tCO₂e`) is ~20× utility renewable procurement.
> 3. **Recommended Bankable Roadmap (`DS1` + Basement Chilled-Water TES + Off-Site Green Open Access):**  
>    - **Immediate On-Site Core (`DS1` under Proposed `HPD` EMS):** `240.0 kWp` rooftop N-type TOPCon PV (`100%` self-consumed) + `400.0 kWh / 200.0 kW` liquid-cooled LiFePO₄ BESS cuts 25-year NPC by **`₹36.36M` (`$430.3k`)** (`LCOE = ₹11.7556/kWh`, `5.16 yr` SPP, `18.43%` IRR), shaves peak demand by `129.6 kW` (`1,200 → 1,075 kVA` CD), beats HOMER `LF`/`CC` by `₹8.58M–₹10.31M`, secures **`1.51 h`** Tier-1 `185 kW` critical islanded autonomy, and abates **`7,248.54 tCO₂-eq`** (`1.13 yr` CPBT, `6.73 DALYs` avoided).
>    - **Superior Water-Based Storage Retrofit:** Repurpose the identical `90.0 m³` Basement B3 tank as **stratified Chilled-Water Thermal Energy Storage (TES)** ($\Delta T = 8^\circ\text{C}$, $\text{COP} = 4.0$) to store **`209.30 kWh_el/cycle`** (**`33.7×`** gravity Pool-PHS) at **`20.3 gCO₂-eq/kWh_el`** embodied (**`61.8×`** cleaner) with zero rooftop pool impact.
>    - **Deep Decarbonization Beyond `5.6%` Roof Cap:** Procure off-site ISTS / Delhi Green Open Access solar-wind hybrid PPAs or DERC Group Net Metering paired with BWMR 2022 direct-recycling LFP contracts.
>    - **Islanding Certification Path:** Pair our three-tier passive ROCOF (`0.60 Hz/s`) + $\Delta\text{VUI}$ (`1.0%`) + `0.85 p.u.` LVRT blocker (`-72.7%` unbalanced hotel NDZ, `0%` nuisance trips) with an active perturbation layer (SFS/AFD) or NDMC Direct Transfer Trip (DTT) plus PHIL testing to satisfy IEEE 1547.1-2020 & BIS IS 16169 balanced-RLC certification.

---

## 2. Exhaustive Six-Category Epistemic Data Classification Ledger

To eliminate any ambiguity between measured site facts, external standards, engineering assumptions, Python-simulated results, proposed designs, and proprietary site gaps, every parameter class in this study is audited into six strict buckets below.

### Category (A): `[VERIFIED SITE DATA]` — Publicly Disclosed Facts for The Leela Palace, New Delhi
*Strictly verifiable via official property disclosures (`theleela.com`), project architect dossier (`smallwood-us.com`), and MoEF&CC / SEIAA Delhi environmental clearance filings (`environmentclearance.nic.in`):*
1. **Address & Exact Coordinates:** Africa Avenue, Diplomatic Enclave, Chanakyapuri, New Delhi – 110023; **`28.5801° N, 77.1894° E`**, ground elevation **`~215–216 m AMSL`** (opened April 2011; butterfly-plan Lutyens'/Mughal sandstone palace).
2. **Utility Jurisdiction:** **New Delhi Municipal Council (NDMC)** deemed distribution licensee, regulated by **DERC**.
3. **Plot & Built-Up Area Disclosures:** `~3.0 acres` (`12,140 m²`) plot; Smallwood architectural total BUA `~42,300 m²` (`~24,810 m²` above-ground hotel block + `~17,490 m²` 3-level basement parking for `540+` cars); MoEF&CC / SEIAA Delhi EC initial approved `40,682.61 m²` and expanded vertical submission `62,985.83 m²`.
4. **Storeys & Key Count:** Ground + `11–12` storeys above grade + `3` basement levels (`B1–B3`); **`254` total keys** (`229` guest rooms starting at `~51 m²` + `25` luxury suites).
5. **Verified Amenities:** Four signature restaurants (*The Qube, Jamavar, Le Cirque, MEGU*), 2 lounges/bars, Grand Ballroom (`391 m²` / `4,214 sq. ft.`), Royal Ballroom (`107 m²` / `1,147 sq. ft.`), `1,000 m²` outdoor lawn, ESPA Spa (`>502 m²` / `>5,400 sq. ft.`), EV charging bays.
6. **Verified Green Certifications:** **LEED Platinum** (June 2012, IGBC/USGBC) and **IFC EDGE Advanced** (`>41%` modeled energy savings vs. baseline).
7. **Verified 11th-Floor Rooftop Infinity Pool:** Located on the **11th floor**, temperature-controlled outdoor infinity-edge pool with published dimensions **`25.0 m length × 9.0 m width × 1.20 m depth`** (`225.0 m²` area; `270.0 m³` static water volume).

### Category (B): `[SECONDARY DATA]` — Authoritative Published Standards, Normals, Costs & Literature
*External published benchmarks, statutory rules, and peer-reviewed datasets — NOT measured at the Leela Palace meter:*
1. **Meteorology:** IMD Climatological Normals (1991–2020) for New Delhi Safdarjung (`25.30 °C` annual mean, `759.1 mm` rainfall, `59.4%` mean RH, `2.47 m/s` 10 m wind); NASA POWER / Solargis Global Solar Atlas New Delhi GHI (`1,794.35 kWh/m²/yr`, `4.92 kWh/m²/d`).
2. **Tariff, Policy & Macroeconomic Rates:** DERC FY 2021–22 NDMC Commercial HT (11 kV) schedule (`₹250/kVA/mo`, `₹8.50/kVAh`, `-3%` HV rebate, `+8%` Reg, `+5%` Tax, `±20%` May–Sep ToD, NDMC PPAC Petition 23/2024), DERC Net Metering `500 kW` cap, Delhi Solar Policy 2024 (`₹1/kWh × 5 yr` GBI), CERC WACC `9.21%`, RBI CPI `4.50%`, FX `₹84.50/USD`.
3. **Hospitality & Grid Carbon Benchmarks:** BEE ECBC 2017 Composite-climate hospitality tiers; USAID ECO-III (`279 kWh/m²/yr`); TERI/international 5-star end-use shares; CEA *CO₂ Baseline Database* v20.0 (`0.727 tCO₂/MWh` weighted, `0.962` OM, `0.552` BM, `0.757` CM) & v21.0 (`0.710`); CEA/PFC T&D losses (`17.63%` national, `~3.15%` NR HV, NDMC `12.8% / 8.4%`); IS 1893 Seismic Zone IV; NBC India Part 4 fire-reserve rules.
4. **Commercial Equipment Datasheets & 2025–26 Indian Market Costs:** Jinko `JKM580N-72HL4` (`580 Wp`, `22.45%`, `-0.29%/°C`, `45 °C` NOCT, `₹42,000/kWp`), `Aeolos-V 5 kW` VAWT (`₹371,800/kW`), modular liquid-cooled LiFePO₄ racks (`92%` DC RTE, `97%` PCS, `5,000` cycles / `15 yr`, `₹22,815/kWh` + `₹12,675/kW`), centrifugal pump (`80%`) / PAT (`74%`) / IE4 motor (`92%`) / AFE VFD (`96%`) efficiencies, SS 316L roughness `0.015 mm`.
5. **Control, Islanding & LCA Literature:** Villalva (2009), Hussein (1995), Heier (1998), Tremblay & Dessaint (2009), Guerrero (2011), Rodríguez (2007), Liserre (2005), Ye (2004), IEEE 1547-2018, IEEE 1547.1-2020, IEEE 519-2022, CEA DG Regs / BIS IS 16169, IEC 61000-2-2; ISO 14040/14044, ReCiPe 2016 (`Huijbregts 2017`), ICE v3.0, CIBSE TM65, IEA PVPS Task 12, Müller (2021), Jasper (2022), Peters (2017), Mallapragada (2019), Treyer & Bauer (2016), Ciez & Whitacre (2019), India BWMR & E-Waste Rules 2022 (all 89 refs independently web-verified).

### Category (C): `[ENGINEERING ASSUMPTION]` — Physically Bounded Modeling Estimates
*Explicitly disclosed assumptions bridging unavailable site-proprietary data, each stress-tested in sensitivity analysis:*
1. **Surrogate Conditioned Area & EPI Allocation:** Applying `~225 kWh/m²/yr` to `24,810 m²` hotel block + `~35 kWh/m²/yr` to `17,490 m²` ventilated basements (`PF = 0.98`, base `CD = 1,200 kVA`), swept `5.49–9.21 GWh/yr` in `S03`.
2. **Rooftop PV Usable Area & Derating:** Gross roof `3,400–4,200 m²` → net usable `1,600 m²` (`GCR 0.68`, `f_PV = 0.820`, `15° S` low-ballast tilt), swept `120–1,200 kWp` in `S15`.
3. **Urban Wind Shear & Turbulence Penalty:** Hellmann shear `α = 0.28`, `42 m` hub (`38 m` roof + `4 m` mast), `-25%` urban roof-edge turbulence derating (`η_urb = 0.75`), swept `0.70×–2.00×` wind speed in `S02`.
4. **Pool-PHS Hydraulic & Cost Assumptions:** Permissible overnight drawdown `Δh = 0.40 m` (`06:00–21:59 IST` daytime lockout), gross static head `H = 40.0 m` (swept `25–55 m` in `S11`), equivalent pipe length `55 m`, minor loss `ΣK = 6.0`, Case 1 retrofit CAPEX `₹3.00M`, Case 3 `₹18.00M` (swept `25–1,000 m³` in `S10`).
5. **Tariff & LCA Boundaries:** Base NDMC PPAC `22.0%` (`0%` DVB pension surcharge in Scenarios A/B; `7%` in Scenario C; swept in `S04`), export credit `₹5.00/kWh`, Tier-1 Critical Bus A = `185.0 kW`, combined NDMC 11 kV technical T&D loss `10.0%`, Pool-PHS `5%` site-installation allowance, three EoL recovery scenarios, and `50%` 25-year linear grid decarbonization.

### Category (D): `[CALCULATED/SIMULATED RESULT]` (`[CALCULATED / PYTHON-SIMULATED RESULT]`) — Explicit Separation from Unexecuted Commercial GUI Software
*All numerical outputs below were computed deterministically by open-source Python 3 scripts — **NOT** by commercial GUI software:*

| Computation Domain | Actual Executed Tool & Script | Commercial GUI Software **NOT Executed** (Explicit Non-Execution Audit) | Verified Quantitative Outputs |
| :--- | :--- | :--- | :--- |
| **Baseline Load & Pool-PHS Hydraulics** | Python 3 stdlib [`model_baseline_phs.py`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/02_baseline_and_phs/model_baseline_phs.py) (`SEED=20250101`) | None (native physics & surrogate synthesis) | `6,184,561.34 kWh/yr`, `1,119.83 kW` peak, `₹75.157M/yr` base bill, `4,496.18 tCO₂/yr`, Pool-PHS `6.2157 kWh` / `43.90%` RTE / `209.30 kWh_el` TES |
| **8,760 h Optimization & 17-Param Sensitivity** | Python 3 stdlib [`run_technoecon_sim.py`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/03_homer_technoecon/run_technoecon_sim.py) (`HOMER Pro Methodology Equivalent`) | **HOMER Pro GUI NOT executed** (full GUI replication guide provided in Mod 3 Sec 8) | `DS1` NPC `₹1,077.26M` (`-₹36.36M`, `5.16 yr` SPP, `18.43%` IRR); `DS2` `+₹7.30M`; `DS3` `+₹4.16M`; `HPD` beats `LF`/`CC` by `₹8.50–₹10.67M`; 92 sensitivity runs |
| **Control, 12-Mode EMS & Islanding NDZ** | Python 3 [`verify_control_models.py`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/04_simulink_control_ems/verify_control_models.py) (analytical/ODE verification; 6 watermarked figures) | **MATLAB/Simulink & Simscape Electrical GUI NOT executed** (`init_nanogrid_params.m` + 15-test blueprint supplied) | Villalva `R_s/R_sh`, Heier `0.4800`, LCL `1,798.8 Hz`, PHS ODE `6.2158 kWh`/`43.90%`, 12-mode `0.00 kW/kVAR` residuals, `-72.7%` unbalanced NDZ |
| **Cradle-to-Grave LCA & ReCiPe Climate Endpoints** | Python 3 [`run_lca_model.py`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/05_lca_environmental/run_lca_model.py) (ISO 14040/14044 simplified GWP + climate ReCiPe endpoints) | **SimaPro 9.x & licensed ecoinvent 3.x NOT executed** (non-climate ReCiPe midpoints strictly labeled Tier-2 `[SECONDARY DATA]`; SimaPro mapping in Mod 5 Sec 4.4) | `DS1` `-7,248.5 tCO₂e` (`1.13 yr` CPBT, `6.73 DALY`); Pool-PHS `1,257.0 g/kWh_dis` (`13.80×` LFP) & `+56.93 tCO₂e` net penalty; TES `20.3 g/kWh_el` |

### Category (E): `[PROPOSED DESIGN]` — Engineering Architectures & Control Systems Introduced
1. **Six Evaluated Nanogrid Configurations:** Grid-Only, PV-Only, `DS1` (recommended), `DS2` (conditional wind), `DS3` (locked Pool-PHS), `DS3-Ext` (`500 m³` multi-tank).
2. **Hybrid Electrical Topology:** `750 V` DC bus (`16 mF`), `415 V / 50 Hz` AC bus segmented into `185 kW` Tier-1 Critical Bus A vs. Sheddable Bus B, `425 kVA` bidirectional VSC + damped LCL filter, `414`-module `9S × 46P` PV Boost stage, `15 kW` VAWT PMSG stage, `400 kWh / 200 kW` LiFePO₄ Buck-Boost stage, and `15 kW` AC-coupled Pool-PHS AFE VFD (`15 s` water-hammer soft-ramp).
3. **Supervisory EMS & Protection:** Proposed `HPD` dispatch strategy; 3-layer 12-mode (`M01`–`M12`) hierarchical EMS with tiered `15% / 20% / 90%` SOC protection and `06:00–21:59 IST` pool amenity lockout; three-tier ROCOF + adaptive $\Delta\text{VUI}$ islanding detector with `0.85 p.u.` LVRT fault blocking and sub-Table-5 pre-synchronization (`0.05 Hz / 2% / 5°`).

### Category (F): `[EXPLICIT SITE UNKNOWNS]` — Confirmed Proprietary Public Data Gaps (Never Fabricated)
1. Actual monthly NDMC electricity bills, maximum demand indicator (MDI) logs, sanctioned contract demand (kVA), and 15-minute interval smart-meter records.
2. Exact architectural roof elevation in meters above ground grade and Lutyens' Delhi / Safdarjung Airport heritage height-clearance drawings.
3. Rooftop slab structural dead/live-load reserve (`kN/m²`), post-tensioned reinforcement layout, and waterproofing membrane specifications around the 11th-floor infinity pool.
4. Internal pool floor-slope profile, infinity-gutter balance tank volume, potable UGT volume, NBC fire-fighting tank capacity, pool heat-pump thermal rating, and chiller plant tonnage/COP schedules.
5. On-site anemometer wind measurements, backup diesel generator (DG) ratings/fuel logs, and any undisclosed existing rooftop solar installations.
