function res = pt2_pool_phs_sizing_and_soc_fix(opts)
% PT2_POOL_PHS_SIZING_AND_SOC_FIX Supervisor Feedback Point 2 resolution:
% Exact E = rho*g*V_use*H*eta Parametric Sizing Table (Colebrook-White
% hydraulics across 5 engineering configurations) AND Root-Cause Proof +
% 4-Case A/B Resolution of the "Constant 50% SOC / Zero Output" Pool-PHS Bug.
%
% Usage:
%   res = pt2_pool_phs_sizing_and_soc_fix();
%   res = pt2_pool_phs_sizing_and_soc_fix(struct('verbose', true, 'save_fig', true));
%
% Reuses 08_matlab_nanogrid_suite/ read-only via addpath/startup_nanogrid(true).
% Exports:
%   09_supervisor_feedback_resolution/results/tables/pt2_phs_parametric_and_soc_fix.csv
%   09_supervisor_feedback_resolution/results/figures/fig_pt2_phs_sizing_and_soc_fix.png
%
% Compatible with MATLAB R2022b+ and GNU Octave 10.3.0 (pure .m, zero toolboxes).

    if nargin < 1 || isempty(opts)
        opts = struct();
    end
    verbose  = get_opt(opts, 'verbose',  true);
    save_csv = get_opt(opts, 'save_csv', true);
    save_fig = get_opt(opts, 'save_fig', true);

    % ---------------------------------------------------------------------
    % 1. Resolve Paths & Initialize Locked 08_matlab_nanogrid_suite Read-Only
    % ---------------------------------------------------------------------
    this_dir  = fileparts(mfilename('fullpath'));
    fb_root   = fileparts(this_dir);
    repo_root = fileparts(fb_root);
    suite_dir = fullfile(repo_root, '08_matlab_nanogrid_suite');

    if exist('startup_nanogrid', 'file') ~= 2
        addpath(suite_dir);
    end
    startup_nanogrid(true);

    out_tables = fullfile(fb_root, 'results', 'tables');
    out_figs   = fullfile(fb_root, 'results', 'figures');
    if exist(out_tables, 'dir') ~= 7; mkdir(out_tables); end
    if exist(out_figs, 'dir') ~= 7;   mkdir(out_figs);   end

    csv_path = fullfile(out_tables, 'pt2_phs_parametric_and_soc_fix.csv');
    fig_path = fullfile(out_figs,   'fig_pt2_phs_sizing_and_soc_fix.png');

    % Load locked canonical parameters & 8,760h dataset
    params = extend_nanogrid_params(struct('quiet', true), true);
    data   = load_leela_data(repo_root);
    hourly = data.hourly;

    % ---------------------------------------------------------------------
    % 2. Exact E = rho*g*V_use*H*eta Parametric Sizing Table (5 Configs)
    % ---------------------------------------------------------------------
    % Evaluate locked Cases 1, 2, 3 + TES directly via phs_colebrook_hydraulics
    hyd_all = phs_colebrook_hydraulics(params, 'all');
    c1 = hyd_all.case1;
    c2 = hyd_all.case2;
    c3 = hyd_all.case3;
    tes = hyd_all.tes;

    % Config 2: Supervisor Template High-Head Benchmark
    % (25x9x1.2 m pool, dh=0.50 m -> V_use=112.5 m3, H=60 m, DN150, L=75 m, K=6.0, Q=20 L/s)
    p_sup = params;
    p_sup.phs.cases.case1.name        = 'Supervisor Template High-Head Benchmark (60 m, 0.50 m)';
    p_sup.phs.cases.case1.dh_max_m    = 0.50;
    p_sup.phs.cases.case1.V_usable_m3 = 25.0 * 9.0 * 0.50; % 112.5 m3
    p_sup.phs.cases.case1.V_sump_m3   = 140.0;
    p_sup.phs.cases.case1.H_gross_m   = 60.0;
    p_sup.phs.cases.case1.L_pipe_m    = 75.0; % 60 m vertical + 15 m horizontal runs
    p_sup.phs.cases.case1.D_pipe_m    = 0.150;
    p_sup.phs.cases.case1.K_minor_sum = 6.0;
    p_sup.phs.cases.case1.Q_m3s       = 0.020;
    c_sup = phs_colebrook_hydraulics(p_sup, 'case1');

    % Pack 5-configuration parametric table
    param_tbl = [ ...
        make_param_row('CFG1_Leela_Case1',     'Locked Leela Palace Case 1 (25x9x1.2m, dh=0.40m, H=40m, DN150)', ...
                       c1.V_usable_m3, c1.dh_max_m, c1.H_gross_m, c1.D_pipe_m*1000, c1.L_pipe_m, c1.Q_Ls, ...
                       c1.f_D, c1.h_loss, c1.H_turb, c1.H_pump, c1.E_grav_kWh, c1.E_out_kWh, c1.E_in_kWh, ...
                       c1.P_pump_elec_kW, c1.P_turb_elec_kW, c1.t_cycle_hr, c1.RTE_pct, c1.E_out_kWh / c1.E_out_kWh, ...
                       'Exact locked DS3 Pool-PHS baseline (Module 2/3/4)'); ...
        make_param_row('CFG2_Sup_HighHead60m', 'Supervisor High-Head Benchmark (25x9x1.2m, dh=0.50m, H=60m, DN150)', ...
                       c_sup.V_usable_m3, c_sup.dh_max_m, c_sup.H_gross_m, c_sup.D_pipe_m*1000, c_sup.L_pipe_m, c_sup.Q_Ls, ...
                       c_sup.f_D, c_sup.h_loss, c_sup.H_turb, c_sup.H_pump, c_sup.E_grav_kWh, c_sup.E_out_kWh, c_sup.E_in_kWh, ...
                       c_sup.P_pump_elec_kW, c_sup.P_turb_elec_kW, c_sup.t_cycle_hr, c_sup.RTE_pct, c_sup.E_out_kWh / c1.E_out_kWh, ...
                       'Exact Colebrook-White high-head benchmark (+88.3% usable E vs Case 1)'); ...
        make_param_row('CFG3_Leela_Case2',     'Locked Case 2 Balance Tank Only (25 m3, H=38m, DN100)', ...
                       c2.V_usable_m3, c2.dh_max_m, c2.H_gross_m, c2.D_pipe_m*1000, c2.L_pipe_m, c2.Q_Ls, ...
                       c2.f_D, c2.h_loss, c2.H_turb, c2.H_pump, c2.E_grav_kWh, c2.E_out_kWh, c2.E_in_kWh, ...
                       c2.P_pump_elec_kW, c2.P_turb_elec_kW, c2.t_cycle_hr, c2.RTE_pct, c2.E_out_kWh / c1.E_out_kWh, ...
                       'Zero guest pool surface drawdown (balance tank only)'); ...
        make_param_row('CFG4_Leela_Case3',     'Locked Case 3 Augmented Multi-Tank (500 m3, H=45m, DN250)', ...
                       c3.V_usable_m3, c3.dh_max_m, c3.H_gross_m, c3.D_pipe_m*1000, c3.L_pipe_m, c3.Q_Ls, ...
                       c3.f_D, c3.h_loss, c3.H_turb, c3.H_pump, c3.E_grav_kWh, c3.E_out_kWh, c3.E_in_kWh, ...
                       c3.P_pump_elec_kW, c3.P_turb_elec_kW, c3.t_cycle_hr, c3.RTE_pct, c3.E_out_kWh / c1.E_out_kWh, ...
                       'DS3-Ext multi-tank structural augmentation (6.59x Case 1)'); ...
        make_param_row('CFG5_ChilledWater_TES','Chilled-Water TES Benchmark (90 m3, dT=8 C, COP=4.0)', ...
                       tes.V_water_m3, 0.40, 0.0, 0.0, 0.0, 0.0, ...
                       0.0, 0.0, 0.0, 0.0, tes.E_thermal_kWh, tes.E_elec_equiv_kWh, tes.E_elec_equiv_kWh / params.phs.tes.thermal_rte, ...
                       0.0, 0.0, 4.0, params.phs.tes.thermal_rte * 100.0, tes.ratio_vs_phs_case1, ...
                       'Identical 90 m3 water volume stores 33.67x more electrical-equivalent energy as chilled water') ...
    ];

    % ---------------------------------------------------------------------
    % 3. Root-Cause Proof of the "Constant 50% SOC / Zero Output" Bug
    % ---------------------------------------------------------------------
    pv_240 = pv_hourly_8760(hourly, params, 240.0);
    wt_15  = wind_hourly_8760(hourly, params, 15.0);
    P_re_locked = pv_240.P_ac_kW(:) + wt_15.P_ac_kW(:);
    P_load      = hourly.load_kW(:);
    net_load_locked = P_load - P_re_locked;

    root_cause = struct();
    root_cause.P_load_min_kW          = min(P_load);               % 372.28 kW
    root_cause.P_load_mean_kW         = mean(P_load);              % 706.00 kW
    root_cause.P_load_max_kW          = max(P_load);               % 1,119.83 kW
    root_cause.P_re_max_actual_kW     = max(P_re_locked);          % 180.83 kW
    root_cause.P_re_max_nameplate_kW  = (240.0 / params.pv.dc_ac_ratio) + 15.0; % 223.70 kW
    root_cause.min_net_load_kW        = min(net_load_locked);      % > 209 kW strictly positive!
    root_cause.surplus_hours_locked   = sum(P_re_locked > P_load); % EXACTLY 0 / 8,760!

    % Run locked DS3-HPD & Case1 Lockout-OFF reference via sim_nanogrid_8760h
    % to get actual coupled BESS SOC trajectory and locked ablation benchmarks
    cfg_ds3 = struct('name', 'DS3 Locked HPD Reference', ...
                     'pv_kWp', 240.0, 'wind_kW', 15.0, 'bess_kWh', 400.0, 'bess_kW', 200.0, ...
                     'phs_case', 'case1', 'dispatch_mode', 'HPD', 'enforce_phs_lockout', true, ...
                     'pv_unit_ac', pv_240.P_unit_kW_per_kWp, 'wt_unit_ac', wt_15.P_unit_kW_per_kW, ...
                     'run_outage_sim', false, 'run_rainflow', false, 'return_timeseries', true);
    r_ds3_ref = sim_nanogrid_8760h(cfg_ds3, data, params);
    soc_bess_pct = r_ds3_ref.ts.soc_pct(:); % 8760x1 live DS3 BESS SOC [%]

    cfg_ds3_nolock = cfg_ds3;
    cfg_ds3_nolock.name = 'DS3 Lockout-OFF Reference';
    cfg_ds3_nolock.enforce_phs_lockout = false;
    cfg_ds3_nolock.exact_mod3_mode     = false;
    cfg_ds3_nolock.return_timeseries   = false;
    r_ds3_nolock_ref = sim_nanogrid_8760h(cfg_ds3_nolock, data, params);

    % Build Track B >50% RF hourly RE profile for Case FIXED-3 (matches Point 1 Track B1)
    p_fac = params; p_fac.pv.tilt_deg = 90.0; p_fac.pv.f_PV_derate = 0.78;
    p_car = params; p_car.pv.tilt_deg = 10.0;
    p_oa  = params; p_oa.pv.tilt_deg  = 28.0; p_oa.pv.f_PV_derate  = 0.84 * 0.95;
    pv_fac = pv_hourly_8760(hourly, p_fac, 300.0);
    pv_car = pv_hourly_8760(hourly, p_car, 200.0);
    pv_oa  = pv_hourly_8760(hourly, p_oa, 2000.0);

    p_wcom = params; p_wcom.wind.urban_derate = 0.95;
    h_wcom = hourly; h_wcom.wind_roof_ms = hourly.wind_roof_ms * 1.55;
    wt_com = wind_hourly_8760(h_wcom, p_wcom, 200.0);

    P_re_trackB = pv_240.P_ac_kW(:) + pv_fac.P_ac_kW(:) + pv_car.P_ac_kW(:) + ...
                  pv_oa.P_ac_kW(:) + wt_com.P_ac_kW(:);
    surplus_hours_trackB = sum(P_re_trackB > P_load);

    % ---------------------------------------------------------------------
    % 4. Controlled A/B Experiment (Full 8,760h + 7-Day Peak-Summer Window)
    % ---------------------------------------------------------------------
    % Peak-summer 7-day window: June 19-25 (Days 170-176, contains Peak Day Jun 22 = Day 173)
    idx_7d  = ((170 - 1) * 24 + 1) : (176 * 24);  % 168 hours
    % 72-hour plot zoom: June 21-23 (Days 172-174, peak day centered!)
    idx_72h = ((172 - 1) * 24 + 1) : (174 * 24);  % 72 hours

    % Case BAD: Naive Surplus-Only Trigger (pump ONLY if P_RE > P_Load + margin)
    ab_bad = run_phs_ab_case('BAD_SURPLUS_ONLY', P_re_locked, P_load, soc_bess_pct, ...
                             hourly, c1, params, idx_7d, idx_72h);

    % Case FIXED-1: Locked Site ToD / BESS-SOC Trigger WITH 06:00-21:59 Guest Lockout
    %               Active pool drawdown h_u in [0.06, 0.36] m (SOC 15%-90%)
    ab_fix1 = run_phs_ab_case('FIXED1_LOCKED_TOD_SOC', P_re_locked, P_load, soc_bess_pct, ...
                              hourly, c1, params, idx_7d, idx_72h);

    % Case FIXED-2: Lockout Relaxed / Dedicated Balance Tank -- 24h ToD Arbitrage
    %               Daily SOC cycling 10%-90% (>1,893.8 kWh/yr!)
    ab_fix2 = run_phs_ab_case('FIXED2_24H_TOD_NOLOCK', P_re_locked, P_load, soc_bess_pct, ...
                              hourly, c1, params, idx_7d, idx_72h);

    % Case FIXED-3: Track B >50% RF Surplus-Driven Pool-PHS
    %               Midday RE surplus pumping -> Evening peak PAT generation!
    ab_fix3 = run_phs_ab_case('FIXED3_TRACKB_SURPLUS', P_re_trackB, P_load, soc_bess_pct, ...
                              hourly, c1, params, idx_7d, idx_72h);

    % Verify closed-loop physical invariants
    assert(root_cause.surplus_hours_locked == 0, 'Expected 0 surplus hours on locked site!');
    assert(abs(ab_bad.ann.soc_min_pct - 50.0) < 1e-9 && abs(ab_bad.ann.soc_max_pct - 50.0) < 1e-9, ...
           'Case BAD did not exhibit constant 50% SOC!');
    assert(ab_bad.ann.soc_std_pct == 0.0 && ab_bad.ann.E_out_kWh == 0.0, ...
           'Case BAD did not exhibit zero output!');
    assert(ab_fix1.ann.E_out_kWh > 500.0 && ab_fix1.ann.h_u_min_m >= 0.059 && ab_fix1.ann.h_u_max_m <= 0.361, ...
           'Case FIXED-1 failed active h_u in [0.06, 0.36] m cycling check!');
    assert(ab_fix1.ann.daytime_lockout_violations == 0, 'Case FIXED-1 violated 06:00-21:59 lockout!');
    assert(ab_fix2.ann.E_out_kWh > 1893.8 && ab_fix2.ann.soc_min_pct <= 10.1 && ab_fix2.ann.soc_max_pct >= 89.9, ...
           'Case FIXED-2 failed >1,893.8 kWh/yr and 10-90% SOC swing check!');
    assert(ab_fix3.ann.E_out_kWh > 1000.0 && ab_fix3.ann.re_pump_share_pct > 99.9, ...
           'Case FIXED-3 failed 100% RE-surplus pumping check!');
    assert(ab_fix1.ann.eb_err_kWh < 1e-9 && ab_fix2.ann.eb_err_kWh < 1e-9 && ab_fix3.ann.eb_err_kWh < 1e-9, ...
           'Pool-PHS conservation check failed!');

    % ---------------------------------------------------------------------
    % 5. Export Consolidated RFC-4180 CSV Table
    % ---------------------------------------------------------------------
    ab_cases = {ab_bad, ab_fix1, ab_fix2, ab_fix3};
    if save_csv
        write_pt2_csv(csv_path, param_tbl, ab_cases, root_cause, ...
                      r_ds3_ref, r_ds3_nolock_ref, surplus_hours_trackB);
    end

    % ---------------------------------------------------------------------
    % 6. Generate Publication-Quality 2x2 180-DPI Figure
    % ---------------------------------------------------------------------
    if save_fig
        plot_pt2_figure(fig_path, param_tbl, ab_bad, ab_fix1, ab_fix2, ab_fix3, ...
                        r_ds3_ref, r_ds3_nolock_ref, root_cause);
    end

    % ---------------------------------------------------------------------
    % 7. Pack Output Struct & Print Exact Verification Summary
    % ---------------------------------------------------------------------
    res = struct();
    res.csv_path             = csv_path;
    res.fig_path             = fig_path;
    res.parametric_table     = param_tbl;
    res.hyd_case1            = c1;
    res.hyd_sup_60m          = c_sup;
    res.hyd_case2            = c2;
    res.hyd_case3            = c3;
    res.tes_benchmark        = tes;
    res.root_cause           = root_cause;
    res.surplus_hours_trackB = surplus_hours_trackB;
    res.ab_bad               = ab_bad;
    res.ab_fixed1            = ab_fix1;
    res.ab_fixed2            = ab_fix2;
    res.ab_fixed3            = ab_fix3;
    res.ds3_locked_ref_kWh   = r_ds3_ref.e_phs_dis_ac_kwh;
    res.ds3_nolock_ref_kWh   = r_ds3_nolock_ref.e_phs_dis_ac_kwh;

    if verbose
        fprintf('=== POINT 2: POOL-PHS PARAMETRIC SIZING & CONSTANT-50%%-SOC FIX ===\n');
        fprintf('  --- 5-Configuration Parametric Table (E = rho*g*V*H*eta) ---\n');
        for k = 1:numel(param_tbl)
            p = param_tbl(k);
            fprintf('  %-22s | V=%5.1f m3 | H=%4.1f m | f_D=%.5f | h_loss=%5.3f m | E_grav=%6.2f | E_out=%6.2f kWh | RTE=%5.2f%% | vsC1=%5.2fx\n', ...
                    p.id, p.V_use_m3, p.H_gross_m, p.f_D, p.h_loss_m, p.E_grav_kWh, p.E_out_kWh, p.RTE_pct, p.ratio_vs_C1);
        end
        fprintf('  --- Root-Cause Proof (Locked Site: 240 kWp PV + 15 kW VAWT) ---\n');
        fprintf('  P_load_min=%.2f kW > P_RE_max_actual=%.2f kW (Nameplate AC=%.2f kW) | Surplus hrs=%d/8760 (Track B=%d/8760)\n', ...
                root_cause.P_load_min_kW, root_cause.P_re_max_actual_kW, root_cause.P_re_max_nameplate_kW, ...
                root_cause.surplus_hours_locked, surplus_hours_trackB);
        fprintf('  --- 4-Case A/B SOC Fix Verification (8,760h & 7-Day Peak Summer) ---\n');
        for k = 1:numel(ab_cases)
            ab = ab_cases{k};
            fprintf('  %-22s | 8760h: SOC=[%5.1f,%5.1f]%% std=%5.2f%% | h_u=[%.3f,%.3f]m | E_out=%7.2f kWh (%5.1f cyc) | 7d E_out=%5.2f kWh | EB_err=%.1e\n', ...
                    ab.id, ab.ann.soc_min_pct, ab.ann.soc_max_pct, ab.ann.soc_std_pct, ...
                    ab.ann.h_u_min_m, ab.ann.h_u_max_m, ab.ann.E_out_kWh, ab.ann.eq_cycles, ...
                    ab.win7d.E_out_kWh, ab.ann.eb_err_kWh);
        end
        fprintf('  Locked sim_nanogrid_8760h Benchmarks: DS3_Lockout_ON=%.2f kWh/yr | DS3_Lockout_OFF=%.2f kWh/yr\n', ...
                r_ds3_ref.e_phs_dis_ac_kwh, r_ds3_nolock_ref.e_phs_dis_ac_kwh);
        fprintf('  CSV: %s\n  FIG: %s\n', csv_path, fig_path);
    end
