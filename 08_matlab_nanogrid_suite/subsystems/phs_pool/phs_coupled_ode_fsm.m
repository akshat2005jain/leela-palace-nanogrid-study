function sim = phs_coupled_ode_fsm(params, opts)
% PHS_COUPLED_ODE_FSM Coupled Rooftop Swimming-Pool & B3 Basement Sump
% hydraulic-electrical continuity ODE, variable static head, dynamic
% Colebrook-White head loss, rigid-water-column momentum, 15 s VFD soft-ramp
% Joukowsky water-hammer surge comparison, and anti-hunting/amenity FSM.
%
% Usage:
%   sim = phs_coupled_ode_fsm()
%   sim = phs_coupled_ode_fsm(params, opts)
%
% Inputs:
%   params : struct from extend_nanogrid_params() (optional)
%   opts   : optional struct with fields:
%       .scenario   - 't05_full_cycle' (default: 155-min pump -> 5-min dwell -> PAT),
%                     't06_fsm_interlocks' (amenity lockout at 10:00 IST + rapid
%                     chatter rejection + dwell enforcement + water-hammer surge),
%                     or 'both' (runs both T05 and T06)
%       .case_name  - 'case1' (default), 'case2', or 'case3'
%       .dt_s       - hydraulic integration step [s] (default: 1.0 s)
%
% Outputs:
%   sim : struct with time-series histories (t_s, t_min, h_u_m, h_l_m,
%         V_u_m3, V_l_m3, H_static_m, H_net_m, h_loss_m, f_D, Q_m3s,
%         P_elec_kW, fsm_state, hour_ist), exact conservation & energy metrics
%         (E_pump_kWh, E_turb_kWh, RTE_pct, max_vol_err_m3), water-hammer surge
%         comparison (water_hammer struct: dH_abrupt_joukowsky_m, dH_ramped_m,
%         attenuation_pct, t_wh_s, dH_ramped_trace_m, dH_abrupt_trace_m), and
%         T06 interlock verification verdicts when scenario is 't06_fsm_interlocks'
%         or 'both'.
%
% Synchronized 100% with 04_simulink_control_ems/simulink_ems_islanding_report.md
% Section 5.1-5.4 (Eqs. 31-39, T05-T06) and verify_control_models.py.
% Compatible with MATLAB R2022b+ and GNU Octave 10.3.0 (pure .m).

    if nargin < 1 || isempty(params)
        params = extend_nanogrid_params(struct('quiet', true), true);
    end
    if nargin < 2 || isempty(opts)
        opts = struct();
    end

    scenario  = lower(strtrim(get_opt(opts, 'scenario', 't05_full_cycle')));
    case_name = lower(strtrim(get_opt(opts, 'case_name', 'case1')));
    dt_s      = double(get_opt(opts, 'dt_s', 1.0));

    hyd = phs_colebrook_hydraulics(params, case_name);
    wh  = compute_water_hammer_comparison(params, hyd);

    if strcmp(scenario, 'both')
        s_t05 = run_t05_full_cycle(params, hyd, dt_s);
        s_t05.water_hammer = wh;
        s_t06 = run_t06_fsm_interlocks(params, hyd, dt_s);
        s_t06.water_hammer = wh;

        sim = struct();
        sim.scenario     = 'both';
        sim.case_name    = case_name;
        sim.t05          = s_t05;
        sim.t06          = s_t06;
        sim.water_hammer = wh;
        sim.pass_all     = s_t05.pass_all && s_t06.pass_all && wh.pass_attenuation;
    elseif strcmp(scenario, 't06_fsm_interlocks')
        sim = run_t06_fsm_interlocks(params, hyd, dt_s);
        sim.water_hammer = wh;
        sim.pass_all     = sim.pass_all && wh.pass_attenuation;
    else
        sim = run_t05_full_cycle(params, hyd, dt_s);
        sim.water_hammer = wh;
        sim.pass_all     = sim.pass_all && wh.pass_attenuation;
    end
