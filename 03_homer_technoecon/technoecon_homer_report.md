# Phase 2 Engineering Report: Hybrid Nanogrid Techno-Economic Optimization, Dispatch Strategy Evaluation & 17-Parameter Sensitivity Analysis

**Study Title:** *Swimming Pool as Pumped Hydro Storage: Techno-Economic Optimization, Hierarchical Power Management, and Islanding Detection of a PV/Wind/Battery/Pumped-Hydro Nanogrid for Sustainable Hotel Electrification — Case Study: The Leela Palace, New Delhi, India*  
**Module:** `03_homer_technoecon/`  
**Reproducible Simulation Engine:** [`run_technoecon_sim.py`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/03_homer_technoecon/run_technoecon_sim.py) (Python 3 standard library; zero third-party runtime dependencies; deterministic execution)  
**Locked Upstream Dependencies:**  
- [`01_site_lit_data/verified_site_data.md`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/01_site_lit_data/verified_site_data.md) & [`01_site_lit_data/meteorological_and_tariff_data.md`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/01_site_lit_data/meteorological_and_tariff_data.md)  
- [`02_baseline_and_phs/Hourly_8760_Load_Profile.csv`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/02_baseline_and_phs/Hourly_8760_Load_Profile.csv), [`02_baseline_and_phs/Monthly_Load_Profile.csv`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/02_baseline_and_phs/Monthly_Load_Profile.csv), & [`02_baseline_and_phs/PHS_Design_Calculations.csv`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/02_baseline_and_phs/PHS_Design_Calculations.csv)

---

## 1. Executive Summary & Epistemic Transparency Statement

> **Methodological Transparency & Zero-Fabrication Declaration:** Commercial **HOMER Pro GUI software was NOT executed** inside this computational environment. Instead, all numerical results reported in this module are **`[CALCULATED / PYTHON-SIMULATED RESULT — HOMER Pro Methodology Equivalent]`**, generated transparently by the open-source 8,760-hour hourly dispatch and lifecycle optimization engine [`run_technoecon_sim.py`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/03_homer_technoecon/run_technoecon_sim.py). The script implements HOMER Pro's exact governing physical and financial equations (Duffie–Beckman NOCT PV thermal model, hub-height air-density wind model, battery kinetic/throughput replacement model, Fisher real discount rate, CRF, exact linear salvage value, NPC, LCOE, Renewable Fraction, and Load Following / Cycle Charging / Proposed Hierarchical Priority Dispatch) on the **exact locked Module 2 8,760-hour surrogate hotel load and weather dataset** (`6,184,561.34 kWh/yr`, peak `1,119.83 kW`, `1,794.35 kWh/m²/yr` GHI, NDMC/DERC Scenario B HT tariff, CEA v20.0 `0.727 tCO₂/MWh`, `1 USD = ₹84.50 INR`). Section 8 provides complete HOMER-Pro-ready input tables and step-by-step GUI replication procedures, including exact Pool-PHS approximation limits.

Every input parameter and output metric is explicitly classified under the five-tier provenance taxonomy: `[VERIFIED SITE DATA]`, `[SECONDARY DATA]`, `[ENGINEERING ASSUMPTION]`, `[CALCULATED/SIMULATED RESULT]`, or `[PROPOSED DESIGN]`.

### Headline Comparative Findings (`[CALCULATED / PYTHON-SIMULATED RESULT — HOMER Pro Methodology Equivalent]`)

1. **Rooftop Solar PV is Highly Economic, Physically Space-Capped:** Maximizing the physically realistic rooftop envelope (`~1,600 m²` net roof → **`240.0 kWp`** N-type TOPCon PV) generates **`348,202.29 kWh/yr`** (`1,450.84 kWh/kWp/yr`) at **100.0% on-site self-consumption** (`0 kWh` export/excess). Standalone `PV-Only (Unconstrained Optimum)` slashes 25-year NPC by **`₹45.83M` (`$542.4k`)**, drops LCOE from `₹12.1523/kWh` to **`₹11.6522/kWh`**, pays back in **`2.65 yr`** simple (`2.88 yr` discounted, **`37.74%` real IRR**), and avoids **`253.14 tCO₂/yr`** (`5.63%`). However, `PV-Only` provides **zero islanding resilience** and **zero evening peak-demand shaving** (annual hotel peak occurs at `19:00 IST` after sunset).
2. **DS1 (`240 kWp PV + 400 kWh / 200 kW LiFePO₄ BESS + Grid`, Recommended Practical Architecture):** Subject to the hotel's mandatory Tier-1 Critical Essential Bus islanding resilience constraint (`185 kW × 1.5 h` autonomy, `PCS ≥ 200 kW`), **`DS1` under Proposed Hierarchical Priority Dispatch (`HPD`)** is the least-cost resilient nanogrid: **`NPC = ₹1,077.26M` (`$12.749M`)** — saving **`₹36.36M` (`$430.3k`)** below Grid-Only Baseline (`₹1,113.62M`), reducing LCOE to **`₹11.7556/kWh`** (`-3.26%`), cutting peak grid demand by **`129.6 kW`** (`1,119.83 → 990.24 kW`, revising NDMC Contract Demand from `1,200 kVA` to **`1,075 kVA`**), paying back in **`5.16 yr`** simple (`6.00 yr` discounted, **`18.43%` real IRR**), and delivering **`1.51 h`** of seamless Tier-1 Critical Bus islanded autonomy (`6.98 h` on the `40 kW` IT/emergency bus).
3. **Proposed Hierarchical Priority Dispatch (`HPD`) Decisively Outperforms Standard HOMER Dispatch Strategies:** On identical `DS3` hardware, HOMER Pro's default **Load Following (`LF`)** leaves the `400 kWh` BESS completely idle (`0.0 MWh` discharged; `1,118.7 kW` unshaved peak; `NPC = ₹1,097.22M`), while naive daily **Cycle Charging (`CC`)** *destroys value* (`NPC = ₹1,099.39M`, `+₹2.17M` worse than `LF`, accelerating battery wear to `13.72 yr` life due to flat winter tariffs). **Proposed `HPD`** slashes `DS3` NPC by **`₹8.50M` vs. `LF`** and **`₹10.67M` vs. `CC`**, cuts peak demand to **`989.7 kW`**, and preserves the full **`15.00 yr`** calendar life!
4. **Honest Negative Economic Verdict on Urban Rooftop Wind (`DS2`):** Adding the conditional **`15.0 kW` (`3 × 5 kW Aeolos-V` VAWT)** perimeter array yields only **`8,691.01 kWh/yr`** (**`6.61%` capacity factor**; only `4 hours/yr` reach `11 m/s` rated speed at `42 m` hub height; standalone wind LCOE `~₹65/kWh`, `>5.3×` the NDMC grid tariff). `DS2` increases 25-year NPC by **`+₹7.30M` (`+$86.4k`)** over `DS1` (`+₹2.433M` penalty per `5 kW` unit). Even at **`2.0×` wind speed (`7.37 m/s`, `CF = 31.3%`)**, wind fails to beat `DS1`.
5. **Honest Negative Techno-Economic Verdict on Rooftop Swimming Pool PHS (`DS3` & `DS3-Ext`):** Integrating Module 2's locked rooftop Pool-PHS (`90.0 m³`, `40.0 m` head, **`6.2157 kWh/cycle`**, **`4.973 kW` PAT / `11.328 kW` pump**, **`43.90%` RTE**, incremental CAPEX **`₹3.00M` / `$35.5k`** = **`₹482,649/kWh` = `$5,712/kWh`**, **`16.6×`** more expensive per kWh than commercial LiFePO₄ BESS) adds only **`951.0 kWh/yr`** (`0.015%` of hotel demand) across 153 amenity-safe May–Sep summer nights (`22:00–23:15` discharge, `04:00–05:15` Off-Peak refill), **loses `₹6,756/yr` on DERC ToD arbitrage** (effective cost `₹9.086 / 0.4390 = ₹20.70/kWh > ₹13.63/kWh` peak tariff; exact break-even requires `RTE > 66.67%`; includes 152 May–Sep Off-Peak refills plus the final Sep 30 cycle refilling on Oct 1 `04:00` Normal rate), increases Scope 2 CO₂ by **`+0.88 tCO₂/yr`** due to grid-charged round-trip losses, and raises 25-year NPC by **`+₹4.16M` (`+$49.2k`)** over `DS2`. Even scaling `5.56×` to **`DS3-Ext` (`500 m³`, `45 m`, `40.96 kWh`, `48.06%` RTE, `₹18.0M` CAPEX)** deepens the NPC penalty to **`+₹24.56M`** over `DS2`.