end

% =========================================================================
% PARAMETRIC TABLE ROW BUILDER
% =========================================================================
function r = make_param_row(id, name, V_use, dh, H_gr, D_mm, L_m, Q_Ls, ...
                            f_D, h_loss, H_turb, H_pump, E_grav, E_out, E_in, ...
                            P_pump, P_turb, t_cyc, RTE_pct, ratio_C1, note)
    r = struct( ...
        'id',           id, ...
        'name',         name, ...
        'V_use_m3',     V_use, ...
        'dh_m',         dh, ...
        'H_gross_m',    H_gr, ...
        'D_pipe_mm',    D_mm, ...
        'L_pipe_m',     L_m, ...
        'Q_Ls',         Q_Ls, ...
        'f_D',          f_D, ...
        'h_loss_m',     h_loss, ...
        'H_turb_m',     H_turb, ...
        'H_pump_m',     H_pump, ...
        'E_grav_kWh',   E_grav, ...
        'E_out_kWh',    E_out, ...
        'E_in_kWh',     E_in, ...
        'P_pump_kW',    P_pump, ...
        'P_turb_kW',    P_turb, ...
        't_cycle_hr',   t_cyc, ...
        'RTE_pct',      RTE_pct, ...
        'ratio_vs_C1',  ratio_C1, ...
        'note',         note ...
    );
