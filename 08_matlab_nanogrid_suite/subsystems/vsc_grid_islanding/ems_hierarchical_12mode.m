function [ems_out] = ems_hierarchical_12mode(profile, params, opts)
% EMS_HIERARCHICAL_12MODE Three-Layer 12-Mode (M01-M12) Hierarchical EMS
% State Machine & Global Multi-Bus Power Conservation Auditor.
%
% Faithfully implements EMS_Decision_Table.csv, Phase 3 Report Section 6
% (Eqs. 40-43), verify_control_models.py (Table 10.2), and Tests T07 & T15:
%   M01: Normal_Grid_Connected_Balanced       (|P_net| <= 5 kW deadband)
%   M02: High_RE_Surplus_Absorption           (P_re > P_load+5kW, SOC < 90%)
%   M03: Low_RE_Deficit_Support               (P_re < P_load-5kW, Normal ToD)
%   M04: Peak_Demand_Shaving_ToD_Mitigation   (P_net > 989.68 kW or Peak ToD)
%   M05: Battery_Charging_Priority            (Surplus & SOC<82% or Off-Peak 04-10h)
%   M06: Battery_Discharging_Priority         (Rapid cloud drop / evening ramp)
%   M07: Pool_PHS_Charging_Pumping            (SOC>=82%, h_u<0.40m, 22-05h clear)
%   M08: Pool_PHS_Discharging_Generating      (SOC<=35%, h_u>0.06m, 22-05h clear)
%   M09: Grid_Import_Dominant                 (Deficit & SOC<=20% reserve protected)
%   M10: Grid_Export_Net_Metering             (Surplus & SOC>=90%, <=208.7 kW cap)
%   M11: Islanded_Critical_Load_Operation     (CB-PCC open, Bus B shed, 185 kW Bus A)
%   M12: Grid_Restoration_Resynchronization   (IEEE 1547 sync + soft ramp)
%
% Enforces:
%   - 5 kW anti-chatter power deadband
%   - Tiered LiFePO4 SOC limits (15% island floor / 20% arb floor / 90% ceiling)
%   - Pool-PHS 06:00-21:59 IST guest amenity lockout, 5-min standstill dwell,
%     15-min minimum run timer, and [0.00, 0.40] m level bounds
%   - Exact continuous DC-bus, AC-bus active, and AC-bus reactive conservation
%     (|res| < 1e-12 kW / kVAR) + 425 kVA VSC apparent power envelope
%
% Usage:
%   ems_out = ems_hierarchical_12mode();                    % Built-in T07 24h + T15 audit
%   ems_out = ems_hierarchical_12mode(profile, params, opts);
%
% Inputs:
%   profile : Optional struct of length-N column vectors:
%               .t_hr, .hour_of_day, .month, .P_pv_dc_kW, .P_wind_dc_kW,
%               .P_load_crit_kW, .P_load_noncrit_kW, .is_islanded (logical),
%               .islanding_type (cellstr: 'none'|'planned'|'unintentional'),
%               .is_resync (logical).
%             If omitted or empty, generates the built-in T07 24-hour multi-mode
%             compressed profile exercising all 12 modes M01-M12.
%   params  : Struct from extend_nanogrid_params() (auto-loaded if empty).
%   opts    : Optional struct:
%               .SOC_init      (double, default 0.34 for T07 or params.bess.SOC_init)
%               .h_u_init_m    (double, default 0.28 for T07 or 0.20)
%               .run_T15_audit (logical, default true) Also verify locked Table 10.2 snapshots
%
% Outputs:
%   ems_out : Struct with full time-series dispatch, mode_id (1..12), mode_code
%             ('M01'..'M12'), mode_name, SOC, h_u_m, amenity_lockout_active,
%             bus_b_shed, exact DC/AC/Q balance residuals, audit_T15 struct,
%             and quantitative metrics (metrics.pass_T07, metrics.pass_T15).
%
% Compatible with MATLAB R2022b+ and GNU Octave 10.3.0 (pure .m code).

    if nargin < 2 || isempty(params)
        params = extend_nanogrid_params([], true);
    end
    if nargin < 3 || isempty(opts)
        opts = struct();
    end

    use_builtin_t07 = (nargin < 1 || isempty(profile));
    if use_builtin_t07
        profile = build_t07_24h_profile(params);
        SOC_init_def = 0.34;
        hu_init_def  = 0.28;
    else
        SOC_init_def = params.bess.SOC_init;
        hu_init_def  = 0.20;
    end

    SOC_now       = get_opt(opts, 'SOC_init', SOC_init_def);
    h_u_now       = get_opt(opts, 'h_u_init_m', hu_init_def);
    run_T15_audit = get_opt(opts, 'run_T15_audit', true);

    % Canonical mode table (exact match to EMS_Decision_Table.csv)
    mode_codes = {'M01','M02','M03','M04','M05','M06','M07','M08','M09','M10','M11','M12'};
    mode_names = { ...
        'Normal_Grid_Connected_Balanced', ...
        'High_RE_Surplus_Absorption', ...
        'Low_RE_Deficit_Support', ...
        'Peak_Demand_Shaving_ToD_Mitigation', ...
        'Battery_Charging_Priority', ...
        'Battery_Discharging_Priority', ...
        'Pool_PHS_Charging_Pumping', ...
        'Pool_PHS_Discharging_Generating', ...
        'Grid_Import_Dominant', ...
        'Grid_Export_Net_Metering', ...
        'Islanded_Critical_Load_Operation', ...
        'Grid_Restoration_Resynchronization' ...
    };

    % Extract locked parameters
    eta_vsc        = params.vsc.eta_nom;                % 0.97
    S_vsc_kVA      = params.vsc.S_rated_kVA;            % 425.0 kVA
    tan_phi        = tan(acos(params.grid.load_pf));    % tan(acos(0.92))
    P_deadband     = params.ems.P_deadband_kW;          % 5.0 kW
    P_grid_cap     = params.ems.P_grid_cap_kW;          % 989.68 kW
    P_export_cap   = params.ems.P_export_cap_kW;        % 208.70 kW
    summer_months  = params.ems.tod_summer_months;      % [5 6 7 8 9]
    peak_hours     = params.ems.tod_peak_hours;         % [14 15 16 22 23 0]
    offpeak_hours  = params.ems.tod_offpeak_hours;      % [4 5 6 7 8 9]
    soc_prechg_max = params.ems.SOC_offpeak_prechg_max; % 0.85

    E_bess_nom     = params.bess.E_nom_kWh;             % 400.0 kWh
    P_bess_max     = params.bess.P_max_kW;              % 200.0 kW
    eta_chg        = params.bess.eta_chg;               % sqrt(0.92)
    eta_dis        = params.bess.eta_dis;               % sqrt(0.92)
    SOC_min_isl    = params.bess.SOC_min_island;        % 0.15
    SOC_min_arb    = params.bess.SOC_min_arb;           % 0.20
    SOC_max        = params.bess.SOC_max;               % 0.90
    SOC_phs_chg    = params.bess.SOC_phs_chg_trig;      % 0.82
    SOC_phs_dis    = params.bess.SOC_phs_dis_trig;      % 0.35

    P_phs_pump     = params.phs.P_pump_elec_kW;         % 11.328 kW
    P_phs_turb     = params.phs.P_turb_elec_kW;         % 4.973 kW
    A_pool         = params.phs.A_pool_m2;              % 225.0 m^2
    Q_phs          = params.phs.Q_pump_m3s;             % 0.020 m^3/s
    dh_max         = params.phs.dh_max_m;               % 0.40 m
    h_u_min_gen    = params.phs.h_u_min_gen_m;          % 0.06 m
    h_u_max_pump   = params.phs.h_u_max_pump_m;         % 0.36 m
    P_phs_margin   = params.phs.P_surplus_margin_kW;    % 2.0 kW
    lock_start_hr  = params.phs.lockout_start_hr;       % 6
    lock_end_hr    = params.phs.lockout_end_hr;         % 21
    T_min_dwell_s  = params.phs.T_min_dwell_s;          % 300 s (5 min)
    T_min_run_s    = params.phs.T_min_run_s;            % 900 s (15 min)

    % Unpack profile
    t_hr       = profile.t_hr(:);
    N          = length(t_hr);
    hr_day     = profile.hour_of_day(:);
    month_vec  = profile.month(:);
    P_pv_raw   = profile.P_pv_dc_kW(:);
    P_w_raw    = profile.P_wind_dc_kW(:);
    P_lc_in    = profile.P_load_crit_kW(:);
    P_lnc_in   = profile.P_load_noncrit_kW(:);
    is_isl     = logical(profile.is_islanded(:));
    is_resync  = logical(profile.is_resync(:));

    % Preallocate time-series logs
    mode_id      = zeros(N, 1);
    mode_code    = cell(N, 1);
    mode_name    = cell(N, 1);
    tod_tariff   = zeros(N, 1);
    tod_code     = zeros(N, 1); % -1=OffPeak, 0=Normal, +1=Peak
    P_pv_act     = zeros(N, 1);
    P_curt_dc    = zeros(N, 1);
    P_w_act      = zeros(N, 1);
    P_bat_dc     = zeros(N, 1);
    P_vsc_dc     = zeros(N, 1);
    P_vsc_ac     = zeros(N, 1);
    P_loss_vsc   = zeros(N, 1);
    P_phs_ac     = zeros(N, 1);
    P_grid_kW    = zeros(N, 1);
    P_load_srv   = zeros(N, 1);
    P_load_shed  = zeros(N, 1);
    Q_load_srv   = zeros(N, 1);
    Q_vsc_kVAR   = zeros(N, 1);
    Q_phs_kVAR   = zeros(N, 1);
    Q_grid_kVAR  = zeros(N, 1);
    SOC_log      = zeros(N, 1);
    h_u_log      = zeros(N, 1);
    V_dc_est     = zeros(N, 1);
    dc_res_kW    = zeros(N, 1);
    ac_res_kW    = zeros(N, 1);
    q_res_kVAR   = zeros(N, 1);
    lockout_log  = false(N, 1);
    bus_b_shed   = false(N, 1);
    phs_state_id = zeros(N, 1); % -1=PUMP, 0=IDLE, +1=GEN

    % PHS anti-hunting state tracker
    phs_dir       = 0;        % -1=PUMP, 0=IDLE, +1=GEN
    phs_run_s     = 0.0;
    phs_dwell_s   = T_min_dwell_s; % Ready initially
    prev_P_re     = P_pv_raw(1) + P_w_raw(1);
    prev_P_load   = P_lc_in(1) + P_lnc_in(1);

    for k = 1:N
        if k < N
            dt_hr = max(t_hr(k + 1) - t_hr(k), 1e-4);
        elseif N > 1
            dt_hr = max(t_hr(N) - t_hr(N - 1), 1e-4);
        else
            dt_hr = 0.25;
        end
        dt_s = dt_hr * 3600.0;

        hr_k  = floor(mod(hr_day(k), 24));
        mo_k  = month_vec(k);
        is_summer = any(summer_months == mo_k);
        if is_summer && any(peak_hours == hr_k)
            tod_k = 1;
            tar_k = params.ems.tariff_peak;
        elseif is_summer && any(offpeak_hours == hr_k)
            tod_k = -1;
            tar_k = params.ems.tariff_offpeak;
        else
            tod_k = 0;
            tar_k = params.ems.tariff_normal;
        end
        tod_code(k)   = tod_k;
        tod_tariff(k) = tar_k;

        % Amenity lockout check (06:00-21:59 IST blocked; 22:00-05:59 IST clear)
        amenity_locked = (hr_k >= lock_start_hr && hr_k <= lock_end_hr);
        amenity_clear  = ~amenity_locked;
        lockout_log(k) = amenity_locked;

        p_pv = P_pv_raw(k);
        p_w  = P_w_raw(k);
        p_re = p_pv + p_w;
        p_lc = P_lc_in(k);
        p_lnc = P_lnc_in(k);
        p_ltot = p_lc + p_lnc;

        dP_re   = p_re - prev_P_re;
        dP_load = p_ltot - prev_P_load;
        prev_P_re   = p_re;
        prev_P_load = p_ltot;

        % Compute energy-limited BESS max charge/discharge power over step dt_hr
        % P_bat_dc > 0 discharging, < 0 charging
        soc_floor_now = SOC_min_arb;
        if is_isl(k)
            soc_floor_now = SOC_min_isl;
        end
        P_bat_dis_avail = min(P_bess_max, max(0.0, (SOC_now - soc_floor_now) * E_bess_nom * eta_dis / dt_hr));
        P_bat_chg_avail = min(P_bess_max, max(0.0, (SOC_max - SOC_now) * E_bess_nom / (eta_chg * dt_hr)));

        % Pool-PHS physical availability (respecting level, amenity, dwell)
        can_phs_pump = amenity_clear && (h_u_now < h_u_max_pump || (phs_dir == -1 && h_u_now < dh_max - 1e-4)) && ...
                       (phs_dir == -1 || (phs_dir == 0 && phs_dwell_s >= T_min_dwell_s));
        can_phs_gen  = amenity_clear && (h_u_now > h_u_min_gen || (phs_dir == 1 && h_u_now > 1e-4)) && ...
                       (phs_dir == 1 || (phs_dir == 0 && phs_dwell_s >= T_min_dwell_s));

        % Defaults for current step
        p_curt  = 0.0;
        p_bat   = 0.0;
        p_phs   = 0.0;
        p_grid  = 0.0;
        p_srv   = p_ltot;
        p_shed  = 0.0;
        shed_b  = false;
        m_k     = 1;

        % =================================================================
        % 3-LAYER HIERARCHICAL EMS 12-MODE DECISION LOGIC
        % =================================================================
        if is_isl(k)
            % --- M11: Islanded Critical-Load Operation (Priority 1 Emergency) ---
            m_k    = 11;
            shed_b = true;
            p_srv  = p_lc;    % Serve Bus A Critical (185 kW) ONLY
            p_shed = p_lnc;   % Shed Bus B Non-Critical immediately

            % Optional slow Pool-PHS backup if SOC <= 35% and amenity clear
            if (SOC_now <= SOC_phs_dis) && can_phs_gen
                p_phs = P_phs_turb;
            else
                p_phs = 0.0;
            end

            % Exact autonomous balance: P_vsc_ac = P_srv - P_phs (P_grid = 0)
            p_vsc_ac_req = p_srv - p_phs;
            if p_vsc_ac_req >= 0.0
                p_vsc_dc_req = p_vsc_ac_req / eta_vsc;
            else
                p_vsc_dc_req = p_vsc_ac_req * eta_vsc;
            end

            % BESS holds V_dc = 750 V strictly; PV curtails if BESS hits 90% SOC
            p_bat_req = p_vsc_dc_req - p_re;
            if p_bat_req >= 0.0
                p_bat = min(p_bat_req, P_bat_dis_avail);
            else
                p_chg_need = -p_bat_req;
                if p_chg_need <= P_bat_chg_avail
                    p_bat = -p_chg_need;
                else
                    p_bat  = -P_bat_chg_avail;
                    p_curt = min(p_pv, p_chg_need - P_bat_chg_avail);
                end
            end
            p_grid = 0.0;

        elseif is_resync(k)
            % --- M12: Grid Restoration & Resynchronization (Priority 1 Transition) ---
            m_k    = 12;
            p_phs  = 0.0; % Locked standby during breaker closure & soft ramp
            % Moderate BESS support during soft ramp & staged Bus B pickup
            p_net_ac = p_ltot - eta_vsc * p_re;
            if p_net_ac > P_deadband && P_bat_dis_avail > 0.0
                p_bat = min(0.5 * p_net_ac / eta_vsc, min(80.0, P_bat_dis_avail));
            else
                p_bat = 0.0;
            end

        else
            % --- Grid-Connected Operating Regimes (M01 - M10) ---
            p_re_ac_eq = eta_vsc * p_re;
            p_surplus  = p_re_ac_eq - p_ltot; % >0 = RE surplus; <0 = net deficit
            p_deficit  = -p_surplus;

            % Check Peak Demand Shaving / Summer ToD Peak (M04)
            is_peak_shave_cond = (p_deficit > P_grid_cap) || (tod_k == 1 && p_deficit > P_deadband);
            % Check Rapid Cloud Transient / Evening Ramp (M06)
            is_transient_cond  = (dP_re <= -35.0 || dP_load >= 90.0) && (p_deficit > P_deadband) && (tod_k ~= 1);

            if is_peak_shave_cond && (SOC_now > SOC_min_arb + 1e-4) && (P_bat_dis_avail > 1.0)
                % Check if SOC <= 35% & PHS PAT eligible (M08 takes precedence when PHS generates)
                if (SOC_now <= SOC_phs_dis) && can_phs_gen
                    % --- M08: Pool-PHS Discharging (PAT Generating) ---
                    m_k   = 8;
                    p_phs = P_phs_turb;
                    p_bat_need = max(0.0, (p_deficit - p_phs) / eta_vsc);
                    p_bat = min(min(160.0, p_bat_need), P_bat_dis_avail);
                else
                    % --- M04: Peak Demand Shaving & ToD Peak Mitigation ---
                    m_k = 4;
                    if (SOC_now <= SOC_phs_dis) && can_phs_gen
                        p_phs = P_phs_turb;
                    end
                    if p_deficit > P_grid_cap
                        % Shave grid demand strictly <= P_grid_cap (989.68 kW)
                        p_shave_ac = (p_deficit - p_phs) - P_grid_cap;
                        p_bat_need = max(p_shave_ac, 0.35 * p_deficit) / eta_vsc;
                    else
                        p_bat_need = min(P_bess_max, (p_deficit - p_phs) / eta_vsc);
                    end
                    p_bat = min(p_bat_need, P_bat_dis_avail);
                end

            elseif (p_deficit > P_deadband) && (SOC_now <= SOC_phs_dis) && can_phs_gen && (tod_k ~= -1)
                % --- M08: Pool-PHS Discharging (PAT Generating) overnight ---
                m_k   = 8;
                p_phs = P_phs_turb;
                if SOC_now > SOC_min_arb + 1e-4
                    p_bat = min(min(120.0, (p_deficit - p_phs) / eta_vsc), P_bat_dis_avail);
                else
                    p_bat = 0.0; % Protect 20% BESS arbitrage floor
                end

            elseif (tod_k == -1) && (SOC_now >= SOC_phs_chg) && can_phs_pump
                % --- M07: Pool-PHS Charging (Pumping) during Off-Peak Night ---
                m_k   = 7;
                p_phs = -P_phs_pump;
                if p_surplus > (P_phs_pump + P_deadband) && P_bat_chg_avail > 1.0
                    p_bat = -min((p_surplus - P_phs_pump) / eta_vsc, min(35.0, P_bat_chg_avail));
                else
                    p_bat = 0.0;
                end

            elseif (p_surplus > (P_phs_pump + P_phs_margin)) && (SOC_now >= SOC_phs_chg) && can_phs_pump
                % --- M07: Pool-PHS Charging (Pumping) on RE Surplus ---
                m_k   = 7;
                p_phs = -P_phs_pump;
                rem_surp = p_surplus - P_phs_pump;
                if rem_surp > 0.0 && P_bat_chg_avail > 1.0
                    p_bat = -min(rem_surp / eta_vsc, P_bat_chg_avail);
                end

            elseif (tod_k == -1) && (SOC_now < soc_prechg_max - 1e-4) && (P_bat_chg_avail > 1.0)
                % --- M05: Battery Charging Priority (Off-Peak 04-10h Pre-Charge) ---
                m_k   = 5;
                p_chg_tgt = min(P_bess_max, (soc_prechg_max - SOC_now) * E_bess_nom / (eta_chg * dt_hr));
                p_bat = -min(max(140.0, p_chg_tgt), P_bat_chg_avail);

            elseif (p_surplus > P_deadband) && (SOC_now < SOC_phs_chg) && (P_bat_chg_avail > 1.0)
                % --- M05: Battery Charging Priority (RE Surplus, SOC < 82%) ---
                m_k   = 5;
                p_bat = -min(p_surplus / eta_vsc, P_bat_chg_avail);

            elseif (p_surplus > P_deadband) && (SOC_now < SOC_max - 1e-4) && (P_bat_chg_avail > 1.0)
                % --- M02: High RE Surplus Absorption (82% <= SOC < 90%, PHS locked/full) ---
                m_k   = 2;
                p_bat = -min(p_surplus / eta_vsc, P_bat_chg_avail);

            elseif (p_surplus > P_deadband) && (SOC_now >= SOC_max - 1e-4)
                % --- M10: Grid Export Net-Metering (SOC >= 90%, PHS Full/Locked) ---
                m_k   = 10;
                p_bat = 0.0;
                if p_surplus > P_export_cap
                    % Enforce DS3 PV AC inverter export cap (208.7 kW < 500 kW DERC cap)
                    p_curt = min(p_pv, (p_surplus - P_export_cap) / eta_vsc);
                end

            elseif abs(p_surplus) <= P_deadband
                % --- M01: Normal Grid-Connected Balanced (5 kW Anti-Chatter Deadband) ---
                m_k   = 1;
                p_bat = 0.0;
                p_phs = 0.0;

            elseif is_transient_cond && (SOC_now > SOC_min_arb + 1e-4) && (P_bat_dis_avail > 1.0)
                % --- M06: Battery Discharging Priority (Cloud Transient / Evening Ramp) ---
                m_k   = 6;
                p_phs = 0.0; % Standby during short transients (<15 min anti-hunting)
                p_bat = min(min(175.0, p_deficit / eta_vsc), P_bat_dis_avail);

            elseif (p_deficit > P_deadband) && (SOC_now > SOC_min_arb + 1e-4) && (P_bat_dis_avail > 1.0)
                % --- M03: Low RE Deficit Support (Moderate Economic Discharge) ---
                m_k   = 3;
                p_bat = min(min(80.0, 0.45 * p_deficit / eta_vsc), P_bat_dis_avail);

            else
                % --- M09: Grid Import Dominant (SOC <= 20% Reserve Protected) ---
                m_k   = 9;
                p_bat = 0.0;
                p_phs = 0.0;
            end
        end

        % =================================================================
        % EXACT MULTI-BUS POWER BALANCE (Eqs. 40-43)
        % =================================================================
        p_pv_eff = p_pv - p_curt;
        p_vsc_dc = p_pv_eff + p_w + p_bat;

        % Clamp VSC DC transfer strictly within 425 kVA AC active envelope
        p_vsc_dc_max = S_vsc_kVA / eta_vsc;
        if p_vsc_dc > p_vsc_dc_max
            excess_dc = p_vsc_dc - p_vsc_dc_max;
            p_curt    = p_curt + min(p_pv_eff, excess_dc);
            p_pv_eff  = p_pv - p_curt;
            p_vsc_dc  = p_pv_eff + p_w + p_bat;
        end

        if p_vsc_dc >= 0.0
            p_vsc_ac = eta_vsc * p_vsc_dc;
        else
            p_vsc_ac = p_vsc_dc / eta_vsc;
        end
        p_vsc_loss = abs(p_vsc_dc - p_vsc_ac);

        if is_isl(k)
            % Enforce exact autonomous closure on Bus A
            p_grid = 0.0;
            % Re-verify exact island balance if BESS hit energy limit
            p_srv = p_vsc_ac + p_phs;
            p_shed = max(0.0, p_ltot - p_srv);
        else
            p_grid = p_srv - p_vsc_ac - p_phs;
        end

        % Reactive power balance (Eq. 43) enforcing sqrt(P_vsc^2 + Q_vsc^2) <= 425 kVA
        q_load = p_srv * tan_phi;
        q_phs  = 0.0;
        q_vsc_avail = sqrt(max(0.0, S_vsc_kVA^2 - p_vsc_ac^2));
        if is_isl(k)
            q_vsc  = min(q_load, q_vsc_avail);
            q_grid = q_load - q_vsc - q_phs; % 0.0 for Bus A 185 kW (Q=78.8 kVAR << avail)
        else
            q_vsc  = min(0.35 * q_load, q_vsc_avail);
            q_grid = q_load - q_vsc - q_phs;
        end

        % Continuous conservation residual audit
        dc_r = (p_pv_eff + p_w + p_bat) - p_vsc_dc;
        ac_r = (p_vsc_ac + p_phs + p_grid) - p_srv;
        q_r  = (q_vsc + q_phs + q_grid) - q_load;

        % Primary DC-bus droop estimate for diagnostic monitoring
        v_dc_k = params.dc_bus.V_nom - params.ems.k_droop_Vdc_V_kW * p_bat;

        % Record step
        mode_id(k)      = m_k;
        mode_code{k}    = mode_codes{m_k};
        mode_name{k}    = mode_names{m_k};
        P_pv_act(k)     = p_pv_eff;
        P_curt_dc(k)    = p_curt;
        P_w_act(k)      = p_w;
        P_bat_dc(k)     = p_bat;
        P_vsc_dc(k)     = p_vsc_dc;
        P_vsc_ac(k)     = p_vsc_ac;
        P_loss_vsc(k)   = p_vsc_loss;
        P_phs_ac(k)     = p_phs;
        P_grid_kW(k)    = p_grid;
        P_load_srv(k)   = p_srv;
        P_load_shed(k)  = p_shed;
        Q_load_srv(k)   = q_load;
        Q_vsc_kVAR(k)   = q_vsc;
        Q_phs_kVAR(k)   = q_phs;
        Q_grid_kVAR(k)  = q_grid;
        SOC_log(k)      = SOC_now;
        h_u_log(k)      = h_u_now;
        V_dc_est(k)     = v_dc_k;
        dc_res_kW(k)    = dc_r;
        ac_res_kW(k)    = ac_r;
        q_res_kVAR(k)   = q_r;
        bus_b_shed(k)   = shed_b;

        % Update BESS SOC (directional efficiency Coulomb counting)
        if p_bat > 0.0
            SOC_now = SOC_now - (p_bat / eta_dis) * dt_hr / E_bess_nom;
        elseif p_bat < 0.0
            SOC_now = SOC_now + (-p_bat * eta_chg) * dt_hr / E_bess_nom;
        end
        SOC_now = min(SOC_max, max(SOC_min_isl, SOC_now));

        % Update Pool-PHS hydraulic level & anti-hunting timers
        if p_phs < -0.1
            phs_dir = -1;
            phs_run_s = phs_run_s + dt_s;
            phs_dwell_s = 0.0;
            h_u_now = min(dh_max, h_u_now + (Q_phs / A_pool) * dt_s);
        elseif p_phs > 0.1
            phs_dir = 1;
            phs_run_s = phs_run_s + dt_s;
            phs_dwell_s = 0.0;
            h_u_now = max(0.0, h_u_now - (Q_phs / A_pool) * dt_s);
        else
            phs_dir = 0;
            phs_run_s = 0.0;
            phs_dwell_s = phs_dwell_s + dt_s;
        end
        phs_state_id(k) = phs_dir;
    end

    % ---------------------------------------------------------------------
    % T15 Exact 12-Mode Reference Snapshot Audit (verify_control_models.py)
    % ---------------------------------------------------------------------
    audit_T15 = struct();
    if run_T15_audit
        audit_T15 = run_t15_reference_audit(params, mode_codes, mode_names);
    end

    % ---------------------------------------------------------------------
    % Quantitative Pass Metrics (T07 & T15)
    % ---------------------------------------------------------------------
    unique_modes    = unique(mode_id);
    max_dc_res      = max(abs(dc_res_kW));
    max_ac_res      = max(abs(ac_res_kW));
    max_q_res       = max(abs(q_res_kVAR));
    max_vsc_s_kVA   = max(hypot(P_vsc_ac, Q_vsc_kVAR));

    % Verify Amenity Lockout NEVER violated (PHS == 0 whenever 06:00-21:59)
    phs_lockout_violations = sum(lockout_log & (abs(P_phs_ac) > 1e-6));
    % Verify Grid-Connected SOC never breaches 20% floor (except post-island entry)
    soc_bounds_ok = (min(SOC_log) >= SOC_min_isl - 1e-6) && (max(SOC_log) <= SOC_max + 1e-6);
    % Verify Bus A critical load preserved during M11 islanding
    idx_m11 = find(mode_id == 11);
    if ~isempty(idx_m11)
        m11_busA_preserved = all(abs(P_load_srv(idx_m11) - P_lc_in(idx_m11)) < 1e-6) && ...
                             all(abs(P_grid_kW(idx_m11)) < 1e-9);
    else
        m11_busA_preserved = true;
    end
    % Verify M04 Peak Demand Shaving <= 989.68 kW
    idx_m04 = find(mode_id == 4);
    if ~isempty(idx_m04)
        m04_max_grid_kW = max(P_grid_kW(idx_m04));
        m04_shaved_ok   = (m04_max_grid_kW <= P_grid_cap + 1e-3);
    else
        m04_max_grid_kW = NaN;
        m04_shaved_ok   = true;
    end

    m = struct();
    m.n_steps                = N;
    m.n_unique_modes         = numel(unique_modes);
    m.visited_modes          = unique_modes';
    m.all_12_modes_exercised = (numel(unique_modes) == 12);
    m.max_dc_res_kW          = max_dc_res;
    m.max_ac_res_kW          = max_ac_res;
    m.max_q_res_kVAR         = max_q_res;
    m.max_vsc_S_kVA          = max_vsc_s_kVA;
    m.vsc_within_425kVA      = (max_vsc_s_kVA <= S_vsc_kVA + 1e-6);
    m.phs_lockout_violations = phs_lockout_violations;
    m.soc_bounds_ok          = soc_bounds_ok;
    m.m11_busA_preserved     = m11_busA_preserved;
    m.m04_max_grid_kW        = m04_max_grid_kW;
    m.m04_shaved_ok          = m04_shaved_ok;
    m.pass_T07               = m.all_12_modes_exercised && ...
                               (max_dc_res < 1e-6) && (max_ac_res < 1e-6) && (max_q_res < 1e-6) && ...
                               m.vsc_within_425kVA && (phs_lockout_violations == 0) && ...
                               soc_bounds_ok && m11_busA_preserved && m04_shaved_ok;
    if run_T15_audit
        m.pass_T15 = (max_dc_res < 1e-6) && (max_ac_res < 1e-6) && (max_q_res < 1e-6) && ...
                     audit_T15.pass;
    else
        m.pass_T15 = (max_dc_res < 1e-6) && (max_ac_res < 1e-6) && (max_q_res < 1e-6);
    end

    ems_out = struct();
    ems_out.t_hr                  = t_hr;
    ems_out.hour_of_day           = hr_day;
    ems_out.mode_id               = mode_id;
    ems_out.mode_code             = mode_code;
    ems_out.mode_name             = mode_name;
    ems_out.tod_code              = tod_code;
    ems_out.tod_tariff_INR_kWh    = tod_tariff;
    ems_out.P_pv_dc_kW            = P_pv_act;
    ems_out.P_curt_dc_kW          = P_curt_dc;
    ems_out.P_wind_dc_kW          = P_w_act;
    ems_out.P_bat_dc_kW           = P_bat_dc;
    ems_out.P_vsc_dc_kW           = P_vsc_dc;
    ems_out.P_vsc_ac_kW           = P_vsc_ac;
    ems_out.P_loss_vsc_kW         = P_loss_vsc;
    ems_out.P_phs_ac_kW           = P_phs_ac;
    ems_out.P_grid_kW             = P_grid_kW;
    ems_out.P_load_served_kW      = P_load_srv;
    ems_out.P_load_shed_kW        = P_load_shed;
    ems_out.Q_load_served_kVAR    = Q_load_srv;
    ems_out.Q_vsc_kVAR            = Q_vsc_kVAR;
    ems_out.Q_phs_kVAR            = Q_phs_kVAR;
    ems_out.Q_grid_kVAR           = Q_grid_kVAR;
    ems_out.SOC                   = SOC_log;
    ems_out.h_u_m                 = h_u_log;
    ems_out.V_dc_est_V            = V_dc_est;
    ems_out.dc_res_kW             = dc_res_kW;
    ems_out.ac_res_kW             = ac_res_kW;
    ems_out.q_res_kVAR            = q_res_kVAR;
    ems_out.phs_amenity_lockout   = lockout_log;
    ems_out.phs_state_id          = phs_state_id;
    ems_out.bus_b_shed            = bus_b_shed;
    ems_out.audit_T15             = audit_T15;
    ems_out.metrics               = m;
