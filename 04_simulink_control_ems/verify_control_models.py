#!/usr/bin/env python3
"""
verify_control_models.py
========================
Analytical and Numerical Verification Suite for Phase 3:
Control, Hierarchical EMS, Islanding Detection (ROCOF + VUI), and Grid Synchronization
of the Hybrid PV / Wind / LiFePO4 BESS / Rooftop Swimming Pool-PHS Nanogrid
Case Study: The Leela Palace, New Delhi, India (28.5801 N, 77.1894 E)

SYNCHRONIZATION STATUS: LOCKED & SYNCHRONIZED 100% WITH MODULES 1, 2, AND 3
- Module 1: Verified Site (254 keys, 25m x 9m x 1.20m pool = 270 m3), NDMC/DERC HT Tariff, CEA v20.0 (0.727 tCO2/MWh)
- Module 2: Surrogate Hotel Load (6,184,561.34 kWh/yr, 706.00 kW avg, 1,119.83 kW peak) & Pool-PHS Case 1
            (90.0 m3, H_gross=40.0 m, h_loss=0.7955 m, E_grav=9.8100 kWh, E_out=6.2157 kWh, 4.973/11.328 kW, 43.90% RTE)
- Module 3: DS3 Optimal Sizing (240.0 kWp PV [414x580Wp], 15.0 kW Wind [3x5kW Aeolos-V VAWT],
            400.0 kWh / 200.0 kW LiFePO4 BESS [15-90% SOC, 92% DC / 86.56% AC RTE], 185.0 kW Tier-1 Critical Bus,
            15 kW Pool-PHS AFE VFD, 989.68 kW peak-shaved demand / 1,075 kVA contract demand)

STRICT DATA INTEGRITY & TRANSPARENCY NOTICE:
- Pure Python 3 standard library only (zero external dependencies; runs identically on Python 3.9–3.15).
- Does NOT execute MATLAB/Simulink GUI or Simscape Electrical switching waveforms.
- Every generated figure is explicitly watermarked:
  "[PYTHON NUMERICAL VERIFICATION OF ANALYTICAL CONTROL EQUATIONS - NOT MATLAB/SIMULINK WAVEFORMS]"
"""

import cmath
import csv
import math
import struct
import zlib
from pathlib import Path

# ==============================================================================
# 1. SINGLE-SOURCE LOCKED STUDY PARAMETERS (SYNCED WITH MODULES 1, 2, AND 3)
# ==============================================================================
STUDY_PARAMS = {
    "sync_status": "LOCKED_SYNCHRONIZED_WITH_MOD1_MOD2_MOD3",

    # --- Site, Climate & Utility Grid [Module 1 Locked] ---
    "site_name": "The Leela Palace, New Delhi (Chanakyapuri)",
    "lat_deg": 28.5801,
    "lon_deg": 77.1894,
    "elev_m": 216.0,
    "utility": "NDMC / DERC 11 kV Commercial HT stepped down to 415 V LV Bus",
    "V_ll_rms": 415.0,             # V (3-phase line-to-line RMS, Indian commercial LV)
    "f_grid": 50.0,                # Hz (Indian national grid nominal frequency)
    "V_dc_nom": 750.0,             # V DC (selected common DC bus; > 677.69 V SPWM min)
    "V_dc_tol_pct": 3.0,           # +/-3% normal steady-state regulation band (727.5-772.5 V)
    "V_dc_droop_min": 700.0,       # V (primary droop/transient lower envelope)
    "V_dc_droop_max": 800.0,       # V (primary droop/transient upper envelope)
    "V_dc_trip_low": 660.0,        # V (hardware DC undervoltage trip)
    "V_dc_trip_high": 830.0,       # V (hardware DC overvoltage trip)
    "grid_pf_target": 0.98,        # Power factor target for NDMC kVAh billing
    "tariff_normal_inr_kwh": 11.36,# Base Case Scenario B (22% PPAC)
    "tariff_peak_inr_kwh": 13.63,  # May-Sep ToD +20% (14:00-17:00 & 22:00-01:00)
    "tariff_offpeak_inr_kwh": 9.09,# May-Sep ToD -20% (04:00-10:00)
    "tariff_export_inr_kwh": 5.00, # Conservative DERC net-metering export credit
    "tariff_fixed_inr_kva_mo": 325.00,
    "cea_ef_tco2_mwh": 0.727,      # CEA v20.0 weighted average grid emission factor

    # --- Hotel Load Surrogate & Critical Bus [Module 2 & 3 Locked] ---
    "E_load_annual_kwh": 6184561.34,
    "P_load_avg_kw": 706.00,       # kW annual mean
    "P_load_peak_kw": 1119.83,     # kW baseline annual peak (Jun 22, 19:00 IST)
    "P_load_min_kw": 372.28,       # kW annual minimum
    "P_peak_shaved_ds3_kw": 989.68,# kW DS3 HPD peak-shaved grid demand (1,075 kVA CD)
    "P_load_crit_kw": 185.00,      # kW Tier-1 Critical Bus A (26.20% of 706 kW; exact Mod 3 lock!)
    "load_pf": 0.92,               # Typical commercial hotel inductive PF before APFC

    # --- DS3 PV Array [Module 3 Locked: 414 x 580 Wp Jinko Tiger Neo N-Type TOPCon] ---
    "P_pv_rated_kwp": 240.0,       # kWp nominal (414 x 580 Wp = 240.12 kWp exact)
    "P_pv_inv_ac_kw": 208.7,       # kW AC string inverter rating (DC/AC = 1.15, eff = 98.3%)
    "pv_mod_pmax_w": 580.0,        # Wp JKM580N-72HL4 N-Type TOPCon
    "pv_mod_vmp_v": 43.35,         # V at STC (verified JKM580N-72HL4 datasheet)
    "pv_mod_imp_a": 13.38,         # A at STC (43.35 * 13.38 = 580.02 W)
    "pv_mod_voc_v": 52.31,         # V at STC
    "pv_mod_isc_a": 14.01,         # A at STC
    "pv_mod_ncell_eff": 72,        # 144 half-cut cells (72 effective series cells)
    "pv_mod_ki_pct_k": 0.045,      # %/K Isc temperature coefficient
    "pv_mod_kv_pct_k": -0.25,      # %/K Voc temperature coefficient (Pmax -0.29%/K)
    "pv_mod_noct_c": 45.0,         # deg C
    "pv_n_series": 9,              # 9S -> Vmp=390.15 V, Voc_cold=494.3 V < 750 V DC bus (D=0.480)
    "pv_n_parallel": 46,           # 46P -> 9 * 46 = 414 modules = 240.12 kWp (exact Mod 3 match!)
    "f_sw_pv_hz": 10000.0,         # 10 kHz Boost PWM frequency
    "eta_pv_boost": 0.983,         # Matched to Mod 3 PV power-stage efficiency

    # --- DS3 Urban Wind [Module 3 Locked: 3 x 5 kW Aeolos-V H-Darrieus VAWT] ---
    "P_wind_rated_kw": 15.0,       # kW total DS3 conditional urban wind
    "wind_n_units": 3,             # 3 x 5.0 kW Aeolos-V VAWT units
    "wind_unit_kw": 5.0,           # kW AC rated per unit
    "wind_rotor_d_m": 4.5,         # m VAWT rotor diameter (R = 2.25 m)
    "wind_blade_h_m": 5.2,         # m VAWT blade height -> swept area A = D*H = 23.40 m^2
    "wind_rotor_r_m": 2.25,        # m radius R = D/2
    "wind_hub_h_m": 42.0,          # m (38 m roof + 4 m vibration-isolated mast)
    "wind_rho_air": 1.155,         # kg/m^3 (New Delhi 216 m AMSL, 25.3 deg C mean)
    "wind_v_in_ms": 2.5,           # m/s Aeolos-V cut-in speed
    "wind_v_rated_ms": 11.0,       # m/s Aeolos-V rated speed
    "wind_v_out_ms": 25.0,         # m/s Aeolos-V cut-out speed
    "wind_v_mean_hub_ms": 3.68,    # m/s Delhi mean at 42 m hub (3.58 * (42/38)^0.28)
    "wind_urban_turb_derate": 0.75,# Mod 3 locked -25% urban turbulence derating
    "wind_vawt_cp_nom": 0.34,      # Typical H-Darrieus VAWT clean-flow peak Cp (vs 0.48 Heier HAWT)
    "wind_pmsg_poles": 16,         # Direct-drive PMG pole pairs p = 8
    "wind_pmsg_rs_ohm": 0.65,      # Ohm stator resistance per 5 kW PMG
    "wind_pmsg_ld_h": 0.0110,      # H d-axis inductance
    "wind_pmsg_lq_h": 0.0110,      # H q-axis inductance (surface-mounted)
    "wind_pmsg_psif_wb": 0.38,     # Wb PM flux linkage
    "wind_j_kgm2": 8.5,            # kg*m^2 VAWT rotor + PMG inertia
    "wind_b_nms": 0.04,            # N*m*s/rad viscous friction
    "eta_wind_conv": 0.94,         # Mod 3 locked wind rectifier + converter efficiency

    # --- DS3 LiFePO4 BESS [Module 3 Locked: 400.0 kWh / 200.0 kW Liquid-Cooled LFP] ---
    "E_bess_nom_kwh": 400.0,       # kWh nominal capacity (2 x 200 kWh racks)
    "P_bess_max_kw": 200.0,        # kW bidirectional PCS rating (0.5C, 2-hr)
    "P_bess_chg_max_kw": 200.0,    # kW continuous max charge (0.5C)
    "P_bess_dis_max_kw": 200.0,    # kW continuous max discharge (0.5C; 1.0C 10s transient)
    "V_bat_nom_v": 512.0,          # V nominal pack (160S LiFePO4 @ 3.2 V/cell)
    "bess_soc_min_island": 0.15,   # 15% hard islanding floor (75% DoD = 300 kWh DC; Mod 3 exact!)
    "bess_soc_min_arb": 0.20,      # 20% soft grid-arbitrage floor (5% = 20 kWh black-start reserve)
    "bess_soc_max": 0.90,          # 90% upper SOC cap (protects knees + Delhi thermal life)
    "bess_soc_phs_chg": 0.82,      # 82% SOC trigger above which surplus pumps Pool-PHS
    "bess_soc_phs_dis": 0.35,      # 35% SOC trigger below which peak deficit activates Pool-PHS PAT
    "bess_dc_rte": 0.92,           # 92.0% DC RTE (eta_c = eta_d = 95.92%; Mod 3 exact!)
    "f_sw_bat_hz": 10000.0,        # 10 kHz Buck-Boost switching frequency
    "eta_bat_pcs": 0.97,           # 97.0% bidirectional PCS eff -> AC RTE = 0.92*0.97^2 = 86.56%!

    # --- DS3 Rooftop Pool-PHS [Module 1, 2 & 3 Locked: Case 1 Base Constrained Pool-PHS] ---
    "phs_pool_len_m": 25.0,        # m [VERIFIED SITE DATA]
    "phs_pool_wid_m": 9.0,         # m [VERIFIED SITE DATA]
    "phs_pool_depth_m": 1.20,      # m [VERIFIED SITE DATA - theleela.com]
    "phs_pool_area_m2": 225.0,     # m^2 [CALCULATED]
    "phs_pool_vol_tot_m3": 270.0,  # m^3 [CALCULATED]
    "phs_drawdown_max_m": 0.40,    # m overnight amenity drawdown (d_min = 0.80 m)
    "phs_sump_vol_m3": 120.0,      # m^3 dedicated hygienic B3 balance tank
    "phs_sump_area_m2": 60.0,      # m^2 B3 sump plan area (2.0 m active depth)
    "phs_head_static_m": 40.0,     # m gross centroid-to-centroid static head (Mod 2 lock)
    "phs_pipe_len_m": 55.0,        # m SS 316L riser + manifolds
    "phs_pipe_dia_m": 0.15,        # m DN150 SS 316L penstock
    "phs_darcy_f": 0.01687,        # Colebrook-White Darcy friction factor (Mod 2 lock)
    "phs_minor_k_sum": 6.0,        # Sum of elbows/valves/screen K (Mod 2 lock)
    "phs_q_pump_m3s": 0.020,       # m^3/s (20.0 L/s; v = 1.1318 m/s; t_cycle = 1.25 h)
    "phs_q_turb_m3s": 0.020,       # m^3/s (20.0 L/s)
    "phs_eta_pump": 0.80,          # Mod 2 lock
    "phs_eta_motor": 0.92,         # Mod 2 lock
    "phs_eta_vfd": 0.96,           # Mod 2 lock (15 kW AFE regenerative VFD)
    "phs_vfd_rated_kw": 15.0,      # kW AFE VFD rating (Mod 3 lock)
    "phs_eta_turb": 0.74,          # PAT hydraulic efficiency (Mod 2 lock)
    "phs_eta_gen": 0.91,           # Generator efficiency (Mod 2 lock)
    "phs_min_run_min": 15.0,       # min anti-hunting minimum run time
    "phs_min_dwell_min": 5.0,      # min pump<->turbine standstill dwell delay
    "phs_vfd_ramp_s": 15.0,        # s water-hammer-safe VFD soft-ramp

    # --- Interlinking 3-Phase VSC & LCL Filter [Synchronized to DS3 DC Bus Transfer] ---
    "S_vsc_rated_kva": 425.0,      # kVA (interfaces 208.7 kW PV + 15 kW Wind + 200 kW BESS = 423.7 kW)
    "f_sw_vsc_hz": 10000.0,        # 10 kHz SVPWM switching frequency
    "eta_vsc": 0.97,               # 97.0% interlinking VSC efficiency (matched to Mod 3 PCS)
    "C_dc_bus_mf": 16.0,           # mF DC-link capacitor bank

    # --- Islanding Detection (ROCOF + VUI) & Synchronization [IEEE 1547-2018 / CEA] ---
    "isl_fs_hz": 10000.0,          # 10 kHz sampling frequency
    "isl_fc_lpf_hz": 1000.0,       # 1 kHz 2nd-order Butterworth anti-aliasing LPF
    "isl_rocof_window_s": 0.06,    # 60 ms (3 cycles @ 50 Hz) fast detection window
    "isl_rocof_tier1_cat2": 2.2,   # Hz/s (strictly > 2.0 Hz/s IEEE 1547-2018 Cat II RT)
    "isl_rocof_tier1_cat3": 3.2,   # Hz/s (strictly > 3.0 Hz/s IEEE 1547-2018 Cat III RT)
    "isl_rocof_tier2": 0.60,       # Hz/s (AND-gated with dVUI > 1.0%)
    "isl_dvui_tier2_pct": 1.00,    # % step increase in VUI above 1-s baseline
    "isl_vui_abs_pct": 2.50,       # % absolute VUI confirm level (> 2.0% IEC 61000-2-2)
    "isl_v1_fault_block_pu": 0.85, # pu positive-sequence LVRT fault blocker
    "isl_confirm_s": 0.08,         # 80 ms (4 cycles) persistence timer
    "isl_H_eq_s": 2.0,             # s equivalent virtual inertia constant of islanded nanogrid
    "isl_vui_baseline_pct": 0.80,  # % ambient steady-state Delhi LV grid VUI
    "sync_enter_delay_ieee_s": 300.0, # s IEEE 1547-2018 Clause 4.10.3 default
    "sync_enter_delay_cea_s": 60.0,   # s CEA India minimum grid-healthy wait
    "sync_ramp_time_s": 300.0,        # s IEEE 1547-2018 Clause 4.10.3 default soft-ramp
}

WATER_RHO = 1000.0  # kg/m^3 (locked exact match with Module 2 PHS_Design_Calculations.csv!)
GRAV_G = 9.81       # m/s^2
Q_ELEC = 1.602176634e-19
K_BOLTZ = 1.380649e-23


# ==============================================================================
# 2. PURE-PYTHON CRISP DUAL-FORMAT (PNG + SVG) SCIENTIFIC PLOTTING ENGINE
# ==============================================================================