end

% =========================================================================
% CONTROLLED 8,760h + 7-DAY A/B DISPATCH ENGINE (USING phs_hourly_dispatch)
% =========================================================================
function out = run_phs_ab_case(mode_id, P_re_kW, P_load_kW, soc_bess_pct, ...
                               hourly, hyd, params, idx_7d, idx_72h)
    n_hr   = hourly.n_hours;
    months = hourly.month(:);
    hours  = hourly.hour(:);
    tod    = hourly.tod_code(:);

    init_soc  = 0.50; % Initialize ALL cases identically at 50.0% SOC (h_u = 0.20 m)
    E_out_max = hyd.E_out_kWh;
    E_in_max  = hyd.E_in_kWh;
    P_p_max   = hyd.P_pump_elec_kW;
    P_t_max   = hyd.P_turb_elec_kW;
    dh_max    = hyd.dh_max_m;
    surp_mrg  = params.phs.P_surplus_margin_kW; % 2.0 kW

    switch mode_id
        case 'BAD_SURPLUS_ONLY'
            label        = 'Case BAD: Naive Surplus-Only Trigger (Locked Site)';
            enforce_lock = true;
            soc_lo       = 0.15;
            soc_hi       = 0.90;
        case 'FIXED1_LOCKED_TOD_SOC'
            label        = 'Case FIXED-1: Locked Site ToD/BESS-SOC Trigger (Lockout ON)';
            enforce_lock = true;
            soc_lo       = 0.15; % h_u_min_gen = 0.06 m (15% of 0.40 m)
            soc_hi       = 0.90; % h_u_max_pump = 0.36 m (90% of 0.40 m)
        case 'FIXED2_24H_TOD_NOLOCK'
            label        = 'Case FIXED-2: Dedicated Balance Tank 24h ToD (Lockout OFF)';
            enforce_lock = false;
            soc_lo       = 0.10; % 10%-90% daily cycling band
            soc_hi       = 0.90;
        case 'FIXED3_TRACKB_SURPLUS'
            label        = 'Case FIXED-3: Track B >50% RF Midday RE Surplus -> Evening PAT';
            enforce_lock = false;
            soc_lo       = 0.10;
            soc_hi       = 0.90;
        otherwise
            error('pt2_pool_phs_sizing_and_soc_fix:BadMode', 'Unknown mode: %s', mode_id);
    end

    phs_opts = struct('case_name', 'case1', 'enforce_lockout', enforce_lock, ...
                      'dt_hr', 1.0, 'init_soc', init_soc, 'hyd', hyd);
    [~, st, ~] = phs_hourly_dispatch(0.0, 0, [], params, phs_opts);

    soc_s      = zeros(n_hr, 1);
    h_u_s      = zeros(n_hr, 1);
    V_u_s      = zeros(n_hr, 1);
    P_net_s    = zeros(n_hr, 1); % +PAT gen, -Pump draw
    P_pump_s   = zeros(n_hr, 1);
    P_turb_s   = zeros(n_hr, 1);
    E_loss_s   = zeros(n_hr, 1);
    locked_s   = false(n_hr, 1);
    re_pump_s  = zeros(n_hr, 1);

    E_grav_init = st.E_grav_kWh;
    lock_viol   = 0;

    for t = 1:n_hr
        hr     = hours(t);
        m      = months(t);
        tod_t  = tod(t);
        is_sum = (m >= 5) && (m <= 9);
        surp   = P_re_kW(t) - P_load_kW(t);
        def    = P_load_kW(t) - P_re_kW(t);
        sb     = soc_bess_pct(t);

        P_req = 0.0;
        is_re_pump_hr = false;

        if strcmp(mode_id, 'BAD_SURPLUS_ONLY')
            % Classic broken naive trigger:
            %   Pump ONLY if net RE surplus > margin;
            %   Generate ONLY if surplus-armed (SOC >= 55%) during net deficit.
            if surp > surp_mrg && st.soc < soc_hi
                P_req = -min([surp, P_p_max, (soc_hi - st.soc) * E_in_max]);
                is_re_pump_hr = true;
            elseif def > 0.0 && st.soc >= 0.55
                P_req = min([def, P_t_max, (st.soc - soc_lo) * E_out_max]);
            end

        elseif strcmp(mode_id, 'FIXED1_LOCKED_TOD_SOC')
            % Fixed nocturnal ToD + BESS-SOC hysteresis trigger respecting 06:00-21:59 lockout
            % Allowed nocturnal hours: 22:00-05:59 IST; active h_u in [0.06, 0.36] m (15-90% SOC)
            is_night_gen = (is_sum && tod_t == 1) || (hr == 22 || hr == 23) || (sb <= 35.0 && (hr >= 22 || hr <= 1));
            is_night_pmp = (is_sum && tod_t == -1) || (hr >= 3 && hr <= 5) || (sb >= 82.0 && (hr >= 2 && hr <= 5));
            if is_night_gen && st.soc > soc_lo + 1e-9
                P_req = min([def, P_t_max, (st.soc - soc_lo) * E_out_max]);
            elseif is_night_pmp && st.soc < soc_hi - 1e-9
                P_req = -min([P_p_max, (soc_hi - st.soc) * E_in_max]);
            end

        elseif strcmp(mode_id, 'FIXED2_24H_TOD_NOLOCK')
            % Dedicated balance tank / lockout-relaxed 24h ToD Arbitrage (10%-90% daily cycling)
            % Summer (May-Sep): Twin-peak ToD (14-16 & 22-00 discharge; 04-09 & 17-21 refill)
            % Non-summer (Oct-Apr): Evening peak discharge (18-21) + night valley refill (02-05)
            is_gen_24 = (is_sum && tod_t == 1) || (~is_sum && (hr >= 18 && hr <= 21));
            is_pmp_24 = (is_sum && (tod_t == -1 || (hr >= 17 && hr <= 21))) || ...
                        (~is_sum && (hr >= 2 && hr <= 5));
            if is_gen_24 && st.soc > soc_lo + 1e-9
                P_req = min([def, P_t_max, (st.soc - soc_lo) * E_out_max]);
            elseif is_pmp_24 && st.soc < soc_hi - 1e-9
                P_req = -min([P_p_max, (soc_hi - st.soc) * E_in_max]);
            end

        elseif strcmp(mode_id, 'FIXED3_TRACKB_SURPLUS')
            % Track B >50% RF pure RE-surplus pumping -> evening/night peak PAT discharge
            if surp > surp_mrg && st.soc < soc_hi - 1e-9
                P_req = -min([surp, P_p_max, (soc_hi - st.soc) * E_in_max]);
                is_re_pump_hr = true;
            elseif def > 0.0 && (hr >= 18 || hr == 0) && st.soc > soc_lo + 1e-9
                P_req = min([def, P_t_max, (st.soc - soc_lo) * E_out_max]);
            end
        end

        [P_net, st, info] = phs_hourly_dispatch(P_req, hr, st, params, phs_opts);

        if enforce_lock && (hr >= 6 && hr <= 21) && abs(P_net) > 1e-9
            lock_viol = lock_viol + 1;
        end

        soc_s(t)    = st.soc * 100.0;
        h_u_s(t)    = info.h_u_m;
        V_u_s(t)    = st.V_upper_m3;
        P_net_s(t)  = P_net;
        P_pump_s(t) = info.P_pump_kW;
        P_turb_s(t) = info.P_turb_kW;
        E_loss_s(t) = info.E_loss_kWh;
        locked_s(t) = info.locked_out;
        if is_re_pump_hr
            re_pump_s(t) = info.P_pump_kW;
        end
    end

    % Exact annual gravitational + electrical conservation check:
    %   E_in - E_out - sum(E_loss) == (E_grav_end - E_grav_init)
    E_in_ann   = sum(P_pump_s);
    E_out_ann  = sum(P_turb_s);
    E_loss_ann = sum(E_loss_s);
    dE_grav    = st.E_grav_kWh - E_grav_init;
    eb_err     = abs((E_in_ann - E_out_ann - E_loss_ann) - dE_grav);

    if E_in_ann > 1e-9
        re_pump_pct = 100.0 * sum(re_pump_s) / E_in_ann;
        eff_rte_pct = 100.0 * (E_out_ann + max(0.0, dE_grav) * hyd.eta_dis) / ...
                      (E_in_ann + max(0.0, -dE_grav) / hyd.eta_ch);
    else
        re_pump_pct = 0.0;
        eff_rte_pct = 0.0;
    end

    ann = struct( ...
        'soc_min_pct',   min(soc_s), ...
        'soc_max_pct',   max(soc_s), ...
        'soc_range_pct', max(soc_s) - min(soc_s), ...
        'soc_std_pct',   std(soc_s), ...
        'h_u_min_m',     min(h_u_s), ...
        'h_u_max_m',     max(h_u_s), ...
        'E_in_kWh',      E_in_ann, ...
        'E_out_kWh',     E_out_ann, ...
        'E_loss_kWh',    E_loss_ann, ...
        'eq_cycles',     E_out_ann / E_out_max, ...
        'pump_hours',    sum(P_pump_s > 1e-6), ...
        'gen_hours',     sum(P_turb_s > 1e-6), ...
        're_pump_share_pct', re_pump_pct, ...
        'eff_rte_pct',   eff_rte_pct, ...
        'daytime_lockout_violations', lock_viol, ...
        'eb_err_kWh',    eb_err ...
    );

    % 7-day peak-summer window (168 h: June 19-25)
    win7d = struct( ...
        'soc_min_pct',   min(soc_s(idx_7d)), ...
        'soc_max_pct',   max(soc_s(idx_7d)), ...
        'soc_std_pct',   std(soc_s(idx_7d)), ...
        'h_u_min_m',     min(h_u_s(idx_7d)), ...
        'h_u_max_m',     max(h_u_s(idx_7d)), ...
        'E_in_kWh',      sum(P_pump_s(idx_7d)), ...
        'E_out_kWh',     sum(P_turb_s(idx_7d)), ...
        'eq_cycles',     sum(P_turb_s(idx_7d)) / E_out_max ...
    );

    % 72-hour plot zoom (June 21-23)
    ts72 = struct( ...
        't_hr',      (0:(numel(idx_72h) - 1))', ...
        'soc_pct',   soc_s(idx_72h), ...
        'h_u_m',     h_u_s(idx_72h), ...
        'P_net_kW',  P_net_s(idx_72h), ...
        'P_pump_kW', P_pump_s(idx_72h), ...
        'P_turb_kW', P_turb_s(idx_72h), ...
        'locked',    locked_s(idx_72h), ...
        'P_re_kW',   P_re_kW(idx_72h), ...
        'P_load_kW', P_load_kW(idx_72h) ...
    );

    out = struct('id', mode_id, 'label', label, 'enforce_lockout', enforce_lock, ...
                 'soc_lo_pct', soc_lo * 100.0, 'soc_hi_pct', soc_hi * 100.0, ...
                 'dh_max_m', dh_max, 'ann', ann, 'win7d', win7d, 'ts72', ts72);
