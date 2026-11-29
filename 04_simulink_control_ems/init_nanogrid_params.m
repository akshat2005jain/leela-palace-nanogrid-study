%% init_nanogrid_params.m
% =========================================================================
% MATLAB/Simulink Parameter Initialization Script
% Study: Swimming Pool as Pumped Hydro Storage: PV/Wind/Battery/Pool-PHS
%        Hybrid AC/DC Nanogrid for The Leela Palace, New Delhi, India
% Sync Status: LOCKED_SYNCHRONIZED_WITH_MOD1_MOD2_MOD3
% Deterministically synchronized with Modules 1, 2, 3, and
% MATLAB_Simulink_Parameters.csv via verify_control_models.py.
%
% Usage in MATLAB R2022b+ (with Simscape Electrical):
%   >> run('init_nanogrid_params.m');
% =========================================================================

clearvars -except sim_override;
fprintf('Initializing Leela Palace New Delhi DS3 Hybrid Nanogrid Parameters...\n');

%% 1. Simulation Solver & Sampling Configuration
sim_cfg.Ts_power_switch = 5e-6;       % [s] Switching model discrete step (200 kHz)
sim_cfg.Ts_power_avg    = 50e-6;      % [s] Averaged converter model step (20 kHz)
sim_cfg.Ts_ctrl         = 100e-6;     % [s] Digital DSP controller sample time (10 kHz)
sim_cfg.Ts_ems          = 1e-3;       % [s] Secondary Hierarchical EMS loop (1 kHz)
sim_cfg.Ts_phs_hyd      = 10e-3;      % [s] Hydraulic ODE integration step (100 Hz)
sim_cfg.solver_cont     = 'ode23tb';  % Stiff variable-step solver for Simscape

%% 2. Utility Grid & Locked Hotel Load Bus [Module 1 & 2]
grid.site_lat_deg       = 28.5801;     % [deg N] [VERIFIED SITE DATA]
grid.site_lon_deg       = 77.1894;     % [deg E] [VERIFIED SITE DATA]
grid.V_ll_rms           = 415.00;    % [V] 3-phase line-to-line RMS
grid.V_ph_rms           = grid.V_ll_rms / sqrt(3);% [V] 239.60 V phase-neutral RMS
grid.V_ph_peak          = grid.V_ph_rms * sqrt(2);% [V] 338.85 V phase peak
grid.f_nom              = 50.00;      % [Hz] Indian nominal frequency
grid.omega_nom          = 2 * pi * grid.f_nom;    % [rad/s] 314.159 rad/s
grid.R_grid_ohm         = 0.008;                  % [Ohm] Equivalent transformer + feeder R
grid.L_grid_H           = 0.085e-3;               % [H] Equivalent transformer + feeder L
grid.pf_target          = 0.98; % NDMC kVAh billing PF target

% Locked Module 2 & 3 Surrogate Hotel Load & Critical Bus Segmentation
grid.E_load_annual_kWh  = 6184561.34; % [kWh/yr] Module 2 locked
grid.P_load_avg_kW      = 706.00;     % [kW] Mean hotel load
grid.P_load_peak_kW     = 1119.83;    % [kW] Baseline peak (1,200 kVA CD)
grid.P_load_min_kW      = 372.28;     % [kW] Minimum overnight load
grid.P_load_crit_kW     = 185.00;    % [kW] Tier-1 Critical Bus A (Mod 3 lock)
grid.load_pf            = 0.92;           % Inductive hotel PF before APFC

%% 3. Common DC Bus Parameters (Derived V_dc > 2*sqrt(2)/sqrt(3)*V_LL = 677.69 V)
dc_bus.V_min_SPWM       = (2*sqrt(2)/sqrt(3)) * grid.V_ll_rms; % [V] 677.69 V
dc_bus.V_min_SVPWM      = sqrt(2) * grid.V_ll_rms;             % [V] 586.90 V
dc_bus.V_nom            = 750.00;    % [V] Selected nominal DC bus voltage
dc_bus.V_reg_min        = dc_bus.V_nom * 0.97;    % [V] 727.50 V (-3% normal band)
dc_bus.V_reg_max        = dc_bus.V_nom * 1.03;    % [V] 772.50 V (+3% normal band)
dc_bus.V_droop_min      = 700.00; % [V] Primary droop lower envelope
dc_bus.V_droop_max      = 800.00; % [V] Primary droop upper envelope
dc_bus.V_trip_low       = 660.00;  % [V] Hardware DC UV trip
dc_bus.V_trip_high      = 830.00; % [V] Hardware DC OV trip
dc_bus.C_dc_F           = 0.016000; % [F] Common DC-link capacitance