---

## 2. Exact Mathematical Formulation (HOMER Pro Equivalent)

All equations below are implemented verbatim in [`run_technoecon_sim.py`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/03_homer_technoecon/run_technoecon_sim.py) and evaluated sequentially over all `8,760` hourly intervals ($\Delta t = 1\text{ h}$) of the locked Module 2 dataset.

### 2.1 Solar PV Plane-of-Array (POA) Transposition & Duffie–Beckman NOCT Model
Hourly horizontal irradiance $G_H(t)$ (`GHI_W_m2`) is transposed to a south-facing low-ballast flat-roof tilt $\beta = 15.0^\circ$ (optimal for 11th-floor luxury hotel wind-uplift and row-spacing constraints at $\phi = 28.5801^\circ\text{ N}$, $\lambda = 77.1894^\circ\text{ E}$, IST meridian $82.5^\circ\text{ E}$) via the Erbs diffuse correlation with an Indo-Gangetic urban aerosol diffuse floor $k_d \ge 0.25$ (calibrated to Module 1 Section 1.3) and Liu–Jordan isotropic sky/albedo ($\rho_g = 0.20$) transposition:
$$G_T(t) = G_H(t)(1-k_d)R_b + G_H(t)k_d\frac{1+\cos\beta}{2} + G_H(t)\rho_g\frac{1-\cos\beta}{2} \tag{1}$$
Integrating Eq. (1) over 8,760 hours yields annual POA insolation **`1,897.14 kWh/m²/yr`** (`POA/GHI = 1.0573`). HOMER Pro's exact NOCT cell-temperature balance is evaluated hourly:
$$T_c(t) = \frac{T_a(t) + (T_{c,\text{NOCT}} - T_{a,\text{NOCT}})\!\left(\frac{G_T(t)}{G_{T,\text{NOCT}}}\right)\!\left(1 - \frac{\eta_{mp,\text{STC}}(1 - \alpha_P T_{c,\text{STC}})}{\tau\alpha}\right)}{1 + (T_{c,\text{NOCT}} - T_{a,\text{NOCT}})\!\left(\frac{G_T(t)}{G_{T,\text{NOCT}}}\right)\!\left(\frac{\alpha_P \eta_{mp,\text{STC}}}{\tau\alpha}\right)} \tag{2}$$
with $T_{c,\text{NOCT}} = 45.0^\circ\text{C}$, $T_{a,\text{NOCT}} = 20.0^\circ\text{C}$, $G_{T,\text{NOCT}} = 0.8\text{ kW/m}^2$, $\eta_{mp,\text{STC}} = 0.2245$, $\alpha_P = -0.0029\text{ }^\circ\text{C}^{-1}$, $T_{c,\text{STC}} = 25.0^\circ\text{C}$, and $\tau\alpha = 0.90$ (simulated Delhi mean daytime cell temperature = **`38.57 °C`**, peaking `>65 °C` in May–June). AC inverter output with clipping at DC/AC ratio `1.15` is:
$$P_{\text{PV,AC}}(t) = \min\!\left(\frac{Y_{\text{PV}}}{1.15},\;\eta_{\text{PV,inv}}\,Y_{\text{PV}}\,f_{\text{PV}}\!\left(\frac{G_T(t)}{1.0\text{ kW/m}^2}\right)\!\left[1 + \alpha_P(T_c(t) - 25.0)\right]\right) \tag{3}$$
where composite derating $f_{\text{PV}} = 0.820 = 0.955_{\text{soil}} \times 0.950_{\text{shade}} \times 0.980_{\text{mism}} \times 0.985_{\text{wire}} \times 0.946_{\text{deg}} \times 0.990_{\text{avail}}$ and $\eta_{\text{PV,inv}} = 0.983$. This yields **`1,450.84 kWh/kWp/yr`** (`16.56%` AC capacity factor), squarely matching New Delhi commercial rooftop N-type TOPCon empirical benchmarks (`1,450–1,580 kWh/kWp/yr`).

### 2.2 Urban Rooftop Wind Turbine Hub-Height, Air-Density & Turbulence Model
Roof-level wind (`Wind_Roof_m_s` at `38.0 m`, mean `3.583 m/s`) is extrapolated to hub height $z_{\text{hub}} = 42.0\text{ m}$ (`38 m` roof + `4 m` low-profile damped parapet mast) using Module 1 & 2's locked urban Hellmann exponent $\alpha = 0.28$ (mean $v_{\text{hub}} = \mathbf{3.685\text{ m/s}}$):
$$v_{\text{hub}}(t) = v_{38}(t)\left(\frac{42.0}{38.0}\right)^{0.28}, \qquad \rho_{\text{air}}(t) = \frac{P_{\text{atm}}(216\text{ m})}{R_{\text{air}}\left(T_a(t) + 273.15\right)} \tag{4}$$
where $P_{\text{atm}}(216\text{ m}) = 98,755\text{ Pa}$ and $R_{\text{air}} = 287.05\text{ J/(kg}\cdot\text{K)}$ (summer Delhi air density drops to `~1.10 kg/m³` vs. sea-level $\rho_0 = 1.225\text{ kg/m}^3$, imposing a ~10% hot-weather aerodynamic penalty). Electrical AC output for $N_{\text{WT}}$ units of the `Aeolos-V 5 kW` VAWT is:
$$P_{\text{WT,AC}}(t) = N_{\text{WT}}\cdot \left(\frac{\rho_{\text{air}}(t)}{1.225}\right)\cdot \eta_{\text{urb,turb}}\cdot \eta_{\text{WT,elec}}\cdot P_{\text{curve}}\!\left(v_{\text{hub}}(t)\right) \tag{5}$$
with $\eta_{\text{urb,turb}} = 0.75$ (`-25%` urban parapet/turbulence derating grounded in Warwick Wind Trials and urban aerodynamic literature) and $\eta_{\text{WT,elec}} = 0.94$.

### 2.3 LiFePO₄ Battery Energy Storage & Throughput-Calendar Lifetime Model
With nominal capacity $E_{\text{bat,nom}}$ [kWh], usable SOC bounds $[\text{SOC}_{\min}, \text{SOC}_{\max}] = [15\%, 90\%]$ ($\text{DoD} = 75\%$), DC charge/discharge efficiencies $\eta_{\text{ch}} = \eta_{\text{dis}} = \sqrt{0.92} = 0.95917$, and bidirectional PCS efficiency $\eta_{\text{PCS}} = 0.970$ (AC-to-AC RTE = **`86.56%`**):
$$E_{\text{bat}}(t+1) = E_{\text{bat}}(t) + P_{\text{bat,ch,AC}}(t)\,\eta_{\text{PCS}}\,\eta_{\text{ch}}\,\Delta t - \frac{P_{\text{bat,dis,AC}}(t)}{\eta_{\text{PCS}}\,\eta_{\text{dis}}}\,\Delta t \tag{6}$$
subject to $0.15\,E_{\text{bat,nom}} \le E_{\text{bat}}(t) \le 0.90\,E_{\text{bat,nom}}$ (emergency grid-outage floor `10%` during Mode 11 islanding) and $P_{\text{bat,ch/dis,AC}}(t) \le P_{\text{PCS}}$. Exact HOMER Pro effective battery life governs replacements:
$$L_{\text{bat}} = \min\!\left(L_{\text{cal}},\; \frac{Q_{\text{lifetime}}}{Q_{\text{thrpt,ann}}}\right), \qquad Q_{\text{lifetime}} = E_{\text{bat,nom}}\cdot \text{DoD}\cdot N_{\text{cycles}} \tag{7}$$
where $L_{\text{cal}} = 15.0\text{ yr}$, $N_{\text{cycles}} = 5,000$ at `75%` DoD ($Q_{\text{lifetime}} = 3,750\text{ kWh/kWh}_{\text{nom}}$), and $Q_{\text{thrpt,ann}} = \frac{1}{2}\sum_{t=1}^{8760} \left(E_{\text{DC,in}}(t) + E_{\text{DC,out}}(t)\right)$.

