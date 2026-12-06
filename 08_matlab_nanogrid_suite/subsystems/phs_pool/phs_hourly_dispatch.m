function [P_phs_net_kW, state_next, info] = phs_hourly_dispatch(P_req_kW, hour_of_day, state, params, opts)
% PHS_HOURLY_DISPATCH Single-step (hourly or arbitrary dt_hr) Pool-PHS
% dispatch module for 8,760-hour system-level EMS, techno-economic, and
% optimization engines.
%
% EXACT SYSTEM ENGINE SIGNATURE:
%   [P_phs_net_kW, state_next, info] = phs_hourly_dispatch(P_req_kW, hour_of_day, state, params, opts)
%
% Sign Convention:
%   P_req_kW     > 0 : discharge request (PAT generating to 415 V AC bus)
%   P_req_kW     < 0 : charge request (pumping water to rooftop pool)
%   P_phs_net_kW > 0 : electrical power delivered to AC bus [kW]
%   P_phs_net_kW < 0 : electrical power drawn from AC bus [kW]
%
% Inputs:
%   P_req_kW    : requested electrical power [kW]
%   hour_of_day : hour of day in [0..23] IST
%   state       : struct with .V_upper_m3, .E_stored_kWh, .soc
%                 (if empty, initialized cleanly at soc = 0.5 or opts.init_soc)
%   params      : struct from extend_nanogrid_params() (optional)
%   opts        : optional struct with fields:
%       .case_name       - 'case1' (default), 'case2', or 'case3'
%       .enforce_lockout - logical (default: true; blocks 06:00-21:59 IST,
%                          i.e. hour_of_day >= 6 && hour_of_day <= 21)
%       .dt_hr           - dispatch time step [h] (default: 1.0)
%       .init_soc        - initial SOC if state is empty (default: 0.5)
%       .rte_override    - optional RTE fraction (0..1) for sensitivity sweeps
%       .hyd             - optional precomputed struct from phs_colebrook_hydraulics()
%                          for ultra-fast 8,760-hour inner loops
%
% Outputs:
%   P_phs_net_kW : actual net electrical power at AC bus [kW] (+gen / -pump)
%   state_next   : updated struct with .V_upper_m3, .E_stored_kWh, .E_grav_kWh, .soc
%   info         : struct with .P_pump_kW, .P_turb_kW, .E_loss_kWh,
%                  .locked_out, .h_u_m, .H_net_m, .Q_m3s, .RTE_pct, .case_name
%
% Exact Conservation Guarantee:
%   Over any closed charge/discharge cycle returning to the same SOC:
%     E_out_total == E_in_total * (RTE_pct / 100)  and  sum(E_loss_kWh) == E_in - E_out
%   to machine precision (< 1e-12).
%
% Compatible with MATLAB R2022b+ and GNU Octave 10.3.0 (pure .m).

    if nargin < 4 || isempty(params)
        params = extend_nanogrid_params(struct('quiet', true), true);
    end
    if nargin < 5 || isempty(opts)
        opts = struct();
    end

    % Parse options cleanly with fast defaults
    if isfield(opts, 'case_name') && ~isempty(opts.case_name)
        cname = lower(strtrim(opts.case_name));
    else
        cname = 'case1';
    end
    if strcmp(cname, 'base')
        cname = 'case1';
    elseif strcmp(cname, 'ext')
        cname = 'case3';
    end

    if isfield(opts, 'enforce_lockout') && ~isempty(opts.enforce_lockout)
        enforce_lockout = logical(opts.enforce_lockout);
    else
        enforce_lockout = true;
    end

    if isfield(opts, 'dt_hr') && ~isempty(opts.dt_hr)
        dt_hr = double(opts.dt_hr);
    else
        dt_hr = 1.0;
    end

    if isfield(opts, 'init_soc') && ~isempty(opts.init_soc)
        init_soc = max(0.0, min(1.0, double(opts.init_soc)));
    else
        init_soc = 0.5;
    end

    % Extract hydraulic case parameters (use cached opts.hyd if caller provided it)
    if isfield(opts, 'hyd') && isstruct(opts.hyd) && isfield(opts.hyd, 'V_usable_m3')
        hyd = opts.hyd;
        V_usable  = hyd.V_usable_m3;
        dh_max    = hyd.dh_max_m;
        H_gross   = hyd.H_gross_m;
        H_pump    = hyd.H_pump;
        H_turb    = hyd.H_turb;
        E_grav_max= hyd.E_grav_kWh;
        eta_ch    = hyd.eta_ch;
        eta_dis   = hyd.eta_dis;
        P_pump_max= hyd.P_pump_elec_kW;
        P_turb_max= hyd.P_turb_elec_kW;
        Q_rated   = hyd.Q_m3s;
    else
        % Fast exact Colebrook-White evaluation directly from params.phs.cases.(cname)
        cfg   = params.phs.cases.(cname);
        rho   = params.phs.rho_water;
        g     = params.phs.g;
        nu    = params.phs.nu_m2s;
        eps_m = params.phs.epsilon_m;

        V_usable = cfg.V_usable_m3;
        dh_max   = cfg.dh_max_m;
        H_gross  = cfg.H_gross_m;
        D        = cfg.D_pipe_m;
        Lp       = cfg.L_pipe_m;
        K_sum    = cfg.K_minor_sum;
        Q_rated  = cfg.Q_m3s;

        A_pipe = pi * (D * D) / 4.0;
        v      = Q_rated / A_pipe;
        Re     = (v * D) / nu;
        rr     = eps_m / D;
        f_D    = 0.25 / (log10(rr / 3.7 + 5.74 / (Re ^ 0.9)) ^ 2);
        for kk = 1:25
            rhs   = -2.0 * log10(rr / 3.7 + 2.51 / (Re * sqrt(f_D)));
            f_new = 1.0 / (rhs * rhs);
            if abs(f_new - f_D) < 1e-12
                f_D = f_new;
                break;
            end
            f_D = f_new;
        end
        h_loss   = (f_D * (Lp / D) + K_sum) * (v * v) / (2.0 * g);
        H_turb   = H_gross - h_loss;
        H_pump   = H_gross + h_loss;

        eta_chg_em = cfg.eta_pump * cfg.eta_motor * cfg.eta_vfd_p;
        eta_dis_em = cfg.eta_pat  * cfg.eta_gen   * cfg.eta_vfd_t;
        eta_ch     = (H_gross / H_pump) * eta_chg_em;
        eta_dis    = (H_turb  / H_gross) * eta_dis_em;

        E_grav_max = (rho * g * V_usable * H_gross) / 3.6e6;
        P_turb_max = (rho * g * Q_rated * H_turb * eta_dis_em) / 1000.0;
        P_pump_max = (rho * g * Q_rated * H_pump) / (1000.0 * eta_chg_em);
    end

    % Optional RTE override for sensitivity sweeps (exact symmetric scaling as Mod 3)
    if isfield(opts, 'rte_override') && ~isempty(opts.rte_override)
        rte_cur = eta_ch * eta_dis;
        scale   = sqrt(double(opts.rte_override) / max(1e-9, rte_cur));
        eta_ch  = min(0.95, eta_ch * scale);
        eta_dis = min(0.95, eta_dis * scale);
        rho_g   = params.phs.rho_water * params.phs.g;
        P_turb_max = (rho_g * Q_rated * H_gross / 1000.0) * eta_dis;
        P_pump_max = (rho_g * Q_rated * H_gross / 1000.0) / eta_ch;
    end

    RTE_pct   = eta_ch * eta_dis * 100.0;
    E_out_max = E_grav_max * eta_dis; % Max recoverable electrical energy [kWh]

    % Initialize or unpack state
    if isempty(state) || ~isstruct(state)
        soc_now = init_soc;
        V_now   = soc_now * V_usable;
    elseif isfield(state, 'V_upper_m3') && ~isempty(state.V_upper_m3)
        V_now   = max(0.0, min(V_usable, double(state.V_upper_m3)));
        soc_now = V_now / max(V_usable, 1e-12);
    elseif isfield(state, 'soc') && ~isempty(state.soc)
        soc_now = max(0.0, min(1.0, double(state.soc)));
        V_now   = soc_now * V_usable;
    elseif isfield(state, 'E_stored_kWh') && ~isempty(state.E_stored_kWh)
        soc_now = max(0.0, min(1.0, double(state.E_stored_kWh) / max(E_out_max, 1e-12)));
        V_now   = soc_now * V_usable;
    else
        soc_now = init_soc;
        V_now   = soc_now * V_usable;
    end

    E_grav_now = soc_now * E_grav_max;

    % Check hotel swimming-pool amenity lockout (06:00-21:59 IST)
    hr_mod = mod(floor(double(hour_of_day)), 24);
    lock_start = params.phs.lockout_start_hr; % 6
    lock_end   = params.phs.lockout_end_hr;   % 21
    locked_out = enforce_lockout && (hr_mod >= lock_start) && (hr_mod <= lock_end);

    P_pump_kW    = 0.0;
    P_turb_kW    = 0.0;
    E_loss_kWh   = 0.0;
    Q_act_m3s    = 0.0;
    H_net_m      = H_gross;
    E_grav_next  = E_grav_now;

    if ~locked_out && abs(P_req_kW) > 1e-12 && dt_hr > 0.0
        if P_req_kW > 0.0
            % Discharge (PAT generating to AC bus)
            P_avail_vol_kW = (E_grav_now * eta_dis) / dt_hr;
            P_turb_kW = min([double(P_req_kW), P_turb_max, P_avail_vol_kW]);
            if P_turb_kW > 1e-12
                E_out_step  = P_turb_kW * dt_hr;
                dE_grav     = E_out_step / eta_dis;
                E_grav_next = max(0.0, E_grav_now - dE_grav);
                E_loss_kWh  = dE_grav - E_out_step;
                H_net_m     = H_turb;
                Q_act_m3s   = -(Q_rated * (P_turb_kW / max(P_turb_max, 1e-12)));
            else
                P_turb_kW = 0.0;
            end
        else
            % Charge (pumping water up to rooftop swimming pool)
            P_req_chg      = -double(P_req_kW);
            P_headroom_kW  = ((E_grav_max - E_grav_now) / eta_ch) / dt_hr;
            P_pump_kW = min([P_req_chg, P_pump_max, P_headroom_kW]);
            if P_pump_kW > 1e-12
                E_in_step   = P_pump_kW * dt_hr;
                dE_grav     = E_in_step * eta_ch;
                E_grav_next = min(E_grav_max, E_grav_now + dE_grav);
                E_loss_kWh  = E_in_step - dE_grav;
                H_net_m     = H_pump;
                Q_act_m3s   = Q_rated * (P_pump_kW / max(P_pump_max, 1e-12));
            else
                P_pump_kW = 0.0;
            end
        end
    end

    % Net AC bus power (+ generating, - pumping)
    P_phs_net_kW = P_turb_kW - P_pump_kW;

    % Updated reservoir state
    soc_next = max(0.0, min(1.0, E_grav_next / max(E_grav_max, 1e-12)));
    V_next   = soc_next * V_usable;
    if dh_max > 1e-9
        h_u_next = soc_next * dh_max;
    else
        h_u_next = 0.0;
    end

    state_next = struct();
    state_next.V_upper_m3   = V_next;
    state_next.E_stored_kWh = soc_next * E_out_max;  % Recoverable electrical energy [kWh]
    state_next.E_grav_kWh   = E_grav_next;           % Gravitational potential energy [kWh]
    state_next.soc          = soc_next;

    info = struct();
    info.P_pump_kW  = P_pump_kW;
    info.P_turb_kW  = P_turb_kW;
    info.E_loss_kWh = E_loss_kWh;
    info.locked_out = locked_out;
    info.h_u_m      = h_u_next;
    info.H_net_m    = H_net_m;
    info.Q_m3s      = Q_act_m3s;
    info.RTE_pct    = RTE_pct;
    info.case_name  = cname;
end
