# Complete 25-Item Research Reproducibility Package & Master Technical Tables

**Study Title:** *Swimming Pool as Pumped Hydro Storage: Techno-Economic Optimization, Hierarchical Power Management, and Islanding Detection of a PV/Wind/Battery/Pumped-Hydro Nanogrid for Sustainable Hotel Electrification — Case Study: The Leela Palace, New Delhi, India*  
**Companion Manuscript:** [`Research_Paper_Complete.md`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/06_research_paper/Research_Paper_Complete.md)  
**Companion Audit Ledger:** [`Data_Classification_Audit.md`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/06_research_paper/Data_Classification_Audit.md)  
**Verification Standard:** 100% deterministic, zero-third-party-runtime Python 3 regeneration (all 15 CSVs byte-for-byte SHA-256 verified against Modules 1–5; 0 NaNs/Infs/blanks across `9,532` data rows; all 16 PNG figures generated and visually audited).

---

## Item 1: Master Assumptions Table (Cross-Study Locked Registry)

Every critical technical, meteorological, economic, control, and environmental assumption locked across Modules 1–5 is consolidated below with exact provenance tags:

| ID | Domain | Parameter | Locked Value & Units | Engineering Basis | Provenance Tag |
| :-: | :--- | :--- | :--- | :--- | :--- |
| **A01** | Site | Exact Coordinates & Elevation | `28.5801° N, 77.1894° E`, `216 m AMSL` | Africa Avenue, Chanakyapuri, New Delhi (distinct from city centroid) | `[VERIFIED SITE DATA]` |
| **A02** | Site | Building Scale & Keys | `254` keys (`229` rooms + `25` suites); `42,300 m²` BUA (`24,810 m²` hotel + `17,490 m²` 3 basements); EC `40,682.61` / `62,985.83 m²` | The Leela, Smallwood dossier, MoEF&CC / SEIAA Delhi filings | `[VERIFIED SITE DATA]` |
| **A03** | Site | Rooftop Infinity Pool Geometry | 11th floor, `25.0 m × 9.0 m × 1.20 m` → `225.0 m²`, `270.0 m³` static | Official property specification (`theleela.com`) | `[VERIFIED SITE DATA]` |
| **A04** | Load | Surrogate Annual Demand & EPI | `6,184,561.34 kWh/yr` (`16,944.00 kWh/d`, `706.00 kW` avg, `1,119.83 kW` peak, `LF = 0.6305`, `249.28 kWh/m²/yr` cond.) | 14-category bottom-up model calibrated to LEED Platinum / EDGE Advanced (`>41%` savings) & BEE ECBC 2017 (`SEED=20250101`) | `[CALCULATED/SIMULATED RESULT]` |
| **A05** | Climate | New Delhi Locked Meteorology | Annual GHI `1,794.35 kWh/m²/yr` (`4.92/d`), `POA 15°S = 1,897.14 kWh/m²/yr`, `T_mean = 25.30 °C`, Wind `10 m = 2.47 m/s`, `38 m = 3.58 m/s`, `42 m = 3.685 m/s` (`α = 0.28`) | IMD Safdarjung 1991–2020 normals + NASA POWER / Global Solar Atlas GHI anchor; urban shear `α = 0.28` | `[SECONDARY DATA]` / `[ENGINEERING ASSUMPTION]` |
| **A06** | Tariff | NDMC / DERC 11 kV HT (Scen B Base) | `PF = 0.98`, `-3%` HV rebate, `+8%` Reg, `+22%` PPAC, `+5%` Tax → Fixed `₹325.00/kVA/mo`, Energy `₹11.358 / ₹13.630 / ₹9.086/kWh` (May–Sep ToD `±20%`); Export `₹5.00/kWh`; `CD = 1,200 kVA` base | DERC FY 2021–22 Order + quarterly NDMC PPAC orders + DERC Net Metering Regs 2014 (`500 kW` cap) | `[SECONDARY DATA]` / `[CALCULATED/SIMULATED RESULT]` |
| **A07** | Econ | Macroeconomic & Discount Factors | `N = 25 yr`, `1 USD = ₹84.50 INR`, `i' = 9.21%` (CERC WACC), `f = 4.50%` (RBI CPI) → `i = 4.5072%`, `CRF_25 = 0.067489 yr⁻¹`, `PWF_25 = 14.8173 yr` | Fisher real discount rate & exact HOMER Pro financial equations | `[SECONDARY DATA]` / `[CALCULATED/SIMULATED RESULT]` |
| **A08** | PV | Rooftop PV Cap & Technology | `~1,600 m²` net roof (`GCR 0.68`) → **`240.0 kWp`** (`414 × 580 Wp` JKM580N-72HL4 TOPCon, `9S × 46P`, `208.7 kW_AC` inv, `f_PV = 0.820`, `1,450.84 kWh/kWp/yr`), CAPEX `₹42,000/kWp` | Commercial 2025–26 India C&I elevated rooftop pricing; bi-weekly Delhi wash (`₹650/kWp/yr`) | `[PROPOSED DESIGN]` / `[SECONDARY DATA]` |
| **A09** | Wind | Urban Rooftop VAWT Array | Conditional `15.0 kW` (`3 × 5 kW Aeolos-V` VAWT, `42 m` hub, `-25%` urban turbulence, `94%` elec → **`6.61%` CF**, `8,691 kWh/yr`), CAPEX `₹371,800/kW` (`$4,400/kW`), Life `20 yr` | One turbine per butterfly roof wing on `4 m` vibration-isolated tripod masts | `[PROPOSED DESIGN]` / `[ENGINEERING ASSUMPTION]` |
| **A10** | BESS | LiFePO₄ BESS Sizing & SOC Window | **`400.0 kWh / 200.0 kW`** (`2 × 200 kWh` liquid-cooled racks, `512 V`, `781.25 Ah`), `92%` DC / `86.56%` AC RTE, tiered SOC `15% / 20% / 90%` (`75%` DoD), `5,000` cycles / `15 yr`, CAPEX `₹22,815/kWh` + PCS `₹12,675/kW` | Sized for `185.0 kW × 1.5 h` Tier-1 Critical Bus A islanding autonomy (`1.51 h` DS1 / `1.54 h` DS3) & `<990 kW` peak shaving | `[PROPOSED DESIGN]` / `[SECONDARY DATA]` |
| **A11** | Pool-PHS | Case 1 Locked Rooftop Pool-PHS | `Δh = 0.40 m` (`d_min = 0.80 m`) → `90.0 m³` usable, `120.0 m³` B3 sump, `H = 40.0 m`, `55 m × DN150` SS 316L (`h_loss = 0.7955 m`), `Q = 20 L/s`, `15 kW` AFE VFD (`11.328 / 4.973 kW`), **`6.2157 kWh`**, **`43.90%` RTE**, `06:00–21:59` amenity lockout, CAPEX `₹3.00M` (`$5,712/kWh`) | Colebrook–White / Darcy–Weisbach hydraulics + PAT BEP; `15 s` VFD ramp cuts water hammer `126.9 m → 0.42 m` | `[PROPOSED DESIGN]` / `[ENGINEERING ASSUMPTION]` |
| **A12** | Control | Bus Voltages, EMS & Protection | `750 V` DC bus (`677.69 V` SPWM min, `16 mF`), `415 V / 50 Hz` AC, `425 kVA` VSC (`LCL f_res = 1,798.8 Hz`), `438.7 kVA` Agg DER (`0–500 kVA` IEEE 1547 Table 5), Tier 1 ROCOF `2.2/3.2 Hz/s`, Tier 2 `0.60 Hz/s ∧ ΔVUI > 1.0% ∧ V1 > 0.85 pu`, `80 ms` confirm, `300 s` resync | IEEE Std 1547-2018, IEEE 1547.1-2020, IEEE 519-2022, CEA DG Regs, BIS IS 16169, IEC 61000-2-2 | `[PROPOSED DESIGN]` / `[SECONDARY DATA]` |
| **A13** | LCA | Dual India Grid Carbon & BOM Factors | Direct Scope 2 **`0.7270 kg/kWh`** (CEA v20.0); Full NDMC 11 kV LCA **`0.8900 kgCO₂e/kWh`** (`10%` T&D + `+0.0822` upstream coal); ReCiPe 2016 CFs `9.28×10⁻⁷ DALY/kg`, `2.8000765×10⁻⁹ species·yr/kg`; ICE v3.0 / CIBSE TM65 / IEA PVPS / Jasper 2022 BOMs | ISO 14040/14044; India BWMR 2022 & E-Waste Rules 2022 (`CEEW14`); 3 EoL pathways & 5 grid trajectories | `[SECONDARY DATA]` / `[CALCULATED/SIMULATED RESULT]` |

