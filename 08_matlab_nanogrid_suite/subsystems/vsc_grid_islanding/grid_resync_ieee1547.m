function [sim] = grid_resync_ieee1547(params, opts)
% GRID_RESYNC_IEEE1547 IEEE Std 1547-2018 Table 5 & CEA India Active
% Synchronizer, Enter-Service Timer, Breaker Closure & Soft Power Ramp.
%
% Implements Phase 3 Report Section 8.3 & Test T13 (Report T11):
%   - Enter-service grid-healthy observation timer:
%       IEEE 1547-2018 Cl. 4.10.3 default = 300 s (CEA India min = 60 s),
%       continuously verifying Table 4 enter-service limits (0.88-1.10 pu,
%       49.5-50.5 Hz); resets automatically if utility glitches.
%   - Active pre-synchronization PI loop driving GFM VSC bias (df_sync, dV_sync)
%     until ALL THREE tight internal targets hold simultaneously:
%       |df|     <= 0.05 Hz   (<< 0.30 Hz IEEE 1547 Table 5 [0-500 kVA] ceiling)
%       |dV|     <= 2.0%      (<< 10.0% Table 5 ceiling)
%       |dtheta| <= 5.0 deg   (<< 20.0 deg Table 5 ceiling)
%     continuously for T_sync_hold_s = 0.50 s!
%   - Physical CB-PCC closure check verifying PCC voltage step dV_step < 5.0%
%     (IEEE 1547 Cl. 4.10.4) and circulating inrush current < 1.2 * I_rated.
%   - Linear soft active-power ramp over T_ramp_IEEE_s = 300 s (Cl. 4.10.3)
%     with 3-stage sequential Bus B non-critical hotel chiller reconnection.
%
% Usage:
%   sim = grid_resync_ieee1547();                              % Full IEEE 300s + Sync + 300s ramp
%   sim = grid_resync_ieee1547(params, struct('standard','CEA')); % CEA 60s wait + Sync + 300s ramp
%
% Inputs:
%   params : Struct from extend_nanogrid_params() (auto-loaded if empty).
%   opts   : Optional struct:
%              .standard           ('IEEE' | 'CEA', default 'IEEE')
%              .df_init_Hz         (double, default -0.18 Hz)
%              .dV_init_pct        (double, default -3.80 %)
%              .dtheta_init_deg    (double, default +42.0 deg)
%              .P_island_kW        (double, default 185.0 kW)
%              .P_target_grid_kW   (double, default 275.0 kW)
%              .inject_grid_glitch (logical, default false) Optional Table 4 reset test
%              .dt_slow_s          (double, default 0.25 s) Step during wait & soft ramp
%              .dt_fast_s          (double, default 0.002 s) Step during active pre-sync
%
% Outputs:
%   sim : Struct with full timeline arrays (t, state_id, state_name, f_grid_Hz,
%         f_isl_Hz, df_Hz, dV_pct, dtheta_deg, sync_in_window, sync_hold_s,
%         cb_pcc_closed, P_vsc_kW, P_bus_a_kW, P_bus_b_kW, V_pcc_step_pct)
%         and quantitative compliance summary (sim.metrics).
%
% Compatible with MATLAB R2022b+ and GNU Octave 10.3.0 (pure .m code).

    if nargin < 1 || isempty(params)
        params = extend_nanogrid_params([], true);
    end
    if nargin < 2 || isempty(opts)
        opts = struct();
    end

    standard        = get_opt(opts, 'standard', 'IEEE');
    df_init_Hz      = get_opt(opts, 'df_init_Hz', -0.18);
    dV_init_pct     = get_opt(opts, 'dV_init_pct', -3.80);
    dtheta_init_deg = get_opt(opts, 'dtheta_init_deg', 42.0);
    P_island_kW     = get_opt(opts, 'P_island_kW', params.grid.P_load_crit_kW);
    P_target_kW     = get_opt(opts, 'P_target_grid_kW', 275.0);
    inject_glitch   = get_opt(opts, 'inject_grid_glitch', false);
    dt_slow         = get_opt(opts, 'dt_slow_s', 0.25);
    dt_fast         = get_opt(opts, 'dt_fast_s', 0.002);

    % Locked IEEE 1547-2018 & CEA parameters
    f_nom           = params.grid.f_nom;              % 50.0 Hz
    V_ll_nom        = params.grid.V_ll_rms;           % 415.0 V
    V_ph_pk         = params.grid.V_ph_peak;          % 338.85 V
    I_rated_pk      = params.vsc.I_rated_peak_A;      % 836.18 A
    w_nom           = params.grid.omega_nom;

    df_tgt          = params.sync.df_target_Hz;       % 0.05 Hz
    dV_tgt          = params.sync.dV_target_pct;      % 2.0%
    dth_tgt         = params.sync.dtheta_target_deg;  % 5.0 deg
    df_ieee         = params.sync.df_max_IEEE_Hz;     % 0.30 Hz (0-500 kVA)
    dV_ieee         = params.sync.dV_max_IEEE_pct;    % 10.0%
    dth_ieee        = params.sync.dtheta_max_IEEE_deg;% 20.0 deg
    T_sync_hold     = params.sync.T_sync_hold_s;      % 0.50 s
    dV_step_max     = params.sync.dV_step_max_pct;    % 5.0%
    T_ramp          = params.sync.T_ramp_IEEE_s;      % 300.0 s

    if strcmpi(standard, 'CEA')
        T_enter_req = params.sync.T_enter_CEA_s;      % 60.0 s
    else
        T_enter_req = params.sync.T_enter_IEEE_s;     % 300.0 s
    end

    % Equivalent LCL + Grid impedances at 50 Hz for physical closure transient check
    Z_lcl  = params.vsc.R_tot_ohm + 1i * w_nom * params.vsc.L_tot_H;
    Z_grid = params.grid.R_grid_ohm + 1i * w_nom * params.grid.L_grid_H;
    Z_tot  = Z_lcl + Z_grid;

    % State encoding:
    %   1 = ENTER_SERVICE_WAIT
    %   2 = ACTIVE_PRESYNC
    %   3 = SYNC_HOLD
    %   4 = BREAKER_CLOSE_AND_SOFT_RAMP
    %   5 = GRID_CONNECTED_NORMAL

    % ---------------------------------------------------------------------
    % Phase 1: Enter-Service Grid-Healthy Observation Wait (T_enter_req)
    % ---------------------------------------------------------------------
    t_glitch_extra = 0.0;
    if inject_glitch
        t_glitch_extra = 15.0; % Brief voltage sag at t = 10..12 s resets timer
    end
    t_wait_tot = T_enter_req + t_glitch_extra;
    n_p1       = ceil(t_wait_tot / dt_slow) + 1;

    t1 = zeros(n_p1, 1);
    st1 = ones(n_p1, 1);
    fg1 = f_nom * ones(n_p1, 1);
    fi1 = (f_nom + df_init_Hz) * ones(n_p1, 1);
    df1 = df_init_Hz * ones(n_p1, 1);
    dV1 = dV_init_pct * ones(n_p1, 1);
    dth1 = zeros(n_p1, 1);
    inw1 = false(n_p1, 1);
    hld1 = zeros(n_p1, 1);
    cb1  = false(n_p1, 1);
    Pv1  = P_island_kW * ones(n_p1, 1);
    Pa1  = P_island_kW * ones(n_p1, 1);
    Pb1  = zeros(n_p1, 1);

    healthy_timer = 0.0;
    dth_rad = dtheta_init_deg * (pi / 180.0);
    k1_end = 0;
    glitch_reset_count = 0;

    for k = 1:n_p1
        tk = (k - 1) * dt_slow;
        t1(k) = tk;
        V_g_pu = 1.0;
        f_g_now = f_nom;
        if inject_glitch && tk >= 10.0 && tk < 12.0
            V_g_pu = 0.82; % Outside Table 4 [0.88, 1.10] pu -> must reset timer
        end
        grid_ok = (V_g_pu >= 0.88 && V_g_pu <= 1.10) && (f_g_now >= 49.5 && f_g_now <= 50.5);
        if grid_ok
            if k > 1
                healthy_timer = healthy_timer + dt_slow;
            end
        else
            if healthy_timer > 0.0
                glitch_reset_count = glitch_reset_count + 1;
            end
            healthy_timer = 0.0;
        end

        dth1(k) = wrap_deg(dth_rad * (180.0 / pi));
        k1_end  = k;
        if healthy_timer >= T_enter_req - 1e-9
            break;
        end
        dth_rad = wrap_rad(dth_rad + 2.0 * pi * df_init_Hz * dt_slow);
    end

    t1   = t1(1:k1_end);   st1  = st1(1:k1_end);
    fg1  = fg1(1:k1_end);  fi1  = fi1(1:k1_end);
    df1  = df1(1:k1_end);  dV1  = dV1(1:k1_end);
    dth1 = dth1(1:k1_end); inw1 = inw1(1:k1_end);
    hld1 = hld1(1:k1_end); cb1  = cb1(1:k1_end);
    Pv1  = Pv1(1:k1_end);  Pa1  = Pa1(1:k1_end);  Pb1 = Pb1(1:k1_end);

    t_presync_start = t1(end);

    % ---------------------------------------------------------------------
    % Phase 2 & 3: Active Pre-Synchronization & Continuous 0.50 s Hold
    % ---------------------------------------------------------------------
    % Start active sync from specified initial mismatch (or current drifting angle)
    dth_rad  = wrap_rad(dtheta_init_deg * (pi / 180.0));
    df_now   = df_init_Hz;
    dV_now   = dV_init_pct;
    tau_f    = 0.08;   % 80 ms GFM frequency bias actuator lag
    tau_v    = 0.12;   % 120 ms GFM voltage bias actuator lag
    Kp_th    = 2.6;    % Phase-alignment proportional gain [rad/s per rad]
    Ki_th    = 2.2;    % Phase-alignment integral gain [rad/s^2 per rad]
    Kd_f     = 0.85;   % Frequency slip damping
    xI_th    = 0.0;
    df_cmd_lim = 0.28; % Bounded frequency slewing (<= 0.28 Hz)

    max_presync_s = 12.0;
    n_p2 = ceil(max_presync_s / dt_fast);

    t2   = zeros(n_p2, 1); st2  = 2 * ones(n_p2, 1);
    fg2  = f_nom * ones(n_p2, 1);
    fi2  = zeros(n_p2, 1); df2  = zeros(n_p2, 1);
    dV2  = zeros(n_p2, 1); dth2 = zeros(n_p2, 1);
    inw2 = false(n_p2, 1); hld2 = zeros(n_p2, 1);
    cb2  = false(n_p2, 1);
    Pv2  = P_island_kW * ones(n_p2, 1);
    Pa2  = P_island_kW * ones(n_p2, 1);
    Pb2  = zeros(n_p2, 1);

    hold_timer = 0.0;
    k2_end = 0;
    sync_achieved = false;

    for k = 1:n_p2
        tk = t_presync_start + k * dt_fast;

        % Phase error e_th = theta_grid - theta_island = -dth_rad
        e_th = -dth_rad;
        w_bias_u = Kp_th * e_th + xI_th - Kd_f * (2.0 * pi * df_now);
        df_cmd   = min(df_cmd_lim, max(-df_cmd_lim, w_bias_u / (2.0 * pi)));
        if abs(df_cmd) < df_cmd_lim - 1e-9
            xI_th = xI_th + Ki_th * e_th * dt_fast;
        end

        % First-order GFM frequency & voltage bias tracking
        df_now  = df_now + ((df_cmd - df_now) / tau_f) * dt_fast;
        dV_now  = dV_now + ((0.0 - dV_now) / tau_v) * dt_fast;
        dth_rad = wrap_rad(dth_rad + 2.0 * pi * df_now * dt_fast);
        dth_deg = dth_rad * (180.0 / pi);

        in_win = (abs(df_now) <= df_tgt) && (abs(dV_now) <= dV_tgt) && (abs(dth_deg) <= dth_tgt);
        if in_win
            hold_timer = hold_timer + dt_fast;
            st_k = 3; % SYNC_HOLD
        else
            hold_timer = 0.0;
            st_k = 2; % ACTIVE_PRESYNC
        end

        t2(k)   = tk;
        st2(k)  = st_k;
        fi2(k)  = f_nom + df_now;
        df2(k)  = df_now;
        dV2(k)  = dV_now;
        dth2(k) = dth_deg;
        inw2(k) = in_win;
        hld2(k) = hold_timer;
        k2_end  = k;

        if hold_timer >= T_sync_hold - 1e-9
            sync_achieved = true;
            cb2(k) = true;
            break;
        end
    end

    t2   = t2(1:k2_end);   st2  = st2(1:k2_end);
    fg2  = fg2(1:k2_end);  fi2  = fi2(1:k2_end);
    df2  = df2(1:k2_end);  dV2  = dV2(1:k2_end);
    dth2 = dth2(1:k2_end); inw2 = inw2(1:k2_end);
    hld2 = hld2(1:k2_end); cb2  = cb2(1:k2_end);
    Pv2  = Pv2(1:k2_end);  Pa2  = Pa2(1:k2_end);  Pb2 = Pb2(1:k2_end);

    % Capture exact breaker-closure snapshot metrics
    t_close_s      = t2(end);
    df_at_close    = df2(end);
    dV_at_close    = dV2(end);
    dth_at_close   = dth2(end);

    % Physical voltage step & circulating current at CB-PCC closure
    V_grid_vec = V_ph_pk;
    V_isl_vec  = V_ph_pk * (1.0 + dV_at_close / 100.0) * exp(1i * dth_at_close * pi / 180.0);
    dV_phasor  = abs(V_isl_vec - V_grid_vec);
    I_inrush_pk     = dV_phasor / abs(Z_tot);
    I_inrush_pu     = I_inrush_pk / I_rated_pk;
    dV_pcc_step_pct = 100.0 * (abs(Z_grid) / abs(Z_tot)) * (dV_phasor / V_ph_pk);

    % ---------------------------------------------------------------------
    % Phase 4 & 5: Soft Linear Power Ramp (300 s) + Staged Bus B Reconnect
    % ---------------------------------------------------------------------
    t_post_settle = 20.0;
    n_p4 = ceil((T_ramp + t_post_settle) / dt_slow);
    t4   = t_close_s + (1:n_p4)' * dt_slow;
    st4  = 4 * ones(n_p4, 1);
    fg4  = f_nom * ones(n_p4, 1);
    fi4  = f_nom * ones(n_p4, 1);
    df4  = zeros(n_p4, 1);
    dV4  = zeros(n_p4, 1);
    dth4 = zeros(n_p4, 1);
    inw4 = true(n_p4, 1);
    hld4 = T_sync_hold * ones(n_p4, 1);
    cb4  = true(n_p4, 1);
    Pa4  = P_island_kW * ones(n_p4, 1);

    % Linear active power ramp over T_ramp_IEEE_s = 300 s (IEEE 1547 Cl. 4.10.3)
    dt_since_close = t4 - t_close_s;
    ramp_frac = min(1.0, max(0.0, dt_since_close / T_ramp));
    Pv4 = P_island_kW + (P_target_kW - P_island_kW) * ramp_frac;
    st4(dt_since_close >= T_ramp) = 5; % GRID_CONNECTED_NORMAL

    % Staged sequential Bus B non-critical hotel load reconnection (521 kW mean in 3 stages)
    P_busB_nom = params.grid.P_load_noncrit_avg_kW; % 521.0 kW
    Pb4 = zeros(n_p4, 1);
    Pb4(ramp_frac >= 0.25) = 0.30 * P_busB_nom; % Stage 1: AHUs & public-area lighting
    Pb4(ramp_frac >= 0.55) = 0.65 * P_busB_nom; % Stage 2: Chiller 1 soft-start + laundry
    Pb4(ramp_frac >= 0.85) = 1.00 * P_busB_nom; % Stage 3: Full Bus B normal operation

    % Concatenate all phases
    t_all   = [t1; t2; t4];
    st_all  = [st1; st2; st4];
    fg_all  = [fg1; fg2; fg4];
    fi_all  = [fi1; fi2; fi4];
    df_all  = [df1; df2; df4];
    dV_all  = [dV1; dV2; dV4];
    dth_all = [dth1; dth2; dth4];
    inw_all = [inw1; inw2; inw4];
    hld_all = [hld1; hld2; hld4];
    cb_all  = [cb1; cb2; cb4];
    Pv_all  = [Pv1; Pv2; Pv4];
    Pa_all  = [Pa1; Pa2; Pa4];
    Pb_all  = [Pb1; Pb2; Pb4];

    % Quantitative compliance summary
    m = struct();
    m.standard              = standard;
    m.sync_bracket          = params.sync.sync_bracket;
    m.S_DER_agg_kVA         = params.sync.S_DER_agg_kVA;
    m.T_enter_req_s         = T_enter_req;
    m.T_enter_actual_s      = t_presync_start;
    m.glitch_resets         = glitch_reset_count;
    m.presync_duration_s    = t_close_s - t_presync_start;
    m.t_breaker_close_s     = t_close_s;
    m.sync_achieved         = sync_achieved;
    m.df_at_close_Hz        = df_at_close;
    m.dV_at_close_pct       = dV_at_close;
    m.dtheta_at_close_deg   = dth_at_close;
    m.sync_hold_actual_s    = hld2(end);
    m.dV_pcc_step_pct       = dV_pcc_step_pct;
    m.I_inrush_pk_A         = I_inrush_pk;
    m.I_inrush_pu           = I_inrush_pu;
    m.T_ramp_s              = T_ramp;
    m.max_ramp_rate_kW_s    = abs(P_target_kW - P_island_kW) / T_ramp;
    m.pass_internal_targets = sync_achieved && ...
                              (abs(df_at_close) <= df_tgt) && ...
                              (abs(dV_at_close) <= dV_tgt) && ...
                              (abs(dth_at_close) <= dth_tgt) && ...
                              (hld2(end) >= T_sync_hold - 1e-6);
    m.pass_ieee1547_table5  = (abs(df_at_close) <= df_ieee) && ...
                              (abs(dV_at_close) <= dV_ieee) && ...
                              (abs(dth_at_close) <= dth_ieee) && ...
                              (dV_pcc_step_pct < dV_step_max) && ...
                              (I_inrush_pu < 1.2);
    m.pass_T13              = m.pass_internal_targets && m.pass_ieee1547_table5 && ...
                              (t_presync_start >= T_enter_req - 1e-6);

    sim = struct();
    sim.t              = t_all;
    sim.state_id       = st_all;
    sim.state_labels   = {'ENTER_SERVICE_WAIT', 'ACTIVE_PRESYNC', 'SYNC_HOLD', ...
                          'BREAKER_CLOSE_AND_SOFT_RAMP', 'GRID_CONNECTED_NORMAL'};
    sim.f_grid_Hz      = fg_all;
    sim.f_isl_Hz       = fi_all;
    sim.df_Hz          = df_all;
    sim.dV_pct         = dV_all;
    sim.dtheta_deg     = dth_all;
    sim.sync_in_window = inw_all;
    sim.sync_hold_s    = hld_all;
    sim.cb_pcc_closed  = cb_all;
    sim.P_vsc_kW       = Pv_all;
    sim.P_bus_a_kW     = Pa_all;
    sim.P_bus_b_kW     = Pb_all;
    sim.metrics        = m;
end

function r = wrap_rad(x)
    r = mod(x + pi, 2.0 * pi) - pi;
end

function d = wrap_deg(x)
    d = mod(x + 180.0, 360.0) - 180.0;
end

function val = get_opt(s, field_name, default_val)
    if isstruct(s) && isfield(s, field_name) && ~isempty(s.(field_name))
        val = s.(field_name);
    else
        val = default_val;
    end
end
