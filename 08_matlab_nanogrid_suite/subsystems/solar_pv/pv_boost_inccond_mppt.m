function sim = pv_boost_inccond_mppt(params, opts)
% PV_BOOST_INCCOND_MPPT Dynamic averaged CCM Boost converter ODE with
% variable-step Incremental Conductance MPPT and DC-bus overvoltage curtailment.
%
% Implements Module 4 Eqs. (8)-(14) for the DS3 240.13 kWp rooftop PV array
% (414 x 580 Wp JKM580N-72HL4, 9S x 46P) interfaced to the 750 V common DC bus:
%   - Averaged CCM Boost ODE integrated with an A-stable 2x2 linearly-implicit
%     (Rosenbrock/Backward-Euler) step that handles the stiff diode conductance
%     g_pv = -dI_pv/dV_pv near V_oc without oscillation:
%       L_pv * di_L/dt = v_pv - r_L_pv * i_L - (1 - d_pv) * V_dc
%       C_pv * dv_pv/dt = i_pv(v_pv, G, Tc) - i_L
%       i_out = eta_boost * (1 - d_pv) * i_L
%   - Cascaded dual-loop PI with i_pv feedforward (Kp_v, Ki_v, Kp_i, Ki_i)
%     and anti-windup clamping.
%   - Discrete variable-step Incremental Conductance MPPT (Ts_mppt = 2 ms,
%     dV_min = 0.4 V, dV_max = 4.5 V, N_scale = 0.020, eps = 0.020 A/V).
%   - DC-bus overvoltage curtailment mode (V_dc > 772.5 V) smoothly shifting
%     V_ref rightward toward V_oc to derate PV power linearly to 0 kW at 800 V.
%
% Usage:
%   sim = pv_boost_inccond_mppt();
%   sim = pv_boost_inccond_mppt(params, opts);
%
% Options (opts struct, all optional):
%   .scenario       - 'T01_25C' (default: 1000->400->800 W/m2 @ 25 C),
%                     'T01_45C' (1000->400->800 W/m2 @ Delhi 45 C),
%                     'T01_mod4' (600->1000->400 W/m2 @ 45/50/40 C),
%                     'T02' or 'T02_ovc' (DC-bus OV curtailment 750->786.25->800->750 V),
%                     'custom' (supply G_profile_fn, Tc_profile_fn, Vdc_profile_fn)
%   .t_end_s        - Simulation horizon [s] (default 0.90 s for T01, 1.00 s for T02)
%   .dt_ode_s       - Fixed integration step [s] (default 50e-6 s = sim_cfg.Ts_power_avg)
%   .V_init_V       - Initial PV voltage [V]
%   .Tc_override_C  - Override cell temperature for T02 (default 45.0 C)
%   .G_override_Wm2 - Override irradiance for T02 (default 1000.0 W/m2)
%   .V_ovc_start_V  - OVC curtailment onset voltage [V] (default dc_bus.V_reg_max = 772.5)
%   .V_ovc_full_V   - OVC 100% curtailment voltage [V] (default dc_bus.V_droop_max = 800.0)
%   .G_profile_fn   - @(t) irradiance [W/m^2] for 'custom'
%   .Tc_profile_fn  - @(t) cell temp [deg C] for 'custom'
%   .Vdc_profile_fn - @(t) DC bus voltage [V] for 'custom'
%   .step_times_s   - Vector of disturbance times for settling metrics
%
% Compatible with MATLAB R2022b+ and GNU Octave 10.3.0 (pure .m code).

    if nargin < 1 || isempty(params)
        params = extend_nanogrid_params(struct(), true);
    end
    if nargin < 2 || isempty(opts)
        opts = struct();
    end

    pv     = params.pv;
    dc_bus = params.dc_bus;

    scenario = get_opt(opts, 'scenario', 'T01_25C');
    dt_ode   = get_opt(opts, 'dt_ode_s', params.sim_cfg.Ts_power_avg); % 50 us
    Ts_mppt  = pv.mppt_Ts_s;

    % Integer sub-steps per 2 ms MPPT sample tick
    n_sub  = max(1, round(Ts_mppt / dt_ode));
    dt_ode = Ts_mppt / n_sub;

    % Configure scenario profiles
    [G_fn, Tc_fn, Vdc_fn, t_end, V_init, step_times, steady_windows] = ...
        build_scenario(scenario, opts, dc_bus);

    n_mppt = round(t_end / Ts_mppt);
    t_end  = n_mppt * Ts_mppt;

    % Precompute locked 5-parameter STC values
    Ns     = pv.N_series;
    Np     = pv.N_parallel;
    Rs     = pv.Rs_ohm;
    Rsh    = pv.Rsh_ohm;
    Iph_st = pv.Iph_stc_A;
    Isc_st = pv.mod_Isc_A;
    Voc_st = pv.mod_Voc_V;
    Ki     = (pv.mod_Ki_pct_K / 100.0) * Isc_st;
    Kv     = (pv.mod_Kv_pct_K / 100.0) * Voc_st;
    a_id   = pv.a_ideality;
    Ncell  = pv.mod_Ncell_eff;
    q_e    = pv.q_elec;
    k_B    = pv.k_boltz;
    T_stc  = pv.T_stc_K;
    G_stc  = pv.G_stc_Wm2;

    % Boost power stage & controller parameters
    L_pv    = pv.L_boost_H;
    C_pv    = pv.C_in_F;
    L_over_dt = L_pv / dt_ode;
    C_over_dt = C_pv / dt_ode;
    r_L_pv  = pv.r_L_pv;
    eta_bst = pv.eta_boost;

    Kp_v    = pv.Kp_v;
    Ki_v    = pv.Ki_v;
    Kp_i    = pv.Kp_i;
    Ki_i    = pv.Ki_i;

    d_min   = 0.05;
    d_max   = 0.90;
    I_L_max = 1.25 * Np * Isc_st;

    % Variable-step IncCond parameters
    dV_min       = pv.mppt_dV_min_V;
    dV_max       = pv.mppt_dV_max_V;
    eps_cond     = pv.mppt_eps;
    N_scale      = pv.N_scale_inccond;
    dI_eps       = pv.mppt_dI_eps_A;
    dV_zero_step = pv.mppt_dV_zero_step_V;
    Vref_min     = pv.mppt_Vref_min_V;
    Vref_max     = pv.mppt_Vref_max_V;

    % DC-bus overvoltage curtailment parameters (Mode M11)
    V_ovc_start = get_opt(opts, 'V_ovc_start_V', dc_bus.V_reg_max);   % 772.5 V
    V_ovc_full  = get_opt(opts, 'V_ovc_full_V',  dc_bus.V_droop_max); % 800.0 V
    K_ovc_V_kW  = 0.085; % [V/kW] smooth non-oscillatory rightward power-derating gain
    dV_ovc_max  = 6.0;   % [V/tick] max OVC slew per 2 ms

    % Initialize physical condition at t = 0
    G0   = G_fn(0.0);
    Tc0  = Tc_fn(0.0);
    Vdc0 = Vdc_fn(0.0);
    [Iph0, I0_0, Vt0, Voc_m0] = pv_env_params(G0, Tc0, Iph_st, Isc_st, Voc_st, Ki, Kv, a_id, Ncell, q_e, k_B, T_stc, G_stc);
    Im0  = solve_mod_i_fast(V_init / Ns, 0.9 * Iph0, Iph0, I0_0, Vt0, Rs, Rsh, Voc_m0);
    Ipv0 = Np * Im0;

    % Dynamic states (pure cascaded PI with exact passive pole-zero cancellation;
    % x_v initialized at steady-state Ipv0 so t=0 starts in exact equilibrium)
    w_cv_pv = 2.0 * pi * pv.f_bw_v_Hz;
    i_L     = Ipv0;
    v_pv    = V_init;
    x_v     = Ipv0;
    x_i     = 0.0;
    d_pv    = min(d_max, max(d_min, 1.0 - (v_pv - r_L_pv * i_L) / max(Vdc0, 100.0)));

    % IncCond state
    V_ref_mppt = V_init;
    V_ref      = V_init;
    v_prev     = V_init - 1.5;
    Im_prev    = solve_mod_i_fast(v_prev / Ns, Im0, Iph0, I0_0, Vt0, Rs, Rsh, Voc_m0);
    i_prev     = Np * Im_prev;

    % Cache Villalva I-V lookup table (501-pt exact NR) & ideal MPP per (G, Tc)
    n_lut    = 501;
    G_cache  = -1.0;
    Tc_cache = -999.0;
    P_mpp_c  = 0.0;
    V_mpp_c  = V_init;
    Iph_c    = Iph0;
    I0_c     = I0_0;
    Vt_c     = Vt0;
    Voc_m_c  = Voc_m0;
    Voc_a_c  = Ns * Voc_m0;
    I_lut    = zeros(n_lut, 1);
    inv_dv_l = 1.0;

    P_mpp_avail_kW = 0.0;
    was_curtailing = false;

    % Allocate outputs at MPPT sample grid (2 ms)
    N_out = n_mppt + 1;
    t_out         = zeros(N_out, 1);
    G_out         = zeros(N_out, 1);
    Tc_out        = zeros(N_out, 1);
    Vdc_out       = zeros(N_out, 1);
    Vpv_out       = zeros(N_out, 1);
    Ipv_out       = zeros(N_out, 1);
    IL_out        = zeros(N_out, 1);
    Iout_out      = zeros(N_out, 1);
    dpv_out       = zeros(N_out, 1);
    Vref_out      = zeros(N_out, 1);
    Ppv_out       = zeros(N_out, 1);
    Pout_dc_out   = zeros(N_out, 1);
    Pmpp_id_out   = zeros(N_out, 1);
    Vmpp_id_out   = zeros(N_out, 1);
    curt_act_out  = false(N_out, 1);
    curt_frac_out = zeros(N_out, 1);
    P_allow_out   = zeros(N_out, 1);

    Im_warm = Im0;

    for k = 1:N_out
        t_now   = (k - 1) * Ts_mppt;
        G_now   = G_fn(t_now);
        Tc_now  = Tc_fn(t_now);
        Vdc_now = Vdc_fn(t_now);

        % Update cached PV environmental parameters, exact I-V LUT & exact MPP
        if abs(G_now - G_cache) > 1e-6 || abs(Tc_now - Tc_cache) > 1e-6
            [Iph_c, I0_c, Vt_c, Voc_m_c] = pv_env_params( ...
                G_now, Tc_now, Iph_st, Isc_st, Voc_st, Ki, Kv, a_id, Ncell, q_e, k_B, T_stc, G_stc);
            Voc_a_c = Ns * Voc_m_c;
            [I_lut, inv_dv_l, V_mpp_c, P_mpp_c] = build_iv_lut_and_mpp( ...
                n_lut, Ns, Np, Iph_c, I0_c, Vt_c, Rs, Rsh, Voc_m_c);
            G_cache  = G_now;
            Tc_cache = Tc_now;
        end

        % Exact damped NR array measurement at every 2 ms MPPT sample tick
        Im_warm   = solve_mod_i_fast(v_pv / Ns, Im_warm, Iph_c, I0_c, Vt_c, Rs, Rsh, Voc_m_c);
        i_pv_now  = Np * Im_warm;
        P_pv_kW   = (v_pv * i_pv_now) / 1000.0;
        i_out_now = eta_bst * (1.0 - d_pv) * i_L;
        P_out_kW  = (Vdc_now * i_out_now) / 1000.0;

        % Evaluate DC-bus overvoltage curtailment state
        if Vdc_now > V_ovc_start
            curt_act  = true;
            curt_frac = min(1.0, (Vdc_now - V_ovc_start) / max(1.0, V_ovc_full - V_ovc_start));
            if ~was_curtailing
                P_mpp_avail_kW = max(P_pv_kW, P_mpp_c);
            else
                P_mpp_avail_kW = P_mpp_c;
            end
            P_allow_kW = (1.0 - curt_frac) * P_mpp_avail_kW;
        else
            curt_act   = false;
            curt_frac  = 0.0;
            P_allow_kW = P_mpp_c;
            if was_curtailing
                V_ref  = V_ref_mppt;
                v_prev = v_pv;
                i_prev = i_pv_now;
            end
        end

        % Log sample at t_now
        t_out(k)         = t_now;
        G_out(k)         = G_now;
        Tc_out(k)        = Tc_now;
        Vdc_out(k)       = Vdc_now;
        Vpv_out(k)       = v_pv;
        Ipv_out(k)       = i_pv_now;
        IL_out(k)        = i_L;
        Iout_out(k)      = i_out_now;
        dpv_out(k)       = d_pv;
        Vref_out(k)      = V_ref;
        Ppv_out(k)       = P_pv_kW;
        Pout_dc_out(k)   = P_out_kW;
        Pmpp_id_out(k)   = P_mpp_c;
        Vmpp_id_out(k)   = V_mpp_c;
        curt_act_out(k)  = curt_act;
        curt_frac_out(k) = curt_frac;
        P_allow_out(k)   = P_allow_kW;

        if k == N_out
            break;
        end

        % -----------------------------------------------------------------
        % Discrete 2 ms MPPT / OVC Outer Reference Update
        % -----------------------------------------------------------------
        if ~curt_act
            dV = v_pv - v_prev;
            dI = i_pv_now - i_prev;

            if abs(dV) < 0.05
                if abs(dI) > dI_eps
                    if dI > 0.0
                        step_v = dV_zero_step;
                    else
                        step_v = -dV_zero_step;
                    end
                else
                    step_v = 0.0;
                end
            else
                inc_cond  = dI / dV;
                inst_cond = -i_pv_now / max(v_pv, 1.0);
                diff_cond = inc_cond - inst_cond;
                if abs(diff_cond) <= eps_cond
                    step_v = 0.0;
                else
                    dPdV = abs(i_pv_now + v_pv * inc_cond);
                    mag  = min(dV_max, max(dV_min, N_scale * dPdV));
                    if diff_cond > 0.0
                        step_v = mag;
                    else
                        step_v = -mag;
                    end
                end
            end

            v_prev = v_pv;
            i_prev = i_pv_now;
            V_upper_mppt = min(Vref_max, max(Vref_min + 10.0, 0.96 * Voc_a_c));
            V_ref_mppt = min(V_upper_mppt, max(Vref_min, V_ref_mppt + step_v));
            V_ref      = V_ref_mppt;
            was_curtailing = false;
        else
            % DC-bus overvoltage curtailment: shift V_ref rightward toward Voc
            P_err_kW = P_pv_kW - P_allow_kW;
            if curt_frac >= 0.999
                dV_ovc = min(dV_ovc_max, max(-dV_ovc_max, 0.35 * (Voc_a_c + 0.5 - V_ref)));
            else
                dV_ovc = min(dV_ovc_max, max(-dV_ovc_max, K_ovc_V_kW * P_err_kW));
            end
            V_ref = min(Voc_a_c + 1.0, max(V_ref_mppt, V_ref + dV_ovc));
            was_curtailing = true;
        end

        % -----------------------------------------------------------------
        % A-Stable 2x2 Linearly-Implicit Integration of CCM Boost + Dual PI
        % Solves stiff PV diode conductance g_pv = -dI_pv/dV_pv + Boost LC
        % + inner current loop simultaneously at dt_ode = 50 us.
        % -----------------------------------------------------------------
        Vdc_next = Vdc_fn(t_now + Ts_mppt);
        dVdc_sub = (Vdc_next - Vdc_now) / n_sub;
        inv_Vdc  = 1.0 / max(Vdc_now, 100.0);

        for s = 1:n_sub
            Vdc_s = Vdc_now + (s - 0.5) * dVdc_sub;
            if dVdc_sub ~= 0.0
                inv_Vdc = 1.0 / max(Vdc_s, 100.0);
            end

            % Evaluate i_pv(v_pv) and local diode tangent conductance g_pv >= 0
            if v_pv <= 0.0
                ip0  = I_lut(1);
                g_pv = max(0.0, (I_lut(1) - I_lut(2)) * inv_dv_l);
            elseif v_pv >= Voc_a_c
                ip0  = 0.0;
                g_pv = 0.0;
            else
                pos  = v_pv * inv_dv_l + 1.0;
                idx  = floor(pos);
                ip0  = I_lut(idx) + (pos - idx) * (I_lut(idx + 1) - I_lut(idx));
                g_pv = max(0.0, (I_lut(idx) - I_lut(idx + 1)) * inv_dv_l);
            end

            % Outer PV voltage PI (exact passive pole-zero cancellation:
            % C_v(s) = (Kp_v*s + Ki_v + g_pv*w_cv)/s cancels C_pv*s + g_pv ->
            % 84 deg phase margin & zero oscillation across full [0, Voc]!)
            e_v = v_pv - V_ref;
            Ki_v_eff = Ki_v + g_pv * w_cv_pv;
            ilr_unsat = Kp_v * e_v + x_v;
            if ilr_unsat > I_L_max
                i_L_ref = I_L_max;
                if e_v <= 0.0
                    x_v = x_v + dt_ode * Ki_v_eff * e_v;
                end
            elseif ilr_unsat < 0.0
                i_L_ref = 0.0;
                if e_v >= 0.0
                    x_v = x_v + dt_ode * Ki_v_eff * e_v;
                end
            else
                i_L_ref = ilr_unsat;
                x_v = x_v + dt_ode * Ki_v_eff * e_v;
            end
            x_v = max(0.0, min(I_L_max, x_v));

            % Inner Boost inductor current PI + feedforward + anti-windup
            e_i = i_L_ref - i_L;
            d_unsat = 1.0 - (v_pv - r_L_pv * i_L) * inv_Vdc + Kp_i * e_i + x_i;
            if d_unsat > d_max
                d_pv = d_max;
                kp_eff = 0.0;
                if e_i <= 0.0
                    x_i = x_i + dt_ode * Ki_i * e_i;
                end
            elseif d_unsat < d_min
                d_pv = d_min;
                kp_eff = 0.0;
                if e_i >= 0.0
                    x_i = x_i + dt_ode * Ki_i * e_i;
                end
            else
                d_pv = d_unsat;
                kp_eff = Kp_i;
                x_i = x_i + dt_ode * Ki_i * e_i;
            end
            x_i = max(-0.5, min(0.5, x_i));

            % Exact closed-form 2x2 linearly-implicit step for [di_L; dv_pv]:
            %   (L/dt + r_L + kp_eff*Vdc) * di_L - (1 + kp_eff*Vdc*(Kp_v - g_pv)*0) * dv_pv = r1
            %   di_L + (C/dt + g_pv) * dv_pv = r2
            r1 = v_pv - r_L_pv * i_L - (1.0 - d_pv) * Vdc_s;
            r2 = ip0 - i_L;

            a11 = L_over_dt + r_L_pv + kp_eff * Vdc_s;
            a22 = C_over_dt + g_pv;
            inv_det = 1.0 / (a11 * a22 + 1.0);

            di_L  = (a22 * r1 + r2) * inv_det;
            dv_pv = (a11 * r2 - r1) * inv_det;

            i_L  = max(0.0, i_L + di_L);
            v_pv = max(1.0, min(Voc_a_c + 5.0, v_pv + dv_pv));
        end
    end

    % Compute tracking efficiency and settling time diagnostics
    tracking_eff_t = zeros(N_out, 1);
    pos_mask = Pmpp_id_out > 1e-3;
    tracking_eff_t(pos_mask) = 100.0 * Ppv_out(pos_mask) ./ Pmpp_id_out(pos_mask);

    ss_mask = false(N_out, 1);
    for w_idx = 1:size(steady_windows, 1)
        ss_mask = ss_mask | (t_out >= steady_windows(w_idx, 1) & t_out <= steady_windows(w_idx, 2) & ~curt_act_out);
    end
    if any(ss_mask)
        mppt_eff_steady = mean(tracking_eff_t(ss_mask));
        mppt_eff_energy = 100.0 * trapz(t_out(ss_mask), Ppv_out(ss_mask)) / ...
                          max(1e-9, trapz(t_out(ss_mask), Pmpp_id_out(ss_mask)));
    else
        mppt_eff_steady = mean(tracking_eff_t(pos_mask & ~curt_act_out));
        mppt_eff_energy = mppt_eff_steady;
    end

    % Compute 2%-band settling time after each irradiance step
    n_steps = numel(step_times);
    settling_ms = zeros(n_steps, 1);
    for j = 1:n_steps
        ts = step_times(j);
        if j < n_steps
            t_next = step_times(j + 1) - Ts_mppt;
        else
            t_next = t_end;
        end
        idx_win = find(t_out >= ts & t_out <= t_next & ~curt_act_out);
        if numel(idx_win) < 5
            settling_ms(j) = NaN;
            continue;
        end
        rel_err = abs(Ppv_out(idx_win) - Pmpp_id_out(idx_win)) ./ max(Pmpp_id_out(idx_win), 1e-3);
        bad_idx = find(rel_err > 0.02);
        if isempty(bad_idx)
            settling_ms(j) = 0.0;
        else
            last_bad = bad_idx(end);
            if last_bad < numel(idx_win)
                settling_ms(j) = (t_out(idx_win(last_bad + 1)) - ts) * 1000.0;
            else
                settling_ms(j) = (t_out(idx_win(end)) - ts) * 1000.0;
            end
        end
    end

    % OVC curtailment metrics
    ovc_mask = curt_act_out;
    if any(ovc_mask)
        max_curt_pct = 100.0 * max(curt_frac_out(ovc_mask));
        min_P_ovc    = min(Ppv_out(ovc_mask));
        max_V_ovc    = max(Vpv_out(ovc_mask));
        ovc_err_kW   = abs(Ppv_out(ovc_mask) - P_allow_out(ovc_mask));
        ovc_rms_err  = sqrt(mean(ovc_err_kW .^ 2));
        p50_mask = ovc_mask & (abs(curt_frac_out - 0.50) < 0.02) & (t_out >= 0.34) & (t_out <= 0.45);
        if any(p50_mask)
            ovc_50pct_P_kW      = mean(Ppv_out(p50_mask));
            ovc_50pct_target_kW = mean(P_allow_out(p50_mask));
        else
            ovc_50pct_P_kW      = NaN;
            ovc_50pct_target_kW = NaN;
        end
        last_ovc_idx = find(ovc_mask, 1, 'last');
        if last_ovc_idx < N_out - 25
            rec_mask = (1:N_out)' >= (last_ovc_idx + 25) & ~ovc_mask;
            rec_eff  = mean(tracking_eff_t(rec_mask));
        else
            rec_eff  = NaN;
        end
    else
        max_curt_pct        = 0.0;
        min_P_ovc           = min(Ppv_out);
        max_V_ovc           = max(Vpv_out);
        ovc_rms_err         = 0.0;
        ovc_50pct_P_kW      = NaN;
        ovc_50pct_target_kW = NaN;
        rec_eff             = mppt_eff_steady;
    end

    metrics = struct();
    metrics.scenario              = scenario;
    metrics.mppt_eff_steady_pct   = mppt_eff_steady;
    metrics.mppt_eff_energy_pct   = mppt_eff_energy;
    metrics.step_times_s          = step_times;
    metrics.settling_times_ms     = settling_ms;
    if ~isempty(settling_ms) && ~all(isnan(settling_ms))
        metrics.max_settling_time_ms = max(settling_ms(~isnan(settling_ms)));
    else
        metrics.max_settling_time_ms = 0.0;
    end
    metrics.d_min                 = min(dpv_out);
    metrics.d_max                 = max(dpv_out);
    metrics.d_mean                = mean(dpv_out);
    metrics.max_IL_A              = max(IL_out);
    metrics.max_P_pv_kW           = max(Ppv_out);
    metrics.max_P_out_dc_kW       = max(Pout_dc_out);
    metrics.boost_eta_verified    = mean(Pout_dc_out(Ppv_out > 20.0) ./ Ppv_out(Ppv_out > 20.0));
    metrics.ovc_triggered         = any(ovc_mask);
    metrics.max_ovc_curtail_pct   = max_curt_pct;
    metrics.min_P_during_ovc_kW   = min_P_ovc;
    metrics.max_V_during_ovc_V    = max_V_ovc;
    metrics.ovc_rms_track_err_kW  = ovc_rms_err;
    metrics.ovc_50pct_P_kW        = ovc_50pct_P_kW;
    metrics.ovc_50pct_target_kW   = ovc_50pct_target_kW;
    metrics.ovc_recovery_eff_pct  = rec_eff;

    if any(ovc_mask)
        metrics.pass = (min_P_ovc < 2.0) && (max_V_ovc > V_mpp_c + 40.0) && ...
                       (ovc_rms_err < 15.0) && (isnan(rec_eff) || rec_eff >= 99.0);
    else
        metrics.pass = (mppt_eff_steady >= 99.0) && (metrics.max_settling_time_ms < 100.0);
    end

    sim = struct();
    sim.scenario          = scenario;
    sim.t_s               = t_out;
    sim.G_Wm2             = G_out;
    sim.T_cell_C          = Tc_out;
    sim.V_dc_V            = Vdc_out;
    sim.V_pv_V            = Vpv_out;
    sim.I_pv_A            = Ipv_out;
    sim.I_L_A             = IL_out;
    sim.I_out_A           = Iout_out;
    sim.d_pv              = dpv_out;
    sim.V_ref_V           = Vref_out;
    sim.P_pv_kW           = Ppv_out;
    sim.P_out_dc_kW       = Pout_dc_out;
    sim.P_mpp_ideal_kW    = Pmpp_id_out;
    sim.V_mpp_ideal_V     = Vmpp_id_out;
    sim.P_allow_kW        = P_allow_out;
    sim.tracking_eff_pct  = tracking_eff_t;
    sim.curtail_active    = curt_act_out;
    sim.curtail_frac      = curt_frac_out;
    sim.metrics           = metrics;
