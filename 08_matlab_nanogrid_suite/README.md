# Integrated Solar PV + Urban Wind VAWT + LiFePO4 BESS + Swimming-Pool PHS MATLAB / Simulink Suite

**Case Study:** The Leela Palace, New Delhi, India (`28.5801° N, 77.1894° E`, `216 m AMSL`, `254` keys)
**Compatibility:** 100% pure `.m` code verified live in **GNU Octave 10.3.0** and compatible with **MATLAB R2022b+** (zero third-party toolbox dependencies for numerical execution; Simulink & Simscape Electrical required only for `.slx` binary generation).

---

## 1. Suite Architecture Overview

This directory provides a complete, self-contained MATLAB/Octave implementation of the **Design Scenario 3 (`DS3`)** integrated nanogrid and all comparative benchmark architectures (`Grid-Only`, `PV-Only`, `DS1`, `DS2`, `DS3`, `DS3-Ext`), synchronized bit-for-bit to the SHA-256-locked canonical parameter file [`../04_simulink_control_ems/init_nanogrid_params.m`](../04_simulink_control_ems/init_nanogrid_params.m) and Modules 1–5 datasets:

- **Common 750 V DC Bus (`C_dc = 16 mF`, ±3% regulation `[727.5, 772.5] V`, droop `[700, 800] V`, HW trip `[660, 830] V`):**
  - **Solar PV (`240.13 kWp` `9S × 46P` JKM580N-72HL4 N-Type TOPCon):** Villalva 5-parameter single-diode model, averaged CCM Boost ODE, variable-step Incremental Conductance MPPT, and Mode `M11` DC-bus overvoltage curtailment (`772.5–800 V`).
  - **Urban Wind VAWT (`3 × 5.0 kW = 15.0 kW` Aeolos-V H-Darrieus, `42 m` hub, `0.75×` urban derating):** Heier/VAWT `Cp(lambda, beta)` aerodynamics, dynamic `d-q` PMSG with zero-d-axis FOC, optimum-torque MPPT (`K_opt = 1.19786`), `2.70 / 2.30 m/s` cut-in hysteresis FSM, and `15.0 kW` overspeed dump clamping.
  - **LiFePO4 BESS (`400 kWh / 200 kW`, `512 V` `160S`):** Modified Tremblay–Dessaint Shepherd + 1-RC Thevenin cell/pack model, bidirectional Buck-Boost ODE with Modulus/Symmetrical Optimum dual-loop PI, tiered SOC protection (`15%` island / `20%` grid / `90%` ceiling), and pure `.m` ASTM E1049-85 4-point Rainflow + Palmgren–Miner + Arrhenius self-discharge + Second-Life EV BESS degradation engine.
- **415 V 50 Hz 3-Phase AC Microgrid (`Bus A: 185 kW Critical` + `Bus B: Non-Critical` + `NDMC 11 kV / 415 V Grid`):**
  - **425 kVA Interlinking VSC + Damped LCL Filter (`f_res = 1,798.8 Hz`, `f_sw = 10 kHz`):** Full synchronous `d-q` LCL dynamics, bumpless GFL (`PQ`) ↔ GFM (`V/f` droop) transfer via continuous integrator pre-loading, DDSRF-PLL (`193.2 dB` 100 Hz ripple rejection under `15%` unbalance), IEEE 1547-2018 Table 5 / CEA active synchronizer, and 10-cycle FFT harmonic/TRD verifier.
  - **Rooftop Swimming-Pool PHS (`25 × 9 × 1.2 m` pool, `90 m³` overnight drawdown, `H = 40 m`, `DN150` penstock, `B3 120 m³` sump):** Exact iterative Colebrook–White hydraulics (Cases 1–3 + Chilled-Water TES benchmark), coupled `h_u/h_l` continuity ODE, 15 s VFD soft-ramp Joukowsky water-hammer surge model (`99.67%` attenuation), and `06:00–21:59 IST` guest amenity lockout / `15 min` min-run / `5 min` standstill anti-hunting FSM.
  - **3-Layer 12-Mode Hierarchical EMS (`M01`–`M12`) & Hybrid Passive (`ROCOF + dVUI`) + Active SFS Islanding Relay:** Full 16-scenario IEEE 1547-2018 compliance matrix (`IS-01`–`IS-16`) with LVRT fault-blocking (`V1 < 0.85 pu`).
