# Phase 3 Technical Report: Dynamic Modeling, Hierarchical Energy Management, Hybrid Passive Islanding Detection (ROCOF + VUI), and Grid Synchronization of a PV/Wind/Battery/Pool-PHS Hybrid AC/DC Nanogrid

**Case Study:** The Leela Palace, New Delhi, India (`28.5801° N, 77.1894° E`, `216 m AMSL`, 254 keys, 11th-floor `25.0 m × 9.0 m × 1.20 m` rooftop infinity pool = `270.0 m³` static volume) `[VERIFIED SITE DATA]`/`[CALCULATED/SIMULATED RESULT]`  
**Module:** `04_simulink_control_ems/` — Control Systems, Hierarchical EMS, Islanding Protection & Grid Synchronization  
**Synchronization Status:** **LOCKED & 100% SYNCHRONIZED** with Module 1 (Site, Climate, NDMC/DERC Tariff, CEA v20.0), Module 2 (Surrogate Hotel Load `6,184,561.34 kWh/yr` / `706.00 kW` avg / `1,119.83 kW` peak & Pool-PHS Case 1 `90.0 m³ / 40.0 m / 6.2157 kWh / 43.90% RTE`), and Module 3 (DS3 Optimal Configuration: `240.0 kWp` PV [`414 × 580 Wp`], `15.0 kW` Wind [`3 × 5 kW Aeolos-V` VAWT], `400.0 kWh / 200.0 kW` LiFePO$_4$ BESS [`15–90%` SOC, `92%` DC / `86.56%` AC RTE], `185.0 kW` Tier-1 Critical Bus, `15 kW` Pool-PHS AFE VFD, `438.7 kVA` Aggregate AC DER).

> **STRICT DATA INTEGRITY & MODELING TRANSPARENCY DECLARATION**
> 1. **Zero Fabricated Simulink Waveforms:** MATLAB/Simulink GUI and Simscape Electrical were **NOT** executed in this compute environment. No synthetic plots are mislabeled as Simulink time-domain switching waveforms.
> 2. **What Is Provided & Verified:** (a) Complete, publication-grade continuous/discrete mathematical derivations (Eqs. 1–56); (b) a syntax-verified, ready-to-run MATLAB initialization script ([init_nanogrid_params.m](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/04_simulink_control_ems/init_nanogrid_params.m)) and synchronized parameter table ([MATLAB_Simulink_Parameters.csv](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/04_simulink_control_ems/MATLAB_Simulink_Parameters.csv)); (c) a block-by-block Simulink/Simscape Electrical implementation blueprint with 15 reproducible test protocols and 26 plot specifications; and (d) an independent, zero-dependency Python 3 analytical and numerical ODE verification script ([verify_control_models.py](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/04_simulink_control_ems/verify_control_models.py)) whose figures in `figures/` are explicitly watermarked **`[PYTHON NUMERICAL VERIFICATION OF ANALYTICAL CONTROL EQUATIONS - NOT MATLAB/SIMULINK WAVEFORMS]`**.
> 3. **Five-Class Epistemic Tagging:** Every numerical parameter and engineering claim is explicitly classified as `[VERIFIED SITE DATA]`, `[SECONDARY DATA]`, `[ENGINEERING ASSUMPTION]`, `[CALCULATED/SIMULATED RESULT]`, or `[PROPOSED DESIGN]`.

---

## 1. Hybrid AC/DC Nanogrid System Architecture & Protection Topology

### 1.1 Utility Interface & Site Electrical Context
The Leela Palace, New Delhi (Africa Avenue, Diplomatic Enclave, Chanakyapuri, 110023) `[VERIFIED SITE DATA]` receives bulk electricity from the **New Delhi Municipal Council (NDMC)** distribution network under the **DERC Non-Domestic High Tension (11 kV HT)** commercial tariff `[SECONDARY DATA]`. Internally, 11 kV / 415 V dry-type step-down transformers feed the hotel's main 415 V (line-to-line RMS), 3-phase, 4-wire, 50 Hz low-voltage (LV) switchboards `[SECONDARY DATA]`.

To minimize multi-stage AC-DC-AC conversion losses across DC-native resources (rooftop solar PV and LiFePO$_4$ BESS) while seamlessly interfacing with the existing 415 V 3-phase hotel switchboard and variable-frequency hydraulic pump machinery, a **Hybrid AC/DC Nanogrid Architecture** `[PROPOSED DESIGN]` is selected:
- **750 V Common DC Bus:** Interlinks the Rooftop PV Array (via unidirectional Boost DC-DC converter), the conditional Urban Rooftop Wind PMSG units (via 3-phase active/diode rectifier + Boost DC-DC converter), and the LiFePO$_4$ Battery Energy Storage System (via bidirectional interleaved Buck-Boost DC-DC converter).
- **Bidirectional Interlinking 3-Phase Voltage Source Converter (VSC):** Connects the 750 V DC bus to the 415 V 3-phase AC Nanogrid Bus through a damped **LCL harmonic filter** and isolation/matching interface. Operates in **Grid-Following (GFL) $P$-$Q$ / $V_{dc}$ regulation mode** when utility-connected and transitions bumplessly to **Grid-Forming (GFM) $V/f$ droop mode** during islanded operation.
- **415 V AC Nanogrid Bus & Pool-PHS Interface:** Connects the hotel's segmented load buses (Critical Bus A and Non-Critical Bus B), the Point of Common Coupling (PCC) motorized circuit breaker (`CB-PCC`), and the **Rooftop Swimming Pool-PHS Regenerative Active Front-End (AFE) Variable Frequency Drive (VFD)**.
  - *Topology Trade-Off Note:* Coupling the Pool-PHS AFE VFD directly onto the 415 V AC Critical/Nanogrid Bus (rather than a custom 750 V DC-link tap) uses off-the-shelf 415 V industrial 4-quadrant regenerative VFDs suited for hotel pump-room retrofits and avoids custom DC-bus fault-isolation switchgear in wet mechanical spaces, at a modest ~2% additional conversion loss when pumping from DC PV surplus. Both DC-bus and AC-bus power balances are modeled explicitly in Section 6.4.

### 1.2 Rigorous Derivation of Common DC Bus Voltage ($V_{\text{dc,nom}} = 750\text{ V}$)
For a three-phase, two-level voltage-source converter interfacing with a 415 V line-to-line RMS AC bus ($V_{LL,\text{rms}} = 415.0\text{ V}$, phase peak $V_{\text{ph,pk}} = \sqrt{2/3}\,V_{LL,\text{rms}} = 338.85\text{ V}$), avoiding overmodulation and low-order harmonic distortion requires the DC-link voltage $V_{dc}$ to satisfy:

$$\text{Sinusoidal PWM (SPWM, } m_a \le 1.0\text{):} \qquad V_{\text{dc,min,SPWM}} = \frac{2\sqrt{2}}{\sqrt{3}}\, V_{LL,\text{rms}} = \sqrt{\frac{8}{3}} \times 415.0 = 677.69\text{ V} \tag{1}$$

$$\text{Space-Vector PWM (SVPWM, } m_{\text{sv}} \le 1.0\text{):} \qquad V_{\text{dc,min,SVPWM}} = \sqrt{2}\, V_{LL,\text{rms}} = 586.90\text{ V} \tag{2}$$

In practical Indian commercial LV networks (NDMC/CEA operating envelope up to $+10\%$ sustained voltage swell, $V_{LL,\max} = 1.10 \times 415 = 456.5\text{ V}$), the converter must additionally overcome the fundamental inductive voltage drop across the LCL filter ($\Delta V_L \approx 3\text{–}4\%$) and IGBT dead-time voltage loss ($\sim 1.5\%$), yielding the design floor:

$$V_{\text{dc,design}} > \frac{1.10 \times V_{\text{dc,min,SVPWM}}}{0.92} = \frac{645.59}{0.92} = 701.73\text{ V} \quad (\text{and } V_{\text{dc,min,SPWM}} \text{ at } 1.0\text{ p.u.} = 677.69\text{ V}) \tag{3}$$

Selecting **$V_{\text{dc,nom}} = 750.0\text{ V DC}$** `[PROPOSED DESIGN]` satisfies both Eq. (1) and Eq. (3) with an SVPWM modulation index of $m_{\text{sv}} = 0.783$ at nominal 415 V and $m_{\text{sv}} = 0.861$ at $+10\%$ grid swell (`[CALCULATED/SIMULATED RESULT]`), while preserving comfortable voltage derating ($\sim 62.5\%$ of $1200\text{ V}$ standard industrial IGBT collector-emitter blocking rating $V_{\text{CES}}$):
- **Normal Regulation Band ($\pm 3\%$):** $727.5\text{ V} \le V_{dc} \le 772.5\text{ V}$
- **Primary Droop & Transient Ride-Through Envelope:** $700.0\text{ V} \le V_{dc} \le 800.0\text{ V}$
- **Hardware Protection Trips:** DC Undervoltage (`DC-UV`) at $660\text{ V}$ ($< V_{\text{dc,min,SPWM}}$); DC Overvoltage (`DC-OV`) / dynamic braking chopper activation at $815\text{ V}$ and trip at $830\text{ V}$.

### 1.3 Critical vs. Non-Critical Luxury Hotel Load Segmentation & Bus Protection
A 254-key five-star luxury hotel cannot island its entire summer centrifugal chiller plant on a rooftop PV/BESS nanogrid without gross battery oversizing. Therefore, the 415 V AC switchboard is segmented via motorized load-shedding contactors into two buses `[PROPOSED DESIGN]`:

| Bus Segment | Priority | Representative Hotel End-Use Loads (Aligned to 14 End-Use Categories) | Nominal Share `[ENGINEERING ASSUMPTION]` | Behavior During Unintentional Islanding |
| :--- | :--- | :--- | :---: | :--- |
| **Bus A — Critical / Essential Loads** | Priority 1 (Protected) | Life-safety & corridor/emergency lighting, fire-fighting jockey/control panels, IT/PMS/network servers, BMS/CCTV security, essential guest-room lighting & receptacles, kitchen cold-storage/walk-in freezers, 2 emergency passenger/service lifts, potable/domestic booster pumps | **`185.00 kW`** (`26.20%` of `706.00 kW` mean hotel load — locked to Module 3 Tier-1 Critical Bus, yielding **`1.51 h`** DS1 / **`1.54 h`** DS3 autonomy) | **Continuously energized** by Interlinking VSC (`425 kVA`) in GFM $V/f$ mode backed by BESS + PV + Wind (+ optional Pool-PHS) |
| **Bus B — Non-Critical / Sheddable Bulk Loads** | Priority 2 (Sheddable) | Central centrifugal HVAC chillers & cooling towers (dominant surge & summer load), ballroom/banquet decorative lighting & AHUs, commercial laundry washers/dryers, non-essential elevators, ESPA spa saunas/hydrotherapy heaters, facade/landscape lighting | **`521.00 kW` avg** (`73.80%` of mean; up to **`934.83 kW`** at `1,119.83 kW` annual peak) | **Automatically shed** within $\le 60\text{ ms}$ of islanding confirmation (`CB-SHED` opens); staged sequential soft-reconnection post-resynchronization |

**Protection Coordination Architecture `[PROPOSED DESIGN]`:**
1. **PCC Switchgear (`CB-PCC`):** Motorized 4-pole ACB with integrated multifunction numerical relay implementing ANSI 25 (Synchro-check), 27/59 (UV/OV), 81U/81O (UF/OF), 81R (ROCOF), 47 (Negative-Sequence Voltage / VUI), and 50/51 (Overcurrent).
2. **DC Bus Protection:** Ultra-fast aR/gPV semiconductor fuses on PV strings and converter poles, bi-directional DC molded-case circuit breakers (1000 V DC rated), Type 1+2 DC surge protection devices (SPDs), and ground-fault detection/interruption (GFDI).
3. **BESS Protection:** Dual-pole BMS contactor + pre-charge resistor circuit (limiting DC-link capacitor inrush current to $< 0.1\text{C}$), pyro-fuse for short-circuit clearing, cell-level over/under-voltage & over-temperature trip, and gas/thermal-runaway ventilation interlock.

---

## 2. Photovoltaic (PV) Array, Boost Converter & Incremental Conductance (IncCond) MPPT

### 2.1 Single-Diode 5-Parameter PV Equivalent Circuit Model
Following Villalva et al. (2009) `[SECONDARY DATA]`, the terminal current $I_{pv}$ of an array comprising $N_s$ series modules and $N_p$ parallel strings (each module having $N_{\text{cell,eff}}$ effective series cells) is governed by the implicit nonlinear single-diode equation:

$$I_{pv} = N_p I_{ph}(G, T_c) - N_p I_0(T_c)\left[\exp\!\left(\frac{q\left(\frac{V_{pv}}{N_s} + \frac{I_{pv} R_s}{N_p}\right)}{a k_B T_c N_{\text{cell,eff}}}\right) - 1\right] - \frac{\frac{V_{pv}}{N_s} + \frac{I_{pv} R_s}{N_p}}{R_{sh}/N_p} \tag{4}$$

where $q = 1.602 \times 10^{-19}\text{ C}$, $k_B = 1.381 \times 10^{-23}\text{ J/K}$, $a \in [1.0, 1.5]$ is the diode ideality factor ($a = 1.25$ `[ENGINEERING ASSUMPTION]`), and $R_s, R_{sh}$ are the module series and shunt resistances extracted via Villalva's iterative STC MPP matching routine.

**Irradiance and New Delhi Ambient Temperature Dependence:**
Cell temperature $T_c$ (in Kelvin) rises sharply during New Delhi summer afternoons ($T_a > 42^\circ\text{C}$, $G \approx 950\text{–}1000\text{ W/m}^2$ `[SECONDARY DATA]`):

$$T_c = (T_a + 273.15) + \left(\frac{\text{NOCT} - 20}{800}\right) G \tag{5}$$

$$I_{ph}(G, T_c) = \left[I_{ph,\text{stc}} + K_I (T_c - T_{\text{stc}})\right]\frac{G}{G_{\text{stc}}} \tag{6}$$

$$I_0(T_c) = \frac{I_{sc,\text{stc}} + K_I (T_c - T_{\text{stc}})}{\exp\!\left(\frac{q\left[V_{oc,\text{stc}} + K_V(T_c - T_{\text{stc}})\right]}{a k_B T_c N_{\text{cell,eff}}}\right) - 1} \tag{7}$$

where $G_{\text{stc}} = 1000\text{ W/m}^2$, $T_{\text{stc}} = 298.15\text{ K}$, $K_I = +0.045\%/\text{K}$ is the short-circuit current temperature coefficient, and $K_V = -0.25\%/\text{K}$ is the open-circuit voltage temperature coefficient (power coefficient $-0.29\%/\text{K}$, $\text{NOCT} = 45.0^\circ\text{C}$, verified **Jinko Tiger Neo `JKM580N-72HL4` 580 Wp N-Type TOPCon** datasheet synchronized to Module 3 `[SECONDARY DATA]`). At New Delhi peak cell temperature ($T_c = 65^\circ\text{C}$, $G = 1000\text{ W/m}^2$), the `240.13 kWp` STC array derates to `210.58 kW` ($12.3\%$ thermal loss `[CALCULATED/SIMULATED RESULT]`), confirming why the boost converter must maintain continuous step-up regulation across the full seasonal voltage range while withstanding cold-winter morning open-circuit voltage ($T_c = 5^\circ\text{C} \Rightarrow V_{oc,\text{cold}} = 494.3\text{ V} \ll 750\text{ V}$ DC bus).

