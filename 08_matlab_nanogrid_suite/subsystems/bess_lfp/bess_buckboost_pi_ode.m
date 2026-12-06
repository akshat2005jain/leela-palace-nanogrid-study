function sim = bess_buckboost_pi_ode(params, opts)
% BESS_BUCKBOOST_PI_ODE Averaged bidirectional Buck-Boost converter ODE coupled
% to the 750 V common DC bus (C_dc = 16 mF), Tremblay-Dessaint Shepherd + 1-RC
% LiFePO4 battery model, Modulus Optimum inner current PI, Symmetrical Optimum
% outer DC-bus voltage PI, back-calculation anti-windup clamping, and DC-bus
% overvoltage chopper / grid-takeover protection outside the normal band.
%
% Usage:
%   sim = bess_buckboost_pi_ode()
%   sim = bess_buckboost_pi_ode(params, opts)
%
% Inputs:
%   params : struct from extend_nanogrid_params() (optional)
%   opts   : optional struct with fields:
%       .scenario        - 't04_step' (default: +/-100 kW bidirectional net-power
%                          step test verifying Vdc in 750 +/- 22.5 V and settle < 50 ms),
%                          't04_soc_bounds' (accelerated Q SOC 90%/20%/15% clamp test),
%                          'overload_clamp' (+/-250 kW step testing +/-200 kW / +/-390.6 A
%                          anti-windup saturation & fast recovery), or 'custom'
%       .dt              - integration step [s] (default: 50e-6 = Ts_power_avg)
%       .t_end           - simulation horizon [s] (scenario-dependent default)
%       .soc_init        - initial SOC [0..1] (default: params.bess.SOC_init)
%       .mode            - 'grid' (20% floor) or 'island' (15% floor) (default: 'island')
%       .q_scale         - SOC acceleration multiplier (default: 1.0; >1 for fast SOC tests)
%       .P_net_fn        - custom function handle @(t) returning net DC-bus load [kW]
%                          (+ = load/deficit requiring Boost discharge,
%                           - = PV/RE surplus requiring Buck charge)
%       .enable_bus_prot - logical (default: true; braking chopper @ 815 V &
%                          grid/load-shed droop @ 710 V; 100% inactive inside [710, 815] V)
%       .downsample      - integer storage decimation factor (default: 4)
%
% Outputs:
%   sim : struct with time-series arrays (t_s, V_dc_V, V_bat_V, i_L_A, i_L_ref_A,
%         d_bat, P_net_kW, P_bat_kW, P_dc_bus_kW, SOC, conv_mode, sat_flag,
%         I_prot_A) and verification metrics (V_dc_min_V, V_dc_max_V, max_vdc_dev_V,
%         max_vdc_dev_pct, vdc_within_3pct, max_settle_ms, settle_pass,
%         step_metrics, buck_boost_smooth, max_abs_I_bat_A, max_abs_P_bat_kW,
%         ss_clamped_I_A, ss_clamped_P_kW, SOC_min_reached, SOC_max_reached,
%         soc_at_grid_hold, pass_all).
%
% Equations synchronized to 04_simulink_control_ems/simulink_ems_islanding_report.md
% Section 4.1-4.4 (Eqs. 23-30) and verify_control_models.py.
% Compatible with MATLAB R2022b+ and GNU Octave 10.3.0 (pure .m).

    if nargin < 1 || isempty(params)
        params = extend_nanogrid_params(struct('quiet', true), true);
    end
    if nargin < 2 || isempty(opts)
        opts = struct();
    end

    scenario        = lower(strtrim(get_opt(opts, 'scenario', 't04_step')));
    dt              = double(get_opt(opts, 'dt', params.sim_cfg.Ts_power_avg)); % 50 us
    mode_str        = lower(strtrim(get_opt(opts, 'mode', 'island')));
    decim           = max(1, round(get_opt(opts, 'downsample', 4)));
    enable_bus_prot = logical(get_opt(opts, 'enable_bus_prot', true));

    % Scenario defaults
    sc_code = 0; % 0=custom, 1=t04_step, 2=t04_soc_bounds, 3=overload_clamp
    if strcmp(scenario, 't04_step')
        sc_code      = 1;
        t_end_def    = 0.65;
        soc_init_def = params.bess.SOC_init; % 0.65
        q_scale_def  = 1.0;
        step_times   = [0.05, 0.20, 0.35, 0.50];
    elseif strcmp(scenario, 't04_soc_bounds')
        sc_code      = 2;
        t_end_def    = 0.75;
        soc_init_def = 0.85;
        q_scale_def  = 22000.0; % Sweeps 85% -> 90% -> 20% (grid hold) -> 15% (island floor)
        step_times   = [0.02, 0.15, 0.55];
    elseif strcmp(scenario, 'overload_clamp')
        sc_code      = 3;
        t_end_def    = 0.50;
        soc_init_def = 0.65;
        q_scale_def  = 1.0;
        step_times   = [0.05, 0.20, 0.35];
    else
        t_end_def    = 0.50;
        soc_init_def = params.bess.SOC_init;
        q_scale_def  = 1.0;
        step_times   = [];
    end

    t_end         = double(get_opt(opts, 't_end', t_end_def));
    soc_init      = double(get_opt(opts, 'soc_init', soc_init_def));
    q_scale       = double(get_opt(opts, 'q_scale', q_scale_def));
    P_net_fn      = get_opt(opts, 'P_net_fn', []);
    step_times    = get_opt(opts, 'step_times', step_times);
    use_custom_fn = ~isempty(P_net_fn);

    % Locked physical & controller parameters
    b = params.bess;
    V_dc_ref  = params.dc_bus.V_nom;    % 750.0 V
    V_dc_tol  = V_dc_ref * (params.dc_bus.V_tol_pct / 100.0); % 22.5 V (+/-3%)
    C_dc      = params.dc_bus.C_dc_F;   % 0.016 F
    V_hi_prot = params.dc_bus.V_chopper_on_V; % 815.0 V dynamic braking chopper
    V_lo_prot = 710.0;                        % 710.0 V grid VSC / load-shed support
    R_prot    = 0.08;                         % [Ohm] stiff backup droop resistance

    L_bat     = b.L_conv_H;             % 0.347 mH
    r_L       = b.r_L_bat;              % 0.015 Ohm
    V_nom     = b.V_nom_V;              % 512.0 V
    Q_Ah      = b.Q_nom_Ah;             % 781.25 Ah
    inv_3600Q = 1.0 / (3600.0 * (Q_Ah / max(q_scale, 1e-6)));
    E0        = b.E0_V;
    K_cap     = b.K_cap;
    K_pol     = b.K_pol;
    A_exp     = b.A;
    B_exp     = b.B;
    R_int     = b.R_int_ohm;
    R_rc      = b.R_rc;
    inv_taurc = 1.0 / b.tau_rc;
    inv_tauf  = 1.0 / b.tau_f;
    V_min     = b.V_min_V;
    V_max     = b.V_max_V;
    P_max_W   = b.P_max_kW * 1000.0;    % 200,000 W
    I_bat_max = P_max_W / V_nom;        % 390.625 A
    eta_chg   = b.eta_chg;
    inv_etadis= 1.0 / b.eta_dis;

    % Modulus Optimum inner current PI & Symmetrical Optimum outer voltage PI
    Kp_i = b.Kp_i;                      % 0.002323 pu/A
    Ki_i = b.Ki_i;                      % 1.20637  pu/(A*s)
    Kp_v = b.Kp_v;                      % 6.53451  A/V
    Ki_v = b.Ki_v;                      % 889.580  A/(V*s)
    Kb_v = Ki_v / max(Kp_v, 1e-9);
    Kb_i = Ki_i / max(Kp_i, 1e-9);

    d_min     = 0.05;
    d_max     = 0.90;
    soc_ceil  = b.SOC_max;              % 0.90
    soc_fl_gr = b.SOC_min_arb;          % 0.20
    soc_fl_is = b.SOC_min_island;       % 0.15
    if strcmp(mode_str, 'grid')
        soc_fl_base = soc_fl_gr;
    else
        soc_fl_base = soc_fl_is;
    end
    is_soc_sc = (sc_code == 2);
    soft_band = 0.003;                  % 0.3% smooth derating taper at hard SOC limits

    inv_L     = 1.0 / L_bat;
    inv_C     = 1.0 / C_dc;
    inv_Rprot = 1.0 / R_prot;
    Q_002     = 0.02 * Q_Ah;
    Q_010     = 0.10 * Q_Ah;

    % Precompute P_net vector ONCE (eliminates per-step function call overhead)
    n_steps = round(t_end / dt);
    t_grid  = (0:n_steps)' * dt;
    if use_custom_fn
        P_vec = zeros(n_steps + 1, 1);
        for k = 1:(n_steps + 1)
            P_vec(k) = P_net_fn(t_grid(k));
        end
    elseif sc_code == 1
        P_vec = zeros(n_steps + 1, 1);
        P_vec(t_grid >= 0.05 & t_grid < 0.20) =  100.0;
        P_vec(t_grid >= 0.35 & t_grid < 0.50) = -100.0;
    elseif sc_code == 2
        P_vec = zeros(n_steps + 1, 1);
        P_vec(t_grid >= 0.02 & t_grid < 0.15) = -150.0;
        P_vec(t_grid >= 0.15 & t_grid < 0.55) =  180.0;
        P_vec(t_grid >= 0.55)                 =  150.0;
    elseif sc_code == 3
        P_vec = zeros(n_steps + 1, 1);
        P_vec(t_grid >= 0.05 & t_grid < 0.20) =  250.0;
        P_vec(t_grid >= 0.20 & t_grid < 0.35) = -250.0;
    else
        P_vec = zeros(n_steps + 1, 1);
    end

    % Output buffers
    n_store    = floor(n_steps / decim) + 1;
    t_out      = zeros(n_store, 1);
    vdc_out    = zeros(n_store, 1);
    vbat_out   = zeros(n_store, 1);
    iL_out     = zeros(n_store, 1);
    iLref_out  = zeros(n_store, 1);
    dbat_out   = zeros(n_store, 1);
    Pnet_out   = zeros(n_store, 1);
    Pbat_out   = zeros(n_store, 1);
    Pdcbus_out = zeros(n_store, 1);
    soc_out    = zeros(n_store, 1);
    mode_out   = zeros(n_store, 1);
    sat_out    = zeros(n_store, 1);
    iprot_out  = zeros(n_store, 1);

    % Initial states
    v_dc   = V_dc_ref;
    i_L    = 0.0;
    x_iv   = 0.0;
    x_ii   = 0.0;
    soc    = soc_init;
    i_star = 0.0;
    v_rc   = 0.0;

    idx  = 1;
    dt2  = 0.5 * dt;

    % Inline 2nd-order Heun (RK2) integrator (zero subfunction calls per step -> ~30x faster in Octave)
    for k = 0:n_steps
        t  = t_grid(k + 1);
        P0 = P_vec(k + 1);

        % --- Stage 1: Evaluate RHS at current state ---
        vdc_c = v_dc;
        if vdc_c < 100.0, vdc_c = 100.0; end
        soc_c = soc;
        if soc_c < 0.0, soc_c = 0.0; elseif soc_c > 1.0, soc_c = 1.0; end

        it = (1.0 - soc_c) * Q_Ah;
        if it < 1e-4, it = 1e-4; end
        denom = Q_Ah - it;
        if denom < Q_002, denom = Q_002; end
        qd = Q_Ah / denom;
        v_oc = E0 - K_cap * qd * it + A_exp * exp(-B_exp * it);
        if i_star >= 0.0
            v_pol = K_pol * qd * i_star;
        else
            v_pol = K_pol * (Q_Ah / (it + Q_010)) * i_star;
        end
        v_bat = v_oc - v_pol - R_int * i_L - v_rc;
        if v_bat < V_min, v_bat = V_min; elseif v_bat > V_max, v_bat = V_max; end

        if is_soc_sc
            if t < 0.55, soc_fl = soc_fl_gr; else, soc_fl = soc_fl_is; end
        else
            soc_fl = soc_fl_base;
        end

        i_lim = P_max_W / v_bat;
        if i_lim > I_bat_max, i_lim = I_bat_max; end
        if soc_c <= soc_fl
            i_pos = 0.0;
        elseif soc_c < soc_fl + soft_band
            i_pos = i_lim * ((soc_c - soc_fl) / soft_band);
        else
            i_pos = i_lim;
        end
        if soc_c >= soc_ceil
            i_neg = 0.0;
        elseif soc_c > soc_ceil - soft_band
            i_neg = -i_lim * ((soc_ceil - soc_c) / soft_band);
        else
            i_neg = -i_lim;
        end

        e_v = V_dc_ref - vdc_c;
        i_out_u = Kp_v * e_v + x_iv;
        i_ref_u = i_out_u * (vdc_c / v_bat);
        if i_ref_u > i_pos
            i_L_ref = i_pos; sat0 = 1;
        elseif i_ref_u < i_neg
            i_L_ref = i_neg; sat0 = -1;
        else
            i_L_ref = i_ref_u; sat0 = 0;
        end
        i_out_s = i_L_ref * (v_bat / vdc_c);
        k1_xv   = Ki_v * e_v + Kb_v * (i_out_s - i_out_u);

        e_i   = i_L_ref - i_L;
        d_u   = (1.0 - v_bat / vdc_c) + Kp_i * e_i + x_ii;
        if d_u > d_max, d_bat = d_max; elseif d_u < d_min, d_bat = d_min; else, d_bat = d_u; end
        k1_xi = Ki_i * e_i + Kb_i * (d_bat - d_u);

        i_prot = 0.0;
        if enable_bus_prot
            if vdc_c > V_hi_prot
                i_prot = (vdc_c - V_hi_prot) * inv_Rprot;
            elseif vdc_c < V_lo_prot
                i_prot = (vdc_c - V_lo_prot) * inv_Rprot;
            end
        end

        k1_i  = (v_bat - r_L * i_L - (1.0 - d_bat) * vdc_c) * inv_L;
        k1_v  = ((1.0 - d_bat) * i_L - (P0 * 1000.0) / vdc_c - i_prot) * inv_C;
        if i_L >= 0.0
            k1_s = -(i_L * inv_etadis) * inv_3600Q;
        else
            k1_s = -(i_L * eta_chg) * inv_3600Q;
        end
        k1_is = (i_L - i_star) * inv_tauf;
        k1_rc = (R_rc * i_L - v_rc) * inv_taurc;

        % Store decimated telemetry
        if mod(k, decim) == 0 && idx <= n_store
            t_out(idx)      = t;
            vdc_out(idx)    = v_dc;
            vbat_out(idx)   = v_bat;
            iL_out(idx)     = i_L;
            iLref_out(idx)  = i_L_ref;
            dbat_out(idx)   = d_bat;
            Pnet_out(idx)   = P0;
            Pbat_out(idx)   = (v_bat * i_L) / 1000.0;
            Pdcbus_out(idx) = ((1.0 - d_bat) * i_L * v_dc) / 1000.0;
            soc_out(idx)    = soc;
            if i_L > 1.0
                mode_out(idx) = 1;
            elseif i_L < -1.0
                mode_out(idx) = -1;
            else
                mode_out(idx) = 0;
            end
            sat_out(idx)   = sat0;
            iprot_out(idx) = i_prot;
            idx = idx + 1;
        end

        if k < n_steps
            % --- Stage 2: Predictor state at t + dt ---
            t2    = t_grid(k + 2);
            P2    = P_vec(k + 2);
            vdc_p = v_dc   + dt * k1_v;
            iL_p  = i_L    + dt * k1_i;
            xiv_p = x_iv   + dt * k1_xv;
            xii_p = x_ii   + dt * k1_xi;
            soc_p = soc    + dt * k1_s;
            ist_p = i_star + dt * k1_is;
            vrc_p = v_rc   + dt * k1_rc;

            if vdc_p < 100.0, vdc_p = 100.0; end
            if soc_p < 0.0, soc_p = 0.0; elseif soc_p > 1.0, soc_p = 1.0; end

            it2 = (1.0 - soc_p) * Q_Ah;
            if it2 < 1e-4, it2 = 1e-4; end
            den2 = Q_Ah - it2;
            if den2 < Q_002, den2 = Q_002; end
            qd2 = Q_Ah / den2;
            voc2 = E0 - K_cap * qd2 * it2 + A_exp * exp(-B_exp * it2);
            if ist_p >= 0.0
                vpol2 = K_pol * qd2 * ist_p;
            else
                vpol2 = K_pol * (Q_Ah / (it2 + Q_010)) * ist_p;
            end
            vb2 = voc2 - vpol2 - R_int * iL_p - vrc_p;
            if vb2 < V_min, vb2 = V_min; elseif vb2 > V_max, vb2 = V_max; end

            if is_soc_sc
                if t2 < 0.55, sfl2 = soc_fl_gr; else, sfl2 = soc_fl_is; end
            else
                sfl2 = soc_fl_base;
            end

            ilim2 = P_max_W / vb2;
            if ilim2 > I_bat_max, ilim2 = I_bat_max; end
            if soc_p <= sfl2
                ipos2 = 0.0;
            elseif soc_p < sfl2 + soft_band
                ipos2 = ilim2 * ((soc_p - sfl2) / soft_band);
            else
                ipos2 = ilim2;
            end
            if soc_p >= soc_ceil
                ineg2 = 0.0;
            elseif soc_p > soc_ceil - soft_band
                ineg2 = -ilim2 * ((soc_ceil - soc_p) / soft_band);
            else
                ineg2 = -ilim2;
            end

            ev2 = V_dc_ref - vdc_p;
            iou2 = Kp_v * ev2 + xiv_p;
            iru2 = iou2 * (vdc_p / vb2);
            if iru2 > ipos2, ir2 = ipos2; elseif iru2 < ineg2, ir2 = ineg2; else, ir2 = iru2; end
            ios2  = ir2 * (vb2 / vdc_p);
            k2_xv = Ki_v * ev2 + Kb_v * (ios2 - iou2);

            ei2   = ir2 - iL_p;
            du2   = (1.0 - vb2 / vdc_p) + Kp_i * ei2 + xii_p;
            if du2 > d_max, db2 = d_max; elseif du2 < d_min, db2 = d_min; else, db2 = du2; end
            k2_xi = Ki_i * ei2 + Kb_i * (db2 - du2);

            ip2 = 0.0;
            if enable_bus_prot
                if vdc_p > V_hi_prot
                    ip2 = (vdc_p - V_hi_prot) * inv_Rprot;
                elseif vdc_p < V_lo_prot
                    ip2 = (vdc_p - V_lo_prot) * inv_Rprot;
                end
            end

            k2_i  = (vb2 - r_L * iL_p - (1.0 - db2) * vdc_p) * inv_L;
            k2_v  = ((1.0 - db2) * iL_p - (P2 * 1000.0) / vdc_p - ip2) * inv_C;
            if iL_p >= 0.0
                k2_s = -(iL_p * inv_etadis) * inv_3600Q;
            else
                k2_s = -(iL_p * eta_chg) * inv_3600Q;
            end
            k2_is = (iL_p - ist_p) * inv_tauf;
            k2_rc = (R_rc * iL_p - vrc_p) * inv_taurc;

            % Heun corrector update
            v_dc   = v_dc   + dt2 * (k1_v  + k2_v);
            i_L    = i_L    + dt2 * (k1_i  + k2_i);
            x_iv   = x_iv   + dt2 * (k1_xv + k2_xv);
            x_ii   = x_ii   + dt2 * (k1_xi + k2_xi);
            soc    = soc    + dt2 * (k1_s  + k2_s);
            if soc < 0.0, soc = 0.0; elseif soc > 1.0, soc = 1.0; end
            i_star = i_star + dt2 * (k1_is + k2_is);
            v_rc   = v_rc   + dt2 * (k1_rc + k2_rc);
        end
    end

    % Trim output buffers
    n_valid    = idx - 1;
    t_out      = t_out(1:n_valid);
    vdc_out    = vdc_out(1:n_valid);
    vbat_out   = vbat_out(1:n_valid);
    iL_out     = iL_out(1:n_valid);
    iLref_out  = iLref_out(1:n_valid);
    dbat_out   = dbat_out(1:n_valid);
    Pnet_out   = Pnet_out(1:n_valid);
    Pbat_out   = Pbat_out(1:n_valid);
    Pdcbus_out = Pdcbus_out(1:n_valid);
    soc_out    = soc_out(1:n_valid);
    mode_out   = mode_out(1:n_valid);
    sat_out    = sat_out(1:n_valid);
    iprot_out  = iprot_out(1:n_valid);

    % Compute step-response & envelope metrics
    vdc_dev         = abs(vdc_out - V_dc_ref);
    max_vdc_dev_V   = max(vdc_dev);
    max_vdc_dev_pct = (max_vdc_dev_V / V_dc_ref) * 100.0;
    vdc_within_3pct = (max_vdc_dev_V <= V_dc_tol + 1e-6);

    settle_band_V = 0.005 * V_dc_ref; % +/-0.5% (+/-3.75 V)
    n_steps_evt   = numel(step_times);
    step_metrics  = struct();
    step_metrics.t_step_s        = step_times(:);
    step_metrics.peak_dev_V      = zeros(n_steps_evt, 1);
    step_metrics.settle_05pct_ms = zeros(n_steps_evt, 1);
    step_metrics.settle_02pct_ms = zeros(n_steps_evt, 1);

    for j = 1:n_steps_evt
        t0 = step_times(j);
        if j < n_steps_evt
            t1 = step_times(j + 1) - 1e-4;
        else
            t1 = t_out(end);
        end
        mask  = (t_out >= t0) & (t_out <= t1);
        t_w   = t_out(mask) - t0;
        err_w = abs(vdc_out(mask) - V_dc_ref);
        if ~isempty(err_w)
            step_metrics.peak_dev_V(j) = max(err_w);
            idx05 = find(err_w > settle_band_V);
            if isempty(idx05)
                step_metrics.settle_05pct_ms(j) = 0.0;
            else
                step_metrics.settle_05pct_ms(j) = t_w(idx05(end)) * 1000.0;
            end
            idx02 = find(err_w > 0.002 * V_dc_ref);
            if isempty(idx02)
                step_metrics.settle_02pct_ms(j) = 0.0;
            else
                step_metrics.settle_02pct_ms(j) = t_w(idx02(end)) * 1000.0;
            end
        end
    end

    if n_steps_evt > 0
        max_settle_ms = max(step_metrics.settle_05pct_ms);
    else
        max_settle_ms = 0.0;
    end
    settle_pass = (max_settle_ms < 50.0);

    has_boost         = any(mode_out == 1);
    has_buck          = any(mode_out == -1);
    buck_boost_smooth = has_boost && has_buck && all(isfinite(vdc_out)) && all(isfinite(iL_out));

    % Extract scenario-specific steady-state clamp diagnostics
    soc_at_grid_hold = NaN;
    if sc_code == 2
        m_gh = (t_out >= 0.50) & (t_out <= 0.545);
        if any(m_gh)
            soc_at_grid_hold = mean(soc_out(m_gh));
        end
    end

    ss_clamped_I_A  = max(abs(iL_out));
    ss_clamped_P_kW = max(abs(Pbat_out));
    recovery_ok     = true;
    if sc_code == 3
        m_dis_ss = (t_out >= 0.12) & (t_out <= 0.195);
        m_chg_ss = (t_out >= 0.27) & (t_out <= 0.345);
        m_rec_ss = (t_out >= 0.42);
        ss_clamped_I_A  = max(mean(abs(iL_out(m_dis_ss))), mean(abs(iL_out(m_chg_ss))));
        ss_clamped_P_kW = max(mean(abs(Pbat_out(m_dis_ss))), mean(abs(Pbat_out(m_chg_ss))));
        recovery_ok     = max(abs(vdc_out(m_rec_ss) - V_dc_ref)) < 1.0;
    end

    % Assemble output struct
    sim = struct();
    sim.scenario          = scenario;
    sim.t_s               = t_out;
    sim.V_dc_V            = vdc_out;
    sim.V_dc_ref_V        = V_dc_ref;
    sim.V_bat_V           = vbat_out;
    sim.i_L_A             = iL_out;
    sim.i_L_ref_A         = iLref_out;
    sim.d_bat             = dbat_out;
    sim.P_net_kW          = Pnet_out;
    sim.P_bat_kW          = Pbat_out;
    sim.P_dc_bus_kW       = Pdcbus_out;
    sim.SOC               = soc_out;
    sim.SOC_pct           = soc_out * 100.0;
    sim.conv_mode         = mode_out;
    sim.sat_flag          = sat_out;
    sim.I_prot_A          = iprot_out;

    sim.V_dc_min_V        = min(vdc_out);
    sim.V_dc_max_V        = max(vdc_out);
    sim.max_vdc_dev_V     = max_vdc_dev_V;
    sim.max_vdc_dev_pct   = max_vdc_dev_pct;
    sim.vdc_within_3pct   = vdc_within_3pct;
    sim.max_settle_ms     = max_settle_ms;
    sim.settle_pass       = settle_pass;
    sim.step_metrics      = step_metrics;
    sim.buck_boost_smooth = buck_boost_smooth;
    sim.max_abs_I_bat_A   = max(abs(iL_out));
    sim.max_abs_P_bat_kW  = max(abs(Pbat_out));
    sim.ss_clamped_I_A    = ss_clamped_I_A;
    sim.ss_clamped_P_kW   = ss_clamped_P_kW;
    sim.I_bat_limit_A     = I_bat_max;
    sim.P_bat_limit_kW    = b.P_max_kW;
    sim.SOC_min_reached   = min(soc_out);
    sim.SOC_max_reached   = max(soc_out);
    sim.soc_at_grid_hold  = soc_at_grid_hold;

    if sc_code == 1
        sim.pass_all = vdc_within_3pct && settle_pass && buck_boost_smooth && ...
                       (max(abs(iprot_out)) < 1e-9);
    elseif sc_code == 3
        sim.pass_all = (ss_clamped_I_A <= I_bat_max + 0.5) && ...
                       (ss_clamped_P_kW <= b.P_max_kW + 0.5) && ...
                       (sim.max_abs_I_bat_A <= 1.06 * I_bat_max) && ...
                       (sim.V_dc_min_V > params.dc_bus.V_trip_low) && ...
                       (sim.V_dc_max_V < params.dc_bus.V_trip_high) && ...
                       recovery_ok && any(sat_out ~= 0);
    elseif sc_code == 2
        sim.pass_all = (abs(sim.SOC_max_reached - b.SOC_max) < 0.005) && ...
                       (abs(soc_at_grid_hold - b.SOC_min_arb) < 0.005) && ...
                       (abs(sim.SOC_min_reached - b.SOC_min_island) < 0.005);
    else
        sim.pass_all = all(isfinite(vdc_out));
    end
end

function val = get_opt(s, field, default_val)
    if isstruct(s) && isfield(s, field) && ~isempty(s.(field))
        val = s.(field);
    else
        val = default_val;
    end
end