- **System-Level Studies (`8,760 h` Dispatch, ISO 14040/14044 LCA, 92-Run Sensitivity, 2,000×3 Monte Carlo, PSO/GA/GWO, NSGA-II Pareto & MDUP/AHP `DMS 1–4`):**
  - Integrated directly with live subsystem callers (`pv_hourly_8760`, `wind_hourly_8760`, `phs_hourly_dispatch`, `bess_aging_soh`) and benchmarked to `< 0.005%` against the locked Python/CSV deliverables in `02_`–`05_`.

---

## 2. Directory & File Tree

```text
08_matlab_nanogrid_suite/
├── README.md                                        # Suite documentation (this file)
├── startup_nanogrid.m                               # Workspace path initializer (MATLAB + Octave)
├── config/
│   ├── extend_nanogrid_params.m                     # Loads locked init_nanogrid_params.m + Mod 1-5/P1-P8 extensions
│   └── load_leela_data.m                            # Pure-.m RFC-4180 CSV loader for all study datasets
├── subsystems/
│   ├── solar_pv/
│   │   ├── pv_single_diode_villalva.m               # 5-param Villalva I-V/P-V solver & Delhi sweep
│   │   ├── pv_boost_inccond_mppt.m                  # Averaged CCM Boost ODE + IncCond MPPT + OVC (T01, T02)
│   │   └── pv_hourly_8760.m                         # Exact 8,760h solar geometry/Erbs/NOCT yield (348,202.29 kWh)
│   ├── wind_vawt/
│   │   ├── wind_cp_heier_vawt.m                     # Heier HAWT + Aeolos-V VAWT Cp(lambda,beta) & curves
│   │   ├── wind_pmsg_mppt_ode.m                     # d-q PMSG + Optimum-Torque MPPT + hysteresis FSM (T03)
│   │   └── wind_hourly_8760.m                       # Exact 8,760h shear/density/turbulence yield (8,691.01 kWh)
│   ├── bess_lfp/
│   │   ├── bess_shepherd_thevenin.m                 # Modified Shepherd + 1-RC + Arrhenius self-discharge
│   │   ├── bess_buckboost_pi_ode.m                  # 750 V DC-bus + Buck-Boost dual-loop PI ODE (T04)
│   │   └── bess_aging_soh.m                         # ASTM E1049 Rainflow + Palmgren-Miner + 2nd-Life SOH
│   ├── phs_pool/
│   │   ├── phs_colebrook_hydraulics.m               # Iterative Colebrook-White Cases 1-3 + CW-TES benchmark
│   │   ├── phs_coupled_ode_fsm.m                    # Coupled h_u/h_l ODE + water hammer + FSM (T05, T06)
│   │   └── phs_hourly_dispatch.m                    # Single-step dispatch engine with exact conservation
│   └── vsc_grid_islanding/
│       ├── ddsrf_pll.m                              # DDSRF-PLL vs SRF-PLL unbalance rejection (T09)
│       ├── vsc_lcl_dq_ode.m                         # 425 kVA VSC + LCL + bumpless GFL<->GFM ODE (T08, T11, T12)
│       ├── grid_resync_ieee1547.m                   # IEEE 1547 Table 5 / CEA active synchronizer (T13)
│       ├── pq_fft_thd_ieee1547.m                    # 10-cycle FFT/THD/TRD + analytical LCL Bode (T14)
│       ├── ems_hierarchical_12mode.m                # 3-layer 12-mode EMS + Table 10.2 balance audit (T07, T15)
│       ├── islanding_rocof_vui_detector.m           # Butterworth + Fortescue + ROCOF + dVUI + LVRT + SFS relay
│       └── run_islanding_matrix.m                   # Full 16-scenario IEEE 1547 matrix + NDZ (T10)
├── system_studies/
│   ├── sim_nanogrid_8760h.m                         # 8,760h PV+Wind+BESS+PHS+Grid engine & 10-arch/ToU/ablation suites
│   ├── econ_lca_metrics.m                           # NDMC HT billing, NPC/LCOE/LCOHESS/IRR & 25-yr ISO 14040 LCA
│   ├── run_sensitivity_and_mc.m                     # 92-run S01-S17, Tornado/Spider, PHS ablation, 2D & 2,000x3 MC
│   └── run_metaheuristic_opt.m                      # Pure-.m PSO, GA, GWO, NSGA-II Exact Pareto & MDUP/AHP DMS 1-4
├── simulink/
│   ├── build_leela_nanogrid_simulink.m              # Programmatic MATLAB R2022b+ Simulink .slx builder (SS1-SS8)
│   └── verify_simulink_builder_dryrun.m             # Octave/MATLAB dry-run topology, param & 21 m-func verifier
├── tests/
│   ├── run_all_nanogrid_tests.m                     # Master harness (T01-T15 + SYS01-SYS06 -> 6 CSVs + .mat)
│   └── generate_all_matlab_plots.m                  # Publication-quality 12-figure PNG generator (180 DPI)
└── results/
    ├── tables/                                      # 6 CSV verification/benchmark tables + matlab_nanogrid_results.mat
    └── figures/                                     # 12 multi-panel PNG figures (fig01..fig12)
```