### 2.2 Array Stringing & Unidirectional Boost DC-DC Converter State-Space Model
To exactly match Module 3's locked **`414` modules (`240.12 kWp` nominal / `240.13 kWp` from $43.35\text{ V} \times 13.38\text{ A}$ STC, `208.7 kW` AC inverter rating @ DC/AC $= 1.15$)** while keeping cold-weather open-circuit voltage strictly below the $750\text{ V}$ common DC bus for Boost DC-DC controllability, the array uses the unique integer Boost-compatible factorization **$N_s = 9$ series modules $\times$ $N_p = 46$ parallel strings $= 414$ modules** `[PROPOSED DESIGN]`:
- Array STC MPP Voltage: $V_{mp,\text{arr}} = 9 \times 43.35\text{ V} = 390.15\text{ V}$ (Array STC MPP Current: $I_{mp,\text{arr}} = 46 \times 13.38\text{ A} = 615.48\text{ A}$).
- Nominal Boost Duty Ratio: $D_{pv,\text{nom}} = 1 - 390.15 / 750.0 = 0.480$ (right at the optimal efficiency point of a commercial step-up Boost stage!).
- Passive Sizing (`verify_control_models.py`): $L_{pv} = 0.380\text{ mH}$ ($\le 8\%$ ripple at $10\text{ kHz}$), $C_{pv} = 315.5\text{ }\mu\text{F}$ ($\le 0.5\%$ voltage ripple).

The averaged continuous-conduction-mode (CCM) state-space equations of the Boost DC-DC converter are:

$$L_{pv}\frac{di_{L,pv}}{dt} = v_{pv} - r_{L,pv}\,i_{L,pv} - (1 - d_{pv})\,v_{dc} \tag{8}$$

$$C_{pv}\frac{dv_{pv}}{dt} = i_{pv}(v_{pv}, G, T_c) - i_{L,pv} \tag{9}$$

$$i_{\text{out},pv} = \eta_{\text{boost}}\,(1 - d_{pv})\,i_{L,pv} \tag{10}$$

**Exact Passive Component Sizing Equations** (switching frequency $f_{sw,pv} = 10\text{ kHz}$, target peak-to-peak inductor ripple $\Delta I_{L,pv} \le 8\%$ of $I_{mp,\text{arr}}$, input voltage ripple $\Delta V_{pv} \le 0.5\%$ of $V_{mp,\text{arr}}$ for clean IncCond derivative estimation):

$$L_{pv} \ge \frac{V_{mp,\text{arr}}\, D_{pv,\text{nom}}}{f_{sw,pv}\,\Delta I_{L,pv}}, \qquad C_{pv} \ge \frac{\Delta I_{L,pv}}{8\, f_{sw,pv}\,\Delta V_{pv}} \tag{11}$$

### 2.3 Incremental Conductance (IncCond) MPPT Derivation & Dual-Loop PI Tuning
Following Hussein et al. (1995) `[SECONDARY DATA]`, differentiating PV output power $P_{pv} = V_{pv} I_{pv}$ with respect to terminal voltage yields:

$$\frac{dP_{pv}}{dV_{pv}} = I_{pv} + V_{pv}\frac{dI_{pv}}{dV_{pv}} = 0 \iff \frac{dI_{pv}}{dV_{pv}} = -\frac{I_{pv}}{V_{pv}} \tag{12}$$

In discrete digital control (sample period $T_{s,\text{mppt}} = 2\text{ ms}$) with $\Delta V_k = V_{pv}(k) - V_{pv}(k-1)$ and $\Delta I_k = I_{pv}(k) - I_{pv}(k-1)$:

$$\begin{cases} \dfrac{\Delta I_k}{\Delta V_k} > -\dfrac{I_k}{V_k} + \varepsilon & \text{(Left of MPP: increase } V_{\text{ref}}\text{)} \\[6pt] \left|\dfrac{\Delta I_k}{\Delta V_k} + \dfrac{I_k}{V_k}\right| \le \varepsilon & \text{(At MPP deadband: hold } V_{\text{ref}}\text{)} \\[6pt] \dfrac{\Delta I_k}{\Delta V_k} < -\dfrac{I_k}{V_k} - \varepsilon & \text{(Right of MPP: decrease } V_{\text{ref}}\text{)} \end{cases} \tag{13}$$

When $\Delta V_k \approx 0$, the algorithm checks $\Delta I_k$: if $\Delta I_k > \varepsilon_I$ (sudden irradiance increase), $V_{\text{ref}}$ increments; if $\Delta I_k < -\varepsilon_I$ (cloud transient), $V_{\text{ref}}$ decrements. To eliminate the speed-versus-oscillation trade-off of fixed-step IncCond, a **variable step-size law** is employed `[PROPOSED DESIGN]`:

$$V_{\text{ref}}(k+1) = V_{\text{ref}}(k) \pm \operatorname{clip}\!\left(N_{\text{scale}}\left|I_k + V_k\frac{\Delta I_k}{\Delta V_k}\right|,\; \Delta V_{\min},\; \Delta V_{\max}\right) \tag{14}$$

with $\Delta V_{\min} = 0.4\text{ V}$, $\Delta V_{\max} = 4.5\text{ V}$, and deadband $\varepsilon = 0.020\text{ A/V}$. The voltage reference $V_{\text{ref}}$ feeds a cascaded PI voltage-current loop regulating $d_{pv}$, with inner inductor current bandwidth $f_{bw,i,pv} = f_{sw,pv}/10 = 1\text{ kHz}$ and outer input-voltage bandwidth $f_{bw,v,pv} = 100\text{ Hz}$ (ensuring decoupling from the $500\text{ Hz}$ IncCond update rate). Under Mode M11 (Islanded with BESS at $\text{SOC}_{\max}$), a secondary $V_{dc}$-curtailment override shifts $V_{\text{ref}}$ rightward toward $V_{oc}$ to shed excess solar power smoothly without tripping the DC bus.

---

## 3. Urban Wind Energy Conversion System (PMSG + Rectifier + Boost + MPPT)

### 3.1 Aerodynamic Power, Heier/Slootweg $C_p(\lambda, \beta)$ & DS3 Aeolos-V 5 kW VAWT Model
Mechanical aerodynamic power captured by a wind rotor of swept area $A_r$ in air density $\rho_{\text{air}} = 1.155\text{ kg/m}^3$ (New Delhi elevation $216\text{ m}$ AMSL, annual mean temperature $25.3^\circ\text{C}$ `[SECONDARY DATA]`) at hub wind speed $v_w$ is:

$$P_m = \frac{1}{2}\,\rho_{\text{air}}\,A_r\, v_w^3\, C_p(\lambda, \beta), \qquad \lambda = \frac{\omega_m R}{v_w} \tag{15}$$

where $A_r = \pi R^2$ for a horizontal-axis wind turbine (HAWT) and $A_r = D \cdot H_{\text{blade}}$ for a vertical-axis H-Darrieus turbine (VAWT). In canonical MATLAB/Simulink Simscape Electrical wind turbine blocks (Heier, 1998 `[SECONDARY DATA]`), the generic HAWT power coefficient is modeled analytically as:

$$C_p(\lambda, \beta) = c_1\!\left(\frac{c_2}{\lambda_i} - c_3\beta - c_4\right)e^{-c_5/\lambda_i} + c_6\lambda, \qquad \frac{1}{\lambda_i} = \frac{1}{\lambda + 0.08\beta} - \frac{0.035}{\beta^3 + 1} \tag{16}$$

with canonical constants $c_1 = 0.5176$, $c_2 = 116$, $c_3 = 0.4$, $c_4 = 5$, $c_5 = 21$, $c_6 = 0.0068$. Numerical differentiation verifies an exact analytical peak of $C_{p,\max} = 0.4800$ at $\lambda_{\text{opt}} = 8.10$ and pitch angle $\beta = 0^\circ$ (`[CALCULATED/SIMULATED RESULT]`).

**Synchronized DS3 Urban Wind Specification (`Module 3` Locked):** To accommodate omnidirectional turbulent rooftop wind flows on The Leela Palace without tail-vane yaw fatigue, DS2/DS3 specifies **$3 \times 5.0\text{ kW}$ Aeolos-V Vertical-Axis Wind Turbines (15.0 kW total)** `[SECONDARY DATA]`/`[PROPOSED DESIGN]` mounted on 4 m vibration-isolated rooftop masts ($42.0\text{ m}$ hub height), with rotor diameter $D = 4.5\text{ m}$ ($R = 2.25\text{ m}$), blade height $H_{\text{blade}} = 5.2\text{ m}$ ($A_{\text{vawt}} = 23.40\text{ m}^2$), $v_{\text{in}} = 2.5\text{ m/s}$, $v_{\text{rated}} = 11.0\text{ m/s}$, $v_{\text{out}} = 25.0\text{ m/s}$, electrical efficiency $\eta_{\text{wind}} = 94.0\%$, and Module 3's locked $-25\%$ urban turbulence derating factor ($0.75 \times C_{p,\text{vawt}} = 0.75 \times 0.34 = 0.255$ effective peak $C_p$ at $\lambda_{\text{opt,vawt}} = 3.2$).

> **Critical Urban Hotel Wind Caveat (Honest Engineering Critique):**
> Module 1 verified that New Delhi IMD Safdarjung 10 m mean wind speed is only **$2.47\text{ m/s}$** (`[SECONDARY DATA]`), extrapolating to **$3.58\text{ m/s}$** at 38 m roof and **$3.68\text{ m/s}$** at 42 m VAWT hub height ($\alpha = 0.28$) `[ENGINEERING ASSUMPTION]`. Because aerodynamic power scales as $v_w^3$, all three `5 kW` VAWTs (`15.0 kW` rated) combined yield only **$0.484\text{ kW}$** at New Delhi's mean hub wind speed (`[CALCULATED/SIMULATED RESULT]`, aligning with Module 3's dismal `6.61%` capacity factor and `₹7.30M` NPC penalty!). Consequently, the wind converter controller **must** implement a cut-in hysteresis band ($v_{\text{start}} = 2.7\text{ m/s}$, $v_{\text{stop}} = 2.3\text{ m/s}$) to avoid relay chatter and parasitic rectifier core losses during calm Delhi afternoons.

### 3.2 Direct-Drive PMSG $d$-$q$ Synchronous Reference Frame Model
For a direct-drive, surface-mounted ($L_d = L_q = L_s$) Permanent Magnet Synchronous Generator (PMSG) with $p$ pole pairs ($\omega_e = p\omega_m$) and permanent magnet flux linkage $\psi_f$:

$$v_{sd} = -R_s i_{sd} - L_d\frac{di_{sd}}{dt} + \omega_e L_q i_{sq} \tag{17}$$

$$v_{sq} = -R_s i_{sq} - L_q\frac{di_{sq}}{dt} - \omega_e L_d i_{sd} + \omega_e\psi_f \tag{18}$$

$$T_e = \frac{3}{2}\, p \left[\psi_f i_{sq} + (L_d - L_q)i_{sd}i_{sq}\right] = \frac{3}{2}\,p\,\psi_f i_{sq} \tag{19}$$

$$J_w\frac{d\omega_m}{dt} = T_m - T_e - B_w\omega_m, \qquad T_m = \frac{P_m}{\omega_m} \tag{20}$$

### 3.3 Rectifier + Boost Converter & PI-Based Optimum-Torque MPPT
For cost-effective small commercial turbines (3–10 kW), a 3-phase uncontrolled diode bridge rectifier (with DC output $V_{\text{rect}} \approx \frac{3\sqrt{3}}{\pi} \omega_e \psi_f - \frac{3}{\pi}\omega_e L_s I_{\text{rect}}$) coupled to a Boost DC-DC converter regulating into the 750 V DC bus tracks maximum aerodynamic power without an anemometer via **Optimum-Torque / Optimal-Power-Curve MPPT**:

$$T_{e,\text{ref}}(\omega_m) = K_{\text{opt}}\,\omega_m^2, \qquad K_{\text{opt,VAWT}} = \frac{1}{2}\,\rho_{\text{air}}\,A_{\text{vawt}}\,R^3\,\frac{C_{p,\text{urban}}}{\lambda_{\text{opt,vawt}}^3} \quad \left(\text{HAWT: } A_r = \pi R^2\right) \tag{21}$$

$$I_{\text{rect,ref}} = \frac{K_{\text{opt}}\,\omega_m^3}{\eta_{\text{pmsg}}\,V_{\text{rect}}} \tag{22}$$

A PI current controller ($G_{cw}(s) = K_{p,w} + K_{i,w}/s$, tuned to $f_{bw,w} = 500\text{ Hz}$ for fast boost inductor tracking, well above the mechanical rotor time constant $J_w/B_w \sim 5\text{–}15\text{ s}$) modulates the wind boost duty ratio $d_w$. Above $v_{\text{rated}}$, either active blade pitch control ($\beta > 0^\circ$ via PI speed limiter) or a DC-side dump/braking resistor clamps electrical power at $P_{w,\text{rated}}$; above $v_{\text{cut-out}}$, mechanical/electromagnetic furling disconnects the turbine.

---

## 4. LiFePO$_4$ Battery Energy Storage System (BESS) & Bidirectional Converter

### 4.1 Dynamic Tremblay–Dessaint Modified Shepherd + 1-RC Thevenin Model
Matching MATLAB/Simulink's canonical Simscape Electrical Li-Ion Battery block (Tremblay & Dessaint, 2009 `[SECONDARY DATA]`), the nonlinear open-circuit and polarization terminal voltage of the 160-series ($V_{\text{bat,nom}} = 512\text{ V}$) LiFePO$_4$ rack is modeled separately for discharge ($i_{\text{bat}}^* > 0$) and charge ($i_{\text{bat}}^* < 0$):

$$\text{Discharge (}i^* > 0\text{):} \quad V_{\text{bat}}(t) = E_0 - K_{\text{cap}}\frac{Q}{Q - it}\,it - K_{\text{pol}}\frac{Q}{Q - it}\,i^* + A\,e^{-B\cdot it} - R_{\text{int}}\,i_{\text{bat}} - v_{rc} \tag{23}$$

$$\text{Charge (}i^* < 0\text{):} \quad V_{\text{bat}}(t) = E_0 - K_{\text{cap}}\frac{Q}{Q - it}\,it - K_{\text{pol}}\frac{Q}{it + 0.1 Q}\,i^* + A\,e^{-B\cdot it} - R_{\text{int}}\,i_{\text{bat}} - v_{rc} \tag{24}$$

where $Q$ is nominal Ampere-hour capacity ($Q = 1000\,E_{\text{bess,nom}} / V_{\text{bat,nom}}$), $it = \int i_{\text{bat}}\,dt$ is extracted charge ($\text{Ah}$), $i^*$ is the low-pass filtered current dynamics ($\tau_f \frac{di^*}{dt} + i^* = i_{\text{bat}}$), $K_{\text{cap}}$ ($\text{V/Ah}$) governs the low-SOC discharge knee, $K_{\text{pol}}$ ($\Omega$) governs dynamic polarization resistance, $A, B$ shape the upper exponential voltage knee, and $v_{rc}$ represents fast double-layer RC transient polarization:

$$\tau_{rc}\frac{dv_{rc}}{dt} + v_{rc} = R_{rc}\,i_{\text{bat}} \tag{25}$$

### 4.2 Coulomb Counting SOC Equation & Directional Efficiency
State of Charge ($\text{SOC} \in [0, 1]$) evolves via directional efficiency-corrected Coulomb counting:

$$\text{SOC}(t) = \text{SOC}(t_0) - \frac{1}{3600\,Q}\int_{t_0}^{t} \eta_{\text{dir}}(i_{\text{bat}})\, i_{\text{bat}}(\tau)\, d\tau, \qquad \eta_{\text{dir}} = \begin{cases} 1/\eta_d & i_{\text{bat}} > 0 \text{ (discharging)} \\ \eta_c & i_{\text{bat}} < 0 \text{ (charging)} \end{cases} \tag{26}$$

with symmetric DC efficiencies $\eta_c = \eta_d = \sqrt{0.92} = 95.92\%$ (`[SECONDARY DATA]`, synchronized to Module 3's `400.0 kWh / 200.0 kW` liquid-cooled LiFePO$_4$ rack with `92.0%` DC RTE and `97.0%` PCS efficiency $\implies$ **`86.56%` AC-to-AC RTE**). For high C-rate transient surges ($> 1.0\text{C}$ during sudden islanding step loads), an effective Peukert capacity derating $Q_{\text{eff}} = Q (I_{\text{nom}}/|i_{\text{bat}}|)^{k_p - 1}$ with $k_p \approx 1.02\text{–}1.04$ for LiFePO$_4$ is monitored by the BMS (negligible at `0.5C` continuous operation).

### 4.3 Bidirectional Buck-Boost Converter & Cascaded Dual-Loop PI Tuning
Interfacing the $512\text{ V}$ nominal LiFePO$_4$ pack to the $750\text{ V}$ DC bus via a half-bridge bidirectional Buck-Boost converter (Buck when charging $V_{dc} \to V_{\text{bat}}$, Boost when discharging $V_{\text{bat}} \to V_{dc}$):

$$L_{\text{bat}}\frac{di_{L,\text{bat}}}{dt} = v_{\text{bat}} - r_{L,\text{bat}}\,i_{L,\text{bat}} - (1 - d_{\text{bat}})\,v_{dc} \tag{27}$$

$$C_{dc}\frac{dv_{dc}}{dt} = (1 - d_{\text{bat}})\,i_{L,\text{bat}} + i_{\text{out},pv} + i_{\text{out},w} - i_{\text{vsc,dc}} \tag{28}$$

Inductance $L_{\text{bat}}$ is sized for $\le 12\%$ peak-to-peak current ripple at $f_{sw,\text{bat}} = 10\text{ kHz}$:

$$L_{\text{bat}} \ge \frac{V_{\text{bat,nom}}\left(1 - V_{\text{bat,nom}}/V_{\text{dc,nom}}\right)}{f_{sw,\text{bat}}\,\Delta I_{L,\text{bat}}} \tag{29}$$

**Dual-Loop PI Tuning Methodology `[PROPOSED DESIGN]`:**
- **Inner Current Loop ($G_{ci}(s) = K_{p,i} + K_{i,i}/s$):** Tuned via **Modulus Optimum** at crossover frequency $\omega_{ci} = 2\pi(800\text{ Hz}) \approx \omega_{sw}/12.5$, giving $K_{p,i} = L_{\text{bat}}\omega_{ci}/V_{dc}$ and $K_{i,i}$ cancelling the $L/R$ pole with fast disturbance rejection.
- **Outer DC-Bus Voltage Loop ($G_{cv}(s) = K_{p,v} + K_{i,v}/s$):** Active in Islanded Mode (M11) or DC-droop regulation; tuned via **Symmetrical Optimum** ($a_{so} = 3$, guaranteeing phase margin $\text{PM} = \arctan\!\left(\frac{a_{so}^2 - 1}{2 a_{so}}\right) \approx 53.1^\circ$) at bandwidth $\omega_{cv} = 2\pi(65\text{ Hz}) \ll \omega_{ci}$:

$$K_{p,v} = C_{dc}\,\omega_{cv}, \qquad K_{i,v} = \frac{K_{p,v}\,\omega_{cv}}{a_{so}} \tag{30}$$

### 4.4 Rigorous Engineering Justification of LiFePO$_4$ SOC Operating Limits
Rather than assuming arbitrary SOC bounds, a **tiered three-threshold LiFePO$_4$ SOC envelope** `[PROPOSED DESIGN]` is derived from electrochemistry, degradation physics, and five-star hotel resilience (illustrated in Figure 3):

1. **Upper Ceiling — $\text{SOC}_{\max} = 90\%$:** Above 90% SOC, LiFePO$_4$ exits its flat $3.28\text{–}3.33\text{ V/cell}$ two-phase plateau into a steep exponential upper voltage knee ($> 3.45\text{ V/cell}$, Fig. 3). Holding LiFePO$_4$ cells at 95–100% SOC under New Delhi summer ambient temperatures ($38\text{–}45^\circ\text{C}$ `[SECONDARY DATA]`) accelerates SEI layer growth, electrolyte oxidation, and calendar fading, while leaving zero regenerative headroom to absorb sudden cloud-edge solar spikes or islanding transitions. Capping at 90% avoids both.
2. **Grid-Connected Arbitrage Floor — $\text{SOC}_{\min,\text{arb}} = 20\%$:** Normal ToD peak-shaving and economic arbitrage stop discharging at 20% SOC (70% daily operating DoD). Literature cycle-life models for commercial LiFePO$_4$ cells indicate 70–75% DoD operation achieves **5,000–6,000+ cycles** to 80% State of Health (SoH) vs. ~3,000–3,500 cycles at 100% DoD, directly aligning with Module 3's battery lifetime assumptions.
3. **Emergency Islanding Floor — $\text{SOC}_{\min,\text{island}} = 15\%$ (5% Dedicated Resilience Reserve):** Below 15% SOC, LiFePO$_4$ enters its steep low-voltage knee where internal polarization resistance $K_{\text{pol}}Q/(Q-it)$ spikes sharply—risking an abrupt DC-bus undervoltage collapse if a hotel critical motor starts during islanding. Reserving the $[15\%, 20\%]$ band exclusively for emergency outage black-start ensures the hotel always retains an unencumbered critical-load bridge buffer even immediately after an evening ToD discharge cycle.
4. **C-Rate & Thermal Protection:** Continuous charging is limited to $\le 0.5\text{C}$ (CC-CV transition at $3.45\text{ V/cell}$), continuous discharging to $\le 0.5\text{C}\text{–}1.0\text{C}$ (with $1.5\text{C}$ 10-second transient islanding surge allowance), and BMS linear thermal derating activates above cell temperature $T_{\text{cell}} > 40^\circ\text{C}$ (hard shutdown at $55^\circ\text{C}$), requiring HVAC-cooled BESS enclosures in New Delhi.

---

## 5. Rooftop Swimming Pool Pumped Hydro Storage (Pool-PHS) Hydraulic-Electrical Dynamic Model

### 5.1 Reservoir Continuity & Variable Static Head Dynamics
The Leela Palace New Delhi features a publicly verified **11th-floor rooftop temperature-controlled infinity pool of $25.0\text{ m} \times 9.0\text{ m} \times 1.20\text{ m}$ depth ($A_{\text{pool}} = 225.0\text{ m}^2$, total static volume $270.0\text{ m}^3$)** `[VERIFIED SITE DATA]`/`[CALCULATED/SIMULATED RESULT]`. Because basin slope, structural slab live-load reserve, and basement balance-tank dimensions are non-public, the hydraulic storage envelope is synchronized 100% to **Module 2 Locked Case 1 (`PHS_Design_Calculations.csv`)**: overnight amenity drawdown $\Delta h_{\max} = 0.40\text{ m}$ (maintaining $d_{\min} = 0.80\text{ m}$), usable water volume $V_{\text{usable}} = 90.0\text{ m}^3$ ($\rho_w = 1000\text{ kg/m}^3 \Rightarrow 90,000\text{ kg}$), Basement B3 hygienic lower sump $V_{\text{sump}} = 120.0\text{ m}^3$ ($A_{\text{sump}} = 60.0\text{ m}^2$), nominal centroid-to-centroid static head $H_0 = 40.0\text{ m}$, DN150 SS 316L vertical riser ($D_{\text{pipe}} = 0.15\text{ m}$, $L_{\text{pipe}} = 55.0\text{ m}$, $Q = 20.0\text{ L/s}$, $v = 1.1318\text{ m/s}$, Colebrook-White $f_D = 0.01687$, $\sum K = 6.0 \Rightarrow h_{\text{loss}} = 0.7955\text{ m}$), and 15 kW AFE regenerative VFD (`11.328 kW` pump / `4.973 kW` PAT, `1.25 h` cycle, **`6.2157 kWh/cycle`**, **`43.90%` RTE**).

The upper pool active level $h_u(t) \in [0, \Delta h_{\max}]$ and lower basement sump level $h_l(t)$ obey mass conservation:

$$\frac{dh_u}{dt} = \frac{Q_{\text{pump}}(t) - Q_{\text{turb}}(t)}{A_{\text{pool}}}, \qquad \frac{dh_l}{dt} = \frac{Q_{\text{turb}}(t) - Q_{\text{pump}}(t)}{A_{\text{sump}}}, \qquad V_{\text{usable}} = A_{\text{pool}}\,\Delta h_{\max} \tag{31}$$

As water transfers between upper pool and lower sump, the instantaneous static head varies linearly around the mean static elevation difference $H_0$:

$$H_{\text{static}}(t) = H_0 + \left(h_u(t) - \frac{\Delta h_{\max}}{2}\right)\left(1 + \frac{A_{\text{pool}}}{A_{\text{sump}}}\right) \tag{32}$$

### 5.2 Darcy-Weisbach Friction, Minor Losses & Water-Hammer Surge Protection
For a closed sanitary penstock of length $L_{\text{pipe}}$, internal diameter $D_{\text{pipe}}$ (area $A_{\text{pipe}} = \pi D_{\text{pipe}}^2 / 4$, velocity $v = Q / A_{\text{pipe}} < 2.0\text{ m/s}$ erosion/noise cap), Darcy friction factor $f_D$, and summed minor loss coefficients $\sum K_i$ (bends, check valves, motorized isolation valves, entry/exit):

$$h_f(Q) = f_D\,\frac{L_{\text{pipe}}}{D_{\text{pipe}}}\,\frac{v^2}{2g}, \qquad h_m(Q) = \left(\sum K_i\right)\frac{v^2}{2g}, \qquad h_{\text{loss}}(Q) = h_f(Q) + h_m(Q) \tag{33}$$

$$H_{\text{pump}}(t) = H_{\text{static}}(t) + h_{\text{loss}}(Q_{\text{pump}}), \qquad H_{\text{turb}}(t) = H_{\text{static}}(t) - h_{\text{loss}}(Q_{\text{turb}}) \tag{34}$$

**Rigid-Water-Column Penstock Inertia & Water-Hammer Check:**
The hydraulic penstock momentum ODE is:

$$\frac{L_{\text{pipe}}}{g\,A_{\text{pipe}}}\frac{dQ}{dt} = H_{\text{machine}}(\omega, Q) - H_{\text{static}}(t) - h_{\text{loss}}(Q)\,\operatorname{sign}(Q) \tag{35}$$

Instantaneous valve slam in the SS 316L vertical riser ($a_w \approx 1100\text{ m/s}$) would induce a severe Joukowsky acoustic pressure surge $\Delta H_{\text{Jouk}} = \frac{a_w v}{g} \approx 126.9\text{ m}$ (`[CALCULATED/SIMULATED RESULT]`). Enforcing a mandatory VFD linear speed/flow ramp duration of **$T_{\text{vfd,ramp}} = 15.0\text{ s}$** `[PROPOSED DESIGN]` reduces inertial deceleration head to $\Delta H_{\text{ramp}} = \frac{L_{\text{pipe}}\,v}{g\,T_{\text{vfd,ramp}}} = 0.42\text{ m}$ (`[CALCULATED/SIMULATED RESULT]`), eliminating water hammer and guest-room acoustic pipe-bang inside the luxury hotel!

### 5.3 Pump, Pump-as-Turbine (PAT) & VFD Electrical Conversion Equations
Using centrifugal affinity laws at VFD rotational speed ratio $\bar{\omega} = \omega / \omega_{\text{rated}}$, head and flow scale as $Q \propto \bar{\omega}$ and $H \propto \bar{\omega}^2$, with quadratic $H$-$Q$ curves $H(\bar{\omega}, Q) = a_0\bar{\omega}^2 + a_1\bar{\omega}Q - a_2 Q^2$. Electrical terminal power at the 415 V AFE VFD (positive = generating, negative = pumping) and overall electrical round-trip efficiency are:

$$E_{\text{grav}} = \frac{\rho_w\, g\, V_{\text{usable}}\, H_0}{3.6 \times 10^6}\;[\text{kWh}] \tag{36}$$

$$P_{\text{pump,elec}}(t) = -\frac{\rho_w\, g\, Q_{\text{pump}}(t)\, H_{\text{pump}}(t)}{1000\,\eta_{\text{pump}}\,\eta_{\text{motor}}\,\eta_{\text{VFD}}}\;[\text{kW}] \tag{37}$$

$$P_{\text{turb,elec}}(t) = +\frac{\rho_w\, g\, Q_{\text{turb}}(t)\, H_{\text{turb}}(t)\,\eta_{\text{turb}}\,\eta_{\text{gen}}\,\eta_{\text{VFD}}}{1000}\;[\text{kW}] \tag{38}$$

$$\eta_{\text{RTE,PHS}} = \frac{\int P_{\text{turb,elec}}\,dt}{\int |P_{\text{pump,elec}}|\,dt} \approx \left(\eta_{\text{pump}}\eta_{\text{motor}}\eta_{\text{VFD}}\right)\left(\eta_{\text{turb}}\eta_{\text{gen}}\eta_{\text{VFD}}\right)\frac{H_0 - h_{\text{loss,t}}}{H_0 + h_{\text{loss,p}}} \tag{39}$$

### 5.4 Mode-Switching Hysteresis, Hotel Amenity Interlocks & Control Verdict
To protect hydraulic machinery and luxury hospitality operations, the Pool-PHS finite-state machine enforces four mandatory hardwired interlocks `[PROPOSED DESIGN]`:
1. **Anti-Hunting Minimum Run & Dwell Timers:** Minimum continuous run duration $T_{\text{min,run}} = 15\text{ min}$ and mandatory standstill dwell $T_{\text{min,dwell}} = 5\text{ min}$ between Pumping and PAT Generating states (preventing reverse-rotation shaft torque shock and motorized valve fatigue).
2. **Power & Level Deadbands:** Pumping engages only when surplus exceeds $P_{\text{pump,rated}} + 2\text{ kW}$, $\text{SOC} \ge 82\%$, and $h_u < 0.90\,\Delta h_{\max}$; PAT generation engages only when sustained peak deficit persists, $\text{SOC} \le 35\%$, and $h_u > 0.15\,\Delta h_{\max}$.
3. **Hotel Amenity & Skimmer-Prime Lockout:** Drawdown is locked out during active guest swimming hours (**`06:00–21:59 IST`**, restricting pool cycling strictly to overnight `22:00–05:59 IST` in exact alignment with Module 3 `CONS-02`) AND strictly capped at $\Delta h_{\max} = 0.40\text{ m}$ ($d_{\min} = 0.80\text{ m}$) so the rooftop infinity edge weir and recirculation skimmers never lose prime; level sensors enforce `LHH` overflow trip and `LLL` dry-run / cavitation ($\text{NPSH}_a > \text{NPSH}_r$) protection on both upper pool and lower sump.
4. **Sanitary Closed-Loop Water Quality Interlock:** Dedicated stainless/food-grade HDPE closed loop with mechanical shaft seals (zero lubricant ingress) interlocked with pool chlorination/UV filtration controller.

> **Honest Control Engineering Verdict on Pool-PHS:** Given the modest gravitational energy density of the verified 40 m rooftop pool (`9.8100 kWh` gravitational $\to$ only **`6.2157 kWh/cycle`** net electrical at **`43.90%` RTE**, equal to just **`0.0367%`** of daily hotel demand or `31.7 s` whole-hotel autonomy!) and its $15\text{ s}$ hydraulic ramp constraint, **Pool-PHS cannot perform fast frequency regulation, cloud-transient smoothing, or DC-bus voltage stabilization**. In the hierarchical EMS, LiFePO$_4$ BESS (`400 kWh / 200 kW`, `86.56%` AC RTE) exclusively governs millisecond-to-minute dynamics, while Pool-PHS functions strictly as a **slow, constrained, secondary/experimental architectural storage demonstration** (adding just `+0.03 h` to Tier-1 critical autonomy: `1.51 h -> 1.54 h`).

---

## 6. Three-Layer Hierarchical Energy Management System (EMS) & 12 Operating Modes

### 6.1 Three-Layer Control Hierarchy & Time-Scale Separation
Adapted from Guerrero et al. (2011) `[SECONDARY DATA]` to a commercial hotel hybrid AC/DC nanogrid `[PROPOSED DESIGN]`:

| Control Layer | Time Scale | Physical Location | Primary Mathematical Control Laws & Objectives |
| :--- | :--- | :--- | :--- |
| **Layer 1: Primary Control** | $0.1\text{ ms} - 100\text{ ms}$ ($10\text{ kHz}$ PWM) | Local DSPs on PV Boost, Wind Boost, BESS Buck-Boost, Interlinking VSC | Autonomous stability with zero communication dependency: MPPT tracking, inner $d$-$q$ & inductor current loops, DC-bus droop $V_{dc} = V_{dc,\text{nom}} - k_{d,\text{bat}}P_{\text{bat}}$; in Islanded Mode M11, VSC executes GFM droop $f = f_0 - m_p P_{\text{vsc}}$, $V = V_0 - n_q Q_{\text{vsc}}$ while BESS rigidly holds $V_{dc} = 750\text{ V}$. |
| **Layer 2: Secondary Control** | $100\text{ ms} - 60\text{ s}$ ($1\text{ kHz} / 10\text{ Hz}$) | Centralized Nanogrid EMS PLC/Controller | Eliminates primary voltage/frequency droop offsets ($f \to 50.00\text{ Hz}$, $V_{dc} \to 750.0\text{ V}$); enforces tiered SOC protection ($\text{SOC}_{\min,\text{island}}, \text{SOC}_{\min,\text{arb}}, \text{SOC}_{\max}$); dispatches Pool-PHS state machine with anti-hunting & amenity interlocks; executes islanding load-shedding (`Bus B`) and IEEE 1547 Table 5 resynchronization. |
| **Layer 3: Tertiary Control** | $15\text{ min} - 24\text{ h}$ | Hotel BMS / Economic Energy Optimizer | Tariff-aware economic dispatch using NDMC/DERC Commercial HT ToD schedule (`May–Sep`: Peak $+20\%$ `14:00–17:00` & `22:00–01:00` at ₹13.63/kWh; Off-Peak $-20\%$ `04:00–10:00` at ₹9.09/kWh; Normal ₹11.36/kWh `[SECONDARY DATA]`), monthly maximum-demand peak-shaving ceiling $P_{\text{grid,cap}}$ (minimizing ₹325/kVA/month demand charges), and DERC net-metering export cap. |

### 6.2 Justified Dispatch Priority Hierarchy
1. **Priority 1 — Direct Renewable Self-Consumption (`PV + Wind -> Hotel Load`):** Zero marginal cost and minimal conversion stages ($\sim 94.6\%$ net DC-to-AC path vs. round-trip storage losses).
2. **Priority 2 — LiFePO$_4$ BESS Fast Transient & Diurnal Arbitrage:** High RTE (`92.0%` DC / `86.56%` AC-to-AC), millisecond response, and scalable `400.0 kWh / 200.0 kW` capacity make BESS the primary active power buffer for cloud transients, NDMC peak-demand shaving (`1,119.83 -> 989.68 kW`), ToD arbitrage, and islanded black-start.
3. **Priority 3 — Pool-PHS Constrained Slow Buffer:** Engaged strictly after BESS exceeds $\text{SOC}_{\text{phs,chg}} = 82\%$ (surplus pumping) or drops below $\text{SOC}_{\text{phs,dis}} = 35\%$ under sustained peak deficit (PAT generation), subject to amenity lockout and anti-hunting timers, acknowledging its lower **`43.90%` electrical RTE** and tiny **`6.2157 kWh/cycle`** energy capacity.
4. **Priority 4 — Utility Grid Import / Net-Metered Export:** Utility grid supplies residual hotel deficit (capped at $P_{\text{grid,cap}}$ whenever storage has headroom) and absorbs residual RE surplus up to DERC net-metering cap (export credit ₹5.00/kWh `[SECONDARY DATA]`, far below ₹11.36/kWh retail offset—strongly justifying self-consumption and BESS storage ahead of export!).

### 6.3 Complete 12 Operating Modes Specification
The full structured decision matrix (trigger conditions, DC bus voltage bands, SOC/PHS states, converter actions, and priority ranks) is provided in [EMS_Decision_Table.csv](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/04_simulink_control_ems/EMS_Decision_Table.csv). The 12 modes are:
- **M01:** Normal Grid-Connected Balanced Operation
- **M02:** High Renewable Generation / Surplus Absorption
- **M03:** Low Renewable Generation / Moderate Deficit Support
- **M04:** Peak Demand Shaving & NDMC Summer ToD Peak Mitigation (`14–17h`, `22–01h`)
- **M05:** Battery Charging Priority (Solar Surplus or NDMC Off-Peak `04–10h` Pre-Charge)
- **M06:** Battery Discharging Priority (Cloud Transient / Evening Ramp)
- **M07:** Pool-PHS Pumping (Charging) Mode (BESS $\ge 82\%$, Amenity Clear, Dwell $\ge 5\text{ min}$)
- **M08:** Pool-PHS PAT Generating (Discharging) Mode (Peak Deficit, BESS $\le 35\%$, Amenity Clear)
- **M09:** Grid Import Dominant Mode (Night / Monsoon, BESS Protected at 20% Reserve Floor)
- **M10:** Grid Export Net-Metering Mode (High Midday Shoulder RE, Storage Full/Locked)
- **M11:** Unintentional / Planned Islanded Critical-Load Mode (`CB-PCC` Open, `Bus B` Shed, VSC in GFM $V/f$)
- **M12:** Grid Restoration & Bumpless Resynchronization Mode (IEEE 1547 Table 5 Sync + 300 s Ramp)

### 6.4 Active & Reactive Power Balance Equations Across All 12 Modes
With sign conventions $P_{\text{bat,dc}} > 0$ (discharging) / $< 0$ (charging), $P_{\text{phs,ac}} > 0$ (PAT generating) / $< 0$ (pumping), and $P_{\text{grid}} > 0$ (importing) / $< 0$ (exporting):

$$\text{Common DC Bus Balance:} \qquad P_{pv,\text{dc}} + P_{w,\text{dc}} + P_{\text{bat,dc}} = P_{\text{vsc,dc}} \tag{40}$$

$$\text{Interlinking VSC Coupling:} \qquad P_{\text{vsc,ac}} = \begin{cases} \eta_{\text{vsc}}\,P_{\text{vsc,dc}} & P_{\text{vsc,dc}} \ge 0 \text{ (inverter)} \\ P_{\text{vsc,dc}} / \eta_{\text{vsc}} & P_{\text{vsc,dc}} < 0 \text{ (rectifier)} \end{cases}, \qquad P_{\text{loss,vsc}} = |P_{\text{vsc,dc}} - P_{\text{vsc,ac}}| \tag{41}$$

$$\text{415 V AC Bus Active Balance:} \qquad P_{\text{vsc,ac}} + P_{\text{phs,ac}} + P_{\text{grid}} = P_{\text{load,crit}} + P_{\text{load,noncrit}} \tag{42}$$

$$\text{415 V AC Bus Reactive Balance:} \qquad Q_{\text{vsc}} + Q_{\text{phs}} + Q_{\text{grid}} = Q_{\text{load,crit}} + Q_{\text{load,noncrit}}, \qquad \sqrt{P_{\text{vsc,ac}}^2 + Q_{\text{vsc}}^2} \le S_{\text{vsc,rated}} \tag{43}$$

In Mode M11 (Islanded), $P_{\text{grid}} \equiv 0$, $Q_{\text{grid}} \equiv 0$, and $P_{\text{load,noncrit}} \equiv 0$ (`Bus B` shed), forcing exact autonomous balance $P_{\text{vsc,ac}} + P_{\text{phs,ac}} = P_{\text{load,crit}}$ and $Q_{\text{vsc}} = Q_{\text{load,crit}}$. Numerical verification across all 12 operating points is executed in `verify_control_models.py` (Section 10, Figure 5) confirming exact conservation residuals $< 10^{-12}\text{ kW/kVAR}$.

---

## 7. Hybrid Passive Islanding Detection (ROCOF + VUI) & IEEE Std 1547-2018 Compliance Analysis

### 7.1 Physical Operating Principle & Signal Conditioning
When the upstream NDMC utility feeder trips or opens at `CB-PCC`, the nanogrid loses its stiff infinite-bus voltage and frequency reference:
1. **Frequency Drift (ROCOF):** Any net active power mismatch $\Delta P = P_{\text{load,island}} - P_{\text{gen}}$ drives an immediate rate of change of PCC frequency inversely proportional to the island's equivalent virtual/rotational inertia constant $H_{\text{eq}}$:
   $$\text{ROCOF} = \frac{df}{dt} \approx -\frac{f_0}{2\,H_{\text{eq}}}\,\frac{\Delta P}{S_{\text{base}}} \tag{44}$$
2. **Voltage Unbalance Shift (VUI):** Commercial luxury hotels carry substantial single-phase asymmetric loads (254 guest rooms, corridor lighting, kitchen appliances, IT racks). While grid-connected, the low negative-sequence utility impedance $Z_{\text{grid},2}$ absorbs unbalanced phase currents with minimal PCC voltage unbalance ($\text{VUI}_{\text{grid}} \approx 0.5\text{–}1.2\%$, well below the $2.0\%$ IEC 61000-2-2 compatibility limit `[SECONDARY DATA]`). Upon islanding, unbalanced load currents flow solely through the much higher converter/local output negative-sequence impedance $Z_{\text{inv},2} \gg Z_{\text{grid},2}$, triggering an immediate step surge in negative-sequence voltage $|V_2|$ and $\Delta\text{VUI}$ (Jang & Kim, 2004; Menon & Nehrir, 2007 `[SECONDARY DATA]`).

**Front-End Signal Processing:** Three-phase PCC voltages $(v_a, v_b, v_c)$ are sampled at $f_s = 10\text{ kHz}$, passed through a 2nd-order Butterworth anti-aliasing low-pass filter ($f_c = 1\text{ kHz}$), and processed simultaneously by a **Decoupled Double Synchronous Reference Frame PLL (DDSRF-PLL)** (Rodríguez et al., 2007 `[SECONDARY DATA]`) to extract fundamental frequency $f(t)$ without double-frequency ($100\text{ Hz}$) ripple under unbalanced hotel loads, alongside 1-cycle ($20\text{ ms}$) DFT phasors $(\mathbf{V}_a, \mathbf{V}_b, \mathbf{V}_c)$.

### 7.2 Sliding-Window ROCOF & IEEE Std 1547-2018 Ride-Through Conflict
Sliding-window ROCOF is computed over moving window $T_w$:

$$\text{ROCOF}(t) = \frac{f(t) - f(t - T_w)}{T_w} \tag{45}$$

**CRITICAL REGULATORY CONFLICT (IEEE Std 1547-2018 Clause 6.5.2.5 `[SECONDARY DATA]`):**
Under IEEE Std 1547-2018 Clause 6.5.2.5, a DER **must NOT trip** (must ride through) during bulk-grid frequency excursions whose ROCOF (averaged over at least a $0.1\text{ s}$ moving window) remains within:
- **Category I:** $|\text{ROCOF}| \le 0.5\text{ Hz/s}$
- **Category II (Commercial C&I standard):** $|\text{ROCOF}| \le 2.0\text{ Hz/s}$
- **Category III (High-DER penetration):** $|\text{ROCOF}| \le 3.0\text{ Hz/s}$

Consequently, a naive standalone passive ROCOF relay set to $0.5\text{ Hz/s}$ or $1.0\text{ Hz/s}$ **directly violates IEEE 1547-2018 Category II and III ride-through mandates** and will nuisance-trip during bulk Indian Northern Grid generation-loss events!

### 7.3 Fortescue Symmetrical Components & Adaptive $\Delta\text{VUI}$
Using Fortescue's complex operator $a = e^{j 2\pi/3} = -0.5 + j\frac{\sqrt{3}}{2}$, instantaneous zero-, positive-, and negative-sequence PCC voltage phasors are:

$$\begin{bmatrix} \mathbf{V}_0 \\ \mathbf{V}_1 \\ \mathbf{V}_2 \end{bmatrix} = \frac{1}{3} \begin{bmatrix} 1 & 1 & 1 \\ 1 & a & a^2 \\ 1 & a^2 & a \end{bmatrix} \begin{bmatrix} \mathbf{V}_a \\ \mathbf{V}_b \\ \mathbf{V}_c \end{bmatrix} \tag{46}$$

$$\text{VUI}(t) = \frac{|\mathbf{V}_2(t)|}{|\mathbf{V}_1(t)|} \times 100\%, \qquad \overline{\text{VUI}}_{\text{ref}}(t) = \frac{1}{T_{\text{avg}}}\int_{t - T_{\text{avg}} - T_d}^{t - T_d} \text{VUI}(\tau)\,d\tau \tag{47}$$

$$\Delta\text{VUI}(t) = \text{VUI}(t) - \overline{\text{VUI}}_{\text{ref}}(t) \tag{48}$$

where $T_{\text{avg}} = 1.0\text{ s}$ is the pre-event moving-average baseline window and $T_d = 0.04\text{ s}$ freezes the reference just prior to disturbance onset. Using **relative step change $\Delta\text{VUI}(t)$** eliminates false trips from persistent ambient unbalance in the Delhi distribution feeder.

### 7.4 Multi-Tier Hybrid Decision Logic & Hotel False/Nuisance-Trip Analysis
To resolve the IEEE 1547-2018 ride-through conflict while dramatically shrinking the passive NDZ for realistic commercial hotel islands, a **Three-Tier Coordinated Protection Scheme** `[PROPOSED DESIGN]` is architected:

- **Tier 1 (High-Magnitude Fast ROCOF — Respects Ride-Through):**
  $$\left|\text{ROCOF}_{0.1\text{s}}\right| > \text{ROCOF}_{\text{T1}} \quad \text{sustained for } T_{\text{confirm}} = 80\text{ ms} \implies \textbf{TRIP}$$
  where $\text{ROCOF}_{\text{T1}} = 2.2\text{ Hz/s}$ for Category II (strictly above $2.0\text{ Hz/s}$ ride-through!) or $3.2\text{ Hz/s}$ for Category III (strictly above $3.0\text{ Hz/s}$).
- **Tier 2 (Cross-Confirmed Hybrid ROCOF AND $\Delta\text{VUI}$ with LVRT Fault Blocking):**
  $$\left(|\text{ROCOF}_{0.06\text{s}}| > 0.60\text{ Hz/s}\right) \;\wedge\; \left(\Delta\text{VUI} > 1.0\% \;\vee\; \text{VUI} > 2.5\%\right) \;\wedge\; \left(V_1 > 0.85\text{ p.u.}\right) \quad \text{for } 80\text{ ms} \implies \textbf{TRIP}$$
  *Why Tier 2 solves both problems:* Bulk-grid frequency ramps produce large ROCOF ($1.0\text{–}2.0\text{ Hz/s}$) but near-zero $\Delta\text{VUI}$ ($\approx 0\%$), so Tier 2 stays cleanly blocked and respects Cat II/III ride-through! Conversely, external single-line-to-ground (SLG) faults produce massive VUI ($>15\%$) but pull $V_1 < 0.85\text{ p.u.}$, engaging the **LVRT fault-blocking interlock** so the inverter does not trip illegally during IEEE 1547 low-voltage ride-through!
- **Tier 3 (Mandatory Standard Voltage/Frequency Backup + Active Alert Trigger):**
  Standard UV/OV (`0.88/1.10 p.u.`) and UF/OF (`47.5/52.0 Hz` CEA India; `49.0/51.0 Hz` local DISCOM option), PLUS a **Passive-Alert Flag** ($\Delta\text{VUI} > 1.0\%$ alone OR $|\text{ROCOF}| > 0.3\text{ Hz/s}$ alone) that arms a low-impact active perturbation backup (e.g., Sandia Frequency Shift [SFS] or brief 2% negative-sequence current pulse) when strict IEEE 1547.1 certification is required.

**Hotel-Specific False/Nuisance Trip Immunity Analysis** (quantified across 16 scenarios in [Islanding_Test_Scenarios.csv](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/04_simulink_control_ems/Islanding_Test_Scenarios.csv)):
1. *Centrifugal HVAC Chiller Starting (IS-13):* Three-phase balanced VFD/DOL motor inrush draws high lagging current, causing a brief symmetrical voltage dip ($V_1 \approx 0.91\text{ p.u.}$) while the stiff utility grid holds $|\text{ROCOF}| < 0.20\text{ Hz/s}$ and $\Delta\text{VUI} < 0.5\% \implies$ **NO TRIP**.
2. *APFC Capacitor Bank Switching (IS-14):* Induces $350\text{–}600\text{ Hz}$ transient ringing; completely attenuated by the $1\text{ kHz}$ Butterworth anti-aliasing LPF, DDSRF-PLL bandwidth ($22\text{ Hz}$), and $80\text{ ms}$ (4-cycle) persistence timer $\implies$ **NO TRIP**.
3. *External 11 kV SLG Asymmetric Fault (IS-15):* Causes $\text{VUI} \approx 18.5\%$, but $V_1 = 0.68\text{ p.u.} < 0.85\text{ p.u.}$ engages the LVRT fault blocker $\implies$ **NO TRIP** (preserves IEEE 1547 LVRT).
4. *Bulk-Grid Cat II Frequency Ramp $-1.8\text{ Hz/s}$ (IS-11):* Below Tier 1 ($2.2\text{ Hz/s}$) and $\Delta\text{VUI} \approx 0\% \implies$ **NO TRIP** (full Cat II compliance).
5. *Large Single-Phase Kitchen/Banquet Switching (IS-16):* Grid holds $|\text{ROCOF}| < 0.1\text{ Hz/s}$ and stiff utility limits $\Delta\text{VUI} < 1.0\% \implies$ **NO TRIP**.

### 7.5 Analytical Non-Detection Zone (NDZ) & Honest Passive Limitation Under Balanced RLC Islanding
Following Ye et al. (2004) `[SECONDARY DATA]`, for a local parallel RLC load tuned to resonant frequency $f_0 = 50\text{ Hz}$ with quality factor $Q_f = R\sqrt{C/L}$, the passive protection NDZ in the normalized mismatch plane $(\Delta P/P_{\text{inv}},\, \Delta Q/P_{\text{inv}})$ is bounded by:

$$\text{OV/UV NDZ:} \qquad \left(\frac{V_0}{V_{\max}}\right)^2 - 1 \le \frac{\Delta P}{P_{\text{inv}}} \le \left(\frac{V_0}{V_{\min}}\right)^2 - 1 \;\Longrightarrow\; [-17.36\%,\; +29.13\%] \tag{49}$$

$$\text{OF/UF NDZ:} \qquad Q_f\!\left[1 - \left(\frac{f_0}{f_{\min}}\right)^2\right] \le \frac{\Delta Q}{P_{\text{inv}}} \le Q_f\!\left[1 - \left(\frac{f_0}{f_{\max}}\right)^2\right] \tag{50}$$

For tight $[49.0, 51.0]\text{ Hz}$ limits, Eq. (50) yields $\Delta Q/P_{\text{inv}} \in [-4.12\%, +3.88\%]$ at $Q_f = 1.0$ (IS 16169 / IEC 62116) and widens to $[-10.31\%, +9.71\%]$ at $Q_f = 2.5$ (IEEE 1547.1-2020 Cat B stress test) `[CALCULATED/SIMULATED RESULT]`. Adding ROCOF bounds $\left|\Delta P / S_{\text{base}}\right| \le \frac{2 H_{\text{eq}}}{f_0}\text{ROCOF}_{\text{th}}$ (with $H_{\text{eq}} = 2.0\text{ s}$):
- **Cat II Standalone ROCOF ($2.2\text{ Hz/s}$):** Active-power NDZ is $\pm 17.6\%$ (still large!).
- **Hybrid Tier 2 (ROCOF $0.60\text{ Hz/s}$ + $\Delta\text{VUI} > 1.0\%$ under asymmetric hotel load):** Shrinks active-power NDZ by **72.7%**, down to **$\pm 4.8\%$**!

> **HONEST ENGINEERING LIMITATION (MANDATORY DISCLOSURE):**
> Under a **perfectly balanced 3-phase parallel RLC load** ($\Delta P = 0$, $\Delta Q = 0$, zero phase unbalance $\delta_Z = 0$, $Q_f = 1.0\text{–}2.5$ — Scenarios `IS-07` and `IS-08`), BOTH $\text{ROCOF} \to 0$ AND $\Delta\text{VUI} \to 0$! Therefore, **a purely passive ROCOF + VUI scheme CANNOT pass IEEE Std 1547.1-2020 or BIS IS 16169 / IEC 62116 unintentional islanding type-testing on its own!** Achieving full certification requires pairing this passive ROCOF+VUI primary detector with either: (i) an **active anti-islanding layer** (Sandia Frequency Shift / negative-sequence current injection enabled inside the passive alert zone or continuously in inverter firmware), or (ii) **Direct Transfer Trip (DTT)** signaling from the NDMC 11 kV substation feeder breaker.

### 7.6 Structured Detection Algorithm & Pseudocode
```text
ALGORITHM: Hybrid_ROCOF_VUI_Islanding_Detector (Executed every Ts_ctrl = 100 us; fs = 10 kHz)
INPUTS:    v_a, v_b, v_c (PCC instantaneous phase voltages), CB_PCC_status
CONFIG:    ROCOF_T1 = 2.2 Hz/s (Cat II) or 3.2 Hz/s (Cat III); ROCOF_T2 = 0.60 Hz/s;
           dVUI_T2 = 1.0%; VUI_abs = 2.5%; V1_block = 0.85 pu; T_confirm = 0.080 s
STATE:     f_buf[1000], vui_buf[10000], t_persist_T1 = 0, t_persist_T2 = 0, trip_latched = FALSE

1. [v_af, v_bf, v_cf] <- Butterworth_LPF_2ndOrder(v_a, v_b, v_c, fc = 1000 Hz)
2. [f_inst, V1_dq, V2_dq] <- DDSRF_PLL_and_1CycleDFT(v_af, v_bf, v_cf)
3. Update ring buffers f_buf, vui_buf; compute V1_pu = |V1_dq| / V_ph_pk_nom
4. VUI_inst <- (|V2_dq| / max(|V1_dq|, 1e-3)) * 100.0
5. VUI_ref  <- MovingAverage(vui_buf, window = [t - 1.04s, t - 0.04s])
6. dVUI     <- VUI_inst - VUI_ref
7. ROCOF_fast <- (f_inst - f_buf[t - 0.060s]) / 0.060   // 3-cycle fast transient slope
8. ROCOF_rt   <- (f_inst - f_buf[t - 0.100s]) / 0.100   // IEEE 1547 Cl. 6.5.2.5 >=0.1s window

9. // LVRT External Fault-Blocking Interlock
   fault_block <- (V1_pu < V1_block)

10. // Tier 1: High-Certainty ROCOF (strictly above IEEE 1547 Cat II/III ride-through)
    IF |ROCOF_rt| > ROCOF_T1 AND NOT fault_block THEN
        t_persist_T1 <- t_persist_T1 + Ts_ctrl
    ELSE
        t_persist_T1 <- 0
    END IF

11. // Tier 2: Cross-Confirmed Hybrid ROCOF + VUI (shrinks hotel unbalanced NDZ)
    IF (|ROCOF_fast| > ROCOF_T2) AND (dVUI > dVUI_T2 OR VUI_inst > VUI_abs) AND NOT fault_block THEN
        t_persist_T2 <- t_persist_T2 + Ts_ctrl
    ELSE
        t_persist_T2 <- 0
    END IF

12. // Tier 3: Standard OV/UV & OF/UF backup timers (IEEE 1547 Tables 12/13/18 & CEA 50 Hz)
    backup_trip <- Check_Standard_UV_OV_UF_OF_Timers(V1_pu, f_inst)

13. // Trip Decision & Mode M11 Transition
    IF (t_persist_T1 >= T_confirm) OR (t_persist_T2 >= T_confirm) OR backup_trip THEN
        trip_latched <- TRUE
        ISSUE: Open(CB_PCC), Open(CB_SHED_BusB), Switch_VSC(GFL_PQ -> GFM_Vf), Set_EMS_Mode(M11)
    ELSE IF (dVUI > dVUI_T2) OR (|ROCOF_fast| > 0.30) THEN
        ISSUE: Arm_Active_Backup_Perturbation() // Required for IEEE 1547.1 balanced RLC NDZ
    END IF
```

### 7.7 Rigorous IEEE Std 1547-2018 / 1547.1-2020 / CEA India Compliance Gap Analysis

| Regulatory Clause / Standard | Exact Standard Requirement `[SECONDARY DATA]` | Proposed Design Setting / Target `[PROPOSED DESIGN]` | Ride-Through Tension & Compliance Gap Assessment |
| :--- | :--- | :--- | :--- |
| **IEEE 1547-2018 Cl. 8.1** & **CEA India DG Regs** (Unintentional Islanding) | Cease to energize Area EPS within **$\le 2.0\text{ s}$** default (up to $5.0\text{ s}$ by mutual utility agreement under IEEE 1547-2018). | Target detection **$95\text{–}130\text{ ms}$** (outside NDZ) + $30\text{ ms}$ breaker opening = $125\text{–}160\text{ ms} \ll 2.0\text{ s}$. | **DO NOT claim compliance solely from $<100\text{ ms}$ target!** Compliance requires clearing $\le 2.0\text{ s}$ *everywhere*, including inside balanced RLC NDZ (see IEEE 1547.1 row below). |
| **IEEE 1547.1-2020** & **BIS IS 16169:2019 / IEC 62116** (Conformance Test) | Hardware/HIL type test using balanced parallel RLC load ($\Delta P \approx 0, \Delta Q \approx 0$) with $Q_f = 1.0 \pm 0.05$ (IS 16169) and up to $Q_f \le 2.5$ (IEEE 1547.1 Cat B); must clear $\le 2.0\text{ s}$. | Passive ROCOF+VUI clears unbalanced hotel islands rapidly, but is **blind** at $(\Delta P,\Delta Q,\delta_Z)=(0,0,0)$. | **GAP IDENTIFIED:** Purely passive ROCOF+VUI fails balanced RLC tests (`IS-07`, `IS-08`). Full certification requires active perturbation backup (SFS/AFD) or utility DTT **plus accredited hardware/PHIL laboratory type-testing** (simulation alone cannot certify compliance). |
| **IEEE 1547-2018 Cl. 6.5.2.5** (ROCOF Ride-Through) | Must ride through ROCOF (over $\ge 0.1\text{ s}$ window): **Cat I $\le 0.5\text{ Hz/s}$**, **Cat II $\le 2.0\text{ Hz/s}$**, **Cat III $\le 3.0\text{ Hz/s}$**. | Tier 1 set at **$2.2\text{ Hz/s}$ (Cat II)** or **$3.2\text{ Hz/s}$ (Cat III)**; Tier 2 AND-gated with $\Delta\text{VUI} > 1.0\%$. | **RESOLVED IN DESIGN:** Resolves the classic passive ROCOF vs. ride-through conflict (`IS-11`, `IS-12`), at the documented cost of a wider balanced-only passive NDZ ($\pm 17.6\%$). |
| **IEEE 1547-2018 Cl. 6.4** (Tables 12 & 13 VRT/Trip) | Cat II defaults: OV2 $1.20\text{ pu}$ ($0.16\text{ s}$), OV1 $1.10\text{ pu}$ ($2.0\text{ s}$), UV1 $0.70\text{ pu}$ ($10.0\text{ s}$), UV2 $0.45\text{ pu}$ ($0.16\text{ s}$). Cat III defaults: OV1 $1.10\text{ pu}$ ($13.0\text{ s}$), UV1 $0.88\text{ pu}$ ($21.0\text{ s}$), UV2 $0.50\text{ pu}$ ($2.0\text{ s}$). | LVRT fault blocker ($V_1 < 0.85\text{ pu}$) blocks VUI anti-islanding during external asymmetric faults (`IS-15`). | **ALIGNED:** Prevents illegal tripping during upstream 11 kV NDMC feeder faults; firmware timers must match regional DISCOM AHJ profile. |
| **IEEE 1547-2018 Cl. 6.5 Table 18** vs **CEA 50 Hz Grid** | IEEE 1547 (60 Hz base): OF2 $62.0\text{ Hz}$ ($0.16\text{ s}$), OF1 $61.2\text{ Hz}$ ($300\text{ s}$), UF1 $58.5\text{ Hz}$ ($300\text{ s}$), UF2 $56.5\text{ Hz}$ ($0.16\text{ s}$). **CEA India (50 Hz):** continuous operating band **$47.5\text{–}52.0\text{ Hz}$** (rated $49.5\text{–}50.5\text{ Hz}$). | Adapted to Indian 50 Hz grid using CEA $47.5\text{–}52.0\text{ Hz}$ envelope (with tighter local DISCOM anti-islanding window where permitted). | **JURISDICTIONAL NOTE:** IEEE 1547 is a 60 Hz North American standard; Indian deployment at Leela Palace is legally governed by **CEA Connectivity Regs & BIS IS 16169**, using IEEE 1547-2018 as international best-practice benchmark. |
| **IEEE 1547-2018 Cl. 4.10.4 Table 5** (Synchronization Limits) | By aggregate DER rating: **$0\text{–}500\text{ kVA}$**: $\Delta f \le 0.3\text{ Hz}, \Delta V \le 10\%, \Delta\theta \le 20^\circ$; **$>500\text{–}1500\text{ kVA}$**: $\Delta f \le 0.2\text{ Hz}, \Delta V \le 5\%, \Delta\theta \le 15^\circ$; **$>1500\text{ kVA}$**: $\Delta f \le 0.1\text{ Hz}, \Delta V \le 3\%, \Delta\theta \le 10^\circ$; LV voltage step $\le 5\%$. | Locked DS3 Aggregate AC DER = **`438.7 kVA`** (`208.7` PV + `15.0` Wind + `200.0` BESS + `15.0` PHS VFD) $\implies$ **`0–500 kVA` bracket** (`0.3 Hz / 10% / 20°`); internal design targets **$\Delta f \le 0.05\text{ Hz}, \Delta V \le 2\%, \Delta\theta \le 5^\circ$**. | **EXCEEDS ALL BRACKETS:** Internal targets beat even the strictest `>1500 kVA` Table 5 ceilings, ensuring bumpless paralleling ($<2\%$ hotel voltage flicker) even if PV canopy sensitivity later crosses `500 kVA`. |
| **IEEE 1547-2018 Cl. 4.10.3** vs **CEA India** (Enter Service) | IEEE 1547: **300 s** default observation delay (0–600 s) + **300 s** linear active-power ramp (1–1000 s). CEA India: **$\ge 60\text{ s}$** minimum grid-healthy wait. | Configurable timer defaulting to **300 s** (IEEE 1547 compliant; exceeds CEA 60 s minimum) + **300 s** soft ramp. | **ALIGNED:** Requires staged reconnection of `Bus B` chillers so hotel cold-load pickup does not spike NDMC maximum demand. |
| **IEEE 1547-2018 Cl. 7.3 Table 26** & **IEEE 519-2022** (Power Quality) | Total Rated-Current Distortion **$\text{TRD} \le 5.0\%$** of $I_{\text{rated}}$; odd harmonics $h<11 \le 4.0\%$, $11\le h<17 \le 2.0\%$, $17\le h<23 \le 1.5\%$, $23\le h<35 \le 0.6\%$, $35\le h<50 \le 0.3\%$. | LCL filter tuned to $f_{\text{res}} \approx 1.8\text{ kHz}$ ($10 f_g < f_{\text{res}} < 0.5 f_{sw}$) with passive/active damping. | **DESIGNED TO COMPLY:** Final certification requires Class-A IEC 61000-4-30 harmonic field measurement per CEA regulations. |

---

## 8. Grid Synchronization, Interlinking VSC Control & Bumpless Reconnection

### 8.1 Three-Phase VSC $d$-$q$ Vector Control & LCL Filter Design
In the synchronous $d$-$q$ frame aligned to the PCC positive-sequence voltage vector ($v_{gd} = V_{\text{ph,pk}}$, $v_{gq} = 0$), the decoupled inverter-side current dynamics and instantaneous active/reactive power are:

$$L_{\text{tot}}\frac{di_d}{dt} = -R_{\text{tot}} i_d + \omega_g L_{\text{tot}} i_q + v_{\text{inv},d} - v_{gd} \tag{51}$$

$$L_{\text{tot}}\frac{di_q}{dt} = -R_{\text{tot}} i_q - \omega_g L_{\text{tot}} i_d + v_{\text{inv},q} - v_{gq} \tag{52}$$

$$P_{\text{vsc}} = \frac{3}{2}\,v_{gd} i_d, \qquad Q_{\text{vsc}} = -\frac{3}{2}\,v_{gd} i_q \tag{53}$$

Feedforward decoupling terms ($-\omega_g L_{\text{tot}} i_q + v_{gd}$ and $+\omega_g L_{\text{tot}} i_d + v_{gq}$) linearize Eqs. (51)–(52) into two independent first-order plants controlled by identical PI current regulators ($K_{p,idq}, K_{i,idq}$).

**LCL Filter Sizing Equations** (Liserre et al., 2005 `[SECONDARY DATA]`):
With base impedance $Z_b = V_{LL,\text{rms}}^2 / S_{\text{vsc}}$, base capacitance $C_b = 1/(\omega_g Z_b)$, and rated peak phase current $I_{\text{pk}} = \sqrt{2}\,S_{\text{vsc}}/(\sqrt{3}\,V_{LL,\text{rms}})$:

$$L_1 = \frac{V_{\text{dc,nom}}}{6\, f_{sw,\text{vsc}}\, (0.15\, I_{\text{pk}})}, \qquad C_f = 0.035\, C_b \;(\le 5\%\text{ reactive power cap}), \qquad L_2 = 0.40\, L_1 \tag{54}$$

$$f_{\text{res}} = \frac{1}{2\pi}\sqrt{\frac{L_1 + L_2}{L_1 L_2 C_f}}, \qquad 10 f_g < f_{\text{res}} < 0.5 f_{sw,\text{vsc}}, \qquad R_d = \frac{1}{3\,\omega_{\text{res}}\,C_f} \tag{55}$$

### 8.2 DDSRF-PLL for Unbalanced Commercial Hotel Loads
Standard single-frame SRF-PLLs suffer $2\omega_g$ ($100\text{ Hz}$) phase oscillations whenever unbalanced hotel loads introduce negative-sequence voltage $\mathbf{V}_2$, corrupting both current injection THD and ROCOF estimation. The **Decoupled Double Synchronous Reference Frame PLL (DDSRF-PLL)** (Rodríguez et al., 2007 `[SECONDARY DATA]`) transforms PCC voltages into both $+\omega_g$ and $-\omega_g$ frames and applies cross-cancellation decoupling cells with first-order LPF ($\omega_f = \omega_g/\sqrt{2}$), extracting pure positive-sequence $v_{qd}^{+1}$ to drive the PLL loop filter:

$$\Delta\omega = \left(K_{p,\text{pll}} + \frac{K_{i,\text{pll}}}{s}\right) v_{qd}^{+1}, \qquad K_{p,\text{pll}} = \frac{2\zeta\omega_n}{V_{\text{ph,pk}}}, \qquad K_{i,\text{pll}} = \frac{\omega_n^2}{V_{\text{ph,pk}}} \tag{56}$$

Choosing $\zeta = 0.707$ and $\omega_n = 2\pi(22\text{ Hz})$ gives a settling time of $\sim 35\text{ ms}$ with $> 35\text{ dB}$ attenuation of $100\text{ Hz}$ negative-sequence cross-coupling.

### 8.3 Bumpless Mode Transfer (PQ $\leftrightarrow$ GFM $V/f$) & Enter-Service Reconnection
1. **Grid-Connected to Islanded (`M01–M10 -> M11`):** While in Grid-Following PQ mode, the GFM voltage-loop integrators continuously track the measured PCC voltage $(v_{gd}, v_{gq})$ and actual inverter current references $(i_{d,\text{ref}}, i_{q,\text{ref}})$ (*bumpless state tracking*). Upon islanding confirmation, `CB-PCC` and `CB-SHED` (`Bus B`) open, the VSC hands $V_{dc} = 750\text{ V}$ regulation to the BESS Buck-Boost outer voltage loop, and VSC switches instantaneously to GFM $V/f$ droop control ($f = 50.0 - m_p P_{\text{vsc}}$, $V = 415.0 - n_q Q_{\text{vsc}}$) with zero integrator step discontinuity.
2. **Islanded to Grid-Connected Resynchronization (`M11 -> M12 -> M01`):**
   - **Step A (Enter-Service Health Watch):** Utility-side voltage and frequency on the grid side of `CB-PCC` must remain continuously inside IEEE 1547-2018 Table 4 enter-service limits for **$300\text{ s}$** (default; configurable down to CEA $60\text{ s}$ minimum).
   - **Step B (Active Pre-Synchronization):** Secondary EMS injects small frequency/voltage bias commands $(\delta f_{\text{sync}}, \delta V_{\text{sync}})$ into the GFM VSC until $|\Delta f| \le 0.05\text{ Hz}$, $|\Delta V| \le 2.0\%$, and $|\Delta\theta| \le 5.0^\circ$ (strictly inside IEEE 1547-2018 Table 5 brackets!) hold continuously for $0.5\text{ s}$.
   - **Step C (Breaker Closure & Soft Power Ramp):** `CB-PCC` closes at zero-crossing phase alignment (causing $< 2\%$ voltage step, well below the $5\%$ LV Clause 4.10.4 cap); VSC transitions bumplessly back to GFL PQ/$V_{dc}$ mode, BESS returns to Secondary $P_{\text{bat,ref}}$ tracking, active power ramps linearly over $300\text{ s}$ (Clause 4.10.3), and `Bus B` hotel chillers reconnect sequentially in staggered stages.

---

## 9. MATLAB/Simulink Reproducible Implementation Blueprint, 15 Test Scenarios & 26 Plot Specifications

### 9.1 Simulink / Simscape Electrical Subsystem Hierarchy & Solver Guide
To execute full electromagnetic transient (EMT) switching or averaged simulations in MATLAB R2022b+ with **Simscape Electrical (Specialized Power Systems)**:
1. Execute `>> run('init_nanogrid_params.m');` to load all synchronized parameter structs (`sim_cfg`, `grid`, `dc_bus`, `pv`, `wind`, `bess`, `phs`, `vsc`, `ems`, `islanding`, `sync`).
2. Construct top-level model `LeelaPalace_HybridNanogrid.slx` with 8 modular subsystems:
   - `Sub1_PV_Boost_IncCond`: Simscape PV Array (`pv.N_series` $\times$ `pv.N_parallel`, Villalva $R_s, R_{sh}$) + IGBT Boost (`pv.L_boost_H`, `pv.C_in_F`, $10\text{ kHz}$ PWM) + MATLAB Function block executing IncCond (Eqs. 12–14).
   - `Sub2_Wind_PMSG_MPPT`: Aerodynamic Heier $C_p(\lambda,\beta)$ subsystem + Simscape PMSG (`wind.Rs_ohm`, `wind.Ld_H`, `wind.psi_f_Wb`) + 3-ph Rectifier + Boost + Optimum-Torque PI MPPT.
   - `Sub3_BESS_BuckBoost`: Simscape Li-Ion Battery (Tremblay–Dessaint Shepherd) + Bidirectional IGBT Half-Bridge (`bess.L_conv_H`) + Dual-Loop PI (`bess.Kp_i`, `bess.Ki_i`, `bess.Kp_v`, `bess.Ki_v`).
   - `Sub4_PoolPHS_Hydraulic_VFD`: Continuous-time Simulink Integrator subsystem for $h_u(t), h_l(t)$ (Eqs. 31–35), Darcy-Weisbach head-loss lookup, Stateflow anti-hunting/amenity interlock state machine, and 4-quadrant VFD-driven AC current/power source on 415 V AC bus.
   - `Sub5_Interlinking_VSC_LCL`: 3-phase 2-level SVPWM Universal Bridge + LCL Filter (`vsc.L1_H`, `vsc.Cf_F`, `vsc.L2_H`, `vsc.Rd_ohm`) + Bumpless GFL/GFM $d$-$q$ controller + DDSRF-PLL.
   - `Sub6_Hierarchical_EMS_Stateflow`: Stateflow 12-Mode supervisory chart (`M01`–`M12`) clocked at `sim_cfg.Ts_ems = 1 ms`, implementing NDMC ToD schedule, SOC limits, and Pool-PHS priority dispatch.
   - `Sub7_ROCOF_VUI_Islanding_Relay`: Anti-aliasing 2nd-order Butterworth filter, DDSRF-PLL + 1-cycle Fourier Fortescue block, sliding-window ROCOF, 1-s moving-average $\Delta\text{VUI}$, LVRT fault blocker, and persistence timers driving `CB-PCC` and `CB-SHED`.
   - `Sub8_Hotel_Loads_and_NDMC_Grid`: Three-phase Programmable Voltage Source (`415 V`, `50 Hz`, `grid.R_grid_ohm`, `grid.L_grid_H`), `CB-PCC`, `Bus A` Critical Load (with configurable phase unbalance), `CB-SHED`, and `Bus B` Non-Critical Chiller/Motor Load + IEEE 1547.1 Parallel RLC Test Bank.
3. **Solver Settings:** Use `powergui` Discrete Tustin/Backward-Euler at `Ts = 5e-6 s` for detailed PWM/THD switching verification (Scenarios T10, T13) and `Ts = 50e-6 s` with Averaged Value Converter models for multi-second/multi-minute EMS, PHS, and resynchronization tests (Scenarios T01–T09, T11–T12, T14–T15).

### 9.2 Complete Reproducible Protocol for All 15 MATLAB/Simulink Test Scenarios

| ID | Test Scenario | Initial Operating State | Applied Disturbance / Event Profile | Sim Horizon | Key Monitored Signals | Quantitative Acceptance Criteria |
| :---: | :--- | :--- | :--- | :---: | :--- | :--- |
| **T01** | **Solar Irradiance Step Response** | Mode M01/M05; $G=600\text{ W/m}^2$, $T_c=45^\circ\text{C}$, $\text{SOC}=60\%$ | Step $G: 600 \to 1000 \to 400\text{ W/m}^2$ at $t=0.5\text{ s}, 1.5\text{ s}$ | $2.5\text{ s}$ | $V_{pv}, I_{pv}, P_{pv}, d_{pv}, V_{dc}$ | IncCond tracks exact $P_{mpp}$ within $< 80\text{ ms}$; steady-state tracking eff $\ge 99.0\%$; $|\Delta V_{dc}| \le 3\%$ |
| **T02** | **Urban Wind Speed Gust Variation** | Mode M01; $v_w = 3.68\text{ m/s}$ (Delhi 42 m hub mean) | Ramp/gust $v_w: 3.68 \to 8.5 \to 12.0 \to 2.2\text{ m/s}$ | $15\text{ s}$ | $v_w, \omega_m, \lambda, C_p, P_w$ | Tracks $\lambda_{\text{opt,vawt}} \approx 3.2$ (Heier HAWT ref $8.10$) below $11\text{ m/s}$; clamps at `15 kW` at $12\text{ m/s}$; clean cut-out hysteresis below $2.3\text{ m/s}$ |
| **T03** | **Sudden Hotel Load Step** | Mode M03; $P_{\text{load}}=450\text{ kW}$, $\text{SOC}=65\%$ | $+200\text{ kW}$ HVAC/banquet step at $t=1.0\text{ s}$ | $3.0\text{ s}$ | $P_{\text{load}}, P_{\text{bat}}, P_{\text{grid}}, V_{dc}, f$ | BESS absorbs transient within $< 25\text{ ms}$; $V_{dc}$ recovers to $750 \pm 22.5\text{ V}$ within $100\text{ ms}$; zero grid breaker trip |
| **T04** | **Battery SOC Upper & Lower Boundary Enforcement** | Accelerated $Q$ scaling for Simulink speed: Sweep $\text{SOC}$ across $90\%$, $20\%$, $15\%$ | High surplus into $\text{SOC} \to 90\%$; peak discharge into $\text{SOC} \to 20\%$ (grid) & $15\%$ (island) | $20\text{ s}$ | $\text{SOC}, I_{\text{bat}}, V_{\text{bat}}, \text{EMS\_Mode}$ | Charging smoothly zeroes at $90\%$ (switches to PHS/Export); grid discharge stops at $20\%$ (Mode M09); island floor clamps at $15\%$ |
| **T05** | **Pool-PHS Charging (Pumping) Transition** | Mode M02; $\text{SOC}=83\%$, $h_u=0.05\text{ m}$, Amenity Clear | Sustained PV surplus $> 11.33 + 2\text{ kW}$ triggers Mode M07 | $60\text{ s}$ | $Q_{\text{pump}}, h_u, H_{\text{pump}}, P_{\text{phs}}, V_{dc}$ | 15 s VFD soft-ramp limits surge to $0.42\text{ m} \ll 126.9\text{ m}$ Joukowsky; steady pumping matches `11.328 kW` Eq. (37); no oscillation on $V_{dc}$ |
| **T06** | **Pool-PHS Discharging (PAT Generating) & Dwell Interlock** | Mode M04/M08; $\text{SOC}=33\%$, $h_u=0.35\text{ m}$, Peak ToD | Peak deficit triggers Mode M08 after $5\text{ min}$ dwell timer verification | $60\text{ s}$ | $Q_{\text{turb}}, h_u, H_{\text{turb}}, P_{\text{phs}}, \eta_{\text{RTE}}$ | Dwell timer blocks premature reversal; 15 s ramp to PAT generation; stops cleanly at $h_u = 0.0\text{ m}$ (`LLL` interlock) |
| **T07** | **Normal Grid-Connected 24h Compressed Cycle** | All 4 sources active; compressed NDMC Summer ToD profile | Compressed 24h sequence traversing M05 (Off-Peak) $\to$ M02 $\to$ M04 (Peak 14–17h) $\to$ M09 | $48\text{ s}$ ($2\text{ s/h}$) | All bus powers, $\text{SOC}, h_u, \text{Mode\_ID}$ | Smooth mode transitions with zero hunting; grid PF $\ge 0.98$; peak demand capped $\le P_{\text{grid,cap}}$ when storage available |
| **T08** | **Utility Grid Outage & Blackout Ride-Through** | Mode M03; $P_{\text{load}}=600\text{ kW}$ (Bus A + B), Grid exporting/importing | Upstream 11 kV NDMC feeder trips open at $t=0.5\text{ s}$ | $3.0\text{ s}$ | $V_{\text{pcc}}, f, \text{CB-PCC}, \text{CB-SHED}, V_{dc}$ | Island detected $< 130\text{ ms}$; `CB-PCC` & `CB-SHED` open; Critical Bus A survives uninterrupted |
| **T09** | **Seamless Islanding Mode Transition (GFL $\to$ GFM)** | Same as T08; focus on VSC internal $d$-$q$ states | Transition at $t_{\text{trip}}$ from PQ to GFM $V/f$ + BESS $V_{dc}$ master | $2.0\text{ s}$ | $v_{abc,\text{BusA}}, f_{\text{BusA}}, V_{dc}, i_{\text{vsc}}$ | Critical Bus A voltage transient stays within $[0.88, 1.10]\text{ p.u.}$ after $40\text{ ms}$; $f$ settles to $50.0 \pm 0.2\text{ Hz}$ |
| **T10** | **ROCOF + VUI Detection Matrix (Balanced, Unbalanced & Nuisance)** | Run batch matrix from `Islanding_Test_Scenarios.csv` (`IS-01`–`IS-16`) | Unbalanced islands, balanced RLC ($Q_f=1.0, 2.5$), Cat II RT ($-1.8\text{ Hz/s}$), chiller start, SLG fault | $1.5\text{ s}$ each | $\text{ROCOF}, \text{VUI}, \Delta\text{VUI}, V_1, \text{Trip}$ | 100% correct TRIP outside NDZ ($< 130\text{ ms} \ll 2.0\text{ s}$); 0% false trips on `IS-11`–`IS-16`; transparently logs passive NDZ on `IS-07`/`IS-08` |
| **T11** | **Grid Restoration & Bumpless Resynchronization** | Mode M11 Islanded ($f=49.9\text{ Hz}$, $\Delta\theta=35^\circ$) | Utility restored; observation delay (scaled) $\to$ active pre-sync $\to$ `CB-PCC` close | $5.0\text{ s}$ | $\Delta f, \Delta V, \Delta\theta, i_{\text{pcc}}, P_{\text{vsc}}$ | Closure occurs only inside $|\Delta f|\le 0.05\text{ Hz}, |\Delta V|\le 2\%, |\Delta\theta|\le 5^\circ$ (strictly within Table 5); voltage step $\le 2\%$ ($<5\%$ limit) |
| **T12** | **Unbalanced Commercial Hotel Load Operation** | Mode M01 & Mode M11 with 15% phase A/B/C load asymmetry | Asymmetric single-phase guest/kitchen step while grid-tied and while islanded | $3.0\text{ s}$ | $i_{abc}, v_{abc}, V_2/V_1, \text{DDSRF-PLL } f$ | DDSRF-PLL frequency ripple $< 0.02\text{ Hz}$; grid-tied VUI stays $< 2.0\%$ (IEC 61000-2-2); no nuisance islanding trip |
| **T13** | **Power Quality & Harmonic Distortion (THD / TRD)** | Mode M01 & M10 full-power switching model (`Ts = 5 us`) | 10-cycle FFT window at PCC (`100%`, `50%`, `25%` VSC loading) | $0.5\text{ s}$ | $i_{\text{pcc},abc}$ FFT spectrum, $v_{\text{pcc}}$ THD | Current $\text{TRD} < 5.0\%$ & every individual odd harmonic strictly below IEEE 1547-2018 Table 26 limits; voltage $\text{THD}_v < 3.0\%$ |
| **T14** | **DC Bus Stability Under Worst-Case Compound Disturbance** | Mode M02/M11; $V_{dc} = 750\text{ V}$ | Simultaneous 70% cloud drop + 100 kW Bus A step + islanding | $3.0\text{ s}$ | $V_{dc}, I_{\text{bat}}, I_{pv}, P_{\text{vsc}}$ | $V_{dc}$ stays strictly inside $[700, 800]\text{ V}$ droop envelope (zero `660/830 V` hardware trip); settles to $750 \pm 15\text{ V}$ in $< 150\text{ ms}$ |
| **T15** | **Global Multi-Bus Power Conservation Audit** | Representative snapshots across all 12 modes (`M01`–`M12`) | Evaluate $\sum P_{\text{gen}} - \sum P_{\text{load}} - P_{\text{loss}}$ continuously | All runs | DC & AC active/reactive residuals | Steady-state algebraic closure residual $< 0.1\%$ of rated power (exact $0.000\text{ kW}$ in analytical verification) |

### 9.3 Engineering Specification for All 26 Required Verification Plots
*(No MATLAB/Simulink waveforms are fabricated; this table specifies exact axes, expected physical physics, and pass criteria for Simulink reproduction alongside cross-references to our Python analytical verification figures `fig01`–`fig06`.)*

| Plot ID | Plot Title & Variables (Y-axis vs. X-axis) | Linked Test | Expected Physical Waveform Behavior | Quantitative Pass Criterion |
| :---: | :--- | :---: | :--- | :--- |
| **P01** | PV Array $I$-$V$ & $P$-$V$ Curves across Delhi $(G, T_c)$ *(Verified analytically in `fig01`)* | T01 | $I_{sc} \propto G$; $V_{oc}$ drops $-0.25\%/\text{K}$ ($P_{mp} -0.29\%/\text{K}$) at $65^\circ\text{C}$ Delhi peak | $P_{mpp}(65^\circ\text{C}) \approx 87.7\%$ of STC (`210.58 / 240.13 kW`) |
| **P02** | PV IncCond MPPT Power $P_{pv}(t)$ vs. Theoretical $P_{mpp}(t)$ *(Verified in `fig01`)* | T01 | Rapid variable-step climb with minimal steady-state oscillation | Tracking eff $\ge 99.0\%$, settle $< 80\text{ ms}$ |
| **P03** | PV Boost Duty Ratio $d_{pv}(t)$ & Inductor Current $i_{L,pv}(t)$ | T01 | $d_{pv}$ adjusts smoothly around $0.48\text{–}0.55$ ($9\text{S} \to 750\text{ V}$); ripple $\Delta I_L \le 8\%$ | CCM maintained; zero overshoot trip |
| **P04** | Wind Heier $C_p(\lambda, \beta)$ Curves *(Verified analytically in `fig02`)* | T02 | Peak $C_p = 0.4800$ at $\lambda=8.10, \beta=0^\circ$; monotonic decline for $\beta > 0^\circ$ | Matches Eq. (16) within $10^{-4}$ |
| **P05** | Wind PMSG Mechanical Speed $\omega_m(t)$, Torque $T_e(t)$, & Power $P_w(t)$ *(Locus in `fig02`)* | T02 | Rotor accelerates along $T_e = K_{\text{opt}}\omega_m^2$ with $J_w$ lag; clamps at $P_{\text{rated}}$ | Smooth tracking; zero cut-in chatter |
| **P06** | LiFePO$_4$ Shepherd Terminal Voltage vs. SOC *(Verified in `fig03`)* | T04 | Flat $510\text{–}540\text{ V}$ plateau ($20\text{–}85\%$); steep knees $<15\%$ and $>90\%$ | Validates tiered $15\%/20\%/90\%$ limits |
| **P07** | BESS Bidirectional Current $i_{\text{bat}}(t)$, Power $P_{\text{bat}}(t)$, & $\text{SOC}(t)$ | T03/T04 | Instantaneous ms current reversal on cloud/load steps; hard stop at $90\%/20\%/15\%$ | $\le 0.5\text{C}$ chg, $\le 1.0\text{C}$ dis, zero limit breach |
| **P08** | Pool-PHS Upper Level $h_u(t)$ & Lower Sump $h_l(t)$ *(Verified in `fig04`)* | T05/T06 | Linear fill/drain bounded strictly inside $[0, \Delta h_{\max}]$ with dwell flat-top | Zero overflow (`LHH`) or dry-run (`LLL`) |
| **P09** | Pool-PHS Static vs. Net Dynamic Heads $H_{\text{static}}, H_{\text{pump}}, H_{\text{turb}}$ | T05/T06 | $H_{\text{pump}} = H_{\text{static}} + h_{\text{loss}}$; $H_{\text{turb}} = H_{\text{static}} - h_{\text{loss}}$ | Matches Darcy-Weisbach Eq. (33) |
| **P10** | Pool-PHS Electrical Power $P_{\text{phs}}(t)$ & VFD Soft-Ramp *(Verified in `fig04`)* | T05/T06 | Smooth 15 s ramp into pumping ($<0$) and PAT gen ($>0$); asymmetric power ratio | RTE matches Eq. (39) within $0.5\%$ |
| **P11** | Common DC Bus Voltage $V_{dc}(t)$ under Irradiance & Load Steps | T01/T03/T14 | Brief dip/swell damped within $< 150\text{ ms}$ back to $750\text{ V}$ | Strictly within $[700, 800]\text{ V}$ ($\pm 3\%$ SS) |
| **P12** | 12-Mode Hierarchical EMS Active Power Dispatch Bar/Time Chart *(Verified in `fig05`)* | T07/T15 | Exact closure across all 12 modes; Bus B shed in M11; export in M10 | Max balance residual $< 0.1\%$ |
| **P13** | Hierarchical EMS Mode Index & NDMC ToD Tariff Signal vs. Time | T07 | Clean state transitions synchronized with May–Sep Peak (`14–17h`, `22–01h`) | Zero rapid mode chattering |
| **P14** | PCC 3-Phase Voltages $v_{abc,\text{pcc}}(t)$ & Currents $i_{abc,\text{pcc}}(t)$ During Outage | T08/T09 | Grid current zeroes at `CB-PCC` opening; Bus A voltage cleanly sustained by GFM VSC | Continuity of Critical Bus A $< 40\text{ ms}$ transient |
| **P15** | Critical Bus A vs. Shed Bus B Active Powers $P_{\text{BusA}}, P_{\text{BusB}}$ | T08/T09 | `Bus B` drops cleanly to $0\text{ kW}$ upon island confirmation; `Bus A` stays constant | Shedding latency $\le 60\text{ ms}$ post-detect |
| **P16** | PCC Frequency $f(t)$ & Sliding-Window $\text{ROCOF}(t)$ During Unbalanced Islanding *(Verified in `fig06`)* | T10 | Sharp frequency ramp crossing Tier 2 ($0.6\text{ Hz/s}$) or Tier 1 ($2.2\text{ Hz/s}$) | Clears in $95\text{–}130\text{ ms} \ll 2.0\text{ s}$ |
| **P17** | Symmetrical Components $|V_1|, |V_2|$ & Adaptive $\Delta\text{VUI}(t)$ *(Verified in `fig06`)* | T10 | Step jump in $|V_2|$ and $\Delta\text{VUI} > 1.0\%$ immediately on asymmetric hotel islanding | Clean separation from ambient $0.8\%$ VUI |
| **P18** | Analytical Passive Non-Detection Zone (NDZ) in $\Delta P - \Delta Q$ Plane *(Verified in `fig06`)* | T10 | Nested NDZ boxes: UV/OV+UF/OF ($Q_f=2.5, 1.0$) $\supset$ Cat II ROCOF $\supset$ Hybrid ROCOF+VUI | Explicitly shows balanced $(0,0)$ NDZ gap |
| **P19** | Nuisance-Trip Immunity: Bulk-Grid Cat II Ride-Through (`IS-11`) *(Verified in `fig06`)* | T10 | $|\text{ROCOF}|=1.8\text{ Hz/s}$ rides through cleanly because $< 2.2\text{ Hz/s}$ and $\Delta\text{VUI}\approx 0\%$ | Zero trip (100% IEEE 1547 Cl. 6.5.2.5) |
| **P20** | Nuisance-Trip Immunity: Chiller Start (`IS-13`) & External SLG Fault (`IS-15`) | T10 | Chiller shows symmetrical dip & low ROCOF; SLG fault blocked by $V_1 < 0.85\text{ pu}$ LVRT | Zero false islanding trip |
| **P21** | Balanced RLC Islanding Stress Test (`IS-07` $Q_f=1.0$, `IS-08` $Q_f=2.5$) *(Verified in `fig06`)* | T10 | Demonstrates passive blindness vs. active SFS backup clearing $< 2.0\text{ s}$ | Honest NDZ proof + active backup clearing |
| **P22** | DDSRF-PLL Phase Error $\Delta\theta(t)$ & Frequency Tracking Under 15% Unbalance | T12 | Zero $100\text{ Hz}$ double-frequency ripple in extracted positive sequence | Steady frequency ripple $< 0.02\text{ Hz}$ |
| **P23** | Grid Resynchronization Window Trajectory $(\Delta f, \Delta V, \Delta\theta)$ Before `CB-PCC` Close | T11 | Pre-sync drives all three metrics inside tight internal target box before closure | Strictly within IEEE 1547 Table 5 limits |
| **P24** | Bumpless Mode Transfer VSC $i_d, i_q$ & Soft Active-Power Ramp Post-Reconnection | T11 | Zero current spike at `CB-PCC` closure; smooth linear ramp up | Inrush $< 1.2 I_{\text{rated}}$; $\Delta V_{\text{pcc}} \le 2\%$ |
| **P25** | PCC Current Harmonic Spectrum (FFT up to 50th Harmonic) vs. IEEE 1547 Table 26 | T13 | LCL filter suppresses $10\text{ kHz}$ switching sidebands and low-order odd harmonics | $\text{TRD} < 5.0\%$; all odd orders pass Table 26 |
| **P26** | Global DC-Bus & AC-Bus Active/Reactive Power Conservation Residual vs. Time | T15 | Conservation error flat at zero across every transient & steady state | Residual $< 0.1\%$ continuous |

---

## 10. Python Analytical & Numerical Verification Results

> **TRANSPARENCY BANNER:** All numerical results and figures below were generated by running the zero-dependency Python 3 analytical/ODE verification script [verify_control_models.py](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/04_simulink_control_ems/verify_control_models.py). They verify the exact mathematical self-consistency of Eqs. (1)–(56) and are **NOT** MATLAB/Simulink switching waveforms.

### 10.1 Verified Numerical Summary *(100% Locked & Synchronized to Modules 1, 2, and 3)*

| Verification Domain | Verified Key Analytical / Numerical Outputs `[CALCULATED/SIMULATED RESULT]` | Verification Figure (PNG & SVG) | Status |
| :--- | :--- | :--- | :---: |
| **1. DC Bus & VSC LCL** | $V_{\text{dc,min,SPWM}} = 677.69\text{ V}$; $V_{\text{dc,nom}} = 750\text{ V}$ ($m_{\text{sv,swell}} = 0.861$); $S_{\text{vsc}} = 425\text{ kVA}$; LCL $f_{\text{res}} = 1798.8\text{ Hz} \in (500, 5000)\text{ Hz}$; Agg DER $= 438.7\text{ kVA}$ (`0–500 kVA` Table 5) | *Audited in `MATLAB_Simulink_Parameters.csv`* | **PASS** |
| **2. DS3 PV & IncCond MPPT** | `414 × 580 Wp` JKM580N-72HL4 (`9S × 46P`): Villalva fit $R_s = 0.1300\text{ }\Omega$, $R_{sh} = 3469.9\text{ }\Omega$; STC `240.13 kWp` $\to$ Delhi $65^\circ\text{C}$ `210.58 kW`; $V_{mp} = 390.15\text{ V}$, $D = 0.480$; $L_{pv} = 0.380\text{ mH}$, $C_{pv} = 315.5\text{ }\mu\text{F}$; IncCond eff $= 100.00\%$ | [fig01_pv_inccond_mppt_verification.png](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/04_simulink_control_ems/figures/fig01_pv_inccond_mppt_verification.png) | **PASS** |
| **3. Wind Heier $C_p$ & DS3 VAWT** | Canonical Heier $C_{p,\max} = 0.4800$ at $\lambda_{\text{opt}} = 8.10$; DS3 `3 × 5 kW Aeolos-V` VAWT ($A = 23.40\text{ m}^2$, urban derated $0.75 \to C_{p,\text{eff}} = 0.255$); Delhi 42 m mean (`3.68 m/s`) output $= 0.484\text{ kW} / 15\text{ kW}$ | [fig02_wind_cp_pmsg_verification.png](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/04_simulink_control_ems/figures/fig02_wind_cp_pmsg_verification.png) | **PASS** |
| **4. DS3 LiFePO$_4$ BESS & PI** | `400.0 kWh / 200.0 kW` (`Q = 781.25 Ah @ 512 V`); Locked `15–90%` DoD = `300.0 kWh` DC (`280 kWh` arbitrage `20–90%` + `20 kWh` reserve `15–20%`); DC RTE `92.0%` $\to$ AC RTE **`86.56%`**; Tier-1 `185 kW` autonomy **`1.51 h`** DS1 / **`1.54 h`** DS3 (exact Mod 3!); $L_{\text{bat}} = 0.347\text{ mH}$ | [fig03_bess_shepherd_soc_verification.png](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/04_simulink_control_ems/figures/fig03_bess_shepherd_soc_verification.png) | **PASS** |
| **5. Locked Pool-PHS Case 1 ODE** | `25 × 9 × 1.2 m` (`270 m³`), $\Delta h = 0.40\text{ m} \to V = 90.0\text{ m}^3$, $H = 40.0\text{ m}$, $h_{\text{loss}} = 0.7955\text{ m}$, $E_{\text{grav}} = 9.8100\text{ kWh}$, $E_{\text{out}} = 6.2157\text{ kWh}$ (ODE `6.2158`), $P_{\text{pump}} = 11.328\text{ kW}$, $P_{\text{turb}} = 4.973\text{ kW}$, RTE = **`43.90%`** (ODE **`43.90%`**; exact Mod 2 & 3!) | [fig04_pool_phs_hydraulic_dynamics.png](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/04_simulink_control_ems/figures/fig04_pool_phs_hydraulic_dynamics.png) | **PASS** |
| **6. 12-Mode EMS Power Balance** | Exact conservation across M01–M12: $\max|\text{DC Res}| = 0.0\text{ kW}$, $\max|\text{AC Res}| = 0.0\text{ kW}$, $\max|\text{Q Res}| = 0.0\text{ kVAR}$; M04 shaves exact `1,119.83 kW` peak to `842.29 kW` ($< 989.68\text{ kW}$ DS3 cap) | [fig05_ems_12mode_power_balance.png](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/04_simulink_control_ems/figures/fig05_ems_12mode_power_balance.png) | **PASS** |
| **7. ROCOF + VUI & NDZ** | Balanced VUI $= 0.0000\%$; Unbalanced Hotel VUI $= 2.16\%$; Cat II ROCOF NDZ $= \pm 17.6\% \to$ Hybrid Tier 2 Unbalanced NDZ $= \pm 4.8\%$ (72.7% reduction); balanced RLC NDZ gap proven | [fig06_islanding_ndz_rocof_vui.png](file:///Users/akshat/Desktop/toggle-wars/leela-palace-nanogrid-study/04_simulink_control_ems/figures/fig06_islanding_ndz_rocof_vui.png) | **PASS** |

### 10.2 Verified 12-Mode Hierarchical EMS Operating Points (`DS3 Locked`, `[CALCULATED/SIMULATED RESULT]`)

| Mode | Mode Name | $P_{pv}$ (kW) | $P_w$ (kW) | $P_{\text{bat,dc}}$ (kW) | $P_{\text{vsc,ac}}$ (kW) | $P_{\text{phs,ac}}$ (kW) | $P_{\text{grid}}$ (kW) | $P_{\text{load}}$ (kW) | $Q_{\text{vsc}}$ (kVAR) | $Q_{\text{grid}}$ (kVAR) | Max Residual |
| :---: | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **M01** | Normal Balanced | 190.0 | 2.0 | 0.0 | 186.2 | 0.000 | 13.76 | 200.00 | 29.8 | 55.4 | $0.00$ |
| **M02** | High RE Surplus | 232.0 | 6.0 | -47.3 | 185.0 | 0.000 | 0.02 | 185.00 | 27.6 | 51.2 | $0.00$ |
| **M03** | Low RE Deficit | 65.0 | 1.5 | 80.0 | 142.1 | 0.000 | 462.89 | 605.00 | 90.2 | 167.5 | $0.00$ |
| **M04** | Peak Shaving ToD | 85.0 | 1.0 | 195.0 | 272.6 | 4.973 | 842.29 | 1119.83 | 167.0 | 310.1 | $0.00$ |
| **M05** | BESS Charge Priority | 210.0 | 4.0 | -140.0 | 71.8 | 0.000 | 368.22 | 440.00 | 65.6 | 121.8 | $0.00$ |
| **M06** | BESS Discharge Priority | 110.0 | 1.5 | 175.0 | 277.9 | 0.000 | 428.10 | 706.00 | 105.3 | 195.5 | $0.00$ |
| **M07** | Pool-PHS Pumping | 235.0 | 6.0 | -35.0 | 199.8 | -11.328 | -3.49 | 185.00 | 27.6 | 51.2 | $0.00$ |
| **M08** | Pool-PHS Generating | 80.0 | 1.5 | 160.0 | 234.2 | 4.973 | 525.77 | 765.00 | 114.1 | 211.8 | $0.00$ |
| **M09** | Grid Import Dominant | 0.0 | 0.6 | 0.0 | 0.6 | 0.000 | 484.42 | 485.00 | 72.3 | 134.3 | $0.00$ |
| **M10** | Grid Export Net-Metering | 235.0 | 8.0 | 0.0 | 235.7 | 0.000 | -50.71 | 185.00 | 27.6 | 51.2 | $0.00$ |
| **M11** | Islanded Critical Bus A | 95.0 | 1.2 | 94.5 | 185.0 | 0.000 | 0.00 | 185.00 | 78.8 | 0.0 | $0.00$ |
| **M12** | Grid Resync Ramp | 125.0 | 1.5 | 60.0 | 180.9 | 0.000 | 154.09 | 335.00 | 50.0 | 92.8 | $0.00$ |

---

## 11. Verified Standards & Technical Literature References

1. **IEEE Std 1547-2018**, *IEEE Standard for Interconnection and Interoperability of Distributed Energy Resources with Associated Electric Power Systems Interfaces*, IEEE, April 2018. DOI: [10.1109/IEEESTD.2018.8332112](https://doi.org/10.1109/IEEESTD.2018.8332112)
2. **IEEE Std 1547.1-2020**, *IEEE Standard Conformance Test Procedures for Equipment Interconnecting Distributed Energy Resources with Electric Power Systems and Associated Interfaces*, IEEE, May 2020. DOI: [10.1109/IEEESTD.2020.9097534](https://doi.org/10.1109/IEEESTD.2020.9097534)
3. **IEEE Std 519-2022**, *IEEE Standard for Harmonic Control in Electric Power Systems*, IEEE, August 2022.
4. **Central Electricity Authority (CEA), India**, *Technical Standards for Connectivity of the Distributed Generation Resources Regulations, 2013 & Amendment 2019* (2.0 s anti-islanding, 47.5–52.0 Hz operating band, IEEE 519 harmonic limits); harmonized with **BIS IS 16169:2019 / IEC 62116** ($Q_f = 1.0 \pm 0.05$ anti-islanding test procedure).
5. **IEC 61000-2-2**, *Electromagnetic Compatibility (EMC) — Compatibility Levels for Low-Frequency Conducted Disturbances and Signalling in Public Low-Voltage Power Supply Systems* (2% long-term voltage unbalance compatibility level).
6. M. G. Villalva, J. R. Gazoli, and E. Ruppert Filho, "Comprehensive Approach to Modeling and Simulation of Photovoltaic Arrays," *IEEE Transactions on Power Electronics*, vol. 24, no. 5, pp. 1198–1208, May 2009. DOI: [10.1109/TPEL.2009.2013862](https://doi.org/10.1109/TPEL.2009.2013862)
7. K. H. Hussein, I. Muta, T. Hoshino, and M. Osakada, "Maximum photovoltaic power tracking: an algorithm for rapidly changing atmospheric conditions," *IEE Proceedings — Generation, Transmission and Distribution*, vol. 142, no. 1, pp. 59–64, Jan. 1995. DOI: [10.1049/ip-gtd:19951577](https://doi.org/10.1049/ip-gtd:19951577)
8. S. Heier, *Grid Integration of Wind Energy Conversion Systems*, John Wiley & Sons (standard Simulink $C_p(\lambda,\beta)$ parameterization).
9. O. Tremblay and L.-A. Dessaint, "Experimental Validation of a Battery Dynamic Model for EV Applications," *World Electric Vehicle Journal*, vol. 3, no. 2, pp. 289–298, 2009. DOI: [10.3390/wevj3020289](https://doi.org/10.3390/wevj3020289)
10. J. M. Guerrero, J. C. Vasquez, J. Matas, L. García de Vicuña, and M. Castilla, "Hierarchical Control of Droop-Controlled AC and DC Microgrids—A General Approach Toward Standardization," *IEEE Transactions on Industrial Electronics*, vol. 58, no. 1, pp. 158–172, Jan. 2011. DOI: [10.1109/TIE.2010.2066534](https://doi.org/10.1109/TIE.2010.2066534)
11. P. Rodríguez, J. Pou, J. Bergas, J. I. Candela, R. P. Burgos, and D. Boroyevich, "Decoupled Double Synchronous Reference Frame PLL for Power Converters Control," *IEEE Transactions on Power Electronics*, vol. 22, no. 2, pp. 584–592, March 2007. DOI: [10.1109/TPEL.2006.890000](https://doi.org/10.1109/TPEL.2006.890000)
12. M. Liserre, F. Blaabjerg, and S. Hansen, "Design and Control of an LCL-Filter-Based Three-Phase Active Rectifier," *IEEE Transactions on Industry Applications*, vol. 41, no. 5, pp. 1281–1291, Sept.–Oct. 2005. DOI: [10.1109/TIA.2005.853373](https://doi.org/10.1109/TIA.2005.853373)
13. S. I. Jang and K. H. Kim, "An Islanding Detection Method for Distributed Generations Using Voltage Unbalance and Total Harmonic Distortion of Current," *IEEE Transactions on Power Delivery*, vol. 19, no. 2, pp. 745–752, April 2004. DOI: [10.1109/TPWRD.2003.822964](https://doi.org/10.1109/TPWRD.2003.822964)
14. V. Menon and M. H. Nehrir, "A Hybrid Islanding Detection Technique Using Voltage Unbalance and Frequency Set Point," *IEEE Transactions on Power Systems*, vol. 22, no. 1, pp. 442–448, Feb. 2007. DOI: [10.1109/TPWRS.2006.887892](https://doi.org/10.1109/TPWRS.2006.887892)
15. Z. Ye, A. Kolwalkar, Y. Zhang, P. Du, and R. Walling, "Evaluation of Anti-Islanding Schemes Based on Nondetection Zone Concept," *IEEE Transactions on Power Electronics*, vol. 19, no. 5, pp. 1171–1176, Sept. 2004. DOI: [10.1109/TPEL.2004.833436](https://doi.org/10.1109/TPEL.2004.833436)