%% 4. DS3 Photovoltaic Array [414 x 580 Wp JKM580N-72HL4], Boost & IncCond MPPT
pv.P_rated_kWp          = 240.130; % [kWp] Exact 414 x 580 Wp (Mod 3)
pv.P_inv_AC_kW          = 208.70;  % [kW] AC rating @ DC/AC = 1.15
pv.mod_Pmax_W           = 580.00;   % [W] JKM580N-72HL4 STC
pv.mod_Vmp_V            = 43.35;    % [V] Module Vmp STC
pv.mod_Imp_A            = 13.380;    % [A] Module Imp STC
pv.mod_Voc_V            = 52.31;    % [V] Module Voc STC
pv.mod_Isc_A            = 14.010;    % [A] Module Isc STC
pv.mod_Ncell_eff        = 72;    % 144 half-cut (72 eff series)
pv.mod_Ki_pct_K         = 0.0450; % [%/K] Isc temp coeff
pv.mod_Kv_pct_K         = -0.2500; % [%/K] Voc temp coeff
pv.mod_NOCT_C           = 45.0;   % [deg C]
pv.Rs_ohm               = 0.13000;       % [Ohm] Villalva fitted Rs
pv.Rsh_ohm              = 3469.95;      % [Ohm] Villalva fitted Rsh
pv.Iph_stc_A            = 14.0105;    % [A] STC photocurrent
pv.N_series             = 9;         % 9 modules/string (Voc_cold=494.3 V < 750 V)
pv.N_parallel           = 46;       % 46 strings (9 x 46 = 414 modules exact)
pv.Vmp_arr_V            = 390.15;    % [V] Array STC Vmp (390.15 V)
pv.Imp_arr_A            = 615.48;    % [A] Array STC Imp (615.48 A)
pv.f_sw_Hz              = 10000.0;      % [Hz] Boost PWM freq
pv.L_boost_H            = 0.000380; % [H] Boost inductor
pv.C_in_F               = 3.155094e-04; % [F] PV input capacitor
pv.eta_boost            = 0.9830;    % Power-stage eff (98.3%)
pv.mppt_Ts_s            = 2e-3;                       % [s] IncCond update period
pv.mppt_dV_min_V        = 0.4;                        % [V] Min variable step
pv.mppt_dV_max_V        = 4.5;                        % [V] Max variable step
pv.mppt_eps             = 0.020;                      % [A/V] Steady-state deadband