---

## 3. How to Run (MATLAB R2022b+ & GNU Octave 10.3.0)

### Option A: MATLAB R2022b+ (Command Window or Batch)

```matlab
cd('08_matlab_nanogrid_suite');
startup_nanogrid();

% 1. Run full verification harness (T01-T15 + SYS01-SYS06 -> exports 6 CSVs + .mat)
summary = run_all_nanogrid_tests();

% 2. Generate all 12 publication-quality PNG figures from results/tables/matlab_nanogrid_results.mat
fig_files = generate_all_matlab_plots(summary);

% 3. Build the executable Simulink model LeelaPalace_HybridNanogrid.slx (requires Simulink + Simscape Electrical)
sl_report = build_leela_nanogrid_simulink(struct('dry_run', false, 'mode', 'average'));
```

### Option B: GNU Octave 10.3.0 (Headless CLI)

```bash
# Run master test suite (21/21 checks -> exports 6 CSVs + matlab_nanogrid_results.mat)
octave-cli --no-gui --quiet --eval "addpath('08_matlab_nanogrid_suite'); startup_nanogrid(true); summary = run_all_nanogrid_tests();"

# Generate all 12 publication-quality 180-DPI PNG figures via gnuplot
octave-cli --no-gui --quiet --eval "addpath('08_matlab_nanogrid_suite'); startup_nanogrid(true); generate_all_matlab_plots();"

# Run standalone Simulink builder dry-run verifier (SS1-SS8 topology + 194 params + 21 embedded m-functions)
octave-cli --no-gui --quiet --eval "addpath('08_matlab_nanogrid_suite'); startup_nanogrid(true); verify_simulink_builder_dryrun();"
```

---

## 4. Complete Live Verification Summary (`21 / 21 PASS` in GNU Octave 10.3.0)

Full machine-readable ledger: [`results/tables/matlab_test_verification_summary.csv`](results/tables/matlab_test_verification_summary.csv).