### 2.4 Pool-PHS Hydraulic Energy Balance & Amenity Interlock
Synchronized verbatim to Module 2 (`PHS_Design_Calculations.csv`, Case 1 Locked Base):
$$E_{\text{grav,max}} = \frac{\rho_w g V_{\text{usable}} H_{\text{gross}}}{3.6\times 10^6} = 9.8100\text{ kWh}, \qquad \eta_{\text{PHS,ch}} = \frac{H_{\text{gross}}}{H_{\text{pump}}}\eta_p\eta_m\eta_{\text{VFD,p}} = 69.28\%, \qquad \eta_{\text{PHS,dis}} = \frac{H_{\text{turb}}}{H_{\text{gross}}}\eta_{\text{PAT}}\eta_g\eta_{\text{VFD,t}} = 63.36\% \tag{8}$$
yielding $\eta_{\text{RTE}} = \mathbf{43.90\%}$, $E_{\text{out,el}} = \mathbf{6.2157\text{ kWh/cycle}}$, $E_{\text{in,el}} = \mathbf{14.1603\text{ kWh/cycle}}$, $P_{\text{turb}} = \mathbf{4.973\text{ kW}}$, and $P_{\text{pump}} = \mathbf{11.328\text{ kW}}$. Hourly hydraulic state $E_{\text{PHS}}(t) \in [0, E_{\text{grav,max}}]$ obeys:
$$E_{\text{PHS}}(t+1) = E_{\text{PHS}}(t) + P_{\text{PHS,ch,AC}}(t)\,\eta_{\text{PHS,ch}}\,\Delta t - \frac{P_{\text{PHS,dis,AC}}(t)}{\eta_{\text{PHS,dis}}}\,\Delta t \tag{9}$$
strictly constrained by the **daytime luxury hospitality amenity interlock**: the pool remains 100% full at `1.20 m` (infinity-weir crest intact) from `06:00` to `21:59 IST`, permitting overnight cycling strictly between `22:00` and `05:59 IST` (plus emergency islanded discharge or excess-RE absorption).

### 2.5 Strict Hourly & Annual AC-Bus Power Balance Conservation
At every hour $t \in [1, 8760]$, [`run_technoecon_sim.py`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/03_homer_technoecon/run_technoecon_sim.py) asserts exact conservation (`< 10⁻⁵ kW` hourly, `< 10⁻³ kWh` annual):
$$P_{\text{PV,AC}}(t) + P_{\text{WT,AC}}(t) + P_{\text{grid,imp}}(t) + P_{\text{bat,dis,AC}}(t) + P_{\text{PHS,dis,AC}}(t) = P_{\text{load,served}}(t) + P_{\text{bat,ch,AC}}(t) + P_{\text{PHS,ch,AC}}(t) + P_{\text{grid,exp}}(t) + P_{\text{excess}}(t) \tag{10}$$

### 2.6 Exact HOMER Pro Financial & Environmental Metrics
With nominal commercial discount rate $i' = 9.21\%$ (CERC normative WACC `[SECONDARY DATA]`), RBI CPI inflation $f = 4.50\%$ `[SECONDARY DATA]`, and project lifetime $N = 25\text{ yr}$:
$$i = \frac{i' - f}{1 + f} = \mathbf{4.5072\%}, \qquad \text{CRF}(i, 25) = \frac{i(1+i)^{25}}{(1+i)^{25}-1} = \mathbf{0.067489\text{ yr}^{-1}} \quad (\text{PWF} = 14.8173\text{ yr}) \tag{11}$$
For every component with lifetime $L < N$, replacements occur at $kL < N$ ($n_{\text{rep}} = \lceil N/L \rceil - 1$) and exact HOMER Pro linear salvage at year $N$ is $S = C_{\text{rep}}\cdot \frac{(n_{\text{rep}}+1)L - N}{L}$. Total Net Present Cost, LCOE, HOMER Renewable Fraction, and Scope 2 CO₂ are:
$$\text{NPC} = C_{\text{cap}} + \sum \text{PV}_{\text{rep}} + \frac{C_{\text{O\&M,ann}} + C_{\text{grid,net,ann}}}{\text{CRF}(i, N)} - \sum \text{PV}_{\text{salv}}, \qquad \text{LCOE} = \frac{\text{NPC}\cdot \text{CRF}(i, N)}{E_{\text{load,served}} + E_{\text{grid,exp}}} \tag{12}$$
$$\text{RF}_{\text{HOMER}} = \left(1 - \frac{E_{\text{grid,imp}}}{E_{\text{load,served}} + E_{\text{grid,exp}}}\right)\times 100\%, \qquad \text{CO}_2 = \frac{E_{\text{grid,imp}}\cdot 0.727}{1000}\text{ [tCO}_2\text{/yr]} \tag{13}$$
Grid-Only Baseline billing matches Module 2 to the exact paise (**`₹75,156,928.07/yr`** = **`$889,431.10/yr`**; Fixed `₹4.680M` on `1,200 kVA` @ `₹325/kVA/mo` + Energy `₹70.477M` @ `₹11.358 / ₹13.630 / ₹9.086/kWh`). For peak-shaving hybrids, NDMC Sanctioned Contract Demand revises downwards in discrete `25 kVA` steps retaining DERC's mandatory 5% non-violation headroom: $\text{CD}_{\text{kVA}} = \min(1200,\, 25\lceil 1.05\,P_{\text{grid,peak}}/(0.98\times 25)\rceil)$.

---

## 3. Component Technical & Economic Specifications (`2025–2026` Indian C&I Market)

All specifications below are recorded in [`HOMER_Input_Assumptions.csv`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/03_homer_technoecon/HOMER_Input_Assumptions.csv) and [`PV_Battery_Wind_PHS_Parameters.csv`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/03_homer_technoecon/PV_Battery_Wind_PHS_Parameters.csv) at the locked exchange rate **`1 USD = ₹84.50 INR`**.

| Component | Reference Commercial Technology | Key Technical Specifications | CAPEX (INR / USD) | Replacement & Life | Annual O&M | Data Class |
| :--- | :--- | :--- | :---: | :---: | :---: | :--- |
| **Solar PV** | Jinko Tiger Neo `580 Wp` N-Type TOPCon (or Waaree `BiN-08-580`) | `22.45%` eff, `2.583 m²`, `-0.29%/°C`, `45°C` NOCT, `15° S` tilt, `f_PV=0.820`, `DC/AC=1.15`, `98.3%` inv eff → **`1,450.84 kWh/kWp/yr`** | **₹42,000/kWp** (`$497.04/kWp`) turnkey elevated roof | Inv: ₹5,500/kWp @ Yr 15; Modules: `25 yr` | **₹650/kWp/yr** (incl. bi-weekly Delhi wash) | `[SECONDARY DATA]` |
| **Urban Wind** | `Aeolos-V 5 kW` Vertical-Axis Wind Turbine (VAWT) | `D=4.5 m`, `H=5.2 m`, cut-in `2.5 m/s`, rated `11.0 m/s`, cut-out `25 m/s`, hub `42 m`, `η_urb=0.75`, `η_elec=0.94` → **`2,897 kWh/unit/yr` (`6.61%` CF)** | **₹371,800/kW** (`$4,400/kW`; `$22k/unit` w/ damped mast) | `80%` CAPEX @ Yr 20; Life `20 yr` | **3.0% CAPEX/yr** (`₹11,154/kW/yr`) | `[SECONDARY DATA]` |
| **LiFePO₄ BESS (DC)** | Modular Liquid-Cooled LFP Rack (`200 kWh` blocks; Sungrow/Huawei class) | `92.0%` DC RTE (`86.56%` AC RTE w/ PCS), `15–90%` SOC (`75%` DoD), `5,000` cycles @ `75%` DoD (`3,750 kWh/kWh_nom`) | **₹22,815/kWh** (`$270.00/kWh`) *(2-hr all-in: `₹29,153/kWh` = `$345/kWh`)* | `75%` DC CAPEX @ `min(15 yr, thrpt)` | **1.5% CAPEX/yr** (`₹342/kWh/yr`) | `[SECONDARY DATA]` |
| **BESS PCS** | Bidirectional Grid-Forming C&I PCS (`100 kW` modules) | `97.0%` weighted eff, `0.5C` (2-hr), PQ grid-tied & V/f islanding | **₹12,675/kW** (`$150.00/kW`) | `100%` @ Yr 15; Life `15 yr` | **1.5% CAPEX/yr** (`₹190/kW/yr`) | `[SECONDARY DATA]` |
| **Pool-PHS (Base Case 1)** | Verified `25×9×1.2 m` Pool (`Δh=0.40 m`, `90 m³`), `120 m³` B3 Sump, `150 mm` SS316L, SS316 PAT + 4Q AFE VFD | `H_gross=40 m`, `h_loss=0.796 m`, `Q=20 L/s`, **`6.216 kWh` net**, **`4.973 kW` gen / `11.328 kW` pump**, **`43.90%` RTE** | **₹3,000,000** (`$35,503`) *(Specific: **`$5,712/kWh`** = 16.6× BESS!)* | Elec VFD/PLC: `₹420k` @ Yr 15; Civil `25 yr` | **2.0% CAPEX/yr** (`₹60,000/yr`) | `[VERIFIED]` / `[ENG ASSUMP]` |
| **Pool-PHS (Ext Case 3)** | Augmented Multi-Tank (`500 m³` usable, `600 m³` B3 cistern, `250 mm` SS316L, `45 kW` PAT/AFE) | `H_gross=45 m`, `Q=60 L/s`, **`40.962 kWh` net**, **`17.696 kW` gen / `36.817 kW` pump**, **`48.06%` RTE** | **₹18,000,000** (`$213,018`) *(Specific: `$5,200/kWh`)* | Elec: `₹1.50M` @ Yr 15; Civil `25 yr` | **2.0% CAPEX/yr** (`₹360,000/yr`) | `[PROPOSED DESIGN]` |

### Candidate Search Space & Resilience Sizing Justification
- **Solar PV Search Space `[0, 60, 120, 180, 240] kWp`:** Bounded by Module 1's realistic net usable rooftop envelope (`1,600 m²` @ `GCR = 0.68`, `414 × 580 Wp = 240.1 kWp` in `1,573 m²`; extended to `1,200 kWp` in Sensitivity `S15`).
- **LiFePO₄ BESS Search Space `[0, 100, 200, 300, 400, 500, 600, 800] kWh` (`0.5C`, `2-hr`):** Under zero-outage pure NPC minimization, `0 kWh` (`PV-Only`) wins by `₹9.47M` over `400 kWh` because NDMC tariffs alone do not fully repay current Indian C&I BESS CAPEX (`₹29,153/kWh`). However, a 5-star diplomatic palace hotel requires instantaneous grid-forming islanding capability (Phase 3 EMS Mode 11) for its **Tier-1 Mission-Critical Essential Bus (`185.0 kW`**: IT/BMS `16.5 kW`, emergency lighting `50 kW`, rescue lifts `30 kW`, fire/water booster pumps `30 kW`, walk-in cold rooms `35 kW`, smoke/fresh-air fans `23.5 kW`). Enforcing `P_PCS ≥ 200 kW` and `≥ 1.5 h` islanded autonomy (`277.5 kWh` AC at `15–90%` SOC, `η_dis·η_PCS = 0.9304`) yields an exact minimum nominal capacity of **`397.7 kWh` → `400 kWh / 200 kW`** (`2 × 200 kWh / 100 kW` commercial racks), which simultaneously shaves annual peak demand below `1,000 kW` (`1,119.8 → 990.2 kW`).
- **Conditional Urban Wind Search Space `[0, 5, 10, 15, 20, 25, 30] kW`:** Unconstrained optimization selects `0 kW`. To enable rigorous comparative evaluation in `DS2` and `DS3` within Module 1's `10–30 kW` architectural envelope, **`15.0 kW` (`3 × 5 kW Aeolos-V` VAWTs** — one per wing of The Leela Palace's verified butterfly roof plan) is locked as the conditional comparative array, with the full `0–30 kW` monotonic NPC sweep reported in Section 6.1.