---

## Item 2: Master Source-Data Table (Verified Primary & Institutional Portals)

| Source Category | Authoritative Portal / Standard / Benchmark | Exact Verified URL / DOI | Consuming Modules |
| :--- | :--- | :--- | :---: |
| **Hotel Physical Specs** | The Leela Palace, New Delhi Official Portal (`254` keys, `25×9×1.2 m` pool, LEED Platinum, EDGE Advanced) | `https://www.theleela.com/the-leela-palace-new-delhi` | `01`, `02`, `04`, `05`, `06` |
| **Architectural Areas** | Smallwood, Reynolds, Stewart, Stewart Project Dossier (`42,300 m²`, `24,810 m²` hotel, `17,490 m²` basements) | `https://www.smallwood-us.com/` | `01`, `02`, `06` |
| **Environmental Clearances** | MoEF&CC / SEIAA Delhi Portal (`12,140 m²` plot, `40,682.61` & `62,985.83 m²` EC filings) | `https://environmentclearance.nic.in/` | `01`, `02`, `03`, `06` |
| **Climatology & Weather APIs** | IMD Normals (1991–2020), NASA POWER Hourly Point API, JRC PVGIS v5.3 TMY API, Global Solar Atlas | `https://mausam.imd.gov.in/`, `https://power.larc.nasa.gov/`, `https://re.jrc.ec.europa.eu/pvg_tools/en/`, `https://globalsolaratlas.info/` | `01`, `02`, `03`, `06` |
| **Utility Tariff & Solar Policy** | DERC FY 2021–22 NDMC Order, PPAC Orders (Pet. 23/2024), Net Metering 2014, Delhi Solar Policy 2024, MNRE | `https://www.derc.gov.in/`, `https://www.ndmc.gov.in/`, `https://solar.delhi.gov.in/`, `https://mnre.gov.in/` | `01`, `02`, `03`, `04`, `06` |
| **Building Energy Benchmarks** | BEE ECBC 2017 Composite-Climate Hospitality Tiers | `https://beeindia.gov.in/` | `01`, `02`, `06` |
| **Grid Emission Factors & Losses** | CEA *CO₂ Baseline Database* v20.0 (`0.727`) & v21.0 (`0.710`); CEA General Review (`17.63%` T&D) | `https://cea.nic.in/cdm-co2-baseline-database/?lang=en` | `01`, `02`, `03`, `05`, `06` |
| **Interconnection & PQ Standards** | IEEE Std 1547-2018, IEEE 1547.1-2020, IEEE 519-2022, CEA DG Regs, BIS IS 16169:2019, IEC 61000-2-2 | `10.1109/IEEESTD.2018.8332112`, `10.1109/IEEESTD.2020.9097534`, `https://cea.nic.in/` | `01`, `04`, `06` |
| **LCA Standards, LCIA & Waste Rules** | ISO 14040/14044, ReCiPe 2016 (`Huijbregts 2017`), ICE v3.0, CIBSE TM65, IEA PVPS Task 12, India BWMR & E-Waste 2022 | `10.1007/s11367-016-1246-y`, `https://circularecology.com/embodied-carbon-footprint-database.html`, `https://cpcb.gov.in/` | `01`, `05`, `06` |

