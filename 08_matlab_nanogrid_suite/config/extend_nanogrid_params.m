function params = extend_nanogrid_params(override_struct, quiet)
% EXTEND_NANOGRID_PARAMS Load canonical locked DS3 parameters and extend with
% full dynamic, 8760h techno-economic, LCA, and optimization constants.
%
% Usage:
%   params = extend_nanogrid_params();
%   params = extend_nanogrid_params(override_struct);
%   params = extend_nanogrid_params(override_struct, true);  % quiet mode
%
% Design Guarantee:
%   1. Dynamically executes the SHA-256-locked canonical file:
%        04_simulink_control_ems/init_nanogrid_params.m
%      inside an isolated local helper scope so ALL 11 canonical structs
%      (sim_cfg, grid, dc_bus, pv, wind, bess, phs, vsc, ems, islanding,
%      sync) are inherited directly without modifying any locked field.
%   2. Appends missing physics, control, tariff, economic, LCA, and
%      metaheuristic/AHP parameters synchronized 100% to Modules 1-5
%      (model_baseline_phs.py, run_technoecon_sim.py, verify_control_models.py,
%      run_lca_model.py, simulink_ems_islanding_report.md) and Base Paper P1-P8.
%   3. Applies optional nested field overrides from override_struct cleanly.
%
% Compatible with both MATLAB R2022b+ and GNU Octave (pure .m code).

    if nargin < 1 || isempty(override_struct)
        override_struct = struct();
    end
    if nargin < 2 || isempty(quiet)
        if isstruct(override_struct) && isfield(override_struct, 'quiet')
            quiet = logical(override_struct.quiet);
        else
            quiet = false;
        end
    end

    config_dir = fileparts(mfilename('fullpath'));
    suite_root = fileparts(config_dir);
    repo_root  = fileparts(suite_root);
    init_script_path = fullfile(repo_root, '04_simulink_control_ems', 'init_nanogrid_params.m');

    if exist(init_script_path, 'file') ~= 2
        error('extend_nanogrid_params:MissingInitScript', ...
              'Canonical locked file not found: %s', init_script_path);
    end

    % ---------------------------------------------------------------------
    % 1. Load all 11 canonical locked structs directly from init_nanogrid_params.m
    % ---------------------------------------------------------------------
    params = load_canonical_locked_params(init_script_path, quiet);

    % ---------------------------------------------------------------------
    % 2. Metadata & Verified Site Constants [Module 1]
    % ---------------------------------------------------------------------
    params.meta = struct();
    params.meta.site_name        = 'The Leela Palace, New Delhi (Chanakyapuri)';
    params.meta.sync_status      = 'LOCKED_SYNCHRONIZED_WITH_MOD1_MOD2_MOD3_MOD4_MOD5';
    params.meta.repo_root        = repo_root;
    params.meta.suite_root       = suite_root;
    params.meta.init_script_path = init_script_path;
    params.meta.elev_m           = 216.0;      % [m AMSL]
    params.meta.ist_meridian_deg = 82.5;       % [deg E] UTC+05:30
    params.meta.total_keys       = 254;        % 229 rooms + 25 suites
    params.meta.plot_area_m2     = 12140.0;    % [m^2] 3.0 acres
    params.meta.cond_area_m2     = 24810.0;    % [m^2] Above-ground hotel block
    params.meta.basement_area_m2 = 17490.0;    % [m^2] 3-level basement
    params.meta.total_bua_m2     = 42300.0;    % [m^2] Base architectural BUA

    % ---------------------------------------------------------------------
    % 3. Grid & Hotel Bus Extensions [Modules 1, 2, 3]
    % ---------------------------------------------------------------------
    params.grid.elev_m                  = 216.0;    % [m AMSL]
    params.grid.ist_meridian_deg        = 82.5;     % [deg E]
    params.grid.base_cd_kVA             = 1200.0;   % [kVA] Baseline NDMC Contract Demand
    params.grid.cd_step_kVA             = 25.0;     % [kVA] NDMC contract revision increment
    params.grid.P_load_noncrit_avg_kW   = params.grid.P_load_avg_kW - params.grid.P_load_crit_kW; % 521.00 kW
    params.grid.crit_autonomy_target_hr = 1.5;      % [h] Tier-1 resilience target
    params.grid.min_resilient_pcs_kW    = 200.0;    % [kW] Min PCS for Tier-1 Bus A
    params.grid.dg_backup_cost_INR_kWh  = 28.50;    % [INR/kWh] HSD diesel genset marginal cost

    % ---------------------------------------------------------------------
    % 4. Common DC Bus Extensions [Module 4 Sec 1.2]
    % ---------------------------------------------------------------------
    params.dc_bus.V_tol_pct      = 3.0;                                              % [%] +/-3% SS band
    params.dc_bus.V_chopper_on_V = 815.0;                                            % [V] Dynamic braking chopper
    params.dc_bus.ma_spwm_nom    = params.dc_bus.V_min_SPWM / params.dc_bus.V_nom;   % 0.9036
    params.dc_bus.ma_svpwm_nom   = params.dc_bus.V_min_SVPWM / params.dc_bus.V_nom;  % 0.7825
    params.dc_bus.ma_svpwm_swell = (1.10 * params.dc_bus.V_min_SVPWM) / params.dc_bus.V_nom; % 0.8608

    % ---------------------------------------------------------------------
    % 5. Solar PV Extensions [Modules 3 & 4 + Base Paper P6/P8]
    % ---------------------------------------------------------------------
    % Single-diode Villalva & physical constants
    params.pv.a_ideality          = 1.25;              % Diode ideality factor (verify_control_models.py)
    params.pv.q_elec              = 1.602176634e-19;   % [C] Elementary charge
    params.pv.k_boltz             = 1.380649e-23;      % [J/K] Boltzmann constant
    params.pv.T_stc_K             = 298.15;            % [K] 25 deg C STC
    params.pv.G_stc_Wm2           = 1000.0;            % [W/m^2] STC irradiance
    params.pv.Eg_eV               = 1.12;              % [eV] Silicon bandgap
    params.pv.Voc_arr_V           = params.pv.N_series * params.pv.mod_Voc_V; % 470.79 V
    params.pv.Voc_cold_V          = params.pv.Voc_arr_V * (1.0 + (params.pv.mod_Kv_pct_K / 100.0) * (5.0 - 25.0)); % 494.33 V
    params.pv.D_boost_nom         = 1.0 - (params.pv.Vmp_arr_V / params.dc_bus.V_nom); % 0.4798

    % Boost CCM ESR, IncCond variable-step & Dual-loop PI gains (Mod 4 Sec 2.2-2.3)
    params.pv.r_L_pv              = 0.010;             % [Ohm] Boost inductor ESR
    params.pv.N_scale_inccond     = 0.020;             % Variable-step IncCond scale (verify_control_models.py)
    params.pv.mppt_dI_eps_A       = 0.050;             % [A] dV~0 current step deadband
    params.pv.mppt_dV_zero_step_V = 2.5;               % [V] Step when dV~0 & |dI|>eps
    params.pv.mppt_Vref_min_V     = 220.0;             % [V] Lower MPPT clamp
    params.pv.mppt_Vref_max_V     = 465.0;             % [V] Upper MPPT clamp
    params.pv.tau_v_boost_s       = 0.012;             % [s] Boost outer voltage tracking lag
    params.pv.f_bw_i_Hz           = 1000.0;            % [Hz] Inner current loop BW (f_sw/10)
    params.pv.f_bw_v_Hz           = 100.0;             % [Hz] Outer input voltage loop BW
    w_ci_pv                       = 2.0 * pi * params.pv.f_bw_i_Hz;
    w_cv_pv                       = 2.0 * pi * params.pv.f_bw_v_Hz;
    params.pv.Kp_i                = (params.pv.L_boost_H * w_ci_pv) / params.dc_bus.V_nom; % [pu/A]
    params.pv.Ki_i                = (params.pv.r_L_pv * w_ci_pv * 10.0) / params.dc_bus.V_nom; % [pu/(A*s)]
    params.pv.Kp_v                = params.pv.C_in_F * w_cv_pv;                            % [A/V]
    params.pv.Ki_v                = params.pv.Kp_v * (w_cv_pv / 3.0);                      % [A/(V*s)]

    % Hourly 8760h NOCT / POA transposition & Mod 3 exact techno-economic specs
    params.pv.P_rated_mod3_kWp    = 240.0;             % [kWp] Locked Mod 3 nominal rating (414*580W=240.12)
    params.pv.max_roof_kWp        = 240.0;             % [kWp] Base rooftop limit (~1,600 m^2)
    params.pv.mod_area_m2         = 2.583;             % [m^2] 2.278 m x 1.134 m
    params.pv.eta_stc             = 0.2245;            % 22.45% STC module efficiency
    params.pv.tau_alpha           = 0.90;              % Transmittance-absorptance product
    params.pv.dc_ac_ratio         = 1.15;              % DC/AC inverter sizing ratio
    params.pv.gamma_P_K           = -0.0029;           % [1/K] Power temp coeff (-0.29%/C)
    params.pv.f_PV_derate         = 0.820;             % Composite Mod 3 derating factor
    params.pv.tilt_deg            = 15.0;              % [deg] Fixed flat-roof low-ballast tilt
    params.pv.azimuth_deg         = 180.0;             % [deg] Due South
    params.pv.gcr                 = 0.68;              % Ground Coverage Ratio
    params.pv.albedo              = 0.20;              % Roof ground reflectance
    params.pv.kd_aerosol_floor    = 0.25;              % Delhi Indo-Gangetic diffuse floor (Mod 3)
    params.pv.annual_deg_rate     = 0.005;             % [1/yr] Optional multi-yr degradation (Base Paper)
    params.pv.capex_per_kWp       = 42000.0;           % [INR/kWp] Exact Mod 3 turnkey C&I cost
    params.pv.om_per_kWp_yr       = 650.0;             % [INR/kWp/yr] Exact Mod 3 O&M incl. Delhi wash
    params.pv.inv_rep_yr          = 15.0;              % [yr] Exact Mod 3 string inverter life
    params.pv.inv_rep_per_kWp     = 5500.0;            % [INR/kWp] Exact Mod 3 inverter replacement
    params.pv.life_yr             = 25.0;              % [yr] Project/array life

    % ---------------------------------------------------------------------
    % 6. Urban Wind VAWT Extensions [Modules 3 & 4 + Base Paper P6/P8]
    % ---------------------------------------------------------------------
    params.wind.Cp_vawt_nom         = 0.34;            % Clean-flow H-Darrieus peak Cp
    params.wind.lambda_opt_heier    = 8.10;            % Canonical Heier HAWT peak TSR
    params.wind.v_mean_hub_ms       = 3.685;           % [m/s] Delhi 42 m mean wind speed
    params.wind.v_cut_in_start      = 2.70;            % [m/s] Hysteresis upper start speed
    params.wind.v_cut_in_stop       = 2.30;            % [m/s] Hysteresis lower stop speed
    params.wind.alpha_shear         = 0.28;            % Hellmann urban wind shear exponent
    params.wind.roof_ref_m          = 38.0;            % [m] 11th-floor roof reference height
    params.wind.rho_air_sea_level   = 1.225;           % [kg/m^3] Standard sea-level density
    params.wind.hub_scale_from_roof = (params.wind.hub_height_m / params.wind.roof_ref_m) ^ params.wind.alpha_shear;
    params.wind.f_sw_Hz             = 10000.0;         % [Hz] Wind boost PWM freq
    params.wind.f_bw_w              = 500.0;           % [Hz] Wind boost PI current loop BW (Mod 4 Sec 3.3)
    params.wind.L_boost_H           = 0.0040;          % [H] Wind boost inductance (per 5 kW stage)
    params.wind.r_L_w               = 0.080;           % [Ohm] Wind boost inductor ESR
    w_bw_w                          = 2.0 * pi * params.wind.f_bw_w;
    params.wind.Kp_w                = (params.wind.L_boost_H * w_bw_w) / params.dc_bus.V_nom; % [pu/A]
    params.wind.Ki_w                = (params.wind.r_L_w * w_bw_w * 10.0) / params.dc_bus.V_nom; % [pu/(A*s)]
    % Exact Aeolos-V 5 kW VAWT piecewise power curve at sea-level rho=1.225 (run_technoecon_sim.py)
    params.wind.curve_v             = [0.0, 2.499, 2.5, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0, 11.0, 12.0, 25.0, 25.001];
    params.wind.curve_p_kW          = [0.0, 0.0,   0.10, 0.22, 0.48, 0.85, 1.35, 2.05, 2.90, 3.80, 4.60, 5.00, 5.00, 5.00, 0.0];
    % Exact Mod 3 Wind Economics (run_technoecon_sim.py)
    params.wind.capex_per_kW        = 371800.0;        % [INR/kW] $4,400/kW installed
    params.wind.rep_frac            = 0.80;            % 80% replacement at Year 20
    params.wind.om_frac             = 0.030;           % 3.0% CAPEX/yr
    params.wind.om_per_kW_yr        = params.wind.capex_per_kW * params.wind.om_frac; % 11,154.0 INR/kW/yr
    params.wind.life_yr             = 20.0;            % [yr]
    params.wind.annual_deg_rate     = 0.015;           % [1/yr] Optional Base Paper P3/P4 degradation

    % ---------------------------------------------------------------------
    % 7. LiFePO4 BESS Extensions [Modules 3 & 4 + Base Paper P1/P2/P3/P8]
    % ---------------------------------------------------------------------
    % Exact Tremblay-Dessaint Shepherd parameters (verify_control_models.py L868-888)
    params.bess.n_s                = round(params.bess.V_nom_V / 3.2);                         % 160 cells in series
    params.bess.K_cap              = (params.bess.n_s * 0.0115) / params.bess.Q_nom_Ah;        % [V/Ah] 0.0023552
    params.bess.K_pol              = (params.bess.n_s * 0.0045) / (0.5 * params.bess.Q_nom_Ah);% [Ohm]  0.0018432
    params.bess.A                  = params.bess.n_s * 0.305;                                  % [V]    48.80
    params.bess.B                  = 26.0 / params.bess.Q_nom_Ah;                              % [1/Ah] 0.03328
    params.bess.V_cell_min_V       = 2.60;             % [V/cell] Hard low-voltage clamp
    params.bess.V_cell_max_V       = 3.65;             % [V/cell] Hard high-voltage clamp
    params.bess.V_cell_cv_V        = 3.45;             % [V/cell] CC-CV transition voltage
    params.bess.V_min_V            = params.bess.n_s * params.bess.V_cell_min_V;               % 416.0 V
    params.bess.V_max_V            = params.bess.n_s * params.bess.V_cell_max_V;               % 584.0 V

    % 1-RC Thevenin transient & Buck-Boost converter ESR (Mod 4 Sec 4.1-4.3)
    params.bess.tau_f              = 10.0;             % [s] Filtered current polarization lag
    params.bess.tau_rc             = 25.0;             % [s] Double-layer 1-RC time constant
    params.bess.R_rc               = 0.0085;           % [Ohm] 1-RC polarization resistance
    params.bess.r_L_bat            = 0.015;            % [Ohm] Exact Buck-Boost inductor ESR (verify_control_models.py)
    params.bess.C_rate_chg_max     = 0.5;              % [1/h] Continuous max charge rate
    params.bess.C_rate_dis_max     = 0.5;              % [1/h] Continuous max discharge rate
    params.bess.C_rate_dis_surge   = 1.0;              % [1/h] Transient islanding discharge surge
    params.bess.C_rate_dis_10s     = 1.5;              % [1/h] 10-second overload capability
    params.bess.peukert_k          = 1.03;             % LiFePO4 Peukert exponent
    params.bess.T_derate_start_C   = 40.0;             % [deg C] BMS linear thermal derating onset
    params.bess.T_shutdown_C       = 55.0;             % [deg C] BMS hard thermal shutdown

    % Arrhenius thermal self-discharge (Base Paper P2 Eq. 14 + hourly 5%/mo baseline)
    params.bess.sigma_25           = 0.05 / 720.0;     % [1/h] 5%/month hourly self-discharge baseline @ 25C
    params.bess.sigma_r_p2         = 0.0003 / 24.0;    % [1/h] 0.03%/day @ 35C (Base Paper P2 Table 3)
    params.bess.T_ref_sd_C         = 25.0;             % [deg C] Arrhenius reference temp
    params.bess.T_r_p2_C           = 35.0;             % [deg C] P2 10-deg rule ref temp
    params.bess.dT_int_C           = 5.0;              % [deg C] Internal cell temp rise above Tamb
    params.bess.Ea_J_mol           = 31500.0;          % [J/mol] LFP Arrhenius activation energy
    params.bess.R_gas              = 8.314462618;      % [J/(mol*K)] Universal gas constant

    % Cycle life, Rainflow/Miner SOH degradation & Mod 3 emergency floor
    params.bess.cycles_75dod       = 5000.0;           % Full equivalent cycles @ 75% DoD to 80% SOH
    params.bess.DoD_ref            = 0.75;             % Reference usable DoD (15-90% SOC)
    params.bess.cal_life_yr        = 15.0;             % [yr] Calendar lifetime
    params.bess.SOH_init           = 1.00;             % Fresh battery initial SOH
    params.bess.SOH_eol            = 0.80;             % End-of-life SOH threshold (80%)
    params.bess.rainflow_k_exp     = 1.50;             % Power-law DoD damage exponent N(DoD)=N_ref*(DoD_ref/DoD)^k
    params.bess.dod_curve_pct      = [10, 20, 30, 45, 55, 70, 75, 80, 90, 100];
    params.bess.ncf_curve_cyc      = [50000, 22000, 14000, 9500, 7500, 5600, 5000, 4400, 3700, 3250];
    params.bess.SOC_min_emerg_mod3 = 0.10;             % 10% extended outage floor in Mod 3 run_technoecon_sim.py
    params.bess.eta_ac_rte         = params.bess.eta_dc_rte * (params.bess.eta_pcs ^ 2); % 0.865628 (86.56%)

    % Second-Life EV BESS sensitivity parameters (Base Paper P1 Sec 3.4)
    params.bess.second_life = struct( ...
        'enabled',            false, ...
        'SOH_init',           0.80, ...
        'SOH_eol',            0.60, ...
        'capex_mult_grid',    [0.50, 0.60, 0.70], ...
        'capex_mult_default', 0.60, ...
        'rep_mult',           0.60, ...
        'om_mult',            1.15, ...
        'cycles_eol',         2500.0, ...
        'cal_life_yr',        8.0 ...
    );

    % Exact Mod 3 BESS & PCS Economics (run_technoecon_sim.py L149-153)
    params.bess.capex_per_kWh      = 22815.0;          % [INR/kWh] $270/kWh DC block
    params.bess.rep_frac           = 0.75;             % 75% cell/module replacement cost
    params.bess.capex_pcs_per_kW   = 12675.0;          % [INR/kW] $150/kW bidirectional PCS
    params.bess.pcs_rep_frac       = 1.00;             % 100% PCS replacement at Year 15
    params.bess.pcs_life_yr        = 15.0;             % [yr]
    params.bess.om_frac            = 0.015;            % 1.5% CAPEX/yr
    params.bess.om_per_kWh_yr      = params.bess.capex_per_kWh * params.bess.om_frac;    % 342.225 INR/kWh/yr
    params.bess.om_pcs_per_kW_yr   = params.bess.capex_pcs_per_kW * params.bess.om_frac; % 190.125 INR/kW/yr
    params.bess.rep_yr             = 15.0;             % [yr] Nominal replacement year

    % ---------------------------------------------------------------------
    % 8. Rooftop Swimming Pool-PHS Extensions [Modules 2, 3, 4]
    % ---------------------------------------------------------------------
    params.phs.epsilon_m           = 0.015e-3;         % [m] 0.015 mm SS 316L roughness
    params.phs.nu_m2s              = 1.004e-6;         % [m^2/s] Water kinematic viscosity @ 20C
    params.phs.a_wave_ms           = 1100.0;           % [m/s] SS 316L acoustic wave speed
    params.phs.A_pipe_m2           = pi * (params.phs.D_pipe_m ^ 2) / 4.0;
    params.phs.v_pipe_max_ms       = 1.50;             % [m/s] Luxury hotel acoustic velocity limit
    params.phs.H_turb_nom_m        = params.phs.H_gross_m - params.phs.h_loss_m; % 39.2045 m
    params.phs.H_pump_nom_m        = params.phs.H_gross_m + params.phs.h_loss_m; % 40.7955 m
    params.phs.E_grav_kWh          = (params.phs.rho_water * params.phs.g * params.phs.V_usable_m3 * params.phs.H_gross_m) / 3.6e6; % 9.8100 kWh
    params.phs.eta_ch_tot          = (params.phs.H_gross_m / params.phs.H_pump_nom_m) * params.phs.eta_pump * params.phs.eta_motor * params.phs.eta_vfd;
    params.phs.eta_dis_tot         = (params.phs.H_turb_nom_m / params.phs.H_gross_m) * params.phs.eta_turb * params.phs.eta_gen * params.phs.eta_vfd;
    params.phs.E_in_cycle_kWh      = params.phs.E_grav_kWh / params.phs.eta_ch_tot; % 14.1603 kWh
    params.phs.t_cycle_hr          = (params.phs.V_usable_m3 / params.phs.Q_pump_m3s) / 3600.0; % 1.25 h

    % Affinity-law H-Q curve H(wbar, Q) = a0*wbar^2 + a1*wbar*Q - a2*Q^2
    params.phs.hq_a0               = 48.0;             % [m] Rated-speed shutoff head
    params.phs.hq_a1               = 0.0;              % [s/m^2]
    params.phs.hq_a2               = (48.0 - params.phs.H_pump_nom_m) / (params.phs.Q_pump_m3s ^ 2);

    % Amenity lockout & level hysteresis triggers (Mod 3 CONS-02 & Mod 4 Sec 5.4)
    params.phs.lockout_start_hr    = 6;                % [h IST] 06:00 start of guest swim hours
    params.phs.lockout_end_hr      = 21;               % [h IST] 21:59 end (06:00-21:59 locked out)
    params.phs.h_u_min_gen_m       = 0.06;             % [m] 15% of 0.40 m PAT start floor
    params.phs.h_u_max_pump_m      = 0.36;             % [m] 90% of 0.40 m pump start cap
    params.phs.d_min_pool_m        = 0.80;             % [m] Minimum standing water depth
    params.phs.P_surplus_margin_kW = 2.0;              % [kW] Deadband margin above P_pump_elec_kW

    % Case 1 Base Economics (exact Mod 3 run_technoecon_sim.py)
    params.phs.capex_INR           = 3000000.0;        % [INR] INR 3.00M retrofit CAPEX
    params.phs.elec_rep_INR        = 420000.0;         % [INR] Year 15 AFE VFD/PLC/seal overhaul
    params.phs.elec_life_yr        = 15.0;             % [yr]
    params.phs.om_frac             = 0.020;            % 2.0% CAPEX/yr
    params.phs.om_ann_INR          = params.phs.capex_INR * params.phs.om_frac; % 60,000 INR/yr
    params.phs.life_yr             = 25.0;             % [yr]

    % Exact Module 2 & 3 Pool-PHS Engineering Cases (Cases 1, 2, 3)
    params.phs.cases = struct();
    params.phs.cases.case1 = struct( ...
        'name',         'Case 1: Base Constrained Rooftop Pool-PHS (DS3 Locked)', ...
        'V_usable_m3',  90.0, ...
        'dh_max_m',     0.40, ...
        'V_sump_m3',    120.0, ...
        'A_sump_m2',    60.0, ...
        'H_gross_m',    40.0, ...
        'D_pipe_m',     0.150, ...
        'L_pipe_m',     55.0, ...
        'K_minor_sum',  6.0, ...
        'Q_m3s',        0.020, ...
        'eta_pump',     0.80, ...
        'eta_motor',    0.92, ...
        'eta_vfd_p',    0.96, ...
        'eta_pat',      0.74, ...
        'eta_gen',      0.91, ...
        'eta_vfd_t',    0.96, ...
        'f_darcy',      0.01687, ...
        'h_loss_m',     0.7955, ...
        'E_grav_kWh',   9.8100, ...
        'E_out_kWh',    6.2157, ...
        'E_in_kWh',     14.1603, ...
        'P_turb_kW',    4.973, ...
        'P_pump_kW',    11.328, ...
        't_cycle_hr',   1.25, ...
        'eta_rte_pct',  43.90, ...
        'capex_INR',    3000000.0, ...
        'elec_rep_INR', 420000.0, ...
        'elec_life_yr', 15.0, ...
        'om_frac',      0.020, ...
        'life_yr',      25.0 ...
    );
    params.phs.cases.case2 = struct( ...
        'name',         'Case 2: Zero-Amenity Balance Tank Only', ...
        'V_usable_m3',  25.0, ...
        'dh_max_m',     0.00, ...
        'V_sump_m3',    35.0, ...
        'A_sump_m2',    17.5, ...
        'H_gross_m',    38.0, ...
        'D_pipe_m',     0.100, ...
        'L_pipe_m',     52.0, ...
        'K_minor_sum',  6.0, ...
        'Q_m3s',        0.010, ...
        'eta_pump',     0.76, ...
        'eta_motor',    0.90, ...
        'eta_vfd_p',    0.95, ...
        'eta_pat',      0.70, ...
        'eta_gen',      0.89, ...
        'eta_vfd_t',    0.95, ...
        'f_darcy',      0.01801, ...
        'h_loss_m',     1.2696, ...
        'E_grav_kWh',   2.5888, ...
        'E_out_kWh',    1.4810, ...
        'E_in_kWh',     4.1170, ...
        'P_turb_kW',    2.133, ...
        'P_pump_kW',    5.929, ...
        't_cycle_hr',   25.0 / (0.010 * 3600.0), ...
        'eta_rte_pct',  35.97, ...
        'capex_INR',    1800000.0, ...
        'elec_rep_INR', 300000.0, ...
        'elec_life_yr', 15.0, ...
        'om_frac',      0.020, ...
        'life_yr',      25.0 ...
    );
    params.phs.cases.case3 = struct( ...
        'name',         'Case 3: Augmented Multi-Tank Alternative (DS3-Ext)', ...
        'V_usable_m3',  500.0, ...
        'dh_max_m',     0.40, ...
        'V_sump_m3',    600.0, ...
        'A_sump_m2',    300.0, ...
        'H_gross_m',    45.0, ...
        'D_pipe_m',     0.250, ...
        'L_pipe_m',     65.0, ...
        'K_minor_sum',  6.5, ...
        'Q_m3s',        0.060, ...
        'eta_pump',     0.82, ...
        'eta_motor',    0.93, ...
        'eta_vfd_p',    0.96, ...
        'eta_pat',      0.77, ...
        'eta_gen',      0.92, ...
        'eta_vfd_t',    0.96, ...
        'f_darcy',      0.01503, ...
        'h_loss_m',     0.7925, ...
        'E_grav_kWh',   61.3125, ...
        'E_out_kWh',    40.9621, ...
        'E_in_kWh',     85.2243, ...
        'P_turb_kW',    17.696, ...
        'P_pump_kW',    36.817, ...
        't_cycle_hr',   500.0 / (0.060 * 3600.0), ...
        'eta_rte_pct',  48.06, ...
        'capex_INR',    18000000.0, ...
        'elec_rep_INR', 1500000.0, ...
        'elec_life_yr', 15.0, ...
        'om_frac',      0.020, ...
        'life_yr',      25.0 ...
    );

    % Chilled-Water Thermal Energy Storage (TES) Benchmark [Module 2 PHS-49 & Mod 5]
    tes_e_th_kWh = (90.0 * 1000.0 * 4.186 * 8.0) / 3600.0; % 837.20 kWh_th
    tes_e_el_kWh = tes_e_th_kWh / 4.0;                     % 209.30 kWh_el
    params.phs.tes = struct( ...
        'V_water_m3',          90.0, ...
        'rho_water',           1000.0, ...
        'cp_kJ_kgK',           4.186, ...
        'dT_C',                8.0, ...
        'COP',                 4.0, ...
        'E_thermal_kWh',       tes_e_th_kWh, ...
        'E_elec_equiv_kWh',    tes_e_el_kWh, ...
        'ratio_vs_phs_case1',  tes_e_el_kWh / params.phs.cases.case1.E_out_kWh, ...
        'thermal_rte',         0.90, ...
        'cooling_days_yr',     240.0, ...
        'embodied_net_tCO2e',  25.548 ...
    );

    % ---------------------------------------------------------------------
    % 9. Interlinking VSC, LCL, DDSRF-PLL & GFM Control Extensions [Mod 4 Sec 8]
    % ---------------------------------------------------------------------
    params.vsc.I_rated_rms_A   = (params.vsc.S_rated_kVA * 1000.0) / (sqrt(3.0) * params.grid.V_ll_rms);
    params.vsc.I_rated_peak_A  = sqrt(2.0) * params.vsc.I_rated_rms_A;
    params.vsc.Z_base_ohm      = (params.grid.V_ll_rms ^ 2) / (params.vsc.S_rated_kVA * 1000.0);
    params.vsc.L_tot_H         = params.vsc.L1_H + params.vsc.L2_H;
    params.vsc.R_tot_ohm       = 0.015 * params.vsc.Z_base_ohm; % Exact verify_control_models.py L563
    params.vsc.f_bw_idq_Hz     = params.vsc.f_sw_Hz / 12.0;     % 833.33 Hz

    % DDSRF-PLL decoupling LPF cutoff & damping (Mod 4 Eq. 56)
    params.vsc.omega_f_ddsrf   = params.grid.omega_nom / sqrt(2.0); % 222.144 rad/s
    params.vsc.pll_zeta        = 0.707;
    params.vsc.pll_fn_Hz       = 22.0;
    params.vsc.pll_wn_rads     = 2.0 * pi * 22.0;

    % GFM outer voltage loop & inner current loop PI gains (Islanded Mode M11)
    params.vsc.f_bw_vgfm_Hz    = 120.0;
    w_vgfm                     = 2.0 * pi * params.vsc.f_bw_vgfm_Hz;
    params.vsc.gfm_Kp_v        = params.vsc.Cf_F * w_vgfm;          % [A/V]
    params.vsc.gfm_Ki_v        = params.vsc.gfm_Kp_v * (w_vgfm / 3.0); % [A/(V*s)]
    params.vsc.gfm_Kp_i        = params.vsc.Kp_idq;
    params.vsc.gfm_Ki_i        = params.vsc.Ki_idq;

    % GFL outer DC-bus voltage loop PI gains (Grid-Connected Vdc=750V)
    params.vsc.f_bw_vdc_gfl_Hz = 45.0;
    w_vdc_gfl                  = 2.0 * pi * params.vsc.f_bw_vdc_gfl_Hz;
    params.vsc.gfl_Kp_vdc      = params.dc_bus.C_dc_F * w_vdc_gfl;
    params.vsc.gfl_Ki_vdc      = params.vsc.gfl_Kp_vdc * (w_vdc_gfl / 3.0);

    % IEEE 1547-2018 Table 26 & IEEE 519-2022 Harmonic Distortion Limits
    params.vsc.thd_limit_pct   = 5.0;  % IEEE 1547 Table 26 TRD <= 5.0%
    params.vsc.thd_v_limit_pct = 3.0;  % Mod 4 T13 PCC voltage THD target < 3.0%
    params.vsc.ieee1547_odd_h_limits_pct = struct( ...
        'h_lt_11',  4.0, ...
        'h_11_16',  2.0, ...
        'h_17_22',  1.5, ...
        'h_23_34',  0.6, ...
        'h_35_50',  0.3 ...
    );

    % ---------------------------------------------------------------------
    % 10. Islanding Detection & Grid Sync Extensions [Mod 4 Sec 7 & 8]
    % ---------------------------------------------------------------------
    params.islanding.T_vui_freeze_s      = 0.040;  % [s] Pre-event baseline freeze Td
    params.islanding.VUI_baseline_amb_pct= 0.80;   % [%] Ambient Delhi LV grid VUI
    params.islanding.ROCOF_alert_Hz_s    = 0.30;   % [Hz/s] Tier 3 passive alert trigger
    params.islanding.T_breaker_open_s    = 0.030;  % [s] Motorized ACB opening time
    params.islanding.T_shed_max_s        = 0.060;  % [s] Bus B shedding latency cap
    params.islanding.OF_discom_Hz        = 51.0;   % [Hz] Tight local DISCOM OF window (NDZ Eq. 50)
    params.islanding.UF_discom_Hz        = 49.0;   % [Hz] Tight local DISCOM UF window (NDZ Eq. 50)
    params.islanding.OV2_t_s             = 0.16;   % [s] IEEE 1547 Table 12/13 clearing timers
    params.islanding.OV1_t_s             = 2.00;   % [s]
    params.islanding.UV1_cat2_pu         = 0.70;
    params.islanding.UV1_cat2_t_s        = 10.0;
    params.islanding.UV2_cat2_pu         = 0.45;
    params.islanding.UV2_cat2_t_s        = 0.16;
    params.islanding.UV1_cat3_t_s        = 21.0;
    params.islanding.UV2_cat3_t_s        = 2.00;
    params.islanding.sfs_cf0             = 0.015;  % Active Sandia Frequency Shift base chop frac
    params.islanding.sfs_k_gain          = 0.050;  % Active SFS positive feedback gain

    params.sync.T_sync_hold_s            = 0.50;   % [s] Continuous sync-check hold before close
    params.sync.dV_step_max_pct          = 5.0;    % [%] IEEE 1547 Cl. 4.10.4 LV voltage step limit
    params.sync.sync_bracket             = '0-500 kVA';

    % ---------------------------------------------------------------------
    % 11. EMS Extensions [Modules 2, 3, 4]
    % ---------------------------------------------------------------------
    params.ems.tod_summer_months         = [5, 6, 7, 8, 9];         % May-Sep DERC ToD season
    params.ems.tod_peak_hours            = [14, 15, 16, 22, 23, 0]; % 14:00-17:00 & 22:00-01:00 IST
    params.ems.tod_offpeak_hours         = [4, 5, 6, 7, 8, 9];      % 04:00-10:00 IST
    params.ems.tod_peak_mult             = 1.20;                    % +20% ToD peak surcharge
    params.ems.tod_offpeak_mult          = 0.80;                    % -20% ToD off-peak rebate
    params.ems.SOC_offpeak_prechg_max    = 0.85;                    % Mode M05 off-peak pre-charge cap
    params.ems.n_modes                   = 12;
    params.ems.default_strategy          = 'HPD';                   % 'LF', 'CC', or 'HPD'

    % ---------------------------------------------------------------------
    % 12. Economics & NDMC/DERC Tariff Struct [Modules 1, 2, 3 + Base Paper]
    % ---------------------------------------------------------------------
    params.econ = struct();
    params.econ.project_life_yr          = 25;
    params.econ.N                        = 25;
    params.econ.FX                       = 84.50;                   % [INR/USD]
    params.econ.i_nom                    = 0.0921;                  % 9.21% CERC normative WACC
    params.econ.inf                      = 0.0450;                  % 4.50% RBI CPI anchor
    params.econ.i_real                   = (params.econ.i_nom - params.econ.inf) / (1.0 + params.econ.inf);
    ir                                   = params.econ.i_real;
    ny                                   = params.econ.N;
    params.econ.CRF                      = (ir * ((1.0 + ir) ^ ny)) / (((1.0 + ir) ^ ny) - 1.0);
    params.econ.PWF                      = 1.0 / params.econ.CRF;
    params.econ.tariff_escalation_yr     = 0.0;                     % Real-terms Mod 3 base (P5 optional: 0.014)

    % NDMC / DERC 11 kV HT Commercial Tariff Formula Constants
    params.econ.base_fixed_INR_kVA       = 250.0;                   % [INR/kVA/mo] DERC base
    params.econ.base_energy_INR_kVAh     = 8.50;                    % [INR/kVAh] DERC base
    params.econ.hv_rebate_11kV           = 0.03;                    % 3.0% 11 kV supply rebate
    params.econ.power_factor             = 0.98;                    % APFC target PF
    params.econ.base_energy_11kV_kWh     = (params.econ.base_energy_INR_kVAh * (1.0 - params.econ.hv_rebate_11kV)) / params.econ.power_factor;
    params.econ.export_INR_kWh           = 5.00;                    % Conservative APPC credit
    params.econ.net_metering_cap_kW      = 500.0;                   % Statutory DERC commercial cap
    params.econ.mdi_overrun_penalty_frac = 0.30;                    % +30% surcharge on excess > 1.05*CD
    params.econ.mdi_overrun_margin       = 1.05;

    params.econ.tariff_scenarios = struct();
    params.econ.tariff_scenarios.Conservative = build_tariff_scenario( ...
        'Scenario A - Conservative (8.75% PPAC)', 0.08, 0.00, 0.0875, 0.05, params.econ);
    params.econ.tariff_scenarios.Base = build_tariff_scenario( ...
        'Scenario B - Base (22.0% PPAC)', 0.08, 0.00, 0.2200, 0.05, params.econ);
    params.econ.tariff_scenarios.High_PPAC = build_tariff_scenario( ...
        'Scenario C - High-PPAC (35% PPAC + 7% Pens)', 0.08, 0.07, 0.3500, 0.05, params.econ);

    % Direct convenience aliases for Scenario B Base
    params.econ.demand_charge_INR_kVA_mo = params.econ.tariff_scenarios.Base.fixed_INR_kVA_mo; % 325.00
    params.econ.tariff_normal_INR_kWh    = params.econ.tariff_scenarios.Base.normal_INR_kWh;   % 11.3579
    params.econ.tariff_peak_INR_kWh      = params.econ.tariff_scenarios.Base.peak_INR_kWh;     % 13.6295
    params.econ.tariff_offpeak_INR_kWh   = params.econ.tariff_scenarios.Base.offpeak_INR_kWh;  % 9.0863
    params.econ.tariff_export_INR_kWh    = params.econ.export_INR_kWh;                         % 5.00
    params.econ.carbon_price_INR_tCO2    = 2500.0;                  % Optional Base Paper P3 carbon benefit
    params.econ.tx_loss_saving_frac      = 0.06;                    % Optional Base Paper P3 T&D credit

    % ---------------------------------------------------------------------
    % 13. Cradle-to-Grave 25-Year LCA Struct [Module 5 run_lca_model.py]
    % ---------------------------------------------------------------------
    params.lca = struct();
    params.lca.project_life_yr         = 25.0;
    params.lca.EF_grid                 = 0.7270;  % [tCO2/MWh = kgCO2/kWh] CEA v20.0 Scope 2
    params.lca.EF_grid_v21             = 0.7100;  % CEA v21.0
    params.lca.EF_grid_cm50            = 0.7570;  % CEA v20.0 CM 50:50
    params.lca.EF_grid_cm75            = 0.8600;  % CEA v20.0 CM 75:25
    params.lca.EF_grid_om              = 0.9620;  % CEA v20.0 Simple Operating Margin
    params.lca.td_loss_frac            = 0.1000;  % 10% HV + NDMC 11 kV T&D loss
    params.lca.EF_grid_td_adder        = params.lca.EF_grid * (1.0 / (1.0 - params.lca.td_loss_frac) - 1.0);
    params.lca.EF_grid_lca_base        = 0.8900;  % [kgCO2-eq/kWh] Full India 11 kV cradle-to-meter LCA
    params.lca.EF_grid_upstream_adder  = params.lca.EF_grid_lca_base - (params.lca.EF_grid + params.lca.EF_grid_td_adder);
    params.lca.dyn_decarb_25yr_mult    = 0.7500;  % 50% linear decay Yr 1->25
    params.lca.EF_grid_op_dyn          = params.lca.EF_grid * params.lca.dyn_decarb_25yr_mult;
    params.lca.EF_grid_lca_dyn         = params.lca.EF_grid_lca_base * params.lca.dyn_decarb_25yr_mult;
    params.lca.coal_kg_per_kWh         = 0.5440;  % Indian thermal coal proxy at 11 kV meter

    % Multi-pollutant grid emission factors (Base Paper P5 Table 3 / P6)
    params.lca.EF_SO2_kg_kWh           = 0.00274;
    params.lca.EF_NOx_kg_kWh           = 0.00134;
    params.lca.EF_PM_kg_kWh            = 0.00002;

    % ReCiPe 2016 (Hierarchist, 100-yr) Midpoint-to-Endpoint CFs
    params.lca.recipe_hh_daly_per_kg   = 9.28e-7;
    params.lca.recipe_eq_terr_per_kg   = 2.80e-9;
    params.lca.recipe_eq_fw_per_kg     = 7.65e-14;
    params.lca.recipe_eq_tot_per_kg    = params.lca.recipe_eq_terr_per_kg + params.lca.recipe_eq_fw_per_kg;

    % Embodied Carbon Factors (exact run_lca_model.py L94-131)
    params.lca.EF_pv_module_kWp        = 810.0;   % [kgCO2-eq/kWp]
    params.lca.EF_pv_bos_kWp           = 210.0;   % [kgCO2-eq/kWp]
    params.lca.EF_pv_inv_kW            = 60.0;    % [kgCO2-eq/kW_AC]
    params.lca.EF_wind_vawt_kW         = 960.0;   % [kgCO2-eq/kW] (4,800 kg / 5 kW unit)
    params.lca.wind_yr20_overhaul_frac = 0.50;
    params.lca.EF_lfp_cell_pack_kWh    = 85.0;    % [kgCO2-eq/kWh_nom]
    params.lca.EF_lfp_peripheral_kWh   = 20.0;    % [kgCO2-eq/kWh_nom]
    params.lca.lfp_periph_repl_frac    = 0.50;
    params.lca.EF_bess_pcs_kW          = 65.0;    % [kgCO2-eq/kW]

    % ICE v3.0 Materials & Pool-PHS BOM Embodied Totals (exact run_lca_model.py L100-275)
    params.lca.ice_galv_steel          = 2.76;    % [kgCO2-eq/kg]
    params.lca.ice_ss316l              = 6.15;    % [kgCO2-eq/kg]
    params.lca.ice_cast_iron           = 2.05;    % [kgCO2-eq/kg]
    params.lca.ice_copper              = 2.71;    % [kgCO2-eq/kg]
    params.lca.ice_concrete_rc_m3      = 410.0;   % [kgCO2-eq/m^3]
    params.lca.ice_hdpe                = 2.10;    % [kgCO2-eq/kg]
    params.lca.ice_epdm                = 4.49;    % [kgCO2-eq/kg]
    params.lca.EF_gfrp_blade           = 3.80;    % [kgCO2-eq/kg]
    params.lca.EF_ndfeb_magnet         = 30.0;    % [kgCO2-eq/kg]
    params.lca.EF_vfd_kW               = 80.0;    % [kgCO2-eq/kW]
    params.lca.EF_pat_em_kW            = 125.0;   % [kgCO2-eq/kW]

    % Bottom-up Pool-PHS embodied totals [tCO2-eq] matching run_lca_model.py exactly
    c1_mat_kg = 39.1 * 410.0 + 450.0 * 2.10 + 1132.0 * 6.15 + 750.0 * 2.76 + ...
                320.0 * 4.49 + 15.0 * 125.0 + 15.0 * 80.0 + 180.0 * 2.71;
    params.lca.phs_case1_init_tCO2e    = (1.05 * c1_mat_kg) / 1000.0; % 32.5578 tCO2-eq
    params.lca.phs_case1_repl_tCO2e    = (15.0 * 80.0 + 0.30 * 15.0 * 125.0 + 0.30 * 320.0 * 4.49) / 1000.0; % 2.1935 t

    c3_mat_kg = 242.4 * 410.0 + 2200.0 * 2.10 + 2725.0 * 6.15 + 2200.0 * 2.76 + ...
                950.0 * 4.49 + 40.0 * 125.0 + 40.0 * 80.0 + 400.0 * 2.71;
    params.lca.phs_case3_init_tCO2e    = (1.05 * c3_mat_kg) / 1000.0; % 147.4035 tCO2-eq
    params.lca.phs_case3_repl_tCO2e    = (40.0 * 80.0 + 0.30 * 40.0 * 125.0 + 0.30 * 950.0 * 4.49) / 1000.0; % 5.9797 t

    cf_mat_kg = 150.0 * 2.10 + 420.0 * 2.10 + 350.0 * 2.76 + 160.0 * 4.49 + ...
                15.0 * 125.0 + 15.0 * 80.0 + 180.0 * 2.71;
    params.lca.phs_cf_init_tCO2e       = (1.05 * cf_mat_kg) / 1000.0;
    params.lca.phs_cf_repl_tCO2e       = (15.0 * 80.0 + 0.30 * 15.0 * 125.0 + 0.30 * 160.0 * 4.49) / 1000.0;

    % End-of-Life (EoL) net credit fractions (positive = GHG credit subtracted)
    params.lca.eol = struct();
    params.lca.eol.Conservative_CutOff = struct('PV', -0.02, 'Wind', 0.08, 'BESS', -0.03, 'PHS_C1', 0.04, 'PHS_C3', 0.01);
    params.lca.eol.Base_Commercial     = struct('PV',  0.10, 'Wind', 0.18, 'BESS',  0.04, 'PHS_C1', 0.14, 'PHS_C3', 0.10);
    params.lca.eol.Optimistic_Circular = struct('PV',  0.18, 'Wind', 0.25, 'BESS',  0.16, 'PHS_C1', 0.20, 'PHS_C3', 0.15);

    % ---------------------------------------------------------------------
    % 14. Optimization, AHP/MCDM & Monte Carlo Struct [Base Paper P2/P4/P5/P8]
    % ---------------------------------------------------------------------
    params.opt = struct();
    params.opt.seed               = 20250101;
    params.opt.var_names          = {'P_PV_kWp', 'P_WT_kW', 'E_BESS_kWh', 'V_PHS_m3'};
    params.opt.lb                 = [0.0,   0.0,   0.0,    0.0];
    params.opt.ub                 = [240.0, 30.0,  800.0,  90.0];   % Site physical bounds
    params.opt.ub_site            = [240.0, 30.0,  800.0,  90.0];
    params.opt.ub_extended        = [1200.0, 30.0, 1200.0, 500.0];  % Extended canopy / multi-tank
    params.opt.roof_area_avail_m2 = 1600.0;
    params.opt.lpsp_max_grid      = 0.0;
    params.opt.lpsp_max_island    = 0.01;
    params.opt.der_max            = 0.30;
    params.opt.penalty_infeasible = 1e10;

    % Module 3 discrete HOMER search space grids
    params.opt.grid_pv_kWp        = [0, 60, 120, 180, 240];
    params.opt.grid_wind_kW       = [0, 5, 10, 15, 20, 25, 30];
    params.opt.grid_bess_kWh      = [0, 100, 200, 300, 400, 500, 600, 800];

    % Metaheuristic hyperparameters (PSO / GA / GWO / NSGA-II)
    params.opt.pso   = struct('n_pop', 30, 'max_iter', 100, 'w_max', 0.90, 'w_min', 0.40, ...
                              'c1', 1.50, 'c2', 1.50, 'stall_tol', 1e-10, 'stall_iter', 30);
    params.opt.ga    = struct('n_pop', 30, 'max_iter', 100, 'p_cross', 0.90, 'p_mut', 0.05, 'elite_count', 2);
    params.opt.gwo   = struct('n_pop', 30, 'max_iter', 100);
    params.opt.nsga2 = struct('n_pop', 30, 'max_gen', 60, 'p_cross', 0.90, 'p_mut', 0.05, 'eta_c', 15.0, 'eta_m', 20.0);

    % Base Paper P4 Stakeholder AHP Weights (DMS 1-4: [w_Supply, w_Grid, w_Cost])
    params.opt.ahp_obj_names = {'Supply', 'Grid', 'Cost'};
    params.opt.dms = struct( ...
        'DMS1_Balanced_Utopia',   [1.0/3.0, 1.0/3.0, 1.0/3.0], ...
        'DMS2_EndUser_Resilience',[0.761,   0.082,   0.158], ...
        'DMS3_Grid_TSO',          [0.158,   0.761,   0.082], ...
        'DMS4_Investor_Cost',     [0.158,   0.082,   0.761] ...
    );
    params.opt.dms_matrix = [ ...
        1.0/3.0, 1.0/3.0, 1.0/3.0; ...
        0.761,   0.082,   0.158; ...
        0.158,   0.761,   0.082; ...
        0.158,   0.082,   0.761 ...
    ];

    % Base Paper P8 6-factor nZEB sizing weights [cost, dep, grid, peak, RES, aut]
    params.opt.nzeb_equal_weights    = ones(1, 6) / 6.0;
    params.opt.nzeb_autonomy_weights = [0.10, 0.10, 0.10, 0.10, 0.10, 0.50];

    % Monte Carlo uncertainty settings (Base Paper P2)
    params.opt.mc = struct( ...
        'n_samples_default', 5000, ...
        'n_samples_fast',    1000, ...
        'capex_cv',          0.12, ...
        'tariff_cv',         0.10, ...
        'discount_cv',       0.10, ...
        'rte_cv',            0.03, ...
        'om_cv',             0.10 ...
    );

    % ---------------------------------------------------------------------
    % 15. Apply optional caller overrides cleanly (recursive struct merge)
    % ---------------------------------------------------------------------
    if isstruct(override_struct)
        ov_clean = override_struct;
        if isfield(ov_clean, 'quiet')
            ov_clean = rmfield(ov_clean, 'quiet');
        end
        params = apply_struct_overrides(params, ov_clean);
    end