---

## 4. Master Comparative Results: Grid-Only vs. PV-Only vs. DS1 vs. DS2 vs. DS3 (`DS1_DS2_DS3_Comparison.csv`)

All values below are exact outputs of [`run_technoecon_sim.py`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/03_homer_technoecon/run_technoecon_sim.py) (`[CALCULATED / PYTHON-SIMULATED RESULT — HOMER Pro Methodology Equivalent]`) with verified `< 10⁻³ kWh` annual energy balance closure across all configurations.

| Metric | Units | Grid-Only Baseline | PV-Only (Unconstr. Ref) | **DS1 (HPD — Recommended)** | DS2 (HPD — Cond. Wind) | **DS3 (HPD — Locked Pool-PHS)** | DS3-Ext (HPD — 500 m³ Alt) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **Solar PV Capacity** | kWp | 0.0 | 240.0 | **240.0** | 240.0 | **240.0** | 240.0 |
| **Urban Wind Capacity (VAWT)** | kW | 0.0 | 0.0 | **0.0** | 15.0 | **15.0** | 15.0 |
| **LiFePO₄ BESS Nominal / PCS** | kWh / kW | 0 / 0 | 0 / 0 | **400 / 200** | 400 / 200 | **400 / 200** | 400 / 200 |
| **Pool-PHS Usable / Pump / Turb** | kWh / kW / kW | 0 / 0 / 0 | 0 / 0 / 0 | **0 / 0 / 0** | 0 / 0 / 0 | **6.22 / 11.33 / 4.97** | 40.96 / 36.82 / 17.70 |
| **Total Power Electronics / Converter*** | kW | 0.0 | 208.7 | **408.7** | 423.7 | **438.7** | 463.7 |
| **Annual Solar PV Generation** | kWh/yr | 0.0 | 348,202.29 | **348,202.29** | 348,202.29 | **348,202.29** | 348,202.29 |
| **Annual Urban Wind Generation** | kWh/yr | 0.0 | 0.0 | **0.0** | 8,691.01 | **8,691.01** | 8,691.01 |
| **Total Annual RE Generation** | kWh/yr | 0.0 | 348,202.29 | **348,202.29** | 356,893.30 | **356,893.30** | 356,893.30 |
| **Annual Grid Import** | kWh/yr | 6,184,561.34 | 5,836,359.05 | **5,843,295.57** | 5,834,601.18 | **5,835,816.70** | 5,840,452.27 |
| **Grid Export / Excess Curtailed RE** | kWh/yr | 0.0 / 0.0 | 0.0 / 0.0 | **0.0 / 0.0** | 0.0 / 0.0 | **0.0 / 0.0** | 0.0 / 0.0 |
| **Battery Discharge / AC Loss / Life** | kWh / kWh / yr | 0 / 0 / — | 0 / 0 / — | **44,685 / 6,937 / 15.0** | 44,663 / 6,933 / 15.0 | **44,663 / 6,933 / 15.0** | 44,663 / 6,933 / 15.0 |
| **Pool-PHS Discharge / AC Loss** | kWh / kWh | 0 / 0 | 0 / 0 | **0 / 0** | 0 / 0 | **951.0 / 1,215.5** | 5,414.9 / 5,851.1 |
| **HOMER Net Renewable Fraction** | % | 0.000% | 5.630% | **5.518%** | 5.659% | **5.639%** | 5.564% |
| **Gross RE Share (`E_RE / E_load`)** | % | 0.000% | 5.630% | **5.630%** | 5.771% | **5.771%** | 5.771% |
| **Annual Peak Grid Demand / CD** | kW / kVA | 1,119.83 / 1,200 | 1,119.83 / 1,200 | **990.24 / 1,075** | 989.68 / 1,075 | **989.68 / 1,075** | 989.68 / 1,075 |
| **Annual Utility Bill (INR / USD)** | ₹M / $k | ₹75.157M / $889.4k | ₹71.192M / $842.5k | **₹70.612M / $835.6k** | ₹70.512M / $834.5k | **₹70.518M / $834.5k** | ₹70.553M / $834.9k |
| **Initial Capital Cost (CAPEX)** | ₹M / $k | ₹0.00M / $0.0k | ₹10.08M / $119.3k | **₹21.74M / $257.3k** | ₹27.32M / $323.3k | **₹30.32M / $358.8k** | ₹45.32M / $536.3k |
| **Replacement PV / Annual O&M / Salv PV** | ₹M / ₹k/yr / ₹M | 0 / 0 / 0 | 0.68 / 156 / 0.15 | **5.52 / 331 / 1.18** | 7.37 / 498 / 2.30 | **7.59 / 558 / 2.34** | 8.14 / 858 / 2.46 |
| **Total 25-Year NPC (INR)** | ₹ Millions | **₹1,113.620M** | **₹1,067.791M** | **₹1,077.263M** | ₹1,084.564M | **₹1,088.723M** | ₹1,109.120M |
| **Total 25-Year NPC (USD)** | $ Millions | $13.179M | $12.637M | **$12.749M** | $12.835M | **$12.884M** | $13.126M |
| **25-Yr NPC Savings vs. Grid-Only** | ₹M ($k) | — | +₹45.829M ($542k) | **+₹36.357M ($430k)** | +₹29.056M ($344k) | **+₹24.897M ($295k)** | +₹4.500M ($53k) |
| **Levelized Cost of Energy (LCOE)** | ₹/kWh ($/kWh) | ₹12.1523 ($0.1438) | ₹11.6522 ($0.1379) | **₹11.7556 ($0.1391)** | ₹11.8353 ($0.1401) | **₹11.8807 ($0.1406)** | ₹12.1032 ($0.1432) |
| **Simple / Discounted Payback** | years | N/A | 2.65 / 2.88 | **5.16 / 6.00** | 6.59 / 7.99 | **7.43 / 9.25** | 12.10 / 23.39 |
| **Real Internal Rate of Return (IRR)** | % | N/A | 37.74% | **18.43%** | 13.77% | **11.80%** | 5.47% |
| **Annual Scope 2 CO₂ (`0.727 t/MWh`)** | tCO₂/yr | 4,496.18 | 4,243.03 | **4,248.08** | 4,241.76 | **4,242.64** | 4,246.01 |
| **CO₂ Reduction vs. Grid-Only** | tCO₂/yr (%) | 0.0 (0.00%) | 253.14 (5.63%) | **248.10 (5.52%)** | 254.42 (5.66%) | **253.54 (5.64%)** | 250.17 (5.56%) |
| **Unmet Load / Cap Shortage (Normal)** | kWh / % | 0.0 / 0.00% | 0.0 / 0.00% | **0.0 / 0.00%** | 0.0 / 0.00% | **0.0 / 0.00%** | 0.0 / 0.00% |
| **Tier-1 `185 kW` Islanded Autonomy** | hours | 0.00 h | 0.00 h | **1.51 h** | 1.51 h | **1.54 h** | 1.73 h |