---

## Items 3–17: Complete Downloadable CSV Dataset Catalog (All 15 Verified CSVs — `9,532` Total Rows)

All 15 verified CSVs are bundled verbatim (100% SHA-256 byte-for-byte identical) in [`06_research_paper/csv_deliverables/`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/06_research_paper/csv_deliverables/):

| Pkg Item | Bundle Role | Filename (Clickable Deliverable Copy & Canonical Source) | Dimensions | Size (Bytes) | SHA-256 Prefix (16 hex) | Contents Summary |
| :-: | :---: | :--- | :---: | :---: | :---: | :--- |
| **Item 3** | Core 1 | [Baseline_Load_Profile.csv](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/06_research_paper/csv_deliverables/Baseline_Load_Profile.csv) *(src: [02](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/02_baseline_and_phs/Baseline_Load_Profile.csv))* | `24 × 21` | `4,015` | `407ec59227f18e9e` | 24h annual-avg hotel load across all 14 categories + `Total_kW` + 4 seasonal 24h columns |
| **Item 4** | Core 2 | [Monthly_Load_Profile.csv](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/06_research_paper/csv_deliverables/Monthly_Load_Profile.csv) *(src: [02](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/02_baseline_and_phs/Monthly_Load_Profile.csv))* | `12 × 16` | `1,648` | `685152008693c7e9` | 12-month temp, CDD, energy (`6,184,561.34 kWh`), peak kW/kVA, LF, 3-scenario bills, CEA CO₂ |
| **Item 5** | Core 3 | [Meteorological_Data_or_Data_Extraction_Guide.csv](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/06_research_paper/csv_deliverables/Meteorological_Data_or_Data_Extraction_Guide.csv) *(src: [02](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/02_baseline_and_phs/Meteorological_Data_or_Data_Extraction_Guide.csv))* | `12 × 18` | `7,048` | `b1e4e3987cca8215` | Locked 12-month New Delhi IMD + GHI climatology + NASA POWER & PVGIS v5.3 API strings |
| **Item 6** | Core 4 | [HOMER_Input_Assumptions.csv](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/06_research_paper/csv_deliverables/HOMER_Input_Assumptions.csv) *(src: [03](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/03_homer_technoecon/HOMER_Input_Assumptions.csv))* | `25 × 8` | `4,471` | `85a8e2903116d9cc` | 25 locked economic, climate, tariff, search-space, dispatch & constraint inputs |
| **Item 7** | Core 5 | [PV_Battery_Wind_PHS_Parameters.csv](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/06_research_paper/csv_deliverables/PV_Battery_Wind_PHS_Parameters.csv) *(src: [03](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/03_homer_technoecon/PV_Battery_Wind_PHS_Parameters.csv))* | `26 × 7` | `5,313` | `90c24b41d9e43440` | 26 component technical & 2025–26 Indian market cost parameters across PV/Wind/BESS/PHS/Grid |
| **Item 8** | Core 6 | [MATLAB_Simulink_Parameters.csv](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/06_research_paper/csv_deliverables/MATLAB_Simulink_Parameters.csv) *(src: [04](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/04_simulink_control_ems/MATLAB_Simulink_Parameters.csv))* | `72 × 8` | `12,076` | `c4da2f0e0f8ee4bc` | 72 synchronized dynamic control, converter, LCL, DDSRF-PLL, ROCOF+VUI & Table 5 sync parameters |
| **Item 9** | Core 7 | [Sensitivity_Analysis_Inputs.csv](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/06_research_paper/csv_deliverables/Sensitivity_Analysis_Inputs.csv) *(src: [03](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/03_homer_technoecon/Sensitivity_Analysis_Inputs.csv))* | `17 × 7` | `3,511` | `487c446a51d2b312` | Exact sweep bounds and rationales for all 17 sensitivity parameters (`S01`–`S17`) |
| **Item 10** | Supp 1 | [Hourly_8760_Load_Profile.csv](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/06_research_paper/csv_deliverables/Hourly_8760_Load_Profile.csv) *(src: [02](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/02_baseline_and_phs/Hourly_8760_Load_Profile.csv))* | `8,760 × 11` | `511,399` | `8a8c412192e259b3` | Full 8,760-hour surrogate hotel load, calibrated TMY weather & DERC ToD flags |
| **Item 11** | Supp 2 | [PHS_Design_Calculations.csv](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/06_research_paper/csv_deliverables/PHS_Design_Calculations.csv) *(src: [02](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/02_baseline_and_phs/PHS_Design_Calculations.csv))* | `50 × 10` | `8,661` | `e48341a417d7b31f` | 50-row Darcy–Weisbach, Colebrook–White, PAT/pump, RTE & TES comparison across Cases 1, 2 & 3 |
| **Item 12** | Supp 3 | [DS1_DS2_DS3_Comparison.csv](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/06_research_paper/csv_deliverables/DS1_DS2_DS3_Comparison.csv) *(src: [03](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/03_homer_technoecon/DS1_DS2_DS3_Comparison.csv))* | `10 × 49` | `4,819` | `d3ed128173d0ec4a` | Complete 49-KPI matrix across Grid-Only, PV-Only, DS1/DS2/DS3/DS3-Ext & LF/CC/HPD dispatch |
| **Item 13** | Supp 4 | [Sensitivity_Analysis_Results.csv](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/06_research_paper/csv_deliverables/Sensitivity_Analysis_Results.csv) *(src: [03](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/03_homer_technoecon/Sensitivity_Analysis_Results.csv))* | `92 × 22` | `19,933` | `cb2d75aece71b2ed` | All 92 simulated 8,760-hour runs across `S01`–`S17` with 22 KPIs per run |
| **Item 14** | Supp 5 | [EMS_Decision_Table.csv](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/06_research_paper/csv_deliverables/EMS_Decision_Table.csv) *(src: [04](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/04_simulink_control_ems/EMS_Decision_Table.csv))* | `12 × 14` | `5,766` | `a9e7a203c12dd9d0` | Complete 12-mode (`M01`–`M12`) hierarchical EMS triggers, voltage bands & converter actions |
| **Item 15** | Supp 6 | [Islanding_Test_Scenarios.csv](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/06_research_paper/csv_deliverables/Islanding_Test_Scenarios.csv) *(src: [04](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/04_simulink_control_ems/Islanding_Test_Scenarios.csv))* | `16 × 18` | `5,954` | `88bfb86bae20b299` | 16 islanding, balanced RLC (`Q_f=1.0, 2.5`) & nuisance-trip immunity scenarios (`IS-01`–`IS-16`) |
| **Item 16** | Supp 7 | [LCA_Assumptions_and_Results.csv](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/06_research_paper/csv_deliverables/LCA_Assumptions_and_Results.csv) *(src: [05](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/05_lca_environmental/LCA_Assumptions_and_Results.csv))* | `362 × 9` | `74,473` | `66b2b7b7ffb2239e` | Complete BOM inventories, 10-config 25-yr LCA, storage FU3, ReCiPe endpoints & EoL/grid sweeps |
| **Item 17** | Supp 8 | [literature_table.csv](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/06_research_paper/csv_deliverables/literature_table.csv) *(src: [01](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/01_site_lit_data/literature_table.csv))* | `42 × 8` | `24,263` | `34119fc838be947a` | Structured 42-study verified literature synthesis table across all 14 domains |