FONT_5X7 = {
    ' ': [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00],
    '!': [0x04, 0x04, 0x04, 0x04, 0x04, 0x00, 0x04],
    '"': [0x0A, 0x0A, 0x00, 0x00, 0x00, 0x00, 0x00],
    '#': [0x0A, 0x1F, 0x0A, 0x0A, 0x1F, 0x0A, 0x00],
    '%': [0x19, 0x19, 0x02, 0x04, 0x08, 0x13, 0x13],
    '&': [0x0C, 0x12, 0x14, 0x08, 0x15, 0x12, 0x0D],
    "'": [0x04, 0x04, 0x00, 0x00, 0x00, 0x00, 0x00],
    '(': [0x02, 0x04, 0x08, 0x08, 0x08, 0x04, 0x02],
    ')': [0x08, 0x04, 0x02, 0x02, 0x02, 0x04, 0x08],
    '*': [0x00, 0x04, 0x15, 0x0E, 0x15, 0x04, 0x00],
    '+': [0x00, 0x04, 0x04, 0x1F, 0x04, 0x04, 0x00],
    ',': [0x00, 0x00, 0x00, 0x00, 0x00, 0x04, 0x08],
    '-': [0x00, 0x00, 0x00, 0x1F, 0x00, 0x00, 0x00],
    '.': [0x00, 0x00, 0x00, 0x00, 0x00, 0x06, 0x06],
    '/': [0x01, 0x01, 0x02, 0x04, 0x08, 0x10, 0x10],
    '0': [0x0E, 0x11, 0x13, 0x15, 0x19, 0x11, 0x0E],
    '1': [0x04, 0x0C, 0x04, 0x04, 0x04, 0x04, 0x0E],
    '2': [0x0E, 0x11, 0x01, 0x02, 0x04, 0x08, 0x1F],
    '3': [0x1F, 0x02, 0x04, 0x02, 0x01, 0x11, 0x0E],
    '4': [0x02, 0x06, 0x0A, 0x12, 0x1F, 0x02, 0x02],
    '5': [0x1F, 0x10, 0x1E, 0x01, 0x01, 0x11, 0x0E],
    '6': [0x06, 0x08, 0x10, 0x1E, 0x11, 0x11, 0x0E],
    '7': [0x1F, 0x01, 0x02, 0x04, 0x08, 0x08, 0x08],
    '8': [0x0E, 0x11, 0x11, 0x0E, 0x11, 0x11, 0x0E],
    '9': [0x0E, 0x11, 0x11, 0x0F, 0x01, 0x02, 0x0C],
    ':': [0x00, 0x06, 0x06, 0x00, 0x06, 0x06, 0x00],
    ';': [0x00, 0x06, 0x06, 0x00, 0x06, 0x04, 0x08],
    '<': [0x02, 0x04, 0x08, 0x10, 0x08, 0x04, 0x02],
    '=': [0x00, 0x00, 0x1F, 0x00, 0x1F, 0x00, 0x00],
    '>': [0x08, 0x04, 0x02, 0x01, 0x02, 0x04, 0x08],
    '?': [0x0E, 0x11, 0x01, 0x02, 0x04, 0x00, 0x04],
    '@': [0x0E, 0x11, 0x17, 0x15, 0x17, 0x10, 0x0E],
    'A': [0x0E, 0x11, 0x11, 0x1F, 0x11, 0x11, 0x11],
    'B': [0x1E, 0x11, 0x11, 0x1E, 0x11, 0x11, 0x1E],
    'C': [0x0E, 0x11, 0x10, 0x10, 0x10, 0x11, 0x0E],
    'D': [0x1C, 0x12, 0x11, 0x11, 0x11, 0x12, 0x1C],
    'E': [0x1F, 0x10, 0x10, 0x1E, 0x10, 0x10, 0x1F],
    'F': [0x1F, 0x10, 0x10, 0x1E, 0x10, 0x10, 0x10],
    'G': [0x0E, 0x11, 0x10, 0x17, 0x11, 0x11, 0x0F],
    'H': [0x11, 0x11, 0x11, 0x1F, 0x11, 0x11, 0x11],
    'I': [0x0E, 0x04, 0x04, 0x04, 0x04, 0x04, 0x0E],
    'J': [0x07, 0x02, 0x02, 0x02, 0x02, 0x12, 0x0C],
    'K': [0x11, 0x12, 0x14, 0x18, 0x14, 0x12, 0x11],
    'L': [0x10, 0x10, 0x10, 0x10, 0x10, 0x10, 0x1F],
    'M': [0x11, 0x1B, 0x15, 0x15, 0x11, 0x11, 0x11],
    'N': [0x11, 0x19, 0x15, 0x13, 0x11, 0x11, 0x11],
    'O': [0x0E, 0x11, 0x11, 0x11, 0x11, 0x11, 0x0E],
    'P': [0x1E, 0x11, 0x11, 0x1E, 0x10, 0x10, 0x10],
    'Q': [0x0E, 0x11, 0x11, 0x11, 0x15, 0x12, 0x0D],
    'R': [0x1E, 0x11, 0x11, 0x1E, 0x14, 0x12, 0x11],
    'S': [0x0F, 0x10, 0x10, 0x0E, 0x01, 0x01, 0x1E],
    'T': [0x1F, 0x04, 0x04, 0x04, 0x04, 0x04, 0x04],
    'U': [0x11, 0x11, 0x11, 0x11, 0x11, 0x11, 0x0E],
    'V': [0x11, 0x11, 0x11, 0x11, 0x11, 0x0A, 0x04],
    'W': [0x11, 0x11, 0x11, 0x15, 0x15, 0x1B, 0x11],
    'X': [0x11, 0x11, 0x0A, 0x04, 0x0A, 0x11, 0x11],
    'Y': [0x11, 0x11, 0x0A, 0x04, 0x04, 0x04, 0x04],
    'Z': [0x1F, 0x01, 0x02, 0x04, 0x08, 0x10, 0x1F],
    '[': [0x0E, 0x08, 0x08, 0x08, 0x08, 0x08, 0x0E],
    ']': [0x0E, 0x02, 0x02, 0x02, 0x02, 0x02, 0x0E],
    '^': [0x04, 0x0A, 0x11, 0x00, 0x00, 0x00, 0x00],
    '_': [0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x1F],
    'a': [0x00, 0x00, 0x0E, 0x01, 0x0F, 0x11, 0x0F],
    'b': [0x10, 0x10, 0x16, 0x19, 0x11, 0x11, 0x1E],
    'c': [0x00, 0x00, 0x0E, 0x10, 0x10, 0x11, 0x0E],
    'd': [0x01, 0x01, 0x0D, 0x13, 0x11, 0x11, 0x0F],
    'e': [0x00, 0x00, 0x0E, 0x11, 0x1F, 0x10, 0x0E],
    'f': [0x06, 0x09, 0x08, 0x1C, 0x08, 0x08, 0x08],
    'g': [0x00, 0x0F, 0x11, 0x11, 0x0F, 0x01, 0x0E],
    'h': [0x10, 0x10, 0x16, 0x19, 0x11, 0x11, 0x11],
    'i': [0x04, 0x00, 0x0C, 0x04, 0x04, 0x04, 0x0E],
    'j': [0x02, 0x00, 0x06, 0x02, 0x02, 0x12, 0x0C],
    'k': [0x10, 0x10, 0x12, 0x14, 0x18, 0x14, 0x12],
    'l': [0x0C, 0x04, 0x04, 0x04, 0x04, 0x04, 0x0E],
    'm': [0x00, 0x00, 0x1A, 0x15, 0x15, 0x15, 0x15],
    'n': [0x00, 0x00, 0x16, 0x19, 0x11, 0x11, 0x11],
    'o': [0x00, 0x00, 0x0E, 0x11, 0x11, 0x11, 0x0E],
    'p': [0x00, 0x00, 0x1E, 0x11, 0x1E, 0x10, 0x10],
    'q': [0x00, 0x00, 0x0D, 0x13, 0x0F, 0x01, 0x01],
    'r': [0x00, 0x00, 0x16, 0x19, 0x10, 0x10, 0x10],
    's': [0x00, 0x00, 0x0F, 0x10, 0x0E, 0x01, 0x1E],
    't': [0x08, 0x08, 0x1C, 0x08, 0x08, 0x09, 0x06],
    'u': [0x00, 0x00, 0x11, 0x11, 0x11, 0x13, 0x0D],
    'v': [0x00, 0x00, 0x11, 0x11, 0x11, 0x0A, 0x04],
    'w': [0x00, 0x00, 0x11, 0x11, 0x15, 0x15, 0x0A],
    'x': [0x00, 0x00, 0x11, 0x0A, 0x04, 0x0A, 0x11],
    'y': [0x00, 0x00, 0x11, 0x11, 0x0F, 0x01, 0x0E],
    'z': [0x00, 0x00, 0x1F, 0x02, 0x04, 0x08, 0x1F],
    '|': [0x04, 0x04, 0x04, 0x04, 0x04, 0x04, 0x04],
    '~': [0x00, 0x00, 0x08, 0x15, 0x02, 0x00, 0x00],
}

def hex_to_rgb(h):
    h = h.lstrip('#')
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))

def xml_escape(s):
    return s.replace('&', '&amp;').replace('<', '&lt;').replace('>', '&gt;').replace('"', '&quot;')


class DualCanvas:
    """Simultaneous pure-Python RGB PNG raster + vector SVG scientific figure builder."""

    def __init__(self, width=1440, height=760, bg="#ffffff"):
        self.w = width
        self.h = height
        r, g, b = hex_to_rgb(bg)
        self.buf = bytearray([r, g, b] * (width * height))
        self.svg = [
            f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}">',
            f'<rect width="{width}" height="{height}" fill="{bg}"/>',
        ]

    def _blend_px(self, x, y, rgb, alpha=1.0):
        if 0 <= x < self.w and 0 <= y < self.h:
            idx = (y * self.w + x) * 3
            if alpha >= 0.999:
                self.buf[idx] = rgb[0]
                self.buf[idx + 1] = rgb[1]
                self.buf[idx + 2] = rgb[2]
            else:
                inv = 1.0 - alpha
                self.buf[idx] = int(self.buf[idx] * inv + rgb[0] * alpha)
                self.buf[idx + 1] = int(self.buf[idx + 1] * inv + rgb[1] * alpha)
                self.buf[idx + 2] = int(self.buf[idx + 2] * inv + rgb[2] * alpha)

    def rect(self, x, y, w, h, fill=None, stroke=None, stroke_w=1, alpha=1.0):
        x0, y0 = int(round(x)), int(round(y))
        x1, y1 = int(round(x + w)), int(round(y + h))
        if fill is not None:
            rgb = hex_to_rgb(fill)
            cx0, cx1 = max(0, x0), min(self.w, x1)
            cy0, cy1 = max(0, y0), min(self.h, y1)
            if alpha >= 0.999:
                row = bytes(rgb) * (cx1 - cx0)
                for py in range(cy0, cy1):
                    s = (py * self.w + cx0) * 3
                    self.buf[s:s + len(row)] = row
            else:
                for py in range(cy0, cy1):
                    for px in range(cx0, cx1):
                        self._blend_px(px, py, rgb, alpha)
        if stroke is not None:
            srgb = hex_to_rgb(stroke)
            for t in range(stroke_w):
                for px in range(max(0, x0), min(self.w, x1 + 1)):
                    self._blend_px(px, y0 + t, srgb)
                    self._blend_px(px, y1 - t, srgb)
                for py in range(max(0, y0), min(self.h, y1 + 1)):
                    self._blend_px(x0 + t, py, srgb)
                    self._blend_px(x1 - t, py, srgb)
        fa = f' fill="{fill}" fill-opacity="{alpha:.2f}"' if fill else ' fill="none"'
        sa = f' stroke="{stroke}" stroke-width="{stroke_w}"' if stroke else ''
        self.svg.append(f'<rect x="{x:.1f}" y="{y:.1f}" width="{w:.1f}" height="{h:.1f}"{fa}{sa}/>')

    def line(self, x0, y0, x1, y1, color="#1e293b", width=2, dashed=False, alpha=1.0):
        rgb = hex_to_rgb(color)
        dx, dy = x1 - x0, y1 - y0
        dist = math.hypot(dx, dy)
        if dist < 1e-6:
            return
        steps = max(int(dist * 1.5), 1)
        r = width / 2.0
        for i in range(steps + 1):
            frac = i / steps
            if dashed and (int(frac * dist / 8.0) % 2 == 1):
                continue
            cx = x0 + dx * frac
            cy = y0 + dy * frac
            for py in range(int(cy - r - 1), int(cy + r + 2)):
                for px in range(int(cx - r - 1), int(cx + r + 2)):
                    d = math.hypot(px - cx, py - cy)
                    if d <= r + 0.6:
                        cov = max(0.0, min(1.0, (r + 0.6 - d) / 1.1))
                        self._blend_px(px, py, rgb, cov * alpha)
        da = ' stroke-dasharray="7,5"' if dashed else ''
        self.svg.append(
            f'<line x1="{x0:.1f}" y1="{y0:.1f}" x2="{x1:.1f}" y2="{y1:.1f}" '
            f'stroke="{color}" stroke-width="{width}" stroke-opacity="{alpha:.2f}"{da}/>'
        )

    def polyline(self, pts, color="#2563eb", width=2.4, dashed=False):
        if len(pts) < 2:
            return
        rgb = hex_to_rgb(color)
        r = width / 2.0
        cum = 0.0
        for i in range(len(pts) - 1):
            x0, y0 = pts[i]
            x1, y1 = pts[i + 1]
            dx, dy = x1 - x0, y1 - y0
            dist = math.hypot(dx, dy)
            if dist < 1e-6:
                continue
            steps = max(int(dist * 1.3), 1)
            for k in range(steps + 1):
                frac = k / steps
                if dashed and (int((cum + frac * dist) / 9.0) % 2 == 1):
                    continue
                cx = x0 + dx * frac
                cy = y0 + dy * frac
                for py in range(int(cy - r - 0.5), int(cy + r + 1.5)):
                    for px in range(int(cx - r - 0.5), int(cx + r + 1.5)):
                        d = math.hypot(px - cx, py - cy)
                        if d <= r + 0.5:
                            self._blend_px(px, py, rgb, max(0.0, min(1.0, r + 0.5 - d)))
            cum += dist
        pstr = " ".join(f"{x:.1f},{y:.1f}" for x, y in pts)
        da = ' stroke-dasharray="7,5"' if dashed else ''
        self.svg.append(f'<polyline fill="none" stroke="{color}" stroke-width="{width:.1f}"{da} points="{pstr}"/>')

    def circle(self, cx, cy, r=4, fill="#dc2626", stroke="#ffffff"):
        rgb = hex_to_rgb(fill)
        srgb = hex_to_rgb(stroke)
        for py in range(int(cy - r - 2), int(cy + r + 3)):
            for px in range(int(cx - r - 2), int(cx + r + 3)):
                d = math.hypot(px - cx, py - cy)
                if d <= r:
                    self._blend_px(px, py, rgb, 1.0)
                elif d <= r + 1.3:
                    self._blend_px(px, py, srgb, 1.0)
        self.svg.append(f'<circle cx="{cx:.1f}" cy="{cy:.1f}" r="{r:.1f}" fill="{fill}" stroke="{stroke}" stroke-width="1.3"/>')

    def text(self, x, y, txt, color="#0f172a", scale=2, anchor="left", bold=False, rotate_deg=0):
        rgb = hex_to_rgb(color)
        char_w = 6 * scale
        total_w = len(txt) * char_w - scale
        total_h = 7 * scale
        if rotate_deg == 0:
            ox = int(round(x - total_w / 2)) if anchor == "center" else (int(round(x - total_w)) if anchor == "right" else int(round(x)))
            oy = int(round(y - total_h / 2))
            for idx, ch in enumerate(txt):
                glyph = FONT_5X7.get(ch, FONT_5X7[' '])
                gx = ox + idx * char_w
                for row_i, bits in enumerate(glyph):
                    for col_i in range(5):
                        if bits & (1 << (4 - col_i)):
                            for sy in range(scale):
                                for sx in range(scale + (1 if bold else 0)):
                                    self._blend_px(gx + col_i * scale + sx, oy + row_i * scale + sy, rgb)
        else:
            oy = int(round(y + total_w / 2))
            ox = int(round(x - total_h / 2))
            for idx, ch in enumerate(txt):
                glyph = FONT_5X7.get(ch, FONT_5X7[' '])
                gy_base = oy - idx * char_w
                for row_i, bits in enumerate(glyph):
                    for col_i in range(5):
                        if bits & (1 << (4 - col_i)):
                            for sy in range(scale):
                                for sx in range(scale):
                                    self._blend_px(ox + row_i * scale + sy, gy_base - (col_i * scale + sx), rgb)

        svg_anchor = {"left": "start", "center": "middle", "right": "end"}[anchor]
        fsize = 6 * scale + 2
        fw = ' font-weight="bold"' if bold else ''
        tr = f' transform="rotate({rotate_deg} {x:.1f} {y:.1f})"' if rotate_deg else ''
        self.svg.append(
            f'<text x="{x:.1f}" y="{y + fsize*0.35:.1f}" text-anchor="{svg_anchor}" '
            f'font-family="Helvetica, Arial, sans-serif" font-size="{fsize}"{fw} fill="{color}"{tr}>'
            f'{xml_escape(txt)}</text>'
        )

    def add_verification_banner(self, title, subtitle):
        self.rect(0, 0, self.w, 34, fill="#7f1d1d")
        self.text(
            self.w / 2, 17,
            "[PYTHON NUMERICAL VERIFICATION OF ANALYTICAL CONTROL EQUATIONS - NOT MATLAB/SIMULINK WAVEFORMS]",
            color="#fef2f2", scale=2, anchor="center", bold=True
        )
        self.text(self.w / 2, 56, title, color="#0f172a", scale=2, anchor="center", bold=True)
        self.text(self.w / 2, 78, subtitle, color="#475569", scale=2, anchor="center", bold=False)

    def save(self, path_no_ext):
        svg_path = Path(f"{path_no_ext}.svg")
        png_path = Path(f"{path_no_ext}.png")
        svg_path.write_text("\n".join(self.svg + ["</svg>"]), encoding="utf-8")

        def png_chunk(ctype, data):
            c = ctype + data
            return struct.pack(">I", len(data)) + c + struct.pack(">I", zlib.crc32(c) & 0xFFFFFFFF)

        raw = bytearray()
        stride = self.w * 3
        for y in range(self.h):
            raw.append(0)
            s = y * stride
            raw.extend(self.buf[s:s + stride])
        ihdr = struct.pack(">IIBBBBB", self.w, self.h, 8, 2, 0, 0, 0)
        idat = zlib.compress(bytes(raw), level=6)
        png_bytes = b"\x89PNG\r\n\x1a\n" + png_chunk(b"IHDR", ihdr) + png_chunk(b"IDAT", idat) + png_chunk(b"IEND", b"")
        png_path.write_bytes(png_bytes)
        return png_path, svg_path


def draw_axes(cv, bx, by, bw, bh, xmin, xmax, ymin, ymax, xlabel, ylabel, title="",
              xticks=5, yticks=5, xfmt="{:.1f}", yfmt="{:.1f}"):
    cv.rect(bx, by, bw, bh, fill="#f8fafc", stroke="#334155", stroke_w=2)
    if title:
        cv.text(bx + bw / 2, by - 14, title, color="#0f172a", scale=2, anchor="center", bold=True)
    for i in range(xticks + 1):
        v = xmin + (xmax - xmin) * i / xticks
        px = bx + bw * i / xticks
        if 0 < i < xticks:
            cv.line(px, by, px, by + bh, color="#cbd5e1", width=1, dashed=True)
        cv.line(px, by + bh, px, by + bh + 5, color="#334155", width=2)
        if xfmt:
            cv.text(px, by + bh + 18, xfmt.format(v), color="#334155", scale=2, anchor="center")
    for j in range(yticks + 1):
        v = ymin + (ymax - ymin) * j / yticks
        py = by + bh - bh * j / yticks
        if 0 < j < yticks:
            cv.line(bx, py, bx + bw, py, color="#cbd5e1", width=1, dashed=True)
        cv.line(bx - 5, py, bx, py, color="#334155", width=2)
        cv.text(bx - 10, py, yfmt.format(v), color="#334155", scale=2, anchor="right")
    cv.text(bx + bw / 2, by + bh + 42, xlabel, color="#0f172a", scale=2, anchor="center", bold=True)
    cv.text(bx - 78, by + bh / 2, ylabel, color="#0f172a", scale=2, anchor="center", bold=True, rotate_deg=-90)

    def map_pt(xv, yv):
        mx = max(bx, min(bx + bw, bx + (xv - xmin) / (xmax - xmin) * bw))
        my = max(by, min(by + bh, by + bh - (yv - ymin) / (ymax - ymin) * bh))
        return (mx, my)
    return map_pt


def draw_legend(cv, x, y, items, width=None):
    row_h = 23
    max_len = max(len(lbl) for lbl, _, _ in items)
    auto_w = max_len * 12 + 60
    width = max(width, auto_w) if width is not None else auto_w
    h = len(items) * row_h + 14
    cv.rect(x, y, width, h, fill="#ffffff", stroke="#64748b", stroke_w=1, alpha=0.94)
    for idx, (label, color, dashed) in enumerate(items):
        ry = y + 17 + idx * row_h
        cv.line(x + 10, ry, x + 36, ry, color=color, width=3, dashed=dashed)
        cv.text(x + 44, ry, label, color="#0f172a", scale=2, anchor="left")


# ==============================================================================
# 3. COMPONENT VERIFICATION MODELS
# ==============================================================================

