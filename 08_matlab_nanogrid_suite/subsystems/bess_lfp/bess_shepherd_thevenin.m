function res = bess_shepherd_thevenin(I_profile_A, dt_s, params, opts)
% BESS_SHEPHERD_THEVENIN Tremblay-Dessaint modified Shepherd + 1-RC Thevenin
% LiFePO4 BESS electrochemical, Coulomb-counting, Arrhenius self-discharge,
% and tiered SOC protection model.
%
% Usage:
%   res = bess_shepherd_thevenin(I_profile_A, dt_s, params, opts)
%   res = bess_shepherd_thevenin()  % runs built-in verification pulse profile
%
% Inputs:
%   I_profile_A : [N x 1] battery pack current command [A]
%                 (+I = discharging, -I = charging)
%   dt_s        : scalar time step [s] (default: 1.0)
%   params      : struct from extend_nanogrid_params() (optional)
%   opts        : optional struct with fields:
%       .soc_init              - initial SOC fraction [0..1] (default: params.bess.SOC_init)
%       .T_amb_C               - scalar or [N x 1] ambient temp [deg C] (default: 25.0)
%       .mode                  - 'grid' (20% floor), 'island' (15% floor),
%                                or 'unclamped' (default: 'grid')
%       .enforce_soc_limits    - logical (default: true unless mode=='unclamped')
%       .enforce_c_rate        - logical (default: false)
%       .enforce_thermal_derate- logical (default: false)
%       .sd_model              - 'p2_10deg' (Base Paper P2 Eq. 14, default) or 'arrhenius'
%       .compute_static_curves - logical (default: true)
%
% Outputs:
%   res : struct containing time-series arrays (t_s, I_cmd_A, I_act_A,
%         i_star_A, V_bat_V, V_ocv_V, V_rc_V, P_bat_kW, SOC, C_rate,
%         soc_clamp_flag, sigma_sd_hr, E_sd_cum_kWh), scalar summaries
%         (Q_nom_Ah, E0_V, R_int_ohm, usable_total_dc_kWh, usable_grid_kWh,
%         reserve_kWh, ac_rte_pct, autonomy_ds1_hr, E_dis_kWh, E_chg_kWh,
%         E_sd_total_kWh), and static_curves (0.2C/0.5C/1.0C discharge & 0.5C charge).
%
% Synchronized 100% with 04_simulink_control_ems/verify_control_models.py,
% simulink_ems_islanding_report.md (Eqs. 23-26), and Base Paper P2 Eq. 14.
% Compatible with MATLAB R2022b+ and GNU Octave 10.3.0 (pure .m).

    if nargin < 3 || isempty(params)
        params = extend_nanogrid_params(struct('quiet', true), true);
    end
    if nargin < 4 || isempty(opts)
        opts = struct();
    end
    if nargin < 2 || isempty(dt_s)
        dt_s = 1.0;
    end
    if nargin < 1 || isempty(I_profile_A)
        % Default verification pulse: 0.5C discharge (300 s) -> rest (120 s)
        % -> 0.5C charge (300 s) -> rest (120 s)
        I_05C = 0.5 * params.bess.Q_nom_Ah;
        I_profile_A = [I_05C * ones(300, 1); zeros(120, 1); ...
                      -I_05C * ones(300, 1); zeros(120, 1)];
    end

    I_cmd = I_profile_A(:);
    N = numel(I_cmd);

    % Extract options with defaults
    soc_init = get_opt(opts, 'soc_init', params.bess.SOC_init);
    T_amb_in = get_opt(opts, 'T_amb_C', 25.0);
    mode_str = lower(strtrim(get_opt(opts, 'mode', 'grid')));
    if strcmp(mode_str, 'unclamped')
        default_enforce_soc = false;
    else
        default_enforce_soc = true;
    end
    enforce_soc_limits     = logical(get_opt(opts, 'enforce_soc_limits', default_enforce_soc));
    enforce_c_rate         = logical(get_opt(opts, 'enforce_c_rate', false));
    enforce_thermal_derate = logical(get_opt(opts, 'enforce_thermal_derate', false));
    sd_model               = lower(strtrim(get_opt(opts, 'sd_model', 'p2_10deg')));
    compute_static         = logical(get_opt(opts, 'compute_static_curves', true));

    if isscalar(T_amb_in)
        T_amb = T_amb_in * ones(N, 1);
    else
        T_amb = T_amb_in(:);
        if numel(T_amb) ~= N
            error('bess_shepherd_thevenin:SizeMismatch', ...
                  'T_amb_C must be scalar or match length of I_profile_A (%d).', N);
        end
    end

    % Locked DS3 LiFePO4 pack parameters
    b = params.bess;
    V_nom   = b.V_nom_V;
    Q_Ah    = b.Q_nom_Ah;
    E_nom   = b.E_nom_kWh;
    n_s     = b.n_s;
    E0      = b.E0_V;
    K_cap   = b.K_cap;
    K_pol   = b.K_pol;
    A_exp   = b.A;
    B_exp   = b.B;
    R_int   = b.R_int_ohm;
    R_rc    = b.R_rc;
    tau_rc  = b.tau_rc;
    tau_f   = b.tau_f;
    V_min   = b.V_min_V;
    V_max   = b.V_max_V;
    eta_chg = b.eta_chg;
    eta_dis = b.eta_dis;

    % Tiered SOC protection thresholds (Mod 4 Sec 4.4)
    if strcmp(mode_str, 'island')
        soc_floor = b.SOC_min_island; % 15% emergency islanding floor
    elseif strcmp(mode_str, 'grid')
        soc_floor = b.SOC_min_arb;    % 20% soft grid-arbitrage floor
    else
        soc_floor = 0.02;
    end
    soc_ceil = b.SOC_max;             % 90% upper ceiling

    I_chg_lim = b.C_rate_chg_max * Q_Ah;
    if strcmp(mode_str, 'island')
        I_dis_lim = b.C_rate_dis_surge * Q_Ah;
    else
        I_dis_lim = b.C_rate_dis_max * Q_Ah;
    end

    % Precompute exact exponential discrete update factors
    alpha_f  = exp(-dt_s / max(tau_f, 1e-6));
    alpha_rc = exp(-dt_s / max(tau_rc, 1e-6));
    dt_hr    = dt_s / 3600.0;

    % Allocate outputs
    t_s            = (0:(N - 1))' * dt_s;
    I_act          = zeros(N, 1);
    i_star_hist    = zeros(N, 1);
    V_bat          = zeros(N, 1);
    V_ocv          = zeros(N, 1);
    V_rc_hist      = zeros(N, 1);
    P_bat_kW       = zeros(N, 1);
    SOC            = zeros(N, 1);
    soc_clamp_flag = zeros(N, 1);
    sigma_sd_hr    = zeros(N, 1);
    E_sd_cum_kWh   = zeros(N, 1);
    derate_factor  = ones(N, 1);

    % Initialize dynamic states
    soc    = max(0.0, min(1.0, soc_init));
    i_star = 0.0;
    v_rc   = 0.0;
    E_sd_acc = 0.0;
    E_dis_kWh = 0.0;
    E_chg_kWh = 0.0;

    for k = 1:N
        % Operating cell temperature (Base Paper P2 Eq. 14)
        T_op = T_amb(k) + b.dT_int_C;

        % Self-discharge rate [1/h]
        if strcmp(sd_model, 'arrhenius')
            sig_h = b.sigma_25 * exp((b.Ea_J_mol / b.R_gas) * ...
                (1.0 / (b.T_ref_sd_C + 273.15) - 1.0 / (T_op + 273.15)));
        else
            % Base Paper P2 Eq. 14 (10-deg Arrhenius doubling rule)
            sig_h = b.sigma_r_p2 * (2.0 ^ ((T_op - b.T_r_p2_C) / 10.0));
        end
        sigma_sd_hr(k) = sig_h;

        % BMS thermal derating factor (linear 40->55 C)
        if T_op <= b.T_derate_start_C
            th_fac = 1.0;
        elseif T_op >= b.T_shutdown_C
            th_fac = 0.0;
        else
            th_fac = (b.T_shutdown_C - T_op) / (b.T_shutdown_C - b.T_derate_start_C);
        end
        derate_factor(k) = th_fac;

        i_now = I_cmd(k);
        if enforce_c_rate
            i_now = max(-I_chg_lim, min(I_dis_lim, i_now));
        end
        if enforce_thermal_derate
            i_now = i_now * th_fac;
        end

        % Tiered SOC protection (15% island / 20% arbitrage / 90% max)
        clamp_k = 0;
        if enforce_soc_limits
            if i_now > 0.0
                if soc <= soc_floor + 1e-12
                    i_now = 0.0;
                    clamp_k = -1;
                else
                    i_max_step = max(0.0, (soc - soc_floor) * Q_Ah * eta_dis / dt_hr);
                    if i_now > i_max_step
                        i_now = i_max_step;
                        clamp_k = -1;
                    end
                end
            elseif i_now < 0.0
                if soc >= soc_ceil - 1e-12
                    i_now = 0.0;
                    clamp_k = 1;
                else
                    i_chg_step = max(0.0, (soc_ceil - soc) * Q_Ah / (eta_chg * dt_hr));
                    if (-i_now) > i_chg_step
                        i_now = -i_chg_step;
                        clamp_k = 1;
                    end
                end
            end
        end

        % Tremblay-Dessaint Modified Shepherd + 1-RC terminal voltage (Eqs. 23-25)
        it = max(1e-4, (1.0 - soc) * Q_Ah);
        denom = max(0.02 * Q_Ah, Q_Ah - it);
        v_oc = E0 - K_cap * (Q_Ah / denom) * it + A_exp * exp(-B_exp * it);

        if i_star >= 0.0
            % Discharge polarization (Eq. 23)
            v_pol = K_pol * (Q_Ah / denom) * i_star;
        else
            % Charge polarization (Eq. 24)
            v_pol = K_pol * (Q_Ah / (it + 0.1 * Q_Ah)) * i_star;
        end

        v_raw = v_oc - v_pol - R_int * i_now - v_rc;
        v_term = max(V_min, min(V_max, v_raw));

        % Record state at step k
        I_act(k)          = i_now;
        i_star_hist(k)    = i_star;
        V_ocv(k)          = max(V_min, min(V_max, v_oc));
        V_rc_hist(k)      = v_rc;
        V_bat(k)          = v_term;
        P_bat_kW(k)       = (v_term * i_now) / 1000.0;
        SOC(k)            = soc;
        soc_clamp_flag(k) = clamp_k;
        E_sd_cum_kWh(k)   = E_sd_acc;

        if P_bat_kW(k) >= 0.0
            E_dis_kWh = E_dis_kWh + P_bat_kW(k) * dt_hr;
        else
            E_chg_kWh = E_chg_kWh + (-P_bat_kW(k)) * dt_hr;
        end

        % Advance dynamic polarization & 1-RC states (exact exponential step)
        i_star = alpha_f  * i_star + (1.0 - alpha_f) * i_now;
        v_rc   = alpha_rc * v_rc   + R_rc * (1.0 - alpha_rc) * i_now;

        % Advance SOC via directional Coulomb counting + thermal self-discharge (Eq. 26)
        d_soc_sd = sig_h * dt_hr * soc;
        if i_now >= 0.0
            d_soc_i = (i_now / eta_dis) * (dt_hr / Q_Ah);
        else
            d_soc_i = (i_now * eta_chg) * (dt_hr / Q_Ah);
        end
        soc = max(0.0, min(1.0, soc - d_soc_i - d_soc_sd));
        E_sd_acc = E_sd_acc + d_soc_sd * E_nom;
    end

    % Assemble output struct
    res = struct();
    res.t_s            = t_s;
    res.I_cmd_A        = I_cmd;
    res.I_act_A        = I_act;
    res.i_star_A       = i_star_hist;
    res.V_bat_V        = V_bat;
    res.V_ocv_V        = V_ocv;
    res.V_rc_V         = V_rc_hist;
    res.P_bat_kW       = P_bat_kW;
    res.SOC            = SOC;
    res.SOC_pct        = SOC * 100.0;
    res.C_rate         = I_act / Q_Ah;
    res.soc_clamp_flag = soc_clamp_flag;
    res.sigma_sd_hr    = sigma_sd_hr;
    res.E_sd_cum_kWh   = E_sd_cum_kWh;
    res.thermal_derate = derate_factor;
    res.mode           = mode_str;
    res.soc_floor      = soc_floor;
    res.soc_ceil       = soc_ceil;

    % Summary metrics synchronized with verify_control_models.py
    res.Q_nom_Ah            = Q_Ah;
    res.E0_V                = E0;
    res.R_int_ohm           = R_int;
    res.usable_total_dc_kWh = E_nom * (b.SOC_max - b.SOC_min_island);
    res.usable_grid_kWh     = E_nom * (b.SOC_max - b.SOC_min_arb);
    res.reserve_kWh         = E_nom * (b.SOC_min_arb - b.SOC_min_island);
    res.ac_rte_pct          = b.eta_dc_rte * (b.eta_pcs ^ 2) * 100.0;
    res.autonomy_ds1_hr     = (res.usable_total_dc_kWh * eta_dis * b.eta_pcs) / params.grid.P_load_crit_kW;
    res.E_dis_kWh           = E_dis_kWh;
    res.E_chg_kWh           = E_chg_kWh;
    res.E_sd_total_kWh      = E_sd_acc;
    res.SOC_final           = soc;

    % Static Shepherd discharge/charge curves across C-rates (exact match to verify_control_models.py)
    if compute_static
        soc_grid = (0.03:0.005:1.00)'; % 195 points: 3% to 100%
        sc = struct();
        sc.soc         = soc_grid;
        sc.soc_pct     = soc_grid * 100.0;
        sc.V_ocv       = eval_static_shepherd(soc_grid, 0.0, 'discharge', b);
        sc.V_dis_02C   = eval_static_shepherd(soc_grid, 0.2, 'discharge', b);
        sc.V_dis_05C   = eval_static_shepherd(soc_grid, 0.5, 'discharge', b);
        sc.V_dis_10C   = eval_static_shepherd(soc_grid, 1.0, 'discharge', b);
        sc.V_chg_02C   = eval_static_shepherd(soc_grid, 0.2, 'charge', b);
        sc.V_chg_05C   = eval_static_shepherd(soc_grid, 0.5, 'charge', b);
        sc.V_cell_05C_dis = sc.V_dis_05C / n_s;
        sc.V_cell_05C_chg = sc.V_chg_05C / n_s;
        res.static_curves = sc;
    end