---

## Items 18–20: Reproducible Computational Codebase & MATLAB Script Catalog

| Pkg Item | File Path | Language / Lines | SHA-256 Prefix | Role & Deterministic Outputs |
| :-: | :--- | :---: | :---: | :--- |
| **Item 18a** | [`02_baseline_and_phs/model_baseline_phs.py`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/02_baseline_and_phs/model_baseline_phs.py) | Python 3 (`1,180` lines) | `b7a4870df9ee91aa` | Generates Items 3, 4, 5, 10, 11 (`SEED = 20250101`, stdlib-only); exact `0.000000 kWh` closure |
| **Item 18b** | [`03_homer_technoecon/run_technoecon_sim.py`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/03_homer_technoecon/run_technoecon_sim.py) | Python 3 (`2,428` lines) | `2f695fedafb4c7be` | 8,760h HOMER-equivalent optimizer + 17-param sweep; generates Items 6, 7, 9, 12, 13 + 6 PNGs |
| **Item 19a** | [`04_simulink_control_ems/init_nanogrid_params.m`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/04_simulink_control_ems/init_nanogrid_params.m) | MATLAB (`233` lines) | `484908d3b003cdea` | Ready-to-run MATLAB R2022b+ / Simscape Electrical workspace parameter initializer |
| **Item 19b** | [`04_simulink_control_ems/verify_control_models.py`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/04_simulink_control_ems/verify_control_models.py) | Python 3 (`1,826` lines) | `70f0f8101d68d621` | Analytical/ODE control, EMS & NDZ verifier; generates Item 8, Item 19a + 6 watermarked PNGs/SVGs |
| **Item 20a** | [`05_lca_environmental/run_lca_model.py`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/05_lca_environmental/run_lca_model.py) | Python 3 (`1,833` lines) | `6deb4c4383c4af8e` | ISO 14040/14044 cradle-to-grave LCA engine; generates Item 16 + 4 high-DPI PNGs |
| **Item 20b** | [`06_research_paper/verify_paper_integrity.py`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/06_research_paper/verify_paper_integrity.py) | Python 3 (`283` lines) | `4392785bf744580c` | Automated manuscript auditor checking all 32 sections, 1-to-1 `[1]`–`[89]` citations, locked metrics & 15 CSV hashes |