end

% =========================================================================
% T05: FULL PUMP -> 5-MIN DWELL -> PAT DISCHARGE COUPLED ODE CYCLE
% =========================================================================

function sim = run_t05_full_cycle(params, hyd, dt_s)
    p = params.phs;
    rho    = p.rho_water;
    g      = p.g;
    nu     = p.nu_m2s;
    eps_m  = p.epsilon_m;

    A_u    = hyd.A_pool_m2;
    A_l    = hyd.A_sump_m2;
    V_use  = hyd.V_usable_m3;
    dh_max = hyd.dh_max_m;
    if dh_max <= 1e-9
        % Case 2 (dedicated balance tank): use effective area for level tracking
        dh_max = 1.0;
        A_u    = V_use / dh_max;
    end
    H0     = hyd.H_gross_m;
    Lp     = hyd.L_pipe_m;
    Dp     = hyd.D_pipe_m;
    A_pipe = hyd.A_pipe_m2;
    K_sum  = hyd.K_minor_sum;
    Q_nom  = hyd.Q_m3s;
    eta_p  = hyd.eta_chg_em; % eta_pump * eta_motor * eta_vfd_p
    eta_t  = hyd.eta_dis_em; % eta_pat * eta_gen * eta_vfd_t

    t_dwell = p.T_min_dwell_s; % 300 s (5 min)
    t_ramp  = p.T_vfd_ramp_s;  % 15 s VFD soft-ramp

    % Lower sump dead-volume / NPSH buffer so h_l never runs dry
    V_sump_dead = max(0.0, hyd.V_sump_m3 - V_use);
    h_l_min     = V_sump_dead / A_l;
    V_tot       = V_use + V_sump_dead;

    % Initial state at 22:00 IST (amenity clear): upper pool empty (h_u=0),
    % lower sump full (V_l = V_tot)
    h_u = 0.0;
    h_l = V_tot / A_l;

    % Preallocate generously (expected ~155 min = 9300 s for Case 1)
    max_steps = ceil((2.0 * hyd.t_cycle_hr * 3600.0 + t_dwell + 4.0 * t_ramp + 60.0) / dt_s) + 10;
    t_s        = zeros(max_steps, 1);
    h_u_hist   = zeros(max_steps, 1);
    h_l_hist   = zeros(max_steps, 1);
    V_u_hist   = zeros(max_steps, 1);
    V_l_hist   = zeros(max_steps, 1);
    H_stat_h   = zeros(max_steps, 1);
    H_net_h    = zeros(max_steps, 1);
    h_loss_h   = zeros(max_steps, 1);
    f_D_hist   = zeros(max_steps, 1);
    Q_hist     = zeros(max_steps, 1);
    P_elec_h   = zeros(max_steps, 1);
    state_h    = zeros(max_steps, 1); % 0=IDLE, 1=PUMP_RAMP, 2=PUMP, 3=DWELL, 4=TURB_RAMP, 5=TURB, 6=LOCKOUT

    phase      = 1; % 1=PUMP, 2=DWELL, 3=TURB, 4=DONE
    t          = 0.0;
    t_phase    = 0.0;
    E_pump_kWh = 0.0;
    E_turb_kWh = 0.0;
    idx        = 0;

    while phase ~= 4 && idx < max_steps
        idx = idx + 1;
        H_static = H0 + (h_u - 0.5 * dh_max) * (1.0 + A_u / A_l);

        if phase == 1
            % Pumping (upper pool fills 0 -> dh_max, lower sump drains)
            ramp  = min(1.0, t_phase / t_ramp);
            q_now = Q_nom * ramp;
            [hf_i, hm_i, f_i] = dynamic_head_loss(q_now, Dp, Lp, A_pipe, K_sum, nu, eps_m, g);
            h_loss_i = hf_i + hm_i;
            H_net_i  = H_static + h_loss_i;
            P_elec_i = -(rho * g * q_now * H_net_i) / (1000.0 * eta_p);

            if ramp < 1.0
                st_code = 1; % PUMP_RAMP
            else
                st_code = 2; % PUMPING
            end

            dV = q_now * dt_s;
            dhu = dV / A_u;
            if h_u + dhu >= dh_max
                frac = (dh_max - h_u) / max(dhu, 1e-12);
                dV_act = (dh_max - h_u) * A_u;
                E_pump_kWh = E_pump_kWh + (-P_elec_i) * (dt_s * frac) / 3600.0;
                h_u = dh_max;
                h_l = h_l - dV_act / A_l;
                phase   = 2; % Enter mandatory 5-min standstill dwell (LHH triggered)
                t_phase = 0.0;
            else
                E_pump_kWh = E_pump_kWh + (-P_elec_i) * dt_s / 3600.0;
                h_u = h_u + dhu;
                h_l = h_l - dV / A_l;
                t_phase = t_phase + dt_s;
            end
            q_signed = q_now;

        elseif phase == 2
            % Mandatory 5-min standstill dwell (Q = 0)
            q_signed = 0.0;
            f_i      = 0.0;
            h_loss_i = 0.0;
            H_net_i  = H_static;
            P_elec_i = 0.0;
            st_code  = 3; % DWELL
            t_phase  = t_phase + dt_s;
            if t_phase >= t_dwell
                phase   = 3;
                t_phase = 0.0;
            end

        else
            % PAT Turbining (upper pool drains dh_max -> 0, lower sump fills)
            ramp  = min(1.0, t_phase / t_ramp);
            q_now = Q_nom * ramp;
            [hf_i, hm_i, f_i] = dynamic_head_loss(q_now, Dp, Lp, A_pipe, K_sum, nu, eps_m, g);
            h_loss_i = hf_i + hm_i;
            H_net_i  = max(0.0, H_static - h_loss_i);
            P_elec_i = (rho * g * q_now * H_net_i * eta_t) / 1000.0;

            if ramp < 1.0
                st_code = 4; % TURB_RAMP
            else
                st_code = 5; % TURBINING
            end

            dV = q_now * dt_s;
            dhu = dV / A_u;
            if h_u - dhu <= 0.0
                frac = h_u / max(dhu, 1e-12);
                dV_act = h_u * A_u;
                E_turb_kWh = E_turb_kWh + P_elec_i * (dt_s * frac) / 3600.0;
                h_u = 0.0;
                h_l = h_l + dV_act / A_l;
                phase = 4; % LLL reached -> cycle complete
            else
                E_turb_kWh = E_turb_kWh + P_elec_i * dt_s / 3600.0;
                h_u = h_u - dhu;
                h_l = h_l + dV / A_l;
                t_phase = t_phase + dt_s;
            end
            q_signed = -q_now;
        end

        t_s(idx)      = t;
        h_u_hist(idx) = h_u;
        h_l_hist(idx) = h_l;
        V_u_hist(idx) = A_u * h_u;
        V_l_hist(idx) = A_l * h_l;
        H_stat_h(idx) = H_static;
        H_net_h(idx)  = H_net_i;
        h_loss_h(idx) = h_loss_i;
        f_D_hist(idx) = f_i;
        Q_hist(idx)   = q_signed;
        P_elec_h(idx) = P_elec_i;
        state_h(idx)  = st_code;

        t = t + dt_s;
    end

    % Trim histories
    t_s      = t_s(1:idx);
    h_u_hist = h_u_hist(1:idx);
    h_l_hist = h_l_hist(1:idx);
    V_u_hist = V_u_hist(1:idx);
    V_l_hist = V_l_hist(1:idx);
    H_stat_h = H_stat_h(1:idx);
    H_net_h  = H_net_h(1:idx);
    h_loss_h = h_loss_h(1:idx);
    f_D_hist = f_D_hist(1:idx);
    Q_hist   = Q_hist(1:idx);
    P_elec_h = P_elec_h(1:idx);
    state_h  = state_h(1:idx);

    RTE_ode_pct    = (E_turb_kWh / max(E_pump_kWh, 1e-12)) * 100.0;
    vol_err        = abs((V_u_hist + V_l_hist) - V_tot);
    max_vol_err_m3 = max(vol_err);

    sim = struct();
    sim.scenario       = 't05_full_cycle';
    sim.case_name      = hyd.case_id;
    sim.t_s            = t_s;
    sim.t_min          = t_s / 60.0;
    sim.h_u_m          = h_u_hist;
    sim.h_l_m          = h_l_hist;
    sim.h_l_min_m      = h_l_min;
    sim.V_u_m3         = V_u_hist;
    sim.V_l_m3         = V_l_hist;
    sim.V_tot_m3       = V_tot;
    sim.H_static_m     = H_stat_h;
    sim.H_net_m        = H_net_h;
    sim.h_loss_m       = h_loss_h;
    sim.f_D            = f_D_hist;
    sim.Q_m3s          = Q_hist;
    sim.P_elec_kW      = P_elec_h;
    sim.fsm_state      = state_h;
    sim.hour_ist       = mod(22.0 + t_s / 3600.0, 24.0);

    sim.E_pump_kWh     = E_pump_kWh;
    sim.E_turb_kWh     = E_turb_kWh;
    sim.RTE_pct        = RTE_ode_pct;
    sim.RTE_ref_pct    = hyd.RTE_pct;
    sim.E_out_ref_kWh  = hyd.E_out_kWh;
    sim.total_time_min = t_s(end) / 60.0;
    sim.max_vol_err_m3 = max_vol_err_m3;
    sim.P_pump_steady_kW = min(P_elec_h);
    sim.P_turb_steady_kW = max(P_elec_h);

    sim.vol_conserved = (max_vol_err_m3 < 1e-9);
    sim.rte_match     = (abs(RTE_ode_pct - hyd.RTE_pct) < 0.25);
    sim.e_out_match   = (abs(E_turb_kWh - hyd.E_out_kWh) < 0.05);
    sim.pass_all      = sim.vol_conserved && sim.rte_match && sim.e_out_match;