%% 5. DS3 Urban Wind [3 x 5 kW Aeolos-V VAWT + Heier Cp Ref + Direct-Drive PMG]
wind.P_rated_total_kW   = 15.00; % [kW] 15.0 kW (Mod 3 lock)
wind.N_units            = 3;        % 3 units
wind.P_unit_kW          = 5.00;    % [kW] 5.0 kW Aeolos-V VAWT
wind.D_rotor_m          = 4.50;  % [m] VAWT rotor diameter
wind.H_blade_m          = 5.20;  % [m] VAWT blade height
wind.R_rotor_m          = 2.25;  % [m] Rotor radius (D/2)
wind.A_swept_m2         = 23.40;  % [m^2] Rectangular swept area D*H
wind.hub_height_m       = 42.0;    % [m] 38 m roof + 4 m mast
wind.rho_air            = 1.1550;    % [kg/m^3] Delhi air density
wind.v_cut_in           = 2.50;    % [m/s] Cut-in wind speed
wind.v_cut_in_hyst      = 0.40;                       % [m/s] Anti-chatter hysteresis
wind.v_rated            = 11.00; % [m/s] Rated wind speed
wind.v_cut_out          = 25.00;   % [m/s] Cut-out wind speed
wind.urban_derate       = 0.750; % Mod 3 -25% turbulence derate
wind.cp_heier_coeffs    = [0.5176, 116.0, 0.4, 5.0, 21.0, 0.0068]; % Canonical Simulink Cp
wind.Cp_max_heier       = 0.4800;
wind.Cp_vawt_urban_eff  = 0.2550;
wind.lambda_opt_vawt    = 3.20;
wind.K_opt_vawt         = 1.19786;% [N*m*s^2/rad^2] MPPT torque gain
wind.p_pairs            = 8;  % Pole pairs
wind.Rs_ohm             = 0.6500;% [Ohm] Stator resistance
wind.Ld_H               = 0.011000;  % [H] d-axis inductance
wind.Lq_H               = 0.011000;  % [H] q-axis inductance
wind.psi_f_Wb           = 0.3800; % [Wb] PM flux linkage
wind.J_kgm2             = 8.500;     % [kg*m^2] Rotational inertia
wind.B_Nms              = 0.0400;      % [N*m*s/rad] Viscous friction
wind.eta_conv           = 0.9400;   % 94% electrical efficiency

%% 6. DS3 LiFePO4 BESS [400.0 kWh / 200.0 kW, 15-90% SOC, 92% DC / 86.56% AC RTE]
bess.E_nom_kWh          = 400.00;  % [kWh] Module 3 locked
bess.P_max_kW           = 200.00;   % [kW] 0.5C bidirectional PCS
bess.P_chg_max_kW       = 200.00;
bess.P_dis_max_kW       = 200.00;
bess.V_nom_V            = 512.00;     % [V] 160S LiFePO4 rack
bess.Q_nom_Ah           = 781.250;   % [Ah] 781.25 Ah
bess.E0_V               = 528.800;       % [V] Shepherd constant voltage
bess.R_int_ohm          = 0.02097;  % [Ohm] Internal resistance
bess.SOC_init           = 0.65;                       % Initial SOC (65%)
bess.SOC_min_island     = 0.150; % 15% hard floor (Mod 3 exact)
bess.SOC_min_arb        = 0.200;    % 20% soft arbitrage floor
bess.SOC_max            = 0.900;        % 90% upper ceiling (Mod 3 exact)
bess.SOC_phs_chg_trig   = 0.820;    % 82% PHS pumping trigger
bess.SOC_phs_dis_trig   = 0.350;    % 35% PHS PAT gen trigger
bess.eta_dc_rte         = 0.9200;         % 92.0% DC RTE
bess.eta_chg            = sqrt(bess.eta_dc_rte);          % 95.92%
bess.eta_dis            = sqrt(bess.eta_dc_rte);          % 95.92%
bess.eta_pcs            = 0.9700;         % 97.0% PCS -> 86.56% AC RTE
bess.f_sw_Hz            = 10000.0;         % [Hz] Buck-Boost PWM freq
bess.L_conv_H           = 0.000347;  % [H] Converter inductor
bess.Kp_i               = 0.002323;       % Inner current PI Kp
bess.Ki_i               = 1.20637;       % Inner current PI Ki
bess.Kp_v               = 6.53451;       % Outer DC-bus voltage PI Kp
bess.Ki_v               = 889.580;       % Outer DC-bus voltage PI Ki