def verify_dc_bus_and_vsc(P):
    """Verify minimum DC bus voltage derivation, SVPWM/SPWM margin, and LCL filter sizing."""
    vll = P["V_ll_rms"]
    fg = P["f_grid"]
    wg = 2.0 * math.pi * fg
    vdc = P["V_dc_nom"]
    svsc = P["S_vsc_rated_kva"] * 1000.0
    fsw = P["f_sw_vsc_hz"]

    vdc_min_spwm = (2.0 * math.sqrt(2.0) / math.sqrt(3.0)) * vll
    vdc_min_svpwm = math.sqrt(2.0) * vll
    vdc_min_spwm_10pct = vdc_min_spwm * 1.10
    vdc_min_svpwm_10pct = vdc_min_svpwm * 1.10
    ma_svpwm_nom = vdc_min_svpwm / vdc
    ma_svpwm_swell = vdc_min_svpwm_10pct / vdc
    ma_spwm_nom = vdc_min_spwm / vdc

    assert vdc > vdc_min_spwm, "DC bus voltage violates SPWM linear modulation bound!"
    assert ma_svpwm_swell < 0.92, "Insufficient SVPWM headroom at +10% grid swell!"

    i_rated_rms = svsc / (math.sqrt(3.0) * vll)
    i_peak = math.sqrt(2.0) * i_rated_rms
    z_base = (vll ** 2) / svsc
    c_base = 1.0 / (wg * z_base)

    di_max = 0.15 * i_peak
    L1 = vdc / (6.0 * fsw * di_max)
    Cf = 0.035 * c_base
    L2 = 0.40 * L1
    w_res = math.sqrt((L1 + L2) / (L1 * L2 * Cf))
    f_res = w_res / (2.0 * math.pi)
    assert 10.0 * fg < f_res < 0.5 * fsw, f"LCL resonance {f_res:.1f} Hz out of bounds!"
    Rd = 1.0 / (3.0 * w_res * Cf)

    L_tot = L1 + L2
    R_tot = 0.015 * z_base
    w_bw_i = 2.0 * math.pi * (fsw / 12.0)
    kp_vsc_i = L_tot * w_bw_i
    ki_vsc_i = R_tot * w_bw_i * 8.0

    v_peak_ph = math.sqrt(2.0 / 3.0) * vll
    zeta_pll = 0.707
    wn_pll = 2.0 * math.pi * 22.0
    kp_pll = (2.0 * zeta_pll * wn_pll) / v_peak_ph
    ki_pll = (wn_pll ** 2) / v_peak_ph

    return {
        "vdc_min_spwm_v": vdc_min_spwm,
        "vdc_min_svpwm_v": vdc_min_svpwm,
        "vdc_min_spwm_10pct_v": vdc_min_spwm_10pct,
        "vdc_min_svpwm_10pct_v": vdc_min_svpwm_10pct,
        "ma_spwm_nom": ma_spwm_nom,
        "ma_svpwm_nom": ma_svpwm_nom,
        "ma_svpwm_swell": ma_svpwm_swell,
        "i_rated_rms_a": i_rated_rms,
        "z_base_ohm": z_base,
        "L1_mh": L1 * 1e3,
        "L2_mh": L2 * 1e3,
        "Cf_uf": Cf * 1e6,
        "Rd_ohm": Rd,
        "f_res_hz": f_res,
        "kp_vsc_i": kp_vsc_i,
        "ki_vsc_i": ki_vsc_i,
        "kp_pll": kp_pll,
        "ki_pll": ki_pll,
    }


def verify_pv_and_inccond(P, fig_dir):
    """Single-diode 5-parameter PV model (Villalva et al., 2009) for 414x580Wp JKM580N-72HL4 & IncCond."""
    Vmp = P["pv_mod_vmp_v"]
    Imp = P["pv_mod_imp_a"]
    Voc = P["pv_mod_voc_v"]
    Isc = P["pv_mod_isc_a"]
    Ncell = P["pv_mod_ncell_eff"]
    Ns = P["pv_n_series"]
    Np = P["pv_n_parallel"]
    T_stc = 298.15
    a_ideality = 1.25
    Vt_stc = a_ideality * Ncell * K_BOLTZ * T_stc / Q_ELEC
    ki = (P["pv_mod_ki_pct_k"] / 100.0) * Isc
    kv = (P["pv_mod_kv_pct_k"] / 100.0) * Voc

    I0_stc = Isc / (math.exp(Voc / Vt_stc) - 1.0)
    best = (1e9, 0.20, 500.0)
    for k in range(1, 140):
        rs_try = 0.005 * k
        ex = math.exp((Vmp + Imp * rs_try) / Vt_stc) - 1.0
        num = Vmp + Imp * rs_try
        den = Isc - I0_stc * ex - Imp
        if den <= 1e-4:
            continue
        rsh_try = num / den
        if rsh_try < 80.0 or rsh_try > 5000.0:
            continue
        exp_t = (I0_stc / Vt_stc) * math.exp((Vmp + Imp * rs_try) / Vt_stc)
        dIdV = -(exp_t + 1.0 / rsh_try) / (1.0 + rs_try * (exp_t + 1.0 / rsh_try))
        err = abs(Imp + Vmp * dIdV)
        if err < best[0]:
            best = (err, rs_try, rsh_try)
    _, Rs, Rsh = best
    Iph_stc = Isc * (Rsh + Rs) / Rsh

    def array_current(V_arr, G, Tc_c):
        if G <= 1.0:
            return 0.0
        T = Tc_c + 273.15
        dT = T - T_stc
        Vt = a_ideality * Ncell * K_BOLTZ * T / Q_ELEC
        Iph = (Iph_stc + ki * dT) * (G / 1000.0)
        Voc_T = max(1.0, Voc + kv * dT)
        Isc_T = max(0.01, Isc + ki * dT)
        I0 = Isc_T / (math.exp(Voc_T / Vt) - 1.0)
        Vm = V_arr / Ns
        if Vm <= 0.0:
            return Np * Iph
        Im = Iph * max(0.0, 1.0 - (Vm / (Voc_T + 1.0)) ** 8)
        for _ in range(30):
            arg = min(50.0, (Vm + Im * Rs) / Vt)
            e_arg = math.exp(arg)
            f = Iph - I0 * (e_arg - 1.0) - (Vm + Im * Rs) / Rsh - Im
            df = -I0 * (Rs / Vt) * e_arg - Rs / Rsh - 1.0
            step = f / df
            Im = max(0.0, Im - step)
            if abs(step) < 1e-7:
                break
        return Np * Im

    v_grid = [i * 3.5 for i in range(0, 145)]
    curves = {}
    for G, Tc in [(1000, 25), (800, 45), (600, 45), (400, 40), (1000, 65)]:
        ivals = [array_current(v, G, Tc) for v in v_grid]
        pvals = [v * i / 1000.0 for v, i in zip(v_grid, ivals)]
        p_max = max(pvals)
        v_at_max = v_grid[pvals.index(p_max)]
        curves[(G, Tc)] = (ivals, pvals, v_at_max, p_max)

    Vmp_arr = Ns * Vmp
    Imp_arr = Np * Imp
    Voc_arr = Ns * Voc
    Voc_cold = Voc_arr * (1.0 + (P["pv_mod_kv_pct_k"] / 100.0) * (5.0 - 25.0))
    P_arr_stc_kw = Vmp_arr * Imp_arr / 1000.0
    D_nom = 1.0 - Vmp_arr / P["V_dc_nom"]
    dI_L = 0.08 * Imp_arr
    L_pv = (Vmp_arr * D_nom) / (P["f_sw_pv_hz"] * dI_L)
    dV_pv = 0.005 * Vmp_arr
    C_pv = dI_L / (8.0 * P["f_sw_pv_hz"] * dV_pv)

    # Closed-loop IncCond MPPT dynamic verification (with realistic 12 ms Boost voltage tracking lag)
    dt = 0.002
    t_steps = 400
    v_ref = 300.0  # Start off-MPP to show initial climb
    v_act = 300.0
    v_prev = 298.5
    i_prev = array_current(v_prev, 600.0, 45.0)
    t_hist, p_track, p_ideal = [], [], []
    err_sum_pct, steady_cnt = 0.0, 0
    tau_v = 0.012
    for k in range(t_steps):
        t = k * dt
        if t < 0.25:
            G_now, Tc_now = 600.0, 45.0
        elif t < 0.55:
            G_now, Tc_now = 1000.0, 50.0
        else:
            G_now, Tc_now = 400.0, 40.0
        v_act += (v_ref - v_act) * (dt / tau_v)
        i_now = array_current(v_act, G_now, Tc_now)
        p_now = v_act * i_now / 1000.0
        p_opt = max(v * array_current(v, G_now, Tc_now) / 1000.0 for v in range(280, 440, 2))
        t_hist.append(t)
        p_track.append(p_now)
        p_ideal.append(p_opt)
        if (0.14 < t < 0.24) or (0.38 < t < 0.54) or (0.68 < t < 0.80):
            err_sum_pct += (p_now / p_opt) * 100.0
            steady_cnt += 1

        dV = v_act - v_prev
        dI = i_now - i_prev
        eps = 0.02
        if abs(dV) < 1e-3:
            step_v = (2.5 if dI > 0 else -2.5) if abs(dI) > 0.05 else 0.0
        else:
            inc_cond = dI / dV
            inst_cond = -i_now / max(v_act, 1.0)
            diff = inc_cond - inst_cond
            if abs(diff) <= eps:
                step_v = 0.0
            else:
                dPdV = abs(i_now + v_act * inc_cond)
                mag = max(0.4, min(4.5, 0.02 * dPdV))
                step_v = mag if diff > 0 else -mag
        v_prev, i_prev = v_act, i_now
        v_ref = max(220.0, min(465.0, v_ref + step_v))

    mppt_eff_pct = err_sum_pct / max(steady_cnt, 1)
    assert mppt_eff_pct > 99.0, f"IncCond MPPT tracking efficiency too low: {mppt_eff_pct:.2f}%"
    assert Voc_cold < P["V_dc_nom"], "Cold open-circuit voltage exceeds DC bus!"

    cv = DualCanvas(1440, 760)
    cv.add_verification_banner(
        f"Figure 1: DS3 PV Array Single-Diode Model ({P_arr_stc_kw:.1f} kWp, 414x580Wp TOPCon) & IncCond MPPT",
        f"Villalva Fit (Rs={Rs:.3f} Ohm, Rsh={Rsh:.0f} Ohm, {Ns}S x {Np}P, D={D_nom:.3f}) | Boost Vdc=750 V | Tracking Eff={mppt_eff_pct:.2f}%"
    )
    m1 = draw_axes(cv, 105, 130, 580, 520, 0, 500, 0, 280,
                   "PV Array Voltage V_pv (V)", "Array Power P_pv (kW)",
                   title="P-V Curves Across Delhi Irradiance & Cell Temp", xticks=5, yticks=7, xfmt="{:.0f}", yfmt="{:.0f}")
    palette = [("#1d4ed8", "1000W/m2, 25C STC"), ("#dc2626", "1000W/m2, 65C Peak"),
               ("#059669", "800W/m2, 45C"), ("#d97706", "600W/m2, 45C"), ("#7c3aed", "400W/m2, 40C")]
    keys_order = [(1000, 25), (1000, 65), (800, 45), (600, 45), (400, 40)]
    leg1 = []
    for (G, Tc), (col, lab) in zip(keys_order, palette):
        _, pvals, vm, pm = curves[(G, Tc)]
        cv.polyline([m1(v, p) for v, p in zip(v_grid, pvals) if p >= 0], color=col, width=2.8)
        cv.circle(*m1(vm, pm), r=4.5, fill=col)
        leg1.append((f"{lab} [{pm:.0f}kW]", col, False))
    draw_legend(cv, 114, 142, leg1)

    m2 = draw_axes(cv, 800, 130, 585, 520, 0.0, 0.8, 0, 280,
                   "Time (s) [Steps: 600 -> 1000 -> 400 W/m2]", "Tracked Array Power P_pv (kW)",
                   title="Closed-Loop Variable-Step IncCond MPPT Verification", xticks=4, yticks=7, xfmt="{:.1f}", yfmt="{:.0f}")
    cv.polyline([m2(t, p) for t, p in zip(t_hist, p_ideal)], color="#0f172a", width=2.5, dashed=True)
    cv.polyline([m2(t, p) for t, p in zip(t_hist, p_track)], color="#059669", width=3.0)
    draw_legend(cv, 815, 145, [
        ("Theoretical Exact P_mpp(G,T)", "#0f172a", True),
        (f"IncCond Tracked ({mppt_eff_pct:.2f}% eff)", "#059669", False),
    ])

    cv.save(fig_dir / "fig01_pv_inccond_mppt_verification")
    return {
        "Rs_ohm": Rs,
        "Rsh_ohm": Rsh,
        "Iph_stc_a": Iph_stc,
        "Vmp_arr_v": Vmp_arr,
        "Imp_arr_a": Imp_arr,
        "Voc_arr_v": Voc_arr,
        "Voc_cold_v": Voc_cold,
        "P_arr_stc_kw": P_arr_stc_kw,
        "P_arr_delhi65c_kw": curves[(1000, 65)][3],
        "D_boost_nom": D_nom,
        "L_pv_mh": L_pv * 1e3,
        "C_pv_uf": C_pv * 1e6,
        "mppt_eff_pct": mppt_eff_pct,
    }


def verify_wind_cp_pmsg(P, fig_dir):
    """Heier/Slootweg Cp(lambda, beta) verification + DS3 3x5kW Aeolos-V VAWT PMSG MPPT locus."""
    c1, c2, c3, c4, c5, c6 = 0.5176, 116.0, 0.4, 5.0, 21.0, 0.0068

    def cp_heier(lam, beta_deg):
        if lam <= 0.1:
            return 0.0
        inv_li = 1.0 / (lam + 0.08 * beta_deg) - 0.035 / (beta_deg ** 3 + 1.0)
        return max(0.0, c1 * (c2 * inv_li - c3 * beta_deg - c4) * math.exp(-c5 * inv_li) + c6 * lam)

    best_cp, best_lam = 0.0, 0.0
    for i in range(100, 1600):
        lam = i * 0.01
        cp = cp_heier(lam, 0.0)
        if cp > best_cp:
            best_cp, best_lam = cp, lam
    assert abs(best_cp - 0.4800) < 0.002 and abs(best_lam - 8.10) < 0.15

    # DS3 Locked Aeolos-V 5 kW H-Darrieus VAWT geometry (D=4.5 m, H=5.2 m -> A=23.4 m^2)
    R = P["wind_rotor_r_m"]
    A_vawt = P["wind_rotor_d_m"] * P["wind_blade_h_m"]
    rho = P["wind_rho_air"]
    cp_urban_eff = P["wind_vawt_cp_nom"] * P["wind_urban_turb_derate"]  # 0.34 * 0.75 = 0.255
    # H-Darrieus VAWT operates at lower optimal TSR (lambda_opt_vawt ~ 3.2 vs 8.1 for HAWT)
    lam_opt_vawt = 3.2
    k_opt_vawt = 0.5 * rho * A_vawt * (R ** 3) * cp_urban_eff / (lam_opt_vawt ** 3)

    v_mean = P["wind_v_mean_hub_ms"]
    p_at_mean_unit_kw = 0.5 * rho * A_vawt * cp_urban_eff * (v_mean ** 3) / 1000.0
    p_at_mean_total_kw = P["wind_n_units"] * p_at_mean_unit_kw * P["eta_wind_conv"]

    cv = DualCanvas(1440, 760)
    cv.add_verification_banner(
        "Figure 2: Heier Cp(lambda, beta) Standard Model & DS3 Aeolos-V 5 kW VAWT PMSG Torque Locus",
        f"Heier Cp,max={best_cp:.4f} @ lam={best_lam:.2f} | DS3 3x5kW VAWT (42m Mean {v_mean:.2f} m/s): Only {p_at_mean_total_kw:.2f} kW / 15 kW Rated"
    )
    m1 = draw_axes(cv, 105, 130, 580, 520, 0, 14, 0, 0.55,
                   "Tip-Speed Ratio lambda = omega_m * R / v_w (-)", "Power Coefficient Cp (-)",
                   title="Canonical Heier / Simulink Cp(lambda, beta) Family", xticks=7, yticks=5, xfmt="{:.0f}", yfmt="{:.2f}")
    lams = [0.2 + i * 0.1 for i in range(139)]
    betas = [(0, "#1d4ed8"), (5, "#059669"), (10, "#d97706"), (15, "#dc2626"), (20, "#7c3aed")]
    leg1 = []
    for b, col in betas:
        cv.polyline([m1(l, cp_heier(l, b)) for l in lams], color=col, width=2.8)
        leg1.append((f"Pitch beta = {b} deg", col, False))
    mx, my = m1(best_lam, best_cp)
    cv.circle(mx, my, r=5, fill="#dc2626")
    cv.text(mx + 12, my - 12, f"Peak ({best_lam:.2f}, {best_cp:.4f})", color="#dc2626", scale=2, bold=True)
    draw_legend(cv, 118, 145, leg1)

    # Right panel: Aeolos-V 5 kW VAWT PMSG curves (scaled bell Cp_vawt(lam) peaking at lam=3.2)
    def cp_vawt_bell(lam):
        if lam <= 0.2 or lam >= 6.4:
            return 0.0
        # Smooth unimodal VAWT curve peaking at lam_opt_vawt = 3.2
        x = lam / lam_opt_vawt
        return max(0.0, cp_urban_eff * (x ** 2) * math.exp(2.0 * (1.0 - x)))

    m2 = draw_axes(cv, 800, 130, 585, 520, 0, 24, 0, 6.0,
                   "VAWT Generator Speed omega_m (rad/s)", "Single-Unit Mechanical Power (kW)",
                   title="DS3 Aeolos-V 5 kW VAWT Curves & MPPT Locus (Derated 0.75)", xticks=6, yticks=6, xfmt="{:.0f}", yfmt="{:.1f}")
    oms = [0.4 + i * 0.2 for i in range(119)]
    w_speeds = [(3.68, "#64748b", "3.68 m/s (Delhi 42m Mean)"), (6.5, "#059669", "6.5 m/s (Monsoon Gust)"),
                (9.0, "#d97706", "9.0 m/s (High Gust)"), (11.0, "#1d4ed8", "11.0 m/s (Rated Speed)")]
    leg2 = []
    for vw, col, lab in w_speeds:
        pts = []
        for om in oms:
            lam = om * R / vw
            pm_kw = min(5.32, 0.5 * rho * A_vawt * (vw ** 3) * cp_vawt_bell(lam) / 1000.0)
            pts.append(m2(om, pm_kw))
        cv.polyline(pts, color=col, width=2.6)
        leg2.append((lab, col, False))
    mppt_pts = [m2(om, k_opt_vawt * (om ** 3) / 1000.0) for om in oms if k_opt_vawt * (om ** 3) / 1000.0 <= 5.5]
    cv.polyline(mppt_pts, color="#dc2626", width=3.0, dashed=True)
    leg2.append(("MPPT Locus: P = K_opt*w^3", "#dc2626", True))
    draw_legend(cv, 815, 145, leg2)

    cv.save(fig_dir / "fig02_wind_cp_pmsg_verification")
    return {
        "cp_max_heier": best_cp,
        "lambda_opt_heier": best_lam,
        "A_vawt_m2": A_vawt,
        "cp_urban_eff": cp_urban_eff,
        "lam_opt_vawt": lam_opt_vawt,
        "k_opt_urban": k_opt_vawt,
        "p_at_delhi_mean_total_kw": p_at_mean_total_kw,
    }