---

## Item 21: Complete Figure List (16 Generated PNG Figures + 26 Simulink Plot Specifications)

### 21A. All 16 Generated, Visually Audited Publication-Quality PNG Figures

| Paper Fig | Module & File Link | Size (Bytes) | SHA-256 Prefix | Provenance & Disclosure Tag |
| :-: | :--- | :---: | :---: | :--- |
| **Fig 26.1** | [03_homer_technoecon/figures/fig1_npc_lcoe_comparison.png](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/03_homer_technoecon/figures/fig1_npc_lcoe_comparison.png) | `134,667` | `4aa4ab5f7c56dac2` | Python HOMER-Equivalent (`[CALCULATED/SIMULATED RESULT]`) |
| **Fig 26.2** | [03_homer_technoecon/figures/fig2_monthly_energy_balance.png](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/03_homer_technoecon/figures/fig2_monthly_energy_balance.png) | `140,784` | `9809cd1f6da855c3` | Python HOMER-Equivalent (`[CALCULATED/SIMULATED RESULT]`) |
| **Fig 26.3** | [03_homer_technoecon/figures/fig3_dispatch_strategy_comparison.png](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/03_homer_technoecon/figures/fig3_dispatch_strategy_comparison.png) | `198,490` | `8a2828561295cbf4` | Python HOMER-Equivalent (`[CALCULATED/SIMULATED RESULT]`) |
| **Fig 26.4** | [03_homer_technoecon/figures/fig4_wind_resource_vs_turbine_curve.png](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/03_homer_technoecon/figures/fig4_wind_resource_vs_turbine_curve.png) | `133,792` | `2fcd97b222b98956` | Python HOMER-Equivalent (`[CALCULATED/SIMULATED RESULT]`) |
| **Fig 26.5** | [04_simulink_control_ems/figures/fig01_pv_inccond_mppt_verification.png](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/04_simulink_control_ems/figures/fig01_pv_inccond_mppt_verification.png) | `84,130` | `0885fc21d6d71a41` | Watermarked Python Analytical Verification (NOT Simulink GUI) |
| **Fig 26.6** | [04_simulink_control_ems/figures/fig02_wind_cp_pmsg_verification.png](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/04_simulink_control_ems/figures/fig02_wind_cp_pmsg_verification.png) | `99,887` | `a76c1cf4d1a805a4` | Watermarked Python Analytical Verification (NOT Simulink GUI) |
| **Fig 26.7** | [04_simulink_control_ems/figures/fig03_bess_shepherd_soc_verification.png](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/04_simulink_control_ems/figures/fig03_bess_shepherd_soc_verification.png) | `79,669` | `e9998e0014e30d6d` | Watermarked Python Analytical Verification (NOT Simulink GUI) |
| **Fig 26.8** | [04_simulink_control_ems/figures/fig04_pool_phs_hydraulic_dynamics.png](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/04_simulink_control_ems/figures/fig04_pool_phs_hydraulic_dynamics.png) | `52,826` | `3a406ec185444c68` | Watermarked Python Analytical Verification (NOT Simulink GUI) |
| **Fig 26.9** | [04_simulink_control_ems/figures/fig05_ems_12mode_power_balance.png](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/04_simulink_control_ems/figures/fig05_ems_12mode_power_balance.png) | `45,876` | `0a9c8ea6201a6472` | Watermarked Python Analytical Verification (NOT Simulink GUI) |
| **Fig 26.10** | [04_simulink_control_ems/figures/fig06_islanding_ndz_rocof_vui.png](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/04_simulink_control_ems/figures/fig06_islanding_ndz_rocof_vui.png) | `77,632` | `26f59863a1911bee` | Watermarked Python Analytical Verification (NOT Simulink GUI) |
| **Fig 26.11** | [05_lca_environmental/figures/fig1_embodied_vs_operational_carbon.png](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/05_lca_environmental/figures/fig1_embodied_vs_operational_carbon.png) | `225,652` | `44b54167cb5189ab` | Python ISO 14040/14044 Simplified LCA (NOT SimaPro GUI) |
| **Fig 26.12** | [05_lca_environmental/figures/fig2_lifecycle_carbon_intensity_and_cpbt.png](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/05_lca_environmental/figures/fig2_lifecycle_carbon_intensity_and_cpbt.png) | `266,534` | `5e2c52ccef58dbe0` | Python ISO 14040/14044 Simplified LCA (NOT SimaPro GUI) |
| **Fig 26.13** | [05_lca_environmental/figures/fig3_storage_lca_lfp_vs_pool_phs.png](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/05_lca_environmental/figures/fig3_storage_lca_lfp_vs_pool_phs.png) | `278,407` | `2adfddba949ff85e` | Python ISO 14040/14044 Simplified LCA (NOT SimaPro GUI) |
| **Fig 28.1** | [03_homer_technoecon/figures/fig5_tornado_sensitivity_npc_lcoe.png](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/03_homer_technoecon/figures/fig5_tornado_sensitivity_npc_lcoe.png) | `136,270` | `e3ce8433de0c0351` | Python HOMER-Equivalent (`[CALCULATED/SIMULATED RESULT]`) |
| **Fig 28.2** | [03_homer_technoecon/figures/fig6_spider_sensitivity_multi_metric.png](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/03_homer_technoecon/figures/fig6_spider_sensitivity_multi_metric.png) | `208,275` | `f76c0b29f489748a` | Python HOMER-Equivalent (`[CALCULATED/SIMULATED RESULT]`) |
| **Fig 28.3** | [05_lca_environmental/figures/fig4_eol_recycling_and_grid_sensitivity.png](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/05_lca_environmental/figures/fig4_eol_recycling_and_grid_sensitivity.png) | `230,642` | `525d91ab450c38fc` | Python ISO 14040/14044 Simplified LCA (NOT SimaPro GUI) |