%% 7. DS3 Rooftop Swimming Pool-PHS [Locked Module 2 Case 1 Base]
phs.rho_water           = 1000.0;                % [kg/m^3] Exact Mod 2 lock
phs.g                   = 9.81;                   % [m/s^2] Gravity
phs.pool_len_m          = 25.00;      % [m] [VERIFIED SITE DATA]
phs.pool_wid_m          = 9.00;      % [m] [VERIFIED SITE DATA]
phs.pool_depth_m        = 1.20;    % [m] [VERIFIED SITE DATA]
phs.A_pool_m2           = 225.00;    % [m^2] 225.0 m^2
phs.V_pool_total_m3     = 270.0; % [m^3] 270.0 m^3 static
phs.dh_max_m            = 0.400;  % [m] 0.40 m overnight drawdown
phs.V_usable_m3         = 90.000;     % [m^3] 90.0 m^3 active
phs.V_sump_m3           = 120.0;     % [m^3] 120.0 m^3 B3 sump
phs.A_sump_m2           = 60.00;    % [m^2] 60.0 m^2 B3 sump plan
phs.H_gross_m           = 40.00;   % [m] 40.0 m centroid-to-centroid
phs.L_pipe_m            = 55.00;      % [m] 55.0 m SS 316L riser
phs.D_pipe_m            = 0.1500;      % [m] 0.150 m internal dia
phs.f_darcy             = 0.01687;         % Colebrook-White f=0.01687
phs.K_minor_sum         = 6.00;     % sum_K = 6.0
phs.h_loss_m            = 0.7955;    % [m] 0.7955 m one-way loss
phs.Q_pump_m3s          = 0.02000;      % [m^3/s] 20.0 L/s
phs.Q_turb_m3s          = 0.02000;      % [m^3/s] 20.0 L/s
phs.eta_pump            = 0.800;        % 0.80
phs.eta_motor           = 0.920;       % 0.92
phs.eta_vfd             = 0.960;         % 0.96 (15 kW AFE VFD)
phs.eta_turb            = 0.740;        % 0.74 (PAT)
phs.eta_gen             = 0.910;         % 0.91
phs.VFD_rated_kW        = 15.0;    % [kW] 15.0 kW AFE VFD
phs.P_pump_elec_kW      = 11.328;  % [kW] 11.328 kW exact Mod 2
phs.P_turb_elec_kW      = 4.973;  % [kW] 4.973 kW exact Mod 2
phs.E_net_cycle_kWh     = 6.2157;   % [kWh] 6.2157 kWh exact Mod 2
phs.eta_rte_pct         = 43.90; % [%] 43.90% exact Mod 2
phs.T_min_run_s         = 900.0;  % [s] Anti-hunting 15 min
phs.T_min_dwell_s       = 300.0;% [s] Standstill dwell 5 min
phs.T_vfd_ramp_s        = 15.0;      % [s] Water-hammer-safe 15 s ramp

%% 8. Bidirectional Interlinking 3-Phase VSC, LCL Filter & DDSRF-PLL
vsc.S_rated_kVA         = 425.00;     % [kVA] 425 kVA DC-bus VSC
vsc.f_sw_Hz             = 10000.0;         % [Hz] 10 kHz SVPWM
vsc.eta_nom             = 0.9700;             % 97.0%
vsc.L1_H                = 9.966061e-05;      % [H] Inverter-side inductor
vsc.Cf_F                = 2.749229e-04;      % [F] Filter capacitor (Y)
vsc.L2_H                = 3.986424e-05;      % [H] Grid-side inductor
vsc.Rd_ohm              = 0.10728;          % [Ohm] Passive damping resistor
vsc.f_res_Hz            = 1798.82;        % [Hz] LCL resonant frequency
vsc.Kp_idq              = 0.73055;        % d-q current loop Kp
vsc.Ki_idq              = 254.617;        % d-q current loop Ki
vsc.pll_Kp              = 0.57683;          % DDSRF-PLL proportional gain
vsc.pll_Ki              = 56.390;          % DDSRF-PLL integral gain
vsc.droop_mp_Hz_kW      = 0.5 / vsc.S_rated_kVA;          % [Hz/kW] GFM P-f droop
vsc.droop_nq_V_kVAR     = (0.04 * grid.V_ll_rms) / vsc.S_rated_kVA; % [V/kVAR] GFM Q-V droop