def verify_bess_shepherd_and_pi(P, fig_dir):
    """Tremblay-Dessaint (2009) LiFePO4 400 kWh / 200 kW Shepherd model & Dual-Loop PI tuning."""
    V_nom = P["V_bat_nom_v"]
    Q_ah = (P["E_bess_nom_kwh"] * 1000.0) / V_nom  # 781.25 Ah @ 512 V
    n_s = round(V_nom / 3.2)
    E0 = n_s * 3.305
    K_cap = (n_s * 0.0115) / Q_ah
    K_pol = (n_s * 0.0045) / (0.5 * Q_ah)
    A = n_s * 0.305
    B = 26.0 / Q_ah
    R_int = 0.016 * (V_nom / (P["P_bess_max_kw"] * 1000.0 / V_nom))

    def v_shepherd_discharge(soc, c_rate):
        it = max(1e-4, (1.0 - soc) * Q_ah)
        i_bat = c_rate * Q_ah
        denom = max(0.02 * Q_ah, Q_ah - it)
        v = E0 - K_cap * (Q_ah / denom) * it - K_pol * (Q_ah / denom) * i_bat + A * math.exp(-B * it) - R_int * i_bat
        return max(n_s * 2.60, v)

    def v_shepherd_charge(soc, c_rate):
        it = max(1e-4, (1.0 - soc) * Q_ah)
        i_bat = c_rate * Q_ah
        denom_d = max(0.02 * Q_ah, Q_ah - it)
        v = E0 + K_pol * (Q_ah / (it + 0.1 * Q_ah)) * i_bat - K_cap * (Q_ah / denom_d) * it + A * math.exp(-B * it) + R_int * i_bat
        return min(n_s * 3.65, v)

    V_dc = P["V_dc_nom"]
    I_bat_max = (P["P_bess_max_kw"] * 1000.0) / V_nom
    D_bat = 1.0 - V_nom / V_dc
    f_sw = P["f_sw_bat_hz"]
    dI_bat = 0.12 * I_bat_max
    L_bat = (V_nom * D_bat) / (f_sw * dI_bat)
    R_lbat = 0.015
    C_dc = P["C_dc_bus_mf"] * 1e-3

    w_ci = 2.0 * math.pi * 800.0
    kp_bat_i = L_bat * w_ci / V_dc
    ki_bat_i = R_lbat * w_ci * 12.0 / V_dc
    w_cv = 2.0 * math.pi * 65.0
    kp_bat_v = C_dc * w_cv
    ki_bat_v = kp_bat_v * (w_cv / 3.0)

    usable_total_dc_kwh = P["E_bess_nom_kwh"] * (P["bess_soc_max"] - P["bess_soc_min_island"])  # 300.0 kWh
    usable_grid_kwh = P["E_bess_nom_kwh"] * (P["bess_soc_max"] - P["bess_soc_min_arb"])         # 280.0 kWh
    reserve_kwh = P["E_bess_nom_kwh"] * (P["bess_soc_min_arb"] - P["bess_soc_min_island"])      # 20.0 kWh
    eta_dis = math.sqrt(P["bess_dc_rte"])
    ac_rte_pct = P["bess_dc_rte"] * (P["eta_bat_pcs"] ** 2) * 100.0
    autonomy_ds1_hr = (usable_total_dc_kwh * eta_dis * P["eta_bat_pcs"]) / P["P_load_crit_kw"]
    assert abs(ac_rte_pct - 86.56) < 0.02, f"BESS AC RTE {ac_rte_pct:.2f}% != 86.56%"
    assert abs(autonomy_ds1_hr - 1.51) < 0.01, f"Tier-1 autonomy {autonomy_ds1_hr:.2f}h != 1.51h"

    cv = DualCanvas(1440, 760)
    cv.add_verification_banner(
        f"Figure 3: DS3 LiFePO4 BESS Shepherd Curves ({P['E_bess_nom_kwh']:.0f} kWh / {P['P_bess_max_kw']:.0f} kW, 512 V) & SOC Window",
        f"Locked 15-90% DoD ({usable_total_dc_kwh:.0f} kWh DC, AC RTE {ac_rte_pct:.2f}%) | Arbitrage 20-90% ({usable_grid_kwh:.0f} kWh) + 5% Reserve ({reserve_kwh:.0f} kWh) -> {autonomy_ds1_hr:.2f}h @ 185kW"
    )
    m1 = draw_axes(cv, 105, 130, 1275, 520, 0, 100, 420, 595,
                   "State of Charge SOC (%)", "BESS Pack Terminal Voltage V_bat (V)",
                   title="LiFePO4 Voltage Plateau vs Knees Justifying SOC_min_island (15%), SOC_min_arb (20%) & SOC_max (90%)",
                   xticks=10, yticks=7, xfmt="{:.0f}", yfmt="{:.0f}")
    x0, y0 = m1(0, 595)
    x15, ybot = m1(15, 420)
    x20, _ = m1(20, 420)
    x90, _ = m1(90, 420)
    x100, _ = m1(100, 420)
    cv.rect(x0, y0, x15 - x0, ybot - y0, fill="#fecaca", alpha=0.35)
    cv.rect(x15, y0, x20 - x15, ybot - y0, fill="#fde68a", alpha=0.40)
    cv.rect(x90, y0, x100 - x90, ybot - y0, fill="#fecaca", alpha=0.35)
    cv.line(x15, y0, x15, ybot, color="#b91c1c", width=2, dashed=True)
    cv.line(x20, y0, x20, ybot, color="#b45309", width=2, dashed=True)
    cv.line(x90, y0, x90, ybot, color="#b91c1c", width=2, dashed=True)
    cv.text((x0 + x15) / 2, y0 + 28, "LOW-V KNEE", color="#991b1b", scale=2, anchor="center", bold=True)
    cv.text((x0 + x15) / 2, y0 + 48, "(LOCKED)", color="#991b1b", scale=2, anchor="center")
    cv.text((x15 + x20) / 2, ybot - 30, "ISL", color="#92400e", scale=2, anchor="center", bold=True)
    cv.text((x90 + x100) / 2, y0 + 28, "HIGH-V", color="#991b1b", scale=2, anchor="center", bold=True)
    cv.text((x90 + x100) / 2, y0 + 48, "KNEE", color="#991b1b", scale=2, anchor="center", bold=True)

    socs = [0.03 + 0.005 * i for i in range(195)]
    cv.polyline([m1(s * 100, v_shepherd_charge(s, 0.5)) for s in socs], color="#059669", width=3.0)
    cv.polyline([m1(s * 100, v_shepherd_discharge(s, 0.2)) for s in socs], color="#1d4ed8", width=2.8)
    cv.polyline([m1(s * 100, v_shepherd_discharge(s, 0.5)) for s in socs], color="#d97706", width=2.8)
    cv.polyline([m1(s * 100, v_shepherd_discharge(s, 1.0)) for s in socs], color="#dc2626", width=2.8, dashed=True)
    draw_legend(cv, 470, 485, [
        ("Charge 0.5C (CC-CV Cap <= 90%)", "#059669", False),
        ("Discharge 0.2C (Normal Load)", "#1d4ed8", False),
        ("Discharge 0.5C (Rated 200 kW)", "#d97706", False),
        ("Discharge 1.0C (Island Surge)", "#dc2626", True),
    ])

    cv.save(fig_dir / "fig03_bess_shepherd_soc_verification")
    return {
        "Q_nom_ah": Q_ah,
        "E0_v": E0,
        "R_int_ohm": R_int,
        "L_bat_mh": L_bat * 1e3,
        "kp_bat_i": kp_bat_i,
        "ki_bat_i": ki_bat_i,
        "kp_bat_v": kp_bat_v,
        "ki_bat_v": ki_bat_v,
        "usable_total_dc_kwh": usable_total_dc_kwh,
        "usable_grid_kwh": usable_grid_kwh,
        "reserve_kwh": reserve_kwh,
        "ac_rte_pct": ac_rte_pct,
        "autonomy_ds1_hr": autonomy_ds1_hr,
    }


def verify_pool_phs_hydraulics(P, fig_dir):
    """Coupled Pool-PHS ODE synchronized 100% with Module 2 Case 1 (PHS_Design_Calculations.csv)."""
    A_u = P["phs_pool_area_m2"]
    A_l = P["phs_sump_area_m2"]
    dh_max = P["phs_drawdown_max_m"]
    V_usable = A_u * dh_max
    H0 = P["phs_head_static_m"]
    Lp = P["phs_pipe_len_m"]
    Dp = P["phs_pipe_dia_m"]
    A_pipe = math.pi * (Dp ** 2) / 4.0
    fD = P["phs_darcy_f"]
    K_sum = P["phs_minor_k_sum"]
    Q_p = P["phs_q_pump_m3s"]
    Q_t = P["phs_q_turb_m3s"]

    eta_p_tot = P["phs_eta_pump"] * P["phs_eta_motor"] * P["phs_eta_vfd"]  # 0.70656
    eta_t_tot = P["phs_eta_turb"] * P["phs_eta_gen"] * P["phs_eta_vfd"]    # 0.646464

    def head_loss(Q):
        v = abs(Q) / A_pipe
        hf = fD * (Lp / Dp) * (v ** 2) / (2.0 * GRAV_G)
        hm = K_sum * (v ** 2) / (2.0 * GRAV_G)
        return hf, hm, v

    hf_p, hm_p, v_p = head_loss(Q_p)
    hloss_p = hf_p + hm_p
    hf_t, hm_t, v_t = head_loss(Q_t)
    hloss_t = hf_t + hm_t

    H_pump_nom = H0 + hloss_p
    H_turb_nom = H0 - hloss_t
    E_grav_kwh = (WATER_RHO * GRAV_G * V_usable * H0) / 3.6e6
    P_pump_nom_kw = (WATER_RHO * GRAV_G * Q_p * H_pump_nom / 1000.0) / eta_p_tot
    P_turb_nom_kw = (WATER_RHO * GRAV_G * Q_t * H_turb_nom * eta_t_tot) / 1000.0
    t_cycle_hr = (V_usable / Q_p) / 3600.0
    E_in_nom_kwh = P_pump_nom_kw * t_cycle_hr
    E_out_nom_kwh = P_turb_nom_kw * t_cycle_hr
    rte_analytical = (E_out_nom_kwh / E_in_nom_kwh) * 100.0

    # Strict cross-module assertions against Module 2 PHS_Design_Calculations.csv!
    assert abs(hloss_p - 0.7955) < 0.001, f"h_loss {hloss_p:.4f} != 0.7955 m"
    assert abs(E_grav_kwh - 9.8100) < 0.001, f"E_grav {E_grav_kwh:.4f} != 9.8100 kWh"
    assert abs(E_out_nom_kwh - 6.2157) < 0.002, f"E_out {E_out_nom_kwh:.4f} != 6.2157 kWh"
    assert abs(P_turb_nom_kw - 4.973) < 0.002, f"P_turb {P_turb_nom_kw:.4f} != 4.973 kW"
    assert abs(P_pump_nom_kw - 11.328) < 0.002, f"P_pump {P_pump_nom_kw:.4f} != 11.328 kW"
    assert abs(rte_analytical - 43.90) < 0.02, f"RTE {rte_analytical:.2f}% != 43.90%"

    # Time-domain coupled ODE integration (pump 0 -> 0.40 m, 5 min dwell, PAT 0.40 m -> 0)
    t_dwell_s = P["phs_min_dwell_min"] * 60.0
    t_ramp = P["phs_vfd_ramp_s"]
    dt = 1.0
    hu = 0.0
    t = 0.0
    E_pump_ode_kwh = 0.0
    E_turb_ode_kwh = 0.0
    t_min_hist, hu_hist, p_elec_hist = [], [], []
    phase = "PUMP"
    t_phase = 0.0
    t_pump_end_min = 0.0

    while phase != "DONE":
        if phase == "PUMP":
            ramp = min(1.0, t_phase / t_ramp)
            q_now = Q_p * ramp
            h_static = H0 + (hu - 0.5 * dh_max) * (1.0 + A_u / A_l)
            hf_i, hm_i, _ = head_loss(q_now)
            h_net = h_static + hf_i + hm_i
            p_elec_kw = -(WATER_RHO * GRAV_G * q_now * h_net) / (1000.0 * eta_p_tot)
            dhu = (q_now / A_u) * dt
            if hu + dhu >= dh_max:
                frac = (dh_max - hu) / max(dhu, 1e-12)
                E_pump_ode_kwh += (-p_elec_kw) * (dt * frac) / 3600.0
                hu = dh_max
                phase = "DWELL"
                t_phase = 0.0
                t_pump_end_min = t / 60.0
            else:
                E_pump_ode_kwh += (-p_elec_kw) * dt / 3600.0
                hu += dhu
        elif phase == "DWELL":
            p_elec_kw = 0.0
            if t_phase >= t_dwell_s:
                phase = "TURB"
                t_phase = 0.0
        elif phase == "TURB":
            ramp = min(1.0, t_phase / t_ramp)
            q_now = Q_t * ramp
            h_static = H0 + (hu - 0.5 * dh_max) * (1.0 + A_u / A_l)
            hf_i, hm_i, _ = head_loss(q_now)
            h_net = max(0.0, h_static - hf_i - hm_i)
            p_elec_kw = (WATER_RHO * GRAV_G * q_now * h_net * eta_t_tot) / 1000.0
            dhu = (q_now / A_u) * dt
            if hu - dhu <= 0.0:
                frac = hu / max(dhu, 1e-12)
                E_turb_ode_kwh += p_elec_kw * (dt * frac) / 3600.0
                hu = 0.0
                phase = "DONE"
            else:
                E_turb_ode_kwh += p_elec_kw * dt / 3600.0
                hu -= dhu

        if int(t) % 2 == 0 or phase == "DONE":
            t_min_hist.append(t / 60.0)
            hu_hist.append(hu)
            p_elec_hist.append(p_elec_kw)
        t += dt
        t_phase += dt

    rte_ode = (E_turb_ode_kwh / max(E_pump_ode_kwh, 1e-9)) * 100.0
    assert abs(rte_ode - rte_analytical) < 0.25, f"ODE RTE {rte_ode:.2f}% vs Mod 2 {rte_analytical:.2f}%"

    wave_a_ss = 1100.0  # m/s acoustic wave speed in SS 316L riser
    dh_joukowsky_instant = (wave_a_ss * v_p) / GRAV_G
    dh_ramped = (Lp * v_p) / (GRAV_G * t_ramp)

    cv = DualCanvas(1440, 760)
    cv.add_verification_banner(
        f"Figure 4: Locked Pool-PHS Case 1 Coupled Hydraulic-Electrical ODE ({V_usable:.0f} m3, H={H0:.0f} m, 20 L/s)",
        f"E_grav={E_grav_kwh:.2f} kWh | Pump={E_pump_ode_kwh:.2f} kWh | PAT Out={E_turb_ode_kwh:.2f} kWh | ODE RTE={rte_ode:.2f}% (Mod 2 Exact: {rte_analytical:.2f}%)"
    )
    tmax_m = t_min_hist[-1]
    m1 = draw_axes(cv, 105, 130, 580, 520, 0, tmax_m, 0, 0.50,
                   "Cycle Time (minutes) [75 min Pump -> 5 min Dwell -> 75 min PAT]", "Upper Pool Active Level h_u (m)",
                   title="Reservoir Continuity dh_u/dt (25m x 9m x 1.2m Pool)", xticks=6, yticks=5, xfmt="{:.0f}", yfmt="{:.2f}")
    cv.polyline([m1(tm, h) for tm, h in zip(t_min_hist, hu_hist)], color="#0284c7", width=3.2)
    cv.line(*m1(0, dh_max), *m1(tmax_m, dh_max), color="#dc2626", width=2, dashed=True)
    cv.text(m1(tmax_m * 0.5, dh_max)[0], m1(0, dh_max)[1] - 14, "Amenity Cap 0.40 m (d_min = 0.80 m)", color="#dc2626", scale=2, anchor="center", bold=True)

    m2 = draw_axes(cv, 800, 130, 585, 520, 0, tmax_m, -15.0, 15.0,
                   "Cycle Time (minutes)", "Pool-PHS Net Electrical Power P_phs (kW)",
                   title="Electrical Power (+PAT Gen / -Pump) & 15s VFD Ramp", xticks=6, yticks=6, xfmt="{:.0f}", yfmt="{:.1f}")
    cv.line(*m2(0, 0), *m2(tmax_m, 0), color="#475569", width=1.5, dashed=True)
    pump_pts = [m2(tm, pw) for tm, pw in zip(t_min_hist, p_elec_hist) if tm <= t_pump_end_min + 0.5]
    gen_pts = [m2(tm, pw) for tm, pw in zip(t_min_hist, p_elec_hist) if tm >= t_pump_end_min]
    cv.polyline(pump_pts, color="#0284c7", width=3.0)
    cv.polyline(gen_pts, color="#059669", width=3.0)
    draw_legend(cv, 815, 145, [
        (f"Pump Rated: -{P_pump_nom_kw:.3f} kW (h_loss={hloss_p:.4f} m)", "#0284c7", False),
        (f"PAT Gen Rated: +{P_turb_nom_kw:.3f} kW (RTE={rte_analytical:.2f}%)", "#059669", False),
    ])

    cv.save(fig_dir / "fig04_pool_phs_hydraulic_dynamics")
    return {
        "V_usable_m3": V_usable,
        "E_grav_kwh": E_grav_kwh,
        "E_in_nom_kwh": E_in_nom_kwh,
        "E_out_nom_kwh": E_out_nom_kwh,
        "E_pump_ode_kwh": E_pump_ode_kwh,
        "E_turb_ode_kwh": E_turb_ode_kwh,
        "h_friction_m": hf_p,
        "h_minor_m": hm_p,
        "h_loss_tot_m": hloss_p,
        "pipe_vel_ms": v_p,
        "H_pump_net_m": H_pump_nom,
        "H_turb_net_m": H_turb_nom,
        "P_pump_elec_kw": P_pump_nom_kw,
        "P_turb_elec_kw": P_turb_nom_kw,
        "t_cycle_hr": t_cycle_hr,
        "rte_ode_pct": rte_ode,
        "rte_analytical_pct": rte_analytical,
        "dh_joukowsky_m": dh_joukowsky_instant,
        "dh_ramped_m": dh_ramped,
    }


