function sim = wind_pmsg_mppt_ode(params, opts)
% WIND_PMSG_MPPT_ODE Dynamic d-q PMSG + mechanical rotor inertia ODE with
% Optimum-Torque MPPT, cut-in hysteresis FSM, and rated power/overspeed limiting.
%
% Implements Module 4 Eqs. (15)-(22) for the DS3 conditional urban wind array
% (3 x 5.0 kW Aeolos-V H-Darrieus VAWT = 15.0 kW total, 42 m hub height):
%   - Mechanical rotor dynamics:
%       J_w * d(omega_m)/dt = T_m(v_w, omega_m) - T_e - B_w * omega_m - T_brake
%   - Direct-drive surface-mounted PMSG d-q electrical dynamics (p=8, psi_f=0.38):
%       L_d * d(i_sd)/dt = -v_sd - R_s * i_sd + omega_e * L_q * i_sq
%       L_q * d(i_sq)/dt = -v_sq - R_s * i_sq - omega_e * L_d * i_sd + omega_e * psi_f
%       T_e = 1.5 * p * psi_f * i_sq
%   - Decoupled Zero-d-axis FOC inner current loops (i_sd -> 0, i_sq -> Te_ref/(1.5*p*psi_f))
%   - Optimum-Torque MPPT: T_e_mppt = K_opt_vawt * omega_m^2 (K_opt = 1.19786)
%   - Anti-chatter Cut-In Hysteresis FSM:
%       OFF (0) -> ON (1) at v_w >= 2.70 m/s
%       ON  (1) -> OFF (0) at v_w <= 2.30 m/s
%       ON  (1) -> CUT_OUT_HIGH (2) at v_w >= 25.0 m/s
%   - Region 3 overspeed PI governor & DC-side dump clamping (5 kW/unit, 15 kW total).
%
% Usage:
%   sim = wind_pmsg_mppt_ode();
%   sim = wind_pmsg_mppt_ode(params, opts);
%
% Options (opts struct, all optional):
%   .scenario     - 'T03' (default: 2.0 -> [2.4/2.6 chatter] -> 6.0 -> 11.5 ->
%                          [2.6/2.4 chatter] -> 2.1 m/s),
%                   'T03_gust12' (same with 12.5 m/s gust triggering active 15 kW clamp),
%                   'T02_mod4' (Mod 4 report: 3.68 -> 8.5 -> 12.0 -> 2.2 m/s),
%                   'custom' (supply opts.v_wind_fn, opts.t_end_s)
%   .t_end_s      - Simulation horizon [s]
%   .dt_s         - Fixed RK4 integration step [s] (default 4e-3 s)
%   .log_stride   - Output decimation factor (default 5 -> 20 ms output grid)
%   .omega_init   - Initial mechanical rotor speed [rad/s]
%   .v_wind_fn    - @(t) hub wind speed [m/s] for 'custom'
%
% Compatible with MATLAB R2022b+ and GNU Octave 10.3.0 (pure .m code).

    if nargin < 1 || isempty(params)
        params = extend_nanogrid_params(struct(), true);
    end
    if nargin < 2 || isempty(opts)
        opts = struct();
    end

    w = params.wind;
    scenario   = get_opt(opts, 'scenario', 'T03');
    dt         = get_opt(opts, 'dt_s', 4e-3);
    log_stride = max(1, round(get_opt(opts, 'log_stride', 5)));

    % Locked DS3 Aeolos-V 5 kW VAWT & PMSG parameters
    N_units   = w.N_units;           % 3 units
    P_unit_kW = w.P_unit_kW;         % 5.0 kW
    P_tot_max = w.P_rated_total_kW;  % 15.0 kW
    R         = w.R_rotor_m;         % 2.25 m
    A_swept   = w.A_swept_m2;        % 23.40 m^2
    rho       = w.rho_air;           % 1.155 kg/m^3
    Cp_eff    = w.Cp_vawt_urban_eff; % 0.2550
    lam_opt   = w.lambda_opt_vawt;   % 3.20
    K_opt     = w.K_opt_vawt;        % 1.19786 N*m*s^2/rad^2
    J_w       = w.J_kgm2;            % 8.5 kg*m^2
    B_w       = w.B_Nms;             % 0.04 N*m*s/rad
    p_pairs   = w.p_pairs;           % 8
    Rs        = w.Rs_ohm;            % 0.65 Ohm
    Ld        = w.Ld_H;              % 0.011 H
    Lq        = w.Lq_H;              % 0.011 H
    psi_f     = w.psi_f_Wb;          % 0.38 Wb
    eta_conv  = w.eta_conv;          % 0.94

    v_start   = w.v_cut_in_start;    % 2.70 m/s
    v_stop    = w.v_cut_in_stop;     % 2.30 m/s
    v_rated   = w.v_rated;           % 11.0 m/s
    v_out     = w.v_cut_out;         % 25.0 m/s
    v_re_hi   = v_out - 2.0;         % 23.0 m/s

    Kt_pmsg   = 1.5 * p_pairs * psi_f;          % 4.56 N*m/A
    inv_Kt    = 1.0 / Kt_pmsg;
    inv_J     = 1.0 / J_w;
    inv_Ld    = 1.0 / Ld;
    inv_Lq    = 1.0 / Lq;
    omega_rat = lam_opt * v_rated / R;          % 15.6444 rad/s (149.4 RPM)
    P_m_rat_W = (P_unit_kW * 1000.0) / eta_conv;% 5319.15 W
    Te_max    = 1.8 * P_m_rat_W / omega_rat;

    % Inner d-q FOC PI gains (bandwidth 30 Hz -> tau_cl = 5.3 ms; w_dq*dt = 0.75 << 2.78)
    w_dq   = 2.0 * pi * 30.0;
    Kp_id  = Ld * w_dq;
    Ki_id  = Rs * w_dq;
    Kp_iq  = Lq * w_dq;
    Ki_iq  = Rs * w_dq;

    % Region 3 overspeed PI governor gains
    Kp_spd = 120.0;
    Ki_spd = 60.0;

    % Scenario wind profile & initialization
    [v_fn, t_end, omega_init, fsm_init] = build_wind_scenario(scenario, opts, w);

    n_steps  = round(t_end / dt);
    n_log    = floor(n_steps / log_stride) + 1;
    half_dt  = 0.5 * dt;
    sixth_dt = dt / 6.0;

    % Precompute wind speed vector at step grid & midpoints (vectorized -> instant!)
    t_grid   = (0:n_steps)' * dt;
    t_mid    = t_grid(1:end-1) + half_dt;
    vw_grid  = max(0.0, eval_wind_vec(v_fn, t_grid));
    vw_mid_v = max(0.0, eval_wind_vec(v_fn, t_mid));

    % Initial states
    om    = omega_init;
    i_sd  = 0.0;
    if fsm_init == 1
        i_sq = (K_opt * (om ^ 2)) * inv_Kt;
    else
        i_sq = 0.0;
    end
    x_id  = 0.0;
    x_iq  = Rs * i_sq;
    x_spd = 0.0;
    fsm   = fsm_init;

    n_transitions = 0;
    trans_times   = [];
    trans_from    = [];
    trans_to      = [];

    % Pre-allocate logged output arrays
    t_out         = zeros(n_log, 1);
    v_out_s       = zeros(n_log, 1);
    om_out        = zeros(n_log, 1);
    rpm_out       = zeros(n_log, 1);
    lam_out       = zeros(n_log, 1);
    Cp_out        = zeros(n_log, 1);
    Tm_out        = zeros(n_log, 1);
    Te_out        = zeros(n_log, 1);
    Te_ref_out    = zeros(n_log, 1);
    isd_out       = zeros(n_log, 1);
    isq_out       = zeros(n_log, 1);
    vsd_out       = zeros(n_log, 1);
    vsq_out       = zeros(n_log, 1);
    Eq_out        = zeros(n_log, 1);
    P_mech_u_out  = zeros(n_log, 1);
    P_elec_u_out  = zeros(n_log, 1);
    P_elec_t_out  = zeros(n_log, 1);
    P_dump_t_out  = zeros(n_log, 1);
    fsm_out       = zeros(n_log, 1);

    log_idx      = 0;
    half_rho_A_R = 0.5 * rho * A_swept * R;
    inv_lam_opt  = 1.0 / lam_opt;
    inv_lam2     = inv_lam_opt * inv_lam_opt;
    inv_08       = 1.0 / 0.8;
    pi_over_08   = pi / 0.8;
    rad2rpm      = 30.0 / pi;

    for step = 0:n_steps
        t_now = t_grid(step + 1);
        vw    = vw_grid(step + 1);

        % Cut-In / Cut-Out Hysteresis FSM Update
        fsm_prev = fsm;
        if fsm == 0
            if vw >= v_start && vw < v_out
                fsm = 1;
            elseif vw >= v_out
                fsm = 2;
            end
        elseif fsm == 1
            if vw <= v_stop
                fsm = 0;
            elseif vw >= v_out
                fsm = 2;
            end
        else
            if vw <= v_re_hi
                if vw >= v_start
                    fsm = 1;
                else
                    fsm = 0;
                end
            end
        end

        if fsm ~= fsm_prev
            n_transitions = n_transitions + 1;
            trans_times(end + 1, 1) = t_now; %#ok<AGROW>
            trans_from(end + 1, 1)  = fsm_prev; %#ok<AGROW>
            trans_to(end + 1, 1)    = fsm; %#ok<AGROW>
            if fsm ~= 1
                x_spd = 0.0;
            end
        end

        % Log at decimated intervals
        if mod(step, log_stride) == 0
            log_idx = log_idx + 1;
            if log_idx <= n_log
                if vw > 0.1
                    lam_now = (om * R) / vw;
                    if lam_now <= 6.0
                        tp = 1.0;
                    elseif lam_now >= 6.8
                        tp = 0.0;
                    else
                        tp = 0.5 * (1.0 + cos(pi_over_08 * (lam_now - 6.0)));
                    end
                    ex_v    = exp(2.0 * (1.0 - lam_now * inv_lam_opt));
                    Cp_now  = Cp_eff * ((lam_now * inv_lam_opt) ^ 2) * ex_v * tp;
                    Cq_aero = Cp_eff * (lam_now * inv_lam2) * ex_v * tp;
                    Cq_st   = 0.015 * exp(-((lam_now * inv_08) ^ 2));
                    Tm_now  = half_rho_A_R * (vw * vw) * (Cq_aero + Cq_st);
                else
                    lam_now = 0.0;
                    Cp_now  = 0.0;
                    Tm_now  = 0.0;
                end

                Te_now = Kt_pmsg * i_sq;
                we_now = p_pairs * om;
                Eq_now = we_now * psi_f;

                if fsm == 1
                    ov_e   = max(0.0, om - omega_rat);
                    Te_ref = min(Te_max, max(0.0, K_opt * (om * om) + Kp_spd * ov_e + max(0.0, x_spd)));
                else
                    Te_ref = 0.0;
                end

                isq_r   = Te_ref * inv_Kt;
                vsd_now = we_now * Lq * i_sq - (Kp_id * (-i_sd) + x_id);
                vsq_now = Eq_now - we_now * Ld * i_sd - (Kp_iq * (isq_r - i_sq) + x_iq);

                P_mech_u_kW = (Tm_now * om) * 1e-3;
                if fsm == 1
                    P_raw_e_kW  = eta_conv * max(0.0, (Te_now * om) * 1e-3);
                    P_elec_u_kW = min(P_unit_kW, P_raw_e_kW);
                    P_dump_u_kW = max(0.0, P_raw_e_kW - P_elec_u_kW);
                else
                    P_elec_u_kW = 0.0;
                    P_dump_u_kW = 0.0;
                end

                t_out(log_idx)        = t_now;
                v_out_s(log_idx)      = vw;
                om_out(log_idx)       = om;
                rpm_out(log_idx)      = om * rad2rpm;
                lam_out(log_idx)      = lam_now;
                Cp_out(log_idx)       = Cp_now;
                Tm_out(log_idx)       = Tm_now;
                Te_out(log_idx)       = Te_now;
                Te_ref_out(log_idx)   = Te_ref;
                isd_out(log_idx)      = i_sd;
                isq_out(log_idx)      = i_sq;
                vsd_out(log_idx)      = vsd_now;
                vsq_out(log_idx)      = vsq_now;
                Eq_out(log_idx)       = Eq_now;
                P_mech_u_out(log_idx) = P_mech_u_kW;
                P_elec_u_out(log_idx) = P_elec_u_kW;
                P_elec_t_out(log_idx) = min(P_tot_max, N_units * P_elec_u_kW);
                P_dump_t_out(log_idx) = N_units * P_dump_u_kW;
                fsm_out(log_idx)      = fsm;
            end
        end

        if step == n_steps
            break;
        end

        % -----------------------------------------------------------------
        % Inline RK4 Integration (Zero inner function call overhead!)
        % -----------------------------------------------------------------
        vw1 = vw;
        vw2 = vw_mid_v(step + 1);
        vw4 = vw_grid(step + 2);

        % --- Stage 1 ---
        o_s = om; id_s = i_sd; iq_s = i_sq; xid_s = x_id; xiq_s = x_iq; xsp_s = x_spd;
        v_s = vw1;
        if v_s > 0.1
            lm = (o_s * R) / v_s;
            if lm <= 6.0, tp = 1.0; elseif lm >= 6.8, tp = 0.0; else tp = 0.5 * (1.0 + cos(pi_over_08 * (lm - 6.0))); end
            Tm_s = half_rho_A_R * (v_s * v_s) * (Cp_eff * (lm * inv_lam2) * exp(2.0 * (1.0 - lm * inv_lam_opt)) * tp + 0.015 * exp(-((lm * inv_08) ^ 2)));
        else
            Tm_s = 0.0;
        end
        if fsm == 1
            ove = o_s - omega_rat;
            if ove > 0.0, Tsp = Kp_spd * ove + xsp_s; dxsp1 = Ki_spd * ove;
            else Tsp = xsp_s; dxsp1 = (xsp_s > 0.0) * (Ki_spd * ove); end
            Tu = K_opt * (o_s * o_s) + max(0.0, Tsp);
            Tr = min(Te_max, max(0.0, Tu));
            if Tu > Te_max && dxsp1 > 0.0, dxsp1 = 0.0; end
            Tbr = 0.0;
        elseif fsm == 0
            Tr = 0.0; dxsp1 = -5.0 * xsp_s; Tbr = 0.35 * o_s;
        else
            Tr = 0.0; dxsp1 = -5.0 * xsp_s; Tbr = 80.0 * o_s;
        end
        we_s = p_pairs * o_s;
        eid = -id_s; eiq = Tr * inv_Kt - iq_s;
        vsd_s = we_s * Lq * iq_s - (Kp_id * eid + xid_s);
        vsq_s = we_s * psi_f - we_s * Ld * id_s - (Kp_iq * eiq + xiq_s);
        did1  = (-vsd_s - Rs * id_s + we_s * Lq * iq_s) * inv_Ld;
        diq1  = (-vsq_s - Rs * iq_s - we_s * Ld * id_s + we_s * psi_f) * inv_Lq;
        dxid1 = Ki_id * eid;
        dxiq1 = Ki_iq * eiq;
        dom1  = (Tm_s - Kt_pmsg * iq_s - B_w * o_s - Tbr) * inv_J;

        % --- Stage 2 ---
        o_s = max(0.0, om + half_dt * dom1);
        id_s = i_sd + half_dt * did1;
        iq_s = max(0.0, i_sq + half_dt * diq1);
        xid_s = x_id + half_dt * dxid1;
        xiq_s = x_iq + half_dt * dxiq1;
        xsp_s = max(0.0, x_spd + half_dt * dxsp1);
        v_s = vw2;
        if v_s > 0.1
            lm = (o_s * R) / v_s;
            if lm <= 6.0, tp = 1.0; elseif lm >= 6.8, tp = 0.0; else tp = 0.5 * (1.0 + cos(pi_over_08 * (lm - 6.0))); end
            Tm_s = half_rho_A_R * (v_s * v_s) * (Cp_eff * (lm * inv_lam2) * exp(2.0 * (1.0 - lm * inv_lam_opt)) * tp + 0.015 * exp(-((lm * inv_08) ^ 2)));
        else
            Tm_s = 0.0;
        end
        if fsm == 1
            ove = o_s - omega_rat;
            if ove > 0.0, Tsp = Kp_spd * ove + xsp_s; dxsp2 = Ki_spd * ove;
            else Tsp = xsp_s; dxsp2 = (xsp_s > 0.0) * (Ki_spd * ove); end
            Tu = K_opt * (o_s * o_s) + max(0.0, Tsp);
            Tr = min(Te_max, max(0.0, Tu));
            if Tu > Te_max && dxsp2 > 0.0, dxsp2 = 0.0; end
            Tbr = 0.0;
        elseif fsm == 0
            Tr = 0.0; dxsp2 = -5.0 * xsp_s; Tbr = 0.35 * o_s;
        else
            Tr = 0.0; dxsp2 = -5.0 * xsp_s; Tbr = 80.0 * o_s;
        end
        we_s = p_pairs * o_s;
        eid = -id_s; eiq = Tr * inv_Kt - iq_s;
        vsd_s = we_s * Lq * iq_s - (Kp_id * eid + xid_s);
        vsq_s = we_s * psi_f - we_s * Ld * id_s - (Kp_iq * eiq + xiq_s);
        did2  = (-vsd_s - Rs * id_s + we_s * Lq * iq_s) * inv_Ld;
        diq2  = (-vsq_s - Rs * iq_s - we_s * Ld * id_s + we_s * psi_f) * inv_Lq;
        dxid2 = Ki_id * eid;
        dxiq2 = Ki_iq * eiq;
        dom2  = (Tm_s - Kt_pmsg * iq_s - B_w * o_s - Tbr) * inv_J;

        % --- Stage 3 ---
        o_s = max(0.0, om + half_dt * dom2);
        id_s = i_sd + half_dt * did2;
        iq_s = max(0.0, i_sq + half_dt * diq2);
        xid_s = x_id + half_dt * dxid2;
        xiq_s = x_iq + half_dt * dxiq2;
        xsp_s = max(0.0, x_spd + half_dt * dxsp2);
        v_s = vw2;
        if v_s > 0.1
            lm = (o_s * R) / v_s;
            if lm <= 6.0, tp = 1.0; elseif lm >= 6.8, tp = 0.0; else tp = 0.5 * (1.0 + cos(pi_over_08 * (lm - 6.0))); end
            Tm_s = half_rho_A_R * (v_s * v_s) * (Cp_eff * (lm * inv_lam2) * exp(2.0 * (1.0 - lm * inv_lam_opt)) * tp + 0.015 * exp(-((lm * inv_08) ^ 2)));
        else
            Tm_s = 0.0;
        end
        if fsm == 1
            ove = o_s - omega_rat;
            if ove > 0.0, Tsp = Kp_spd * ove + xsp_s; dxsp3 = Ki_spd * ove;
            else Tsp = xsp_s; dxsp3 = (xsp_s > 0.0) * (Ki_spd * ove); end
            Tu = K_opt * (o_s * o_s) + max(0.0, Tsp);
            Tr = min(Te_max, max(0.0, Tu));
            if Tu > Te_max && dxsp3 > 0.0, dxsp3 = 0.0; end
            Tbr = 0.0;
        elseif fsm == 0
            Tr = 0.0; dxsp3 = -5.0 * xsp_s; Tbr = 0.35 * o_s;
        else
            Tr = 0.0; dxsp3 = -5.0 * xsp_s; Tbr = 80.0 * o_s;
        end
        we_s = p_pairs * o_s;
        eid = -id_s; eiq = Tr * inv_Kt - iq_s;
        vsd_s = we_s * Lq * iq_s - (Kp_id * eid + xid_s);
        vsq_s = we_s * psi_f - we_s * Ld * id_s - (Kp_iq * eiq + xiq_s);
        did3  = (-vsd_s - Rs * id_s + we_s * Lq * iq_s) * inv_Ld;
        diq3  = (-vsq_s - Rs * iq_s - we_s * Ld * id_s + we_s * psi_f) * inv_Lq;
        dxid3 = Ki_id * eid;
        dxiq3 = Ki_iq * eiq;
        dom3  = (Tm_s - Kt_pmsg * iq_s - B_w * o_s - Tbr) * inv_J;

        % --- Stage 4 ---
        o_s = max(0.0, om + dt * dom3);
        id_s = i_sd + dt * did3;
        iq_s = max(0.0, i_sq + dt * diq3);
        xid_s = x_id + dt * dxid3;
        xiq_s = x_iq + dt * dxiq3;
        xsp_s = max(0.0, x_spd + dt * dxsp3);
        v_s = vw4;
        if v_s > 0.1
            lm = (o_s * R) / v_s;
            if lm <= 6.0, tp = 1.0; elseif lm >= 6.8, tp = 0.0; else tp = 0.5 * (1.0 + cos(pi_over_08 * (lm - 6.0))); end
            Tm_s = half_rho_A_R * (v_s * v_s) * (Cp_eff * (lm * inv_lam2) * exp(2.0 * (1.0 - lm * inv_lam_opt)) * tp + 0.015 * exp(-((lm * inv_08) ^ 2)));
        else
            Tm_s = 0.0;
        end
        if fsm == 1
            ove = o_s - omega_rat;
            if ove > 0.0, Tsp = Kp_spd * ove + xsp_s; dxsp4 = Ki_spd * ove;
            else Tsp = xsp_s; dxsp4 = (xsp_s > 0.0) * (Ki_spd * ove); end
            Tu = K_opt * (o_s * o_s) + max(0.0, Tsp);
            Tr = min(Te_max, max(0.0, Tu));
            if Tu > Te_max && dxsp4 > 0.0, dxsp4 = 0.0; end
            Tbr = 0.0;
        elseif fsm == 0
            Tr = 0.0; dxsp4 = -5.0 * xsp_s; Tbr = 0.35 * o_s;
        else
            Tr = 0.0; dxsp4 = -5.0 * xsp_s; Tbr = 80.0 * o_s;
        end
        we_s = p_pairs * o_s;
        eid = -id_s; eiq = Tr * inv_Kt - iq_s;
        vsd_s = we_s * Lq * iq_s - (Kp_id * eid + xid_s);
        vsq_s = we_s * psi_f - we_s * Ld * id_s - (Kp_iq * eiq + xiq_s);
        did4  = (-vsd_s - Rs * id_s + we_s * Lq * iq_s) * inv_Ld;
        diq4  = (-vsq_s - Rs * iq_s - we_s * Ld * id_s + we_s * psi_f) * inv_Lq;
        dxid4 = Ki_id * eid;
        dxiq4 = Ki_iq * eiq;
        dom4  = (Tm_s - Kt_pmsg * iq_s - B_w * o_s - Tbr) * inv_J;

        % --- RK4 State Update ---
        om    = max(0.0, om + sixth_dt * (dom1 + 2.0 * dom2 + 2.0 * dom3 + dom4));
        i_sd  = i_sd + sixth_dt * (did1 + 2.0 * did2 + 2.0 * did3 + did4);
        i_sq  = max(0.0, i_sq + sixth_dt * (diq1 + 2.0 * diq2 + 2.0 * diq3 + diq4));
        x_id  = x_id + sixth_dt * (dxid1 + 2.0 * dxid2 + 2.0 * dxid3 + dxid4);
        x_iq  = x_iq + sixth_dt * (dxiq1 + 2.0 * dxiq2 + 2.0 * dxiq3 + dxiq4);
        x_spd = max(0.0, min(Te_max, x_spd + sixth_dt * (dxsp1 + 2.0 * dxsp2 + 2.0 * dxsp3 + dxsp4)));
    end

    % Trim logged arrays
    t_out        = t_out(1:log_idx);
    v_out_s      = v_out_s(1:log_idx);
    om_out       = om_out(1:log_idx);
    rpm_out      = rpm_out(1:log_idx);
    lam_out      = lam_out(1:log_idx);
    Cp_out       = Cp_out(1:log_idx);
    Tm_out       = Tm_out(1:log_idx);
    Te_out       = Te_out(1:log_idx);
    Te_ref_out   = Te_ref_out(1:log_idx);
    isd_out      = isd_out(1:log_idx);
    isq_out      = isq_out(1:log_idx);
    vsd_out      = vsd_out(1:log_idx);
    vsq_out      = vsq_out(1:log_idx);
    Eq_out       = Eq_out(1:log_idx);
    P_mech_u_out = P_mech_u_out(1:log_idx);
    P_elec_u_out = P_elec_u_out(1:log_idx);
    P_elec_t_out = P_elec_t_out(1:log_idx);
    P_dump_t_out = P_dump_t_out(1:log_idx);
    fsm_out      = fsm_out(1:log_idx);

    % Summary metrics
    online_mask = (fsm_out == 1);
    mppt_zone   = online_mask & (v_out_s >= 4.0) & (v_out_s <= 9.0) & (t_out >= 17.0) & (t_out <= 20.5);
    if ~any(mppt_zone)
        mppt_zone = online_mask & (v_out_s >= 4.0) & (v_out_s <= 9.5);
    end

    metrics = struct();
    metrics.scenario              = scenario;
    metrics.n_fsm_transitions     = n_transitions;
    metrics.transition_times_s    = trans_times;
    metrics.transition_from       = trans_from;
    metrics.transition_to         = trans_to;
    metrics.max_P_elec_unit_kW    = max(P_elec_u_out);
    metrics.max_P_elec_total_kW   = max(P_elec_t_out);
    metrics.max_P_dump_total_kW   = max(P_dump_t_out);
    metrics.max_omega_rads        = max(om_out);
    metrics.max_rpm               = max(rpm_out);
    metrics.omega_rated_rads      = omega_rat;
    metrics.max_abs_isd_A         = max(abs(isd_out));
    metrics.max_isq_A             = max(isq_out);
    if any(mppt_zone)
        metrics.mppt_lambda_mean  = mean(lam_out(mppt_zone));
        metrics.mppt_Cp_mean      = mean(Cp_out(mppt_zone));
        metrics.mppt_P_6ms_tot_kW = mean(P_elec_t_out(mppt_zone));
    else
        metrics.mppt_lambda_mean  = NaN;
        metrics.mppt_Cp_mean      = NaN;
        metrics.mppt_P_6ms_tot_kW = NaN;
    end
    metrics.final_fsm_state       = fsm_out(end);
    metrics.final_P_elec_total_kW = P_elec_t_out(end);
    metrics.energy_delivered_Wh   = trapz(t_out, P_elec_t_out) * 1000.0 / 3600.0;

    power_capped_ok  = (metrics.max_P_elec_total_kW <= P_tot_max + 1e-6);
    isd_zero_ok      = (metrics.max_abs_isd_A < 1e-3);
    overspeed_ok     = (metrics.max_omega_rads <= 1.12 * omega_rat);
    if strcmpi(scenario, 'T03') || strcmpi(scenario, 'T03_gust12')
        hyst_ok = (n_transitions == 2) && (fsm_out(1) == 0) && (fsm_out(end) == 0) && (P_elec_t_out(end) == 0.0);
        tsr_ok  = ~isnan(metrics.mppt_lambda_mean) && (abs(metrics.mppt_lambda_mean - lam_opt) < 0.15);
        metrics.pass = power_capped_ok && isd_zero_ok && overspeed_ok && hyst_ok && tsr_ok;
    else
        metrics.pass = power_capped_ok && isd_zero_ok && overspeed_ok;
    end

    sim = struct();
    sim.scenario          = scenario;
    sim.t_s               = t_out;
    sim.v_wind_ms         = v_out_s;
    sim.omega_m_rads      = om_out;
    sim.rpm               = rpm_out;
    sim.lambda            = lam_out;
    sim.Cp                = Cp_out;
    sim.T_mech_Nm         = Tm_out;
    sim.T_elec_Nm         = Te_out;
    sim.T_elec_ref_Nm     = Te_ref_out;
    sim.i_sd_A            = isd_out;
    sim.i_sq_A            = isq_out;
    sim.v_sd_V            = vsd_out;
    sim.v_sq_V            = vsq_out;
    sim.E_q_V             = Eq_out;
    sim.P_mech_unit_kW    = P_mech_u_out;
    sim.P_elec_unit_kW    = P_elec_u_out;
    sim.P_elec_total_kW   = P_elec_t_out;
    sim.P_dump_total_kW   = P_dump_t_out;
    sim.fsm_state         = fsm_out;
    sim.metrics           = metrics;