*\*Total Power Electronics / Converter kW sums all AC-interface converter stages: PV string inverters (`208.7 kW_AC` @ `1.15` DC/AC) + Wind grid-tie inverters (`15.0 kW` in DS2/DS3) + BESS bidirectional PCS (`200.0 kW`) + Pool-PHS 4Q AFE VFD (`15.0 kW` in DS3, `40.0 kW` in DS3-Ext).*

*Note on Policy Upside (Excluded from Base Case per Module 1 Section 3.4):* Including Delhi Solar Energy Policy 2024's C&I Generation-Based Incentive (`₹1.00/kWh × 5 yr` on `348,202 kWh/yr`) would add `₹1.53M` PV revenue, further improving `DS1` NPC savings to `₹37.89M` (`SPP = 4.78 yr`).

![25-Year NPC Breakdown and LCOE Comparison](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/03_homer_technoecon/figures/fig1_npc_lcoe_comparison.png)

![DS3 Monthly Energy Balance](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/03_homer_technoecon/figures/fig2_monthly_energy_balance.png)

### Key Physical & Economic Insights from Energy Balance
- **100% On-Site Self-Consumption:** Because the hotel's minimum overnight load (`372.28 kW`) and daytime chiller/laundry load (`600–950 kW`) always vastly exceed `240 kWp` PV peak AC output (`179.48 kW`), **zero kWh is exported or curtailed** in all Base Case configurations (`Grid Export = 0 kWh`, `Excess Energy = 0 kWh`).
- **Grid-Charged Storage Carbon Trade-Off (`RF_HOMER` vs. `Gross RE Share`):** Notice that `DS1` imports `6,936.5 kWh/yr` more grid electricity than `PV-Only` (due to `86.56%` AC-to-AC BESS round-trip losses during peak-shaving & May–Sep ToD arbitrage), trimming net HOMER Renewable Fraction from `5.630%` to `5.518%` and raising Scope 2 CO₂ slightly by `+5.05 tCO₂/yr` relative to `PV-Only` (still **`-248.10 tCO₂/yr`** below Grid-Only!). Similarly, `DS3`'s grid-pumped Pool-PHS adds `1,215.5 kWh/yr` of round-trip loss (`+0.88 tCO₂/yr` relative to `DS2`).

---

## 5. Dispatch Strategy Evaluation: Load Following vs. Cycle Charging vs. Proposed HPD

A central contribution of this techno-economic study—bridging Phase 2 optimization directly to Phase 3 Hierarchical EMS (`04_simulink_control_ems/`)—is proving why standard HOMER Pro dispatch rules fail in load-dominated commercial hotels:

| Hardware & Dispatch Strategy | Annual Grid Bill (INR) | Peak Grid Demand (kW) | Revised NDMC CD (kVA) | BESS Discharged (kWh/yr) | BESS AC Losses (kWh/yr) | Effective BESS Life (yr) | PHS Discharged (kWh/yr) | 25-Yr NPC (INR M) | LCOE (₹/kWh) | NPC Penalty vs. HPD |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **DS1 — Load Following (`LF`)** | ₹71,191,591 | 1,119.83 | 1,200 | 0.0 | 0.0 | 15.00 | 0.0 | ₹1,085.847M | ₹11.8493 | **+₹8.584M** |
| **DS1 — Cycle Charging (`CC`)** | ₹71,270,541 | 1,119.83 | 1,200 | 101,877.9 | 15,492.1 | **13.72** | 0.0 | ₹1,087.577M | ₹11.8681 | **+₹10.314M** |
| **DS1 — Proposed `HPD`** | **₹70,612,263** | **990.24** | **1,075** | **44,685.2** | **6,936.5** | **15.00** | 0.0 | **₹1,077.263M** | **₹11.7556** | **Reference (Best)** |
| **DS3 — Load Following (`LF`)** | ₹71,091,934 | 1,118.72 | 1,200 | 0.0 | 0.0 | 15.00 | 0.0 | ₹1,097.222M | ₹11.9734 | **+₹8.499M** |
| **DS3 — Cycle Charging (`CC`)** | ₹71,200,514 | 1,118.72 | 1,200 | 101,877.9 | 15,492.1 | **13.72** | 2,268.7 | ₹1,099.390M | ₹11.9971 | **+₹10.667M** |
| **DS3 — Proposed `HPD`** | **₹70,518,365** | **989.68** | **1,075** | **44,663.4** | **6,933.1** | **15.00** | **951.0** | **₹1,088.723M** | **₹11.8807** | **Reference (Best)** |

![Dispatch Strategy Comparison and June Peak-Day 48-Hour Operation](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/03_homer_technoecon/figures/fig3_dispatch_strategy_comparison.png)

**Physical Mechanism Behind HPD's `₹8.50M–₹10.67M` Advantage:**
1. **Why `LF` Fails:** HOMER Pro's Load Following charges storage exclusively from excess RE. Because `240 kWp` PV + `15 kW` Wind never exceeds hotel demand (`0 kWh` surplus), both the `₹11.66M` BESS and `₹3.00M` Pool-PHS sit idle 8,760 hours/year—delivering zero bill savings and leaving the `19:00 IST` peak completely unshaved (`1,118.7 kW` → `1,200 kVA` CD).
2. **Why `CC` Backfires:** Naive daily cycle charging cycles the battery during all 12 months—including **October–April when DERC levies a flat `₹11.358/kWh` 24-hour tariff**! Cycling during flat-tariff months burns `13.44%` AC round-trip energy loss at zero tariff spread (`+₹109k/yr` higher utility bill than `LF`!) AND pushes annual DC throughput above `105 MWh/yr`, shortening battery replacement life from `15.00 yr` down to **`13.72 yr`** (`+₹206k` PV replacement penalty + `-₹354k` salvage loss).
3. **Why Proposed `HPD` Wins:** `HPD` coordinates (i) predictive **12-month peak demand shaving** capped strictly below `990 kW` (cutting NDMC Contract Demand from `1,200 kVA` to `1,075 kVA`, saving **`₹487,500/yr`** in fixed demand charges), (ii) **May–September Summer ToD arbitrage** (`04:00–10:00` Off-Peak @ `₹9.086/kWh` → `14:00–17:00` & `22:00–01:00` Peak @ `₹13.630/kWh`, earning `+₹3.13/kWh` net spread after `86.56%` AC RTE while reserving exact evening peak-shaving SOC!), and (iii) **October–April zero-spread cycling suppression**, keeping annual BESS discharge to `44.7 MWh/yr` and protecting the full `15.00 yr` battery life!

---

## 6. Critical Engineering Evaluation: Urban Rooftop Wind & Rooftop Pool-PHS