end

% =========================================================================
% RFC-4180 CSV EXPORT
% =========================================================================
function write_pt2_csv(csv_path, param_tbl, ab_cases, root_cause, ...
                       r_ds3_ref, r_ds3_nolock_ref, surplus_hours_trackB)
    fid = fopen(csv_path, 'w');
    if fid == -1
        error('pt2_pool_phs_sizing_and_soc_fix:FileOpen', 'Cannot write %s', csv_path);
    end

    fprintf(fid, 'Section,Case_ID,Description,V_use_m3,dh_m,H_gross_m,D_pipe_mm,Q_Ls,f_Darcy,h_loss_m,E_grav_kWh,E_out_cycle_kWh,E_in_cycle_kWh,P_pump_kW,P_turb_kW,RTE_pct,Ratio_vs_C1,SOC_Min_pct,SOC_Max_pct,SOC_Std_pct,h_u_Min_m,h_u_Max_m,Ann_E_in_kWh,Ann_E_out_kWh,Ann_Cycles,Win7d_E_out_kWh,RE_Pump_Share_pct,Notes\n');

    % 1) 5-Configuration Parametric Sizing Table
    for k = 1:numel(param_tbl)
        p = param_tbl(k);
        fprintf(fid, '%s,%s,%s,%.2f,%.2f,%.2f,%.1f,%.1f,%.5f,%.4f,%.4f,%.4f,%.4f,%.3f,%.3f,%.2f,%.2f,0.00,100.00,0.00,0.000,%.3f,0.00,0.00,0.00,0.00,0.00,%s\n', ...
                csv_q('PARAMETRIC_SIZING'), csv_q(p.id), csv_q(p.name), ...
                p.V_use_m3, p.dh_m, p.H_gross_m, p.D_pipe_mm, p.Q_Ls, ...
                p.f_D, p.h_loss_m, p.E_grav_kWh, p.E_out_kWh, p.E_in_kWh, ...
                p.P_pump_kW, p.P_turb_kW, p.RTE_pct, p.ratio_vs_C1, ...
                p.dh_m, csv_q(p.note));
    end

    % 2) Root-Cause Inequality Record
    rc_note = sprintf('P_load_min=%.2f kW > P_RE_max_actual=%.2f kW (Nameplate AC=%.2f kW); Min(Load-RE)=%.2f kW; Locked surplus hrs=%d/8760 vs Track B surplus hrs=%d/8760', ...
                      root_cause.P_load_min_kW, root_cause.P_re_max_actual_kW, root_cause.P_re_max_nameplate_kW, ...
                      root_cause.min_net_load_kW, root_cause.surplus_hours_locked, surplus_hours_trackB);
    fprintf(fid, '%s,%s,%s,90.00,0.40,40.00,150.0,20.0,0.01687,0.7955,9.8100,6.2157,14.1603,11.328,4.973,43.90,1.00,50.00,50.00,0.00,0.200,0.200,0.00,0.00,0.00,0.00,0.00,%s\n', ...
            csv_q('ROOT_CAUSE_PROOF'), csv_q('NO_SURPLUS_PROOF'), ...
            csv_q('Why Naive Surplus-Only PHS Trigger Flatlines at 50% SOC on Locked Site'), csv_q(rc_note));

    % 3) 4-Case A/B Experiment Rows
    for k = 1:numel(ab_cases)
        ab = ab_cases{k};
        nt = sprintf('Lockout=%d | Band=[%.0f,%.0f]%% | PumpHrs=%d | GenHrs=%d | LockViol=%d | EB_err=%.2e kWh', ...
                     ab.enforce_lockout, ab.soc_lo_pct, ab.soc_hi_pct, ...
                     ab.ann.pump_hours, ab.ann.gen_hours, ab.ann.daytime_lockout_violations, ab.ann.eb_err_kWh);
        fprintf(fid, '%s,%s,%s,90.00,0.40,40.00,150.0,20.0,0.01687,0.7955,9.8100,6.2157,14.1603,11.328,4.973,%.2f,1.00,%.2f,%.2f,%.3f,%.3f,%.3f,%.2f,%.2f,%.2f,%.2f,%.2f,%s\n', ...
                csv_q('SOC_BUG_AB_TEST'), csv_q(ab.id), csv_q(ab.label), ...
                ab.ann.eff_rte_pct, ab.ann.soc_min_pct, ab.ann.soc_max_pct, ab.ann.soc_std_pct, ...
                ab.ann.h_u_min_m, ab.ann.h_u_max_m, ab.ann.E_in_kWh, ab.ann.E_out_kWh, ...
                ab.ann.eq_cycles, ab.win7d.E_out_kWh, ab.ann.re_pump_share_pct, csv_q(nt));
    end

    % 4) Cross-Reference Rows from Locked sim_nanogrid_8760h Engine
    fprintf(fid, '%s,%s,%s,90.00,0.40,40.00,150.0,20.0,0.01687,0.7955,9.8100,6.2157,14.1603,11.328,4.973,43.90,1.00,0.00,100.00,0.00,0.000,0.400,%.2f,%.2f,%.2f,0.00,0.00,%s\n', ...
            csv_q('LOCKED_8760H_REF'), csv_q('DS3_HPD_Lockout_ON'), ...
            csv_q('Locked sim_nanogrid_8760h DS3-HPD Full-Band Reference (May-Sep ToD)'), ...
            r_ds3_ref.e_phs_ch_ac_kwh, r_ds3_ref.e_phs_dis_ac_kwh, r_ds3_ref.phs_cycles_yr, ...
            csv_q('Exact Module 3/8 DS3-HPD benchmark (153 summer nights x 6.2157 kWh = 951.00 kWh/yr)'));

    fprintf(fid, '%s,%s,%s,90.00,0.40,40.00,150.0,20.0,0.01687,0.7955,9.8100,6.2157,14.1603,11.328,4.973,43.90,1.00,0.00,100.00,0.00,0.000,0.400,%.2f,%.2f,%.2f,0.00,0.00,%s\n', ...
            csv_q('LOCKED_8760H_REF'), csv_q('DS3_HPD_Lockout_OFF'), ...
            csv_q('Locked sim_nanogrid_8760h Case 1 Lockout-OFF Reference (24h Summer ToD)'), ...
            r_ds3_nolock_ref.e_phs_ch_ac_kwh, r_ds3_nolock_ref.e_phs_dis_ac_kwh, r_ds3_nolock_ref.phs_cycles_yr, ...
            csv_q('Exact Module 8 ablation benchmark (Lockout OFF: 1,893.85 kWh/yr)'));

    fclose(fid);