### 21B. Complete 26 MATLAB/Simulink Reproducible Plot Specifications (`P01`–`P26`)

*(Detailed quantitative axes, expected physics, and pass criteria mirrored from [`04_simulink_control_ems/simulink_ems_islanding_report.md`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/04_simulink_control_ems/simulink_ems_islanding_report.md) Section 9.3; zero fabricated Simulink waveforms claimed.)*

| Plot ID | Plot Specification | Linked Test | Pass Criterion | Analytical Companion |
| :-: | :--- | :---: | :--- | :---: |
| **P01–P03** | PV $I$-$V$/$P$-$V$ across Delhi $(G,T_c)$; IncCond $P_{pv}(t)$ vs. $P_{mpp}$; Boost duty $d_{pv}$ & $i_{L,pv}$ | `T01` | $P_{mpp}(65^\circ\text{C})=210.58\text{ kW}$; eff `≥99.0%`; settle `<80 ms`; ripple `≤8%` | `fig01` |
| **P04–P05** | Wind Heier $C_p(\lambda,\beta)$; PMSG $\omega_m, T_e, P_w$ tracking & cut-in hysteresis | `T02` | $C_{p,\max}=0.4800 @ 8.10$; VAWT clamp `15 kW`; zero chatter `<2.3 m/s` | `fig02` |
| **P06–P07** | LiFePO₄ Shepherd $V_{\text{bat}}$ vs. SOC; BESS $i_{\text{bat}}, P_{\text{bat}}, \text{SOC}(t)$ limits | `T03`/`T04` | Validates `15%/20%/90%` SOC; `≤0.5C` chg / `≤1.0C` dis; zero limit breach | `fig03` |
| **P08–P10** | Pool-PHS $h_u(t), h_l(t)$; static vs. dynamic heads; 15 s VFD soft-ramp $P_{\text{phs}}(t)$ | `T05`/`T06` | `0.42 m` surge $\ll 126.9\text{ m}$; `43.90%` RTE within `0.5%`; zero `LHH`/`LLL` breach | `fig04` |
| **P11–P13** | DC bus $V_{dc}(t)$ transients; 12-mode EMS power balance; Mode ID vs. NDMC ToD | `T01`/`T07`/`T14`/`T15` | $V_{dc} \in [700,800]\text{ V}$ (`±3%` SS); residual `<0.1%`; zero mode chatter | `fig05` |
| **P14–P15** | PCC $v_{abc}, i_{abc}$ during outage; Critical Bus A vs. Shed Bus B active powers | `T08`/`T09` | `Bus B` shed `≤60 ms`; `Bus A` voltage recovery `<40 ms` | `T08`–`T09` |
| **P16–P21** | PCC $f, \text{ROCOF}$; $|V_1|, |V_2|, \Delta\text{VUI}$; nested NDZ plane; Cat II RT (`IS-11`); Chiller/SLG immunity (`IS-13`/`IS-15`); Balanced RLC (`IS-07`/`IS-08`) | `T10` | Unbalanced clear `95–130 ms ≪ 2.0 s`; `0%` nuisance trips; honest passive NDZ vs. active SFS | `fig06` |
| **P22–P26** | DDSRF-PLL under 15% unbalance; Table 5 sync window $(\Delta f,\Delta V,\Delta\theta)$; bumpless $i_d,i_q$ & `300 s` ramp; 50th-order FFT vs. Table 26; global conservation residual | `T11`–`T15` | PLL ripple `<0.02 Hz`; closure inside `0.05 Hz/2%/5°`; `TRD < 5.0%`; residual `<0.1%` | `T11`–`T15` |

