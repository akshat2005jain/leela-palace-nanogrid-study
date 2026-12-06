function hyd = phs_colebrook_hydraulics(params, case_name)
% PHS_COLEBROOK_HYDRAULICS Exact iterative Colebrook-White Darcy-Weisbach
% hydraulic and electromechanical energy model for Rooftop Swimming-Pool PHS
% (Cases 1-3) plus Chilled-Water Thermal Energy Storage (TES) benchmark.
%
% Usage:
%   hyd = phs_colebrook_hydraulics()                 % defaults to 'case1'
%   hyd = phs_colebrook_hydraulics(params, 'case1')  % DS3 Locked Base Case
%   hyd = phs_colebrook_hydraulics(params, 'case2')  % Zero-Amenity Balance Tank
%   hyd = phs_colebrook_hydraulics(params, 'case3')  % 500 m3 Multi-Tank Alt
%   hyd = phs_colebrook_hydraulics(params, 'all')    % All 3 cases + TES benchmark
%
% Outputs (single case):
%   hyd : struct with f_D, f_darcy, h_f, h_m, h_loss, H_gross, H_turb, H_pump,
%         head_ratio, v_ms, Re, A_pipe_m2, Q_m3s, Q_Ls, P_pump_elec_kW,
%         P_turb_elec_kW, E_grav_MJ, E_grav_kWh, E_hyd_turb_kWh,
%         E_mech_shaft_kWh, E_in_kWh, E_out_kWh, t_cycle_hr, eta_chg_em,
%         eta_dis_em, eta_ch, eta_dis, RTE_pct, hotel comparison metrics, and
%         Chilled-Water TES benchmark (E_tes_th_kWh, E_tes_el_kWh, tes_vs_phs_ratio).
%
% Outputs ('all'):
%   hyd : struct with .case1, .case2, .case3, .tes, .summary_matrix, .case_names.
%
% Verified for exact match against 02_baseline_and_phs/PHS_Design_Calculations.csv
% and 02_baseline_and_phs/model_baseline_phs.py.
% Compatible with MATLAB R2022b+ and GNU Octave 10.3.0 (pure .m).

    if nargin < 1 || isempty(params)
        params = extend_nanogrid_params(struct('quiet', true), true);
    end
    if nargin < 2 || isempty(case_name)
        case_name = 'case1';
    end

    cname = lower(strtrim(case_name));
    if strcmp(cname, 'base')
        cname = 'case1';
    elseif strcmp(cname, 'ext')
        cname = 'case3';
    end

    if strcmp(cname, 'all')
        c1 = eval_single_case(params, 'case1');
        c2 = eval_single_case(params, 'case2');
        c3 = eval_single_case(params, 'case3');

        hyd = struct();
        hyd.case1 = c1;
        hyd.case2 = c2;
        hyd.case3 = c3;
        hyd.case_names = {'case1', 'case2', 'case3'};

        % Chilled-Water TES benchmark struct (anchored on Case 1 = 90 m3, dT=8C, COP=4)
        tes = struct();
        tes.V_water_m3         = c1.V_usable_m3;
        tes.cp_kJ_kgK          = params.phs.tes.cp_kJ_kgK;
        tes.dT_C               = params.phs.tes.dT_C;
        tes.COP                = params.phs.tes.COP;
        tes.E_thermal_kWh      = c1.E_tes_th_kWh;
        tes.E_elec_equiv_kWh   = c1.E_tes_el_kWh;       % 209.30 kWh_el
        tes.ratio_vs_phs_case1 = c1.tes_vs_phs_ratio;   % 33.67x
        tes.E_elec_by_case_kWh = [c1.E_tes_el_kWh; c2.E_tes_el_kWh; c3.E_tes_el_kWh];
        tes.ratio_by_case      = [c1.tes_vs_phs_ratio; c2.tes_vs_phs_ratio; c3.tes_vs_phs_ratio];
        hyd.tes = tes;

        % Compact [3 x 10] summary matrix:
        % [V_usable, H_gross, f_D, h_loss, P_pump, P_turb, E_in, E_out, t_cycle, RTE_pct]
        hyd.summary_cols = {'V_usable_m3', 'H_gross_m', 'f_D', 'h_loss_m', ...
                            'P_pump_elec_kW', 'P_turb_elec_kW', 'E_in_kWh', ...
                            'E_out_kWh', 't_cycle_hr', 'RTE_pct'};
        hyd.summary_matrix = [ ...
            c1.V_usable_m3, c1.H_gross_m, c1.f_D, c1.h_loss, c1.P_pump_elec_kW, c1.P_turb_elec_kW, c1.E_in_kWh, c1.E_out_kWh, c1.t_cycle_hr, c1.RTE_pct; ...
            c2.V_usable_m3, c2.H_gross_m, c2.f_D, c2.h_loss, c2.P_pump_elec_kW, c2.P_turb_elec_kW, c2.E_in_kWh, c2.E_out_kWh, c2.t_cycle_hr, c2.RTE_pct; ...
            c3.V_usable_m3, c3.H_gross_m, c3.f_D, c3.h_loss, c3.P_pump_elec_kW, c3.P_turb_elec_kW, c3.E_in_kWh, c3.E_out_kWh, c3.t_cycle_hr, c3.RTE_pct  ...
        ];
    elseif isfield(params.phs.cases, cname)
        hyd = eval_single_case(params, cname);
    else
        error('phs_colebrook_hydraulics:UnknownCase', ...
              'Unknown PHS case "%s". Expected ''case1'', ''case2'', ''case3'', or ''all''.', case_name);
    end