end

% =========================================================================
% LOCAL HELPERS
% =========================================================================

function v = eval_static_shepherd(soc_vec, c_rate, direction, b)
% Vectorized static Tremblay-Dessaint Shepherd voltage curve matching
% verify_control_models.py lines 876-888 identically.
    Q_Ah  = b.Q_nom_Ah;
    it    = max(1e-4, (1.0 - soc_vec) * Q_Ah);
    i_bat = c_rate * Q_Ah;
    denom = max(0.02 * Q_Ah, Q_Ah - it);

    if strcmp(direction, 'discharge')
        v = b.E0_V - b.K_cap .* (Q_Ah ./ denom) .* it ...
                   - b.K_pol .* (Q_Ah ./ denom) .* i_bat ...
                   + b.A .* exp(-b.B .* it) - b.R_int_ohm .* i_bat;
        v = max(b.V_min_V, v);
    else
        v = b.E0_V + b.K_pol .* (Q_Ah ./ (it + 0.1 * Q_Ah)) .* i_bat ...
                   - b.K_cap .* (Q_Ah ./ denom) .* it ...
                   + b.A .* exp(-b.B .* it) + b.R_int_ohm .* i_bat;
        v = min(b.V_max_V, v);
    end
end

function val = get_opt(s, field, default_val)
    if isstruct(s) && isfield(s, field) && ~isempty(s.(field))
        val = s.(field);
    else
        val = default_val;
    end
end