end

% =========================================================================
% LOCAL HELPER FUNCTIONS
% =========================================================================

function v_vec = eval_wind_vec(v_fn, t_vec)
% Evaluate user or built-in wind profile safely (vectorized if supported).
    try
        v_vec = v_fn(t_vec);
        if numel(v_vec) == numel(t_vec)
            v_vec = v_vec(:);
            return;
        end
    catch
        % Fall back to scalar evaluation for non-vectorized custom handles
    end
    n = numel(t_vec);
    v_vec = zeros(n, 1);
    for k = 1:n
        v_vec(k) = v_fn(t_vec(k));
    end
end

function [v_fn, t_end, omega_init, fsm_init] = build_wind_scenario(scenario, opts, w)
    if strcmpi(scenario, 'T03')
        t_end      = get_opt(opts, 't_end_s', 44.0);
        omega_init = get_opt(opts, 'omega_init', 0.0);
        fsm_init   = 0;
        v_fn       = @(t) wind_profile_t03_vec(t, 11.5);

    elseif strcmpi(scenario, 'T03_gust12')
        t_end      = get_opt(opts, 't_end_s', 44.0);
        omega_init = get_opt(opts, 'omega_init', 0.0);
        fsm_init   = 0;
        v_fn       = @(t) wind_profile_t03_vec(t, 12.5);

    elseif strcmpi(scenario, 'T02_mod4')
        t_end      = get_opt(opts, 't_end_s', 30.0);
        om0_def    = w.lambda_opt_vawt * 3.68 / w.R_rotor_m;
        omega_init = get_opt(opts, 'omega_init', om0_def);
        fsm_init   = 1;
        v_fn       = @(t) wind_profile_mod4_vec(t);

    elseif strcmpi(scenario, 'custom')
        t_end      = get_opt(opts, 't_end_s', 30.0);
        v_fn       = get_opt(opts, 'v_wind_fn', @(t) 6.0 + 0.0 * t);
        v0         = v_fn(0.0);
        if v0 >= w.v_cut_in_start
            fsm_init   = 1;
            omega_init = get_opt(opts, 'omega_init', w.lambda_opt_vawt * v0 / w.R_rotor_m);
        else
            fsm_init   = 0;
            omega_init = get_opt(opts, 'omega_init', 0.0);
        end
    else
        error('wind_pmsg_mppt_ode:UnknownScenario', 'Unknown scenario: %s', scenario);
    end