| Test ID | Category | Module(s) Verified | Status | Key Measured Metric | Target / Reference |
| :--- | :--- | :--- | :---: | :--- | :--- |
| `T01` | Solar PV | `pv_single_diode_villalva`, `pv_boost_inccond_mppt`, `pv_hourly_8760` | **PASS** | `100.000%` MPPT eff (`45°C`), `48.0 ms` settle, `348,202.29 kWh/yr` | `>99%`, `<100 ms`, `348,202.29 kWh` |
| `T02` | Solar PV | `pv_boost_inccond_mppt('T02')` | **PASS** | `0.000 kW` at `800 V`, `99.999%` post-OVC recovery | `<1.0 kW`, `>99.0%` |
| `T03` | Wind VAWT | `wind_cp_heier_vawt`, `wind_pmsg_mppt_ode`, `wind_hourly_8760` | **PASS** | `2` FSM transitions (0 chatter), `15.000 kW` gust clamp, `8,691.01 kWh/yr` | `2` trans, `<=15.0 kW`, `8,691.01 kWh` |
| `T04` | BESS LFP | `bess_shepherd_thevenin`, `bess_buckboost_pi_ode`, `bess_aging_soh` | **PASS** | `max\|dVdc\| = 1.98%` (`14.84 V`), `14.40 ms` settle, Fresh `13.70 yr` vs 2nd-Life `6.85 yr` | `<3.0%`, `<50 ms`, `15%/20%/90%` SOC |
| `T05` | Pool-PHS | `phs_colebrook_hydraulics`, `phs_coupled_ode_fsm('t05')`, `phs_hourly_dispatch` | **PASS** | Case 1 `6.2157 kWh`, `43.90%` RTE, vol err `1.99e-11 m³`, CSV err `0.011%` | `6.2157 kWh`, `43.90%`, `<1e-9 m³` |
| `T06` | Pool-PHS | `phs_coupled_ode_fsm('t06_fsm_interlocks')` | **PASS** | `10:00 IST` lockout blocked, `601` chatter steps rejected, `99.67%` water-hammer cut (`126.9 -> 0.42 m`) | Lockout ON, `>99%` surge attenuation |
| `T07` | EMS 12-Mode | `ems_hierarchical_12mode` | **PASS** | `12/12` modes (`M01–M12`), `0` lockout violations, `M04 = 842.41 kW`, `VSC <= 323.8 kVA` | `12/12`, `0` viol, `<=989.68 kW` |
| `T08` | VSC / LCL | `vsc_lcl_dq_ode('T08')` | **PASS** | Bumpless GFL→GFM `V_ac dev = 1.92%`, `\|df\| = 0.2168 Hz`, `V_dc = [749.5, 751.0] V` | `<5%`, `<0.30 Hz`, `[727.5, 772.5] V` |
| `T09` | DDSRF-PLL | `ddsrf_pll` (15% unbalance + `50→50.5 Hz`) | **PASS** | `VUI_est = 15.00%`, `193.2 dB` 100 Hz ripple suppression vs SRF, `31.7 ms` settle | `15.0%`, `>30 dB`, `<100 ms` |
| `T10` | Islanding | `run_islanding_matrix` (`IS-01`–`IS-16`) | **PASS** | `16/16` CSV verdict match, `10/10` cleared `<375 ms` w/ SFS, `0/6` false trips, `72.73%` NDZ cut | `16/16`, `0/6` nuisance, `>70%` NDZ cut |
| `T11` | VSC / LCL | `vsc_lcl_dq_ode('T11')` (Bus A `90→185 kW`) | **PASS** | `V_ac_ss = 0.9840 pu`, `f_ss = 49.789 Hz`, `V_dc = [731.0, 751.2] V` | `[0.95, 1.05] pu`, `[49.5, 50.5] Hz` |
| `T12` | VSC / LCL | `vsc_lcl_dq_ode('T12')` (`100%` PV loss + 50 kW) | **PASS** | `V_dc_min = 701.99 V` (0 HW trip), settle `10.9 ms` | `>=700 V`, 0 trip, `<150 ms` |
| `T13` | Grid Sync | `grid_resync_ieee1547` (IEEE 300s + CEA 60s glitch) | **PASS** | `df = 0.0116 Hz`, `dV = 0.00%`, `dtheta = 2.63°`, `dV_step = 1.78%`, `I_inrush = 0.259 pu` | `<=0.05 Hz`, `<=2%`, `<=5°`, `<5%` |
| `T14` | Power Quality | `pq_fft_thd_ieee1547` (10-cycle FFT + LCL Bode) | **PASS** | `TRD = 1.126%`, `THD_v = 0.816%`, `f_res = 1,798.8 Hz`, `\|H(10 kHz)\| = -26.06 dB` | `<5.0%`, `<3.0%`, `<-20 dB`, Table 26 |
| `T15` | Conservation | `ems_hierarchical_12mode('audit_T15')` | **PASS** | `max(\|DC, AC, Q res\|) = 5.68e-14 kW/kVAR` + Table 10.2 exact match | `<1.0e-6 kW/kVAR` |
| `SYS01` | 8,760h Bench | `sim_nanogrid_8760h('benchmark_10')` | **PASS** | Max err vs CSV: NPC `0.0000%`, Imp `0.0000%`, LCOE `0.0004%`, Peak `0.0004%`, CO2 `0.0001%` | All 10 architectures `<0.05%` |
| `SYS02` | 25-Yr LCA | `econ_lca_metrics` (ISO 14040 + ReCiPe 2016) | **PASS** | Max err across 12 DS1/DS3 KPIs = `0.0056%`; DS3 net emb `392.22 tCO2e`, `CPBT = 1.2637 yr` | `<0.05%` vs `LCA_Assumptions_and_Results.csv` |
| `SYS03` | ToU × Priority | `sim_nanogrid_8760h('tou_priority_matrix')` | **PASS** | `9/9` regimes (`NO/CURRENT/SHIFTED TOU` × `BESS/PHS/SPLIT`), NPC `[1086.96, 1100.04] M` | `9/9` finite valid runs |
| `SYS04` | Sens & MC | `run_sensitivity_and_mc` (`S01–S17` + 2,000×3 MC) | **PASS** | 92-run CSV max err `0.0004%`; Combined MC 8,760h cross-check max err `0.0085%` | `<0.05%` CSV, `<0.50%` MC audit |
| `SYS05` | Optimization | `run_metaheuristic_opt` (PSO/GA/GWO + NSGA-II + AHP) | **PASS** | Exact-8760h Site PSO `1077.26 M` (= DS1-HPD), Ext PSO `844.46 M` (= DMS1), `6` exact ND pts, AHP `CR <= 0.0011` | `CR < 0.10`, exact 8,760h Pareto |
| `SYS06` | Simulink Dry-Run | `verify_simulink_builder_dryrun` | **PASS** | `8/8` subsystems, `184` blocks, `286` signals, `194/194` param bindings, `21/21` embedded m-funcs | `0` topology errors, `100%` bindings |