### 6.1 Urban Rooftop Wind (`DS2` Conditional Sweep `0–30 kW`)
As shown in Figure 4, New Delhi's dense urban boundary layer (Chanakyapuri diplomatic enclave, `42 m` hub mean **`3.685 m/s`**) places almost the entire 8,760-hour wind distribution between `1.5` and `6.0 m/s`: `24.5%` of hours fall below the `2.5 m/s` cut-in speed (`0 kW`), only `73 hours/yr` (`0.83%`) exceed `8.0 m/s`, and just **`4 hours/yr` (`0.046%`)** reach the `11.0 m/s` rated speed. Combined with hot-summer low air density (`~1.10 kg/m³`) and `-25%` urban rooftop turbulence derating, the `Aeolos-V 5 kW` VAWT achieves a realistic capacity factor of **`6.61%`** (`2,897 kWh/unit/yr`).

| Wind Capacity (VAWT Units) | Annual Wind Gen (kWh/yr) | Wind CAPEX (INR M) | DS2 Total NPC (INR M) | NPC Penalty vs. DS1 (INR M) | DS2 LCOE (₹/kWh) |
| :---: | :---: | :---: | :---: | :---: | :---: |
| `0 kW` (`DS1`, Optimal) | 0.0 | ₹0.00M | ₹1,077.263M | ₹0.000M | ₹11.7556 |
| `5 kW` (1 × 5 kW) | 2,897.0 | ₹1.86M | ₹1,079.696M | +₹2.433M | ₹11.7822 |
| `10 kW` (2 × 5 kW) | 5,794.0 | ₹3.72M | ₹1,082.130M | +₹4.867M | ₹11.8087 |
| **`15 kW` (3 × 5 kW, Locked DS2)** | **8,691.0** | **₹5.58M** | **₹1,084.564M** | **+₹7.301M** | **₹11.8353** |
| `20 kW` (4 × 5 kW) | 11,588.0 | ₹7.44M | ₹1,086.997M | +₹9.734M | ₹11.8618 |
| `25 kW` (5 × 5 kW) | 14,485.0 | ₹9.29M | ₹1,089.431M | +₹12.168M | ₹11.8884 |
| `30 kW` (6 × 5 kW) | 17,382.0 | ₹11.15M | ₹1,091.865M | +₹14.602M | ₹11.9149 |

Every `5 kW` VAWT adds a strictly monotonic **`+₹2.433M` (`+$28.8k`)** 25-year NPC penalty because standalone urban wind LCOE (`~₹65/kWh`, `$0.77/kWh`) is **`>5.3×` the NDMC grid tariff** and **`>21×` rooftop solar PV (`~₹3.0/kWh`)**. Coupled with structural vibration above luxury 9th/10th-floor suites, noise limits, and Lutyens' Delhi / Safdarjung Airport skyline controls, rooftop wind is **unsuitable for commercial hotel deployment in New Delhi**.

![New Delhi Urban Rooftop Wind Resource vs Aeolos-V 5 kW Power Curve](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/03_homer_technoecon/figures/fig4_wind_resource_vs_turbine_curve.png)

### 6.2 Rooftop Swimming Pool PHS (`DS3` & `DS3-Ext` Economic Verdict)
Consistent with de Oliveira e Silva & Hendrick (*Applied Energy*, 2016) and Novara et al. (*J. Water Resour. Plan. Manag.*, 2019), scaling pumped hydro down to a single building rooftop pool collides with three insurmountable techno-economic barriers:
1. **Extreme Specific Capital Cost (`16.6×` LiFePO₄ BESS):** Even reusing the existing `25×9×1.2 m` rooftop pool shell, funding the dedicated chlorine-compatible `120 m³` Basement B3 RCC tank (`₹1.44M`), `55 m × 150 mm` SS 316L riser & actuated valves (`₹0.62M`), `15 kW` SS316 PAT + 4Q regenerative AFE VFD (`₹0.54M`), and waterproofing/PLC interlocks (`₹0.40M`) totals **`₹3.00M` (`$35,503`)** for just **`6.2157 kWh`** of usable storage = **`₹482,649/kWh` (`$5,712/kWh`)** vs. **`₹29,153/kWh` (`$345/kWh`)** for commercial 2-hour LiFePO₄ BESS.
2. **Negative Operational Arbitrage & Negative Carbon Impact:** Under DERC Summer ToD rates, breaking even on grid-charged energy arbitrage (before ANY capital recovery) requires:
   $$\eta_{\text{RTE,breakeven}} = \frac{C_{\text{Off-Peak}}}{C_{\text{Peak}}} = \frac{₹9.0863}{₹13.6295} = \mathbf{66.67\%} \tag{14}$$
   Because micro-scale PAT Pool-PHS achieves only **`43.90%` RTE** (`48.06%` even in the `500 m³` Case 3), every delivered kWh costs **`₹20.70/kWh`** to pump vs. **`₹13.63/kWh`** avoided (`-₹7.07/kWh` loss!). Across 153 summer nights (`951.0 kWh` discharged, `2,166.5 kWh` pumped; 152 Off-Peak refills plus 1 final Oct 1 `04:00` Normal refill), Pool-PHS loses `₹6,756/yr` on energy bills, wastes `1,215.5 kWh/yr` of grid power (`+0.88 tCO₂/yr`), and adds **`+₹4.159M`** NPC over `DS2`.
3. **Scale Expansion Fails to Rescue Economics (`DS3-Ext`):** Expanding `5.56×` to Module 2's `500 m³` / `45 m` multi-tank concept (`40.962 kWh`, `₹18.0M` CAPEX = `$5,200/kWh`) still provides only `0.24%` of daily hotel demand while inflating the NPC penalty to **`+₹24.556M`** above `DS2` (`SPP` jumps from `6.59 yr` to `12.10 yr`; `DPP` to `23.39 yr`). **Engineering Verdict:** Rooftop Pool-PHS is strictly an academic/demonstration micro-buffer (`0.03 h` extra critical-bus autonomy); for actual water-based hotel storage, Module 2 proved that stratified **Chilled-Water Thermal Energy Storage (TES)** in the same `90–500 m³` B3 tank stores `28–34×` more equivalent electrical energy (`209–1,163 kWh_el`) at a fraction of the cost.

---

## 7. Systematic 17-Parameter Sensitivity Analysis (`Sensitivity_Analysis_Inputs.csv` & `Sensitivity_Analysis_Results.csv`)

All **17 required parameters (`S01`–`S17`, 92 exact 8,760-hour runs)** were systematically swept around the locked `DS3` Base Case (`NPC = ₹1,088.72M` / `$12.884M`, `LCOE = ₹11.8807/kWh`, `RF = 5.639%`, `CO₂ = 4,242.64 tCO₂/yr`, `SPP = 7.43 yr`, `DPP = 9.25 yr`).