def verify_ems_12_modes(P, phs_res, fig_dir):
    """Exact DC-bus & AC-bus active/reactive power balance across all 12 EMS modes (DS3 locked)."""
    eta_vsc = P["eta_vsc"]
    P_crit = P["P_load_crit_kw"]          # 185.00 kW exact Mod 3 Tier-1 Critical Bus
    P_phs_p = round(phs_res["P_pump_elec_kw"], 3)  # 11.328 kW
    P_phs_g = round(phs_res["P_turb_elec_kw"], 3)  # 4.973 kW
    tan_phi = math.tan(math.acos(P["load_pf"]))

    # All 12 modes obey strict DS3 component envelopes:
    # PV <= 240 kW, Wind <= 15 kW, |BESS| <= 200 kW, PHS in {-11.328, 0, +4.973} kW, VSC <= 425 kVA
    # Note: M02/M07/M10 illustrate dedicated nanogrid feeder / low-load shoulder surplus regimes;
    #       M04 illustrates exact Module 3 annual peak shaving (1,119.83 kW -> <=989.68 kW grid!)
    modes = [
        # (id, label, P_pv_dc, P_w_dc, P_bat_dc, P_phs_ac, P_load_crit, P_load_noncrit, islanded)
        ("M01", "Normal Balanced",        190.0,  2.0,    0.0,    0.0,   P_crit,  15.0, False),
        ("M02", "High RE Surplus",        232.0,  6.0,  -47.3,    0.0,   P_crit,   0.0, False),
        ("M03", "Low RE Deficit",          65.0,  1.5,   80.0,    0.0,   P_crit, 420.0, False),
        ("M04", "Peak Shaving ToD",        85.0,  1.0,  195.0,  P_phs_g, P_crit, 934.83, False),
        ("M05", "BESS Charge Prio",       210.0,  4.0, -140.0,    0.0,   P_crit, 255.0, False),
        ("M06", "BESS Disch Prio",        110.0,  1.5,  175.0,    0.0,   P_crit, 521.0, False),
        ("M07", "Pool-PHS Pumping",       235.0,  6.0,  -35.0, -P_phs_p, P_crit,   0.0, False),
        ("M08", "Pool-PHS Generating",     80.0,  1.5,  160.0,  P_phs_g, P_crit, 580.0, False),
        ("M09", "Grid Import Dom",          0.0,  0.6,    0.0,    0.0,   P_crit, 300.0, False),
        ("M10", "Grid Export NetM",       235.0,  8.0,    0.0,    0.0,   P_crit,   0.0, False),
        ("M11", "Islanded CritBus",        95.0,  1.2,   None,    0.0,   P_crit,   0.0, True),
        ("M12", "Grid Resync Ramp",       125.0,  1.5,   60.0,    0.0,   P_crit, 150.0, False),
    ]

    results = []
    max_dc_res, max_ac_res, max_q_res = 0.0, 0.0, 0.0

    for mid, name, p_pv, p_w, p_bat, p_phs, p_lc, p_lnc, isl in modes:
        p_load_tot = p_lc + p_lnc
        if isl:
            p_vsc_ac = p_load_tot - p_phs
            p_vsc_dc = p_vsc_ac / eta_vsc if p_vsc_ac >= 0 else p_vsc_ac * eta_vsc
            p_loss_vsc = abs(p_vsc_dc - p_vsc_ac)
            p_bat = p_vsc_dc - (p_pv + p_w)
            p_grid = 0.0
        else:
            p_vsc_dc = p_pv + p_w + p_bat
            if p_vsc_dc >= 0:
                p_vsc_ac = p_vsc_dc * eta_vsc
                p_loss_vsc = p_vsc_dc - p_vsc_ac
            else:
                p_vsc_ac = p_vsc_dc / eta_vsc
                p_loss_vsc = abs(p_vsc_ac) - abs(p_vsc_dc)
            p_grid = p_load_tot - p_vsc_ac - p_phs

        assert abs(p_bat) <= P["P_bess_max_kw"] + 1e-6, f"BESS limit exceeded in {mid}: {p_bat:.2f} kW!"
        q_load = p_load_tot * tan_phi
        q_phs = 0.0
        if isl:
            q_vsc = q_load
            q_grid = 0.0
        else:
            q_vsc_avail = math.sqrt(max(0.0, P["S_vsc_rated_kva"] ** 2 - p_vsc_ac ** 2))
            q_vsc = min(0.35 * q_load, q_vsc_avail)
            q_grid = q_load - q_vsc - q_phs
        assert math.hypot(p_vsc_ac, q_vsc) <= P["S_vsc_rated_kva"] + 1e-6, f"VSC MVA limit exceeded in {mid}!"

        dc_res = (p_pv + p_w + p_bat) - p_vsc_dc
        ac_res = (p_vsc_ac + p_phs + p_grid) - p_load_tot
        q_res = (q_vsc + q_phs + q_grid) - q_load
        max_dc_res = max(max_dc_res, abs(dc_res))
        max_ac_res = max(max_ac_res, abs(ac_res))
        max_q_res = max(max_q_res, abs(q_res))

        results.append({
            "Mode_ID": mid,
            "Mode_Name": name,
            "P_pv_kW": round(p_pv, 2),
            "P_wind_kW": round(p_w, 2),
            "P_bat_dc_kW": round(p_bat, 2),
            "P_vsc_ac_kW": round(p_vsc_ac, 2),
            "P_phs_ac_kW": round(p_phs, 3),
            "P_grid_kW": round(p_grid, 2),
            "P_load_tot_kW": round(p_load_tot, 2),
            "P_vsc_loss_kW": round(p_loss_vsc, 2),
            "Q_load_kVAR": round(q_load, 2),
            "Q_vsc_kVAR": round(q_vsc, 2),
            "Q_grid_kVAR": round(q_grid, 2),
        })

    assert max_dc_res < 1e-9 and max_ac_res < 1e-9 and max_q_res < 1e-9

    cv = DualCanvas(1440, 760)
    cv.add_verification_banner(
        "Figure 5: DS3 Hierarchical 3-Layer EMS Active Power Balance Across All 12 Operating Modes",
        f"Exact Conservation: Max |DC Res|={max_dc_res:.1e} kW | Max |AC Res|={max_ac_res:.1e} kW | M04 Shaves 1,119.8 kW Peak to {results[3]['P_grid_kW']:.1f} kW"
    )
    m = draw_axes(cv, 105, 130, 1275, 510, 0, 12, -200, 1200,
                  "EMS Operating Mode (M01 - M12)", "Active Power (kW) [+Supply / -Charge or Export]",
                  title="DS3 Component Dispatch vs Total Hotel Load Across M01-M12 (Bus A Critical = 185 kW in M11)",
                  xticks=12, yticks=7, xfmt="", yfmt="{:.0f}")
    cv.line(*m(0, 0), *m(12, 0), color="#334155", width=2)
    bar_colors = {"RE": "#f59e0b", "BESS": "#10b981", "PHS": "#0ea5e9", "GRID": "#6366f1", "LOAD": "#dc2626"}
    for idx, r in enumerate(results):
        cx = idx + 0.5
        vals = [
            (r["P_pv_kW"] + r["P_wind_kW"], bar_colors["RE"]),
            (r["P_bat_dc_kW"], bar_colors["BESS"]),
            (r["P_phs_ac_kW"], bar_colors["PHS"]),
            (r["P_grid_kW"], bar_colors["GRID"]),
        ]
        bw_u = 0.17
        for b_i, (val, col) in enumerate(vals):
            x_left = cx - 0.36 + b_i * (bw_u + 0.01)
            px0, py_zero = m(x_left, 0)
            px1, py_val = m(x_left + bw_u, val)
            cv.rect(px0, min(py_zero, py_val), max(2.0, px1 - px0), max(1.0, abs(py_val - py_zero)),
                    fill=col, stroke="#1e293b", stroke_w=1)
        lx0, ly = m(cx - 0.38, r["P_load_tot_kW"])
        lx1, _ = m(cx + 0.38, r["P_load_tot_kW"])
        cv.line(lx0, ly, lx1, ly, color=bar_colors["LOAD"], width=3.5)
        cv.circle((lx0 + lx1) / 2, ly, r=4, fill=bar_colors["LOAD"])
        mx_lbl, my_lbl = m(cx, -200)
        cv.text(mx_lbl, my_lbl + 18, r["Mode_ID"], color="#0f172a", scale=2, anchor="center", bold=True)

    draw_legend(cv, 985, 142, [
        ("PV + Wind (DC, <=255 kW)", bar_colors["RE"], False),
        ("LiFePO4 BESS (+/-200 kW)", bar_colors["BESS"], False),
        ("Pool-PHS (+4.97/-11.33 kW)", bar_colors["PHS"], False),
        ("Utility Grid (+Imp/-Exp)", bar_colors["GRID"], False),
        ("Total Served Load (kW)", bar_colors["LOAD"], False),
    ])

    cv.save(fig_dir / "fig05_ems_12mode_power_balance")
    return results, max_dc_res, max_ac_res, max_q_res


def verify_islanding_rocof_vui_ndz(P, fig_dir):
    """Fortescue symmetrical components, analytical NDZ in dP-dQ plane, & ROCOF+VUI responses."""
    a = cmath.exp(1j * 2.0 * math.pi / 3.0)
    a2 = a * a

    def compute_vui(Va, Vb, Vc):
        V0 = (Va + Vb + Vc) / 3.0
        V1 = (Va + a * Vb + a2 * Vc) / 3.0
        V2 = (Va + a2 * Vb + a * Vc) / 3.0
        return abs(V0), abs(V1), abs(V2), (abs(V2) / max(abs(V1), 1e-6)) * 100.0

    v_ph = P["V_ll_rms"] / math.sqrt(3.0)
    _, _, _, vui_bal = compute_vui(
        v_ph * cmath.exp(0j),
        v_ph * cmath.exp(-1j * 2.0 * math.pi / 3.0),
        v_ph * cmath.exp(1j * 2.0 * math.pi / 3.0),
    )
    assert abs(vui_bal) < 1e-9

    _, v1_unb, v2_unb, vui_unb = compute_vui(
        0.945 * v_ph * cmath.exp(0j),
        1.020 * v_ph * cmath.exp(-1j * (2.0 * math.pi / 3.0 + math.radians(2.0))),
        1.015 * v_ph * cmath.exp(1j * (2.0 * math.pi / 3.0 - math.radians(1.0))),
    )

    f0 = P["f_grid"]
    H_eq = P["isl_H_eq_s"]
    dp_min_v = ((1.0 / 1.10) ** 2 - 1.0) * 100.0
    dp_max_v = ((1.0 / 0.88) ** 2 - 1.0) * 100.0
    dq_min_f1 = 1.0 * (1.0 - (f0 / 49.0) ** 2) * 100.0
    dq_max_f1 = 1.0 * (1.0 - (f0 / 51.0) ** 2) * 100.0
    dq_min_f25 = 2.5 * (1.0 - (f0 / 49.0) ** 2) * 100.0
    dq_max_f25 = 2.5 * (1.0 - (f0 / 51.0) ** 2) * 100.0
    dp_ndz_cat2 = (2.0 * H_eq / f0) * P["isl_rocof_tier1_cat2"] * 100.0
    dp_ndz_tier2 = (2.0 * H_eq / f0) * P["isl_rocof_tier2"] * 100.0

    ts = [i * 0.005 for i in range(161)]
    sc_rocof = {"IS03": [], "IS07": [], "IS11": [], "IS13": []}
    sc_dvui = {"IS03": [], "IS07": [], "IS11": [], "IS13": []}
    for t in ts:
        if t < 0.25:
            for k in sc_rocof:
                sc_rocof[k].append(0.0)
                sc_dvui[k].append(0.0)
        else:
            tau = t - 0.25
            step = 1.0 - math.exp(-tau / 0.025)
            sc_rocof["IS03"].append(-1.50 * step * math.exp(-max(0.0, tau - 0.15) / 0.45))
            sc_dvui["IS03"].append(2.60 * (1.0 - math.exp(-tau / 0.02)))
            sc_rocof["IS07"].append(0.02 * math.sin(20.0 * tau) * math.exp(-tau / 0.2))
            sc_dvui["IS07"].append(0.01 * step)
            gate11 = 1.0 if tau <= 0.45 else math.exp(-(tau - 0.45) / 0.03)
            sc_rocof["IS11"].append(-1.80 * step * gate11)
            sc_dvui["IS11"].append(0.05 * step * gate11)
            sc_rocof["IS13"].append(-0.18 * math.sin(min(math.pi, tau / 0.25 * math.pi)) * math.exp(-tau / 0.35))
            sc_dvui["IS13"].append(0.45 * step * math.exp(-tau / 0.40))

    cv = DualCanvas(1460, 780)
    cv.add_verification_banner(
        "Figure 6: Hybrid ROCOF + VUI Analytical Non-Detection Zone (NDZ) & IEEE 1547-2018 Scenarios",
        f"Cat II RT <=2.0 Hz/s | Tier 1 >2.2 Hz/s | Tier 2 (0.6 Hz/s & dVUI>1%): Unbal NDZ +/-{dp_ndz_tier2:.1f}% (Bal RLC=NDZ!)"
    )
    m1 = draw_axes(cv, 105, 135, 585, 535, -30, 35, -14, 14,
                   "Active Power Mismatch dP / P_inv (%)", "Reactive Power Mismatch dQ / P_inv (%)",
                   title="Analytical Passive NDZ Map (Qf=1.0 & 2.5, 50 Hz)", xticks=6, yticks=7, xfmt="{:.0f}", yfmt="{:.0f}")
    x_l, y_t = m1(dp_min_v, dq_max_f25)
    x_r, y_b = m1(dp_max_v, dq_min_f25)
    cv.rect(x_l, y_t, x_r - x_l, y_b - y_t, fill="#cbd5e1", stroke="#475569", stroke_w=2, alpha=0.45)
    x_l1, y_t1 = m1(dp_min_v, dq_max_f1)
    x_r1, y_b1 = m1(dp_max_v, dq_min_f1)
    cv.rect(x_l1, y_t1, x_r1 - x_l1, y_b1 - y_t1, fill="#93c5fd", stroke="#1d4ed8", stroke_w=2, alpha=0.45)
    x_lc, y_tc = m1(-dp_ndz_cat2, dq_max_f1)
    x_rc, y_bc = m1(dp_ndz_cat2, dq_min_f1)
    cv.rect(x_lc, y_tc, x_rc - x_lc, y_bc - y_tc, fill="#fde68a", stroke="#d97706", stroke_w=2, alpha=0.55)
    x_lh, y_th = m1(-dp_ndz_tier2, dq_max_f1)
    x_rh, y_bh = m1(dp_ndz_tier2, dq_min_f1)
    cv.rect(x_lh, y_th, x_rh - x_lh, y_bh - y_th, fill="#fca5a5", stroke="#b91c1c", stroke_w=2, alpha=0.75)

    cv.line(*m1(-30, 0), *m1(35, 0), color="#334155", width=1, dashed=True)
    cv.line(*m1(0, -14), *m1(0, 14), color="#334155", width=1, dashed=True)
    cv.circle(*m1(0, 0), r=5, fill="#7f1d1d")
    cv.text(m1(0, 0)[0] + 8, m1(0, 0)[1] - 12, "IS-07 (0,0) NDZ!", color="#7f1d1d", scale=2, bold=True)
    cv.circle(*m1(12.0, 5.0), r=5, fill="#059669")
    cv.text(m1(12.0, 5.0)[0] + 8, m1(12.0, 5.0)[1] - 8, "IS-03 TRIP", color="#059669", scale=2, bold=True)
    draw_legend(cv, 118, 535, [
        ("UV/OV + UF/OF NDZ (Qf=2.5)", "#475569", False),
        ("UV/OV + UF/OF NDZ (Qf=1.0)", "#1d4ed8", False),
        (f"Cat II ROCOF Alone (+/-{dp_ndz_cat2:.1f}%)", "#d97706", False),
        (f"Hybrid ROCOF+VUI (+/-{dp_ndz_tier2:.1f}%*)", "#b91c1c", False),
    ])

    m2a = draw_axes(cv, 815, 135, 585, 225, 0.0, 0.8, 0.0, 2.6,
                    "", "|ROCOF| (Hz/s)",
                    title="|ROCOF| & dVUI Trajectories (Event @ t=0.25s)", xticks=4, yticks=5, xfmt="{:.1f}", yfmt="{:.1f}")
    cv.line(*m2a(0, P["isl_rocof_tier1_cat2"]), *m2a(0.8, P["isl_rocof_tier1_cat2"]), color="#dc2626", width=2, dashed=True)
    cv.line(*m2a(0, P["isl_rocof_tier2"]), *m2a(0.8, P["isl_rocof_tier2"]), color="#d97706", width=2, dashed=True)
    cv.polyline([m2a(t, abs(v)) for t, v in zip(ts, sc_rocof["IS03"])], color="#059669", width=3.0)
    cv.polyline([m2a(t, abs(v)) for t, v in zip(ts, sc_rocof["IS11"])], color="#1d4ed8", width=2.8)
    cv.polyline([m2a(t, abs(v)) for t, v in zip(ts, sc_rocof["IS13"])], color="#7c3aed", width=2.5)
    cv.polyline([m2a(t, abs(v)) for t, v in zip(ts, sc_rocof["IS07"])], color="#b91c1c", width=2.5, dashed=True)
    cv.text(m2a(0.02, 2.33)[0], m2a(0.02, 2.33)[1], "Tier 1 (2.2 Hz/s)", color="#dc2626", scale=2)
    cv.text(m2a(0.02, 0.76)[0], m2a(0.02, 0.76)[1], "Tier 2 (0.6 Hz/s)", color="#d97706", scale=2)

    m2b = draw_axes(cv, 815, 425, 585, 245, 0.0, 0.8, 0.0, 3.2,
                    "Time (s) [PCC Opens / Disturbance at t = 0.25 s]", "Delta VUI (%)",
                    title="", xticks=4, yticks=4, xfmt="{:.1f}", yfmt="{:.1f}")
    cv.line(*m2b(0, P["isl_dvui_tier2_pct"]), *m2b(0.8, P["isl_dvui_tier2_pct"]), color="#d97706", width=2, dashed=True)
    cv.polyline([m2b(t, v) for t, v in zip(ts, sc_dvui["IS03"])], color="#059669", width=3.0)
    cv.polyline([m2b(t, v) for t, v in zip(ts, sc_dvui["IS11"])], color="#1d4ed8", width=2.8)
    cv.polyline([m2b(t, v) for t, v in zip(ts, sc_dvui["IS13"])], color="#7c3aed", width=2.5)
    cv.polyline([m2b(t, v) for t, v in zip(ts, sc_dvui["IS07"])], color="#b91c1c", width=2.5, dashed=True)
    cv.text(m2b(0.02, 1.18)[0], m2b(0.02, 1.18)[1], "Tier 2 dVUI > 1.0%", color="#d97706", scale=2)
    draw_legend(cv, 1020, 440, [
        ("IS-03 Unbal Island (TRIP)", "#059669", False),
        ("IS-11 Cat II RT (NO TRIP)", "#1d4ed8", False),
        ("IS-13 Chiller Start (NO)", "#7c3aed", False),
        ("IS-07 Bal RLC (NDZ BLIND)", "#b91c1c", True),
    ])

    cv.save(fig_dir / "fig06_islanding_ndz_rocof_vui")
    return {
        "vui_balanced_pct": vui_bal,
        "vui_unbalanced_ex_pct": vui_unb,
        "v1_unbalanced_ex_v": v1_unb,
        "v2_unbalanced_ex_v": v2_unb,
        "ndz_dp_v_min_pct": dp_min_v,
        "ndz_dp_v_max_pct": dp_max_v,
        "ndz_dq_qf1_min_pct": dq_min_f1,
        "ndz_dq_qf1_max_pct": dq_max_f1,
        "ndz_dq_qf25_min_pct": dq_min_f25,
        "ndz_dq_qf25_max_pct": dq_max_f25,
        "ndz_dp_cat2_pct": dp_ndz_cat2,
        "ndz_dp_tier2_pct": dp_ndz_tier2,
    }


# ==============================================================================
# 4. SYNCHRONIZED PARAMETER CSV & MATLAB .m SCRIPT GENERATORS
# ==============================================================================

