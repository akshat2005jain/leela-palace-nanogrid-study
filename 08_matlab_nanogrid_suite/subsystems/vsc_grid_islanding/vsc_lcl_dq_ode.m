function [sim] = vsc_lcl_dq_ode(params, opts)
% VSC_LCL_DQ_ODE Dynamic 425 kVA Interlinking VSC + Damped LCL Filter +
% 750 V DC-Link + Bumpless GFL (PQ) <-> GFM (V/f) Transfer ODE Model.
%
% Implements Phase 3 Report Section 8 (Eqs. 51-55) & Section 9.2 (T08, T11, T12):
%   - Full 3-phase LCL filter dynamics in synchronous d-q frame:
%     L1 (inverter-side), Cf + passive damping Rd, L2 (grid/load-side),
%     f_res = 1,798.82 Hz (verified inside 500 < f_res < 5000 Hz)
%   - 750 V common DC-link capacitor (C_dc = 16 mF) + braking chopper (>815 V)
%   - Inner d-q current regulator (Kp_idq, Ki_idq) with feedforward decoupling
%     and SVPWM voltage saturation (|v_inv| <= V_dc / sqrt(3))
%   - GFL outer DC-bus voltage PI loop (gfl_Kp_vdc, gfl_Ki_vdc) & Q tracking
%   - GFM outer voltage PI loop (gfm_Kp_v, gfm_Ki_v) + P-f & Q-V droop
%     (droop_mp_Hz_kW, droop_nq_V_kVAR) + BESS DC-link PI master (bess.Kp_v/Ki_v)
%   - Bumpless GFL <-> GFM transfer via continuous integrator state pre-loading
%
% Usage:
%   sim = vsc_lcl_dq_ode();                                    % Default T08 planned islanding
%   sim = vsc_lcl_dq_ode(params, struct('scenario', 'T08'));   % Planned islanding transfer
%   sim = vsc_lcl_dq_ode(params, struct('scenario', 'T11'));   % Islanded GFM Bus A 90->185 kW step
%   sim = vsc_lcl_dq_ode(params, struct('scenario', 'T12'));   % DC bus fault / PV loss ride-through
%
% Inputs:
%   params : Struct from extend_nanogrid_params() (auto-loaded if empty).
%   opts   : Optional struct:
%              .scenario     ('T08' | 'T11' | 'T12' | 'custom', default 'T08')
%              .t_end_s      (double, default 0.70 s)
%              .dt_s         (double, default 50e-6 s, 20 kHz inlined Heun/RK2 integration)
%              .decimate     (int,    default 2 -> 10 kHz output storage)
%              .t_event_s    (double, default 0.25 s)
%              .secondary_f  (logical, default false) Optional L2 frequency restoration
%              .P0_droop_kW  (double, default 0.0)    Droop nominal power offset [kW]
%              .custom_fn    (function_handle) For 'custom': fn(t) -> struct(P_pv_kW, P_w_kW,
%                             P_bat_ref_kW, P_load_crit_kW, Q_ref_kVAR, is_islanded)
%
% Outputs:
%   sim : Struct with time-series waveforms (t, i1_dq, vc_dq, i2_dq, v_pcc_dq,
%         v_abc_pcc, i_abc_vsc, V_ll_rms_V, V_pcc_pu, f_Hz, V_dc_V, P_vsc_kW,
%         Q_vsc_kVAR, P_bat_kW, P_pv_kW, P_load_kW, mode_gfm) and metrics.
%
% Compatible with MATLAB R2022b+ and GNU Octave 10.3.0 (pure .m code).

    if nargin < 1 || isempty(params)
        params = extend_nanogrid_params([], true);
    end
    if nargin < 2 || isempty(opts)
        opts = struct();
    end

    scenario    = get_opt(opts, 'scenario', 'T08');
    dt          = get_opt(opts, 'dt_s', 50e-6);
    decim       = get_opt(opts, 'decimate', 2);
    t_end_s     = get_opt(opts, 't_end_s', 0.70);
    t_event_s   = get_opt(opts, 't_event_s', 0.25);
    sec_freq    = get_opt(opts, 'secondary_f', false);
    P0_droop_kW = get_opt(opts, 'P0_droop_kW', 0.0);

    % Extract locked & extended VSC / DC-bus / Grid / BESS parameters
    V_ll_nom   = params.grid.V_ll_rms;          % 415.0 V
    V_ph_pk    = params.grid.V_ph_peak;         % 338.85 V
    f_nom      = params.grid.f_nom;             % 50.0 Hz
    w_nom      = params.grid.omega_nom;         % 314.159 rad/s
    R_grid     = params.grid.R_grid_ohm;        % 0.008 Ohm
    L_grid     = params.grid.L_grid_H;          % 85 uH
    load_pf    = params.grid.load_pf;           % 0.92
    tan_phi    = tan(acos(load_pf));

    V_dc_nom   = params.dc_bus.V_nom;           % 750.0 V
    C_dc       = params.dc_bus.C_dc_F;          % 16 mF
    V_chop_on  = params.dc_bus.V_chopper_on_V;  % 815.0 V

    I_vsc_pk   = params.vsc.I_rated_peak_A;     % 836.18 A
    I_lim_pk   = 1.25 * I_vsc_pk;               % 125% transient current limit
    eta_vsc    = params.vsc.eta_nom;            % 0.97
    inv_eta    = 1.0 / eta_vsc;
    L1         = params.vsc.L1_H;               % 99.66 uH
    inv_L1     = 1.0 / L1;
    Cf         = params.vsc.Cf_F;               % 274.92 uF
    inv_Cf     = 1.0 / Cf;
    L2         = params.vsc.L2_H;               % 39.86 uH
    Rd         = params.vsc.Rd_ohm;             % 0.10728 Ohm
    R1         = 0.5 * params.vsc.R_tot_ohm;
    R2         = 0.5 * params.vsc.R_tot_ohm;
    L2g        = L2 + L_grid;
    inv_L2g    = 1.0 / L2g;
    R2g        = R2 + R_grid;
    Kp_i       = params.vsc.Kp_idq;             % 0.73055
    Ki_i       = params.vsc.Ki_idq;             % 254.617
    Kp_vgfm    = params.vsc.gfm_Kp_v;           % 0.2073 A/V
    Ki_vgfm    = params.vsc.gfm_Ki_v;           % 52.10 A/(V*s)
    Kp_vdc_gfl = params.vsc.gfl_Kp_vdc;         % 4.524 A/V
    Ki_vdc_gfl = params.vsc.gfl_Ki_vdc;         % 426.4 A/(V*s)
    mp_Hz_kW   = params.vsc.droop_mp_Hz_kW;     % 0.5 / 425 Hz/kW
    nq_V_kVAR  = params.vsc.droop_nq_V_kVAR;    % (0.04*415)/425 V/kVAR

    Kp_bat_v   = params.bess.Kp_v;              % 6.53451 A/V
    Ki_bat_v   = params.bess.Ki_v;              % 889.580 A/(V*s)
    P_bat_lim  = params.bess.P_max_kW * 1e3;    % 200 kW continuous
    P_bat_srg  = 1.5 * P_bat_lim;               % 300 kW (1.5C 10s surge)
    inv_taub   = 1.0 / 0.0010;                  % 1.0 ms BESS Buck-Boost closed-loop lag
    inv_taupq  = 2.0 * pi * 15.0;               % 15 Hz droop measurement filter
    sqrt2_3    = sqrt(2.0 / 3.0);
    sqrt3_2    = sqrt(3.0 / 2.0);
    inv_sqrt3  = 1.0 / sqrt(3.0);
    half_sqrt3 = sqrt(3.0) / 2.0;

    is_t08 = strcmpi(scenario, 'T08');
    is_t11 = strcmpi(scenario, 'T11');
    is_t12 = strcmpi(scenario, 'T12');
    is_cus = strcmpi(scenario, 'custom') && isfield(opts, 'custom_fn') && isa(opts.custom_fn, 'function_handle');

    P_crit_nom_W = params.grid.P_load_crit_kW * 1e3; % 185.0 kW

    % Scenario-specific initial operating point
    if is_t08
        init_gfm = false;
        P_pv_0   = 95.0e3;
        P_w_0    = 1.2e3;
        P_crit_0 = P_crit_nom_W;
        P_vsc_0  = P_crit_0;
        P_bat_0  = (P_vsc_0 * inv_eta) - (P_pv_0 + P_w_0);
        Q_0      = P_crit_0 * tan_phi;
    elseif is_t11
        init_gfm = true;
        P_pv_0   = 95.0e3;
        P_w_0    = 1.2e3;
        P_crit_0 = 90.0e3;
        P_vsc_0  = P_crit_0;
        P_bat_0  = (P_vsc_0 * inv_eta) - (P_pv_0 + P_w_0);
        Q_0      = P_crit_0 * tan_phi;
    elseif is_t12
        init_gfm = true;
        P_pv_0   = 210.0e3;
        P_w_0    = 2.0e3;
        P_crit_0 = 135.0e3;
        P_vsc_0  = P_crit_0;
        P_bat_0  = (P_vsc_0 * inv_eta) - (P_pv_0 + P_w_0);
        Q_0      = P_crit_0 * tan_phi;
    else
        init_gfm = false;
        P_pv_0   = 100.0e3;
        P_w_0    = 1.5e3;
        P_crit_0 = P_crit_nom_W;
        P_vsc_0  = P_crit_0;
        P_bat_0  = (P_vsc_0 * inv_eta) - (P_pv_0 + P_w_0);
        Q_0      = P_crit_0 * tan_phi;
    end

    % Equilibrium steady-state initialization of continuous states
    if init_gfm
        f_init    = f_nom - mp_Hz_kW * (P_vsc_0 * 1e-3 - P0_droop_kW);
        V_ll_init = V_ll_nom - nq_V_kVAR * (Q_0 * 1e-3);
        vcd       = sqrt2_3 * V_ll_init;
    else
        f_init    = f_nom;
        vcd       = V_ph_pk;
    end
    w_init = 2.0 * pi * f_init;
    vcq    = 0.0;

    i2d      = (2.0 * P_vsc_0) / (3.0 * vcd);
    i2q      = -(2.0 * Q_0) / (3.0 * vcd);
    i1d      = i2d - w_init * Cf * vcq;
    i1q      = i2q + w_init * Cf * vcd;
    vnode_d0 = vcd + Rd * (i1d - i2d);
    vnode_q0 = vcq + Rd * (i1q - i2q);
    vinv_d0  = vnode_d0 + R1 * i1d - w_init * L1 * i1q;
    vinv_q0  = vnode_q0 + R1 * i1q + w_init * L1 * i1d;

    v_dc  = V_dc_nom;
    P_flt = P_vsc_0;
    Q_flt = Q_0;
    P_bat = P_bat_0;

    % Pre-loaded controller integrator states
    xI_id      = vinv_d0 - (vnode_d0 - w_init * L1 * i1q);
    xI_iq      = vinv_q0 - (vnode_q0 + w_init * L1 * i1d);
    xI_vd_gfm  = 0.0;
    xI_vq_gfm  = 0.0;
    dc_to_id_0 = (2.0 * eta_vsc * V_dc_nom) / (3.0 * V_ph_pk);
    xI_vdc_gfl = i1d / dc_to_id_0;
    xI_bat_v   = P_bat_0 / V_dc_nom;
    xI_f_sec   = 0.0;
    theta      = 0.0;

    % Preallocate decimated output arrays
    N_steps = round(t_end_s / dt);
    N_out   = floor(N_steps / decim) + 1;

    t_out       = zeros(N_out, 1);
    i1_dq_out   = zeros(N_out, 2);
    vc_dq_out   = zeros(N_out, 2);
    i2_dq_out   = zeros(N_out, 2);
    vpcc_dq_out = zeros(N_out, 2);
    v_abc_out   = zeros(N_out, 3);
    i_abc_out   = zeros(N_out, 3);
    V_ll_out    = zeros(N_out, 1);
    V_pu_out    = zeros(N_out, 1);
    f_out       = zeros(N_out, 1);
    V_dc_out    = zeros(N_out, 1);
    P_vsc_out   = zeros(N_out, 1);
    Q_vsc_out   = zeros(N_out, 1);
    P_bat_out   = zeros(N_out, 1);
    P_pv_out    = zeros(N_out, 1);
    P_load_out  = zeros(N_out, 1);
    mode_out    = zeros(N_out, 1);

    out_idx = 0;
    half_dt = 0.5 * dt;

    % Main inlined Heun (RK2) integration loop (zero subfunction overhead -> ~20x faster in Octave!)
    for step = 0:N_steps
        tk = step * dt;

        % Scenario inputs (inlined)
        if is_t08
            P_pv_W = P_pv_0; P_w_W = P_w_0; P_bat_ref_W = P_bat_0;
            P_crit_W = P_crit_0; Q_ref_VAR = Q_0;
            is_gfm = (tk >= t_event_s);
        elseif is_t11
            P_pv_W = P_pv_0; P_w_W = P_w_0; P_bat_ref_W = P_bat_0;
            if tk < t_event_s
                P_crit_W = 90.0e3;
            else
                P_crit_W = P_crit_nom_W;
            end
            Q_ref_VAR = P_crit_W * tan_phi;
            is_gfm = true;
        elseif is_t12
            if tk < t_event_s
                P_pv_W = P_pv_0; P_crit_W = P_crit_0;
            else
                P_pv_W = 0.0; P_crit_W = P_crit_nom_W;
            end
            P_w_W = P_w_0; P_bat_ref_W = P_bat_0; Q_ref_VAR = P_crit_W * tan_phi;
            is_gfm = true;
        elseif is_cus
            c = opts.custom_fn(tk);
            P_pv_W = c.P_pv_kW * 1e3; P_w_W = c.P_w_kW * 1e3;
            P_bat_ref_W = c.P_bat_ref_kW * 1e3; P_crit_W = c.P_load_crit_kW * 1e3;
            Q_ref_VAR = c.Q_ref_kVAR * 1e3; is_gfm = logical(c.is_islanded);
        else
            P_pv_W = P_pv_0; P_w_W = P_w_0; P_bat_ref_W = P_bat_0;
            P_crit_W = P_crit_0; Q_ref_VAR = Q_0; is_gfm = false;
        end

        Q_crit_VAR = P_crit_W * tan_phi;
        v_dc_safe  = max(100.0, v_dc);
        vnode_d    = vcd + Rd * (i1d - i2d);
        vnode_q    = vcq + Rd * (i1q - i2q);

        if is_gfm
            if sec_freq
                f_raw = f_nom - mp_Hz_kW * (P_flt * 1e-3 - P0_droop_kW) + xI_f_sec;
                xI_f_sec = xI_f_sec + 1.5 * (f_nom - f_raw) * dt;
            else
                xI_f_sec = 0.0;
            end
            f_now    = f_nom - mp_Hz_kW * (P_flt * 1e-3 - P0_droop_kW) + xI_f_sec;
            w_now    = 2.0 * pi * f_now;
            V_ll_ref = V_ll_nom - nq_V_kVAR * (Q_flt * 1e-3);
            vcd_ref  = sqrt2_3 * V_ll_ref;
            vcq_ref  = 0.0;
        else
            f_now    = f_nom;
            w_now    = w_nom;
            vcd_ref  = V_ph_pk;
            vcq_ref  = 0.0;
        end

        % Outer loops + bumpless integrator state pre-loading
        vcd_safe = max(vcd, 100.0);
        dc_to_id = (2.0 * eta_vsc * v_dc_safe) / (3.0 * vcd_safe);

        if ~is_gfm
            e_vdc    = v_dc_safe - V_dc_nom;
            i_dc_cmd = Kp_vdc_gfl * e_vdc + xI_vdc_gfl;
            i1d_u    = i_dc_cmd * dc_to_id;
            i1q_u    = -(2.0 * Q_ref_VAR) / (3.0 * vcd_safe) + w_now * Cf * vcd;

            i_mag = sqrt(i1d_u * i1d_u + i1q_u * i1q_u);
            if i_mag > I_lim_pk
                sc = I_lim_pk / i_mag;
                i1d_ref = i1d_u * sc;
                i1q_ref = i1q_u * sc;
            else
                i1d_ref = i1d_u;
                i1q_ref = i1q_u;
                xI_vdc_gfl = xI_vdc_gfl + Ki_vdc_gfl * e_vdc * dt;
            end

            % Bumpless pre-load for GFM outer voltage loop & BESS Vdc master
            xI_vd_gfm = i1d_ref - (i2d - w_now * Cf * vcq) - Kp_vgfm * (vcd_ref - vcd);
            xI_vq_gfm = i1q_ref - (i2q + w_now * Cf * vcd) - Kp_vgfm * (vcq_ref - vcq);
            P_bat_cmd = min(P_bat_lim, max(-P_bat_lim, P_bat_ref_W));
            xI_bat_v  = (P_bat / v_dc_safe) - Kp_bat_v * (V_dc_nom - v_dc_safe);
        else
            e_vd  = vcd_ref - vcd;
            e_vq  = vcq_ref - vcq;
            i1d_u = i2d - w_now * Cf * vcq + Kp_vgfm * e_vd + xI_vd_gfm;
            i1q_u = i2q + w_now * Cf * vcd + Kp_vgfm * e_vq + xI_vq_gfm;

            i_mag = sqrt(i1d_u * i1d_u + i1q_u * i1q_u);
            if i_mag > I_lim_pk
                sc = I_lim_pk / i_mag;
                i1d_ref = i1d_u * sc;
                i1q_ref = i1q_u * sc;
            else
                i1d_ref = i1d_u;
                i1q_ref = i1q_u;
                xI_vd_gfm = xI_vd_gfm + Ki_vgfm * e_vd * dt;
                xI_vq_gfm = xI_vq_gfm + Ki_vgfm * e_vq * dt;
            end

            % Bumpless pre-load for GFL Vdc loop
            xI_vdc_gfl = (i1d_ref / dc_to_id) - Kp_vdc_gfl * (v_dc_safe - V_dc_nom);

            % BESS holds V_dc = 750 V via Symmetrical Optimum PI
            e_vdc_bat = V_dc_nom - v_dc_safe;
            P_bat_u   = (Kp_bat_v * e_vdc_bat + xI_bat_v) * v_dc_safe;
            if abs(P_bat_u) > P_bat_srg
                P_bat_cmd = sign(P_bat_u) * P_bat_srg;
            else
                P_bat_cmd = P_bat_u;
                xI_bat_v  = xI_bat_v + Ki_bat_v * e_vdc_bat * dt;
            end
        end

        % Shared inner d-q current controller with SVPWM saturation
        e_id     = i1d_ref - i1d;
        e_iq     = i1q_ref - i1q;
        vinv_d_u = vnode_d - w_now * L1 * i1q + Kp_i * e_id + xI_id;
        vinv_q_u = vnode_q + w_now * L1 * i1d + Kp_i * e_iq + xI_iq;

        v_sv_max = v_dc_safe * inv_sqrt3;
        v_im     = sqrt(vinv_d_u * vinv_d_u + vinv_q_u * vinv_q_u);
        if v_im > v_sv_max
            sc_v   = v_sv_max / v_im;
            vinv_d = vinv_d_u * sc_v;
            vinv_q = vinv_q_u * sc_v;
        else
            vinv_d = vinv_d_u;
            vinv_q = vinv_q_u;
            xI_id  = xI_id + Ki_i * e_id * dt;
            xI_iq  = xI_iq + Ki_i * e_iq * dt;
        end

        % Stage 1 derivatives (inlined)
        S_crit = sqrt(P_crit_W * P_crit_W + Q_crit_VAR * Q_crit_VAR);
        if S_crit < 100.0
            S_crit = 100.0;
        end
        Z_mag  = (V_ll_nom * V_ll_nom) / S_crit;
        R_load = Z_mag * (P_crit_W / S_crit);
        L_load = (Z_mag * (Q_crit_VAR / S_crit)) / w_nom;
        L2L    = L2 + L_load;
        inv_L2L = 1.0 / L2L;
        R2L    = R2 + R_load;

        di1d_1 = (vinv_d - vnode_d - R1 * i1d + w_now * L1 * i1q) * inv_L1;
        di1q_1 = (vinv_q - vnode_q - R1 * i1q - w_now * L1 * i1d) * inv_L1;
        dvcd_1 = (i1d - i2d) * inv_Cf + w_now * vcq;
        dvcq_1 = (i1q - i2q) * inv_Cf - w_now * vcd;
        if ~is_gfm
            di2d_1 = (vnode_d - V_ph_pk - R2g * i2d + w_now * L2g * i2q) * inv_L2g;
            di2q_1 = (vnode_q           - R2g * i2q - w_now * L2g * i2d) * inv_L2g;
            vpcc_d = V_ph_pk + R_grid * i2d - w_now * L_grid * i2q + L_grid * di2d_1;
            vpcc_q =           R_grid * i2q + w_now * L_grid * i2d + L_grid * di2q_1;
        else
            di2d_1 = (vnode_d - R2L * i2d + w_now * L2L * i2q) * inv_L2L;
            di2q_1 = (vnode_q - R2L * i2q - w_now * L2L * i2d) * inv_L2L;
            vpcc_d = vnode_d - R2 * i2d + w_now * L2 * i2q - L2 * di2d_1;
            vpcc_q = vnode_q - R2 * i2q - w_now * L2 * i2d - L2 * di2q_1;
        end
        P_ac_1  = 1.5 * (vpcc_d * i2d + vpcc_q * i2q);
        Q_ac_1  = 1.5 * (vpcc_q * i2d - vpcc_d * i2q);
        P_inv_1 = 1.5 * (vinv_d * i1d + vinv_q * i1q);
        if P_inv_1 >= 0.0
            P_vdc_1 = P_inv_1 * inv_eta;
        else
            P_vdc_1 = P_inv_1 * eta_vsc;
        end
        if v_dc_safe > V_chop_on
            P_chop_1 = 15000.0 * (v_dc_safe - V_chop_on);
        else
            P_chop_1 = 0.0;
        end
        dvdc_1  = (P_pv_W + P_w_W + P_bat - P_vdc_1 - P_chop_1) / (C_dc * v_dc_safe);
        dPflt_1 = (P_ac_1 - P_flt) * inv_taupq;
        dQflt_1 = (Q_ac_1 - Q_flt) * inv_taupq;
        dPbat_1 = (P_bat_cmd - P_bat) * inv_taub;

        % Record decimated outputs
        if mod(step, decim) == 0
            out_idx = out_idx + 1;
            t_out(out_idx)         = tk;
            i1_dq_out(out_idx, 1)  = i1d;    i1_dq_out(out_idx, 2)  = i1q;
            vc_dq_out(out_idx, 1)  = vcd;    vc_dq_out(out_idx, 2)  = vcq;
            i2_dq_out(out_idx, 1)  = i2d;    i2_dq_out(out_idx, 2)  = i2q;
            vpcc_dq_out(out_idx,1) = vpcc_d; vpcc_dq_out(out_idx,2) = vpcc_q;

            ct = cos(theta);
            st = sin(theta);
            v_al = ct * vpcc_d - st * vpcc_q;
            v_be = st * vpcc_d + ct * vpcc_q;
            v_abc_out(out_idx, 1) = v_al;
            v_abc_out(out_idx, 2) = -0.5 * v_al + half_sqrt3 * v_be;
            v_abc_out(out_idx, 3) = -0.5 * v_al - half_sqrt3 * v_be;

            i_al = ct * i2d - st * i2q;
            i_be = st * i2d + ct * i2q;
            i_abc_out(out_idx, 1) = i_al;
            i_abc_out(out_idx, 2) = -0.5 * i_al + half_sqrt3 * i_be;
            i_abc_out(out_idx, 3) = -0.5 * i_al - half_sqrt3 * i_be;

            v_pcc_pk = sqrt(vpcc_d * vpcc_d + vpcc_q * vpcc_q);
            V_ll_out(out_idx)   = v_pcc_pk * sqrt3_2;
            V_pu_out(out_idx)   = v_pcc_pk / V_ph_pk;
            f_out(out_idx)      = f_now;
            V_dc_out(out_idx)   = v_dc_safe;
            P_vsc_out(out_idx)  = P_ac_1 * 1e-3;
            Q_vsc_out(out_idx)  = Q_ac_1 * 1e-3;
            P_bat_out(out_idx)  = P_bat * 1e-3;
            P_pv_out(out_idx)   = P_pv_W * 1e-3;
            P_load_out(out_idx) = P_crit_W * 1e-3;
            mode_out(out_idx)   = double(is_gfm);
        end

        % Stage 2 Heun predictor-corrector advance (2nd-order accurate, fast & stable)
        if step < N_steps
            p_i1d = i1d + dt * di1d_1;  p_i1q = i1q + dt * di1q_1;
            p_vcd = vcd + dt * dvcd_1;  p_vcq = vcq + dt * dvcq_1;
            p_i2d = i2d + dt * di2d_1;  p_i2q = i2q + dt * di2q_1;
            p_vdc = max(100.0, v_dc + dt * dvdc_1);
            p_Pf  = P_flt + dt * dPflt_1;
            p_Qf  = Q_flt + dt * dQflt_1;
            p_Pb  = P_bat + dt * dPbat_1;

            p_vnd = p_vcd + Rd * (p_i1d - p_i2d);
            p_vnq = p_vcq + Rd * (p_i1q - p_i2q);

            di1d_2 = (vinv_d - p_vnd - R1 * p_i1d + w_now * L1 * p_i1q) * inv_L1;
            di1q_2 = (vinv_q - p_vnq - R1 * p_i1q - w_now * L1 * p_i1d) * inv_L1;
            dvcd_2 = (p_i1d - p_i2d) * inv_Cf + w_now * p_vcq;
            dvcq_2 = (p_i1q - p_i2q) * inv_Cf - w_now * p_vcd;
            if ~is_gfm
                di2d_2 = (p_vnd - V_ph_pk - R2g * p_i2d + w_now * L2g * p_i2q) * inv_L2g;
                di2q_2 = (p_vnq           - R2g * p_i2q - w_now * L2g * p_i2d) * inv_L2g;
                p_vpd  = V_ph_pk + R_grid * p_i2d - w_now * L_grid * p_i2q + L_grid * di2d_2;
                p_vpq  =           R_grid * p_i2q + w_now * L_grid * p_i2d + L_grid * di2q_2;
            else
                di2d_2 = (p_vnd - R2L * p_i2d + w_now * L2L * p_i2q) * inv_L2L;
                di2q_2 = (p_vnq - R2L * p_i2q - w_now * L2L * p_i2d) * inv_L2L;
                p_vpd  = p_vnd - R2 * p_i2d + w_now * L2 * p_i2q - L2 * di2d_2;
                p_vpq  = p_vnq - R2 * p_i2q - w_now * L2 * p_i2d - L2 * di2q_2;
            end
            P_ac_2  = 1.5 * (p_vpd * p_i2d + p_vpq * p_i2q);
            Q_ac_2  = 1.5 * (p_vpq * p_i2d - p_vpd * p_i2q);
            P_inv_2 = 1.5 * (vinv_d * p_i1d + vinv_q * p_i1q);
            if P_inv_2 >= 0.0
                P_vdc_2 = P_inv_2 * inv_eta;
            else
                P_vdc_2 = P_inv_2 * eta_vsc;
            end
            if p_vdc > V_chop_on
                P_chop_2 = 15000.0 * (p_vdc - V_chop_on);
            else
                P_chop_2 = 0.0;
            end
            dvdc_2  = (P_pv_W + P_w_W + p_Pb - P_vdc_2 - P_chop_2) / (C_dc * p_vdc);
            dPflt_2 = (P_ac_2 - p_Pf) * inv_taupq;
            dQflt_2 = (Q_ac_2 - p_Qf) * inv_taupq;
            dPbat_2 = (P_bat_cmd - p_Pb) * inv_taub;

            i1d   = i1d   + half_dt * (di1d_1  + di1d_2);
            i1q   = i1q   + half_dt * (di1q_1  + di1q_2);
            vcd   = vcd   + half_dt * (dvcd_1  + dvcd_2);
            vcq   = vcq   + half_dt * (dvcq_1  + dvcq_2);
            i2d   = i2d   + half_dt * (di2d_1  + di2d_2);
            i2q   = i2q   + half_dt * (di2q_1  + di2q_2);
            v_dc  = v_dc  + half_dt * (dvdc_1  + dvdc_2);
            P_flt = P_flt + half_dt * (dPflt_1 + dPflt_2);
            Q_flt = Q_flt + half_dt * (dQflt_1 + dQflt_2);
            P_bat = P_bat + half_dt * (dPbat_1 + dPbat_2);
            theta = mod(theta + w_now * dt, 2.0 * pi);
        end
    end

    % Trim output buffers
    t_out       = t_out(1:out_idx);
    i1_dq_out   = i1_dq_out(1:out_idx, :);
    vc_dq_out   = vc_dq_out(1:out_idx, :);
    i2_dq_out   = i2_dq_out(1:out_idx, :);
    vpcc_dq_out = vpcc_dq_out(1:out_idx, :);
    v_abc_out   = v_abc_out(1:out_idx, :);
    i_abc_out   = i_abc_out(1:out_idx, :);
    V_ll_out    = V_ll_out(1:out_idx);
    V_pu_out    = V_pu_out(1:out_idx);
    f_out       = f_out(1:out_idx);
    V_dc_out    = V_dc_out(1:out_idx);
    P_vsc_out   = P_vsc_out(1:out_idx);
    Q_vsc_out   = Q_vsc_out(1:out_idx);
    P_bat_out   = P_bat_out(1:out_idx);
    P_pv_out    = P_pv_out(1:out_idx);
    P_load_out  = P_load_out(1:out_idx);
    mode_out    = mode_out(1:out_idx);

    % Quantitative Acceptance Metrics for T08 / T11 / T12
    idx_post = find(t_out >= t_event_s);
    idx_ss   = find(t_out >= (t_end_s - 0.15));

    m = struct();
    m.scenario            = scenario;
    m.V_ac_max_dev_pct    = 100.0 * max(abs(V_pu_out(idx_post) - 1.0));
    m.V_ac_ss_pu          = mean(V_pu_out(idx_ss));
    m.V_ll_ss_V           = mean(V_ll_out(idx_ss));
    m.f_max_dev_Hz        = max(abs(f_out(idx_post) - f_nom));
    m.f_ss_Hz             = mean(f_out(idx_ss));
    m.V_dc_min_V          = min(V_dc_out(idx_post));
    m.V_dc_max_V          = max(V_dc_out(idx_post));
    m.V_dc_ss_V           = mean(V_dc_out(idx_ss));
    m.V_dc_in_reg_band    = (m.V_dc_min_V >= params.dc_bus.V_reg_min) && ...
                            (m.V_dc_max_V <= params.dc_bus.V_reg_max);
    m.V_dc_in_droop_band  = (m.V_dc_min_V >= params.dc_bus.V_droop_min) && ...
                            (m.V_dc_max_V <= params.dc_bus.V_droop_max);
    m.V_dc_no_hw_trip     = (m.V_dc_min_V > params.dc_bus.V_trip_low) && ...
                            (m.V_dc_max_V < params.dc_bus.V_trip_high);
    m.P_vsc_ss_kW         = mean(P_vsc_out(idx_ss));
    m.P_bat_peak_kW       = max(abs(P_bat_out(idx_post)));

    out_vdc = find(abs(V_dc_out(idx_post) - V_dc_nom) > 15.0);
    if isempty(out_vdc)
        m.V_dc_settle_ms = 0.0;
    else
        m.V_dc_settle_ms = (t_out(idx_post(out_vdc(end))) - t_event_s) * 1e3;
    end

    if is_t08
        m.pass = (m.V_ac_max_dev_pct < 5.0) && (m.f_max_dev_Hz < 0.30) && m.V_dc_in_reg_band;
    elseif is_t11
        m.pass = (m.V_ac_ss_pu >= 0.95 && m.V_ac_ss_pu <= 1.05) && ...
                 (m.f_ss_Hz >= 49.5 && m.f_ss_Hz <= 50.5) && ...
                 (m.V_ac_max_dev_pct < 10.0) && m.V_dc_in_reg_band;
    elseif is_t12
        m.pass = m.V_dc_in_droop_band && m.V_dc_no_hw_trip && (m.V_dc_settle_ms < 150.0);
    else
        m.pass = m.V_dc_no_hw_trip;
    end

    sim = struct();
    sim.t          = t_out;
    sim.i1_dq      = i1_dq_out;
    sim.vc_dq      = vc_dq_out;
    sim.i2_dq      = i2_dq_out;
    sim.v_pcc_dq   = vpcc_dq_out;
    sim.v_abc_pcc  = v_abc_out;
    sim.i_abc_vsc  = i_abc_out;
    sim.V_ll_rms_V = V_ll_out;
    sim.V_pcc_pu   = V_pu_out;
    sim.f_Hz       = f_out;
    sim.V_dc_V     = V_dc_out;
    sim.P_vsc_kW   = P_vsc_out;
    sim.Q_vsc_kVAR = Q_vsc_out;
    sim.P_bat_kW   = P_bat_out;
    sim.P_pv_kW    = P_pv_out;
    sim.P_load_kW  = P_load_out;
    sim.mode_gfm   = mode_out;
    sim.metrics    = m;
end

function val = get_opt(s, field_name, default_val)
    if isstruct(s) && isfield(s, field_name) && ~isempty(s.(field_name))
        val = s.(field_name);
    else
        val = default_val;
    end
end