---

## Item 22: Complete Manuscript & Module Table List

| Table ID | Location | Title & Scope |
| :--- | :--- | :--- |
| **Table 4.1** | `Research_Paper_Complete.md` Sec 4.1 | Upfront Multi-Domain Research Feasibility Assessment for The Leela Palace, New Delhi |
| **Table 6.1** | `Research_Paper_Complete.md` Sec 6 | Representative 16-Study Literature Comparison Table (pointer to 42-row `literature_table.csv`) |
| **Table 7.1** | `Research_Paper_Complete.md` Sec 7 | Formal 9-Dimension Cross-Domain Research Gap Matrix (20 benchmark rows + Present Study) |
| **Table 9.1** | `Research_Paper_Complete.md` Sec 9.1 | Verified Physical, Architectural & Regulatory Profile vs. Explicit Site Unknowns |
| **Table 10.1** | `Research_Paper_Complete.md` Sec 10.1 | Bottom-Up 14-Category Luxury Hotel Annual Electrical Load Breakdown (`6,184,561.34 kWh/yr`) |
| **Table 10.2** | `Research_Paper_Complete.md` Sec 10.2 | Exact 12-Month Surrogate Load, CDD, NDMC/DERC Scenario B Bill & CEA v20.0 CO₂ Table |
| **Table 10.3** | `Research_Paper_Complete.md` Sec 10.2 | Three-Scenario NDMC / DERC 11 kV HT Baseline Annual Electricity Bills (Scenarios A, B, C) |
| **Table 11.1** | `Research_Paper_Complete.md` Sec 11.1 | Locked 12-Month New Delhi IMD (1991–2020) & GHI (`1,794.35 kWh/m²/yr`) Meteorological Baseline |
| **Table 17.1** | `Research_Paper_Complete.md` Sec 17.2 | Quantitative Comparison of Pool-PHS Cases 1, 2, 3 vs. Chilled-Water TES Benchmark |
| **Table 21.1** | `Research_Paper_Complete.md` Sec 21.2 | Complete 12-Mode (`M01`–`M12`) Hierarchical EMS Operating Decision Matrix |
| **Table 27.1** | `Research_Paper_Complete.md` Sec 27.1 | Master 25-KPI Comparative Matrix Across Grid-Only, PV-Only, DS1, DS2, DS3 & DS3-Ext |
| **Table 27.2** | `Research_Paper_Complete.md` Sec 27.2 | Dispatch Strategy (`LF`/`CC`/`HPD`) & Storage Technology (`LiFePO₄`/`Pool-PHS`/`TES`) Synthesis |
| **Table 28.1** | `Research_Paper_Complete.md` Sec 28.1 | Complete 17-Parameter Techno-Economic Sensitivity Summary (`S01`–`S17`, 92 Runs) |
| **Aux Tables** | Modules 1–5 Reports | Detailed BOM tables (Mod 5 Sec 2.3–2.4), SimaPro mapping (Mod 5 Sec 4.4), 12-mode verified operating points (Mod 4 Sec 10.2), IEEE 1547 compliance gap table (Mod 4 Sec 7.7), 0–30 kW wind sweep (Mod 3 Sec 6.1) |

---

## Item 23: Master Research Paper-Ready Equations Index

| Manuscript Eq. | Governing Physics / Control / Economic / LCA Relation | Exact Source Module Mapping |
| :---: | :--- | :--- |
| **Eq. (1)** | Minimum DC-Bus Voltage bounds for 415 V AC (`677.69 V` SPWM, `586.90 V` SVPWM → `750 V` nominal) | Mod 4 Eqs. (1)–(3) |
| **Eqs. (2)–(5)** | Villalva Single-Diode PV model, Delhi thermal NOCT shift, POA transposition & clipped AC output | Mod 3 Eqs. (1)–(3); Mod 4 Eqs. (4)–(7) |
| **Eqs. (6)–(7)** | PV Boost DC-DC CCM state-space & Variable-Step IncCond MPPT law | Mod 4 Eqs. (8)–(14) |
| **Eqs. (8)–(12)** | Wind aerodynamic power, Heier $C_p(\lambda,\beta)$, urban turbulence derating, PMSG $d$-$q$ & Optimum-Torque MPPT | Mod 3 Eqs. (4)–(5); Mod 4 Eqs. (15)–(22) |
| **Eqs. (13)–(16)** | Tremblay–Dessaint LiFePO₄ Shepherd model, directional Coulomb counting & Buck-Boost state-space | Mod 3 Eqs. (6)–(7); Mod 4 Eqs. (23)–(30) |
| **Eqs. (17)–(22)** | Pool-PHS $E_{\text{grav}} = \rho g V H$, Colebrook–White $f_D$, Darcy–Weisbach $h_f+h_m$, PAT/pump powers & `43.90%` RTE | Mod 2 Sec 6.1; Mod 3 Eqs. (8)–(9); Mod 4 Eqs. (31)–(39) |
| **Eq. (23)** | Strict 8,760-hour AC-bus energy conservation (`< 10⁻³ kWh` annual closure) | Mod 3 Eq. (10) |
| **Eqs. (24)–(26)** | Fisher real discount (`4.5072%`), `CRF_25 = 0.067489`, NPC, LCOE, HOMER RF, Real IRR | Mod 3 Eqs. (11)–(14) |
| **Eqs. (27)–(28)** | 12-Mode Hierarchical EMS DC-bus & AC-bus active/reactive power conservation | Mod 4 Eqs. (40)–(43) |
| **Eq. (29)** | Fortescue symmetrical components, $\text{VUI}(t)$ & adaptive $\Delta\text{VUI}(t)$ | Mod 4 Eqs. (44)–(50) |
| **Eqs. (30)–(31)** | Interlinking VSC $d$-$q$ vector control, LCL filter & DDSRF-PLL | Mod 4 Eqs. (51)–(56) |
| **Eqs. (32)–(34)** | ISO 14040/14044 25-year cradle-to-grave carbon conservation, CI, CPBT & ReCiPe 2016 `DALY` / `species·yr` | Mod 5 Sec 3 (Eqs. 1–7) |