end

% =========================================================================
% T06: AMENITY LOCKOUT (10:00 IST) + ANTI-HUNTING CHATTER + DWELL FSM TEST
% =========================================================================

function sim = run_t06_fsm_interlocks(params, hyd, dt_s)
% Deterministic 3-stage interlock test:
%   Stage A (0..300 s, hour=10:00 IST): Guest swim lockout rejects PUMP & TURB commands.
%   Stage B (300..1260 s, hour=22:00 IST): PUMP starts; rapid alternating chatter
%            commands during first 900 s are rejected by T_min_run_s = 900 s!
%   Stage C (1260..1900 s, hour=22:16 IST): Reversal command to TURB enforces
%            mandatory T_min_dwell_s = 300 s standstill (Q=0) before 15 s VFD ramp
%            into PAT generation!

    p = params.phs;
    rho    = p.rho_water;
    g      = p.g;
    nu     = p.nu_m2s;
    eps_m  = p.epsilon_m;

    A_u    = hyd.A_pool_m2;
    A_l    = hyd.A_sump_m2;
    V_use  = hyd.V_usable_m3;
    dh_max = max(hyd.dh_max_m, 1e-3);
    H0     = hyd.H_gross_m;
    Lp     = hyd.L_pipe_m;
    Dp     = hyd.D_pipe_m;
    A_pipe = hyd.A_pipe_m2;
    K_sum  = hyd.K_minor_sum;
    Q_nom  = hyd.Q_m3s;
    eta_p  = hyd.eta_chg_em;
    eta_t  = hyd.eta_dis_em;

    T_min_run   = p.T_min_run_s;   % 900 s
    T_min_dwell = p.T_min_dwell_s; % 300 s
    T_ramp      = p.T_vfd_ramp_s;  % 15 s
    lock_start  = p.lockout_start_hr; % 6
    lock_end    = p.lockout_end_hr;   % 21

    V_sump_dead = max(0.0, hyd.V_sump_m3 - V_use);
    V_tot       = V_use + V_sump_dead;

    % Start mid-level (h_u = 0.15 m) so both PUMP and TURB are hydraulically feasible
    h_u = 0.15;
    h_l = (V_tot - A_u * h_u) / A_l;

    t_total = 1900.0;
    n_steps = round(t_total / dt_s) + 1;

    t_s       = (0:(n_steps - 1))' * dt_s;
    hour_ist  = zeros(n_steps, 1);
    cmd_hist  = zeros(n_steps, 1); % +1=PUMP cmd, -1=TURB cmd, 0=IDLE cmd
    fsm_state = zeros(n_steps, 1); % 0=IDLE, 2=PUMP, 3=DWELL, 5=TURB, 6=LOCKOUT
    Q_hist    = zeros(n_steps, 1);
    P_elec_h  = zeros(n_steps, 1);
    h_u_hist  = zeros(n_steps, 1);
    h_l_hist  = zeros(n_steps, 1);
    V_u_hist  = zeros(n_steps, 1);
    V_l_hist  = zeros(n_steps, 1);
    H_stat_h  = zeros(n_steps, 1);
    H_net_h   = zeros(n_steps, 1);
    h_loss_h  = zeros(n_steps, 1);
    f_D_hist  = zeros(n_steps, 1);

    % FSM internal timers & state
    state       = 0; % 0=IDLE, 2=PUMP, 3=DWELL, 5=TURB, 6=LOCKOUT
    t_in_state  = 0.0;
    dwell_rem   = 0.0;
    q_cur       = 0.0;
    chatter_rejected_count = 0;

    for k = 1:n_steps
        t = t_s(k);

        % Deterministic T06 command & hour schedule
        if t < 300.0
            hr_now = 10; % 10:00 IST -> inside 06:00-21:59 amenity lockout!
            if t < 150.0
                cmd = 1;  % Attempt PUMP during swim hours
            else
                cmd = -1; % Attempt TURB during swim hours
            end
        elseif t < 1260.0
            hr_now = 22; % 22:00 IST -> overnight clear
            if t < 600.0
                cmd = 1; % Start PUMP at t=300 s
            else
                % Rapid 60-second chatter attempts (-1 / 0 / -1) while T_min_run < 900 s!
                if mod(floor((t - 600.0) / 60.0), 2) == 0
                    cmd = -1;
                else
                    cmd = 0;
                end
            end
        else
            hr_now = 22; % t >= 1260 s (pump has run > 900 s): request immediate reversal to TURB
            cmd = -1;
        end

        hour_ist(k) = hr_now;
        cmd_hist(k) = cmd;

        is_locked = (hr_now >= lock_start) && (hr_now <= lock_end);
        lhh_hit   = (h_u >= dh_max - 1e-9);
        lll_hit   = (h_u <= 1e-9);

        % --- FSM Transition Logic ---
        if is_locked
            state      = 6; % LOCKOUT
            t_in_state = t_in_state + dt_s;
            dwell_rem  = max(0.0, dwell_rem - dt_s);
            q_target   = 0.0;
        else
            if state == 6
                state = 0;
                t_in_state = 0.0;
            end

            if state == 0 % IDLE
                if cmd == 1 && ~lhh_hit && dwell_rem <= 0.0
                    state      = 2;
                    t_in_state = 0.0;
                elseif cmd == -1 && ~lll_hit && dwell_rem <= 0.0
                    state      = 5;
                    t_in_state = 0.0;
                else
                    t_in_state = t_in_state + dt_s;
                end

            elseif state == 2 % PUMPING
                if lhh_hit
                    % Hard safety interlock overrides T_min_run
                    state      = 3; % Mandatory dwell
                    dwell_rem  = T_min_dwell;
                    t_in_state = 0.0;
                elseif cmd ~= 1
                    if t_in_state < T_min_run
                        % Reject premature chatter! Hold PUMPING until T_min_run met
                        chatter_rejected_count = chatter_rejected_count + 1;
                        t_in_state = t_in_state + dt_s;
                    else
                        % T_min_run satisfied: enter mandatory standstill dwell
                        state      = 3;
                        dwell_rem  = T_min_dwell;
                        t_in_state = 0.0;
                    end
                else
                    t_in_state = t_in_state + dt_s;
                end

            elseif state == 3 % DWELL (mandatory 300 s standstill)
                dwell_rem  = max(0.0, dwell_rem - dt_s);
                t_in_state = t_in_state + dt_s;
                if dwell_rem <= 1e-9
                    if cmd == -1 && ~lll_hit
                        state      = 5;
                        t_in_state = 0.0;
                    elseif cmd == 1 && ~lhh_hit
                        state      = 2;
                        t_in_state = 0.0;
                    else
                        state      = 0;
                        t_in_state = 0.0;
                    end
                end

            elseif state == 5 % TURBINING
                if lll_hit
                    state      = 3;
                    dwell_rem  = T_min_dwell;
                    t_in_state = 0.0;
                elseif cmd ~= -1
                    if t_in_state < T_min_run
                        chatter_rejected_count = chatter_rejected_count + 1;
                        t_in_state = t_in_state + dt_s;
                    else
                        state      = 3;
                        dwell_rem  = T_min_dwell;
                        t_in_state = 0.0;
                    end
                else
                    t_in_state = t_in_state + dt_s;
                end
            end

            % Flow target from active FSM state
            if state == 2
                q_target = Q_nom;
            elseif state == 5
                q_target = -Q_nom;
            else
                q_target = 0.0;
            end
        end

        % 15 s VFD soft-ramp rate limiter on flow Q
        dq_max = (Q_nom / T_ramp) * dt_s;
        dq     = max(-dq_max, min(dq_max, q_target - q_cur));
        q_cur  = q_cur + dq;

        % Coupled continuity & dynamic Colebrook-White head loss
        H_static = H0 + (h_u - 0.5 * dh_max) * (1.0 + A_u / A_l);
        [hf_i, hm_i, f_i] = dynamic_head_loss(abs(q_cur), Dp, Lp, A_pipe, K_sum, nu, eps_m, g);
        h_loss_i = hf_i + hm_i;

        if q_cur > 1e-9
            H_net_i  = H_static + h_loss_i;
            P_elec_i = -(rho * g * q_cur * H_net_i) / (1000.0 * eta_p);
            dV       = min(q_cur * dt_s, (dh_max - h_u) * A_u);
            h_u      = h_u + dV / A_u;
            h_l      = h_l - dV / A_l;
        elseif q_cur < -1e-9
            H_net_i  = max(0.0, H_static - h_loss_i);
            P_elec_i = (rho * g * abs(q_cur) * H_net_i * eta_t) / 1000.0;
            dV       = min(abs(q_cur) * dt_s, h_u * A_u);
            h_u      = h_u - dV / A_u;
            h_l      = h_l + dV / A_l;
        else
            H_net_i  = H_static;
            P_elec_i = 0.0;
        end

        fsm_state(k) = state;
        Q_hist(k)    = q_cur;
        P_elec_h(k)  = P_elec_i;
        h_u_hist(k)  = h_u;
        h_l_hist(k)  = h_l;
        V_u_hist(k)  = A_u * h_u;
        V_l_hist(k)  = A_l * h_l;
        H_stat_h(k)  = H_static;
        H_net_h(k)   = H_net_i;
        h_loss_h(k)  = h_loss_i;
        f_D_hist(k)  = f_i;
    end

    % Verify all T06 quantitative interlock criteria
    mask_lockout = (t_s < 300.0);
    amenity_lockout_ok = all(abs(Q_hist(mask_lockout)) < 1e-12) && ...
                         all(abs(P_elec_h(mask_lockout)) < 1e-12) && ...
                         all(fsm_state(mask_lockout) == 6);

    % Chatter period: t in [600, 1199] s (first 900 s since t=300 s pump start)
    mask_chatter = (t_s >= 600.0) & (t_s < 1199.0);
    chatter_rejected_ok = all(fsm_state(mask_chatter) == 2) && (chatter_rejected_count > 0);

    % Dwell enforcement: time in DWELL (state==3) between PUMP and TURB
    idx_dwell = find(fsm_state == 3);
    dwell_duration_s = numel(idx_dwell) * dt_s;
    dwell_enforced_ok = (dwell_duration_s >= T_min_dwell - dt_s) && ...
                        any(fsm_state == 5) && all(abs(P_elec_h(idx_dwell(round(T_ramp/dt_s)+2:end))) < 1e-9);

    max_vol_err_m3 = max(abs((V_u_hist + V_l_hist) - V_tot));

    sim = struct();
    sim.scenario               = 't06_fsm_interlocks';
    sim.case_name              = hyd.case_id;
    sim.t_s                    = t_s;
    sim.t_min                  = t_s / 60.0;
    sim.hour_ist               = hour_ist;
    sim.cmd                    = cmd_hist;
    sim.fsm_state              = fsm_state;
    sim.Q_m3s                  = Q_hist;
    sim.P_elec_kW              = P_elec_h;
    sim.h_u_m                  = h_u_hist;
    sim.h_l_m                  = h_l_hist;
    sim.V_u_m3                 = V_u_hist;
    sim.V_l_m3                 = V_l_hist;
    sim.V_tot_m3               = V_tot;
    sim.H_static_m             = H_stat_h;
    sim.H_net_m                = H_net_h;
    sim.h_loss_m               = h_loss_h;
    sim.f_D                    = f_D_hist;
    sim.max_vol_err_m3         = max_vol_err_m3;

    sim.amenity_lockout_ok     = amenity_lockout_ok;
    sim.chatter_rejected_ok    = chatter_rejected_ok;
    sim.chatter_rejected_steps = chatter_rejected_count;
    sim.dwell_duration_s       = dwell_duration_s;
    sim.dwell_enforced_ok      = dwell_enforced_ok;
    sim.vol_conserved          = (max_vol_err_m3 < 1e-9);
    sim.pass_all               = amenity_lockout_ok && chatter_rejected_ok && ...
                                 dwell_enforced_ok && sim.vol_conserved;