end

function vw = wind_profile_t03_vec(t, v_gust_peak)
% Vectorized T03 urban wind ramp/gust profile:
%   0-4 s:   2.0 m/s (standby OFF)
%   4-10 s:  2.5 +/- 0.12 m/s oscillation (chatter immunity while OFF)
%   10-13 s: ramp 2.5 -> 6.0 m/s (clean cut-in at 2.70 m/s)
%   13-21 s: hold 6.0 m/s (MPPT tracking at lambda_opt = 3.20)
%   21-24 s: ramp 6.0 -> v_gust_peak (11.5 or 12.5 m/s)
%   24-30 s: hold v_gust_peak (overspeed & rated power limiting)
%   30-33 s: ramp v_gust_peak -> 2.5 m/s
%   33-38 s: 2.5 +/- 0.12 m/s oscillation (chatter immunity while ON)
%   38-40 s: ramp 2.5 -> 2.1 m/s (clean cut-out at 2.30 m/s)
%   40-44 s: hold 2.1 m/s (cleanly OFF)

    vw = 2.10 * ones(size(t));
    m = t < 4.0;
    vw(m) = 2.0;
    m = (t >= 4.0) & (t < 10.0);
    vw(m) = 2.50 + 0.12 * sin(2.0 * pi * (t(m) - 4.0) / 2.0);
    m = (t >= 10.0) & (t < 13.0);
    vw(m) = 2.50 + (6.0 - 2.50) * ((t(m) - 10.0) / 3.0);
    m = (t >= 13.0) & (t < 21.0);
    vw(m) = 6.0;
    m = (t >= 21.0) & (t < 24.0);
    vw(m) = 6.0 + (v_gust_peak - 6.0) * ((t(m) - 21.0) / 3.0);
    m = (t >= 24.0) & (t < 30.0);
    vw(m) = v_gust_peak;
    m = (t >= 30.0) & (t < 33.0);
    vw(m) = v_gust_peak - (v_gust_peak - 2.50) * ((t(m) - 30.0) / 3.0);
    m = (t >= 33.0) & (t < 38.0);
    vw(m) = 2.50 + 0.12 * sin(2.0 * pi * (t(m) - 33.0) / 1.8);
    m = (t >= 38.0) & (t < 40.0);
    vw(m) = 2.50 - (2.50 - 2.10) * ((t(m) - 38.0) / 2.0);
end

function vw = wind_profile_mod4_vec(t)
% Vectorized Module 4 Report T02 profile: 3.68 -> 8.5 -> 12.0 -> 2.2 m/s
    vw = 2.2 * ones(size(t));
    m = t < 4.0;
    vw(m) = 3.68;
    m = (t >= 4.0) & (t < 7.0);
    vw(m) = 3.68 + (8.5 - 3.68) * ((t(m) - 4.0) / 3.0);
    m = (t >= 7.0) & (t < 13.0);
    vw(m) = 8.5;
    m = (t >= 13.0) & (t < 16.0);
    vw(m) = 8.5 + (12.0 - 8.5) * ((t(m) - 13.0) / 3.0);
    m = (t >= 16.0) & (t < 22.0);
    vw(m) = 12.0;
    m = (t >= 22.0) & (t < 26.0);
    vw(m) = 12.0 - (12.0 - 2.2) * ((t(m) - 22.0) / 4.0);
end

function val = get_opt(s, field_name, default_val)
    if isstruct(s) && isfield(s, field_name) && ~isempty(s.(field_name))
        val = s.(field_name);
    else
        val = default_val;
    end
end