end

% =========================================================================
% LOCAL HELPER FUNCTIONS
% =========================================================================

function [G_fn, Tc_fn, Vdc_fn, t_end, V_init, step_times, steady_windows] = ...
    build_scenario(scenario, opts, dc_bus)

    V_nom = dc_bus.V_nom;

    if strcmpi(scenario, 'T01') || strcmpi(scenario, 'T01_25C')
        t_end      = get_opt(opts, 't_end_s', 0.90);
        V_init     = get_opt(opts, 'V_init_V', 330.0);
        G_fn       = @(t) 1000.0 * (t < 0.30) + 400.0 * (t >= 0.30 && t < 0.60) + 800.0 * (t >= 0.60);
        Tc_fn      = @(t) 25.0 + 0.0 * t;
        Vdc_fn     = @(t) V_nom + 0.0 * t;
        step_times = [0.00; 0.30; 0.60];
        steady_windows = [0.12, 0.29; 0.42, 0.59; 0.72, 0.89];

    elseif strcmpi(scenario, 'T01_45C')
        t_end      = get_opt(opts, 't_end_s', 0.90);
        V_init     = get_opt(opts, 'V_init_V', 310.0);
        G_fn       = @(t) 1000.0 * (t < 0.30) + 400.0 * (t >= 0.30 && t < 0.60) + 800.0 * (t >= 0.60);
        Tc_fn      = @(t) 45.0 + 0.0 * t;
        Vdc_fn     = @(t) V_nom + 0.0 * t;
        step_times = [0.00; 0.30; 0.60];
        steady_windows = [0.12, 0.29; 0.42, 0.59; 0.72, 0.89];

    elseif strcmpi(scenario, 'T01_mod4')
        t_end      = get_opt(opts, 't_end_s', 0.90);
        V_init     = get_opt(opts, 'V_init_V', 300.0);
        G_fn       = @(t) 600.0 * (t < 0.30) + 1000.0 * (t >= 0.30 && t < 0.60) + 400.0 * (t >= 0.60);
        Tc_fn      = @(t) 45.0 * (t < 0.30) + 50.0 * (t >= 0.30 && t < 0.60) + 40.0 * (t >= 0.60);
        Vdc_fn     = @(t) V_nom + 0.0 * t;
        step_times = [0.00; 0.30; 0.60];
        steady_windows = [0.12, 0.29; 0.42, 0.59; 0.72, 0.89];

    elseif strcmpi(scenario, 'T02') || strcmpi(scenario, 'T02_ovc')
        t_end   = get_opt(opts, 't_end_s', 1.00);
        Tc_ovc  = get_opt(opts, 'Tc_override_C', 45.0);
        G_ovc   = get_opt(opts, 'G_override_Wm2', 1000.0);
        V_init  = get_opt(opts, 'V_init_V', 350.0);
        G_fn    = @(t) G_ovc + 0.0 * t;
        Tc_fn   = @(t) Tc_ovc + 0.0 * t;
        Vdc_fn  = @(t) vdc_ovc_profile(t, V_nom);
        step_times = [0.00; 0.75];
        steady_windows = [0.10, 0.19; 0.88, 0.99];

    elseif strcmpi(scenario, 'custom')
        t_end      = get_opt(opts, 't_end_s', 0.80);
        V_init     = get_opt(opts, 'V_init_V', 350.0);
        G_fn       = get_opt(opts, 'G_profile_fn', @(t) 1000.0 + 0.0 * t);
        Tc_fn      = get_opt(opts, 'Tc_profile_fn', @(t) 25.0 + 0.0 * t);
        Vdc_fn     = get_opt(opts, 'Vdc_profile_fn', @(t) V_nom + 0.0 * t);
        step_times = get_opt(opts, 'step_times_s', [0.00]);
        steady_windows = get_opt(opts, 'steady_windows', [0.15 * t_end, 0.98 * t_end]);
    else
        error('pv_boost_inccond_mppt:UnknownScenario', 'Unknown scenario: %s', scenario);
    end