end

% =========================================================================
% LOCAL HELPER FUNCTIONS
% =========================================================================

function c = eval_single_case(params, cname)
    cfg = params.phs.cases.(cname);

    % Fundamental fluid & site constants (exact Module 2 lock)
    rho = params.phs.rho_water;   % 1000.0 kg/m^3
    g   = params.phs.g;           % 9.81 m/s^2
    nu  = params.phs.nu_m2s;      % 1.004e-6 m^2/s
    eps = params.phs.epsilon_m;   % 0.015e-3 m (SS 316L)

    L_pool       = params.phs.pool_len_m;
    W_pool       = params.phs.pool_wid_m;
    A_pool       = L_pool * W_pool;
    d_total      = params.phs.pool_depth_m;
    V_pool_total = A_pool * d_total;

    dh       = cfg.dh_max_m;
    V_usable = cfg.V_usable_m3;
    d_min    = max(0.0, d_total - dh);
    m_water  = rho * V_usable;
    V_sump   = cfg.V_sump_m3;
    A_sump   = cfg.A_sump_m2;

    H_gross  = cfg.H_gross_m;
    D        = cfg.D_pipe_m;
    L_pipe   = cfg.L_pipe_m;
    K_sum    = cfg.K_minor_sum;
    Q        = cfg.Q_m3s;

    % Velocity, Reynolds number & exact iterative Colebrook-White solver
    A_pipe    = pi * (D ^ 2) / 4.0;
    v         = Q / A_pipe;
    Re        = (v * D) / nu;
    rel_rough = eps / D;
    [f_D, n_iter, cw_res] = solve_colebrook_white(Re, rel_rough);

    % Darcy-Weisbach friction & minor fitting head losses
    vel_head = (v ^ 2) / (2.0 * g);
    h_f      = f_D * (L_pipe / D) * vel_head;
    h_m      = K_sum * vel_head;
    h_loss   = h_f + h_m;

    H_turb     = H_gross - h_loss;
    H_pump     = H_gross + h_loss;
    head_ratio = H_turb / H_pump;

    % Electromechanical efficiencies
    eta_pump  = cfg.eta_pump;
    eta_motor = cfg.eta_motor;
    eta_vfd_p = cfg.eta_vfd_p;
    eta_pat   = cfg.eta_pat;
    eta_gen   = cfg.eta_gen;
    eta_vfd_t = cfg.eta_vfd_t;

    eta_chg_em = eta_pump * eta_motor * eta_vfd_p;
    eta_dis_em = eta_pat  * eta_gen   * eta_vfd_t;
    eta_ch     = (H_gross / H_pump) * eta_chg_em;
    eta_dis    = (H_turb  / H_gross) * eta_dis_em;
    eta_rte    = head_ratio * eta_chg_em * eta_dis_em; % == eta_ch * eta_dis
    RTE_pct    = eta_rte * 100.0;

    % Step-by-step cycle energies
    E_grav_MJ        = (rho * g * V_usable * H_gross) / 1.0e6;
    E_grav_kWh       = (rho * g * V_usable * H_gross) / 3.6e6;
    E_hyd_turb_kWh   = (rho * g * V_usable * H_turb)  / 3.6e6;
    E_mech_shaft_kWh = E_hyd_turb_kWh * eta_pat;
    E_out_kWh        = E_mech_shaft_kWh * eta_gen * eta_vfd_t;

    E_hyd_pump_kWh   = (rho * g * V_usable * H_pump) / 3.6e6;
    E_in_kWh         = E_hyd_pump_kWh / eta_chg_em;

    % Electrical powers & full cycle duration
    t_cycle_hr     = (V_usable / Q) / 3600.0;
    P_turb_elec_kW = (rho * g * Q * H_turb * eta_dis_em) / 1000.0;
    P_pump_elec_kW = (rho * g * Q * H_pump) / (1000.0 * eta_chg_em);

    % Hotel load & autonomy comparisons (synchronized to Module 2)
    daily_hotel_kWh = params.grid.E_load_annual_kWh / 365.0;
    avg_hotel_kW    = params.grid.P_load_avg_kW;

    E_annual_max_kWh      = E_out_kWh * 365.0;
    pct_daily_load        = (E_out_kWh / daily_hotel_kWh) * 100.0;
    autonomy_avg_sec      = (E_out_kWh / avg_hotel_kW) * 3600.0;
    autonomy_crit40_min   = (E_out_kWh / 40.0) * 60.0;
    E_full_drain_grav_kWh = (rho * g * V_pool_total * H_gross) / 3.6e6;
    E_full_drain_el_kWh   = E_full_drain_grav_kWh * (H_turb / H_gross) * eta_dis_em;

    % Chilled-Water TES benchmark using identical usable water volume (dT=8C, COP=4)
    cp_water         = params.phs.tes.cp_kJ_kgK;
    dT_tes           = params.phs.tes.dT_C;
    cop_tes          = params.phs.tes.COP;
    E_tes_th_kWh     = (m_water * cp_water * dT_tes) / 3600.0;
    E_tes_el_kWh     = E_tes_th_kWh / cop_tes;
    tes_vs_phs_ratio = E_tes_el_kWh / E_out_kWh;

    % Assemble output struct
    c = struct();
    c.case_id         = cname;
    c.name            = cfg.name;
    c.L_pool_m        = L_pool;
    c.W_pool_m        = W_pool;
    c.A_pool_m2       = A_pool;
    c.d_total_m       = d_total;
    c.V_pool_total_m3 = V_pool_total;
    c.dh_max_m        = dh;
    c.d_min_m         = d_min;
    c.V_usable_m3     = V_usable;
    c.m_water_kg      = m_water;
    c.V_sump_m3       = V_sump;
    c.A_sump_m2       = A_sump;

    c.H_gross_m       = H_gross;
    c.D_pipe_m        = D;
    c.L_pipe_m        = L_pipe;
    c.epsilon_m       = eps;
    c.epsilon_mm      = eps * 1000.0;
    c.K_minor_sum     = K_sum;
    c.A_pipe_m2       = A_pipe;
    c.Q_m3s           = Q;
    c.Q_Ls            = Q * 1000.0;
    c.v_ms            = v;
    c.Re              = Re;
    c.rel_rough       = rel_rough;

    c.f_D             = f_D;
    c.f_darcy         = f_D;
    c.cw_iterations   = n_iter;
    c.cw_residual     = cw_res;
    c.h_f             = h_f;
    c.h_m             = h_m;
    c.h_loss          = h_loss;
    c.H_turb          = H_turb;
    c.H_pump          = H_pump;
    c.head_ratio      = head_ratio;

    c.eta_pump        = eta_pump;
    c.eta_motor       = eta_motor;
    c.eta_vfd_p       = eta_vfd_p;
    c.eta_pat         = eta_pat;
    c.eta_gen         = eta_gen;
    c.eta_vfd_t       = eta_vfd_t;
    c.eta_chg_em      = eta_chg_em;
    c.eta_dis_em      = eta_dis_em;
    c.eta_ch          = eta_ch;
    c.eta_dis         = eta_dis;
    c.eta_rte         = eta_rte;
    c.RTE_pct         = RTE_pct;

    c.E_grav_MJ        = E_grav_MJ;
    c.E_grav_kWh       = E_grav_kWh;
    c.E_hyd_turb_kWh   = E_hyd_turb_kWh;
    c.E_mech_shaft_kWh = E_mech_shaft_kWh;
    c.E_in_kWh         = E_in_kWh;
    c.E_out_kWh        = E_out_kWh;
    c.P_pump_elec_kW   = P_pump_elec_kW;
    c.P_turb_elec_kW   = P_turb_elec_kW;
    c.t_cycle_hr       = t_cycle_hr;

    c.E_annual_max_kWh      = E_annual_max_kWh;
    c.pct_daily_load        = pct_daily_load;
    c.autonomy_avg_sec      = autonomy_avg_sec;
    c.autonomy_crit40_min   = autonomy_crit40_min;
    c.E_full_drain_grav_kWh = E_full_drain_grav_kWh;
    c.E_full_drain_el_kWh   = E_full_drain_el_kWh;

    c.E_tes_th_kWh     = E_tes_th_kWh;
    c.E_tes_el_kWh     = E_tes_el_kWh;
    c.tes_vs_phs_ratio = tes_vs_phs_ratio;
end

function [f, iter, res] = solve_colebrook_white(Re, rel_rough)
% Solve implicit Colebrook-White equation:
%   1 / sqrt(f) = -2 * log10( (eps/D)/3.7 + 2.51 / (Re * sqrt(f)) )
% iteratively from Swamee-Jain initial guess to < 1e-12 convergence.
    if Re <= 0.0
        f = 0.0;
        iter = 0;
        res = 0.0;
        return;
    end
    if Re < 2300.0
        f = 64.0 / max(Re, 1e-6);
        iter = 1;
        res = 0.0;
        return;
    end

    % Swamee-Jain explicit initial estimate
    f = 0.25 / (log10(rel_rough / 3.7 + 5.74 / (Re ^ 0.9)) ^ 2);
    iter = 0;
    for k = 1:50
        iter = k;
        rhs   = -2.0 * log10(rel_rough / 3.7 + 2.51 / (Re * sqrt(f)));
        f_new = 1.0 / (rhs * rhs);
        if abs(f_new - f) < 1e-12
            f = f_new;
            break;
        end
        f = f_new;
    end
    res = abs(1.0 / sqrt(f) + 2.0 * log10(rel_rough / 3.7 + 2.51 / (Re * sqrt(f))));
end
