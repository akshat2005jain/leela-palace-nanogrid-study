# Phase 4: Cradle-to-Grave Life-Cycle Assessment (LCA) & Environmental Impact Evaluation

**Study Title:** *Swimming Pool as Pumped Hydro Storage: Techno-Economic Optimization, Hierarchical Power Management, and Islanding Detection of a PV/Wind/Battery/Pumped-Hydro Nanogrid for Sustainable Hotel Electrification — Case Study: The Leela Palace, New Delhi, India*  
**Module:** `05_lca_environmental` (Life-Cycle Assessment & Environmental Analysis)  
**Reproducible Model:** [`run_lca_model.py`](./run_lca_model.py) | **Master Data File:** [`LCA_Assumptions_and_Results.csv`](./LCA_Assumptions_and_Results.csv)  
**Synchronized Upstream Modules:** `01_site_lit_data/` (Site, NDMC/DERC Tariff, CEA v20.0 Grid EF), `02_baseline_and_phs/` (Surrogate 8,760 h Load & Pool-PHS Hydraulics), `03_homer_technoecon/` (25-Year DS1/DS2/DS3 Dispatch & Replacements)

---

## Executive Summary & Data Integrity Declaration

> **Strict Software Non-Execution & Transparency Declaration:** Commercial **SimaPro 9.x** software and licensed **ecoinvent 3.x** databases were **NOT executed** in this study. No SimaPro GUI screenshots, proprietary ecoinvent unit-process queries, or fabricated LCIA outputs are claimed or presented. Instead, this module constructs a **100% transparent, deterministic, peer-reviewed-literature-grounded ISO 14040 / 14044 cradle-to-grave simplified LCA model** in pure Python 3 ([`run_lca_model.py`](./run_lca_model.py)), dynamically linked to the locked CSV outputs of Modules 2 and 3. Quantitatively calculated **Global Warming Potential ($\text{GWP}_{100}$)**, **$\text{CO}_2$-eq** inventories, and **Climate-Pathway ReCiPe 2016 (Hierarchist) Endpoint scores** ($\text{DALY}$ and $\text{species}\cdot\text{yr}$ via exact Huijbregts et al. [1] conversion factors) are strictly separated from **literature-derived semi-quantitative ReCiPe 2016 multi-category comparisons** (fine particulate matter, toxicity, land/water use, and mineral/fossil resource scarcity in $\text{USD}_{2013}$). A complete step-by-step **SimaPro 9.x + ecoinvent 3.10 + ReCiPe 2016** replication guide is provided in Section 4.4.

### Data Provenance Classification Taxonomy
Every quantitative parameter and finding in this report and in [`LCA_Assumptions_and_Results.csv`](./LCA_Assumptions_and_Results.csv) is explicitly tagged using the study's mandatory five-class taxonomy:
- **`[VERIFIED SITE DATA]`** — Publicly disclosed facts for The Leela Palace, New Delhi (254 keys, 42,300 m² BUA, LEED Platinum & EDGE Advanced, 11th-floor rooftop infinity pool 25.0 m × 9.0 m × 1.20 m).
- **`[SECONDARY DATA]`** — Verified peer-reviewed LCA inventories, CEA/IMD/MoEF&CC official databases, ICE v3.0 material carbon coefficients, and ReCiPe 2016 characterization factors (all DOIs/URLs individually web-verified).
- **`[ENGINEERING ASSUMPTION]`** — Physically bounded technical/BOM assumptions where proprietary site drawings or supplier EPDs are unavailable (e.g., NDMC 11 kV technical T&D loss fraction, IS 3370 sump wall thickness, EoL recovery brackets).
- **`[CALCULATED/SIMULATED RESULT]`** — Quantities computed deterministically by [`run_lca_model.py`](./run_lca_model.py) or read from locked Module 2 & 3 CSV outputs.
- **`[PROPOSED DESIGN]`** — Nanogrid architectures (`DS1`, `DS2`, `DS3`, `DS3-Ext`) and comparative storage designs evaluated in this study.