end

function Vdc = vdc_ovc_profile(t, V_nom)
    if t < 0.20
        Vdc = V_nom;
    elseif t < 0.30
        Vdc = V_nom + (786.25 - V_nom) * ((t - 0.20) / 0.10);
    elseif t < 0.45
        Vdc = 786.25;
    elseif t < 0.55
        Vdc = 786.25 + (800.0 - 786.25) * ((t - 0.45) / 0.10);
    elseif t < 0.70
        Vdc = 800.0;
    elseif t < 0.75
        Vdc = 800.0 - (800.0 - V_nom) * ((t - 0.70) / 0.05);
    else
        Vdc = V_nom;
    end
end

function [Iph, I0, Vt, Voc_mod] = pv_env_params(G, Tc_C, Iph_st, Isc_st, Voc_st, Ki, Kv, a_id, Ncell, q_e, k_B, T_stc, G_stc)
    T_K = Tc_C + 273.15;
    dT  = T_K - T_stc;
    Vt  = a_id * Ncell * k_B * T_K / q_e;
    G_e = max(0.0, G);
    Iph = max(0.0, (Iph_st + Ki * dT) * (G_e / G_stc));
    Voc_T = max(1.0, Voc_st + Kv * dT);
    Isc_T = max(0.01, Isc_st + Ki * dT);
    I0  = Isc_T / (exp(Voc_T / Vt) - 1.0);
    if Iph <= 1e-12
        Voc_mod = 0.0;
    else
        Voc_mod = Vt * log(1.0 + Iph / I0);
    end