---

## Item 24: Unified Master References Cross-Walk (`[1]`–`[89]`)

To guarantee zero citation drift between individual technical module reports and the integrated manuscript, all 89 deduplicated verified references map 1-to-1 as follows:
- **Manuscript `[1]`–`[46]`:** Identical 1-to-1 numbering to [`01_site_lit_data/references_verified.md`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/01_site_lit_data/references_verified.md) `[1]`–`[46]` (including corrected `[32]` Wang et al. 2020).
- **Manuscript `[47]`–`[49]`:** Official site verification sources from `01_site_lit_data/references_verified.md` (The Leela Palace portal `[47]`, Smallwood architectural dossier `[48]`, MoEF&CC / SEIAA Delhi EC portal `[49]`).
- **Manuscript `[50]`–`[59]`:** The 10 unique control, power-electronics, and standards references from `04_simulink_control_ems/simulink_ems_islanding_report.md` Section 11 (`[50]` IEEE 519-2022, `[51]` CEA DG Connectivity & BIS IS 16169, `[52]` IEC 61000-2-2, `[53]` Villalva 2009, `[54]` Hussein 1995, `[55]` Heier 1998, `[56]` Tremblay & Dessaint 2009, `[57]` Rodríguez 2007, `[58]` Liserre 2005, `[59]` Ye 2004; Mod 4 duplicate refs 1, 2, 10, 13, 14 merged into `[23]`, `[24]`, `[20]`, `[29]`, `[30]`).
- **Manuscript `[60]`–`[89]`:** The 30 unique LCA, inventory, Indian T&D loss, and waste-regulation references from `05_lca_environmental/lca_environmental_report.md` Section 9 (`[60]` Frischknecht/IEA PVPS through `[89]` Dolan & Heath 2012, preserving exact corrected `[64]` Treyer & Bauer 2016 Vol. 21 No. 9 and `[74]` Jasper et al. 2022; Mod 5 duplicate refs 1, 2–3, 5, 13, 17 merged into `[37]`, `[42]`, `[43]`, `[39]`, `[38]`).

---

## Item 25: End-to-End Reproducibility Checklist & Verification Commands

Any researcher with Python 3.9+ can deterministically reproduce the entire quantitative pipeline (all 15 CSVs and all 16 figures) and verify 100% byte-level and manuscript integrity using these exact commands from `/Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/`:

```bash
# 1. Regenerate Module 2 Baseline Load & Pool-PHS CSVs (5 CSVs, SEED=20250101)
python3 02_baseline_and_phs/model_baseline_phs.py

# 2. Regenerate Module 3 8760h HOMER-Equivalent Optimization, 17-Param Sensitivity & 6 PNGs
python3 03_homer_technoecon/run_technoecon_sim.py

# 3. Regenerate Module 4 Control/EMS/NDZ Verification, init_nanogrid_params.m & 6 PNGs/SVGs
python3 04_simulink_control_ems/verify_control_models.py

# 4. Regenerate Module 5 Cradle-to-Grave LCA CSV (362 rows) & 4 PNGs
python3 05_lca_environmental/run_lca_model.py

# 5. Execute Independent Cross-Module Consistency Audit (Modules 1-5)
python3 07_verification/audit_cross_module.py

# 6. Execute Manuscript Citation, Structure, Metric & CSV-Bundle Integrity Audit
python3 06_research_paper/verify_paper_integrity.py
```

**Reproducibility Sign-Off Criteria:**
- [x] All 4 computational Python scripts execute with exit code `0` and zero third-party dependency errors.
- [x] All 15 CSVs in `06_research_paper/csv_deliverables/` match their canonical module sources with 100% identical SHA-256 hashes (`9,532` data rows, `0` NaNs/Infs/blanks).
- [x] All 32 required numbered sections exist in exact sequence in `Research_Paper_Complete.md`.
- [x] Every in-text citation `[k]` maps 1-to-1 to Section 32 `[1]`–`[89]` with zero broken, missing, duplicate, or orphan citations.
- [x] All non-executed commercial GUI tools (HOMER Pro, MATLAB/Simulink, SimaPro/ecoinvent) are explicitly disclosed with zero fabricated GUI claims.