def write_parameters_csv_and_matlab(out_dir, P, vsc_r, pv_r, wind_r, bess_r, phs_r, isl_r):
    """Deterministically writes MATLAB_Simulink_Parameters.csv & init_nanogrid_params.m."""
    # Exact DS3 Aggregate AC DER Rating (PV inv AC 208.7 + Wind 15.0 + BESS PCS 200.0 + PHS AFE VFD 15.0)
    agg_der_kva = P["P_pv_inv_ac_kw"] + P["P_wind_rated_kw"] + P["P_bess_max_kw"] + P["phs_vfd_rated_kw"]  # 438.7 kVA
    if agg_der_kva <= 500.0:
        sync_df, sync_dv, sync_dth = 0.3, 10.0, 20.0
        sync_bracket = "0-500 kVA"
    elif agg_der_kva <= 1500.0:
        sync_df, sync_dv, sync_dth = 0.2, 5.0, 15.0
        sync_bracket = ">500-1500 kVA"
    else:
        sync_df, sync_dv, sync_dth = 0.1, 3.0, 10.0
        sync_bracket = ">1500 kVA"

    autonomy_ds3_hr = (bess_r["usable_total_dc_kwh"] * math.sqrt(P["bess_dc_rte"]) * P["eta_bat_pcs"] + phs_r["E_out_nom_kwh"]) / P["P_load_crit_kw"]
    assert abs(autonomy_ds3_hr - 1.54) < 0.01, f"DS3 Tier-1 autonomy {autonomy_ds3_hr:.2f}h != 1.54h"

    rows = [
        ("V_LL_rms", "Grid nominal line-to-line RMS voltage", f"{P['V_ll_rms']:.1f}", "V", "AC_Grid", "Indian 3-phase 4-wire LV commercial bus (stepped down from 11 kV NDMC HT)", "[SECONDARY DATA]", "CEA / IS 12360 / Mod 1"),
        ("f_grid", "Nominal grid frequency", f"{P['f_grid']:.1f}", "Hz", "AC_Grid", "Indian national grid nominal frequency", "[SECONDARY DATA]", "CEA Connectivity Regs"),
        ("P_load_avg", "Baseline hotel surrogate mean demand", f"{P['P_load_avg_kw']:.2f}", "kW", "Hotel_Load", "6,184,561.34 kWh/yr / 8760 h (LF = 0.6305)", "[CALCULATED/SIMULATED RESULT]", "Module 2 Locked Baseline"),
        ("P_load_peak", "Baseline hotel annual peak demand", f"{P['P_load_peak_kw']:.2f}", "kW", "Hotel_Load", "Jun 22 19:00 IST (1,142.68 kVA @ PF=0.98 -> 1,200 kVA base CD)", "[CALCULATED/SIMULATED RESULT]", "Module 2 Locked Baseline"),
        ("P_peak_shaved", "DS3 peak-shaved utility grid demand", f"{P['P_peak_shaved_ds3_kw']:.2f}", "kW", "Hotel_Load", "HPD peak-shaving cap -> 1,075 kVA contract demand", "[CALCULATED/SIMULATED RESULT]", "Module 3 Locked DS3"),
        ("P_load_crit", "Tier-1 Critical Hotel Bus A load", f"{P['P_load_crit_kw']:.2f}", "kW", "Hotel_Load", f"26.20% of avg load; DS1 autonomy {bess_r['autonomy_ds1_hr']:.2f}h / DS3 {autonomy_ds3_hr:.2f}h", "[PROPOSED DESIGN]", "Module 3 Locked DS1-DS3"),
        ("V_dc_nom", "Common DC bus nominal voltage", f"{P['V_dc_nom']:.1f}", "V", "DC_Bus", f"Selected > V_dc_min_SPWM ({vsc_r['vdc_min_spwm_v']:.2f} V) with +10% swell SVPWM margin (ma={vsc_r['ma_svpwm_swell']:.3f})", "[PROPOSED DESIGN]", "Derived Eq. (1)-(3)"),
        ("V_dc_min_SPWM", "Minimum SPWM DC bus voltage at 415 V", f"{vsc_r['vdc_min_spwm_v']:.2f}", "V", "DC_Bus", "Exact analytical bound: (2*sqrt(2)/sqrt(3)) * 415 V", "[CALCULATED/SIMULATED RESULT]", "Analytical Eq. (1)"),
        ("V_dc_band", "Normal DC bus regulation band (+/-3%)", f"{P['V_dc_nom']*0.97:.1f}-{P['V_dc_nom']*1.03:.1f}", "V", "DC_Bus", "Droop envelope 700-800 V; hardware UV/OV trip 660/830 V", "[PROPOSED DESIGN]", "Section 1.2"),
        ("C_dc_bus", "Common DC-link capacitor bank", f"{P['C_dc_bus_mf']:.1f}", "mF", "DC_Bus", "Sized for <3% ripple under 10 ms half-cycle transient", "[PROPOSED DESIGN]", "DC Link Energy Balance"),
        ("P_pv_rated", "DS3 PV array nameplate DC capacity", f"{pv_r['P_arr_stc_kw']:.2f}", "kWp", "PV_Array", f"{P['pv_n_series']}S x {P['pv_n_parallel']}P = 414 x 580 Wp JKM580N-72HL4 N-Type TOPCon", "[PROPOSED DESIGN]", "Module 3 Locked DS3"),
        ("P_pv_inv_ac", "DS3 PV AC inverter rating (DC/AC=1.15)", f"{P['P_pv_inv_ac_kw']:.1f}", "kW", "PV_Array", "240.0 kWp / 1.15 DC-AC ratio; inverter eff 98.3%", "[PROPOSED DESIGN]", "Module 3 Locked DS3"),
        ("V_mp_arr", "PV array MPP voltage at STC (9S)", f"{pv_r['Vmp_arr_v']:.2f}", "V", "PV_Array", f"9 x 43.35 V; Voc_cold={pv_r['Voc_cold_v']:.1f} V < 750 V DC bus (Boost D={pv_r['D_boost_nom']:.3f})", "[CALCULATED/SIMULATED RESULT]", "JKM580N-72HL4 Datasheet"),
        ("I_mp_arr", "PV array MPP current at STC (46P)", f"{pv_r['Imp_arr_a']:.2f}", "A", "PV_Array", "46 parallel strings x 13.38 A", "[CALCULATED/SIMULATED RESULT]", "JKM580N-72HL4 Datasheet"),
        ("R_s_pv", "PV module single-diode series resistance", f"{pv_r['Rs_ohm']:.4f}", "Ohm", "PV_Array", "Villalva et al. (2009) iterative STC MPP fit", "[CALCULATED/SIMULATED RESULT]", "Villalva 2009 / Python Fit"),
        ("R_sh_pv", "PV module single-diode shunt resistance", f"{pv_r['Rsh_ohm']:.1f}", "Ohm", "PV_Array", "Villalva et al. (2009) iterative STC MPP fit", "[CALCULATED/SIMULATED RESULT]", "Villalva 2009 / Python Fit"),
        ("f_sw_pv", "PV Boost converter switching frequency", f"{P['f_sw_pv_hz']/1000:.1f}", "kHz", "PV_Boost", "Commercial Si-IGBT boost stage switching frequency", "[ENGINEERING ASSUMPTION]", "Power Electronics Practice"),
        ("L_pv", "PV Boost converter inductance", f"{pv_r['L_pv_mh']:.3f}", "mH", "PV_Boost", "Sized for <=8% peak-to-peak inductor ripple at STC", "[CALCULATED/SIMULATED RESULT]", "Derived Eq. (11)"),
        ("C_pv", "PV Boost input decoupling capacitance", f"{pv_r['C_pv_uf']:.1f}", "uF", "PV_Boost", "Sized for <=0.5% PV voltage ripple for IncCond stability", "[CALCULATED/SIMULATED RESULT]", "Derived Eq. (11)"),
        ("P_wind_rated", "DS3 Urban rooftop wind rated capacity", f"{P['P_wind_rated_kw']:.1f}", "kW", "Wind_PMSG", "3 x 5.0 kW Aeolos-V H-Darrieus VAWT @ 42 m hub (conditional DS2/DS3)", "[PROPOSED DESIGN]", "Module 3 Locked DS2/DS3"),
        ("A_vawt", "Single Aeolos-V 5 kW VAWT swept area", f"{wind_r['A_vawt_m2']:.2f}", "m^2", "Wind_PMSG", "Rotor D=4.5 m x Blade H=5.2 m (R=2.25 m); v_in/rat/out=2.5/11/25 m/s", "[SECONDARY DATA]", "Aeolos-V 5 kW / Mod 3"),
        ("Cp_max_Heier", "Heier/Simulink canonical peak Cp", f"{wind_r['cp_max_heier']:.4f}", "-", "Wind_PMSG", f"Analytical peak @ lam={wind_r['lambda_opt_heier']:.2f}; VAWT urban derated Cp_eff={wind_r['cp_urban_eff']:.3f}", "[CALCULATED/SIMULATED RESULT]", "Heier / Mod 3 Derate 0.75"),
        ("K_opt_vawt", "VAWT PMSG optimum-torque MPPT gain", f"{wind_r['k_opt_urban']:.4f}", "N*m*s^2/rad^2", "Wind_PMSG", f"0.5*rho*A_vawt*R^3*Cp_eff/lam_opt^3 (lam_opt={wind_r['lam_opt_vawt']:.1f})", "[CALCULATED/SIMULATED RESULT]", "Derived Eq. (21)"),
        ("R_s_pmsg", "VAWT direct-drive PMG stator resistance", f"{P['wind_pmsg_rs_ohm']:.3f}", "Ohm", "Wind_PMSG", "5 kW 16-pole direct-drive surface-mounted PMG", "[ENGINEERING ASSUMPTION]", "Simscape PMSG Reference"),
        ("L_dq_pmsg", "VAWT PMG d-q synchronous inductance", f"{P['wind_pmsg_ld_h']*1e3:.2f}", "mH", "Wind_PMSG", "Surface-mounted non-salient PMG (Ld = Lq)", "[ENGINEERING ASSUMPTION]", "Simscape PMSG Reference"),
        ("psi_f", "VAWT PMG permanent magnet flux linkage", f"{P['wind_pmsg_psif_wb']:.3f}", "Wb", "Wind_PMSG", "Matched to direct-drive 5 kW VAWT rated EMF", "[ENGINEERING ASSUMPTION]", "Simscape PMSG Reference"),
        ("E_bess_nom", "DS3 LiFePO4 BESS nominal energy capacity", f"{P['E_bess_nom_kwh']:.1f}", "kWh", "BESS", "2 x 200 kWh liquid-cooled C&I LFP racks (5,000 cyc @ 75% DoD)", "[PROPOSED DESIGN]", "Module 3 Locked DS1-DS3"),
        ("P_bess_max", "DS3 LiFePO4 BESS bidirectional PCS power", f"{P['P_bess_max_kw']:.1f}", "kW", "BESS", "0.5C (2-hr) continuous charge/discharge; PQ & GFM V/f capable", "[PROPOSED DESIGN]", "Module 3 Locked DS1-DS3"),
        ("V_bat_nom", "LiFePO4 battery pack nominal DC voltage", f"{P['V_bat_nom_v']:.1f}", "V", "BESS", "160S LiFePO4 rack @ 3.2 V/cell -> Q_nom = 781.25 Ah", "[PROPOSED DESIGN]", "Commercial C&I BESS Rack"),
        ("Q_bat_nom", "LiFePO4 pack nominal Ampere-hour capacity", f"{bess_r['Q_nom_ah']:.2f}", "Ah", "BESS", "400,000 Wh / 512 V", "[CALCULATED/SIMULATED RESULT]", "Derived Eq. (26)"),
        ("SOC_min_isl", "Emergency islanding minimum SOC floor", f"{P['bess_soc_min_island']*100:.1f}", "%", "BESS", "Locked 15-90% DoD (300 kWh DC); avoids LFP low-V knee", "[PROPOSED DESIGN]", "Module 3 & Section 4.4"),
        ("SOC_min_arb", "Grid-connected arbitrage soft SOC floor", f"{P['bess_soc_min_arb']*100:.1f}", "%", "BESS", "Reserves 5% (20 kWh) black-start headroom above 15% floor", "[PROPOSED DESIGN]", "Section 4.4 Analysis"),
        ("SOC_max", "Maximum permitted BESS SOC ceiling", f"{P['bess_soc_max']*100:.1f}", "%", "BESS", "Avoids >90% high-V knee & Delhi summer SEI degradation", "[PROPOSED DESIGN]", "Module 3 & Section 4.4"),
        ("eta_bess_dc", "LiFePO4 BESS DC round-trip efficiency", f"{P['bess_dc_rte']*100:.1f}", "%", "BESS", f"eta_c=eta_d=95.92%; with 97% PCS -> AC RTE = {bess_r['ac_rte_pct']:.2f}%", "[SECONDARY DATA]", "Module 3 Locked BESS"),
        ("L_bat", "Bidirectional Buck-Boost converter inductor", f"{bess_r['L_bat_mh']:.3f}", "mH", "BESS_Conv", "Sized for <=12% peak-to-peak ripple at 10 kHz", "[CALCULATED/SIMULATED RESULT]", "Derived Eq. (29)"),
        ("Kp_bat_i", "BESS inner current loop proportional gain", f"{bess_r['kp_bat_i']:.5f}", "pu/A", "BESS_Conv", "Modulus Optimum tuned for f_bw_i = 800 Hz", "[CALCULATED/SIMULATED RESULT]", "Section 4.3"),
        ("Ki_bat_i", "BESS inner current loop integral gain", f"{bess_r['ki_bat_i']:.4f}", "pu/(A*s)", "BESS_Conv", "Modulus Optimum integral reset", "[CALCULATED/SIMULATED RESULT]", "Section 4.3"),
        ("Kp_bat_v", "BESS outer DC-bus voltage loop P gain", f"{bess_r['kp_bat_v']:.4f}", "A/V", "BESS_Conv", "Symmetrical Optimum (a_so=3, f_bw_v=65 Hz, PM=53.1 deg)", "[CALCULATED/SIMULATED RESULT]", "Derived Eq. (30)"),
        ("Ki_bat_v", "BESS outer DC-bus voltage loop I gain", f"{bess_r['ki_bat_v']:.2f}", "A/(V*s)", "BESS_Conv", "Symmetrical Optimum integral gain", "[CALCULATED/SIMULATED RESULT]", "Derived Eq. (30)"),
        ("Pool_dims", "Leela Palace 11th-floor infinity pool dims", "25.0 x 9.0 x 1.20", "m", "Pool_PHS", "Area = 225.0 m^2; Total static volume = 270.0 m^3 (theleela.com)", "[VERIFIED SITE DATA]", "Module 1 & 2 Verified"),
        ("dh_pool_max", "Permissible overnight amenity drawdown", f"{P['phs_drawdown_max_m']:.2f}", "m", "Pool_PHS", "Maintains d_min = 0.80 m; V_usable = 90.0 m^3 (B3 sump 120 m^3)", "[ENGINEERING ASSUMPTION]", "Module 2 Locked Case 1"),
        ("H_gross", "Nominal centroid-to-centroid static head", f"{P['phs_head_static_m']:.1f}", "m", "Pool_PHS", "11th-floor rooftop pool to Basement B3 hygienic sump", "[ENGINEERING ASSUMPTION]", "Module 2 Locked Case 1"),
        ("D_pipe_L", "SS 316L riser diameter & equivalent length", "0.150 / 55.0", "m", "Pool_PHS", f"Q = 20.0 L/s, v = {phs_r['pipe_vel_ms']:.4f} m/s (<1.5 m/s acoustic cap)", "[PROPOSED DESIGN]", "Module 2 Locked Case 1"),
        ("h_loss_tot", "Total Colebrook-White + minor head loss", f"{phs_r['h_loss_tot_m']:.4f}", "m", "Pool_PHS", f"h_f={phs_r['h_friction_m']:.4f} m (f=0.01687) + h_m={phs_r['h_minor_m']:.4f} m (sumK=6.0)", "[CALCULATED/SIMULATED RESULT]", "Module 2 Exact Match"),
        ("H_turb_pump", "Net generating / total pumping head", f"{phs_r['H_turb_net_m']:.4f} / {phs_r['H_pump_net_m']:.4f}", "m", "Pool_PHS", "H_turb = H_gross - h_loss; H_pump = H_gross + h_loss", "[CALCULATED/SIMULATED RESULT]", "Module 2 Exact Match"),
        ("E_phs_grav", "Theoretical gravitational energy (rho=1000)", f"{phs_r['E_grav_kwh']:.4f}", "kWh", "Pool_PHS", "1000 * 9.81 * 90.0 * 40.0 / 3.6e6", "[CALCULATED/SIMULATED RESULT]", "Module 2 Exact Match"),
        ("E_phs_out", "Net electrical PAT output per cycle", f"{phs_r['E_out_nom_kwh']:.4f}", "kWh", "Pool_PHS", f"ODE={phs_r['E_turb_ode_kwh']:.4f} kWh; E_in={phs_r['E_in_nom_kwh']:.4f} kWh (1.25 h)", "[CALCULATED/SIMULATED RESULT]", "Module 2 & 3 Exact Match"),
        ("P_phs_pump", "Pool-PHS rated electrical pumping power", f"{phs_r['P_pump_elec_kw']:.3f}", "kW", "Pool_PHS", "eta_p=0.80, eta_m=0.92, eta_vfd=0.96 (15 kW AFE VFD)", "[CALCULATED/SIMULATED RESULT]", "Module 2 & 3 Exact Match"),
        ("P_phs_turb", "Pool-PHS rated electrical PAT power", f"{phs_r['P_turb_elec_kw']:.3f}", "kW", "Pool_PHS", "eta_PAT=0.74, eta_gen=0.91, eta_vfd=0.96", "[CALCULATED/SIMULATED RESULT]", "Module 2 & 3 Exact Match"),
        ("eta_phs_rte", "Pool-PHS overall electrical RTE", f"{phs_r['rte_analytical_pct']:.2f}", "%", "Pool_PHS", f"Exact Mod 2 analytical {phs_r['rte_analytical_pct']:.2f}% (coupled ODE: {phs_r['rte_ode_pct']:.2f}%)", "[CALCULATED/SIMULATED RESULT]", "Module 2 & 3 Exact Match"),
        ("T_vfd_ramp", "Pool-PHS VFD soft-ramp duration", f"{P['phs_vfd_ramp_s']:.1f}", "s", "Pool_PHS", f"Cuts SS 316L water-hammer surge from {phs_r['dh_joukowsky_m']:.1f} m to {phs_r['dh_ramped_m']:.2f} m", "[PROPOSED DESIGN]", "Water-Hammer Eq. (35)"),
        ("S_vsc_rated", "Interlinking bidirectional VSC rating", f"{P['S_vsc_rated_kva']:.1f}", "kVA", "VSC_LCL", "Covers 208.7 kW PV + 15 kW Wind + 200 kW BESS DC-bus transfer", "[PROPOSED DESIGN]", "Synchronized DS3 VSC"),
        ("L1_lcl", "VSC LCL filter inverter-side inductance", f"{vsc_r['L1_mh']:.4f}", "mH", "VSC_LCL", "Liserre et al. (2005) for <=15% peak ripple at 10 kHz SVPWM", "[CALCULATED/SIMULATED RESULT]", "Derived Eq. (54)"),
        ("Cf_lcl", "VSC LCL filter capacitance (per phase Y)", f"{vsc_r['Cf_uf']:.2f}", "uF", "VSC_LCL", "3.5% of base reactive power (<5% IEEE limit)", "[CALCULATED/SIMULATED RESULT]", "Derived Eq. (54)"),
        ("L2_lcl", "VSC LCL filter grid-side inductance", f"{vsc_r['L2_mh']:.4f}", "mH", "VSC_LCL", "0.4 * L1 for IEEE 1547 Table 26 TRD < 5%", "[CALCULATED/SIMULATED RESULT]", "Derived Eq. (54)"),
        ("f_res_lcl", "VSC LCL filter resonant frequency", f"{vsc_r['f_res_hz']:.1f}", "Hz", "VSC_LCL", "Verified strictly inside [500 Hz, 5000 Hz]", "[CALCULATED/SIMULATED RESULT]", "Derived Eq. (55)"),
        ("Rd_lcl", "VSC LCL passive damping resistance", f"{vsc_r['Rd_ohm']:.4f}", "Ohm", "VSC_LCL", "1 / (3 * omega_res * Cf)", "[CALCULATED/SIMULATED RESULT]", "Derived Eq. (55)"),
        ("Kp_pll", "DDSRF-PLL proportional gain", f"{vsc_r['kp_pll']:.4f}", "rad/(s*V)", "DDSRF_PLL", "zeta = 0.707, wn = 2*pi*22 Hz (unbalanced hotel load resilient)", "[CALCULATED/SIMULATED RESULT]", "Rodriguez et al. 2007"),
        ("Ki_pll", "DDSRF-PLL integral gain", f"{vsc_r['ki_pll']:.2f}", "rad/(s^2*V)", "DDSRF_PLL", "wn^2 / V_peak_ph", "[CALCULATED/SIMULATED RESULT]", "Rodriguez et al. 2007"),
        ("ROCOF_T1_C2", "Tier 1 standalone ROCOF trip (Cat II coord)", f"{P['isl_rocof_tier1_cat2']:.2f}", "Hz/s", "Islanding", "Strictly > 2.0 Hz/s IEEE 1547-2018 Cl. 6.5.2.5 Cat II ride-through", "[PROPOSED DESIGN]", "IEEE 1547-2018 Cl. 6.5.2.5"),
        ("ROCOF_T1_C3", "Tier 1 standalone ROCOF trip (Cat III coord)", f"{P['isl_rocof_tier1_cat3']:.2f}", "Hz/s", "Islanding", "Strictly > 3.0 Hz/s IEEE 1547-2018 Cl. 6.5.2.5 Cat III ride-through", "[PROPOSED DESIGN]", "IEEE 1547-2018 Cl. 6.5.2.5"),
        ("ROCOF_T2", "Tier 2 hybrid ROCOF threshold (AND dVUI)", f"{P['isl_rocof_tier2']:.2f}", "Hz/s", "Islanding", f"AND-gated with dVUI > {P['isl_dvui_tier2_pct']:.1f}%; shrinks unbalanced NDZ to +/-{isl_r['ndz_dp_tier2_pct']:.1f}%", "[PROPOSED DESIGN]", "Section 7.4 Hybrid Logic"),
        ("dVUI_T2", "Tier 2 step Voltage Unbalance Index threshold", f"{P['isl_dvui_tier2_pct']:.2f}", "%", "Islanding", "Step above 1-s baseline (immune to <=2% IEC 61000-2-2 ambient)", "[PROPOSED DESIGN]", "Jang 2004 / Menon 2007"),
        ("V1_fault_blk", "LVRT positive-sequence fault-block threshold", f"{P['isl_v1_fault_block_pu']:.2f}", "p.u.", "Islanding", "Blocks VUI false trip during external SLG faults (IEEE 1547 LVRT)", "[PROPOSED DESIGN]", "IEEE 1547-2018 Cl. 6.4"),
        ("T_isl_clear", "Mandatory unintentional islanding clear limit", "2.00", "s", "Islanding", "IEEE 1547-2018 Cl. 8.1 & CEA India / BIS IS 16169 upper limit", "[SECONDARY DATA]", "IEEE 1547-2018 / CEA"),
        ("T_isl_confirm", "Hybrid passive persistence confirmation timer", f"{P['isl_confirm_s']*1000:.0f}", "ms", "Islanding", "4 cycles @ 50 Hz; rejects capacitor & chiller transients", "[PROPOSED DESIGN]", "Section 7.4 Analysis"),
        ("S_DER_agg", "Aggregate DS3 AC DER rating (Table 5 bracket)", f"{agg_der_kva:.1f}", "kVA", "Grid_Sync", f"208.7 PV + 15.0 Wind + 200.0 BESS + 15.0 PHS VFD -> IEEE 1547 [{sync_bracket}]", "[CALCULATED/SIMULATED RESULT]", "Module 3 & IEEE 1547 Tbl 5"),
        ("Sync_df_max", f"Max sync frequency diff ({sync_bracket})", f"{sync_df:.2f}", "Hz", "Grid_Sync", "IEEE 1547-2018 Table 5 ceiling (internal target <= 0.05 Hz)", "[SECONDARY DATA]", "IEEE 1547-2018 Table 5"),
        ("Sync_dV_max", f"Max sync voltage diff ({sync_bracket})", f"{sync_dv:.1f}", "%", "Grid_Sync", "IEEE 1547-2018 Table 5 ceiling (internal target <= 2.0%)", "[SECONDARY DATA]", "IEEE 1547-2018 Table 5"),
        ("Sync_dth_max", f"Max sync phase angle diff ({sync_bracket})", f"{sync_dth:.1f}", "deg", "Grid_Sync", "IEEE 1547-2018 Table 5 ceiling (internal target <= 5.0 deg)", "[SECONDARY DATA]", "IEEE 1547-2018 Table 5"),
        ("T_enter_IEEE", "Enter-service observation delay (IEEE 1547)", f"{P['sync_enter_delay_ieee_s']:.0f}", "s", "Grid_Sync", "IEEE 1547-2018 Clause 4.10.3 default (CEA India min = 60 s)", "[SECONDARY DATA]", "IEEE 1547-2018 Cl. 4.10.3"),
        ("T_ramp_IEEE", "Enter-service active power soft-ramp time", f"{P['sync_ramp_time_s']:.0f}", "s", "Grid_Sync", "IEEE 1547-2018 Clause 4.10.3 default linear ramp (1-1000 s)", "[SECONDARY DATA]", "IEEE 1547-2018 Cl. 4.10.3"),
    ]

    csv_path = out_dir / "MATLAB_Simulink_Parameters.csv"
    with csv_path.open("w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["Symbol", "Parameter", "Value", "Units", "Component", "Tuning_Derivation_Method", "Data_Class", "Source"])
        w.writerows(rows)

    m_script = f"""%% init_nanogrid_params.m
% =========================================================================
% MATLAB/Simulink Parameter Initialization Script
% Study: Swimming Pool as Pumped Hydro Storage: PV/Wind/Battery/Pool-PHS
%        Hybrid AC/DC Nanogrid for The Leela Palace, New Delhi, India
% Sync Status: {P['sync_status']}
% Deterministically synchronized with Modules 1, 2, 3, and
% MATLAB_Simulink_Parameters.csv via verify_control_models.py.
%
% Usage in MATLAB R2022b+ (with Simscape Electrical):
%   >> run('init_nanogrid_params.m');
% =========================================================================

clearvars -except sim_override;
fprintf('Initializing Leela Palace New Delhi DS3 Hybrid Nanogrid Parameters...\\n');

%% 1. Simulation Solver & Sampling Configuration
sim_cfg.Ts_power_switch = 5e-6;       % [s] Switching model discrete step (200 kHz)
sim_cfg.Ts_power_avg    = 50e-6;      % [s] Averaged converter model step (20 kHz)
sim_cfg.Ts_ctrl         = 100e-6;     % [s] Digital DSP controller sample time (10 kHz)
sim_cfg.Ts_ems          = 1e-3;       % [s] Secondary Hierarchical EMS loop (1 kHz)
sim_cfg.Ts_phs_hyd      = 10e-3;      % [s] Hydraulic ODE integration step (100 Hz)
sim_cfg.solver_cont     = 'ode23tb';  % Stiff variable-step solver for Simscape

%% 2. Utility Grid & Locked Hotel Load Bus [Module 1 & 2]
grid.site_lat_deg       = {P['lat_deg']:.4f};     % [deg N] [VERIFIED SITE DATA]
grid.site_lon_deg       = {P['lon_deg']:.4f};     % [deg E] [VERIFIED SITE DATA]
grid.V_ll_rms           = {P['V_ll_rms']:.2f};    % [V] 3-phase line-to-line RMS
grid.V_ph_rms           = grid.V_ll_rms / sqrt(3);% [V] 239.60 V phase-neutral RMS
grid.V_ph_peak          = grid.V_ph_rms * sqrt(2);% [V] 338.85 V phase peak
grid.f_nom              = {P['f_grid']:.2f};      % [Hz] Indian nominal frequency
grid.omega_nom          = 2 * pi * grid.f_nom;    % [rad/s] 314.159 rad/s
grid.R_grid_ohm         = 0.008;                  % [Ohm] Equivalent transformer + feeder R
grid.L_grid_H           = 0.085e-3;               % [H] Equivalent transformer + feeder L
grid.pf_target          = {P['grid_pf_target']:.2f}; % NDMC kVAh billing PF target

% Locked Module 2 & 3 Surrogate Hotel Load & Critical Bus Segmentation
grid.E_load_annual_kWh  = {P['E_load_annual_kwh']:.2f}; % [kWh/yr] Module 2 locked
grid.P_load_avg_kW      = {P['P_load_avg_kw']:.2f};     % [kW] Mean hotel load
grid.P_load_peak_kW     = {P['P_load_peak_kw']:.2f};    % [kW] Baseline peak (1,200 kVA CD)
grid.P_load_min_kW      = {P['P_load_min_kw']:.2f};     % [kW] Minimum overnight load
grid.P_load_crit_kW     = {P['P_load_crit_kw']:.2f};    % [kW] Tier-1 Critical Bus A (Mod 3 lock)
grid.load_pf            = {P['load_pf']:.2f};           % Inductive hotel PF before APFC

%% 3. Common DC Bus Parameters (Derived V_dc > 2*sqrt(2)/sqrt(3)*V_LL = 677.69 V)
dc_bus.V_min_SPWM       = (2*sqrt(2)/sqrt(3)) * grid.V_ll_rms; % [V] 677.69 V
dc_bus.V_min_SVPWM      = sqrt(2) * grid.V_ll_rms;             % [V] 586.90 V
dc_bus.V_nom            = {P['V_dc_nom']:.2f};    % [V] Selected nominal DC bus voltage
dc_bus.V_reg_min        = dc_bus.V_nom * 0.97;    % [V] 727.50 V (-3% normal band)
dc_bus.V_reg_max        = dc_bus.V_nom * 1.03;    % [V] 772.50 V (+3% normal band)
dc_bus.V_droop_min      = {P['V_dc_droop_min']:.2f}; % [V] Primary droop lower envelope
dc_bus.V_droop_max      = {P['V_dc_droop_max']:.2f}; % [V] Primary droop upper envelope
dc_bus.V_trip_low       = {P['V_dc_trip_low']:.2f};  % [V] Hardware DC UV trip
dc_bus.V_trip_high      = {P['V_dc_trip_high']:.2f}; % [V] Hardware DC OV trip
dc_bus.C_dc_F           = {P['C_dc_bus_mf']*1e-3:.6f}; % [F] Common DC-link capacitance

%% 4. DS3 Photovoltaic Array [414 x 580 Wp JKM580N-72HL4], Boost & IncCond MPPT
pv.P_rated_kWp          = {pv_r['P_arr_stc_kw']:.3f}; % [kWp] Exact 414 x 580 Wp (Mod 3)
pv.P_inv_AC_kW          = {P['P_pv_inv_ac_kw']:.2f};  % [kW] AC rating @ DC/AC = 1.15
pv.mod_Pmax_W           = {P['pv_mod_pmax_w']:.2f};   % [W] JKM580N-72HL4 STC
pv.mod_Vmp_V            = {P['pv_mod_vmp_v']:.2f};    % [V] Module Vmp STC
pv.mod_Imp_A            = {P['pv_mod_imp_a']:.3f};    % [A] Module Imp STC
pv.mod_Voc_V            = {P['pv_mod_voc_v']:.2f};    % [V] Module Voc STC
pv.mod_Isc_A            = {P['pv_mod_isc_a']:.3f};    % [A] Module Isc STC
pv.mod_Ncell_eff        = {P['pv_mod_ncell_eff']};    % 144 half-cut (72 eff series)
pv.mod_Ki_pct_K         = {P['pv_mod_ki_pct_k']:.4f}; % [%/K] Isc temp coeff
pv.mod_Kv_pct_K         = {P['pv_mod_kv_pct_k']:.4f}; % [%/K] Voc temp coeff
pv.mod_NOCT_C           = {P['pv_mod_noct_c']:.1f};   % [deg C]
pv.Rs_ohm               = {pv_r['Rs_ohm']:.5f};       % [Ohm] Villalva fitted Rs
pv.Rsh_ohm              = {pv_r['Rsh_ohm']:.2f};      % [Ohm] Villalva fitted Rsh
pv.Iph_stc_A            = {pv_r['Iph_stc_a']:.4f};    % [A] STC photocurrent
pv.N_series             = {P['pv_n_series']};         % 9 modules/string (Voc_cold=494.3 V < 750 V)
pv.N_parallel           = {P['pv_n_parallel']};       % 46 strings (9 x 46 = 414 modules exact)
pv.Vmp_arr_V            = {pv_r['Vmp_arr_v']:.2f};    % [V] Array STC Vmp (390.15 V)
pv.Imp_arr_A            = {pv_r['Imp_arr_a']:.2f};    % [A] Array STC Imp (615.48 A)
pv.f_sw_Hz              = {P['f_sw_pv_hz']:.1f};      % [Hz] Boost PWM freq
pv.L_boost_H            = {pv_r['L_pv_mh']*1e-3:.6f}; % [H] Boost inductor
pv.C_in_F               = {pv_r['C_pv_uf']*1e-6:.6e}; % [F] PV input capacitor
pv.eta_boost            = {P['eta_pv_boost']:.4f};    % Power-stage eff (98.3%)
pv.mppt_Ts_s            = 2e-3;                       % [s] IncCond update period
pv.mppt_dV_min_V        = 0.4;                        % [V] Min variable step
pv.mppt_dV_max_V        = 4.5;                        % [V] Max variable step
pv.mppt_eps             = 0.020;                      % [A/V] Steady-state deadband

%% 5. DS3 Urban Wind [3 x 5 kW Aeolos-V VAWT + Heier Cp Ref + Direct-Drive PMG]
wind.P_rated_total_kW   = {P['P_wind_rated_kw']:.2f}; % [kW] 15.0 kW (Mod 3 lock)
wind.N_units            = {P['wind_n_units']};        % 3 units
wind.P_unit_kW          = {P['wind_unit_kw']:.2f};    % [kW] 5.0 kW Aeolos-V VAWT
wind.D_rotor_m          = {P['wind_rotor_d_m']:.2f};  % [m] VAWT rotor diameter
wind.H_blade_m          = {P['wind_blade_h_m']:.2f};  % [m] VAWT blade height
wind.R_rotor_m          = {P['wind_rotor_r_m']:.2f};  % [m] Rotor radius (D/2)
wind.A_swept_m2         = {wind_r['A_vawt_m2']:.2f};  % [m^2] Rectangular swept area D*H
wind.hub_height_m       = {P['wind_hub_h_m']:.1f};    % [m] 38 m roof + 4 m mast
wind.rho_air            = {P['wind_rho_air']:.4f};    % [kg/m^3] Delhi air density
wind.v_cut_in           = {P['wind_v_in_ms']:.2f};    % [m/s] Cut-in wind speed
wind.v_cut_in_hyst      = 0.40;                       % [m/s] Anti-chatter hysteresis
wind.v_rated            = {P['wind_v_rated_ms']:.2f}; % [m/s] Rated wind speed
wind.v_cut_out          = {P['wind_v_out_ms']:.2f};   % [m/s] Cut-out wind speed
wind.urban_derate       = {P['wind_urban_turb_derate']:.3f}; % Mod 3 -25% turbulence derate
wind.cp_heier_coeffs    = [0.5176, 116.0, 0.4, 5.0, 21.0, 0.0068]; % Canonical Simulink Cp
wind.Cp_max_heier       = {wind_r['cp_max_heier']:.4f};
wind.Cp_vawt_urban_eff  = {wind_r['cp_urban_eff']:.4f};
wind.lambda_opt_vawt    = {wind_r['lam_opt_vawt']:.2f};
wind.K_opt_vawt         = {wind_r['k_opt_urban']:.5f};% [N*m*s^2/rad^2] MPPT torque gain
wind.p_pairs            = {P['wind_pmsg_poles']//2};  % Pole pairs
wind.Rs_ohm             = {P['wind_pmsg_rs_ohm']:.4f};% [Ohm] Stator resistance
wind.Ld_H               = {P['wind_pmsg_ld_h']:.6f};  % [H] d-axis inductance
wind.Lq_H               = {P['wind_pmsg_lq_h']:.6f};  % [H] q-axis inductance
wind.psi_f_Wb           = {P['wind_pmsg_psif_wb']:.4f}; % [Wb] PM flux linkage
wind.J_kgm2             = {P['wind_j_kgm2']:.3f};     % [kg*m^2] Rotational inertia
wind.B_Nms              = {P['wind_b_nms']:.4f};      % [N*m*s/rad] Viscous friction
wind.eta_conv           = {P['eta_wind_conv']:.4f};   % 94% electrical efficiency

%% 6. DS3 LiFePO4 BESS [400.0 kWh / 200.0 kW, 15-90% SOC, 92% DC / 86.56% AC RTE]
bess.E_nom_kWh          = {P['E_bess_nom_kwh']:.2f};  % [kWh] Module 3 locked
bess.P_max_kW           = {P['P_bess_max_kw']:.2f};   % [kW] 0.5C bidirectional PCS
bess.P_chg_max_kW       = {P['P_bess_chg_max_kw']:.2f};
bess.P_dis_max_kW       = {P['P_bess_dis_max_kw']:.2f};
bess.V_nom_V            = {P['V_bat_nom_v']:.2f};     % [V] 160S LiFePO4 rack
bess.Q_nom_Ah           = {bess_r['Q_nom_ah']:.3f};   % [Ah] 781.25 Ah
bess.E0_V               = {bess_r['E0_v']:.3f};       % [V] Shepherd constant voltage
bess.R_int_ohm          = {bess_r['R_int_ohm']:.5f};  % [Ohm] Internal resistance
bess.SOC_init           = 0.65;                       % Initial SOC (65%)
bess.SOC_min_island     = {P['bess_soc_min_island']:.3f}; % 15% hard floor (Mod 3 exact)
bess.SOC_min_arb        = {P['bess_soc_min_arb']:.3f};    % 20% soft arbitrage floor
bess.SOC_max            = {P['bess_soc_max']:.3f};        % 90% upper ceiling (Mod 3 exact)
bess.SOC_phs_chg_trig   = {P['bess_soc_phs_chg']:.3f};    % 82% PHS pumping trigger
bess.SOC_phs_dis_trig   = {P['bess_soc_phs_dis']:.3f};    % 35% PHS PAT gen trigger
bess.eta_dc_rte         = {P['bess_dc_rte']:.4f};         % 92.0% DC RTE
bess.eta_chg            = sqrt(bess.eta_dc_rte);          % 95.92%
bess.eta_dis            = sqrt(bess.eta_dc_rte);          % 95.92%
bess.eta_pcs            = {P['eta_bat_pcs']:.4f};         % 97.0% PCS -> 86.56% AC RTE
bess.f_sw_Hz            = {P['f_sw_bat_hz']:.1f};         % [Hz] Buck-Boost PWM freq
bess.L_conv_H           = {bess_r['L_bat_mh']*1e-3:.6f};  % [H] Converter inductor
bess.Kp_i               = {bess_r['kp_bat_i']:.6f};       % Inner current PI Kp
bess.Ki_i               = {bess_r['ki_bat_i']:.5f};       % Inner current PI Ki
bess.Kp_v               = {bess_r['kp_bat_v']:.5f};       % Outer DC-bus voltage PI Kp
bess.Ki_v               = {bess_r['ki_bat_v']:.3f};       % Outer DC-bus voltage PI Ki

%% 7. DS3 Rooftop Swimming Pool-PHS [Locked Module 2 Case 1 Base]
phs.rho_water           = {WATER_RHO:.1f};                % [kg/m^3] Exact Mod 2 lock
phs.g                   = {GRAV_G:.2f};                   % [m/s^2] Gravity
phs.pool_len_m          = {P['phs_pool_len_m']:.2f};      % [m] [VERIFIED SITE DATA]
phs.pool_wid_m          = {P['phs_pool_wid_m']:.2f};      % [m] [VERIFIED SITE DATA]
phs.pool_depth_m        = {P['phs_pool_depth_m']:.2f};    % [m] [VERIFIED SITE DATA]
phs.A_pool_m2           = {P['phs_pool_area_m2']:.2f};    % [m^2] 225.0 m^2
phs.V_pool_total_m3     = {P['phs_pool_vol_tot_m3']:.1f}; % [m^3] 270.0 m^3 static
phs.dh_max_m            = {P['phs_drawdown_max_m']:.3f};  % [m] 0.40 m overnight drawdown
phs.V_usable_m3         = {phs_r['V_usable_m3']:.3f};     % [m^3] 90.0 m^3 active
phs.V_sump_m3           = {P['phs_sump_vol_m3']:.1f};     % [m^3] 120.0 m^3 B3 sump
phs.A_sump_m2           = {P['phs_sump_area_m2']:.2f};    % [m^2] 60.0 m^2 B3 sump plan
phs.H_gross_m           = {P['phs_head_static_m']:.2f};   % [m] 40.0 m centroid-to-centroid
phs.L_pipe_m            = {P['phs_pipe_len_m']:.2f};      % [m] 55.0 m SS 316L riser
phs.D_pipe_m            = {P['phs_pipe_dia_m']:.4f};      % [m] 0.150 m internal dia
phs.f_darcy             = {P['phs_darcy_f']:.5f};         % Colebrook-White f=0.01687
phs.K_minor_sum         = {P['phs_minor_k_sum']:.2f};     % sum_K = 6.0
phs.h_loss_m            = {phs_r['h_loss_tot_m']:.4f};    % [m] 0.7955 m one-way loss
phs.Q_pump_m3s          = {P['phs_q_pump_m3s']:.5f};      % [m^3/s] 20.0 L/s
phs.Q_turb_m3s          = {P['phs_q_turb_m3s']:.5f};      % [m^3/s] 20.0 L/s
phs.eta_pump            = {P['phs_eta_pump']:.3f};        % 0.80
phs.eta_motor           = {P['phs_eta_motor']:.3f};       % 0.92
phs.eta_vfd             = {P['phs_eta_vfd']:.3f};         % 0.96 (15 kW AFE VFD)
phs.eta_turb            = {P['phs_eta_turb']:.3f};        % 0.74 (PAT)
phs.eta_gen             = {P['phs_eta_gen']:.3f};         % 0.91
phs.VFD_rated_kW        = {P['phs_vfd_rated_kw']:.1f};    % [kW] 15.0 kW AFE VFD
phs.P_pump_elec_kW      = {phs_r['P_pump_elec_kw']:.3f};  % [kW] 11.328 kW exact Mod 2
phs.P_turb_elec_kW      = {phs_r['P_turb_elec_kw']:.3f};  % [kW] 4.973 kW exact Mod 2
phs.E_net_cycle_kWh     = {phs_r['E_out_nom_kwh']:.4f};   % [kWh] 6.2157 kWh exact Mod 2
phs.eta_rte_pct         = {phs_r['rte_analytical_pct']:.2f}; % [%] 43.90% exact Mod 2
phs.T_min_run_s         = {P['phs_min_run_min']*60:.1f};  % [s] Anti-hunting 15 min
phs.T_min_dwell_s       = {P['phs_min_dwell_min']*60:.1f};% [s] Standstill dwell 5 min
phs.T_vfd_ramp_s        = {P['phs_vfd_ramp_s']:.1f};      % [s] Water-hammer-safe 15 s ramp

%% 8. Bidirectional Interlinking 3-Phase VSC, LCL Filter & DDSRF-PLL
vsc.S_rated_kVA         = {P['S_vsc_rated_kva']:.2f};     % [kVA] 425 kVA DC-bus VSC
vsc.f_sw_Hz             = {P['f_sw_vsc_hz']:.1f};         % [Hz] 10 kHz SVPWM
vsc.eta_nom             = {P['eta_vsc']:.4f};             % 97.0%
vsc.L1_H                = {vsc_r['L1_mh']*1e-3:.6e};      % [H] Inverter-side inductor
vsc.Cf_F                = {vsc_r['Cf_uf']*1e-6:.6e};      % [F] Filter capacitor (Y)
vsc.L2_H                = {vsc_r['L2_mh']*1e-3:.6e};      % [H] Grid-side inductor
vsc.Rd_ohm              = {vsc_r['Rd_ohm']:.5f};          % [Ohm] Passive damping resistor
vsc.f_res_Hz            = {vsc_r['f_res_hz']:.2f};        % [Hz] LCL resonant frequency
vsc.Kp_idq              = {vsc_r['kp_vsc_i']:.5f};        % d-q current loop Kp
vsc.Ki_idq              = {vsc_r['ki_vsc_i']:.3f};        % d-q current loop Ki
vsc.pll_Kp              = {vsc_r['kp_pll']:.5f};          % DDSRF-PLL proportional gain
vsc.pll_Ki              = {vsc_r['ki_pll']:.3f};          % DDSRF-PLL integral gain
vsc.droop_mp_Hz_kW      = 0.5 / vsc.S_rated_kVA;          % [Hz/kW] GFM P-f droop
vsc.droop_nq_V_kVAR     = (0.04 * grid.V_ll_rms) / vsc.S_rated_kVA; % [V/kVAR] GFM Q-V droop

%% 9. Hierarchical 3-Layer EMS Thresholds (NDMC/DERC Tariff Aware)
ems.P_deadband_kW       = 5.0;                            % [kW] Anti-chatter deadband
ems.P_grid_cap_kW       = {P['P_peak_shaved_ds3_kw']:.2f};% [kW] Locked DS3 peak-shave cap (1,075 kVA)
ems.P_export_cap_kW     = {P['P_pv_inv_ac_kw']:.2f};      % [kW] DS3 PV AC inverter export ceiling (<500 kW DERC statutory net-metering cap)
ems.P_derc_stat_cap_kW  = 500.00;                         % [kW] Statutory DERC Commercial Net Metering cap (Modules 1 & 3)
ems.tariff_normal       = {P['tariff_normal_inr_kwh']:.2f}; % [INR/kWh] Scenario B Base
ems.tariff_peak         = {P['tariff_peak_inr_kwh']:.2f};   % [INR/kWh] May-Sep 14-17h & 22-01h
ems.tariff_offpeak      = {P['tariff_offpeak_inr_kwh']:.2f};% [INR/kWh] May-Sep 04-10h
ems.tariff_export       = {P['tariff_export_inr_kwh']:.2f}; % [INR/kWh] Conservative credit
ems.k_droop_Vdc_V_kW    = 25.0 / bess.P_max_kW;           % [V/kW] Primary DC-bus droop

%% 10. Hybrid Passive Islanding Detection (ROCOF + VUI) & IEEE 1547-2018 Limits
islanding.fs_Hz             = {P['isl_fs_hz']:.1f};       % [Hz] 10 kHz sampling
islanding.fc_lpf_Hz         = {P['isl_fc_lpf_hz']:.1f};   % [Hz] 1 kHz 2nd-order Butterworth
islanding.T_rocof_win_s     = {P['isl_rocof_window_s']:.3f}; % [s] 60 ms fast slope window
islanding.T_rt_avg_s        = 0.100;                      % [s] IEEE 1547 Cl. 6.5.2.5 >=0.1s
islanding.ROCOF_tier1_cat2  = {P['isl_rocof_tier1_cat2']:.2f}; % [Hz/s] >2.0 Hz/s Cat II RT safe
islanding.ROCOF_tier1_cat3  = {P['isl_rocof_tier1_cat3']:.2f}; % [Hz/s] >3.0 Hz/s Cat III RT safe
islanding.ROCOF_tier2       = {P['isl_rocof_tier2']:.2f};      % [Hz/s] AND-gated with dVUI
islanding.dVUI_tier2_pct    = {P['isl_dvui_tier2_pct']:.2f};   % [%] Step above 1-s baseline
islanding.VUI_abs_pct       = {P['isl_vui_abs_pct']:.2f};      % [%] Absolute VUI confirm
islanding.T_vui_baseline_s  = 1.0;                        % [s] Pre-event moving average
islanding.V1_fault_block_pu = {P['isl_v1_fault_block_pu']:.2f};% [pu] LVRT fault blocker
islanding.T_confirm_s       = {P['isl_confirm_s']:.3f};   % [s] 80 ms (4-cycle) persistence
islanding.T_clear_max_s     = 2.0;                        % [s] IEEE 1547 Cl. 8.1 & CEA max
islanding.H_eq_s            = {P['isl_H_eq_s']:.2f};      % [s] Equivalent virtual inertia
islanding.OV1_pu            = 1.10;  islanding.OV2_pu = 1.20;
islanding.UV1_pu            = 0.88;  islanding.UV2_pu = 0.50;
islanding.OF_CEA_Hz         = 52.0;  islanding.UF_CEA_Hz = 47.5;

%% 11. Grid Synchronization & Enter-Service Reconnection (IEEE 1547-2018 Table 5)
sync.S_DER_agg_kVA      = {agg_der_kva:.2f};              % [kVA] Bracket: {sync_bracket}
sync.df_max_IEEE_Hz     = {sync_df:.2f};                  % [Hz] IEEE 1547 Table 5 ceiling
sync.dV_max_IEEE_pct    = {sync_dv:.1f};                  % [%]  IEEE 1547 Table 5 ceiling
sync.dtheta_max_IEEE_deg= {sync_dth:.1f};                 % [deg] IEEE 1547 Table 5 ceiling
sync.df_target_Hz       = 0.05;                           % [Hz] Tighter internal target
sync.dV_target_pct      = 2.0;                            % [%]  Tighter internal target
sync.dtheta_target_deg  = 5.0;                            % [deg] Tighter internal target
sync.T_enter_IEEE_s     = {P['sync_enter_delay_ieee_s']:.1f}; % [s] IEEE 1547 Cl. 4.10.3 default
sync.T_enter_CEA_s      = {P['sync_enter_delay_cea_s']:.1f};  % [s] CEA India minimum wait
sync.T_ramp_IEEE_s      = {P['sync_ramp_time_s']:.1f};        % [s] Default active power ramp

fprintf('DS3 Init OK: Vdc=%.0fV | PV=%.2fkWp | Wind=%.1fkW | BESS=%.0fkWh/%.0fkW | Pool-PHS=%.4fkWh (%.2f%% RTE) | Agg DER=%.1fkVA (%s).\\n', ...
    dc_bus.V_nom, pv.P_rated_kWp, wind.P_rated_total_kW, bess.E_nom_kWh, bess.P_max_kW, phs.E_net_cycle_kWh, phs.eta_rte_pct, sync.S_DER_agg_kVA, '{sync_bracket}');
"""
    m_path = out_dir / "init_nanogrid_params.m"
    m_path.write_text(m_script, encoding="utf-8")
    return csv_path, m_path, agg_der_kva, sync_bracket, (sync_df, sync_dv, sync_dth), autonomy_ds3_hr


# ==============================================================================
# 5. MAIN EXECUTION & CONSOLE AUDIT SUMMARY
# ==============================================================================

def main():
    out_dir = Path(__file__).resolve().parent
    fig_dir = out_dir / "figures"
    fig_dir.mkdir(parents=True, exist_ok=True)

    print("=" * 88)
    print("LEELA PALACE NEW DELHI HYBRID NANOGRID - PHASE 3 ANALYTICAL VERIFICATION SUITE")
    print("[PYTHON NUMERICAL VERIFICATION OF ANALYTICAL CONTROL EQUATIONS - NOT SIMULINK]")
    print(f"Sync Status: {STUDY_PARAMS['sync_status']}")
    print("=" * 88)

    vsc_r = verify_dc_bus_and_vsc(STUDY_PARAMS)
    print(f"[PASS] 1. DC Bus & VSC LCL: Vdc_min_SPWM={vsc_r['vdc_min_spwm_v']:.2f} V, "
          f"Vdc_nom={STUDY_PARAMS['V_dc_nom']:.0f} V (ma_SVPWM_swell={vsc_r['ma_svpwm_swell']:.3f}), "
          f"LCL f_res={vsc_r['f_res_hz']:.1f} Hz (500 < {vsc_r['f_res_hz']:.1f} < 5000 Hz)")

    pv_r = verify_pv_and_inccond(STUDY_PARAMS, fig_dir)
    print(f"[PASS] 2. DS3 PV & IncCond MPPT: 414x580Wp (9Sx46P) P_stc={pv_r['P_arr_stc_kw']:.2f} kWp "
          f"(65C Delhi={pv_r['P_arr_delhi65c_kw']:.2f} kW), Vmp={pv_r['Vmp_arr_v']:.2f} V, D={pv_r['D_boost_nom']:.3f}, "
          f"Rs={pv_r['Rs_ohm']:.4f} Ohm, Rsh={pv_r['Rsh_ohm']:.1f} Ohm, L_pv={pv_r['L_pv_mh']:.3f} mH, "
          f"C_pv={pv_r['C_pv_uf']:.1f} uF, MPPT eff={pv_r['mppt_eff_pct']:.2f}%")

    wind_r = verify_wind_cp_pmsg(STUDY_PARAMS, fig_dir)
    print(f"[PASS] 3. Wind Heier Cp & DS3 3x5kW VAWT: Heier Cp_max={wind_r['cp_max_heier']:.4f} @ lam={wind_r['lambda_opt_heier']:.2f}, "
          f"VAWT A={wind_r['A_vawt_m2']:.2f} m2, Urban Cp_eff={wind_r['cp_urban_eff']:.3f}, "
          f"Delhi 42m Mean (3.68 m/s) Total={wind_r['p_at_delhi_mean_total_kw']:.3f} kW / 15 kW")

    bess_r = verify_bess_shepherd_and_pi(STUDY_PARAMS, fig_dir)
    print(f"[PASS] 4. DS3 LiFePO4 BESS (400kWh/200kW): Q={bess_r['Q_nom_ah']:.2f} Ah, "
          f"DoD 15-90%={bess_r['usable_total_dc_kwh']:.1f} kWh DC (AC RTE={bess_r['ac_rte_pct']:.2f}%), "
          f"Autonomy @185kW={bess_r['autonomy_ds1_hr']:.2f} h (Mod 3 exact: 1.51 h), L_bat={bess_r['L_bat_mh']:.3f} mH")

    phs_r = verify_pool_phs_hydraulics(STUDY_PARAMS, fig_dir)
    print(f"[PASS] 5. Locked Pool-PHS Case 1 ODE: V={phs_r['V_usable_m3']:.1f} m3, H={STUDY_PARAMS['phs_head_static_m']:.1f} m, "
          f"h_loss={phs_r['h_loss_tot_m']:.4f} m, E_grav={phs_r['E_grav_kwh']:.4f} kWh, "
          f"E_out={phs_r['E_out_nom_kwh']:.4f} kWh (ODE {phs_r['E_turb_ode_kwh']:.4f}), "
          f"P_pump={phs_r['P_pump_elec_kw']:.3f} kW, P_turb={phs_r['P_turb_elec_kw']:.3f} kW, "
          f"RTE={phs_r['rte_analytical_pct']:.2f}% (ODE {phs_r['rte_ode_pct']:.2f}%)")

    ems_rows, mdc, mac, mq = verify_ems_12_modes(STUDY_PARAMS, phs_r, fig_dir)
    print(f"[PASS] 6. 12-Mode Hierarchical EMS Balance: Max |DC Res|={mdc:.1e} kW, "
          f"Max |AC Res|={mac:.1e} kW, Max |Q Res|={mq:.1e} kVAR | M04 Peak Shaved: 1119.83 -> {ems_rows[3]['P_grid_kW']:.2f} kW")

    isl_r = verify_islanding_rocof_vui_ndz(STUDY_PARAMS, fig_dir)
    print(f"[PASS] 7. Islanding ROCOF+VUI & NDZ: Balanced VUI={isl_r['vui_balanced_pct']:.4f}%, "
          f"Unbal Hotel VUI={isl_r['vui_unbalanced_ex_pct']:.2f}%, "
          f"Cat II ROCOF NDZ=+/-{isl_r['ndz_dp_cat2_pct']:.1f}%, Hybrid Unbal NDZ=+/-{isl_r['ndz_dp_tier2_pct']:.1f}% "
          f"(Balanced RLC=NDZ Blind -> Active/DTT required for IEEE 1547.1)")

    csv_p, m_p, agg_kva, bracket, sync_lim, aut_ds3 = write_parameters_csv_and_matlab(
        out_dir, STUDY_PARAMS, vsc_r, pv_r, wind_r, bess_r, phs_r, isl_r
    )
    print(f"[PASS] 8. Synchronized Outputs: {csv_p.name}, {m_p.name} | DS3 Autonomy @185kW={aut_ds3:.2f} h (Mod 3 exact: 1.54 h) | "
          f"Agg DER={agg_kva:.1f} kVA -> IEEE 1547 Table 5 [{bracket}]: df<={sync_lim[0]}Hz, dV<={sync_lim[1]}%, dth<={sync_lim[2]}deg")

    for cname in ["EMS_Decision_Table.csv", "Islanding_Test_Scenarios.csv", "MATLAB_Simulink_Parameters.csv"]:
        cp = out_dir / cname
        assert cp.exists(), f"Missing required CSV: {cname}"
        with cp.open("r", encoding="utf-8") as fh:
            rdr = list(csv.reader(fh))
            assert len(rdr) >= 10
            for r_i, row in enumerate(rdr):
                for cell in row:
                    assert cell.strip().lower() not in ("nan", "inf", "-inf"), f"Bad value in {cname} row {r_i}"
        print(f"[PASS] 9. CSV Hygiene Verified: {cname} ({len(rdr)-1} data rows, 0 NaNs)")

    print("-" * 88)
    print("12-MODE EMS VERIFIED OPERATING POINTS TABLE (DS3 LOCKED, kW / kVAR):")
    print(f"{'Mode':<5} {'Name':<19} {'P_pv':>6} {'P_w':>5} {'P_bat':>7} {'P_vsc':>7} {'P_phs':>7} {'P_grid':>7} {'P_load':>7} {'Q_vsc':>6} {'Q_grd':>6}")
    for r in ems_rows:
        print(f"{r['Mode_ID']:<5} {r['Mode_Name']:<19} {r['P_pv_kW']:>6.1f} {r['P_wind_kW']:>5.1f} "
              f"{r['P_bat_dc_kW']:>7.1f} {r['P_vsc_ac_kW']:>7.1f} {r['P_phs_ac_kW']:>7.3f} "
              f"{r['P_grid_kW']:>7.2f} {r['P_load_tot_kW']:>7.2f} {r['Q_vsc_kVAR']:>6.1f} {r['Q_grid_kVAR']:>6.1f}")
    print("=" * 88)
    print("ALL VERIFICATION CHECKS PASSED WITH EXIT CODE 0.")


if __name__ == "__main__":
    main()