end

% =========================================================================
% LOCAL HELPER FUNCTIONS
% =========================================================================

function base = load_canonical_locked_params(init_script_path, quiet)
% Execute locked 04_simulink_control_ems/init_nanogrid_params.m inside an
% isolated local function scope. Pre-declaring all 11 struct names binds them
% statically as local variables (preventing 'grid' from shadowing built-in
% grid() in MATLAB/Octave).

    sim_cfg   = [];
    grid      = [];
    dc_bus    = [];
    pv        = [];
    wind      = [];
    bess      = [];
    phs       = [];
    vsc       = [];
    ems       = [];
    islanding = [];
    sync      = [];

    % Preserve path across init_nanogrid_params.m's "clearvars -except sim_override;"
    sim_override = struct('init_script_path', init_script_path); %#ok<NASGU>
    if quiet
        evalc('run(sim_override.init_script_path);');
    else
        run(sim_override.init_script_path);
    end

    base = struct();
    base.sim_cfg   = sim_cfg;
    base.grid      = grid;
    base.dc_bus    = dc_bus;
    base.pv        = pv;
    base.wind      = wind;
    base.bess      = bess;
    base.phs       = phs;
    base.vsc       = vsc;
    base.ems       = ems;
    base.islanding = islanding;
    base.sync      = sync;