end

% =========================================================================
% WATER-HAMMER RIGID-COLUMN VS JOUKOWSKY SURGE COMPARISON
% =========================================================================

function wh = compute_water_hammer_comparison(params, hyd)
% Compares instantaneous valve closure Joukowsky acoustic surge (Eq. 35):
%   dH_abrupt = (a_wave * v) / g  (~126.91 m for SS 316L riser)
% against 15 s VFD linear soft-ramp rigid-water-column deceleration head:
%   dH_ramped = (L_pipe * v) / (g * T_vfd_ramp_s) = (L_pipe/(g*A_pipe))*(dQ/dt) (~0.42 m)
    p      = params.phs;
    g      = p.g;
    a_wave = p.a_wave_ms;     % 1100.0 m/s in SS 316L
    T_ramp = p.T_vfd_ramp_s;  % 15.0 s
    Lp     = hyd.L_pipe_m;
    A_pipe = hyd.A_pipe_m2;
    v_nom  = hyd.v_ms;
    Q_nom  = hyd.Q_m3s;

    dH_abrupt  = (a_wave * v_nom) / g;
    dH_ramped  = (Lp * v_nom) / (g * T_ramp);
    I_pipe     = Lp / (g * A_pipe); % Penstock hydraulic inertance [s^2/m^2]
    atten_pct  = (1.0 - dH_ramped / max(dH_abrupt, 1e-9)) * 100.0;
    T_wave_rt  = (2.0 * Lp) / a_wave; % Elastic wave round-trip period (2L/a = 0.10 s)

    % High-resolution 25 s surge comparison trace (stop initiated at t = 2.0 s)
    dt_wh = 0.05;
    t_wh  = (0:dt_wh:25.0)';
    n_wh  = numel(t_wh);
    Q_ramped_trace   = zeros(n_wh, 1);
    dH_ramped_trace  = zeros(n_wh, 1);
    dH_abrupt_trace  = zeros(n_wh, 1);

    for k = 1:n_wh
        tk = t_wh(k);
        if tk < 2.0
            Q_ramped_trace(k)  = Q_nom;
            dH_ramped_trace(k) = 0.0;
            dH_abrupt_trace(k) = 0.0;
        elseif tk < 2.0 + T_ramp
            frac = (tk - 2.0) / T_ramp;
            Q_ramped_trace(k)  = Q_nom * (1.0 - frac);
            % Rigid-water-column momentum Eq. (35): dH = -I_pipe * (dQ/dt)
            dH_ramped_trace(k) = I_pipe * (Q_nom / T_ramp);
            % Damped elastic Joukowsky acoustic oscillation for abrupt slam
            tau = tk - 2.0;
            dH_abrupt_trace(k) = dH_abrupt * exp(-tau / 1.2) * cos(2.0 * pi * tau / max(2.0 * T_wave_rt, 0.2));
        else
            Q_ramped_trace(k)  = 0.0;
            dH_ramped_trace(k) = 0.0;
            tau = tk - 2.0;
            dH_abrupt_trace(k) = dH_abrupt * exp(-tau / 1.2) * cos(2.0 * pi * tau / max(2.0 * T_wave_rt, 0.2));
        end
    end

    wh = struct();
    wh.a_wave_ms            = a_wave;
    wh.T_vfd_ramp_s         = T_ramp;
    wh.T_wave_roundtrip_s   = T_wave_rt;
    wh.I_pipe_s2_m2         = I_pipe;
    wh.v_nom_ms             = v_nom;
    wh.dH_abrupt_joukowsky_m= dH_abrupt;
    wh.dH_ramped_m          = dH_ramped;
    wh.attenuation_pct      = atten_pct;
    wh.pass_attenuation     = (atten_pct > 99.0);
    wh.t_wh_s               = t_wh;
    wh.Q_ramped_trace_m3s   = Q_ramped_trace;
    wh.dH_ramped_trace_m    = dH_ramped_trace;
    wh.dH_abrupt_trace_m    = dH_abrupt_trace;