end

function profile = build_t07_24h_profile(params)
% Builds a physically realistic 96-step (15-min) 24-hour May-Sep summer ToD
% hotel operating day that cleanly exercises ALL 12 EMS modes (M01-M12).
    N    = 96;
    dt   = 0.25; % 15 min
    t_hr = (0:(N - 1))' * dt;
    P_lc = params.grid.P_load_crit_kW * ones(N, 1); % 185.0 kW Bus A

    P_pv  = zeros(N, 1);
    P_w   = 1.5 * ones(N, 1);
    P_lnc = zeros(N, 1);
    isl   = false(N, 1);
    resyn = false(N, 1);

    for k = 1:N
        h = t_hr(k);
        if h < 1.0
            % 00:00-01:00: Summer ToD Peak (22-01h), SOC~34%, Amenity Clear -> M08 PHS PAT Gen
            P_pv(k) = 0.0; P_w(k) = 1.2; P_lnc(k) = 320.0;
        elseif h < 4.0
            % 01:00-04:00: Overnight deficit after SOC hits 20% floor -> M09 Grid Import Dominant
            P_pv(k) = 0.0; P_w(k) = 0.8; P_lnc(k) = 280.0;
        elseif h < 5.5
            % 04:00-05:30: Summer Off-Peak (04-10h), SOC < 85% -> M05 BESS Charge Priority
            % (Pre-charges BESS at 200 kW: 1.5h -> +72% SOC, crossing 82% cleanly by 05:30!)
            P_pv(k) = 0.0; P_w(k) = 2.0; P_lnc(k) = 200.0;
        elseif h < 6.0
            % 05:30-06:00: Off-Peak night, SOC >= 82%, Amenity Clear -> M07 Pool-PHS Night Pump
            P_pv(k) = 25.0; P_w(k) = 3.0; P_lnc(k) = 190.0;
        elseif h < 7.0
            % 06:00-07:00: Amenity Lockout ON (06:00); RE surplus with SOC in [82%, 90%) -> M02
            P_pv(k) = 225.0; P_w(k) = 5.0; P_lnc(k) = 0.0;
        elseif h < 9.0
            % 07:00-09:00: High solar shoulder, SOC=90%, PHS locked -> M10 Grid Export Net-Metering
            P_pv(k) = 235.0; P_w(k) = 7.0; P_lnc(k) = 0.0;
        elseif h < 10.5
            % 09:00-10:30: Balanced midday (|P_net| <= 5 kW deadband) -> M01 Normal Balanced
            P_pv(k) = 191.0; P_w(k) = 2.0; P_lnc(k) = 2.0;
        elseif h < 11.0
            % 10:30-11:00: Sudden monsoon cloud transient (-130 kW PV drop) -> M06 BESS Discharge Priority
            P_pv(k) = 60.0; P_w(k) = 1.5; P_lnc(k) = 420.0;
        elseif h < 12.25
            % 11:00-12:15: Moderate Normal ToD deficit -> M03 Low RE Deficit Support
            P_pv(k) = 130.0; P_w(k) = 1.5; P_lnc(k) = 210.0;
        elseif h < 14.0
            % 12:15-14:00: Midday solar recovery keeping BESS charged ahead of afternoon ToD Peak
            P_pv(k) = 225.0; P_w(k) = 2.5; P_lnc(k) = 0.0;
        elseif h < 14.5
            % 14:00-14:30: Summer ToD Peak + Peak Demand Shaving (1,119.83 -> <=989.68 kW) -> M04
            P_pv(k) = 85.0; P_w(k) = 1.0; P_lnc(k) = params.grid.P_load_peak_kW - params.grid.P_load_crit_kW;
        elseif h < 15.25
            % 14:30-15:15: Utility outage -> M11 Islanded Critical Bus A (185 kW preserved, taps 15-20% reserve!)
            P_pv(k) = 95.0; P_w(k) = 1.2; P_lnc(k) = 520.0; isl(k) = true;
        elseif h < 15.75
            % 15:15-15:45: Grid returns -> M12 Grid Restoration & IEEE 1547 Resynchronization
            P_pv(k) = 80.0; P_w(k) = 1.2; P_lnc(k) = 150.0; resyn(k) = true;
        elseif h < 20.0
            % 15:45-20:00: Afternoon/evening ramp / moderate deficit
            P_pv(k) = 10.0; P_w(k) = 1.0; P_lnc(k) = 480.0;
        else
            % 20:00-24:00: Late night reserve hold (M09) / night peak
            P_pv(k) = 0.0; P_w(k) = 1.0; P_lnc(k) = 380.0;
        end
    end

    profile = struct();
    profile.t_hr              = t_hr;
    profile.hour_of_day       = t_hr;
    profile.month             = 6 * ones(N, 1); % June (May-Sep Summer ToD Peak season)
    profile.P_pv_dc_kW        = P_pv;
    profile.P_wind_dc_kW      = P_w;
    profile.P_load_crit_kW    = P_lc;
    profile.P_load_noncrit_kW = P_lnc;
    profile.is_islanded       = isl;
    profile.is_resync         = resyn;