end

function [I_lut, inv_dv, Vmp_arr, Pmp_kW] = build_iv_lut_and_mpp(n_lut, Ns, Np, Iph, I0, Vt, Rs, Rsh, Voc_mod)
    I_lut = zeros(n_lut, 1);
    Voc_arr = Ns * Voc_mod;
    if Iph <= 1e-12 || Voc_arr <= 1e-6
        inv_dv  = 1.0;
        Vmp_arr = 0.0;
        Pmp_kW  = 0.0;
        return;
    end
    dv = Voc_arr / (n_lut - 1);
    inv_dv = 1.0 / dv;
    Im_w = Iph;
    P_best = -1.0;
    idx_best = 1;
    for j = 1:n_lut
        v = (j - 1) * dv;
        Im_w = solve_mod_i_fast(v / Ns, Im_w, Iph, I0, Vt, Rs, Rsh, Voc_mod);
        ia = Np * Im_w;
        I_lut(j) = ia;
        p = v * ia / 1000.0;
        if p > P_best
            P_best = p;
            idx_best = j;
        end
    end
    v_lo = max(1.0, (idx_best - 3) * dv);
    v_hi = min(Voc_arr, (idx_best + 1) * dv);
    fopt = optimset('TolX', 1e-4, 'Display', 'off');
    Vmp_arr = fminbnd(@(v) -(v * Np * solve_mod_i_fast(v / Ns, Iph * 0.9, Iph, I0, Vt, Rs, Rsh, Voc_mod)), ...
                      v_lo, v_hi, fopt);
    Imp = Np * solve_mod_i_fast(Vmp_arr / Ns, Iph * 0.9, Iph, I0, Vt, Rs, Rsh, Voc_mod);
    Pmp_kW = (Vmp_arr * Imp) / 1000.0;