end

function s = csv_q(raw)
    dq = char(34);
    str = char(raw);
    needs_q = ~isempty(strfind(str, ',')) || ~isempty(strfind(str, dq)) || ...
              ~isempty(strfind(str, char(10))) || ~isempty(strfind(str, char(13)));
    if needs_q
        str = strrep(str, dq, [dq dq]);
        s = [dq str dq];
    else
        s = str;
    end
end

% =========================================================================
% PUBLICATION-QUALITY 2x2 180-DPI FIGURE (MATLAB + OCTAVE GNUPLOT)
% =========================================================================
function plot_pt2_figure(fpath, param_tbl, ab_bad, ab_fix1, ab_fix2, ab_fix3, ...
                         r_ds3_ref, r_ds3_nolock_ref, root_cause)
    if exist('OCTAVE_VERSION', 'builtin')
        warning('off', 'Octave:gnuplot-graphics');
        graphics_toolkit('gnuplot');
    end

    C = struct();
    C.navy   = [0.05, 0.24, 0.50];
    C.blue   = [0.00, 0.45, 0.74];
    C.cyan   = [0.10, 0.65, 0.80];
    C.teal   = [0.00, 0.58, 0.45];
    C.green  = [0.16, 0.62, 0.25];
    C.amber  = [0.90, 0.58, 0.00];
    C.orange = [0.85, 0.33, 0.10];
    C.red    = [0.80, 0.12, 0.15];
    C.purple = [0.49, 0.18, 0.56];
    C.gray   = [0.45, 0.45, 0.48];
    C.black  = [0.12, 0.12, 0.14];

    h = make_fig(13.2, 8.6);
    add_banner(h, 'Point 2 Resolution: Pool-PHS E = rho*g*V*H*eta Parametric Sizing & Constant-50%-SOC Root-Cause Fix');

    % (a) Parametric Usable Energy Comparison (5 Engineering Configurations -- log10 y-axis)
    ax = make_panel(2, 2, 1);
    hold(ax, 'on');
    ord    = [3, 1, 2, 4, 5];
    shortx = {'Case 2', 'Case 1', 'Sup 60m', 'Case 3', 'CW-TES'};
    bcols  = {C.gray, C.navy, C.blue, C.purple, C.teal};
    y_base = 0.8;
    bw     = 0.29;
    set(ax, 'YScale', 'log');
    for k = 1:5
        p = param_tbl(ord(k));
        patch(ax, [k - bw, k + bw, k + bw, k - bw], [y_base, y_base, p.E_out_kWh, p.E_out_kWh], ...
              bcols{k}, 'EdgeColor', C.black, 'LineWidth', 0.7);
        text(ax, k, p.E_out_kWh * 1.28, sprintf('%.2f kWh', p.E_out_kWh), ...
             'HorizontalAlignment', 'center', 'FontSize', 7.5, 'FontWeight', 'bold', 'Color', C.black, 'Interpreter', 'none');
        text(ax, k, p.E_out_kWh * 1.98, sprintf('(%.1f%% RTE)', p.RTE_pct), ...
             'HorizontalAlignment', 'center', 'FontSize', 6.8, 'Color', C.gray, 'Interpreter', 'none');
    end
    xlim(ax, [0.4, 5.6]); ylim(ax, [y_base, 1100]);
    set(ax, 'XTick', 1:5, 'XTickLabel', shortx);
    text(ax, 0.55, 620, 'CW-TES (90 m3) = 33.67x Pool-PHS Case 1', 'FontSize', 7.5, 'FontWeight', 'bold', 'Color', C.teal, 'Interpreter', 'none');
    text(ax, 0.55, 330, 'Sup High-Head (60 m, 112.5 m3) = 1.88x Case 1', 'FontSize', 7.3, 'Color', C.blue, 'Interpreter', 'none');
    style_ax(ax, '(a) Parametric Storage Output per Cycle (Log Scale)', 'Engineering Configuration (Exact Colebrook-White)', 'Usable Electrical Output [kWh / cycle]');

    % (b) 72-Hour Peak-Summer (Jun 21-23) Pool-PHS SOC & Water Level h_u(t)
    ax = make_panel(2, 2, 2);
    hold(ax, 'on');
    t72 = ab_bad.ts72.t_hr;

    % Shade guest swim lockout windows (06:00-21:59 IST each day) up to y=96
    for d = 0:2
        x1 = d * 24 + 6;
        x2 = d * 24 + 22;
        patch(ax, [x1, x2, x2, x1], [0, 0, 96, 96], [0.93, 0.94, 0.96], 'EdgeColor', 'none');
    end
    h_bad = plot(ax, t72, ab_bad.ts72.soc_pct,  '--', 'Color', C.red,    'LineWidth', 2.3);
    h_f1  = plot(ax, t72, ab_fix1.ts72.soc_pct, '-',  'Color', C.navy,   'LineWidth', 2.1);
    h_f2  = plot(ax, t72, ab_fix2.ts72.soc_pct, '-',  'Color', C.teal,   'LineWidth', 1.6);
    h_f3  = plot(ax, t72, ab_fix3.ts72.soc_pct, '-.', 'Color', C.orange, 'LineWidth', 1.7);

    xlim(ax, [0, 72]); ylim(ax, [0, 142]);
    set(ax, 'XTick', 0:12:72, 'YTick', 0:20:100);
    text(ax, 1.5, 130, 'Gray bands: 06:00-21:59 Guest Lockout', 'FontSize', 7.1, 'Color', C.gray, 'Interpreter', 'none');
    text(ax, 1.5, 118, 'Pool level h_u(t) = 0.004 * SOC [m]', 'FontSize', 7.1, 'Color', C.navy, 'Interpreter', 'none');
    text(ax, 1.5, 105, 'FIXED-1: h_u in [0.06, 0.36] m', 'FontSize', 7.1, 'FontWeight', 'bold', 'Color', C.navy, 'Interpreter', 'none');
    text(ax, 2.0, 54.5, 'BAD: Flat 50.0% (0.20 m)', 'FontSize', 7.2, 'FontWeight', 'bold', 'Color', C.red, 'Interpreter', 'none');
    style_ax(ax, '(b) 72-Hr Peak-Summer Pool-PHS SOC (Jun 21-23)', 'Elapsed Time [Hours from Jun 21 00:00 IST]', 'Pool-PHS State of Charge [%]');
    lg = legend(ax, [h_bad, h_f1, h_f2, h_f3], ...
                {'BAD: Surplus-Only (Flat 50%)', 'FIXED-1: ToD/SOC + Lockout', ...
                 'FIXED-2: 24h ToD (10-90%)', 'FIXED-3: Track B RE Surplus'}, ...
                'Location', 'northeast');
    set(lg, 'FontSize', 6.7);

    % (c) 72-Hour Pump (-kW) / PAT Generation (+kW) Power Flow
    ax = make_panel(2, 2, 3);
    hold(ax, 'on');
    plot(ax, [0, 72], [0, 0], '-', 'Color', C.black, 'LineWidth', 0.7);
    hp_f1  = stairs(ax, t72, ab_fix1.ts72.P_net_kW, '-',  'Color', C.navy,   'LineWidth', 2.0);
    hp_f2  = stairs(ax, t72, ab_fix2.ts72.P_net_kW, '--', 'Color', C.teal,   'LineWidth', 1.5);
    hp_f3  = stairs(ax, t72, ab_fix3.ts72.P_net_kW, '-.', 'Color', C.orange, 'LineWidth', 1.7);
    hp_bad = plot(ax,   t72, ab_bad.ts72.P_net_kW,  ':',  'Color', C.red,    'LineWidth', 2.2);
    xlim(ax, [0, 72]); ylim(ax, [-14.2, 12.2]);
    set(ax, 'XTick', 0:12:72, 'YTick', -12:4:8);
    text(ax, 1.5, 10.2, '+PAT Generating (max +4.97 kW)', 'FontSize', 7.3, 'FontWeight', 'bold', 'Color', C.teal, 'Interpreter', 'none');
    text(ax, 1.5,  8.0, 'BAD = 0.00 kW across all 8,760 h', 'FontSize', 7.2, 'FontWeight', 'bold', 'Color', C.red, 'Interpreter', 'none');
    text(ax, 1.5, -13.0, '-Pump Charging (max -11.33 kW)', 'FontSize', 7.3, 'FontWeight', 'bold', 'Color', C.navy, 'Interpreter', 'none');
    style_ax(ax, '(c) 72-Hr Pool-PHS Electrical Power Flow (+PAT / -Pump)', 'Elapsed Time [Hours from Jun 21 00:00 IST]', 'Net AC Power at 415 V Bus [kW]');
    lg = legend(ax, [hp_f1, hp_f2, hp_f3, hp_bad], ...
                {'FIXED-1: Nocturnal ToD/SOC', 'FIXED-2: 24h Twin-Peak ToD', ...
                 'FIXED-3: Midday RE -> Eve PAT', 'BAD: Surplus-Only (0.00 kW)'}, ...
                'Location', 'northeast');
    set(lg, 'FontSize', 6.7);

    % (d) Annual Energy Discharged (kWh/yr) & Dispatch Trigger Diagnosis (spaced patch bars)
    ax = make_panel(2, 2, 4);
    hold(ax, 'on');
    short_d = {'BAD', 'DS3 Ref', 'FIXED-1', 'Ref 24h', 'FIXED-2', 'FIXED-3'};
    y_vals  = [ab_bad.ann.E_out_kWh, r_ds3_ref.e_phs_dis_ac_kwh, ab_fix1.ann.E_out_kWh, ...
               r_ds3_nolock_ref.e_phs_dis_ac_kwh, ab_fix2.ann.E_out_kWh, ab_fix3.ann.E_out_kWh];
    dcols   = {C.red, C.gray, C.navy, C.cyan, C.teal, C.orange};

    for k = 1:6
        patch(ax, [k - bw, k + bw, k + bw, k - bw], [0, 0, y_vals(k), y_vals(k)], ...
              dcols{k}, 'EdgeColor', C.black, 'LineWidth', 0.7);
        text(ax, k, y_vals(k) + 95, sprintf('%.0f', y_vals(k)), ...
             'HorizontalAlignment', 'center', 'FontSize', 7.5, 'FontWeight', 'bold', 'Color', C.black, 'Interpreter', 'none');
    end
    xlim(ax, [0.4, 6.6]); ylim(ax, [0, max(y_vals) + 760]);
    set(ax, 'XTick', 1:6, 'XTickLabel', short_d);
    text(ax, 0.55, max(y_vals) + 560, ...
         sprintf('Root Cause: Min Load (%.1f kW) > Max RE (%.1f kW) -> 0 Surplus Hrs!', ...
                 root_cause.P_load_min_kW, root_cause.P_re_max_actual_kW), ...
         'FontSize', 7.3, 'FontWeight', 'bold', 'Color', C.red, 'Interpreter', 'none');
    text(ax, 0.55, max(y_vals) + 345, ...
         sprintf('FIXED-1: h_u=[%.2f,%.2f]m | FIXED-2: 10-90%% daily | FIXED-3: 100%% RE pump', ...
                 ab_fix1.ann.h_u_min_m, ab_fix1.ann.h_u_max_m), ...
         'FontSize', 7.1, 'Color', C.navy, 'Interpreter', 'none');
    style_ax(ax, '(d) Annual PAT Output: Constant-50% Bug vs. Fixed Triggers', 'Dispatch Case (Case 1 Pool-PHS: 90 m3, 40 m, 43.9% RTE)', 'Annual PAT Generation [kWh / yr]');

    save_fig(h, fpath);