### Key Quantitative Findings (`[CALCULATED/SIMULATED RESULT]` — Full Cradle-to-Meter LCA Basis, 25-Year Horizon)
1. **Operational Grid Dominance & Rooftop Space Ceiling:** Delivering `6,184,561.34 kWh/yr` (`154.614 GWh` over 25 years) to the 254-key luxury hotel from the NDMC 11 kV Indian grid (`0.727 kg CO₂/kWh` direct CEA v20.0 Scope 2; `0.890 kg CO₂-eq/kWh` full cradle-to-meter LCA including `10.0%` HV/11 kV T&D losses and upstream coal fuel-cycle/infrastructure) generates **`137,606.49 tCO₂-eq`** over 25 years (`112,404.40 tCO₂` Scope 2). Because usable rooftop PV is physically bounded to **`240.0 kWp`** (`348.20 MWh/yr`, `5.63%` of annual load), operational grid electricity remains **`>99.6%`** of total 25-year emissions across all architectures.
2. **Rooftop Solar PV (`240.0 kWp` TOPCon) Delivers Rapid Environmental Payback:** Standalone rooftop PV achieves a cradle-to-grave intensity of **`27.90 gCO₂-eq/kWh`** (`242.86 tCO₂-eq` net embodied), cutting 25-year full-LCA hotel emissions by **`7,504.64 tCO₂-eq` (`-5.45%`)** with a net Carbon Payback Time (**CPBT**) of just **`0.78 years` (`~9.4 months`)** on a full-LCA basis (`0.96 years` Scope 2 basis).
3. **Recommended Practical Architecture `DS1` (`PV + 400 kWh / 200 kW LiFePO₄ BESS`):** Total net embodied carbon is **`344.62 tCO₂-eq`** (`312.32 t` initial + `63.52 t` Year-15 inverter/LFP/PCS replacement − `31.22 t` Base Commercial EoL credit). `DS1` cuts 25-year full-LCA emissions by **`7,248.54 tCO₂-eq` (`-5.27%`)** (reducing hotel carbon intensity from **`890.00` to `843.12 gCO₂-eq/kWh`**; Scope 2 basis **`727.00` to `689.11 gCO₂-eq/kWh`**), with an overall system CPBT of **`1.13 years`** (`1.39 years` Scope 2) and **`6.73 DALYs`** of climate-pathway human health damage avoided. Notably, adding BESS to `PV-Only` incurs a marginal `+256.10 tCO₂-eq` 25-year trade-off (`+101.76 t` embodied + `+154.34 t` AC conversion losses on grid arbitrage under zero PV curtailment), meaning `DS1` BESS is justified by peak-demand tariff abatement (`-₹36.36M` NPC vs Grid-Only) and `1.51 h` Tier-1 islanding resilience rather than marginal carbon savings.
4. **Conditional Urban Wind (`DS2`, `+15.0 kW` = `3 × 5 kW` Aeolos-V VAWT):** Despite severe urban aerodynamic derating (`CF = 6.61%`, `8,691.01 kWh/yr`) yielding a standalone carbon intensity of **`81.52 gCO₂-eq/kWh`** (~2.9× rooftop PV and ~5–7× utility onshore wind), displacing India's `890 g/kWh` coal-heavy grid still produces a **net 25-year GHG reduction of `-175.74 tCO₂-eq`** vs. `DS1` (incremental wind CPBT = **`2.29 years`** LCA / `2.80 years` Scope 2; total `DS2` abatement = **`7,424.28 tCO₂-eq`, `-5.40%`**). Thus, urban rooftop wind exhibits an **economic–environmental divergence**: it is uneconomic (`+₹7.30M` NPC penalty) yet marginally carbon-positive against India's current coal-dominated grid.
5. **Critical Honest Verdict on Rooftop Swimming Pool-PHS (`DS3` & `DS3-Ext`) — Double Environmental Penalty:** Contrary to common assumptions that hydro storage is universally "low-carbon," a rigorous bottom-up bill-of-materials (BOM) LCA proves that retrofitting The Leela Palace's rooftop infinity pool (`90.0 m³` usable, `40.0 m` head, `6.2157 kWh/cycle`, `43.90%` RTE) as pumped hydro storage imposes a **severe double environmental penalty**:
   - **Embodied Carbon Penalty (`13.80×` LiFePO₄ BESS):** Constructing the hygienic `120 m³` Basement B3 reinforced concrete sump tank (`16.98 t`, `52.1%` of initial BOM), `55 m` of chlorine-resistant DN150 SS 316L penstock riser (`6.96 t`, `21.4%`), seismic brackets/EPDM waterproofing (`3.51 t`, `10.8%`), PAT/motor-generator/cabling (`2.36 t`, `7.3%`), and 15 kW AFE VFD (`1.20 t`, `3.7%`, replaced Year 15) embeds **`29.89 tCO₂-eq` net** (`32.56 t` initial + `2.19 t` Year-15 repl − `4.87 t` EoL). Divided by its tiny 25-year discharge (`23,775 kWh`), Pool-PHS carries **`1,257.0 gCO₂-eq/kWh discharged`** — **`13.80×` higher than LiFePO₄ BESS (`91.1 g/kWh_dis`)** and **`41.2%` dirtier than direct Indian grid electricity (`890 g/kWh`)**!
   - **Operational Round-Trip Loss Penalty:** Charging Pool-PHS from off-peak night grid power at `43.90%` RTE dissipates `1,215.52 kWh/yr` (`30,388 kWh/25yr`), adding `+27.05 tCO₂-eq` (`1,137.6 g/kWh_dis`) of extra grid emissions. Total storage-attributed carbon reaches **`2,394.6 gCO₂-eq/kWh_dis`** (`10.45×` LiFePO₄'s `229.2 g/kWh_dis`), causing `DS3` to emit **`+56.93 tCO₂-eq` MORE** over 25 years than `DS2` (incremental CPBT = **`∞ / Never`**).
   - **Scaling & Retrofit Counterfactuals Still Fail:** Scaling to `500 m³` (`DS3-Ext`, `40.96 kWh/cycle`) still requires `1,010 m³` of new reinforced concrete tanks (`138.04 tCO₂-eq` net → `1,019.7 g/kWh_dis` embodied, `11.19×` LFP, **`+268.23 tCO₂-eq`** net 25-year penalty vs. `DS2`). Even an idealized counterfactual reusing an existing B3 tank with HDPE piping (`7.35 t` net) yields `309.0 g/kWh_dis` embodied (`3.39×` LFP) plus `1,137.6 g/kWh_dis` RTE loss (`1,446.5 g/kWh_dis` total).
   - **Actionable Water-Storage Alternative:** Repurposing the exact same `90.0 m³` water volume as **Chilled-Water Thermal Energy Storage (TES)** (`209.3 kWh_el/cycle`, `90%` thermal RTE) slashes embodied carbon to **`20.3 gCO₂-eq/kWh_el`** (`0.22×` LiFePO₄; **`61.8×` lower than gravity Pool-PHS**).

---

## 1. Goal, Scope, Functional Units & ISO 14040 / 14044 System Boundaries

### 1.1 Standards Compliance & Goal Definition
This environmental assessment follows the four-phase methodological structure of **ISO 14040:2006** (*Environmental management — Life cycle assessment — Principles and framework*) [2] and **ISO 14044:2006** (*Requirements and guidelines*) [3]: (1) Goal and Scope Definition, (2) Life Cycle Inventory (LCI) Analysis, (3) Life Cycle Impact Assessment (LCIA — ReCiPe 2016 framework), and (4) Interpretation & Sensitivity Analysis.

The **goal** is to quantify and compare the 25-year cradle-to-grave greenhouse gas ($\text{GWP}_{100}$) footprint, life-cycle carbon intensity, carbon payback time, climate-driven ReCiPe 2016 endpoint damages, and multi-category environmental trade-offs of electrifying **The Leela Palace, New Delhi** (`28.5801° N, 77.1894° E`; 254 keys; 42,300 m² BUA; LEED Platinum & EDGE Advanced `[VERIFIED SITE DATA]`) across six primary nanogrid configurations (`Grid-Only Baseline`, `PV-Only`, `DS1`, `DS2`, `DS3`, `DS3-Ext`) and three dispatch strategies (`LF`, `CC`, `HPD`), while rigorously testing whether a rooftop swimming-pool pumped hydro retrofit provides net environmental benefit relative to commercial LiFePO₄ battery storage.

### 1.2 Functional Units (FU)
To ensure transparent comparability at both the building-service level and the energy-storage subsystem level, three explicit functional units are defined:
- **FU1 (Primary Intensity Functional Unit):** **`1 kWh` of AC electrical energy delivered** to the hotel electrical load bus over the 25-year service horizon (total delivered energy = `25 yr × 6,184,561.34 kWh/yr = 154,614,033.50 kWh` `[CALCULATED/SIMULATED RESULT]`). Units: `gCO₂-eq / kWh`.
- **FU2 (Facility-Scale Functional Unit):** **25-year continuous hotel electrical service** (`6,184,561.34 kWh/yr`, `16,944.00 kWh/day`, peak `1,119.83 kW` across 254 keys `[CALCULATED/SIMULATED RESULT]`). Units: `tCO₂-eq / 25 yr` and `tCO₂-eq / yr`.
- **FU3 (Storage Subsystem Functional Unit):** **`1 kWh` of stored electrical energy discharged** to the hotel AC bus over 25 years, enabling an exact apples-to-apples comparison between `LiFePO₄ BESS`, `Rooftop Pool-PHS Case 1`, `Multi-Tank PHS Case 3`, the `Existing-Tank/HDPE Counterfactual`, and `Chilled-Water TES`. Units: `gCO₂-eq / kWh_dis` and `kgCO₂-eq / kWh_usable_cap`.

### 1.3 System Boundaries (Cradle-to-Grave, EN 15978 / ISO 14040 Life-Cycle Modules)
The system boundary encompasses **cradle-to-grave** flows across all physical assets added by the nanogrid plus utility grid supply:
- **Included (Inside Boundary):**
  - **Product Stage (Modules A1–A3):** Raw material extraction (quartz/polysilicon, lithium/iron/phosphate, iron/chromium/nickel for SS 316L, Portland cement/rebar, copper, aluminum, GFRP resin, NdFeB rare earths, HDPE/EPDM polymers), refining, cell/module/inverter/PAT/VFD manufacturing, and factory assembly.
  - **Construction & Installation Stage (Modules A4–A5):** Equipment freight, crane rigging for 11th-floor rooftop lifting (PV racks, 5 kW VAWT masts, roof collar), and on-site mechanical/civil installation (`5%` BOM allowance for Pool-PHS; embedded in IEA PVPS BOS and VAWT BOM).
  - **Use Stage — Operational Electricity (Module B6):** 25 years of NDMC 11 kV commercial HT grid imports evaluated on **both** (a) Direct Operational Scope 2 busbar emissions (`0.727 kg CO₂/kWh`, CEA v20.0) and (b) Full Cradle-to-Meter LCA grid emissions (`0.890 kg CO₂-eq/kWh`, incorporating HV+11 kV T&D losses, coal extraction/methane/rail transport, and grid infrastructure).
  - **Use Stage — Scheduled Replacements (Module B4):** Synchronized 100% with Module 3 component lifetimes: Year-15 PV string inverters (`208.7 kW`), Year-15 LiFePO₄ BESS cells/racks (`400 kWh`) + bidirectional PCS (`200 kW`), Year-15 Pool-PHS AFE VFD/PLC + mechanical shaft seals + waterproofing refresh (`15 kW` or `40 kW`), and Year-20 urban VAWT major mechanical/blade/inverter overhaul (`15 kW`).
  - **End-of-Life & Circularity Credits (Modules C1–C4 & Module D):** Decommissioning, transport, mechanical/hydrometallurgical/direct recycling, metal scrap recovery, concrete demolition, and non-recyclable composite/cell waste handling, explicitly parameterized across three sensitivity pathways (`Conservative Cut-Off`, `Base Commercial`, `Optimistic Circular`).
- **Excluded (Cut-Off Criteria, Explicitly Disclosed):**
  - Existing hotel superstructure, existing 11th-floor rooftop swimming pool shell (`25.0 m × 9.0 m × 1.20 m`, already built in 2011 `[VERIFIED SITE DATA]`), existing hotel 11 kV/415 V transformers, existing chillers, and existing backup diesel generators (common sunk baseline across Grid-Only and all nanogrid architectures — **zero baseline pool construction carbon is charged to Pool-PHS; ONLY incremental retrofit materials are counted**).
  - Routine O&M technician commutes and bi-weekly PV module washing water (typically `<0.3%` of total embodied GHG in commercial rooftop PV LCAs [4]).
  - Minor control cabling/sensors already accounted within BOS/VFD allowances.

### 1.4 Cross-Module Locked Input Synchronization (`Modules 1, 2 & 3 → Module 5`)
[`run_lca_model.py`](./run_lca_model.py) loads `../02_baseline_and_phs/PHS_Design_Calculations.csv` and `../03_homer_technoecon/DS1_DS2_DS3_Comparison.csv` dynamically at runtime and enforces automated `assert` checks verifying `<0.015 tCO₂/yr` Scope 2 closure with Module 3 across all 10 configurations:

| Synchronized Parameter | Locked Study Value | Source Module | Provenance Tag |
| :--- | :--- | :---: | :--- |
| Annual Hotel Electricity Demand | `6,184,561.34 kWh/yr` (`154,614,033.50 kWh / 25 yr`) | Mod 2 / Mod 3 | `[CALCULATED/SIMULATED RESULT]` |
| Project Evaluation Horizon ($N$) | `25 years` | Mod 3 | `[ENGINEERING ASSUMPTION]` |
| Locked Scope 2 Grid EF (CEA v20.0) | `0.7270 kg CO₂/kWh` (`727.0 g/kWh`; FY 2023–24) | Mod 1 / Mod 2 / Mod 3 | `[SECONDARY DATA]` |
| Rooftop Pool Verified Dimensions | `25.0 m × 9.0 m × 1.20 m` (`270.0 m³` static) | Mod 1 / Mod 2 | `[VERIFIED SITE DATA]` |
| Pool-PHS Case 1 (Locked DS3) | `90.0 m³` usable, `120.0 m³` B3 sump, `40.0 m` head, `55 m` DN150 SS 316L, `6.2157 kWh`, `43.90%` RTE, `951.00 kWh/yr` dis, `1,215.52 kWh/yr` loss | Mod 2 / Mod 3 | `[PROPOSED DESIGN]` / `[CALCULATED/SIMULATED RESULT]` |
| Pool-PHS Case 3 (`DS3-Ext`) | `500.0 m³` usable (`410 m³` aux + `600 m³` B3 sump), `45.0 m` head, `65 m` DN250 SS 316L, `40.9621 kWh`, `48.06%` RTE, `5,414.86 kWh/yr` dis | Mod 2 / Mod 3 | `[PROPOSED DESIGN]` / `[CALCULATED/SIMULATED RESULT]` |
| Solar PV (`PV-Only`, `DS1`–`DS3`) | `240.0 kWp` TOPCon (`208.7 kW_AC` inv, Yr-15 inv repl), `348,202.29 kWh/yr` (`100%` self-consumed) | Mod 3 | `[PROPOSED DESIGN]` / `[CALCULATED/SIMULATED RESULT]` |
| LiFePO₄ BESS (`DS1`–`DS3`) | `400.0 kWh / 200.0 kW` PCS (`15–90%` SOC, `86.56%` AC RTE, `15.0 yr` life → Yr-15 repl), `44,685.22 kWh/yr` dis (`DS1 HPD`) | Mod 3 | `[PROPOSED DESIGN]` / `[CALCULATED/SIMULATED RESULT]` |
| Urban VAWT Wind (`DS2`, `DS3`) | `15.0 kW` (`3 × 5 kW Aeolos-V`, `42 m` hub, `CF 6.61%`, Yr-20 overhaul), `8,691.01 kWh/yr` | Mod 3 | `[PROPOSED DESIGN]` / `[CALCULATED/SIMULATED RESULT]` |

---

## 2. Life Cycle Inventory (LCI): Verified Secondary Factors & Bottom-Up BOMs

### 2.1 India Grid Electricity Life-Cycle Emission Factor (NDMC 11 kV HT Supply)
A critical methodological error in simplified microgrid studies is applying direct power-plant stack emission factors directly to consumer-meter electricity without accounting for transmission/distribution losses or upstream fuel cycles. To maintain exact parity with Modules 1–3 **and** ISO 14044 cradle-to-meter rigor, this study explicitly tracks **both** grid boundaries:

| Grid Carbon Component | Value | Units | Mathematical Basis & Verified Source | Data Class |
| :--- | :---: | :---: | :--- | :--- |
| **Direct Busbar Stack Emission Factor (CEA v20.0)** | **`0.7270`** | `kg CO₂/kWh` | CEA *CO₂ Baseline Database* v20.0 (Dec 2024, FY 2023–24 national weighted average incl. RE & imports) [5] | `[SECONDARY DATA]` |
| **Combined HV + 11 kV HT Technical T&D Loss ($L_{\text{TD}}$)** | **`10.0%`** | `%` | Bounded between Northern Region HV loss (~3.15%, CEA FY 2023–24) + NDMC total distribution loss (`12.8%` FY23–24, `8.4%` FY24–25 [6]) and CEA national total system loss (`17.63%` [7]) | `[ENGINEERING ASSUMPTION]` |
| **T&D Loss Carbon Adder ($\Delta EF_{\text{TD}}$)** | **`+0.0808`** | `kg CO₂/kWh` | $0.7270 \times \left(\frac{1}{1 - 0.10} - 1\right) = 0.080778\text{ kg/kWh}$ (busbar+T&D = `0.8078`) | `[CALCULATED/SIMULATED RESULT]` |
| **Upstream Coal Fuel-Cycle, $\text{CH}_4$, Rail & Grid Infra** | **`+0.0822`** | `kg CO₂-eq/kWh` | Domestic coal mining/fugitive $\text{CH}_4$/washing/rail transport & T&D infrastructure across ~72% coal fleet: Mallapragada et al. (2019) [8], Treyer & Bauer (2016) [9, 10], Malode et al. (2023) [11] | `[SECONDARY DATA]` |
| **Full Cradle-to-Meter Life-Cycle Grid EF ($EF_{\text{grid,LCA}}$)** | **`0.8900`** | `kg CO₂-eq/kWh` | $0.7270 + 0.080778 + 0.082222 = \mathbf{0.8900\text{ kg CO}_2\text{-eq/kWh}}$ (`890.0 g/kWh`; aligns with ecoinvent India MV market range `850–920 g/kWh` [10]) | `[CALCULATED/SIMULATED RESULT]` |
| **Sensitivity: CEA v21.0 (FY 2024–25) Op / LCA** | `0.7100 / 0.8691` | `kg CO₂-eq/kWh` | CEA v21.0 FY 2024–25 (`0.710 / 0.90 + 0.0802`) [5] | `[SECONDARY DATA]` / `[CALCULATED/SIMULATED RESULT]` |
| **Sensitivity: Marginal RE Combined Margin (75:25)** | `0.8600` | `kg CO₂/kWh` | $0.75 \times OM(0.962) + 0.25 \times BM(0.552)$ (Module 1 CEA v20.0) [5] | `[CALCULATED/SIMULATED RESULT]` |
| **Sensitivity: 25-Yr Dynamic Grid Decarbonization** | `0.5453 / 0.6675` | `kg CO₂-eq/kWh` | Linear 50% grid decarbonization Yr 1→25 (mean multiplier `0.75×` on `0.727` / `0.890`) under India's 500 GW / Net-Zero 2070 trajectory | `[ENGINEERING ASSUMPTION]` |

### 2.2 Renewable Generation & LiFePO₄ BESS Secondary LCI Factors

| Subsystem & Component | Embodied Factor | Units | Replacement Rule (25 yr) | Base EoL Credit | Verified Literature Basis | Data Class |
| :--- | :---: | :---: | :--- | :---: | :--- | :--- |
| **Solar PV Modules (Mono-Si / N-Type TOPCon)** | `810.0` | `kg CO₂-eq/kWp` | None (25-yr life) | `-10.0%` (PV system net) | Müller et al. (2021) China/Asia mono-Si manufacturing (`~810 kg/kWp`) [12] | `[SECONDARY DATA]` |
| **Solar PV Rooftop BOS (Ballasted Rack, Cables)** | `210.0` | `kg CO₂-eq/kWp` | None (25-yr life) | Included in PV net | Frischknecht et al. (2020), IEA PVPS Task 12 T12-19:2020 [4]; Hsu et al. (2012) [13] | `[SECONDARY DATA]` |
| **Solar PV String Inverters (`208.7 kW_AC`)** | `60.0` | `kg CO₂-eq/kW_AC` | `1×` at Year 15 (`100%`) | Included in PV net | ecoinvent / IEA PVPS Task 12 commercial inverter range (`40–72 kg/kW`) [4] | `[SECONDARY DATA]` |
| **Urban VAWT Wind (`Aeolos-V 5 kW`, 42 m hub)** | `960.0` | `kg CO₂-eq/kW` | `1×` at Year 20 (`50%` overhaul) | `-18.0%` (90% metal scrap) | Bottom-up BOM (`4,800 kg/5 kW` unit, Table 2.3); Kabir et al. (2012) [14]; Glassbrook et al. (2014) [15] | `[CALCULATED/SIMULATED RESULT]` |
| **LiFePO₄ BESS Cells + Module Pack (`400 kWh`)** | `85.0` | `kg CO₂-eq/kWh_nom` | `1×` at Year 15 (`100%`) | `-4.0%` (BESS+PCS net) | Emilsson & Dahllöf (2019, `61–106 kg/kWh`) [16]; Peters et al. (2017) [17]; Dai et al. (2019) [18]; Chordia et al. (2021) [19]; Kallitsis et al. (2024) [20] | `[SECONDARY DATA]` |
| **LiFePO₄ Stationary Peripherals (Rack, Liquid Cool, BMS)** | `20.0` | `kg CO₂-eq/kWh_nom` | `1×` at Year 15 (`50%` refresh) | Included in BESS net | Jasper et al. (2022) primary-data stationary LFP dismantling [21] | `[SECONDARY DATA]` |
| **Bidirectional BESS PCS Inverter (`200.0 kW`)** | `65.0` | `kg CO₂-eq/kW` | `1×` at Year 15 (`100%`) | Included in BESS net | CIBSE TM65 [22] / ecoinvent power electronics; Jasper et al. (2022) [21] | `[SECONDARY DATA]` |

> **Verification Check on Solar PV Combined Intensity:** Initial PV embodied carbon = $240\times(810+210) + 208.7\times 60 = 257.32\text{ tCO}_2\text{-eq}$ (`1,072.2 kg CO₂-eq/kWp`, matching IEA PVPS Task 12's `1,100–1,130 kg/kWp` benchmark [4]). Adding Year-15 inverter replacement (`+12.52 t`) and subtracting Base Commercial mechanical Al/glass/Cu recovery (`-26.98 t`, `-10%` net per Latunussa et al. [23] & Heath et al. [24]) gives **`242.86 tCO₂-eq` net**. Over `8,705.06 MWh` of 25-year Delhi generation (`1,450.84 kWh/kWp/yr`), standalone rooftop PV intensity is **`27.90 gCO₂-eq/kWh`** (`[CALCULATED/SIMULATED RESULT]`) — squarely within UNECE's (2022) `8–83 g/kWh` [25] and NREL's harmonized range [13].

### 2.3 Bottom-Up Urban VAWT Wind BOM (`Aeolos-V 5 kW` Per Unit; 3 Units = 15 kW)
To avoid unverified "black-box" small-wind factors, each `5 kW` H-Darrieus VAWT (`D = 4.5 m, H = 5.2 m` rotor + `4 m` vibration-isolated rooftop tripod mast) is derived from verified **ICE Database v3.0** [26] material factors:

| BOM Component (per `5 kW` VAWT Unit) | Quantity | Unit EF (`kg CO₂-eq/unit`) | Unit Carbon (`kg CO₂-eq`) | Share (%) | Source & Data Class |
| :--- | :---: | :---: | :---: | :---: | :--- |
| Galvanized Steel Tripod Mast, Anchor Plate & Hub | `950.0 kg` | `2.76` | `2,622.00` | `54.6%` | ICE v3.0 hot-dip galvanized steel [26] `[SECONDARY DATA]` |
| GFRP Composite Blades & Rotor Arms (`3 × 5.2 m`) | `160.0 kg` | `3.80` | `608.00` | `12.7%` | Small-wind GFRP composite LCA range (`3.0–4.5`) `[SECONDARY DATA]` |
| PMSG Cast-Iron/Steel Housing & Main Shaft | `120.0 kg` | `2.05` | `246.00` | `5.1%` | ICE v3.0 cast iron (`2.03–2.15`) [26] `[SECONDARY DATA]` |
| PMSG Copper Stator Windings & Power Cabling | `45.0 kg` | `2.71` | `121.95` | `2.5%` | ICE v3.0 world-avg copper [26] `[SECONDARY DATA]` |
| Sintered NdFeB Rare-Earth Permanent Magnets | `12.0 kg` | `30.00` | `360.00` | `7.5%` | Rare-earth magnet refining hotspot [14] `[SECONDARY DATA]` |
| 5 kW Wind Inverter, Rectifier & Dump Load | `5.0 kW` | `80.00` | `400.00` | `8.3%` | CIBSE TM65 / ecoinvent power electronics [22] `[SECONDARY DATA]` |
| Assembly, Freight & 11th-Floor Crane Rigging | `1 unit` | `442.05` | `442.05` | `9.2%` | Manufacturing/rigging allowance (`~9.2%`) `[ENGINEERING ASSUMPTION]` |
| **Total Initial Embodied Carbon (per 5 kW / per kW)** | **`5.0 kW`** | **`960.00 / kW`** | **`4,800.00`** | **`100.0%`** | **`15.0 kW` (3 units) = `14.40 t` init + `7.20 t` Yr-20 − `3.89 t` EoL = `17.71 t` net** |

### 2.4 Bottom-Up Engineering BOM for Rooftop Pool-PHS (`Case 1`, `Case 3`, & `Counterfactual`)
Crucially, chlorinated rooftop swimming pool water cannot be routed through mild carbon-steel piping or unlined sumps due to rapid pitting corrosion and hotel hygiene codes; Module 2 (`PHS_Design_Calculations.csv`) therefore locks **SS 316L** penstocks, an **IS 3370** water-retaining M30 reinforced concrete Basement B3 sump (`120 m³`) with hygienic HDPE lining, **IS 1893 Seismic Zone IV** shaft supports, and EPDM rooftop slab penetration waterproofing. Every material quantity below is physically derived from Module 2's locked geometry (`L = 55 m`, `DN150` Sch 10S SS 316L = `13.85 kg/m`, `6 × 5 × 4 m` B3 tank walls/slabs = `39.1 m³` RC) and multiplied by verified **ICE Database v3.0** [26] and **CIBSE TM65** [22] factors:

| Pool-PHS BOM Item | Case 1: Locked DS3 (`90 m³ / 40 m`) Qty | Case 1 Carbon (`kg CO₂-eq`) | Case 1 Share | Case 3: `DS3-Ext` (`500 m³ / 45 m`) Qty | Case 3 Carbon (`kg CO₂-eq`) | Counterfactual (Reuse Tank + HDPE) (`kg CO₂-eq`) | Unit EF & Source (`[SECONDARY DATA]`) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :--- |
| **Reinforced Concrete Tank(s) (M30, IS 3370)** | `39.10 m³` (`120 m³` B3) | **`16,031.0`** | `49.2%` | `242.40 m³` (`1,010 m³`) | **`99,384.0`** | `0.0` *(reused)* | `410.0 kg/m³` — ICE v3.0 RC [26] |
| **Hygienic Chlorinated-Water HDPE Tank Liner** | `450.0 kg` | **`945.0`** | `2.9%` | `2,200.0 kg` | **`4,620.0`** | `315.0` *(touch-up)* | `2.10 kg/kg` — ICE v3.0 HDPE [26] |
| **Penstock Riser, Manifolds & Valves (SS 316L / HDPE)** | `1,132.0 kg` (DN150, 55 m) | **`6,961.8`** | `21.4%` | `2,725.0 kg` (DN250, 65 m) | **`16,758.8`** | `882.0` *(DN160 HDPE)* | `6.15 kg/kg` SS 316L [26] / `2.10` HDPE |
| **Seismic Zone IV Galv. Steel Brackets & Roof Collar** | `750.0 kg` | **`2,070.0`** | `6.4%` | `2,200.0 kg` | **`6,072.0`** | `966.0` | `2.76 kg/kg` — ICE v3.0 Galv. Steel [26] |
| **Rooftop Pool Penetration EPDM Waterproofing** | `320.0 kg` | **`1,436.8`** | `4.4%` | `950.0 kg` | **`4,265.5`** | `718.4` | `4.49 kg/kg` — ICE v3.0 EPDM [26] |
| **SS 316L PAT & IE4 Motor-Generator Assembly** | `15.0 kW` frame | **`1,875.0`** | `5.8%` | `40.0 kW` frame | **`5,000.0`** | `1,875.0` | `125.0 kg/kW` — CIBSE TM65 / Pump LCA [22] |
| **AFE Bidirectional VFD, Amenity PLC & Sensors** | `15.0 kW` | **`1,200.0`** | `3.7%` | `40.0 kW` | **`3,200.0`** | `1,200.0` | `80.0 kg/kW` — CIBSE TM65 / ecoinvent [22] |
| **11th-Floor-to-B3 Copper Power/Control Cabling** | `180.0 kg` | **`487.8`** | `1.5%` | `400.0 kg` | **`1,084.0`** | `487.8` | `2.71 kg/kg` — ICE v3.0 Copper [26] |
| **Freight, Rigging & Site Installation (5% BOM)** | `5.0%` | **`1,550.4`** | `4.8%` | `5.0%` | **`7,019.2`** | `322.2` | `5.0%` `[ENGINEERING ASSUMPTION]` |
| **Total Initial Cradle-to-Site Embodied Carbon** | — | **`32.5578 t`** | **`100.0%`** | — | **`147.4035 t`** | **`6.7664 t`** | `[CALCULATED/SIMULATED RESULT]` |
| **Year-15 Replacement (VFD/PLC + 30% Seals/EPDM)** | — | **`+2.1935 t`** | — | — | **`+5.9796 t`** | **`+1.9780 t`** | Synchronized with Mod 3 `PHS-05` |
| **Base Commercial EoL Recycling Credit** | `-14.0%` C1 / `-10.0%` C3 | **`-4.8652 t`** | — | — | **`-15.3383 t`** | **`-1.3991 t`** (`-16%`) | 85% metal scrap minus RC demolition |
| **Net 25-Year Cradle-to-Grave Embodied Carbon** | — | **`29.8861 t`** | — | — | **`138.0448 t`** | **`7.3453 t`** | **`Init + Repl − EoL`** |

> **Material Hotspot Insight:** Just two civil/corrosion-resistant items — the **Basement B3 M30 reinforced concrete sump tank (`16.98 t` with HDPE liner = `52.1%`)** and the **DN150 SS 316L penstock riser (`6.96 t` = `21.4%`)** — account for **`73.5%`** of Case 1's initial embodied carbon (and **`81.9%`** for Case 3's `1,010 m³` multi-tank concrete structures + liners [`70.6%`] and DN250 SS 316L riser [`11.4%`]). Unlike mountainous utility-scale PHS where natural valleys provide zero-concrete reservoirs at `300–600 m` head (`5.5–10 gCO₂-eq/kWh` [27, 28]), urban building PHS at `40 m` head must manufacture concrete tanks linearly proportional to water volume.

---

## 3. Mathematical Formulation & Conservation Equations

All calculations in [`run_lca_model.py`](./run_lca_model.py) enforce strict mass-and-carbon conservation:

1. **Net 25-Year Embodied Carbon (`tCO₂-eq`):**
   $$C_{\text{emb,net},k} = \sum_{j \in \{\text{PV, Wind, BESS, PHS}\}} \Big(C_{\text{init},j} + C_{\text{repl},j} - C_{\text{EoL},j}\Big)$$
   where $C_{\text{EoL},j} = f_{\text{EoL},j} \cdot (C_{\text{init},j} + C_{\text{repl},j})$ is positive for a net recycling credit and negative for a net decommissioning/processing burden.
2. **25-Year Operational Grid Carbon (`tCO₂-eq`):**
   $$C_{\text{op},25,k} = 25 \times \frac{E_{\text{grid,import},k} \cdot EF_{\text{grid}}}{1000}$$
   evaluated identically under both Scope 2 ($EF_{\text{grid,op}} = 0.727\text{ kg CO}_2/\text{kWh}$) and Full Cradle-to-Meter LCA ($EF_{\text{grid,LCA}} = 0.890\text{ kg CO}_2\text{-eq/kWh}$).
3. **25-Year Total Cradle-to-Grave Emissions (`tCO₂-eq`):**
   $$C_{\text{tot},25,k} = C_{\text{emb,net},k} + C_{\text{op},25,k}$$
4. **Life-Cycle Carbon Intensity (`gCO₂-eq / kWh delivered`):**
   $$CI_k = \frac{C_{\text{tot},25,k} \times 10^6}{25 \times E_{\text{load,annual}}} = \frac{C_{\text{tot},25,k} \times 10^6}{154{,}614{,}033.50\text{ kWh}}$$
5. **Net 25-Year Percentage Reduction vs. Grid-Only Baseline (`%`):**
   $$R_k = \frac{C_{\text{tot},25,\text{Base}} - C_{\text{tot},25,k}}{C_{\text{tot},25,\text{Base}}} \times 100\%$$
6. **Carbon Payback Time (CPBT, years):**
   $$\text{CPBT}_k = \frac{C_{\text{emb,net},k}}{\Delta C_{\text{op,yr},k}} = \frac{C_{\text{emb,net},k}}{C_{\text{op,yr,Base}} - C_{\text{op,yr},k}}$$
   For incremental technology additions ($A \to B$), $\text{CPBT}_{A \to B} = \frac{\Delta C_{\text{emb,net}}}{-\Delta C_{\text{op,yr}}}$, which equals **$\infty$ (No Payback — Net Carbon Penalty)** whenever adding a storage unit increases annual grid imports ($\Delta C_{\text{op,yr}} > 0$).
7. **Climate-Pathway ReCiPe 2016 Endpoint Damages (Hierarchist, 100-yr) [1]:**
   $$\text{HH}_{\text{GWP},k} = (1000 \cdot C_{\text{tot},25,k}) \times 9.28 \times 10^{-7}\text{ DALY}$$
   $$\text{EQ}_{\text{GWP},k} = (1000 \cdot C_{\text{tot},25,k}) \times \big(2.80 \times 10^{-9} + 7.65 \times 10^{-14}\big)\text{ species}\cdot\text{yr}$$

---

## 4. ReCiPe 2016 (Midpoint H & Endpoint) Impact Assessment & SimaPro 9.x Methodology

### 4.1 ReCiPe 2016 Architecture & Epistemic Boundary Separation
**ReCiPe 2016** (Huijbregts et al., 2017 [1]) harmonizes 18 environmental midpoint indicators into three Areas of Protection (Endpoint damage categories) under three cultural perspectives: **Individualist (I, 20-yr)**, **Hierarchist (H, 100-yr scientific consensus — selected here)**, and **Egalitarian (E, 1000-yr)**. Because full multi-category LCIA across all 18 midpoints requires thousands of elementary substance flows from a licensed ecoinvent database, this study enforces a **strict two-tier methodological separation**:

1. **Tier 1 — Quantitatively Calculated Metrics (`[CALCULATED/SIMULATED RESULT]` in Python):**
   - **Global Warming Potential ($\text{GWP}_{100}$, `kg CO₂-eq` / `tCO₂-eq`)** — full cradle-to-grave across all 10 architectures and sensitivity cases.
   - **Climate-Pathway Human Health Damage (`DALY`)** — exact Huijbregts et al. (2017) Hierarchist CF = `9.28 × 10⁻⁷ DALY/kg CO₂-eq` [1].
   - **Climate-Pathway Ecosystem Quality Damage (`species·yr`)** — exact Huijbregts et al. (2017) Hierarchist CF = `2.80 × 10⁻⁹` (terrestrial) + `7.65 × 10⁻¹⁴` (freshwater) = `2.8000765 × 10⁻⁹ species·yr/kg CO₂-eq` [1]. *(Per UNECE 2022 [25], global warming drives >75% of coal electricity's total ReCiPe Human Health damage, making Climate-Pathway DALY a robust, conservative lower bound.)*
   - **Fossil Fuel Resource Proxy (`tonnes of Indian thermal coal avoided`)** — calculated from displaced 11 kV grid kWh at `0.544 kg coal/kWh_meter` (`~72%` coal grid share × `0.68 kg/kWh_busbar / 0.90`).
2. **Tier 2 — Semi-Quantitative / Literature-Derived Full ReCiPe 2016 Multi-Category Comparison (`[SECONDARY DATA]`):**
   - Synthesizes verified published ReCiPe / ecoinvent LCIA benchmarks from **UNECE (2022)** [25], **Malode et al. (2023)** [11], **Jasper et al. (2022)** [21], **Müller et al. (2021)** [12], **Kabir et al. (2012)** [14], and **Immendoerfer et al. (2017)** [28] for non-climate pathways (**Fine Particulate Matter Formation `kg PM2.5-eq`**, **Human Toxicity `kg 1,4-DCB`**, **Terrestrial Acidification `kg SO₂-eq`**, **Freshwater Eutrophication `kg P-eq`**, **Land Use `m²a crop-eq`**, **Mineral Resource Scarcity SOP `kg Cu-eq`**, **Fossil Resource Scarcity FFP `kg oil-eq`**, and **Endpoint Resource Scarcity `USD2013`**).

### 4.2 Quantitatively Calculated Climate-Pathway ReCiPe 2016 Endpoint Results (25 Years)

| Architecture (`HPD` Primary + Baseline) | 25-Yr Total Full-LCA GHG (`tCO₂-eq`) | Climate-Pathway Human Health (`DALY / 25 yr`) | Health Damage Avoided (`DALY`) | Climate-Pathway Ecosystems (`species·yr / 25 yr`) | Ecosystem Damage Avoided (`species·yr`) | Thermal Coal Displaced (`tonnes / 25 yr`) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **Grid-Only Baseline (`LF`)** | `137,606.49` | `127.70` | `0.00` | `0.3853` | `0.0000` | `0.0` |
| **PV-Only (`240 kWp` Ref)** | `130,101.85` | `120.73` | **`6.96`** | `0.3643` | **`0.0210`** | **`4,735.6`** |
| **DS1 (`PV + 400 kWh LFP BESS`)** | `130,357.95` | `120.97` | **`6.73`** | `0.3650` | **`0.0203`** | **`4,641.2`** |
| **DS2 (`DS1 + 15 kW VAWT Wind`)** | `130,182.21` | `120.81` | **`6.89`** | `0.3645` | **`0.0208`** | **`4,759.5`** |
| **DS3 (`DS2 + 90 m³ Pool-PHS`)** | `130,239.14` | `120.86` | **`6.84`** | `0.3647` | **`0.0206`** | **`4,742.9`** |
| **DS3-Ext (`DS2 + 500 m³ Multi-Tank`)** | `130,450.44` | `121.06` | **`6.64`** | `0.3653` | **`0.0200`** | **`4,679.9`** |

*(Exact 4-decimal records in [`LCA_Assumptions_and_Results.csv`](./LCA_Assumptions_and_Results.csv): e.g., Grid-Only = `127.6988 DALY`, `0.3853 species·yr`; DS1 = `120.9722 DALY`, `0.3650 species·yr` `[CALCULATED/SIMULATED RESULT]`.)*

### 4.3 Multi-Category ReCiPe 2016 Trade-Off Synthesis (Non-Climate Pathways `[SECONDARY DATA]`)

| ReCiPe 2016 Damage Category & Key Midpoints | India Coal-Heavy Grid (`NDMC 11 kV`) | Solar PV (`240 kWp` Rooftop TOPCon) | Urban VAWT Wind (`15 kW`) | LiFePO₄ BESS (`400 kWh / 200 kW`) | Rooftop Pool-PHS (`Case 1 / Case 3`) | Net Architectural Impact (`DS1` vs `Grid-Only` vs `DS3`) |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Human Health (`DALY`)** — *GWP, Fine Particulate Matter (`kg PM2.5-eq`), Human Toxicity (`kg 1,4-DCB`)* | **Very High:** Direct coal stack $\text{PM}_{2.5}/\text{SO}_x/\text{NO}_x$ + ash heavy metals [11, 25] | **Very Low (10–25× below coal):** Upstream wafer/inverter manufacturing only [4, 25] | **Low–Moderate:** Steel smelting & NdFeB refining toxicity per low urban kWh [14] | **Moderate (Hotspot: PCS & Cu):** Jasper et al. (2022) [21] show inverter/BMS electronics drive `37–85%` of non-GWP toxicity; LFP avoids Co/Ni toxicity | **High per Discharged kWh:** Chromium/nickel smelting (SS 316L) + cement kiln dust + extra coal grid losses (`+30.4 MWh`) | **`DS1` strongly reduces regional Delhi/NR $\text{PM}_{2.5}$ & $\text{SO}_2$**; `DS3` slightly worsens non-climate human toxicity vs `DS2` due to SS 316L + extra grid losses |
| **Ecosystem Quality (`species·yr`)** — *GWP, Terrestrial Acidification, Freshwater Eutrophication, Land Use* | **Very High:** Open-cast coal mining land transformation, fly ash leachate, acid rain [8, 11, 25] | **Very Low:** **Zero incremental land use** (mounted on existing hotel rooftop); silver/copper mining eutrophication [12, 25] | **Low:** Zero land occupation (rooftop); minor acoustic/avian localized footprint | **Low–Moderate:** Lithium brine/spodumene water & tailings impacts [19, 20]; zero land footprint | **High per kWh:** Cement limestone quarrying + stainless steel tailings + zero river habitat benefit (artificial basin) | **Zero land-use penalty** for rooftop PV (`1,600 m²` existing roof); `DS3` degrades ecosystem score vs `DS2` |
| **Resource Scarcity (`USD2013`)** — *Mineral Scarcity SOP (`kg Cu-eq`) & Fossil Scarcity FFP (`kg oil-eq`)* | **Very High Fossil (`FFP`), Low Mineral:** Depletes coal reserves (`~0.544 kg/kWh`) [25] | **Low Fossil, Moderate Mineral (`SOP`):** Silver paste, copper cables, aluminum frames [12, 25] | **Moderate–High Mineral per kWh:** NdFeB rare earths (`36 kg` total), copper, galvanized steel | **Highest Mineral (`SOP`) Hotspot:** Lithium carbonate, copper foils, aluminum, power-electronic PCBs [21] | **High Mineral + Bulk Material:** Chromium/nickel/molybdenum in `1.13 t` SS 316L + `39.1 m³` concrete + **negative fossil savings** | **Classic energy-transition trade-off:** `DS1` trades massive fossil depletion savings (`-4,641 t` coal) for modest mineral scarcity (`Li, Cu, Ag`); `DS3` incurs **BOTH** mineral (`Cr, Ni, Mo`) AND extra fossil depletion! |

### 4.4 Reproducible SimaPro 9.x + ecoinvent 3.10 Implementation Protocol
Researchers with commercial **SimaPro 9.x** and **ecoinvent 3.10 (Allocation, Cut-Off by Classification)** licenses can directly replicate and extend this study to all 18 ReCiPe 2016 midpoints by executing the following exact inventory mapping:

| Study Component | Exact SimaPro / ecoinvent 3.10 Process Mapping | Functional Quantity Scaled (DS3 Example) | SimaPro Life-Cycle Stage |
| :--- | :--- | :--- | :--- |
| **India Utility Grid Import** | `Electricity, medium voltage {IN-Northern grid}\| market for electricity, medium voltage \| Cut-off, U` *(or calibrate `IN` MV mix to CEA v20.0 `0.727` + NDMC `10%` T&D)* | `145,895,417.5 kWh` (`25 × 5,835,816.70`) | Use Phase (B6) |
| **Rooftop Solar PV Array** | `Photovoltaic flat-roof installation, 570kWp, single-Si, on roof {RoW/CN}\| Cut-off, U` (scaled linearly to `240 kWp`) + `Inverter, 500kW {RoW}` (`0.4174 units` × 2 incl. Yr-15 repl) | `240.0 kWp` + `417.4 kW` cum. inv | Assembly (A1–A5) + B4 |
| **Urban VAWT Wind (`15 kW`)** | Custom Assembly: `Steel, low-alloyed, hot rolled {RoW}` + `Zinc coat, coils {RoW}` (`2,850 kg`) + `Glass fibre reinforced plastic {RoW}` (`480 kg`) + `Permanent magnet, for electric motor {GLO}` (`36 kg`) + `Copper {GLO}` (`135 kg`) + `Cast iron {RoW}` (`360 kg`) + `Inverter, 2.5kW` (`6 units`) | `3 × 5 kW` initial + `0.5×` Yr-20 overhaul | Assembly + B4 |
| **LiFePO₄ BESS + PCS** | `Battery cell, Li-ion, LFP {CN}\| market for \| Cut-off, U` (`~2,667 kg` @ `150 Wh/kg` × 2 cycles) + `Battery management system` / `Steel, unalloyed` rack (`Jasper et al. 2022` LCI) + `Inverter, 500kW` (`0.40 units` × 2) | `400 kWh` / `200 kW` initial + Yr-15 repl | Assembly + B4 |
| **Rooftop Pool-PHS Case 1** | `Concrete, 30MPa {IN}` (`39.1 m³`) + `Reinforcing steel {IN}` (`4,300 kg`) + `Steel, chromium steel 18/8 {GLO}` (`1,132 kg`) + `Polyethylene, high density, granulate {GLO}` (`450 kg`) + `Synthetic rubber {GLO}` (`320 kg`) + `Steel, galvanized` (`750 kg`) + `Pump, 40W` scaled / `Electric motor, 15kW` + `Frequency converter, 15kW` (×2 incl. Yr-15) | Exact Table 2.4 BOM | Assembly + B4 |
| **LCIA Method Selection** | Run `ReCiPe 2016 Midpoint (H) V1.08 / World (2010) H` AND `ReCiPe 2016 Endpoint (H) V1.08 / World (2010) H/A` with `Waste Scenario` set to India CPCB metal scrap / BWMR 2022 / landfilling | Functional Unit: `1 kWh` delivered (`1 / 154,614,033.5`) | LCIA & Interpretation |

---

## 5. Complete 25-Year Architecture LCA Results & Dispatch Strategy Comparison

### 5.1 Primary Architectures Comparison (Base Commercial EoL, Static Grid EF)
All values match [`LCA_Assumptions_and_Results.csv`](./LCA_Assumptions_and_Results.csv) and [`run_lca_model.py`](./run_lca_model.py) stdout to exact precision (`[CALCULATED/SIMULATED RESULT]`):

| Architecture (`HPD` Primary + Ref) | Init Emb (`tCO₂e`) | Repl Emb (`tCO₂e`) | EoL Credit (`tCO₂e`) | Net Emb (`tCO₂e`) | 25-Yr Op Scope 2 (`tCO₂`) | 25-Yr Tot Scope 2 (`tCO₂e`) | CI Scope 2 (`g/kWh`) | Red. S2 (`%`) | 25-Yr Op Full LCA (`tCO₂e`) | 25-Yr Tot Full LCA (`tCO₂e`) | CI Full LCA (`g/kWh`) | 25-Yr Saved LCA (`tCO₂e`) | Red. LCA (`%`) | CPBT LCA / S2 (`yr`) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **Grid-Only Baseline (`LF`)** | `0.00` | `0.00` | `0.00` | **`0.00`** | `112,404.40` | `112,404.40` | `727.00` | `0.00%` | `137,606.49` | **`137,606.49`** | **`890.00`** | `0.00` | `0.00%` | `0.00 / 0.00` |
| **PV-Only (`240 kWp` Ref)** | `257.32` | `12.52` | `26.98` | **`242.86`** | `106,075.83` | `106,318.69` | `687.64` | `5.41%` | `129,858.99` | **`130,101.85`** | **`841.46`** | **`7,504.64`** | **`5.45%`** | **`0.78 / 0.96`** |
| **DS1 (`PV + LFP BESS`) — Rec.** | `312.32` | `63.52` | `31.22` | **`344.62`** | `106,201.90` | `106,546.52` | `689.11` | `5.21%` | `130,013.33` | **`130,357.95`** | **`843.12`** | **`7,248.54`** | **`5.27%`** | **`1.13 / 1.39`** |
| **DS2 (`DS1 + 15 kW VAWT`)** | `326.72` | `70.72` | `35.11` | **`362.33`** | `106,043.88` | `106,406.21` | `688.21` | `5.34%` | `129,819.88` | **`130,182.21`** | **`841.98`** | **`7,424.28`** | **`5.40%`** | **`1.16 / 1.42`** |
| **DS3 (`DS2 + 90 m³ Pool-PHS`)** | `359.28` | `72.92` | `39.98` | **`392.22`** | `106,065.97` | `106,458.19` | `688.54` | `5.29%` | `129,846.92` | **`130,239.14`** | **`842.35`** | **`7,367.35`** | **`5.35%`** | **`1.26 / 1.55`** |
| **DS3-Ext (`DS2 + 500 m³ PHS`)** | `474.13` | `76.70` | `50.45` | **`500.38`** | `106,150.22` | `106,650.60` | `689.79` | `5.12%` | `129,950.06` | **`130,450.44`** | **`843.72`** | **`7,156.05`** | **`5.20%`** | **`1.63 / 2.00`** |

![25-Year Cradle-to-Grave GHG Emissions Breakdown](./figures/fig1_embodied_vs_operational_carbon.png)
*Figure 1: 25-year cradle-to-grave GHG emissions comparing operational dominance across architectures (Panel A) and high-resolution subsystem embodied carbon stacks with end-of-life credits (Panel B). `[CALCULATED/SIMULATED RESULT]`*

![Life-Cycle Carbon Intensity System vs Standalone Technologies](./figures/fig2_lifecycle_carbon_intensity_and_cpbt.png)
*Figure 2: Delivered hotel life-cycle carbon intensity across grid trajectories (Panel A) contrasted against standalone generation and storage carbon intensities (Panel B), demonstrating that rooftop Pool-PHS embodied carbon per discharged kWh (`1,257 g/kWh`) exceeds India's coal-heavy grid (`890 g/kWh`). `[CALCULATED/SIMULATED RESULT]`*

### 5.2 Incremental Marginal Technology LCA Audit (Decomposing Every Added Subsystem)
Evaluating entire architectures against Grid-Only can mask whether an individual added component genuinely helps or harms the climate (because rooftop PV's large `-7,505 t` savings hides small penalties!). Decomposing **each incremental technology addition** exposes the exact physical truth (`[CALCULATED/SIMULATED RESULT]`, Full LCA `890 g/kWh` basis):

| Incremental Step | $\Delta$ Net Embodied (`tCO₂-eq`) | $\Delta$ 25-Yr Operational Grid GHG (`tCO₂-eq`) | $\Delta$ 25-Yr Net Total GHG (`tCO₂-eq`) | Incremental CPBT (`yr`) | Honest Environmental Verdict |
| :--- | :---: | :---: | :---: | :---: | :--- |
| **1. Add `240 kWp` Rooftop PV** (`PV-Only` vs `Grid-Only`) | `+242.86` | **`-7,747.50`** | **`-7,504.64`** | **`0.78 yr`** | **Overwhelmingly Positive:** `27.9 g/kWh`; pays back embodied carbon in `<10 months`. |
| **2. Add `400 kWh / 200 kW` LiFePO₄ BESS** (`DS1` vs `PV-Only`) | `+101.76` | `+154.34` | **`+256.10`** | `∞` *(No Payback)* | **Economic/Resilience Trade-Off:** Because PV is 100% self-consumed, grid-charged ToD peak shaving incurs `6.94 MWh/yr` AC loss; justified by `-₹36.4M` NPC & `1.51 h` islanding autonomy, NOT carbon reduction under a static grid EF. |
| **3. Add `15 kW` Urban VAWT Wind** (`DS2` vs `DS1`) | `+17.71` | **`-193.45`** | **`-175.74`** | **`2.29 yr`** | **Carbon-Positive Despite Poor Economics:** `81.5 g/kWh` (~3× PV) still displaces `890 g/kWh` coal grid; however, marginal abatement cost is `₹7.30M / 175.7 t ≈ ₹41,546/tCO₂e` (`$492/tCO₂e`) — ~20× higher than utility RE! |
| **4. Add `90 m³` Rooftop Pool-PHS** (`DS3` vs `DS2`) | `+29.89` | `+27.05` | **`+56.93`** | `∞` *(No Payback)* | **Double Environmental Penalty:** Increases BOTH embodied (`+29.9 t`) AND operational grid emissions (`+27.0 t`) while adding `+₹4.16M` NPC penalty. |
| **5. Add `500 m³` Multi-Tank PHS** (`DS3-Ext` vs `DS2`) | `+138.04` | `+130.19` | **`+268.23`** | `∞` *(No Payback)* | **Severe Scale-Up Penalty:** Scaling concrete tanks worsens total 25-year emissions by `+268.2 tCO₂-eq` and NPC by `+₹24.56M`. |

### 5.3 Dispatch Strategy Impact on Life-Cycle Emissions (`LF` vs `HPD` vs `CC`)
Comparing the three dispatch strategies modeled in Module 3 reveals an insightful operational–environmental coupling (`[CALCULATED/SIMULATED RESULT]`):

| Architecture & Dispatch Strategy | Net Embodied (`tCO₂-eq`) | Annual Grid Import (`MWh/yr`) | 25-Yr Full-LCA Total (`tCO₂-eq`) | Carbon Intensity (`gCO₂-eq/kWh`) | 25-Yr Abatement vs Baseline (`tCO₂-eq`) | Operational Explanation |
| :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| **`DS1 (LF — HOMER Default)`** | `344.62` | `5,836.36` | `130,203.61` | `842.12` | `7,402.88` (`5.38%`) | Zero BESS cycling (`0 MWh` throughput) avoids conversion losses, saving `154.3 t` vs `HPD` but sacrificing `₹8.58M` NPC tariff savings. |
| **`DS1 (HPD — Recommended)`** | `344.62` | `5,843.30` | `130,357.95` | `843.12` | `7,248.54` (`5.27%`) | Selective summer ToD/peak-shaving dispatch (`44.69 MWh/yr`) minimizes NPC (`-₹8.58M` vs LF) with small `+6.94 MWh/yr` conversion loss. |
| **`DS1 (CC — Daily Cycling)`** | `344.62` | `5,851.85` | `130,548.31` | `844.35` | `7,058.18` (`5.13%`) | Aggressive daily cycling (`101.88 MWh/yr`) doubles AC losses (`15.49 MWh/yr`), adding `+190.4 tCO₂-eq` vs `HPD` AND shortening battery life to `13.72 yr`.* |
| **`DS3 (LF — HOMER Default)`** | `392.22` | `5,827.67` | `130,057.83` | `841.18` | `7,548.66` (`5.49%`) | Idle BESS & Pool-PHS avoid all `8.15 MWh/yr` storage losses, confirming that unused Pool-PHS loses less carbon than active Pool-PHS! |
| **`DS3 (HPD — Locked Pool-PHS)`** | `392.22` | `5,835.82` | `130,239.14` | `842.35` | `7,367.35` (`5.35%`) | 153 May–Sep nights of Pool-PHS (`951 kWh/yr` dis, `1,215.5 kWh/yr` loss) add `+27.05 t` operational GHG over `DS2`. |
| **`DS3 (CC — Daily Cycling)`** | `392.22` | `5,846.05` | `130,466.74` | `843.82` | `7,139.75` (`5.19%`) | Daily 365-day cycling of BESS + Pool-PHS (`2,885.6 kWh/yr` PHS loss) maximizes grid losses (`+227.6 tCO₂-eq` worse than `DS3 HPD`).* |

*\*Note on Replacement Count under `CC`: A `13.72 yr` BESS service life still triggers exactly `1×` full physical BESS replacement within the 25-year evaluation horizon (occurring at Year 13.72 rather than Year 15.0 under `HPD`/`LF`, with residual life at Year 25), resulting in identical 25-year net embodied carbon (`344.62 t` for `DS1`; `392.22 t` for `DS3`) across dispatch modes while increasing replacement present-value cost in Module 3.*

---

## 6. Critical Environmental Evaluation: Rooftop Swimming Pool-PHS vs. LiFePO₄ BESS & Chilled-Water TES

The central environmental hypothesis tested in this study is whether repurposing a luxury hotel's rooftop swimming pool as a micro-scale Pumped Hydro Storage reservoir reduces life-cycle environmental burdens compared to electrochemical LiFePO₄ battery storage. **The quantitative answer from bottom-up BOM accounting is an unambiguous NO.**

### 6.1 Apples-to-Apples Storage Carbon Footprint Comparison (FU3: Per Discharged kWh)

| Storage Technology / Scenario | Usable Energy / Cycle (`kWh`) | AC-to-AC RTE (`%`) | 25-Yr Net Embodied (`tCO₂-eq`) | 25-Yr Discharged (`kWh`) | Embodied / Usable Cap (`kg/kWh_cap`) | Embodied / Discharged (`gCO₂e/kWh_dis`) | Grid RTE Loss / Discharged (`gCO₂e/kWh_dis`) | Total Storage Carbon (`gCO₂e/kWh_dis`) | Embodied Ratio vs. LiFePO₄ |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **LiFePO₄ BESS (`400 kWh / 200 kW`, `DS1 HPD`)** | `300.00` | `86.56%` | `101.76` | `1,117,130.5` | `339.2` | **`91.1`** | `138.2` | **`229.2`** | **`1.00×`** |
| **Rooftop Pool-PHS Case 1 (`90 m³ / 40 m`, `DS3 HPD`)** | `6.22` | `43.90%` | `29.89` | `23,775.0` | `4,808.2` | **`1,257.0`** | `1,137.6` | **`2,394.6`** | **`13.80×`** |
| **Rooftop Pool-PHS Case 1 (`Max 365-d/yr Ceiling`)** | `6.22` | `43.90%` | `29.89` | `56,717.5` | `4,808.2` | **`526.9`** | `1,137.3` | **`1,664.3`** | **`5.78×`** |
| **Multi-Tank PHS Case 3 (`500 m³ / 45 m`, `DS3-Ext`)** | `40.96` | `48.06%` | `138.04` | `135,371.5` | `3,370.1` | **`1,019.7`** | `961.7` | **`1,981.4`** | **`11.19×`** |
| **Pool-PHS Case 1 Counterfactual (Reuse Tank + HDPE)** | `6.22` | `43.90%` | `7.35` | `23,775.0` | `1,181.7` | **`309.0`** | `1,137.6` | **`1,446.5`** | **`3.39×`** |
| **Chilled-Water TES Alternative (`Same 90 m³`, `240 d/yr`)** | `209.30` | `90.00%` | `25.55` | `1,255,800.0` | `122.1` | **`20.3`** | `98.9` | **`119.2`** | **`0.22×`** |

![Critical Storage LCA Comparison LiFePO4 vs Pool-PHS](./figures/fig3_storage_lca_lfp_vs_pool_phs.png)
*Figure 3: Storage-attributed carbon footprint per discharged kWh comparing LiFePO₄ BESS, Rooftop Pool-PHS variants, and Chilled-Water TES (Panel A), alongside the bottom-up material hotspot breakdown of Case 1 Pool-PHS (Panel B). `[CALCULATED/SIMULATED RESULT]`*

### 6.2 Four Physical Reasons Why Urban Rooftop Pool-PHS Fails Environmentally
1. **Fundamental Gravitational Energy Density Deficit (`0.069 kWh_el / m³` at `40 m` head):** Lifting `1,000 kg` of water `40 m` stores only `0.109 kWh` gross (`0.069 kWh_el` net after hydraulic and PAT losses). By contrast, commercial LiFePO₄ BESS packs achieve `~150–250 kWh / m³` (rack level) — **`>2,100×` higher volumetric energy density** — enabling `1.12 GWh` of 25-year throughput from a compact containerized rack vs. just `23.8 MWh` from `90 m³` of pool water cycled across 153 amenity-safe summer nights.
2. **Inescapable Concrete Tank & Chlorinated-Water Metallurgy Burden:** Utility-scale PHS achieves low life-cycle carbon (`5–15 gCO₂-eq/kWh` [27, 28]) because natural topography forms both reservoirs at `300–600 m` head without reinforced concrete boxes. In a luxury urban hotel, constructing a hygienic `120 m³` Basement B3 concrete sump (`16.98 t`) plus `55 m` of chlorine-resistant SS 316L riser (`6.96 t`) embeds `4,808.2 kg CO₂-eq` per usable kWh of capacity (`14.18×` LiFePO₄'s `339.2 kg/kWh_usable`). Even scaling 5.5× to `500 m³` (`DS3-Ext`) requires `1,010 m³` of new concrete tanks, locking embodied intensity at `1,019.7 gCO₂-eq/kWh_dis` (`11.19×` LFP).
3. **Catastrophic Grid-Charged Conversion Losses at `43.90%` RTE:** Because `43.90%` electrical RTE loses `1.278 kWh` of charging electricity for every `1.00 kWh` discharged, charging from India's `890 g/kWh` night grid emits **`1,137.6 gCO₂-eq/kWh_dis`** in pure thermodynamic waste heat — **`8.23×` higher** than LiFePO₄'s `138.2 g/kWh_dis` (`86.56%` AC RTE). Even if an existing basement tank and HDPE piping eliminated `75.4%` of net 25-year embodied carbon (zero new RC tank / SS 316L; Counterfactual: `309.0 g/kWh_dis`), total attributed emissions remain **`1,446.5 g/kWh_dis`** (`62.5%` dirtier than direct grid electricity!).
4. **Superior Water-Based Alternative — Chilled-Water Thermal Energy Storage (TES):** Using the exact same `90.0 m³` water volume in an insulated basement tank for chilled-water TES ($\Delta T = 8^\circ\text{C}$, chiller $\text{COP} = 4.0$, Module 2 `PHS-49`) stores **`209.30 kWh_el`** per cycle (`33.7×` higher energy density than gravity!) at `~90%` thermal RTE. Operating across 240 New Delhi cooling days/year (`1.256 GWh_el` shifted over 25 years), TES achieves **`20.3 gCO₂-eq/kWh_el`** embodied (`0.22×` LiFePO₄; **`61.8×` better than Pool-PHS**) and **`119.2 gCO₂-eq/kWh_el`** total attributed carbon!

> **Conditional Breakeven Boundary:** For building-integrated Pool-PHS to achieve a positive net carbon balance, **three simultaneous conditions** would be required: (i) **zero new concrete tank construction** (reusing an already-built idle cistern), (ii) **curtailed zero-carbon surplus renewable electricity** (`>35–40%` on-site RE penetration with export curtailment, eliminating the `1,138 g/kWh` grid-loss penalty), and (iii) **higher static head (`>100–150 m`, e.g., 35+ storey supertall tower)** with daily year-round cycling. None of these three conditions holds at The Leela Palace, New Delhi (`40 m` head, `5.6%` rooftop PV penetration, `0%` PV curtailment).

---

## 7. End-of-Life Recycling Sensitivity, Indian Regulatory Context & Grid Decarbonization

### 7.1 End-of-Life (EoL) Recycling Pathways & Indian Statutory Framework
Two landmark Indian regulations directly govern the end-of-life management of The Leela Palace nanogrid components over its 25-year life (`2025–2050`):
1. **Battery Waste Management Rules (BWMR), 2022 (MoEF&CC, Government of India)** [29]: Enforces Extended Producer Responsibility (EPR) across all lithium-ion chemistries (including industrial/stationary LFP), **prohibits landfilling and incineration**, establishes centralized CPCB EPR certificate trading, and mandates progressive material recovery efficiency reaching **`90%` of dry battery weight for portable/EV Li-ion (and `60%` for industrial batteries) by FY 2026–27** along with mandatory recycled content in new packs.
2. **E-Waste (Management) Rules, 2022 (MoEF&CC, Chapter V & Schedule I, Code `CEEW14`)** [30]: Formally brings solar PV modules, panels, and cells under mandatory CPCB portal registration, separate waste inventory tracking, safe warehousing through `2034–2035`, and CPCB-SOP-compliant material recovery by authorized recyclers.

Crucially, **Ciez & Whitacre (2019, *Nature Sustainability*)** [31] proved a vital chemistry-specific asymmetry for **LiFePO₄ (LFP)**: because LFP contains no cobalt or nickel, conventional **pyrometallurgical and hydrometallurgical** recycling yields **zero or slightly negative net GHG credits** (a net GHG increase due to smelting/acid reagent energy exceeding avoided iron/phosphate mining). Only **direct cathode recycling** (physical recovery and relithiation of intact $\text{LiFePO}_4$ cathode powder) combined with pack aluminum/copper/steel recovery yields substantial life-cycle GHG credits (`-16%` net in our Optimistic Circular pathway).

| EoL Circularity Scenario | PV Net EoL | Wind Net EoL | BESS Net EoL | PHS C1 / C3 EoL | `DS1` Net Emb (`tCO₂e`) | `DS2` Net Emb (`tCO₂e`) | `DS3` Net Emb (`tCO₂e`) | `DS3-Ext` Net Emb (`tCO₂e`) | `DS1` 25-Yr Abatement (`tCO₂e`) | `DS1` CPBT (`yr`) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **Conservative Cut-Off** *(0% PV/LFP credit + disposal/hydromet burden)* | `+2.0%` burden | `-8.0%` credit | `+3.0%` burden | `-4.0%` / `-1.0%` | **`384.42`** | **`404.29`** | **`437.65`** | **`556.14`** | `7,208.74` | `1.27` |
| **Base Commercial Practice** *(Hydromet LFP + Mech PV + Metal Scrap)* | `-10.0%` credit | `-18.0%` credit | `-4.0%` credit | `-14.0%` / `-10.0%` | **`344.62`** | **`362.33`** | **`392.22`** | **`500.38`** | `7,248.54` | `1.13` |
| **Optimistic Circular Economy** *(Direct LFP + FRELP PV + BWMR 2022)* | `-18.0%` credit | `-25.0%` credit | `-16.0%` credit | `-20.0%` / `-15.0%` | **`310.31`** | **`326.51`** | **`354.31`** | **`456.89`** | `7,282.85` | `1.02` |

Transitioning from Conservative Cut-Off to Optimistic Circular direct recycling reduces `DS1` net embodied carbon by **`19.3%`** (`-74.11 tCO₂-eq`, shortening CPBT from `1.27` to `1.02 yr`), and cuts `DS3` embodied carbon by **`19.0%`** (`-83.34 tCO₂-eq`), yet **never alters the comparative architectural ranking**: `DS3` remains strictly worse than `DS2` under every EoL pathway.

### 7.2 Grid Carbon Boundary & 25-Year Decarbonization Sensitivity

| Grid Carbon Trajectory / Accounting Boundary | Effective Grid EF (`gCO₂e/kWh`) | `PV-Only` Abatement (`tCO₂e`) | `DS1` Abatement (`tCO₂e`) | `DS2` Abatement (`tCO₂e`) | `DS3` Abatement (`tCO₂e`) | `DS3-Ext` Abatement (`tCO₂e`) | `DS1` CI (`g/kWh`) | `DS1` CPBT (`yr`) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **Full Cradle-to-Meter LCA (`NDMC 11 kV`, Base)** | `890.0` | `7,504.64` | **`7,248.54`** | **`7,424.28`** | **`7,367.35`** | `7,156.05` | `843.12` | `1.13` |
| **CEA v21.0 Full LCA (`FY 2024–25`)** | `869.1` | `7,322.61` | **`7,070.14`** | **`7,241.33`** | **`7,185.03`** | `6,976.16` | `823.36` | `1.16` |
| **CEA v20.0 Marginal CM (`75:25` Solar/Wind)** | `860.0` | `7,243.49` | **`6,992.59`** | **`7,161.81`** | **`7,105.79`** | `6,897.97` | `814.77` | `1.17` |
| **Operational Scope 2 Direct (`CEA v20.0`)** | `727.0` | `6,085.72` | **`5,857.89`** | **`5,998.19`** | **`5,946.22`** | `5,753.81` | `689.11` | `1.39` |
| **Dynamic 25-Yr Grid Decarbonization (`-50%` by Yr 25)** | `667.5` *(25-yr avg)* | `5,567.77` | **`5,350.25`** | **`5,477.63`** | **`5,427.46`** | `5,241.94` | `632.90` | `1.51` |

![EoL Recycling and Grid Decarbonization Sensitivity](./figures/fig4_eol_recycling_and_grid_sensitivity.png)
*Figure 4: Sensitivity of net 25-year embodied carbon to End-of-Life circularity pathways (Panel A) and sensitivity of 25-year cumulative GHG abatement to grid carbon boundaries and 25-year Indian grid decarbonization (Panel B). `[CALCULATED/SIMULATED RESULT]`*

**Key Robustness Conclusion:** Even under an aggressive 50% linear decarbonization of the Indian national grid by 2050 (averaging `667.5 gCO₂-eq/kWh` full LCA), `DS1` still saves **`5,350.25 tCO₂-eq`** with a **`1.51-year`** CPBT — and across **all five grid boundaries**, adding rooftop Pool-PHS (`DS3` and `DS3-Ext`) strictly **reduces** net 25-year GHG abatement relative to `DS2` (`-56.9 t` at `890 g/kWh`; `-50.2 t` even under dynamic decarbonization).

---

## 8. Transparent Limitations & Actionable Decarbonization Roadmap for The Leela Palace

### 8.1 Explicit Methodological Limitations
1. **Simplified Python LCI vs. Full Matrix-Inversion ecoinvent/SimaPro LCA:** Quantitative calculations strictly cover $\text{GWP}_{100}$ (`kg CO₂-eq`), Climate-Pathway ReCiPe 2016 Endpoints (`DALY`, `species·yr`), and thermal coal proxy; non-climate midpoints (PM2.5, acidification, eutrophication, ecotoxicity, exact SOP `kg Cu-eq` / `USD2013`) are literature-derived benchmarks pending commercial SimaPro 9.x execution per Section 4.4.
2. **Time-Invariant Marginal Grid Carbon Intensity (Static Hourly EF):** Both CEA v20.0 (`0.727`) and our Full LCA factor (`0.890`) are annual averages rather than hourly marginal emission factors (MEFs). In India's solar-rich daytime grid (11:00–15:00 IST), hourly MEFs may dip slightly while evening coal-ramping hours (19:00–23:00 IST) run at ~`0.95–1.05 kg/kWh`. However, because `DS1` BESS and `DS3` Pool-PHS charge overnight (`04:00–06:00` coal baseload, NOT midday solar!) to shave evening coal peaks, time-varying hourly MEFs **would not rescue** Pool-PHS's `43.90%` round-trip loss (`2.28 kWh` of night coal burned per `1.00 kWh` of evening coal displaced!).
3. **Absence of Supplier-Specific EPDs & Measured Hotel Metering:** All embodied factors are peer-reviewed secondary averages (`±15–25%` supply-chain uncertainty depending on Indian domestic PLI solar manufacturing vs. Chinese imports), and baseline electricity (`6.18 GWh/yr`) is a LEED Platinum / EDGE Advanced surrogate rather than measured NDMC utility bills.
4. **Water-Evaporation & Pool Heating Thermal Coupling Excluded:** Cycling temperature-controlled rooftop pool water (`28–30 °C`) into an unheated Basement B3 concrete sump (`~22–25 °C` ground temperature) would induce parasitic conductive heat loss during New Delhi winters (Dec–Feb) and extra chlorine volatilization, imposing an **additional** unmodeled operational heating carbon penalty on Pool-PHS (reinforcing our negative verdict!).

### 8.2 Actionable Environmental Recommendations for Luxury Urban Hotels
1. **Deploy `DS1` (`240 kWp` Rooftop PV + `400 kWh / 200 kW` LiFePO₄ BESS) First:** Maximizes techno-economic value (`-₹36.36M` NPC), secures `1.51 h` Tier-1 critical islanding resilience, cuts 25-year hotel emissions by `7,248.5 tCO₂-eq` (`1.13 yr` CPBT), and avoids `6.73 DALYs` of climate-driven human health damage.
2. **Reject Rooftop Swimming Pool-PHS & Substitute Chilled-Water TES:** Do not build gravity-driven Pool-PHS at `40 m` building head (`1,257 g/kWh_dis` embodied, `2,395 g/kWh_dis` total, net `+56.9 tCO₂-eq` penalty). Instead, pair `DS1` with a basement **Chilled-Water Thermal Energy Storage (TES)** tank (`20.3 g/kWh_el` embodied, `33.7×` higher energy density) to shift daytime chiller demand off-peak!
3. **Deep Decarbonization Beyond the `5.6%` Rooftop Ceiling (Off-Site Open Access / Green PPA):** Because physical roof area limits on-site generation at The Leela Palace to `~5.6%` of its `6.18 GWh/yr` load, achieving `>50–80%` Scope 2 & life-cycle decarbonization aligned with LEED/EDGE Net-Zero targets requires **off-site ISTS / Delhi Open Access Solar-Wind Hybrid Power Purchase Agreements (PPAs)** or **DERC Group Net Metering**, paired with BWMR-compliant direct-recycling end-of-life contracts for the `DS1` LiFePO₄ BESS.

---

## 9. Verified Peer-Reviewed & Regulatory References

All references, authors, journals, years, and DOIs/URLs below were independently verified via web search:

1. M. A. J. Huijbregts, Z. J. N. Steinmann, P. M. F. Elshout, G. Stam, F. Verones, M. Vieira, M. Zijp, A. Hollander, and R. van Zelm, "ReCiPe2016: a harmonised life cycle impact assessment method at midpoint and endpoint level," *The International Journal of Life Cycle Assessment*, vol. 22, no. 2, pp. 138–147, Feb. 2017. DOI: [10.1007/s11367-016-1246-y](https://doi.org/10.1007/s11367-016-1246-y)
2. International Organization for Standardization, *ISO 14040:2006 — Environmental management — Life cycle assessment — Principles and framework*, Geneva, Switzerland: ISO, 2006. Available: `https://www.iso.org/standard/37456.html`
3. International Organization for Standardization, *ISO 14044:2006 — Environmental management — Life cycle assessment — Requirements and guidelines*, Geneva, Switzerland: ISO, 2006. Available: `https://www.iso.org/standard/38498.html`
4. R. Frischknecht, P. Stolz, L. Krebs, M. de Wild-Scholten, P. Sinha, V. Fthenakis, H. C. Kim, M. Raugei, and M. Stucki, *Life Cycle Inventories and Life Cycle Assessments of Photovoltaic Systems*, IEA PVPS Task 12, Report T12-19:2020, ISBN 978-3-907281-14-7, 2020. Available: `https://iea-pvps.org/`
5. Central Electricity Authority (CEA), Ministry of Power, Government of India, *CO₂ Baseline Database for the Indian Power Sector — User Guide Version 20.0 (FY 2023–24)*, New Delhi, Dec. 2024 (and *Version 21.0*, FY 2024–25). Available: `https://cea.nic.in/cdm-co2-baseline-database/?lang=en`
6. Power Finance Corporation (PFC) / Delhi Electricity Regulatory Commission (DERC), *Report on Performance of Power Utilities — NDMC AT&C and Distribution Losses (FY 2023–24: 12.8%; FY 2024–25: 8.4%)*, New Delhi, 2024–2025. Available: `https://www.derc.gov.in/`
7. Central Electricity Authority (CEA), Ministry of Power, Government of India, *All India Electricity Statistics — General Review (FY 2023–24 System T&D Losses: 17.63%; Northern Region Transmission Loss ~3.15%)*, New Delhi, 2024. Available: `https://cea.nic.in/`
8. D. S. Mallapragada, I. Naik, K. Ganesan, R. Banerjee, and I. J. Laurenzi, "Life Cycle Greenhouse Gas Impacts of Coal and Imported Gas-Based Power Generation in the Indian Context," *Environmental Science & Technology*, vol. 53, no. 1, pp. 539–549, Jan. 2019. DOI: [10.1021/acs.est.8b04539](https://doi.org/10.1021/acs.est.8b04539)
9. K. Treyer and C. Bauer, "Life cycle inventories of electricity generation and power supply in version 3 of the ecoinvent database—part I: electricity generation," *The International Journal of Life Cycle Assessment*, vol. 21, no. 9, pp. 1236–1254, Sep. 2016 (online-first 2013). DOI: [10.1007/s11367-013-0665-2](https://doi.org/10.1007/s11367-013-0665-2)
10. K. Treyer and C. Bauer, "Life cycle inventories of electricity generation and power supply in version 3 of the ecoinvent database—part II: electricity markets," *The International Journal of Life Cycle Assessment*, vol. 21, no. 9, pp. 1255–1268, Sep. 2016. DOI: [10.1007/s11367-013-0694-x](https://doi.org/10.1007/s11367-013-0694-x)
11. S. Malode, R. Prakash, and J. C. Mohanta, "A life cycle assessment of coal-fired thermal power plants with post-combustion control techniques: an India scenario," *Environmental Science and Pollution Research*, vol. 30, no. 39, pp. 90639–90655, 2023. DOI: [10.1007/s11356-023-28447-3](https://doi.org/10.1007/s11356-023-28447-3)
12. A. Müller, L. Friedrich, C. Reichel, S. Herceg, M. Mittag, and D. H. Neuhaus, "A comparative life cycle assessment of silicon PV modules: Impact of module design, manufacturing location and inventory," *Solar Energy Materials and Solar Cells*, vol. 230, 111277, Sep. 2021. DOI: [10.1016/j.solmat.2021.111277](https://doi.org/10.1016/j.solmat.2021.111277)
13. D. D. Hsu, P. O'Donoughue, V. Fthenakis, G. A. Heath, H. C. Kim, P. Sawyer, J.-K. Choi, and D. E. Turney, "Life Cycle Greenhouse Gas Emissions of Crystalline Silicon Photovoltaic Electricity Generation: Systematic Review and Harmonization," *Journal of Industrial Ecology*, vol. 16, no. S1, pp. S122–S135, Apr. 2012. DOI: [10.1111/j.1530-9290.2011.00439.x](https://doi.org/10.1111/j.1530-9290.2011.00439.x)
14. M. R. Kabir, B. Rooke, G. D. M. Dassanayake, and B. A. Fleck, "Comparative life cycle energy, emission, and economic analysis of 100 kW nameplate wind power generation," *Renewable Energy*, vol. 37, no. 1, pp. 133–141, Jan. 2012. DOI: [10.1016/j.renene.2011.06.003](https://doi.org/10.1016/j.renene.2011.06.003)
15. K. A. Glassbrook, A. H. Carr, M. L. Drosnes, T. R. Oakley, R. Kamens, and S. H. Gheewala, "Life cycle assessment and feasibility study of small wind power in Thailand," *Energy for Sustainable Development*, vol. 22, pp. 66–73, Oct. 2014. DOI: [10.1016/j.esd.2013.12.004](https://doi.org/10.1016/j.esd.2013.12.004)
16. E. Emilsson and L. Dahllöf, *Lithium-Ion Vehicle Battery Production — Status 2019 on Energy Use, CO₂ Emissions, Use of Metals, Products Environmental Footprint, and Recycling*, IVL Swedish Environmental Research Institute, Report C 444, Stockholm, Nov. 2019. Available: `https://www.ivl.se/`
17. J. F. Peters, M. Baumann, B. Zimmermann, J. Braun, and M. Weil, "The environmental impact of Li-Ion batteries and the role of key parameters — A review," *Renewable and Sustainable Energy Reviews*, vol. 67, pp. 491–506, Jan. 2017. DOI: [10.1016/j.rser.2016.08.039](https://doi.org/10.1016/j.rser.2016.08.039)
18. Q. Dai, J. C. Kelly, L. Gaines, and M. Wang, "Life Cycle Analysis of Lithium-Ion Batteries for Automotive Applications," *Batteries*, vol. 5, no. 2, art. 48, Jun. 2019. DOI: [10.3390/batteries5020048](https://doi.org/10.3390/batteries5020048)
19. M. Chordia, A. Nordelöf, and L. A.-W. Ellingsen, "Environmental life cycle implications of upscaling lithium-ion battery production," *The International Journal of Life Cycle Assessment*, vol. 26, no. 10, pp. 2024–2039, Oct. 2021. DOI: [10.1007/s11367-021-01976-0](https://doi.org/10.1007/s11367-021-01976-0)
20. E. Kallitsis, J. J. Lindsay, M. Chordia, B. Wu, G. J. Offer, and J. S. Edge, "Think global act local: The dependency of global lithium-ion battery emissions on production location and material sources," *Journal of Cleaner Production*, vol. 449, 141725, Apr. 2024. DOI: [10.1016/j.jclepro.2024.141725](https://doi.org/10.1016/j.jclepro.2024.141725)
21. F. B. Jasper, J. Späthe, M. Baumann, J. F. Peters, J. Ruhland, and M. Weil, "Life cycle assessment (LCA) of a battery home storage system based on primary data," *Journal of Cleaner Production*, vol. 366, 132899, Sep. 2022. DOI: [10.1016/j.jclepro.2022.132899](https://doi.org/10.1016/j.jclepro.2022.132899)
22. Chartered Institution of Building Services Engineers (CIBSE), *CIBSE Technical Memorandum TM65: Embodied carbon in building services: A calculation methodology*, London, UK: CIBSE, 2021. Available: `https://www.cibse.org/`
23. C. E. L. Latunussa, F. Ardente, G. A. Blengini, and L. Mancini, "Life Cycle Assessment of an innovative recycling process for crystalline silicon photovoltaic panels," *Solar Energy Materials and Solar Cells*, vol. 156, pp. 101–111, Nov. 2016. DOI: [10.1016/j.solmat.2016.03.020](https://doi.org/10.1016/j.solmat.2016.03.020)
24. G. A. Heath, T. J. Silverman, M. Kempe, M. Deceglie, D. Ravikumar, T. Remo, H. Cui, P. Sinha, C. Libby, and S. Shaw, "Research and development priorities for silicon photovoltaic module recycling to support a circular economy," *Nature Energy*, vol. 5, no. 7, pp. 502–510, Jul. 2020. DOI: [10.1038/s41560-020-0645-2](https://doi.org/10.1038/s41560-020-0645-2)
25. United Nations Economic Commission for Europe (UNECE), *Carbon Neutrality in the UNECE Region: Integrated Life-Cycle Assessment of Electricity Sources*, Geneva, Switzerland: United Nations, 2022. Available: `https://unece.org/sed/documents/2021/10/reports/life-cycle-assessment-electricity-generation-options`
26. C. Jones and G. Hammond, *Inventory of Carbon & Energy (ICE) Database, Version 3.0*, Circular Ecology & University of Bath, Nov. 2019. Available: `https://circularecology.com/embodied-carbon-footprint-database.html`
27. J. Gallagher, D. Styles, A. McNabola, and A. P. Williams, "Making green technology greener: Achieving a balance between carbon and resource savings through ecodesign in hydropower systems," *Resources, Conservation and Recycling*, vol. 105, pp. 11–17, Dec. 2015. DOI: [10.1016/j.resconrec.2015.10.015](https://doi.org/10.1016/j.resconrec.2015.10.015)
28. A. Immendoerfer, I. Tietze, H. Hottenroth, and T. Viere, "Life-cycle impacts of pumped hydropower storage and battery storage," *International Journal of Energy and Environmental Engineering*, vol. 8, no. 3, pp. 231–245, Sep. 2017. DOI: [10.1007/s40095-017-0237-5](https://doi.org/10.1007/s40095-017-0237-5)
29. Ministry of Environment, Forest and Climate Change (MoEF&CC), Government of India, *Battery Waste Management Rules, 2022* (G.S.R. 649(E), Aug. 22, 2022), New Delhi, 2022. Available: `https://cpcb.gov.in/`
30. Ministry of Environment, Forest and Climate Change (MoEF&CC), Government of India, *E-Waste (Management) Rules, 2022* (G.S.R. 801(E), Nov. 2, 2022 — Chapter V & Schedule I Code CEEW14 for Solar PV), New Delhi, 2022. Available: `https://cpcb.gov.in/`
31. R. E. Ciez and J. F. Whitacre, "Examining different recycling processes for lithium-ion batteries," *Nature Sustainability*, vol. 2, no. 2, pp. 148–156, Feb. 2019. DOI: [10.1038/s41893-019-0222-5](https://doi.org/10.1038/s41893-019-0222-5)
32. Varun, R. Prakash, and I. K. Bhat, "Life cycle greenhouse gas emissions estimation for small hydropower schemes in India," *Energy*, vol. 44, no. 1, pp. 498–508, Aug. 2012. DOI: [10.1016/j.energy.2012.05.052](https://doi.org/10.1016/j.energy.2012.05.052)
33. B. Tremeac and F. Meunier, "Life cycle analysis of 4.5 MW and 250 W wind turbines," *Renewable and Sustainable Energy Reviews*, vol. 13, no. 8, pp. 2104–2110, Oct. 2009. DOI: [10.1016/j.rser.2009.01.001](https://doi.org/10.1016/j.rser.2009.01.001)
34. B. Fleck and M. Huot, "Comparative life-cycle assessment of a small wind turbine for residential off-grid use," *Renewable Energy*, vol. 34, no. 12, pp. 2688–2696, Dec. 2009. DOI: [10.1016/j.renene.2009.06.016](https://doi.org/10.1016/j.renene.2009.06.016)
35. N. Mithraratne, "Roof-top wind turbines for microgeneration in urban houses in New Zealand," *Energy and Buildings*, vol. 41, no. 10, pp. 1013–1018, Oct. 2009. DOI: [10.1016/j.enbuild.2009.05.003](https://doi.org/10.1016/j.enbuild.2009.05.003)
36. S. L. Dolan and G. A. Heath, "Life Cycle Greenhouse Gas Emissions of Utility-Scale Wind Power: Systematic Review and Harmonization," *Journal of Industrial Ecology*, vol. 16, no. S1, pp. S136–S154, Apr. 2012. DOI: [10.1111/j.1530-9290.2012.00464.x](https://doi.org/10.1111/j.1530-9290.2012.00464.x)