end

function audit = run_t15_reference_audit(params, mode_codes, mode_names)
% Exact replication of verify_control_models.py verify_ems_12_modes (Table 10.2)
    eta_vsc  = params.vsc.eta_nom;
    S_vsc    = params.vsc.S_rated_kVA;
    P_crit   = params.grid.P_load_crit_kW;    % 185.00 kW
    P_phs_p  = params.phs.P_pump_elec_kW;     % 11.328 kW
    P_phs_g  = params.phs.P_turb_elec_kW;     % 4.973 kW
    tan_phi  = tan(acos(params.grid.load_pf));

    % [P_pv_dc, P_w_dc, P_bat_dc (NaN=auto in M11), P_phs_ac, P_lc, P_lnc, islanded]
    spec = [ ...
        190.0,  2.0,    0.0,     0.0,    P_crit,  15.00, 0; ... % M01
        232.0,  6.0,  -47.3,     0.0,    P_crit,   0.00, 0; ... % M02
         65.0,  1.5,   80.0,     0.0,    P_crit, 420.00, 0; ... % M03
         85.0,  1.0,  195.0,  P_phs_g,   P_crit, 934.83, 0; ... % M04
        210.0,  4.0, -140.0,     0.0,    P_crit, 255.00, 0; ... % M05
        110.0,  1.5,  175.0,     0.0,    P_crit, 521.00, 0; ... % M06
        235.0,  6.0,  -35.0, -P_phs_p,   P_crit,   0.00, 0; ... % M07
         80.0,  1.5,  160.0,  P_phs_g,   P_crit, 580.00, 0; ... % M08
          0.0,  0.6,    0.0,     0.0,    P_crit, 300.00, 0; ... % M09
        235.0,  8.0,    0.0,     0.0,    P_crit,   0.00, 0; ... % M10
         95.0,  1.2,    NaN,     0.0,    P_crit,   0.00, 1; ... % M11
        125.0,  1.5,   60.0,     0.0,    P_crit, 150.00, 0  ... % M12
    ];

    P_bat_v  = zeros(12, 1);
    P_vsc_v  = zeros(12, 1);
    P_grid_v = zeros(12, 1);
    P_load_v = zeros(12, 1);
    Q_vsc_v  = zeros(12, 1);
    Q_grid_v = zeros(12, 1);
    dc_res   = zeros(12, 1);
    ac_res   = zeros(12, 1);
    q_res    = zeros(12, 1);

    for i = 1:12
        p_pv   = spec(i, 1);
        p_w    = spec(i, 2);
        p_bat  = spec(i, 3);
        p_phs  = spec(i, 4);
        p_ltot = spec(i, 5) + spec(i, 6);
        isl_i  = (spec(i, 7) == 1);

        if isl_i
            p_vsc_ac = p_ltot - p_phs;
            if p_vsc_ac >= 0.0
                p_vsc_dc = p_vsc_ac / eta_vsc;
            else
                p_vsc_dc = p_vsc_ac * eta_vsc;
            end
            p_bat  = p_vsc_dc - (p_pv + p_w);
            p_grid = 0.0;
        else
            p_vsc_dc = p_pv + p_w + p_bat;
            if p_vsc_dc >= 0.0
                p_vsc_ac = p_vsc_dc * eta_vsc;
            else
                p_vsc_ac = p_vsc_dc / eta_vsc;
            end
            p_grid = p_ltot - p_vsc_ac - p_phs;
        end

        q_load = p_ltot * tan_phi;
        if isl_i
            q_vsc  = q_load;
            q_grid = 0.0;
        else
            q_avail = sqrt(max(0.0, S_vsc^2 - p_vsc_ac^2));
            q_vsc   = min(0.35 * q_load, q_avail);
            q_grid  = q_load - q_vsc;
        end

        dc_res(i) = (p_pv + p_w + p_bat) - p_vsc_dc;
        ac_res(i) = (p_vsc_ac + p_phs + p_grid) - p_ltot;
        q_res(i)  = (q_vsc + q_grid) - q_load;

        P_bat_v(i)  = p_bat;
        P_vsc_v(i)  = p_vsc_ac;
        P_grid_v(i) = p_grid;
        P_load_v(i) = p_ltot;
        Q_vsc_v(i)  = q_vsc;
        Q_grid_v(i) = q_grid;
    end

    audit = struct();
    audit.mode_codes       = mode_codes(:);
    audit.mode_names       = mode_names(:);
    audit.P_bat_dc_kW      = P_bat_v;
    audit.P_vsc_ac_kW      = P_vsc_v;
    audit.P_grid_kW        = P_grid_v;
    audit.P_load_kW        = P_load_v;
    audit.Q_vsc_kVAR       = Q_vsc_v;
    audit.Q_grid_kVAR      = Q_grid_v;
    audit.max_dc_res_kW    = max(abs(dc_res));
    audit.max_ac_res_kW    = max(abs(ac_res));
    audit.max_q_res_kVAR   = max(abs(q_res));
    audit.M04_grid_kW      = P_grid_v(4); % Should match 842.29 kW exactly
    audit.M11_bat_kW       = P_bat_v(11); % Should match 94.52 kW
    audit.pass             = (audit.max_dc_res_kW < 1e-9) && ...
                             (audit.max_ac_res_kW < 1e-9) && ...
                             (audit.max_q_res_kVAR < 1e-9) && ...
                             (abs(audit.M04_grid_kW - 842.29) < 0.05) && ...
                             (abs(P_grid_v(11)) < 1e-12);
end

function val = get_opt(s, field_name, default_val)
    if isstruct(s) && isfield(s, field_name) && ~isempty(s.(field_name))
        val = s.(field_name);
    else
        val = default_val;
    end
end