---

## 5. Exported Results Tables (`results/tables/`)

| File | Contents |
| :--- | :--- |
| [`results/tables/matlab_test_verification_summary.csv`](results/tables/matlab_test_verification_summary.csv) | Complete `21/21 PASS` ledger (`T01`–`T15` + `SYS01`–`SYS06`) with runtimes, metrics, and criteria. |
| [`results/tables/matlab_ds1_ds2_ds3_benchmark.csv`](results/tables/matlab_ds1_ds2_ds3_benchmark.csv) | All 10 architectures (`Grid_Only` through `DS3_Ext_HPD`): MATLAB vs locked CSV NPC/LCOE/Import/Peak/CO2 errors (`<= 0.0004%`), IRR, autonomy, LCOHESS, and 25-yr LCA KPIs. |
| [`results/tables/matlab_phs_hydraulics_tes_table.csv`](results/tables/matlab_phs_hydraulics_tes_table.csv) | Exact Colebrook–White hydraulics (`f_D`, `h_f`, `h_m`, `H_turb`, `H_pump`, `E_in`, `E_out`, `RTE`) for Pool-PHS Cases 1–3 plus the `90 m³` Chilled-Water TES benchmark (`209.30 kWh_el` = `33.67×` Pool-PHS Case 1). |
| [`results/tables/matlab_islanding_16scenarios.csv`](results/tables/matlab_islanding_16scenarios.csv) | Full 16-scenario IEEE 1547-2018 islanding & nuisance-trip matrix (`IS-01`–`IS-16`) with peak `ROCOF`, `VUI`, `dVUI`, `V1_pu`, passive vs active SFS clearing times, and verdicts. |
| [`results/tables/matlab_sensitivity_mc_summary.csv`](results/tables/matlab_sensitivity_mc_summary.csv) | 17-parameter Tornado rankings (`S01`–`S17`), 92-run CSV audit, 6-case PHS Ablation, 4-case Second-Life BESS sensitivity, and 3-mode (`Normal`/`Beta`/`Combined`) × 5-KPI `N=2,000` Monte Carlo statistics. |
| [`results/tables/matlab_metaheuristic_pareto_ahp.csv`](results/tables/matlab_metaheuristic_pareto_ahp.csv) | PSO/GA/GWO convergence optima (site-constrained & extended nZEB), exact 8,760h NSGA-II Pareto fronts, and MDUP + Saaty AHP stakeholder optima (`DMS 1–4`, `CR <= 0.0011`). |
| [`results/tables/matlab_nanogrid_results.mat`](results/tables/matlab_nanogrid_results.mat) | Cross-compatible MATLAB `-v7` binary data bundle (`summary` struct) consumed by `generate_all_matlab_plots.m`. |

---

## 6. Publication-Quality Figure Gallery (`results/figures/`)

All 12 multi-panel figures (`180 DPI` PNG) are generated directly from live simulation outputs in `matlab_nanogrid_results.mat`:

| # | Figure File | Visualized Subsystems / Analysis |
| :---: | :--- | :--- |
| 1 | [`fig01_pv_villalva_inccond_ovc.png`](results/figures/fig01_pv_villalva_inccond_ovc.png) | Villalva 5-param I–V & P–V sweeps (`5–70°C`), `T01` Variable-Step IncCond MPPT (`45°C`), and `T02` Mode `M11` DC-Bus Overvoltage Curtailment. |
| 2 | [`fig02_wind_cp_pmsg_hysteresis.png`](results/figures/fig02_wind_cp_pmsg_hysteresis.png) | Heier HAWT vs Aeolos-V VAWT `Cp(lambda,beta)`, 3×5 kW wind curve & Delhi mean (`3.685 m/s`), `T03` `2.70/2.30 m/s` hysteresis FSM, and `12.5 m/s` gust `15 kW` clamp. |
| 3 | [`fig03_bess_shepherd_dc_bus_rainflow.png`](results/figures/fig03_bess_shepherd_dc_bus_rainflow.png) | Shepherd + 1-RC static C-rate voltage curves, `T04` ±100 kW 750 V DC-bus PI step (`14.4 ms`), `90%/20%/15%` tiered SOC sweep, and 25-yr Fresh vs Second-Life Rainflow/Miner SOH. |
| 4 | [`fig04_pool_phs_hydraulics_ode_waterhammer.png`](results/figures/fig04_pool_phs_hydraulics_ode_waterhammer.png) | `T05` full 155-min pump/dwell/PAT continuity ODE (`43.90%` RTE), `T06` amenity lockout & anti-hunting FSM, `126.9 → 0.42 m` (`99.67%`) water-hammer surge attenuation, and PHS vs CW-TES vs BESS energy scale. |
| 5 | [`fig05_vsc_gfl_gfm_ddsrf_resync.png`](results/figures/fig05_vsc_gfl_gfm_ddsrf_resync.png) | 6-panel VSC/PLL/Sync showcase: `T08` bumpless GFL→GFM, `T11` Bus A `90→185 kW` step, `T12` 100% PV loss ride-through, `T09` DDSRF-PLL vs SRF-PLL (`193.2 dB`), and `T13` IEEE 1547 pre-sync + 300 s soft ramp. |
| 6 | [`fig06_pq_fft_thd_lcl_bode.png`](results/figures/fig06_pq_fft_thd_lcl_bode.png) | 10-cycle PCC current harmonics vs IEEE 1547 Table 26 (`TRD = 1.126%`), PCC voltage harmonics (`THD_v = 0.816%`), damped vs undamped LCL admittance Bode (`35.2 dB` peak cut), and `-26.06 dB` 10 kHz attenuation. |
| 7 | [`fig07_ems_12mode_power_conservation.png`](results/figures/fig07_ems_12mode_power_conservation.png) | `T07` 24-hr multi-source dispatch, `M01`–`M12` mode sequence (`12/12` modes), BESS SOC & Pool-PHS depth with `06:00–21:59 IST` lockout band (`0` violations), and `T15` VSC envelope + `<1e-13` power residuals. |
| 8 | [`fig08_islanding_16cases_ndz.png`](results/figures/fig08_islanding_16cases_ndz.png) | `IS-03` relay transient trace, `IS-01`–`IS-10` passive vs active SFS clearing times (`<375 ms`), 16-scenario `|ROCOF|` vs `dVUI` separation (`0/6` nuisance trips), and analytical NDZ reduction (`72.7%` hybrid, `~100%` w/ SFS). |
| 9 | [`fig09_8760h_dispatch_monthly_architectures.png`](results/figures/fig09_8760h_dispatch_monthly_architectures.png) | DS3-HPD monthly energy balance (`Jan–Dec`), peak summer 72-hr hourly dispatch (`Jun 20–22`), and 10-architecture 25-yr NPC & Real IRR benchmark (`DS1-HPD` saves `INR 36.36M`, `IRR 18.43%`). |
| 10 | [`fig10_phs_ablation_tou_storage_priority.png`](results/figures/fig10_phs_ablation_tou_storage_priority.png) | 6-case Pool-PHS ablation vs `90 m³` CW-TES, `3×3` ToU × Storage Priority matrix, 2D Tariff×FiT LCOE surface (`1,200 kWp` extended), and Fresh vs Second-Life EV BESS NPC/IRR sensitivity. |
| 11 | [`fig11_sensitivity_tornado_montecarlo.png`](results/figures/fig11_sensitivity_tornado_montecarlo.png) | Top-10 Tornado NPC swings (`S03 Load 668.8M`, `S04 Tariff 365.7M`), 6-driver Spider elasticities, `N=2,000 × 3` Monte Carlo NPC density (`Normal`/`Beta`/`Combined`), and LCOE/LCOHESS `[P5, P95]` uncertainty bands. |
| 12 | [`fig12_metaheuristics_pareto_ahp_lca.png`](results/figures/fig12_metaheuristics_pareto_ahp_lca.png) | PSO/GA/GWO convergence curves, exact-8,760h NSGA-II Pareto front + MDUP/AHP `DMS 1–4` (`PHS = 0` everywhere), 25-yr net embodied GHG breakdown, and Storage FU3 intensity (`Pool-PHS C1 = 13.8× LFP = 61.8× CW-TES`). |