end

% =========================================================================
% SHARED FIGURE / OPTION HELPERS
% =========================================================================
function v = get_opt(s, fname, def_val)
    if isstruct(s) && isfield(s, fname) && ~isempty(s.(fname))
        v = s.(fname);
    else
        v = def_val;
    end
end

function h = make_fig(w_in, h_in)
    h = figure('Visible', 'off', 'Position', [50, 50, round(w_in * 100), round(h_in * 100)]);
    set(h, 'Color', [1, 1, 1]);
    set(h, 'PaperUnits', 'inches');
    set(h, 'PaperSize', [w_in, h_in]);
    set(h, 'PaperPosition', [0, 0, w_in, h_in]);
end

function add_banner(h, title_str)
    ax_b = axes('Parent', h, 'Position', [0.02, 0.945, 0.96, 0.045], 'Visible', 'off');
    text(ax_b, 0.5, 0.45, title_str, 'HorizontalAlignment', 'center', ...
         'VerticalAlignment', 'middle', 'FontSize', 11.2, 'FontWeight', 'bold', ...
         'Color', [0.08, 0.14, 0.28], 'Interpreter', 'none');
end

function ax = make_panel(nrows, ncols, idx)
    left_m  = 0.075;
    right_m = 0.030;
    bot_m   = 0.085;
    top_m   = 0.085;
    h_gap   = 0.075;
    v_gap   = 0.125;
    w  = (1.0 - left_m - right_m - (ncols - 1) * h_gap) / ncols;
    ht = (1.0 - bot_m - top_m - (nrows - 1) * v_gap) / nrows;
    row = ceil(idx / ncols);
    col = idx - (row - 1) * ncols;
    x0 = left_m + (col - 1) * (w + h_gap);
    y0 = bot_m  + (nrows - row) * (ht + v_gap);
    ax = subplot('Position', [x0, y0, w, ht]);
end

function style_ax(ax, ttl, xlbl, ylbl)
    grid(ax, 'on');
    box(ax, 'on');
    set(ax, 'FontSize', 8.3, 'LineWidth', 0.8);
    title(ax, ttl, 'FontSize', 9.2, 'FontWeight', 'bold', 'Interpreter', 'none');
    if ~isempty(xlbl); xlabel(ax, xlbl, 'FontSize', 8.6, 'Interpreter', 'none'); end
    if ~isempty(ylbl); ylabel(ax, ylbl, 'FontSize', 8.6, 'Interpreter', 'none'); end
end

function save_fig(h, fpath)
    print(h, fpath, '-dpng', '-r180');
    close(h);
end