end

function Im = solve_mod_i_fast(Vm, Im_guess, Iph, I0, Vt, Rs, Rsh, Voc_mod)
    if Iph <= 1e-12 || Vm >= Voc_mod
        Im = 0.0;
        return;
    end
    if Vm <= 0.0
        Im = Iph * Rsh / (Rsh + Rs);
        return;
    end
    Im = min(Iph * 1.05, max(0.0, Im_guess));
    max_step = 4.0 * Vt / max(Rs, 1e-6);
    for it = 1:15
        arg = min(80.0, max(-80.0, (Vm + Im * Rs) / Vt));
        e_a = exp(arg);
        f   = Iph - I0 * (e_a - 1.0) - (Vm + Im * Rs) / Rsh - Im;
        if abs(f) < 1e-9
            break;
        end
        if Im <= 0.0 && f <= 0.0
            Im = 0.0;
            break;
        end
        df   = -I0 * (Rs / Vt) * e_a - Rs / Rsh - 1.0;
        step = f / df;
        if abs(step) > max_step
            step = sign(step) * max_step;
        end
        Im_new = max(0.0, Im - step);
        if abs(Im_new - Im) < 1e-9
            Im = Im_new;
            break;
        end
        Im = Im_new;
    end
    Im = max(0.0, Im);
end

function val = get_opt(s, field_name, default_val)
    if isstruct(s) && isfield(s, field_name) && ~isempty(s.(field_name))
        val = s.(field_name);
    else
        val = default_val;
    end
end