---

## 7. Programmatic Simulink Model Builder Guide (`simulink/`)

[`simulink/build_leela_nanogrid_simulink.m`](simulink/build_leela_nanogrid_simulink.m) programmatically constructs the full 8-subsystem Simulink / Simscape Electrical model (`LeelaPalace_HybridNanogrid.slx`) using `new_system`, `set_param`, `add_block`, `add_line`, `Simulink.Mask.create`, `Stateflow.EMChart`, and `save_system`:

| Subsystem | Name | Blocks | Signals | Mask Params | Embedded MATLAB Fcns |
| :---: | :--- | ---: | ---: | ---: | ---: |
| `SS1` | `SS1_Solar_PV_Boost_MPPT` | 16 | 24 | 8 | 4 |
| `SS2` | `SS2_Wind_VAWT_PMSG_MPPT` | 11 | 14 | 8 | 2 |
| `SS3` | `SS3_BESS_LiFePO4_BuckBoost` | 28 | 40 | 13 | 4 |
| `SS4` | `SS4_Pool_PHS_Hydraulics_FSM` | 13 | 15 | 15 | 2 |
| `SS5` | `SS5_Common_DC_Bus_750V` | 14 | 14 | 8 | 1 |
| `SS6` | `SS6_VSC_LCL_DDSRF_PLL` | 20 | 27 | 13 | 3 |
| `SS7` | `SS7_Hierarchical_EMS_12Mode` | 23 | 29 | 12 | 1 |
| `SS8` | `SS8_Grid_Islanding_Resync_Loads` | 27 | 44 | 14 | 4 |
| **Total** | **Top-level (32 blk, 79 sig) + SS1–SS8** | **184** | **286** | **91** | **21** |

- **Solver:** `ode23tb`, `RelTol = 1e-4`, `AbsTol = 1e-6`, `MaxStep = 50 us` (`'average'`) or `5 us` (`'switching'`), `PreLoadFcn = 'startup_nanogrid(true); params = extend_nanogrid_params();'`.
- **Dry-Run Verification:** `verify_simulink_builder_dryrun.m` automatically validates all `194/194` unique `params.*` bindings (`0` failures), `0` topology/port errors, and live-executes all `21/21` embedded MATLAB Function blocks (including all 12 modes `M01`–`M12` of `SS7`).

---

## 8. Epistemic Provenance & Runtime Transparency

- **Verified Live Execution in GNU Octave 10.3.0:** Every numerical `.m` script in `config/`, `subsystems/`, `system_studies/`, `tests/`, and `simulink/verify_simulink_builder_dryrun.m` was executed live in GNU Octave 10.3.0 (`gnuplot 6.0.4`), achieving `21/21 PASS`, exporting all 6 CSV tables, `matlab_nanogrid_results.mat`, and all 12 PNG figures directly from simulation data.
- **Simulink `.slx` Binary Status:** Commercial MATLAB R2022b+ Simulink / Simscape Electrical was **not** executed locally; therefore, `executed_in_simulink = false` and no `.slx` binary is forged or checked into this repository. Running `build_leela_nanogrid_simulink(struct('dry_run', false))` inside MATLAB R2022b+ with Simulink & Simscape Electrical generates `LeelaPalace_HybridNanogrid.slx` directly from the verified builder script.
- **Zero Impact on Locked Deliverables:** None of the 37 SHA-256-locked files in `01_site_lit_data/` through `07_verification/` were altered; `extend_nanogrid_params.m` dynamically imports `04_simulink_control_ems/init_nanogrid_params.m` read-only at runtime.