| ID | Sensitivity Parameter | Sweep Range (`Base` in bold) | DS3 NPC Range (INR M) | NPC Swing (INR M) | LCOE Range (₹/kWh) | RF Range (%) | CO₂ Range (tCO₂/yr) | SPP Range (yr) | Key Techno-Economic Finding |
| :-: | :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :--- |
| **S01** | Solar Irradiance (GHI) | `0.80×` – **`1.00×`** – `1.20×` (`3.93–5.90`) | `1,076.6 – 1,101.4` | **24.8M** | `11.75 – 12.02` | `4.43 – 6.80` | `4,190 – 4,297` | `6.19 – 9.39` | Linear `±₹12.4M` NPC & `±1.2%` RF swing across ±20% GHI |
| **S02** | Wind Speed (`42 m` Hub) | `0.70×` – **`1.00×`** – `2.00×` (`2.58–7.37 m/s`) | `1,083.2 – 1,089.7` | 6.5M | `11.82 – 11.89` | `5.54 – 6.16` | `4,219 – 4,247` | `6.81 – 7.55` | Even at `2.0×` wind (`CF=31.3%`), DS3 (`1,083.2M`) still loses to DS1 (`1,077.3M`)! |
| **S03** | Hotel Electricity Demand | `0.887×` – **`1.000×`** – `1.489×` (`5.49–9.21 GWh`) | `963.6 – 1,632.4` | **668.8M** | `11.85 – 11.96` | `3.79 – 6.36` | `3,735 – 6,441` | `7.23 – 7.44` | **#1 NPC driver** (Mod 2 Sec 2.2 envelope); fixed `240 kWp` RF dilutes to `3.79%` at `9.21 GWh` |
| **S04** | Electricity Tariff (DERC) | Scen A (`10.96`) – **Scen B (`12.15`)** – `+25%` (`15.19`) | `984.2 – 1,350.0` | **365.7M** | `10.74 – 14.73` | `5.64` | `4,242.6` | `5.79 – 8.38` | **#2 NPC driver**; under Scen C High-PPAC, DS3 payback accelerates to `6.36 yr` (`7.67 yr` DPP) |
| **S05** | PV Capital Cost | `₹30k` – **`₹42k`** – `₹54k / kWp` | `1,085.8 – 1,091.6` | 5.8M | `11.85 – 11.91` | `5.64` | `4,242.6` | `6.72 – 8.14` | Modest total NPC impact (`±₹2.88M`) because PV CAPEX is `<1%` of 25-yr grid spend |
| **S06** | Battery Capital Cost (DC) | `₹12k` – **`₹22.8k`** – `₹34k / kWh` | `1,082.1 – 1,095.6` | 13.4M | `11.81 – 11.96` | `5.64` | `4,242.6` | `6.27 – 8.67` | Even at `$142/kWh` (`₹12k/kWh`), DS1 stays `+₹2.87M` above PV-Only (PCS+O&M floor) |
| **S07** | Battery Lifetime | `8 yr` – **`15 yr`** – `20 yr` | `1,087.1 – 1,094.5` | 7.4M | `11.86 – 11.94` | `5.64` | `4,242.6` | `7.43` (`DPP 9.3–11.1`) | Delhi thermal degradation (`8 yr` life) triggers 3 replacements (`+₹5.80M` NPC vs `15 yr`) |
| **S08** | Battery Efficiency (DC RTE) | `82%` – **`92%`** – `97%` (`77–91%` AC) | `1,088.3 – 1,089.6` | 1.3M | `11.88 – 11.89` | `5.55 – 5.68` | `4,241 – 4,247` | `7.38 – 7.54` | Higher LFP RTE halves AC cycling losses (`12.5 → 4.4 MWh/yr`) and boosts ToD margin |
| **S09** | Battery SOC Limits (DoD) | `25–85%` (`60%`) – **`15–90%`** – `10–95%` (`85%`) | `1,088.6 – 1,090.4` | 1.7M | `11.88 – 11.90` | `5.62 – 5.66` | `4,242 – 4,243` | `7.42 – 7.64` | Tightening DoD to `60%` loses `15 kW` peak shave (`1,004.5 kW`) & raises min BESS to `497 kWh` |
| **S10** | Pool Usable Volume* | `25` – **`90`** – `1,000 m³` | `1,086.6 – 1,130.8` | **44.2M** | `11.86 – 12.34` | `5.48 – 5.65` | `4,242 – 4,250` | `7.00 – 18.11` | **Larger PHS worsens economics monotonically** (`+₹42.1M` NPC at `1,000 m³`; `DPP > 25 yr`)! |
| **S11** | Hydraulic Static Head | `25` – **`40`** – `55 m` (Mod 1 range) | `1,088.69 – 1,088.76` | 0.07M | `11.880 – 11.881` | `5.63 – 5.65` | `4,242 – 4,243` | `7.43` | `55 m` lifts net energy to `8.56 kWh/cyc`, still negligible (`0.05%` of daily hotel load) |
| **S12** | Pump Hydraulic Efficiency | `68%` – **`80%`** – `88%` | `1,088.70 – 1,088.77` | 0.08M | `11.880 – 11.881` | `5.63 – 5.64` | `4,243` | `7.43 – 7.44` | Shifts overall PHS RTE `37.3% → 48.3%`; still far below `66.7%` ToD break-even |
| **S13** | Turbine (PAT) Efficiency | `62%` – **`74%`** – `86%` | `1,088.69 – 1,088.75` | 0.06M | `11.880 – 11.881` | `5.64` | `4,243` | `7.43` | Even bespoke `86%` micro-Pelton yields only `7.22 kWh/cyc` (`51.0%` RTE) |
| **S14** | PHS Overall RTE | `35.0%` – **`43.90%`** – `78.0%` | `1,088.59 – 1,088.78` | 0.19M | `11.879 – 11.881` | `5.63 – 5.65` | `4,242 – 4,243` | `7.41 – 7.44` | Confirms Eq. (14): ToD margin turns positive ONLY at `RTE > 66.7%` (`+₹0.27/kWh` at `68%`) |
| **S15** | Rooftop PV Capacity Cap | `120` – **`240`** – `450` (Canopy) – `1,200 kWp` | `904.8 – 1,111.6` | **206.8M** | `9.86 – 12.13` | **`2.83 – 28.12`** | `3,235 – 4,369` | `3.65 – 11.60` | **#3 NPC driver & #1 RF/CO₂ lever**: `450 kWp` canopy cuts NPC `-₹40.0M` (`10.6%` RF); surplus export begins only near `1,200 kWp` (`6,794 kWh`) |
| **S16** | Grid Outage Duration | **`0 h`** – `2` – `4` – `8` – `12` – `24 h` (Jun 22, `14h`) | `1,088.7 – 1,093.2` | 4.5M | `11.88 – 11.96` | `5.64 – 5.66` | `4,230 – 4,243` | `7.43 – 8.02` | Strictly monotonic DG backup cost (`+₹0.34M` to `+₹4.46M` at fixed `1,075 kVA` CD); base `400 kWh` survives `3 h`; `0%` unmet crit requires **`500 / 1,450 / 2,450 / 4,350 kWh`** BESS for `4 / 8 / 12 / 24 h`! |
| **S17** | Grid Carbon EF (`t/MWh`) | `0.450` – **`0.727`** – `0.962` (CEA OM) | `1,088.7` (const) | 0.0M | `11.8807` | `5.639` | **`2,626 – 5,614`** | `7.43` | Avoided DS3 CO₂ spans **`156.9 tCO₂/yr`** (2035 green grid) to **`335.5 tCO₂/yr`** (CEA Operating Margin) |

*\*Note on `S10` ceteris-paribus convention:* `S10` holds Case 1 electro-hydraulic efficiencies constant (`43.9%` RTE) to isolate pure volume/CAPEX scaling (`25 m³ → 1.71 kWh`, `500 m³ → 38.94 kWh`), whereas `DS3-Ext` in Section 4 applies Module 2 Case 3's upgraded `48.06%` RTE (`40.96 kWh`).

![Tornado Sensitivity Analysis of DS3 25-Year NPC](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/03_homer_technoecon/figures/fig5_tornado_sensitivity_npc_lcoe.png)

![Multi-Panel Parametric Sensitivity Break-Even and Scaling Curves](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/03_homer_technoecon/figures/fig6_spider_sensitivity_multi_metric.png)

---

## 8. Step-by-Step HOMER Pro GUI Replication Guide & Pool-PHS Modeling Limitations

To allow independent researchers to replicate this study inside commercial **HOMER Pro (`v3.14+`)**:
1. **Project Setup (`Project` → `Economics`):** Set Currency = `INR` (or `USD` dividing all INR entries by `84.50`), Nominal Discount Rate = `9.21%`, Expected Inflation Rate = `4.50%` (HOMER automatically derives `i = 4.51%`), Project Lifetime = `25 yr`, System Fixed Capital/O&M = `0`.
2. **Load & Resources:** Import `02_baseline_and_phs/Hourly_8760_Load_Profile.csv` `Load_kW` column as `Primary Load 1` (`8,760` hourly rows; confirm `16,944.00 kWh/day`, peak `1,119.83 kW`). Import `GHI_W_m2` (scaled to `kW/m²`), `Ambient_Temp_C`, and `Wind_10m_m_s` (anemometer height `10 m`, surface roughness $z_0$ / power-law exponent `0.28`, elevation `216 m`, lat `28.5801° N`, lon `77.1894° E`).
3. **Utility Grid (`Scheduled Rates`):** Configure NDMC/DERC Commercial HT Scenario B:
   - *May–Sep:* `Off-Peak (04:00–10:00)` = `₹9.086/kWh`, `Peak (14:00–17:00 & 22:00–01:00)` = `₹13.630/kWh`, `Normal` = `₹11.358/kWh`; *Oct–Apr:* `Normal (00:00–24:00)` = `₹11.358/kWh`.
   - *Sellback Rate:* `₹5.00/kWh`, Net Metering limit `500 kW`.
   - *Demand Rate:* `₹331.63/kW/month` (`₹325.00 / 0.98 PF`, applied to monthly peak grid demand).
   - *Emissions:* `727 g CO₂/kWh` (`CEA v20.0`).