end

% =========================================================================
% DYNAMIC COLEBROOK-WHITE LOSS HELPER
% =========================================================================

function [h_f, h_m, f_D] = dynamic_head_loss(Q_abs, D, L_pipe, A_pipe, K_sum, nu, eps_m, g)
    if Q_abs <= 1e-12
        h_f = 0.0;
        h_m = 0.0;
        f_D = 0.0;
        return;
    end
    v  = Q_abs / A_pipe;
    Re = (v * D) / nu;
    if Re < 2300.0
        f_D = 64.0 / max(Re, 1e-6);
    else
        rr  = eps_m / D;
        f_D = 0.25 / (log10(rr / 3.7 + 5.74 / (Re ^ 0.9)) ^ 2);
        for k = 1:30
            rhs   = -2.0 * log10(rr / 3.7 + 2.51 / (Re * sqrt(f_D)));
            f_new = 1.0 / (rhs * rhs);
            if abs(f_new - f_D) < 1e-12
                f_D = f_new;
                break;
            end
            f_D = f_new;
        end
    end
    vel_head = (v ^ 2) / (2.0 * g);
    h_f      = f_D * (L_pipe / D) * vel_head;
    h_m      = K_sum * vel_head;
end

function val = get_opt(s, field, default_val)
    if isstruct(s) && isfield(s, field) && ~isempty(s.(field))
        val = s.(field);
    else
        val = default_val;
    end
end
