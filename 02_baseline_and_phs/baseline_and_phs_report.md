# Phase 1 Engineering Report: Surrogate Hotel Baseline Energy Modeling, Grid-Only Tariff & Carbon Benchmark, and Rooftop Swimming Pool Pumped Hydro Storage (Pool-PHS) Feasibility

**Study Title:** *Swimming Pool as Pumped Hydro Storage: Techno-Economic Optimization, Hierarchical Power Management, and Islanding Detection of a PV/Wind/Battery/Pumped-Hydro Nanogrid for Sustainable Hotel Electrification — Case Study: The Leela Palace, New Delhi, India*  
**Module:** `02_baseline_and_phs/`  
**Reproducible Generation Script:** [`model_baseline_phs.py`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/02_baseline_and_phs/model_baseline_phs.py) (Python 3 standard library only; deterministic seed `SEED = 20250101`)  
**Upstream Locked Data Dependency:** [`01_site_lit_data/verified_site_data.md`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/01_site_lit_data/verified_site_data.md) and [`01_site_lit_data/meteorological_and_tariff_data.md`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/01_site_lit_data/meteorological_and_tariff_data.md)  

---

## 1. Executive Summary & Epistemic Transparency Statement

> **Zero-Fabrication & Surrogate Modeling Declaration:** Actual monthly utility bills, smart-meter 15-minute interval logs, chiller plant tonnage schedules, structural roof slab load drawings, and pool balance-tank/penstock specifications for **The Leela Palace, New Delhi** are proprietary and **not publicly disclosed** `[VERIFIED SITE DATA — Confirmed Public Gap]` (the 11th-floor rooftop temperature-controlled infinity pool's dimensions **25.0 m × 9.0 m × 1.20 m** → **270.0 m³** static volume ARE publicly verified on `theleela.com`). None of the proprietary items are fabricated herein. Instead, this module establishes a **reproducible, benchmark-calibrated 8,760-hour surrogate hotel electrical load model** anchored to the hotel's verified physical scale (`254` keys, `24,810 m²` conditioned hotel block + `17,490 m²` 3-level basements = `42,300 m²` total architectural BUA, LEED Platinum & EDGE Advanced certifications) and calibrated strictly to New Delhi's locked IMD Safdarjung (1991–2020) / NASA POWER meteorological baseline, statutory NDMC/DERC Commercial HT (11 kV) tariff rules, and CEA v20.0 grid emission factor.

Every parameter, dataset, and output in this report and its five companion CSVs is explicitly classified under the five-tier study taxonomy: `[VERIFIED SITE DATA]`, `[SECONDARY DATA]`, `[ENGINEERING ASSUMPTION]`, `[CALCULATED/SIMULATED RESULT]`, or `[PROPOSED DESIGN]`.

### Headline Locked Results for Downstream Modules (`03_homer_technoecon`, `04_simulink_control_ems`, `05_lca_environmental`)

| Metric | Locked Study Value | Units | Data Class |
| :--- | :---: | :---: | :--- |
| **Baseline Annual Electricity Demand** | **6,184,561.34** *(6.185 GWh/yr)* | kWh/yr | `[CALCULATED/SIMULATED RESULT]` |
| **Daily Average Electricity Consumption** | **16,944.00** *(66.71 kWh/key/day)* | kWh/day | `[CALCULATED/SIMULATED RESULT]` |
| **Annual Average Demand ($P_{\text{avg}}$)** | **706.00** | kW | `[CALCULATED/SIMULATED RESULT]` |
| **Annual Peak Demand ($P_{\text{peak}}$)** | **1,119.83** *(Jun 22, 19:00 IST, 39.01 °C)* | kW | `[CALCULATED/SIMULATED RESULT]` |
| **Annual Minimum Baseload ($P_{\min}$)** | **372.28** *(Mar 2, 03:00 IST, 16.37 °C)* | kW | `[CALCULATED/SIMULATED RESULT]` |
| **Annual Load Factor ($P_{\text{avg}} / P_{\text{peak}}$)** | **0.6305** *(63.05%)* | — | `[CALCULATED/SIMULATED RESULT]` |
| **Representative Daily Load Factor** | **0.7412** *(74.12%; avg peak 952.57 kW @ 19–20h)* | — | `[CALCULATED/SIMULATED RESULT]` |
| **Sanctioned Contract Demand ($PF = 0.98$)** | **1,200.0** *(Peak MDI: 1,142.68 kVA)* | kVA | `[ENGINEERING ASSUMPTION]` / `[CALCULATED/SIMULATED RESULT]` |
| **Surrogate EPI (Conditioned / Total BUA)** | **249.28** *(24,810 m²)* / **146.21** *(42,300 m²)* | kWh/m²/yr | `[CALCULATED/SIMULATED RESULT]` |
| **Grid-Only Annual Bill — Scenario B (Base, 22% PPAC)** | **₹75,156,928.07** *(**$889,431.10**; ₹12.1523/kWh)* | INR/yr | `[CALCULATED/SIMULATED RESULT]` |
| **Grid-Only Annual Scope 2 CO₂ (CEA v20.0, 0.727)** | **4,496.18** *(17.70 tCO₂/key/yr)* | tCO₂/yr | `[CALCULATED/SIMULATED RESULT]` |
| **Rooftop Pool-PHS Base Case (Case 1, Locked DS3)** | **25.0 m × 9.0 m × 1.20 m** (270.0 m³); **0.40 m Δh** → **$V = 90.0\text{ m}^3$**, **$H = 40.0\text{ m}$** | — | `[VERIFIED SITE DATA]` / `[PROPOSED DESIGN]` |
| **Pool-PHS Theoretical Gravitational Energy ($E_{\text{grav}}$)** | **9.8100** *(35.316 MJ)* | kWh/cycle | `[CALCULATED/SIMULATED RESULT]` |
| **Pool-PHS Net Recoverable Electricity ($E_{\text{out,el}}$)** | **6.2157** *(**4.973 kW** gen / **11.328 kW** pump, **1.25 h**)* | kWh/cycle | `[CALCULATED/SIMULATED RESULT]` |
| **Pool-PHS Overall Electrical Round-Trip Efficiency** | **43.90%** *(head ratio 0.9610, PAT 74%, pump 80%)* | % | `[CALCULATED/SIMULATED RESULT]` |
| **Pool-PHS Share of Hotel Daily Load / Whole-Hotel Autonomy** | **0.0367%** / **31.7 seconds** *(9.32 min @ 40 kW crit bus)* | % / s | `[CALCULATED/SIMULATED RESULT]` |

**Core Pool-PHS Engineering Verdict:** Physics ($E = \rho g V H$) demonstrates conclusively that even under a generous overnight/bypass drawdown of $\Delta h = 0.40\text{ m}$ ($90.0\text{ m}^3$) across a $40.0\text{ m}$ vertical drop, **rooftop swimming pool PHS is completely impractical as a utility-scale energy storage resource for a 254-room luxury hotel** (`6.22 kWh` net recoverable = `0.0367%` of daily hotel demand, compared to `209.30 kWh_el` equivalent chilled-water Thermal Energy Storage from the identical water volume — a **33.7×** energy-density deficit!). Its sole honest engineering role is as a **constrained experimental/demonstration micro-storage asset** paired with a commercial **LiFePO₄ BESS** for real peak-shaving, ToD arbitrage, and islanding ride-through.

---

## 2. Surrogate Hotel Building Derivation, Benchmarks & Uncertainty Envelope

### 2.1 Reconciliation with Indian Luxury Hotel Benchmarks
To calibrate a physically realistic surrogate baseline for The Leela Palace, New Delhi without fabricating meter data, four independent authoritative benchmarks were cross-checked:

1. **USAID ECO-III / BEE National Commercial Building Benchmark `[SECONDARY DATA]`:** National baseline Energy Performance Index (EPI) for Indian 4- and 5-star luxury hotels is **279 kWh/m²/yr**, with conventional (non-green) 5-star Delhi properties in the **Composite climate zone** routinely auditing at **300–450 kWh/m²/yr** (or **85–110 kWh/room/day**).
2. **ECBC 2017 / ECBC+ / Super-ECBC Composite Climate Tiers `[SECONDARY DATA]`:** Under BEE ECBC 2017 Whole Building Performance rules for Star Hotels in Composite climates, maximum EPI ratios are **1.00** (ECBC, ~25% savings), **0.91** (ECBC+, ~35% savings), and **0.81** (Super-ECBC, ~50% savings), corresponding to efficient green luxury targets of **150–250 kWh/m²/yr**.
3. **Verified Property Efficiency Certifications `[VERIFIED SITE DATA]`:** The Leela Palace, New Delhi holds **LEED Platinum** (IGBC/USGBC, June 2012) and **IFC EDGE Advanced** (**>41% modeled energy savings** over base hospitality code), incorporating an integrated BMS, high-performance envelope insulation, high-COP CFC-free chillers, heat recovery, and water-saving plumbing.
4. **Verified Floor Area Reconciliation `[VERIFIED SITE DATA]`:** Applying conditioned-space hospitality EPI uniformly to the `17,490 m²` 3-level basement parking slabs would severely overstate cooling loads. Accordingly, energy intensity is modeled bottom-up across the **`24,810 m²`** conditioned above-ground palace block (~225 kWh/m²/yr) plus **`17,490 m²`** mechanically ventilated basements/BOH/parking (~35 kWh/m²/yr), yielding **`6,184,561.34 kWh/yr`**:
   - **Conditioned-Area EPI (`24,810 m²`):** **`249.28 kWh/m²/yr`** (`10.7%` below the ECO-III 279 kWh/m²/yr national average and `~36–41%` below unoptimized legacy Delhi 5-star hotels at `390–425 kWh/m²/yr`, directly aligned with IFC EDGE Advanced certification).
   - **Total Built-Up Area EPI (`42,300 m²`):** **`146.21 kWh/m²/yr`** (aligned with LEED Platinum / Super-ECBC luxury benchmarks).
   - **Per-Key Intensity (`254` keys):** **`66.71 kWh/key/day`** (compared to `85–110 kWh/key/day` for unoptimized Indian 5-star urban hotels).

### 2.2 Explicit Surrogate Uncertainty Envelope `[ENGINEERING ASSUMPTION]` / `[CALCULATED/SIMULATED RESULT]`
Because actual utility meters are unverified and MoEF&CC / SEIAA Delhi environmental clearance filings document both an initial `40,682.61 m²` baseline and an expanded `62,985.83 m²` built-up envelope (`verified_site_data.md`), downstream techno-economic sensitivity sweeps (`03_homer_technoecon/`) must span the following transparent uncertainty envelope:

| Surrogate Envelope Case | Modeling Basis | Annual Electricity (GWh/yr) | Daily Avg (kWh/day) | Per-Key (kWh/key/day) | Deviation vs Locked Base |
| :--- | :--- | :---: | :---: | :---: | :---: |
| **Lower Bound (Ultra-Efficient)** | Base `24,810 m²` @ 200 kWh/m²/yr + basement @ 30 kWh/m²/yr (Super-ECBC deep retrofit) | **5.49** | 15,032 | 59.2 | **-11.3%** |
| **Locked Study Base Case** | Bottom-up 14-category LEED Platinum / EDGE Advanced surrogate (`24,810 m²` + `17,490 m²` basements) | **6.185** | **16,944** | **66.7** | **0.0% (Reference)** |
| **Upper Bound A (Conventional 5-Star)** | Standard ECO-III / TERI 5-star hotel (~318 kWh/m²/yr conditioned / 85 kWh/key/day) | **7.88** | 21,590 | 85.0 | **+27.4%** |
| **Upper Bound B (Expanded EC Envelope)** | Full `62,985.83 m²` EC expansion envelope at LEED Platinum BUA EPI (`146.2 kWh/m²/yr`) | **9.21** | 25,230 | 99.3 | **+48.9%** |

---

## 3. Bottom-Up 14-Category Hotel Electrical Load Architecture

All 14 hospitality electrical load categories are synthesized hourly over `8,760` hours (`Hourly_8760_Load_Profile.csv`) with physically distinct diurnal schedules, 3-hour building masonry thermal-mass lag ($T_{\text{lag}}$), chiller condenser COP degradation above `32 °C` dry-bulb, monsoon latent dehumidification boost (`Jul–Sep`, `RH > 55%`), Delhi diplomatic/wedding occupancy seasonality (`Oct–Mar` peak occupancy vs `May–Aug` shoulder), Friday–Sunday banquet surges, and inverse ambient-temperature dependence for Domestic Hot Water (DHW) heat pumps and the 11th-floor temperature-controlled rooftop infinity pool (`27.5 °C` setpoint).

### 3.1 Annual Breakdown Across All 14 Load Categories (`[CALCULATED/SIMULATED RESULT]`)

| # | Load Category (`Baseline_Load_Profile.csv` Column) | Annual Energy (kWh/yr) | Avg Demand (kW) | Annual Peak (kW) | Annual Min (kW) | Share (%) | TERI / ECO-III 5-Star Benchmark Alignment `[SECONDARY DATA]` |
| :-: | :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| 1 | **HVAC Central Chillers & Cooling Towers** (`HVAC_Chillers_kW`) | 2,172,480.41 | 248.00 | 561.47 | 100.43 | **35.13%** | Combined HVAC (#1 + #2) = **44.48%**, matching LEED-efficient edge of TERI/ECO-III 45–55% |
| 2 | **Ventilation, AHUs & Treated Fresh Air** (`Ventilation_AHU_TFA_kW`) | 578,159.83 | 66.00 | 90.68 | 42.74 | **9.35%** | Continuous 24/7 fresh air, kitchen make-up & basement exhaust |
| 3 | **Public Indoor, Facade & Landscape Lighting** (`Lighting_Indoor_Outdoor_kW`) | 670,140.45 | 76.50 | 128.03 | 53.69 | **10.84%** | Plus guestroom/banquet lighting sub-loads → ~15–17% total lighting (TERI: 15–20%) |
| 4 | **Guest Rooms Plug, TV, Mini-bar & FCUs** (`Guest_Rooms_Plug_kW`) | 516,840.16 | 59.00 | 115.76 | 28.59 | **8.36%** | 254 keys (`≥51 m²` rooms + 25 suites); morning & evening peaks |
| 5 | **Commercial Kitchens & F&B** (`Kitchen_FB_kW`) | 578,159.67 | 66.00 | 122.59 | 25.64 | **9.35%** | 4 signature restaurants (*Qube, Jamavar, Le Cirque, MEGU*) + 24/7 cold rooms (TERI: 8–15%) |
| 6 | **Banquet Halls, Ballrooms & Events** (`Banquet_Events_kW`) | 254,040.27 | 29.00 | 113.52 | 1.97 | **4.11%** | Grand (`391 m²`) & Royal (`107 m²`) Ballrooms; Fri–Sun & Oct–Mar spikes |
| 7 | **Commercial Laundry & Housekeeping** (`Laundry_Housekeeping_kW`) | 271,560.21 | 31.00 | 79.24 | 4.32 | **4.39%** | Daytime-concentrated 07:00–18:00 washers, dryers, ironers (TERI: 5–8%, efficient) |
| 8 | **Elevators & Vertical Transport** (`Elevators_Transport_kW`) | 153,300.00 | 17.50 | 31.34 | 5.25 | **2.48%** | High-speed guest & service lifts across 11+3 levels |
| 9 | **Domestic Water Booster Pumps & STP/ETP** (`Water_Pumps_STP_kW`) | 245,280.05 | 28.00 | 41.02 | 15.90 | **3.97%** | Combined Water + DHW (#9 + #10) = **8.43%**, inside TERI/ECO-III 8–12% |
| 10 | **Domestic Hot Water Heat Pumps & Aux** (`DHW_HeatPumps_Aux_kW`) | 275,939.84 | 31.50 | 66.12 | 14.46 | **4.46%** | Inverse ambient-temperature scaling (higher winter electrical lift) |
| 11 | **Rooftop Pool Filtration & Heating** (`Pool_Filtration_Heating_kW`) | 96,360.03 | 11.00 | 36.36 | 4.47 | **1.56%** | `25 m × 9 m` heated infinity pool: `~4.2 kW` 24/7 filtration + winter air-source heat pump |
| 12 | **ESPA Spa, Wellness & Fitness Center** (`Spa_Wellness_Fitness_kW`) | 122,640.28 | 14.00 | 27.46 | 2.80 | **1.98%** | `>502 m²` ESPA Spa steam/sauna/whirlpools + fitness studio |
| 13 | **IT Infrastructure, Servers, BMS & Security** (`IT_Servers_BMS_kW`) | 135,780.15 | 15.50 | 16.53 | 14.37 | **2.20%** | Flat 24/7 mission-critical baseload (priority bus during islanding) |
| 14 | **Administration, BOH, Parking & EV Bays** (`Admin_BOH_Parking_kW`) | 113,879.99 | 13.00 | 18.75 | 7.25 | **1.84%** | Back-of-house offices, 3-level basement lighting (`540+` bays), EV bays |
| **TOTAL** | **Whole-Hotel Aggregate Electrical Load** | **6,184,561.34** | **706.00** | **1,119.83*** | **372.28*** | **100.00%** | *Non-coincident sum of peaks exceeds coincident whole-hotel peak (`1,119.83 kW`)* |

### 3.2 Diurnal, Seasonal & Load-Factor Characteristics (`Baseline_Load_Profile.csv`)
Unlike flat profiles or residential duck curves, the simulated 5-star hotel profile exhibits authentic 24/7 hospitality dynamics:
- **Overnight Baseload (`02:00–04:00 IST`):** Annual average minimum of **`429.01 kW`** (`03:00–04:00 IST`; absolute annual minimum **`372.28 kW`** on Mar 2 at 03:00 IST) driven by continuous central chilled-water circulation, AHUs, walk-in cold rooms, lobby/corridor/facade lighting, STP aeration, IT/BMS servers, and winter pool heating.
- **Morning Hospitality Ramp (`06:00–10:00 IST`):** Rapid step-up from `597.59 kW` to `744.88 kW` coinciding with breakfast dining (*The Qube*), morning guestroom showers/DHW (`48.27 kW` avg), and commercial laundry startup (`67.02 kW` peak avg at 11:00–12:00).
- **Afternoon Solar + Thermal-Mass Lag (`13:00–17:00 IST`):** Central chillers climb steadily to their diurnal maximum average of **`359.76 kW`** at `16:00–17:00 IST` (overlapping the DERC summer afternoon ToD peak window `14:00–17:00`), lifting whole-hotel average demand to `865.91 kW`.
- **Evening Luxury Hospitality Peak (`18:00–21:00 IST`):** Architectural/landscape lighting (`122.05 kW`), fine-dining kitchens (`102.48 kW`), guestroom return (`90.35 kW`), and ballroom/banquet events (`62.90 kW`) superimpose on lingering chiller thermal mass (`316.46 kW`), generating the annual average diurnal peak of **`952.57 kW`** during **`19:00–20:00 IST`** (`986.31 kW` Summer avg, `999.70 kW` Monsoon avg, `960.59 kW` Post-Monsoon avg, `853.22 kW` Winter avg) and the single-hour annual peak of **`1,119.83 kW`** on **June 22 at 19:00 IST** (`39.01 °C`).
- **Day vs. Night Energy Split:** Daytime (`06:00–18:00 IST`) consumes **`3,402,499.54 kWh` (`55.02%`)**, whereas Evening/Night (`18:00–06:00 IST`) consumes **`2,782,061.80 kWh` (`44.98%`)**. This nearly balanced day/night split confirms structurally that rooftop solar PV achieves near-100% daytime self-consumption at `~240 kWp`, while evening peaks require grid power or BESS discharge.
- **Load Factors:** Annual load factor = `706.00 / 1,119.83 =` **`0.6305`** (reflecting New Delhi's strong Composite climate seasonal swing); representative annual-average daily load factor = `706.00 / 952.57 =` **`0.7412`** (aligned with Indian 5-star hotel operational audits of `0.70–0.85`).

---

## 4. Monthly Energy Profile, Synthetic 8760-Hour TMY Calibration & Meteorological Guide

### 4.1 Synthetic 8760-Hour TMY Weather Calibration Verification
To ensure 100% cross-module consistency with [`01_site_lit_data/meteorological_and_tariff_data.md`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/01_site_lit_data/meteorological_and_tariff_data.md), `Hourly_8760_Load_Profile.csv` pairs the 8,760-hour surrogate hotel load with a deterministic (`SEED = 20250101`) synthetic TMY weather series calibrated strictly to every locked monthly IMD Safdarjung (1991–2020) and NASA POWER / Global Solar Atlas value:
- **Maximum monthly mean temperature calibration error:** `0.0002 °C` (Annual mean = **`25.30 °C`**, exact IMD match; Annual CDD Base `18.0 °C` = **`2,905.0 °C·days`**).
- **Maximum monthly GHI calibration error:** `0.0000 kWh/m²/day` (Annual GHI = **`1,794.35 kWh/m²/yr`** = **`4.916 kWh/m²/day`**, exact Module 1 match).
- **Maximum monthly 10 m wind speed calibration error:** `0.0000 m/s` (Annual mean 10 m wind = **`2.466 m/s`**; 38 m rooftop extrapolated via Hellmann $\alpha = 0.28$: **`3.583 m/s`**, exact Module 1 match).

### 4.2 Exact 12-Month Load, Demand, Bill & Carbon Table (`Monthly_Load_Profile.csv`)
All monthly totals are aggregated directly from `Hourly_8760_Load_Profile.csv`, enforcing **exact mathematical closure**: $\sum_{m=1}^{12} E_m = \sum_{t=1}^{8760} P_t = \mathbf{6,184,561.34\text{ kWh}}$ (`0.000000 kWh` drift).

| Month | Days | Mean Temp (°C) | CDD (Base 18 °C) | Monthly Energy (kWh) | Daily Avg (kWh/d) | Avg Demand (kW) | Peak Demand (kW) | Load Factor | Peak kVA (`PF=0.98`) | Bill Base — Scen B (INR) | Grid CO₂ (tCO₂) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **Jan** | 31 | 13.80 | 0.0 | 462,852.36 | 14,930.72 | 622.11 | 877.60 | 0.7089 | 895.51 | ₹5,647,034.60 | 336.49 |
| **Feb** | 28 | 17.40 | 18.5 | 429,813.27 | 15,350.47 | 639.60 | 943.09 | 0.6782 | 962.34 | ₹5,271,779.65 | 312.47 |
| **Mar** | 31 | 22.75 | 147.2 | 503,136.31 | 16,230.20 | 676.26 | 998.63 | 0.6772 | 1,019.01 | ₹6,104,576.00 | 365.78 |
| **Apr** | 30 | 28.90 | 327.0 | 519,802.14 | 17,326.74 | 721.95 | 1,084.10 | 0.6659 | 1,106.22 | ₹6,293,864.97 | 377.90 |
| **May** | 31 | 32.85 | 460.3 | 566,070.49 | 18,260.34 | 760.85 | 1,102.91 | 0.6899 | 1,125.42 | ₹6,877,598.82 | 411.53 |
| **Jun** | 30 | 33.35 | 460.5 | 540,660.69 | 18,022.02 | 750.92 | **1,119.83** | 0.6706 | **1,142.68** | ₹6,578,343.70 | 393.06 |
| **Jul** | 31 | 31.55 | 420.0 | 565,065.69 | 18,227.93 | 759.50 | 1,091.49 | 0.6958 | 1,113.77 | ₹6,851,462.46 | 410.80 |
| **Aug** | 31 | 30.45 | 386.0 | 561,725.13 | 18,120.17 | 755.01 | 1,082.94 | 0.6972 | 1,105.04 | ₹6,812,359.75 | 408.37 |
| **Sep** | 30 | 29.55 | 346.5 | 535,072.40 | 17,835.75 | 743.16 | 1,079.60 | 0.6884 | 1,101.63 | ₹6,508,924.55 | 389.00 |
| **Oct** | 31 | 26.25 | 255.7 | 533,663.54 | 17,214.95 | 717.29 | 1,084.09 | 0.6617 | 1,106.21 | ₹6,451,301.48 | 387.97 |
| **Nov** | 30 | 20.70 | 81.0 | 486,296.60 | 16,209.89 | 675.41 | 1,030.79 | 0.6552 | 1,051.83 | ₹5,913,312.12 | 353.54 |
| **Dec** | 31 | 15.60 | 2.3 | 480,402.72 | 15,496.86 | 645.70 | 942.68 | 0.6850 | 961.92 | ₹5,846,369.98 | 349.25 |
| **Annual** | **365** | **25.30** | **2,905.0** | **6,184,561.34** | **16,944.00** | **706.00** | **1,119.83** | **0.6305** | **1,142.68** | **₹75,156,928.07** | **4,496.18** |

*Note: Sanctioned Contract Demand = `1,200.0 kVA` across all 12 months (`Billing_Demand_kVA = max(1,200.0, Peak_kVA) = 1,200.0 kVA`, incurring zero DERC 30% Load Violation Surcharge).*

### 4.3 Reproducible NASA POWER & PVGIS 8760-Hour Data Extraction Procedure
`Meteorological_Data_or_Data_Extraction_Guide.csv` contains the locked 12-month New Delhi meteorological dataset together with exact API endpoints for The Leela Palace coordinates (`28.5801° N, 77.1894° E`, `216 m AMSL`). Independent researchers can directly download empirical 8,760-hour satellite/reanalysis weather CSVs to replace the synthetic TMY series in `Hourly_8760_Load_Profile.csv`:
- **NASA POWER Hourly Point API (MERRA-2 / CERES, Local Solar Time):**
  ```bash
  curl -L "https://power.larc.nasa.gov/api/temporal/hourly/point?parameters=ALLSKY_SFC_SW_DWN,ALLSKY_SFC_SW_DNI,ALLSKY_SFC_SW_DIFF,T2M,WS10M,WS50M,RH2M&community=RE&longitude=77.1894&latitude=28.5801&start=20230101&end=20231231&format=CSV&time-standard=LST" -o leela_palace_nasa_power_8760.csv
  ```
- **European Commission JRC PVGIS v5.3 TMY API (SARAH-3 / ERA5, shift UTC by `+05:30` for IST):**
  ```bash
  curl -L "https://re.jrc.ec.europa.eu/api/v5_3/tmy?lat=28.5801&lon=77.1894&usehorizon=1&outputformat=csv" -o leela_palace_pvgis_v53_tmy_8760.csv
  ```

---

## 5. Grid-Only Baseline: 3-Scenario NDMC / DERC HT Tariff & Carbon Emissions

All bills follow the exact statutory **NDMC / DERC FY 2021–22 Non-Domestic HT (11 kV)** billing formula (`meteorological_and_tariff_data.md` Section 3.3), using `-3.0%` 11 kV HV rebate, `PF = 0.98` (base 11 kV energy = `8.50 × 0.97 / 0.98 = ₹8.413265/kWh`), `₹250.00/kVA/month` base fixed charge, `+8.0%` Regulatory Assets Surcharge, `+5.0%` Electricity Duty (on energy), and May–September Summer ToD adjustments (**Peak +20%**: `14:00–17:00` and `22:00–01:00` IST → **`703,174.69 kWh/yr`**; **Off-Peak -20%**: `04:00–10:00` IST → **`600,493.66 kWh/yr`**; **Normal 0%**: **`4,880,892.99 kWh/yr`**). Reference exchange rate: **`1 USD = ₹84.50 INR`** `[SECONDARY DATA]`.

### 5.1 Annual Grid-Only Baseline Cost Across Three Tariff Scenarios (`[CALCULATED/SIMULATED RESULT]`)

| Tariff Scenario | Surcharge Stack (Reg / Pens / PPAC / Tax) | Effective Fixed Charge (₹/kVA/mo) | Effective Energy Normal / Peak / Off-Peak (₹/kWh) | Annual Fixed Charge (INR) | Annual Energy Charge (INR) | Total Annual Grid Bill (INR) | Total Annual Grid Bill (USD) | All-In Blended Cost (INR/kWh & USD/kWh) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **Scenario A — Conservative (Low PPAC)** | 8.0% / 0% / **8.75%** / 5.0% | ₹291.875 | ₹10.243 / ₹12.292 / ₹8.195 | ₹4,203,000.00 | ₹63,559,748.09 | **₹67,762,748.09** | **$801,926.01** | **₹10.9568** ($0.1297) |
| **Scenario B — Base Case (LOCKED PRIMARY)** | 8.0% / 0% / **22.0%** / 5.0% | **₹325.000** | **₹11.358 / ₹13.630 / ₹9.086** | **₹4,680,000.00** | **₹70,476,928.07** | **₹75,156,928.07** | **$889,431.10** | **₹12.1523** ($0.1438) |
| **Scenario C — High-PPAC / Stress Case** | 8.0% / **7.0%** / **35.0%** / 5.0% | ₹375.000 | ₹13.041 / ₹15.649 / ₹10.432 | ₹5,400,000.00 | ₹80,917,954.45 | **₹86,317,954.45** | **$1,021,514.25** | **₹13.9570** ($0.1652) |

*Key Commercial Insight:* Under the locked Base Case (Scenario B), energy charges account for **93.77%** of the annual `₹7.52 Crore` (`$889.4k`) electricity bill while fixed demand charges account for **6.23%**. During May–September, the **40-percentage-point ToD spread** between Summer Peak (`₹13.63/kWh`) and Summer Off-Peak (`₹9.09/kWh`) creates a `₹4.54/kWh` (`$0.054/kWh`) arbitrage margin—highly relevant for LiFePO₄ BESS dispatch optimization in Phase 2 (`03_homer_technoecon/`), whereas low-efficiency Pool-PHS (`43.90%` RTE) **loses money on grid ToD arbitrage** because `₹9.086 / 0.4390 = ₹20.70/kWh > ₹13.63/kWh`!

### 5.2 Grid-Only Baseline CO₂ Emissions (`[SECONDARY DATA]` / `[CALCULATED/SIMULATED RESULT]`)
Using the locked **CEA CO₂ Baseline Database Version 20.0 (Dec 2024, FY 2023–24)**:
- **Locked Operational Scope 2 Baseline (Weighted Avg, `0.727 tCO₂/MWh`):** **`4,496.18 tCO₂/yr`** (**`17.70 tCO₂/key/yr`**; `106.29 kg CO₂/m²/yr` total BUA; `181.22 kg CO₂/m²/yr` conditioned hotel block).
- **Comparative Marginal / Sensitivity Benchmarks:**
  - CEA v20.0 Combined Margin (50:50, `0.757 tCO₂/MWh`): `4,681.71 tCO₂/yr`
  - CEA v20.0 Simple Operating Margin (`0.962 tCO₂/MWh`, marginal fossil plant displacement): `5,949.55 tCO₂/yr`
  - CEA v21.0 Decarbonization Sensitivity (FY 2024–25, `0.710 tCO₂/MWh`): `4,391.04 tCO₂/yr` (`-2.34%`)

---

## 6. Rooftop Swimming Pool Pumped Hydro Storage (Pool-PHS): Rigorous Physical, Hydraulic & Feasibility Evaluation

### 6.1 Step-by-Step Governing Physics & Darcy-Weisbach Hydraulic Formulation
For any gravitational pumped hydro storage reservoir of active volume $V_{\text{usable}}$ ($\text{m}^3$), water density $\rho = 1000\text{ kg/m}^3$ (note: at `27 °C` heated pool temperature, $\rho = 996.5\text{ kg/m}^3$, a `-0.35%` thermal density correction noted transparently), gravitational acceleration $g = 9.81\text{ m/s}^2$, and centroid-to-centroid static elevation head $H_{\text{gross}}$ ($\text{m}$):

1. **Theoretical Gravitational Potential Energy:**
   $$E_{\text{grav}} = \frac{\rho \, g \, V_{\text{usable}} \, H_{\text{gross}}}{3.6 \times 10^6} \quad [\text{kWh}]$$
2. **Penstock Velocity, Reynolds Number & Iterative Colebrook-White Friction Factor:**
   $$v = \frac{4 Q}{\pi D^2}, \qquad \text{Re} = \frac{v D}{\nu}, \qquad \frac{1}{\sqrt{f}} = -2 \log_{10}\!\left(\frac{\epsilon}{3.7 D} + \frac{2.51}{\text{Re}\sqrt{f}}\right)$$
   with kinematic viscosity $\nu = 1.004 \times 10^{-6}\text{ m}^2/\text{s}$ and commercial drawn **SS 316L stainless steel** absolute roughness $\epsilon = 0.015\text{ mm}$ `[SECONDARY DATA]` (SS 316L selected over HDPE to satisfy both **chlorinated pool water corrosion resistance** and **NBC India high-rise vertical service shaft fire-rating codes**).
3. **Darcy-Weisbach Major Friction Loss ($h_f$) and Minor Fitting Losses ($h_m$):**
   $$h_f = f \frac{L_{\text{pipe}}}{D} \frac{v^2}{2g}, \qquad h_m = \left(\sum K\right)\frac{v^2}{2g}, \qquad h_{\text{loss}} = h_f + h_m$$
   where $\sum K = 6.0$ (Cases 1–2) or $6.5$ (Case 3) accounts for intake bellmouth/anti-vortex screen (`0.5`), six long-radius $90^\circ$ elbows (`1.5`), two full-port isolation valves (`0.3`), motorized modulating control valve (`1.5`), bypass/check manifold (`1.2`), and tailrace exit (`1.0`).
4. **Net Heads, Electrical Output, Pumping Input & Overall Round-Trip Efficiency:**
   $$H_{\text{turb}} = H_{\text{gross}} - h_{\text{loss}}, \qquad H_{\text{pump}} = H_{\text{gross}} + h_{\text{loss}}$$
   $$E_{\text{hyd,turb}} = \frac{\rho g V_{\text{usable}} H_{\text{turb}}}{3.6 \times 10^6}, \qquad E_{\text{mech}} = E_{\text{hyd,turb}} \eta_{\text{PAT}}, \qquad E_{\text{out,el}} = E_{\text{mech}} \eta_{\text{gen}} \eta_{\text{VFD,t}}$$
   $$E_{\text{in,el}} = \frac{\rho g V_{\text{usable}} H_{\text{pump}}}{3.6 \times 10^6 \, \eta_{\text{pump}} \eta_{\text{motor}} \eta_{\text{VFD,p}}}, \qquad \eta_{\text{RTE}} = \frac{E_{\text{out,el}}}{E_{\text{in,el}}} = \frac{H_{\text{turb}}}{H_{\text{pump}}} \eta_{\text{pump}}\eta_{\text{motor}}\eta_{\text{VFD,p}}\eta_{\text{PAT}}\eta_{\text{gen}}\eta_{\text{VFD,t}}$$
   $$P_{\text{turb,el}} = \frac{\rho g Q H_{\text{turb}} \eta_{\text{PAT}}\eta_{\text{gen}}\eta_{\text{VFD,t}}}{1000}, \qquad P_{\text{pump,el}} = \frac{\rho g Q H_{\text{pump}}}{1000 \, \eta_{\text{pump}}\eta_{\text{motor}}\eta_{\text{VFD,p}}}, \qquad t_{\text{cycle}} = \frac{V_{\text{usable}}}{3600 \, Q}$$

### 6.2 Quantitative Comparison of Three Rooftop Pool-PHS Engineering Cases (`PHS_Design_Calculations.csv`)
Rather than hiding behind a single optimistic assumption, three transparent cases are calculated side by side:
- **Case 1 (Locked Study Base Case for DS3):** Existing 11th-floor infinity pool (`25.0 m × 9.0 m × 1.20 m` `[VERIFIED SITE DATA]` → `270.0 m³` static pool volume `[CALCULATED/SIMULATED RESULT]`) operated with a **controlled overnight/off-hours bypass drawdown $\Delta h = 0.40\text{ m}$** ($V_{\text{usable}} = 90.0\text{ m}^3 = 33.3\%$ of pool volume, retaining `0.80 m` minimum standing water), paired with a dedicated **`120.0 m³`** hygienic chlorine-compatible Basement B3 lower sump ($H_{\text{gross}} = 40.0\text{ m}$), `150 mm` SS 316L riser (`L = 55 m`), and a reversible centrifugal Pump-as-Turbine (PAT) at $Q = 20.0\text{ L/s}$ (`v = 1.13 m/s < 1.5 m/s` hotel acoustic limit).
- **Case 2 (Zero-Amenity-Impact Sensitivity):** Zero drawdown in the main infinity pool basin ($\Delta h = 0\text{ m}$) so the infinity weir sheet is never broken; cycling occurs strictly within an oversized **`25.0 m³`** rooftop balance/surge tank (`9.3%` of pool volume, `H = 38.0 m`, `100 mm` pipe, `10 L/s`).
- **Case 3 (Augmented Dedicated Multi-Tank Alternative):** Combines `90 m³` pool modulation with `410 m³` of **new structurally reinforced non-fire rooftop/podium water tanks** ($V_{\text{usable}} = 500.0\text{ m}^3$, `600 m³` B3 cistern, `H = 45.0 m`, `250 mm` SS 316L penstock, `60 L/s`) to quantify the physical scale needed for meaningful backup autonomy.

| Parameter | Symbol | Units | Case 1: Locked Base Pool-PHS (DS3) | Case 2: Zero-Amenity Balance Tank | Case 3: Augmented Multi-Tank Alt | Provenance Tag |
| :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| Pool Plan Dimensions ($L \times W$) | $L \times W$ | m | 25.0 × 9.0 (225.0 m²) | 25.0 × 9.0 (225.0 m²) | 25.0 × 9.0 (+ Aux) | `[VERIFIED SITE DATA]` |
| Verified Pool Depth / Total Pool Volume | $d / V_{\text{tot}}$ | m / m³ | **1.20 / 270.0** | **1.20 / 270.0** | **1.20 / 270.0** | `[VERIFIED SITE DATA]` / `[CALCULATED]` |
| Permissible Pool Drawdown ($\Delta h$) | $\Delta h$ | m | **0.40** *(d_min = 0.80 m)* | **0.00** *(weir intact)* | **0.40** *(+ 410 m³ tanks)* | `[ENGINEERING ASSUMPTION]` |
| Usable Active Volume / Water Mass | $V / m$ | m³ / tonnes | **90.0 / 90.0** | **25.0 / 25.0** | **500.0 / 500.0** | `[PROPOSED DESIGN]` |
| Dedicated Lower Sump Volume (B3) | $V_{\text{sump}}$ | m³ | **120.0** | 35.0 | 600.0 | `[PROPOSED DESIGN]` |
| Gross Static Head ($H_{\text{gross}}$) | $H_{\text{gross}}$ | m | **40.00** | 38.00 | 45.00 | `[ENGINEERING ASSUMPTION]` |
| SS 316L Riser Dia ($D$) / Length ($L$) | $D / L$ | mm / m | **150 / 55.0** | 100 / 52.0 | 250 / 65.0 | `[PROPOSED DESIGN]` |
| Design Flow ($Q$) / Pipe Velocity ($v$) | $Q / v$ | L/s / m/s | **20.0 / 1.132** | 10.0 / 1.273 | 60.0 / 1.222 | `[CALCULATED/SIMULATED RESULT]` |
| Reynolds No. ($\text{Re}$) / Darcy $f$ | $\text{Re} / f$ | — | 169,089 / 0.01687 | 126,817 / 0.01801 | 304,360 / 0.01503 | `[CALCULATED/SIMULATED RESULT]` |
| Friction Loss ($h_f$) + Minor Loss ($h_m$) | $h_{\text{loss}}$ | m | 0.4038 + 0.3917 = **0.7955** | 0.7738 + 0.4958 = **1.2696** | 0.2976 + 0.4950 = **0.7925** | `[CALCULATED/SIMULATED RESULT]` |
| Net Generating / Dynamic Pumping Head | $H_{\text{turb}} / H_{\text{pump}}$ | m | **39.2045 / 40.7955** | 36.7304 / 39.2696 | 44.2075 / 45.7925 | `[CALCULATED/SIMULATED RESULT]` |
| Pump / Motor / VFD Efficiency (Charge) | $\eta_p / \eta_m / \eta_c$ | — | 0.80 / 0.92 / 0.96 | 0.76 / 0.90 / 0.95 | 0.82 / 0.93 / 0.96 | `[SECONDARY DATA]` |
| PAT / Generator / VFD Efficiency (Disch) | $\eta_{\text{PAT}} / \eta_g / \eta_c$ | — | 0.74 / 0.91 / 0.96 | 0.70 / 0.89 / 0.95 | 0.77 / 0.92 / 0.96 | `[SECONDARY DATA]` |
| **Overall Round-Trip Efficiency ($\eta_{\text{RTE}}$)** | $\eta_{\text{RTE}}$ | **%** | **43.90%** | **35.97%** | **48.06%** | `[CALCULATED/SIMULATED RESULT]` |
| **Theoretical Gravitational Energy ($E_{\text{grav}}$)** | $E_{\text{grav}}$ | **kWh** | **9.8100** *(35.32 MJ)* | **2.5888** *(9.32 MJ)* | **61.3125** *(220.73 MJ)* | `[CALCULATED/SIMULATED RESULT]` |
| Hydraulic Energy at PAT Inlet ($E_{\text{hyd}}$) | $E_{\text{hyd}}$ | kWh | 9.6149 | 2.5023 | 60.2327 | `[CALCULATED/SIMULATED RESULT]` |
| Recoverable Mechanical Shaft Energy | $E_{\text{mech}}$ | kWh | 7.1150 | 1.7516 | 46.3791 | `[CALCULATED/SIMULATED RESULT]` |
| **Net Electrical Output per Cycle ($E_{\text{out,el}}$)** | $E_{\text{out,el}}$ | **kWh** | **6.2157** | **1.4810** | **40.9621** | `[CALCULATED/SIMULATED RESULT]` |
| Electrical Pumping Input per Cycle ($E_{\text{in,el}}$) | $E_{\text{in,el}}$ | kWh | **14.1603** | 4.1170 | 85.2243 | `[CALCULATED/SIMULATED RESULT]` |
| **Generating / Pumping Electrical Power** | $P_{\text{turb}} / P_{\text{pump}}$ | **kW** | **4.973 / 11.328** | **2.133 / 5.929** | **17.696 / 36.817** | `[CALCULATED/SIMULATED RESULT]` |
| Full Cycle Duration ($t_{\text{cycle}}$) | $t_{\text{cycle}}$ | h | **1.2500** *(75 min)* | 0.6944 *(42 min)* | 2.3148 *(139 min)* | `[CALCULATED/SIMULATED RESULT]` |
| Max Annual Deliverable (365 cycles/yr) | $E_{\text{ann,max}}$ | kWh/yr | **2,268.7** | 540.6 | 14,951.2 | `[CALCULATED/SIMULATED RESULT]` |
| **Share of Hotel Daily Load (16,944 kWh/d)** | — | **%** | **0.0367%** | **0.0087%** | **0.2417%** | `[CALCULATED/SIMULATED RESULT]` |
| **Whole-Hotel Autonomy at Avg Load (706 kW)** | $t_{\text{aut}}$ | **s** | **31.7 s** | **7.6 s** | **208.9 s** *(3.5 min)* | `[CALCULATED/SIMULATED RESULT]` |
| Critical IT/Emergency Bus (40 kW) Autonomy | $t_{\text{aut,40}}$ | min | **9.32 min** | 2.22 min | 61.44 min | `[CALCULATED/SIMULATED RESULT]` |
| Impractical 100% Pool Drain Ceiling (270 m³) | $E_{\text{drain,el}}$ | kWh | **18.647** *(29.430 grav)* | 15.994 *(27.959 grav)* | 22.120 *(33.109 grav)* | `[CALCULATED/SIMULATED RESULT]` |
| **Chilled-Water TES Equivalent (Same $V$, $\Delta T=8^\circ\text{C}$, COP=4)** | $E_{\text{TES,el}}$ | **kWh_el** | **209.30** (**33.7×** PHS) | 58.14 (**39.3×** PHS) | 1,162.78 (**28.4×** PHS) | `[CALCULATED/SIMULATED RESULT]` |

### 6.3 Critical Non-Energy Engineering Constraints (Brutal Engineering Audit)
Beyond the fundamental low volumetric energy density of gravity at building scale (`0.109 kWh/m³` theoretical at `40 m` head, or `0.069 kWh/m³` net electrical — versus `~150–250 kWh/m³` for commercial containerized LiFePO₄ BESS, a **>2,200×** volumetric energy density disadvantage!), deploying Pool-PHS in an active 5-star luxury palace hotel triggers six severe practical constraints:

1. **Luxury Hospitality Amenity & Infinity-Weir Conflict (Critical Operational Clash):** An infinity-edge pool relies on maintaining water level within **$\pm 1.5\text{–}2.0\text{ mm}$** of the perimeter weir crest for both its signature mirror visual effect and continuous surface skimming (`[SECONDARY DATA]`). Even a `5 cm` daytime drawdown breaks the infinity sheet and exposes wet tile walls. Worse, **there is a direct diurnal timing contradiction**: charging with midday solar PV (`10:00–15:00`) requires the pool to be *drawn down during morning guest swimming hours* (`06:30–10:00`), while discharging during evening peak tariffs (`18:00–22:00`) drains the pool while rooftop guests dine or swim! Restricting cycling to closed overnight hours (`23:00–05:30`) breaks direct solar PV coupling unless mediated by a battery, while preserving zero pool drawdown (Case 2) collapses storage to **`1.48 kWh`**.
2. **Structural Dead/Live Load, Cyclic Hydrostatic Fatigue & Seismic Zone IV Risk:** New Delhi lies in **IS 1893 Seismic Zone IV (High Damage Risk)** `[SECONDARY DATA]`. Existing rooftop pools are designed for static full-load water weight (`~11.8 kN/m²` at 1.20 m depth), not high-frequency cyclic emptying/refilling that alters roof-slab bending moments, sloshing dynamics, and waterproofing joint flexure. Expanding to Case 3 (`500 m³` = `500 tonnes` of elevated water) on an existing 11-storey building is structurally prohibitive without full column/shear-wall/foundation underpinning.
3. **Waterproofing, Penstock Penetrations & Flood Risk:** Penetrating an existing post-tensioned 11th-floor rooftop pool shell for a `150 mm` pressurized penstock riser introduces severe membrane-leakage and catastrophic basement/guestroom flooding risks in the event of a burst coupling or failed actuated valve (`4 bar` static head at Basement B3!). Dual fail-closed motorized valves, stainless steel double-containment sleeves, and water-hammer arrestors are mandatory.
4. **Water Quality, Hygiene, Thermal Loss & Chlorine Corrosion:** Pool water contains free chlorine (`1–3 ppm`), pH stabilizers, and bather organics and is heated to `27–28 °C` (`[VERIFIED SITE DATA]`). It **cannot** be commingled with potable domestic water, rainwater cisterns, or stormwater tanks due to strict public-health cross-contamination bans; it requires a **dedicated, closed, food-grade/SS-lined Basement B3 hygienic tank (`120 m³`, displacing ~4–5 luxury basement parking bays)** plus continuous disinfection circulation to avoid stagnation/biofilm growth. Furthermore, pumping `27.5 °C` heated pool water down `55 m` of steel pipe into a cooler `20 °C` basement sump and back up in Delhi winters increases thermal heat losses, partially offsetting the tiny `6.22 kWh` electrical recovery!
5. **Acoustic, Vibration & Guest Comfort Limits:** The 11th-floor rooftop sits directly above ultra-luxury suites (Royal Suites / Maharaja Suite on floors 8–10). High-speed PAT/pump impellers (`1,500–3,000 RPM`) and water hammer transients transmit structure-borne noise unless mounted in Basement B3 on inertia bases with spring isolators, flexible braided couplings, and flow velocity kept strictly `<1.5 m/s` (`1.13 m/s` in Case 1).
6. **Legal Non-Usability of Fire-Fighting Water Reserves:** Under the **National Building Code (NBC) of India (Part 4)** `[SECONDARY DATA]`, mandatory rooftop and underground fire-fighting static water reserves MUST remain 100% full and dedicated exclusively to fire suppression at all times; they **cannot legally be drawn down** for energy arbitrage. Any multi-tank augmentation (Case 3) must therefore fund brand-new dedicated non-fire reservoirs.

### 6.4 Honest Engineering Verdict & Recommended Role in System Architecture
Confirming the seminal findings of de Oliveira e Silva & Hendrick (*Applied Energy*, 2016) `[SECONDARY DATA]` under rigorous site-specific Indian hospitality constraints:
1. **Utility-Scale Hotel Electrification Verdict (`NOT FEASIBLE`):** Rooftop swimming pool PHS **cannot** serve as a primary or even secondary bulk energy storage technology for The Leela Palace, New Delhi (`6.22 kWh` vs `16,944 kWh/day` hotel demand; `43.9%` RTE vs `~90%` LiFePO₄ BESS; negative economic arbitrage under DERC ToD tariffs).
2. **Technically Honest Experimental / Hybrid Integration Role (`DS3` Comparative Case):** In Phase 2 (`03_homer_technoecon/`) and Phase 3 (`04_simulink_control_ems/`), **Case 1 (`90 m³`, `40 m` head, `6.216 kWh` net, `4.973 kW` PAT / `11.328 kW` pump, `43.90%` RTE)** is locked as the **realistic, physically honest Rooftop Pool-PHS specification for DS3**, where it acts strictly as a **secondary slow/experimental micro-buffer and sustainability demonstrator** behind the primary **LiFePO₄ BESS** (which handles all real peak-shaving, ToD arbitrage, and islanding transients).
3. **Superior Water-Based Alternative for Real Hotel Retrofits (`Chilled-Water TES`):** If a luxury hotel seeks water-based basement energy storage, converting a dedicated `90–500 m³` Basement B3 tank into **stratified Chilled-Water Thermal Energy Storage (TES)** stores **`209–1,163 kWh_el` equivalent** (`28–34×` higher than gravity Pool-PHS) with zero rooftop structural loading, zero infinity-pool disruption, and direct May–September peak chiller shaving!

---

## 7. Deliverables & Cross-Module Verification Checklist (`02_baseline_and_phs/`)

| File | Rows | Description & Cross-Module Consumer |
| :--- | :---: | :--- |
| [`model_baseline_phs.py`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/02_baseline_and_phs/model_baseline_phs.py) | Script | Deterministic (`SEED=20250101`), stdlib-only Python generator reproducing all 5 CSVs with exact closure checks |
| [`Baseline_Load_Profile.csv`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/02_baseline_and_phs/Baseline_Load_Profile.csv) | 24 | 24-hour annual-average hotel load across all 14 categories + `Total_kW` + 4 Delhi seasonal 24h profiles |
| [`Monthly_Load_Profile.csv`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/02_baseline_and_phs/Monthly_Load_Profile.csv) | 12 | 12-month temp, CDD (base 18 °C), energy, peak kW/kVA, LF, 3-scenario NDMC/DERC bills, CEA v20.0 CO₂ |
| [`Hourly_8760_Load_Profile.csv`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/02_baseline_and_phs/Hourly_8760_Load_Profile.csv) | 8,760 | Locked synthetic 8760h hotel load + calibrated Delhi TMY weather + DERC ToD flags → primary input for `03_homer_technoecon/` |
| [`Meteorological_Data_or_Data_Extraction_Guide.csv`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/02_baseline_and_phs/Meteorological_Data_or_Data_Extraction_Guide.csv) | 12 | Locked 12-month New Delhi meteorological dataset (exact Module 1 match) + NASA POWER / PVGIS v5.3 API strings |
| [`PHS_Design_Calculations.csv`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/02_baseline_and_phs/PHS_Design_Calculations.csv) | 50 | Complete step-by-step Darcy-Weisbach, PAT, energy, power, RTE & TES comparison across Cases 1, 2 & 3 → locked input for `03`, `04`, `05` |
| [`baseline_and_phs_report.md`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/02_baseline_and_phs/baseline_and_phs_report.md) | Report | This complete Phase 1 engineering report |