end

function sc = build_tariff_scenario(label, reg, pens, ppac, tax, econ_base)
    fixed_mult  = 1.0 + reg + pens + ppac;
    energy_mult = 1.0 + reg + pens + ppac + tax;
    fixed_rate  = econ_base.base_fixed_INR_kVA * fixed_mult;
    e_norm      = econ_base.base_energy_11kV_kWh * energy_mult;
    sc = struct( ...
        'label',            label, ...
        'reg',              reg, ...
        'pens',             pens, ...
        'ppac',             ppac, ...
        'tax',              tax, ...
        'fixed_mult',       fixed_mult, ...
        'energy_mult',      energy_mult, ...
        'fixed_INR_kVA_mo', fixed_rate, ...
        'normal_INR_kWh',   e_norm, ...
        'peak_INR_kWh',     e_norm * 1.20, ...
        'offpeak_INR_kWh',  e_norm * 0.80, ...
        'export_INR_kWh',   econ_base.export_INR_kWh ...
    );
end

function dst = apply_struct_overrides(dst, src)
    fnames = fieldnames(src);
    for k = 1:numel(fnames)
        fn = fnames{k};
        val = src.(fn);
        if isstruct(val) && isfield(dst, fn) && isstruct(dst.(fn)) && isscalar(val) && isscalar(dst.(fn))
            dst.(fn) = apply_struct_overrides(dst.(fn), val);
        else
            dst.(fn) = val;
        end
    end
end