4. **Components:**
   - *Generic Flat Plate PV:* `Derating = 82.0%`, `Slope = 15°`, `Azimuth = 0° (South)`, `Ground Reflectance = 20%`, enable Temperature Effects (`α_P = -0.29%/°C`, `NOCT = 45°C`, `η_STC = 22.45%`), CAPEX `₹42,000/kW`, O&M `₹650/kW/yr`, Life `25 yr` (attach `Generic System Converter` or track string inverter replacement at Yr 15). Search space: `0, 60, 120, 180, 240 kW`.
   - *Wind Turbine:* Create custom turbine `Aeolos-V 5 kW` using `WT_CURVE_V / WT_CURVE_P` from `run_technoecon_sim.py` (pre-multiplied by `0.75 × 0.94 = 0.705` for urban turbulence + electrical losses, since HOMER only applies air-density correction automatically!), Hub Height `42 m`, CAPEX `₹1,859,000/unit`, Replacement `₹1,487,200`, O&M `₹55,770/yr`, Life `20 yr`. Search space: `0, 1, 2, 3, 4, 5, 6` units.
   - *LiFePO₄ BESS (`Generic 100 kWh Li-Ion` / `ASM` modified):* Nominal `100 kWh` per string (`4` strings = `400 kWh`), `RTE = 92%`, `Min SOC = 15%`, `Max Charge/Discharge = 50 kW/string` (`200 kW` total), `Calendar Life = 15 yr`, `Lifetime Throughput = 375,000 kWh/string`, CAPEX `₹2,281,500/string`, Replacement `₹1,711,125`, O&M `₹34,223/yr`; pair with `200 kW` Bidirectional Converter (`97%` eff, `₹12,675/kW`, `15 yr`).
5. **Modeling Pool-PHS in HOMER Pro & Inherent Software Limitations:**
   - HOMER Pro includes a legacy `Generic 245 kWh Pumped Hydro` kinetic storage template (`~70–80%` RTE) designed for village/utility-scale reservoirs, NOT micro-scale rooftop pools. To approximate Case 1 Pool-PHS in HOMER Pro, create a custom `Generic Storage` unit scaled to **`9.81 kWh`** nominal gravitational capacity (`Min SOC = 0%`, `RTE = 43.9%`, max charge `11.328 kW`, max discharge `4.973 kW`, `CAPEX = ₹3,000,000`, `O&M = ₹60,000/yr`, `Life = 25 yr`).
   - **Four Critical HOMER Pro Limitations Overcome by Our Python Engine:** (i) HOMER Pro enforces symmetric charge/discharge efficiency ($\sqrt{\text{RTE}}$) rather than true asymmetric pumping (`69.28%`) vs. PAT (`63.36%`) efficiency; (ii) HOMER Pro **cannot natively enforce the `06:00–21:59 IST` daytime infinity-weir amenity lockout** without coupling an external **MATLAB Link** custom controller; (iii) HOMER Pro's native `LF` and `CC` controllers lack predictive multi-hour peak-demand shaving + selective seasonal ToD arbitrage (`HPD`), systematically undervaluing BESS peak-shaving savings by `₹8.5M–₹10.7M`; and (iv) HOMER Pro does not dynamically couple variable reservoir head $H(t)$ or Darcy–Weisbach friction losses $h_f(Q)$.

---

## 9. Synchronized Handoff Specification for Downstream Modules (`@lca-analyst` & `@control-ems-engineer`)

To guarantee 100% end-to-end mathematical consistency across Modules 3, 4, and 5, the following locked hardware ratings, 25-year energy flows, and replacement schedules are officially frozen:

| Locked System Parameter | Grid-Only | **DS1 (Recommended)** | DS2 (Cond. Wind) | **DS3 (Locked Integrated)** | Consuming Modules |
| :--- | :---: | :---: | :---: | :---: | :--- |
| **Solar PV Array (`580 Wp` TOPCon)** | `0 kWp` | **`240.0 kWp`** (`414` panels, `208.7 kW_AC` inv) | `240.0 kWp` | **`240.0 kWp`** | `04`, `05` |
| **Urban Wind (`Aeolos-V 5 kW` VAWT)** | `0 kW` | **`0 kW`** | `15.0 kW` (`3 × 5 kW`) | **`15.0 kW`** (`3 × 5 kW`) | `04`, `05` |
| **LiFePO₄ BESS (`15–90%` SOC, `92%` DC / `86.6%` AC RTE)** | `0 kWh` | **`400.0 kWh / 200.0 kW` PCS** | `400.0 kWh / 200.0 kW` | **`400.0 kWh / 200.0 kW`** | `04`, `05` |
| **Rooftop Pool-PHS (`25×9×1.2 m`, `Δh=0.4 m`, `90 m³`, `40 m`)** | None | **None** | None | **`6.216 kWh` net (`4.973 kW` PAT / `11.328 kW` pump, `15 kW` AFE VFD, `43.90%` RTE)** | `04`, `05` |
| **Annual Grid Import (`× 25 yr` Cumulative)** | `6,184,561 kWh/yr` (`154.614 GWh`) | **`5,843,296 kWh/yr`** (`146.082 GWh`) | `5,834,601 kWh/yr` (`145.865 GWh`) | **`5,835,817 kWh/yr`** (`145.895 GWh`) | `05` |
| **Annual RE Gen (`× 25 yr` Cumulative)** | `0` | **`348,202 kWh/yr`** (`8.705 GWh`) | `356,893 kWh/yr` (`8.922 GWh`) | **`356,893 kWh/yr`** (`8.922 GWh`) | `05` |
| **Annual BESS AC Discharge (`× 25 yr`)** | `0` | **`44,685 kWh/yr`** (`1.117 GWh`) | `44,663 kWh/yr` (`1.117 GWh`) | **`44,663 kWh/yr`** (`1.117 GWh`) | `05` |
| **Annual Pool-PHS AC Discharge (`× 25 yr`)** | `0` | `0` | `0` | **`951.0 kWh/yr`** (`23,775 kWh` over 25 yr!) | `05` |
| **25-Year Replacement Schedule (`HPD` Mode)** | None | Yr 15: PV String Inv (`208.7 kW`), BESS LFP Racks (`400 kWh`), BESS PCS (`200 kW`) | Same as DS1 + Yr 20: `3 × 5 kW` VAWT (`15 kW`) mech overhaul | Same as DS2 + Yr 15: PHS `15 kW` AFE VFD/PLC/seals (Civil tank/SS316L/PV modules: `0` rep) | `05` |
| **25-Year Operational Scope 2 CO₂ (`0.727 t/MWh`)** | `112,404.4 tCO₂` | **`106,201.9 tCO₂`** (`-6,202.5 t`) | `106,043.9 tCO₂` (`-6,360.5 t`) | **`106,066.0 tCO₂`** (`-6,338.4 t`) | `05` |

---

## 10. Deliverables Inventory (`03_homer_technoecon/`)

- [`run_technoecon_sim.py`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/03_homer_technoecon/run_technoecon_sim.py) — Deterministic 8,760-hour HOMER-Pro-equivalent optimizer, dispatch comparator, 17-parameter sensitivity engine, and dual-backend chart generator.
- [`HOMER_Input_Assumptions.csv`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/03_homer_technoecon/HOMER_Input_Assumptions.csv) — 25 locked economic, climate, tariff, search-space, dispatch, and constraint parameters.
- [`PV_Battery_Wind_PHS_Parameters.csv`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/03_homer_technoecon/PV_Battery_Wind_PHS_Parameters.csv) — 26 component technical & 2025–2026 Indian market cost parameters across PV, Wind, LiFePO₄ BESS, PCS, Pool-PHS (Base & Extended), and Grid.
- [`DS1_DS2_DS3_Comparison.csv`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/03_homer_technoecon/DS1_DS2_DS3_Comparison.csv) — 10 architectures/dispatch rows × 49 metrics covering every required energy, financial, reliability, and environmental KPI.
- [`Sensitivity_Analysis_Inputs.csv`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/03_homer_technoecon/Sensitivity_Analysis_Inputs.csv) & [`Sensitivity_Analysis_Results.csv`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/03_homer_technoecon/Sensitivity_Analysis_Results.csv) — Complete 17-parameter (`S01`–`S17`, 92 simulated runs) sensitivity inputs and 22-column KPI matrix.
- [`figures/`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/03_homer_technoecon/figures/) — Six publication-quality high-DPI PNG figures (`fig1_npc_lcoe_comparison.png`, `fig2_monthly_energy_balance.png`, `fig3_dispatch_strategy_comparison.png`, `fig4_wind_resource_vs_turbine_curve.png`, `fig5_tornado_sensitivity_npc_lcoe.png`, `fig6_spider_sensitivity_multi_metric.png`).
- [`technoecon_homer_report.md`](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/03_homer_technoecon/technoecon_homer_report.md) — This complete Phase 2 + Sensitivity engineering report.