%% 9. Hierarchical 3-Layer EMS Thresholds (NDMC/DERC Tariff Aware)
ems.P_deadband_kW       = 5.0;                            % [kW] Anti-chatter deadband
ems.P_grid_cap_kW       = 989.68;% [kW] Locked DS3 peak-shave cap (1,075 kVA)
ems.P_export_cap_kW     = 208.70;      % [kW] DS3 PV AC inverter export ceiling (<500 kW DERC statutory net-metering cap)
ems.P_derc_stat_cap_kW  = 500.00;                         % [kW] Statutory DERC Commercial Net Metering cap (Modules 1 & 3)
ems.tariff_normal       = 11.36; % [INR/kWh] Scenario B Base
ems.tariff_peak         = 13.63;   % [INR/kWh] May-Sep 14-17h & 22-01h
ems.tariff_offpeak      = 9.09;% [INR/kWh] May-Sep 04-10h
ems.tariff_export       = 5.00; % [INR/kWh] Conservative credit
ems.k_droop_Vdc_V_kW    = 25.0 / bess.P_max_kW;           % [V/kW] Primary DC-bus droop

%% 10. Hybrid Passive Islanding Detection (ROCOF + VUI) & IEEE 1547-2018 Limits
islanding.fs_Hz             = 10000.0;       % [Hz] 10 kHz sampling
islanding.fc_lpf_Hz         = 1000.0;   % [Hz] 1 kHz 2nd-order Butterworth
islanding.T_rocof_win_s     = 0.060; % [s] 60 ms fast slope window
islanding.T_rt_avg_s        = 0.100;                      % [s] IEEE 1547 Cl. 6.5.2.5 >=0.1s
islanding.ROCOF_tier1_cat2  = 2.20; % [Hz/s] >2.0 Hz/s Cat II RT safe
islanding.ROCOF_tier1_cat3  = 3.20; % [Hz/s] >3.0 Hz/s Cat III RT safe
islanding.ROCOF_tier2       = 0.60;      % [Hz/s] AND-gated with dVUI
islanding.dVUI_tier2_pct    = 1.00;   % [%] Step above 1-s baseline
islanding.VUI_abs_pct       = 2.50;      % [%] Absolute VUI confirm
islanding.T_vui_baseline_s  = 1.0;                        % [s] Pre-event moving average
islanding.V1_fault_block_pu = 0.85;% [pu] LVRT fault blocker
islanding.T_confirm_s       = 0.080;   % [s] 80 ms (4-cycle) persistence
islanding.T_clear_max_s     = 2.0;                        % [s] IEEE 1547 Cl. 8.1 & CEA max
islanding.H_eq_s            = 2.00;      % [s] Equivalent virtual inertia
islanding.OV1_pu            = 1.10;  islanding.OV2_pu = 1.20;
islanding.UV1_pu            = 0.88;  islanding.UV2_pu = 0.50;
islanding.OF_CEA_Hz         = 52.0;  islanding.UF_CEA_Hz = 47.5;

%% 11. Grid Synchronization & Enter-Service Reconnection (IEEE 1547-2018 Table 5)
sync.S_DER_agg_kVA      = 438.70;              % [kVA] Bracket: 0-500 kVA
sync.df_max_IEEE_Hz     = 0.30;                  % [Hz] IEEE 1547 Table 5 ceiling
sync.dV_max_IEEE_pct    = 10.0;                  % [%]  IEEE 1547 Table 5 ceiling
sync.dtheta_max_IEEE_deg= 20.0;                 % [deg] IEEE 1547 Table 5 ceiling
sync.df_target_Hz       = 0.05;                           % [Hz] Tighter internal target
sync.dV_target_pct      = 2.0;                            % [%]  Tighter internal target
sync.dtheta_target_deg  = 5.0;                            % [deg] Tighter internal target
sync.T_enter_IEEE_s     = 300.0; % [s] IEEE 1547 Cl. 4.10.3 default
sync.T_enter_CEA_s      = 60.0;  % [s] CEA India minimum wait
sync.T_ramp_IEEE_s      = 300.0;        % [s] Default active power ramp

fprintf('DS3 Init OK: Vdc=%.0fV | PV=%.2fkWp | Wind=%.1fkW | BESS=%.0fkWh/%.0fkW | Pool-PHS=%.4fkWh (%.2f%% RTE) | Agg DER=%.1fkVA (%s).\n', ...
    dc_bus.V_nom, pv.P_rated_kWp, wind.P_rated_total_kW, bess.E_nom_kWh, bess.P_max_kW, phs.E_net_cycle_kWh, phs.eta_rte_pct, sync.S_DER_agg_kVA, '0-500 kVA');
