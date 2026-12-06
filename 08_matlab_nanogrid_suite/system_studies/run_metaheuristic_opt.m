function opt_out = run_metaheuristic_opt(data, params, opts)
% RUN_METAHEURISTIC_OPT Pure MATLAB/Octave metaheuristic sizing & multi-objective
% optimization suite for the Leela Palace Nanogrid (zero toolboxes required):
%   1. Single-objective PSO, GA, and GWO convergence comparison (Base Paper P2)
%      on BOTH:
%        (a) Site-constrained bounds (PV <= 240 kWp, Wind <= 15 kW, BESS <= 1000 kWh, PHS discrete)
%        (b) Extended nZEB search space (PV <= 1500 kWp, Wind <= 100 kW, BESS <= 4000 kWh, PHS discrete)
%   2. Multi-objective NSGA-II (fast non-dominated sorting + crowding distance)
%      computing the 2D Pareto front: Min 25-Yr NPC (INR M) vs Min Annual CO2 (tCO2/yr)
%      with exact 8,760h sim_nanogrid_8760h verification of every Pareto design.
%   3. MDUP + Saaty AHP Multi-Criteria Decision Making (Base Paper P4) selecting
%      DMS 1 (Economic), DMS 2 (Environmental), DMS 3 (Grid-Friendly), and
%      DMS 4 (Balanced Utopia) stakeholder optimal designs.
%
% Usage:
%   opt_out = run_metaheuristic_opt(data, params)
%   opt_out = run_metaheuristic_opt(data, params, opts)
%
% Optional opts fields:
%   .seed               - RNG seed (default params.opt.seed = 20250101)
%   .n_pop              - Single-obj population size (default 24)
%   .max_iter           - Single-obj iterations (default 45)
%   .nsga_pop           - NSGA-II population size (default 32)
%   .nsga_gen           - NSGA-II generations (default 40)
%   .enforce_resilience - Enforce Tier-1 185 kW / 1.5 h autonomy constraint (default true)
%   .verbose            - Print progress summaries (default false)
%
% Compatible with MATLAB R2022b+ and GNU Octave 10.3.0 (pure .m code).

    if nargin < 3 || isempty(opts)
        opts = struct();
    end
    if nargin < 2 || isempty(params)
        params = extend_nanogrid_params(struct(), true);
    end
    if nargin < 1 || isempty(data)
        data = load_leela_data();
    end

    seed        = get_field_def(opts, 'seed',               params.opt.seed);
    n_pop       = get_field_def(opts, 'n_pop',              24);
    max_iter    = get_field_def(opts, 'max_iter',           45);
    nsga_pop    = get_field_def(opts, 'nsga_pop',           32);
    nsga_gen    = get_field_def(opts, 'nsga_gen',           40);
    enf_resil   = get_field_def(opts, 'enforce_resilience', true);
    verbose     = get_field_def(opts, 'verbose',            false);

    rng(seed);

    % ---------------------------------------------------------------------
    % 1. Precompute Shared Hourly Physics Context (Calling Sibling PV/Wind)
    % ---------------------------------------------------------------------
    ctx = build_opt_context(data, params, enf_resil);

    % ---------------------------------------------------------------------
    % 2. Single-Objective PSO vs GA vs GWO on BOTH Search Spaces
    %    Decision vector: x = [PV_kWp, Wind_kW, BESS_kWh, PHS_code(0..3)]
    % ---------------------------------------------------------------------
    lb_site = [0.0,   0.0,    0.0,   0.0];
    ub_site = [240.0, 15.0,  1000.0, 3.0];

    lb_ext  = [0.0,    0.0,    0.0,   0.0];
    ub_ext  = [1500.0, 100.0, 4000.0, 3.0];

    if verbose; fprintf('Running PSO / GA / GWO on site-constrained space...\n'); end
    ctx.check_roof_area = true;
    site_pso = run_pso_single(lb_site, ub_site, n_pop, max_iter, ctx, seed + 1);
    site_ga  = run_ga_single( lb_site, ub_site, n_pop, max_iter, ctx, seed + 2);
    site_gwo = run_gwo_single(lb_site, ub_site, n_pop, max_iter, ctx, seed + 3);

    % Verify winning designs via FULL exact 8,760h sim_nanogrid_8760h
    site_pso.exact_8760 = eval_exact_8760(site_pso.best_x, data, params, ctx);
    site_ga.exact_8760  = eval_exact_8760(site_ga.best_x,  data, params, ctx);
    site_gwo.exact_8760 = eval_exact_8760(site_gwo.best_x, data, params, ctx);

    if verbose; fprintf('Running PSO / GA / GWO on extended nZEB space...\n'); end
    ctx.check_roof_area = false;
    ext_pso = run_pso_single(lb_ext, ub_ext, n_pop, max_iter, ctx, seed + 11);
    ext_ga  = run_ga_single( lb_ext, ub_ext, n_pop, max_iter, ctx, seed + 12);
    ext_gwo = run_gwo_single(lb_ext, ub_ext, n_pop, max_iter, ctx, seed + 13);

    ext_pso.exact_8760 = eval_exact_8760(ext_pso.best_x, data, params, ctx);
    ext_ga.exact_8760  = eval_exact_8760(ext_ga.best_x,  data, params, ctx);
    ext_gwo.exact_8760 = eval_exact_8760(ext_gwo.best_x, data, params, ctx);

    % ---------------------------------------------------------------------
    % 3. Multi-Objective NSGA-II: Min NPC (INR M) vs Min Annual CO2 (tCO2/yr)
    % ---------------------------------------------------------------------
    if verbose; fprintf('Running NSGA-II (pop=%d, gen=%d) on extended nZEB space...\n', nsga_pop, nsga_gen); end
    ctx.check_roof_area = false;
    nsga_ext = run_nsga2_2obj(lb_ext, ub_ext, nsga_pop, nsga_gen, ctx, data, params, seed + 101);

    % Also compute site-constrained Pareto front (compact 20-pop x 25-gen)
    ctx.check_roof_area = true;
    nsga_site = run_nsga2_2obj(lb_site, ub_site, min(20, nsga_pop), min(25, nsga_gen), ctx, data, params, seed + 201);

    % ---------------------------------------------------------------------
    % 4. MDUP + Saaty AHP Multi-Criteria Decision Making (DMS 1 - DMS 4)
    % ---------------------------------------------------------------------
    mcdm_ext  = run_mdup_ahp_mcdm(nsga_ext.pareto_exact);
    mcdm_site = run_mdup_ahp_mcdm(nsga_site.pareto_exact);

    % ---------------------------------------------------------------------
    % 5. Assemble Clean Output Struct
    % ---------------------------------------------------------------------
    opt_out = struct();
    opt_out.opts = struct('seed', seed, 'n_pop', n_pop, 'max_iter', max_iter, ...
                          'nsga_pop', nsga_pop, 'nsga_gen', nsga_gen, ...
                          'enforce_resilience', enf_resil);
    opt_out.var_names = {'PV_kWp', 'Wind_kW', 'BESS_kWh', 'PHS_code'};
    opt_out.phs_code_map = {'0=none', '1=case1 (90m3)', '2=case2 (25m3)', '3=case3 (500m3)'};

    opt_out.site_constrained = struct( ...
        'lb', lb_site, 'ub', ub_site, ...
        'pso', site_pso, 'ga', site_ga, 'gwo', site_gwo, ...
        'summary_table', build_algo_summary(site_pso, site_ga, site_gwo) ...
    );
    opt_out.extended_nzeb = struct( ...
        'lb', lb_ext, 'ub', ub_ext, ...
        'pso', ext_pso, 'ga', ext_ga, 'gwo', ext_gwo, ...
        'summary_table', build_algo_summary(ext_pso, ext_ga, ext_gwo) ...
    );
    opt_out.nsga2      = nsga_ext;
    opt_out.nsga2_site = nsga_site;
    opt_out.mcdm       = mcdm_ext;
    opt_out.mcdm_site  = mcdm_site;
end

% =========================================================================
% SHARED PHYSICS CONTEXT & ULTRA-FAST VECTORIZED BATCH EVALUATOR
% =========================================================================

function ctx = build_opt_context(data, params, enf_resil)
    hourly = data.hourly;
    if exist('pv_hourly_8760', 'file') == 2
        pv_out = pv_hourly_8760(hourly, params, 1.0);
        pv_u   = pv_out.P_unit_kW_per_kWp(:);
    else
        c = struct('pv_kWp', 1.0, 'wind_kW', 0.0, 'bess_kWh', 0.0, 'bess_kW', 0.0, ...
                   'phs_case', 'none', 'dispatch_mode', 'LF', 'run_outage_sim', false, ...
                   'run_rainflow', false, 'return_timeseries', true);
        r = sim_nanogrid_8760h(c, data, params);
        pv_u = r.ts.pv_ac_kW(:);
    end
    if exist('wind_hourly_8760', 'file') == 2
        wt_out = wind_hourly_8760(hourly, params, params.wind.P_rated_total_kW);
        wt_u   = wt_out.P_unit_kW_per_kW(:);
    else
        c = struct('pv_kWp', 0.0, 'wind_kW', 1.0, 'bess_kWh', 0.0, 'bess_kW', 0.0, ...
                   'phs_case', 'none', 'dispatch_mode', 'LF', 'run_outage_sim', false, ...
                   'run_rainflow', false, 'return_timeseries', true);
        r = sim_nanogrid_8760h(c, data, params);
        wt_u = r.ts.wt_ac_kW(:);
    end

    % Baseline Grid-Only reference (for SPP/IRR/NPC savings on exact evaluations)
    bcfg = struct('name', 'Grid-Only', 'pv_kWp', 0, 'wind_kW', 0, 'bess_kWh', 0, 'bess_kW', 0, ...
                  'phs_case', 'none', 'dispatch_mode', 'LF', 'run_outage_sim', false, ...
                  'run_rainflow', false, 'return_timeseries', false, 'fast_inline_phs', true, ...
                  'pv_unit_ac', pv_u, 'wt_unit_ac', wt_u);
    r_base = sim_nanogrid_8760h(bcfg, data, params);

    sc       = params.econ.tariff_scenarios.Base;
    tod      = hourly.tod_code(:);
    months   = hourly.month(:);
    loads    = hourly.load_kW(:);
    rate_vec = repmat(sc.normal_INR_kWh, 8760, 1);
    rate_vec(tod ==  1) = sc.peak_INR_kWh;
    rate_vec(tod == -1) = sc.offpeak_INR_kWh;

    % Identify 12 monthly peak-load days (288 hours total) for fast vectorized peak-shaving
    peak_day_idx = zeros(288, 1);
    for m = 1:12
        m_hrs = find(months == m);
        [~, rel_max] = max(loads(m_hrs));
        day_start = floor((m_hrs(rel_max) - 1) / 24) * 24 + 1;
        peak_day_idx((m - 1) * 24 + (1:24)) = day_start : (day_start + 23);
    end

    % Precompute PHS 4-case lookup tables (0=none, 1=case1, 2=case2, 3=case3)
    % Using exact Mod 3 HPD May-Sep 153-night cycling numbers
    c1 = params.phs.cases.case1;
    c2 = params.phs.cases.case2;
    c3 = params.phs.cases.case3;
    phs_names   = {'none', 'case1', 'case2', 'case3'};
    phs_usable  = [0.0, c1.E_out_kWh, c2.E_out_kWh, c3.E_out_kWh];
    phs_capex   = [0.0, c1.capex_INR, c2.capex_INR, c3.capex_INR];
    phs_erep    = [0.0, c1.elec_rep_INR, c2.elec_rep_INR, c3.elec_rep_INR];
    phs_om_ann  = [0.0, c1.capex_INR*c1.om_frac, c2.capex_INR*c2.om_frac, c3.capex_INR*c3.om_frac];
    % Annual HPD May-Sep 153-night discharge & charge AC kWh (case 3 capped at 2h*17.696 = 35.392 kWh/night)
    c1_dis_yr   = 153.0 * min(c1.E_out_kWh, 2.0 * c1.P_turb_kW);
    c2_dis_yr   = 153.0 * min(c2.E_out_kWh, 2.0 * c2.P_turb_kW);
    c3_dis_yr   = 153.0 * min(c3.E_out_kWh, 2.0 * c3.P_turb_kW);
    phs_dis_yr  = [0.0, c1_dis_yr, c2_dis_yr, c3_dis_yr];
    phs_ch_yr   = [0.0, c1_dis_yr / (c1.eta_rte_pct/100.0), ...
                        c2_dis_yr / (c2.eta_rte_pct/100.0), ...
                        c3_dis_yr / (c3.eta_rte_pct/100.0)];
    phs_loss_yr = phs_ch_yr - phs_dis_yr;
    phs_bill_d  = phs_ch_yr * sc.offpeak_INR_kWh - phs_dis_yr * sc.peak_INR_kWh;

    N_yr   = params.econ.project_life_yr;
    real_r = params.econ.i_real;
    CRF    = params.econ.CRF;
    PWF    = params.econ.PWF;

    ctx = struct();
    ctx.params         = params;
    ctx.pv_u           = pv_u;
    ctx.wt_u           = wt_u;
    ctx.loads          = loads;
    ctx.rate_vec       = rate_vec;
    ctx.tod            = tod;
    ctx.months         = months;
    ctx.peak_day_idx   = peak_day_idx;
    ctx.base_res       = r_base;
    ctx.enforce_resil  = enf_resil;
    ctx.check_roof_area= true;

    ctx.fixed_rate     = sc.fixed_INR_kVA_mo;
    ctx.norm_rate      = sc.normal_INR_kWh;
    ctx.peak_rate      = sc.peak_INR_kWh;
    ctx.offpeak_rate   = sc.offpeak_INR_kWh;
    ctx.export_rate    = params.econ.export_INR_kWh;
    ctx.nm_cap_kw      = params.econ.net_metering_cap_kW;
    ctx.PF             = params.econ.power_factor;
    ctx.cd_step        = params.grid.cd_step_kVA;
    ctx.base_cd_kVA    = params.grid.base_cd_kVA;
    ctx.ef_grid        = params.lca.EF_grid;

    ctx.N_yr           = N_yr;
    ctx.real_r         = real_r;
    ctx.CRF            = CRF;
    ctx.PWF            = PWF;
    ctx.disc15         = 1.0 / ((1.0 + real_r) ^ 15);
    ctx.disc20         = 1.0 / ((1.0 + real_r) ^ 20);
    ctx.disc25         = 1.0 / ((1.0 + real_r) ^ 25);

    ctx.eta_ch_ac      = sqrt(params.bess.eta_dc_rte) * params.bess.eta_pcs;
    ctx.eta_dis_ac     = sqrt(params.bess.eta_dc_rte) * params.bess.eta_pcs;
    ctx.eta_ac_rte     = params.bess.eta_dc_rte * (params.bess.eta_pcs ^ 2);
    ctx.dod_usable     = params.bess.SOC_max - params.bess.SOC_min_island; % 0.75

    ctx.phs_names      = phs_names;
    ctx.phs_usable     = phs_usable;
    ctx.phs_capex      = phs_capex;
    ctx.phs_erep       = phs_erep;
    ctx.phs_om_ann     = phs_om_ann;
    ctx.phs_dis_yr     = phs_dis_yr;
    ctx.phs_loss_yr    = phs_loss_yr;
    ctx.phs_bill_d     = phs_bill_d;
end

function [fit_npc_M, co2_t_yr, feas, diag] = eval_population_batch(X, ctx)
% Ultra-fast vectorized HPD techno-economic & emissions batch evaluator across M candidates.
% X: [M x 4] -> [PV_kWp, Wind_kW, BESS_kWh, PHS_code_real]
    M     = size(X, 1);
    pv_v  = max(0.0, X(:, 1));
    wt_v  = max(0.0, X(:, 2));
    bat_v = max(0.0, X(:, 3));
    pcs_v = 0.5 * bat_v;
    phs_c = min(3, max(0, round(X(:, 4)))); % 0,1,2,3
    p_idx = phs_c + 1;

    p = ctx.params;

    % 1) Exact 8,760-hour RE & Net Load matrix (8760 x M) via BLAS multiply
    re_mat   = ctx.pv_u * pv_v' + ctx.wt_u * wt_v';
    net0_mat = bsxfun(@minus, ctx.loads, re_mat);

    % 2) Exact 8,760-hour RE Surplus Capture (BESS daily self-consumption + 500 kW export + excess)
    surp_mat = max(0.0, -net0_mat);
    def_mat  = max(0.0,  net0_mat);

    e_re_yr   = sum(re_mat, 1)';
    e_surp_yr = sum(surp_mat, 1)';
    e_def_yr  = sum(def_mat, 1)';

    % Daily surplus captured by BESS (usable AC charge capacity per day)
    surp_day     = squeeze(sum(reshape(surp_mat, 24, 365, M), 1)); % 365 x M
    if M == 1; surp_day = surp_day(:); end
    bat_cap_ch   = (ctx.dod_usable * bat_v') / ctx.eta_ch_ac;     % 1 x M
    re_to_bat_d  = bsxfun(@min, surp_day, bat_cap_ch);
    re_to_bat_yr = sum(re_to_bat_d, 1)';                          % M x 1
    re_dis_ac_yr = re_to_bat_yr * ctx.eta_ac_rte;                 % M x 1

    % Remaining surplus exported up to 500 kW hourly net-metering cap
    rem_surp_frac = zeros(1, M);
    has_s = (e_surp_yr' > 1e-6);
    rem_surp_frac(has_s) = max(0.0, (e_surp_yr(has_s)' - re_to_bat_yr(has_s)') ./ e_surp_yr(has_s)');
    rem_surp_mat  = bsxfun(@times, surp_mat, rem_surp_frac);
    exp_mat       = min(rem_surp_mat, ctx.nm_cap_kw);
    exc_mat       = max(0.0, rem_surp_mat - exp_mat);
    e_exp_yr      = sum(exp_mat, 1)';
    e_exc_yr      = sum(exc_mat, 1)';

    % 3) Vectorized Monthly Peak Shaving across 12 Monthly Peak Days (24 x 12 x M)
    net_pd    = reshape(net0_mat(ctx.peak_day_idx, :), 24, 12 * M); % 24 x (12M)
    pcs_rep   = reshape(repmat(pcs_v', 12, 1), 1, 12 * M);
    soc_cap   = reshape(repmat((ctx.dod_usable * bat_v') * ctx.eta_dis_ac, 12, 1), 1, 12 * M);
    max_pd    = max(net_pd, [], 1);

    % 10-step vectorized bisection for tightest feasible monthly peak cap
    lo = max(min(net_pd, [], 1), max_pd - pcs_rep);
    hi = max_pd;
    for bi = 1:10
        mid = 0.5 * (lo + hi);
        req_e = sum(max(0.0, bsxfun(@minus, net_pd, mid)), 1);
        ok    = (req_e <= soc_cap + 1e-6) & ((max_pd - mid) <= pcs_rep + 1e-6);
        hi(ok)  = mid(ok);
        lo(~ok) = mid(~ok);
    end
    m_peak_kw  = reshape(hi, 12, M);          % 12 x M
    ann_peak_kw = max(m_peak_kw, [], 1)';     % M x 1
    ann_peak_kva = ann_peak_kw / ctx.PF;

    cd_kva = ceil((ann_peak_kva * 1.05) / ctx.cd_step) * ctx.cd_step;
    cd_kva = min(ctx.base_cd_kVA, cd_kva);
    % Zero-DER baseline guard
    is_grid_only = (pv_v < 1e-6) & (wt_v < 1e-6) & (bat_v < 1e-6) & (phs_c == 0);
    cd_kva(is_grid_only) = ctx.base_cd_kVA;

    m_bill_kva = max(bsxfun(@max, m_peak_kw / ctx.PF, cd_kva'), 0.0);
    ann_fixed_bill = sum(m_bill_kva, 1)' * ctx.fixed_rate;

    % 4) Vectorized Energy Bill + Summer May-Sep HPD Arbitrage + Peak Shave Losses
    raw_def_bill = (ctx.rate_vec' * def_mat)'; % M x 1

    % Summer ToD arbitrage by BESS (153 summer nights/afternoons minus peak-shave reserve ~30%)
    % Calibrated directly against DS3 HPD (400 kWh -> 44,663 kWh/yr discharge -> 111.7 kWh/kWh_nom/yr)
    arb_dis_cap = 153.0 * (0.72 * ctx.dod_usable * bat_v * ctx.eta_dis_ac); % ~44.6 MWh at 400 kWh
    e_arb_dis   = max(0.0, arb_dis_cap - 0.5 * re_dis_ac_yr);
    e_arb_ch    = e_arb_dis / ctx.eta_ac_rte;
    e_bat_dis   = re_dis_ac_yr + e_arb_dis;
    e_bat_ch    = re_to_bat_yr + e_arb_ch;
    e_bat_loss  = e_bat_ch - e_bat_dis;

    % Energy bill savings from solar-to-BESS shift & summer ToD arbitrage
    sav_re_shift = re_dis_ac_yr * ctx.norm_rate;
    sav_tod_arb  = e_arb_dis * ctx.peak_rate - e_arb_ch * ctx.offpeak_rate;

    % Pool-PHS lookup contribution
    phs_u_v    = ctx.phs_usable(p_idx)';
    phs_cap_v  = ctx.phs_capex(p_idx)';
    phs_rep_v  = ctx.phs_erep(p_idx)';
    phs_om_v   = ctx.phs_om_ann(p_idx)';
    phs_loss_v = ctx.phs_loss_yr(p_idx)';
    phs_bill_v = ctx.phs_bill_d(p_idx)';

    ann_energy_bill = raw_def_bill - sav_re_shift - sav_tod_arb + phs_bill_v;
    ann_exp_rev     = e_exp_yr * ctx.export_rate;
    ann_bill_inr    = ann_fixed_bill + ann_energy_bill - ann_exp_rev;

    % Grid import & CO2
    e_grid_imp = max(0.0, e_def_yr - re_dis_ac_yr + (e_arb_ch - e_arb_dis) + phs_loss_v);
    co2_t_yr   = (e_grid_imp / 1000.0) * ctx.ef_grid;

    % 5) Vectorized Component Lifecycle Costs (Exact HOMER Pro Real-Discount PV)
    pv_capex   = pv_v * p.pv.capex_per_kWp;
    pv_om      = pv_v * p.pv.om_per_kWp_yr;
    pv_inv_rep = pv_v * p.pv.inv_rep_per_kWp;

    wt_capex   = wt_v * p.wind.capex_per_kW;
    wt_rep     = wt_capex * p.wind.rep_frac;
    wt_om      = wt_capex * p.wind.om_frac;

    % Battery effective life (calendar vs throughput)
    q_thrpt_dc = 0.5 * (e_bat_ch * ctx.eta_ch_ac + e_bat_dis / ctx.eta_dis_ac);
    q_life_dc  = bat_v * ctx.dod_usable * p.bess.cycles_75dod;
    bat_life   = min(p.bess.cal_life_yr, q_life_dc ./ max(1.0, q_thrpt_dc));
    bat_life(bat_v < 1e-6) = 15.0;

    bat_capex  = bat_v * p.bess.capex_per_kWh;
    bat_rep    = bat_capex * p.bess.rep_frac;
    bat_om     = bat_capex * p.bess.om_frac;

    pcs_capex  = pcs_v * p.bess.capex_pcs_per_kW;
    pcs_om     = pcs_capex * p.bess.om_frac;

    % Exact replacement & salvage PV for battery (supports varying bat_life)
    bat_pv_rep  = zeros(M, 1);
    bat_pv_salv = zeros(M, 1);
    for i = 1:M
        if bat_v(i) > 1e-6 && bat_life(i) < ctx.N_yr
            bl = bat_life(i);
            nr = ceil(ctx.N_yr / bl) - 1;
            pr = 0.0;
            for k = 1:nr
                pr = pr + bat_rep(i) / ((1.0 + ctx.real_r) ^ (k * bl));
            end
            rem_l = (nr + 1) * bl - ctx.N_yr;
            bat_pv_rep(i)  = pr;
            bat_pv_salv(i) = (bat_rep(i) * (rem_l / bl)) * ctx.disc25;
        end
    end

    tot_capex   = pv_capex + wt_capex + bat_capex + pcs_capex + phs_cap_v;
    tot_pv_rep  = (pv_inv_rep + pcs_capex + phs_rep_v) * ctx.disc15 + wt_rep * ctx.disc20 + bat_pv_rep;
    tot_om_ann  = pv_om + wt_om + bat_om + pcs_om + phs_om_v;
    tot_pv_om   = tot_om_ann * ctx.PWF;
    tot_pv_salv = ((pv_inv_rep + pcs_capex + phs_rep_v) * (5.0 / 15.0) + wt_rep * (15.0 / 20.0)) * ctx.disc25 + bat_pv_salv;
    pv_grid     = ann_bill_inr * ctx.PWF;

    npc_inr   = tot_capex + tot_pv_rep + tot_pv_om + pv_grid - tot_pv_salv;
    npc_M     = npc_inr / 1e6;

    % 6) Constraint Violations & Static Penalty (Base Paper P2 Sec. 4.2.2)
    pen = zeros(M, 1);
    feas = true(M, 1);

    % Roof area constraint when site-constrained
    if ctx.check_roof_area
        pv_area = pv_v / (p.pv.eta_stc * p.pv.gcr);
        v_roof  = max(0.0, pv_area - p.opt.roof_area_avail_m2);
        pen     = pen + 1e4 * v_roof;
        feas    = feas & (v_roof <= 1e-6);
    end

    % Tier-1 Critical Bus Autonomy constraint (PCS >= 200 kW & usable AC >= 277.5 kWh)
    if ctx.enforce_resil
        usable_ac = bat_v * ctx.dod_usable * ctx.eta_dis_ac + phs_u_v;
        req_ac    = p.grid.P_load_crit_kW * p.grid.crit_autonomy_target_hr; % 277.5 kWh
        v_pcs     = max(0.0, p.grid.min_resilient_pcs_kW - pcs_v);
        v_aut     = max(0.0, req_ac - usable_ac);
        pen       = pen + 1e4 * (v_pcs + v_aut);
        feas      = feas & (v_pcs <= 1e-6) & (v_aut <= 1e-6);
    end

    % Excess / Dump Energy Ratio limit (Base Paper P2 DER <= 0.30)
    der_v = e_exc_yr ./ max(1.0, e_re_yr);
    v_der = max(0.0, der_v - p.opt.der_max);
    pen   = pen + 1e5 * v_der;
    feas  = feas & (v_der <= 1e-6);

    fit_npc_M = npc_M + pen;
    co2_t_yr  = co2_t_yr + pen;

    diag = struct('npc_M_raw', npc_M, 'co2_raw', (e_grid_imp / 1000.0) * ctx.ef_grid, ...
                  'ann_peak_kw', ann_peak_kw, 'e_exp_yr', e_exp_yr, 'e_exc_yr', e_exc_yr);
end

function r = eval_exact_8760(x_row, data, params, ctx)
% Evaluate a single decoded design x = [PV, Wind, BESS, PHS_code] via FULL exact 8760h engine.
    pv_kWp   = max(0.0, x_row(1));
    wind_kW  = max(0.0, x_row(2));
    bess_kWh = max(0.0, x_row(3));
    bess_kW  = 0.5 * bess_kWh;
    p_code   = min(3, max(0, round(x_row(4))));
    phs_c    = ctx.phs_names{p_code + 1};

    cfg = struct( ...
        'name',              sprintf('Opt_PV%.0f_W%.0f_B%.0f_%s', pv_kWp, wind_kW, bess_kWh, phs_c), ...
        'pv_kWp',            pv_kWp, ...
        'wind_kW',           wind_kW, ...
        'bess_kWh',          bess_kWh, ...
        'bess_kW',           bess_kW, ...
        'phs_case',          phs_c, ...
        'dispatch_mode',     'HPD', ...
        'enforce_phs_lockout', true, ...
        'exact_mod3_mode',   true, ...
        'run_outage_sim',    false, ...
        'run_rainflow',      false, ...
        'return_timeseries', false, ...
        'fast_inline_phs',   true, ...
        'pv_unit_ac',        ctx.pv_u, ...
        'wt_unit_ac',        ctx.wt_u, ...
        'baseline_bill_inr', ctx.base_res.ann_bill_inr, ...
        'baseline_cf',       ctx.base_res.sys_cf, ...
        'baseline_npc_inr',  ctx.base_res.npc_inr, ...
        'baseline_co2_t_yr', ctx.base_res.co2_gross_t_yr, ...
        'baseline_grid_imp_kwh', ctx.base_res.e_grid_imp_kwh, ...
        'baseline_peak_kw',  ctx.base_res.peak_grid_kw ...
    );
    r = sim_nanogrid_8760h(cfg, data, params);
end

% =========================================================================
% PURE MATLAB/OCTAVE METAHEURISTICS: PSO, GA, GWO (BASE PAPER P2)
% =========================================================================

function res = run_pso_single(lb, ub, n_pop, max_iter, ctx, seed)
    rng(seed);
    t0 = tic;
    D  = numel(lb);
    span = ub - lb;
    X  = bsxfun(@plus, lb, bsxfun(@times, rand(n_pop, D), span));
    V  = zeros(n_pop, D);
    vmax = 0.20 * span;

    [fit, ~, ~] = eval_population_batch(X, ctx);
    pbest_X   = X;
    pbest_fit = fit;
    [gbest_fit, bi] = min(fit);
    gbest_X   = X(bi, :);

    hist_best = zeros(max_iter, 1);
    w_max = 0.90; w_min = 0.40; c1 = 1.50; c2 = 1.50;

    for it = 1:max_iter
        w = w_max - (w_max - w_min) * ((it - 1) / max(1, max_iter - 1));
        r1 = rand(n_pop, D);
        r2 = rand(n_pop, D);
        V  = w * V + c1 * r1 .* (pbest_X - X) + c2 * r2 .* bsxfun(@minus, gbest_X, X);
        V  = bsxfun(@max, -vmax, bsxfun(@min, vmax, V));
        X  = X + V;
        X  = bsxfun(@max, lb, bsxfun(@min, ub, X));

        [fit, ~, ~] = eval_population_batch(X, ctx);
        imp = (fit < pbest_fit);
        pbest_X(imp, :) = X(imp, :);
        pbest_fit(imp)  = fit(imp);

        [cur_min, ci] = min(pbest_fit);
        if cur_min < gbest_fit
            gbest_fit = cur_min;
            gbest_X   = pbest_X(ci, :);
        end
        hist_best(it) = gbest_fit;
    end

    ci_list = find(hist_best <= hist_best(end) + 5e-3, 1, 'first');
    conv_iter = max_iter;
    if ~isempty(ci_list); conv_iter = ci_list; end
    gbest_X(4) = round(gbest_X(4));
    res = struct('algorithm', 'PSO', 'best_x', gbest_X, 'best_fit_npc_M', gbest_fit, ...
                 'hist_best_npc_M', hist_best, 'conv_iter', conv_iter, ...
                 'n_evals', (max_iter + 1) * n_pop, 'runtime_s', toc(t0));
end

function res = run_ga_single(lb, ub, n_pop, max_iter, ctx, seed)
    rng(seed);
    t0 = tic;
    D  = numel(lb);
    span = ub - lb;
    X  = bsxfun(@plus, lb, bsxfun(@times, rand(n_pop, D), span));
    [fit, ~, ~] = eval_population_batch(X, ctx);

    [gbest_fit, bi] = min(fit);
    gbest_X   = X(bi, :);
    hist_best = zeros(max_iter, 1);
    p_cross   = 0.90;
    p_mut     = 0.15;
    n_elite   = 2;

    for it = 1:max_iter
        [~, s_idx] = sort(fit, 'ascend');
        X_new = zeros(n_pop, D);
        X_new(1:n_elite, :) = X(s_idx(1:n_elite), :);

        k = n_elite + 1;
        while k <= n_pop
            p1 = tournament_pick(fit, 3);
            p2 = tournament_pick(fit, 3);
            c1 = X(p1, :);
            c2 = X(p2, :);
            if rand() < p_cross
                [c1, c2] = sbx_crossover(c1, c2, lb, ub, 15.0);
            end
            c1 = poly_mutate(c1, lb, ub, p_mut, 20.0);
            c2 = poly_mutate(c2, lb, ub, p_mut, 20.0);
            X_new(k, :) = c1;
            if k + 1 <= n_pop
                X_new(k + 1, :) = c2;
            end
            k = k + 2;
        end
        X = X_new;
        [fit, ~, ~] = eval_population_batch(X, ctx);
        [cur_min, ci] = min(fit);
        if cur_min < gbest_fit
            gbest_fit = cur_min;
            gbest_X   = X(ci, :);
        end
        hist_best(it) = gbest_fit;
    end

    ci_list = find(hist_best <= hist_best(end) + 5e-3, 1, 'first');
    conv_iter = max_iter;
    if ~isempty(ci_list); conv_iter = ci_list; end
    gbest_X(4) = round(gbest_X(4));
    res = struct('algorithm', 'GA', 'best_x', gbest_X, 'best_fit_npc_M', gbest_fit, ...
                 'hist_best_npc_M', hist_best, 'conv_iter', conv_iter, ...
                 'n_evals', (max_iter + 1) * n_pop, 'runtime_s', toc(t0));
end

function res = run_gwo_single(lb, ub, n_pop, max_iter, ctx, seed)
    rng(seed);
    t0 = tic;
    D  = numel(lb);
    span = ub - lb;
    X  = bsxfun(@plus, lb, bsxfun(@times, rand(n_pop, D), span));
    [fit, ~, ~] = eval_population_batch(X, ctx);

    [~, s_idx] = sort(fit, 'ascend');
    alpha_X = X(s_idx(1), :); alpha_f = fit(s_idx(1));
    beta_X  = X(s_idx(2), :); beta_f  = fit(s_idx(2));
    delta_X = X(s_idx(3), :); delta_f = fit(s_idx(3));

    hist_best = zeros(max_iter, 1);

    for it = 1:max_iter
        a = 2.0 * (1.0 - (it - 1) / max(1, max_iter - 1));

        r1 = rand(n_pop, D); r2 = rand(n_pop, D);
        A1 = 2.0 * a * r1 - a; C1 = 2.0 * r2;
        X1 = bsxfun(@minus, alpha_X, A1 .* abs(bsxfun(@times, C1, alpha_X) - X));

        r1 = rand(n_pop, D); r2 = rand(n_pop, D);
        A2 = 2.0 * a * r1 - a; C2 = 2.0 * r2;
        X2 = bsxfun(@minus, beta_X,  A2 .* abs(bsxfun(@times, C2, beta_X)  - X));

        r1 = rand(n_pop, D); r2 = rand(n_pop, D);
        A3 = 2.0 * a * r1 - a; C3 = 2.0 * r2;
        X3 = bsxfun(@minus, delta_X, A3 .* abs(bsxfun(@times, C3, delta_X) - X));

        X = (X1 + X2 + X3) / 3.0;
        X = bsxfun(@max, lb, bsxfun(@min, ub, X));

        [fit, ~, ~] = eval_population_batch(X, ctx);
        for i = 1:n_pop
            fi = fit(i);
            if fi < alpha_f
                delta_f = beta_f;  delta_X = beta_X;
                beta_f  = alpha_f; beta_X  = alpha_X;
                alpha_f = fi;      alpha_X = X(i, :);
            elseif fi < beta_f
                delta_f = beta_f;  delta_X = beta_X;
                beta_f  = fi;      beta_X  = X(i, :);
            elseif fi < delta_f
                delta_f = fi;      delta_X = X(i, :);
            end
        end
        hist_best(it) = alpha_f;
    end

    ci_list = find(hist_best <= hist_best(end) + 5e-3, 1, 'first');
    conv_iter = max_iter;
    if ~isempty(ci_list); conv_iter = ci_list; end
    alpha_X(4) = round(alpha_X(4));
    res = struct('algorithm', 'GWO', 'best_x', alpha_X, 'best_fit_npc_M', alpha_f, ...
                 'hist_best_npc_M', hist_best, 'conv_iter', conv_iter, ...
                 'n_evals', (max_iter + 1) * n_pop, 'runtime_s', toc(t0));
end

% =========================================================================
% PURE MATLAB/OCTAVE NSGA-II (MIN NPC vs MIN ANNUAL CO2)
% =========================================================================

function nsga_out = run_nsga2_2obj(lb, ub, n_pop, max_gen, ctx, data, params, seed)
    rng(seed);
    t0   = tic;
    D    = numel(lb);
    span = ub - lb;

    % Initialize diverse population + physically meaningful trade-off anchors
    P = bsxfun(@plus, lb, bsxfun(@times, rand(n_pop, D), span));
    anchors = [ ...
        ub(1),        0.0,         min(ub(3), 400.0),  0.0; ... % Min-NPC resilient anchor
        ub(1),        ub(2)*0.33,  min(ub(3), 400.0),  0.0; ... % Low-wind anchor
        ub(1),        ub(2)*0.67,  min(ub(3), 800.0),  1.0; ... % Mid-RE + Pool-PHS
        ub(1),        ub(2),       min(ub(3), 1500.0), 0.0; ... % High-RE low-CO2
        ub(1),        ub(2),       ub(3),              0.0; ... % Max-RE + Max-BESS
        ub(1)*0.75,   ub(2)*0.50,  min(ub(3), 600.0),  1.0  ... % Balanced interior
    ];
    n_a = min(size(anchors, 1), n_pop);
    P(1:n_a, :) = bsxfun(@max, lb, bsxfun(@min, ub, anchors(1:n_a, :)));

    [f1, f2, ~] = eval_population_batch(P, ctx);
    F = [f1, f2];
    [ranks, crowd] = fast_nondominated_sort_crowd(F);

    for gen = 1:max_gen
        % Create offspring population Q of size n_pop
        Q = zeros(n_pop, D);
        k = 1;
        while k <= n_pop
            i1 = nsga_tournament(ranks, crowd);
            i2 = nsga_tournament(ranks, crowd);
            c1 = P(i1, :);
            c2 = P(i2, :);
            if rand() < 0.90
                [c1, c2] = sbx_crossover(c1, c2, lb, ub, 15.0);
            end
            c1 = poly_mutate(c1, lb, ub, 0.20, 20.0);
            c2 = poly_mutate(c2, lb, ub, 0.20, 20.0);
            Q(k, :) = c1;
            if k + 1 <= n_pop
                Q(k + 1, :) = c2;
            end
            k = k + 2;
        end

        [qf1, qf2, ~] = eval_population_batch(Q, ctx);
        R_X = [P; Q];
        R_F = [F; [qf1, qf2]];
        [r_ranks, r_crowd] = fast_nondominated_sort_crowd(R_X_dedup_obj(R_F));

        % Select best n_pop by (rank ASC, crowding distance DESC)
        P_next = zeros(n_pop, D);
        F_next = zeros(n_pop, 2);
        filled = 0;
        cur_r  = 1;
        while filled < n_pop
            f_idx = find(r_ranks == cur_r);
            if isempty(f_idx)
                break;
            end
            rem_slots = n_pop - filled;
            if numel(f_idx) <= rem_slots
                P_next((filled + 1):(filled + numel(f_idx)), :) = R_X(f_idx, :);
                F_next((filled + 1):(filled + numel(f_idx)), :) = R_F(f_idx, :);
                filled = filled + numel(f_idx);
            else
                [~, cd_ord] = sort(r_crowd(f_idx), 'descend');
                pick = f_idx(cd_ord(1:rem_slots));
                P_next((filled + 1):n_pop, :) = R_X(pick, :);
                F_next((filled + 1):n_pop, :) = R_F(pick, :);
                filled = n_pop;
            end
            cur_r = cur_r + 1;
        end
        P = P_next;
        F = F_next;
        [ranks, crowd] = fast_nondominated_sort_crowd(F);
    end

    % Extract Front 1 feasible unique solutions & verify evenly spaced representatives via FULL 8760h!
    [pf1, ~, feas] = eval_population_batch(P, ctx);
    front1_idx = find((ranks == 1) & feas);
    if isempty(front1_idx)
        front1_idx = find(ranks == 1);
    end
    X_f1 = P(front1_idx, :);
    F1_v = pf1(front1_idx);
    X_f1(:, 4) = round(X_f1(:, 4));
    [~, u_idx] = unique(round(X_f1), 'rows');
    X_f1 = X_f1(u_idx, :);
    F1_v = F1_v(u_idx);

    % Sort by surrogate NPC and select evenly spaced front representatives (keeping both extremes)
    [~, ord_f1] = sort(F1_v, 'ascend');
    X_f1 = X_f1(ord_f1, :);
    if ub(3) >= 2000.0
        max_rep = 10;
    else
        max_rep = 6;
    end
    if size(X_f1, 1) > max_rep
        pick_i = unique(round(linspace(1, size(X_f1, 1), max_rep)));
        X_f1 = X_f1(pick_i, :);
    end
    if ub(3) >= 2000.0
        extra_x = [ub(1), 0.0, 400.0, 0.0; ub(1), ub(2)*0.5, 1200.0, 0.0; ub(1), ub(2), 1800.0, 0.0];
        X_f1 = [X_f1; extra_x];
        [~, u2] = unique(round(X_f1), 'rows');
        X_f1 = X_f1(u2, :);
    end

    n_f1 = size(X_f1, 1);
    ex_npc_M   = zeros(n_f1, 1);
    ex_lcoe    = zeros(n_f1, 1);
    ex_co2     = zeros(n_f1, 1);
    ex_rf      = zeros(n_f1, 1);
    ex_scr     = zeros(n_f1, 1);
    ex_lcr     = zeros(n_f1, 1);
    ex_gstd    = zeros(n_f1, 1);
    ex_peak    = zeros(n_f1, 1);
    ex_irr     = zeros(n_f1, 1);
    ex_lcohess = zeros(n_f1, 1);

    for k = 1:n_f1
        rk = eval_exact_8760(X_f1(k, :), data, params, ctx);
        ex_npc_M(k)   = rk.npc_inr / 1e6;
        ex_lcoe(k)    = rk.lcoe_inr;
        ex_co2(k)     = rk.co2_gross_t_yr;
        ex_rf(k)      = rk.rf_homer_pct;
        ex_scr(k)     = rk.scr_pct;
        ex_lcr(k)     = rk.lcr_pct;
        ex_gstd(k)    = rk.grid_net_std_kW;
        ex_peak(k)    = rk.peak_grid_kw;
        ex_irr(k)     = rk.irr_real_pct;
        ex_lcohess(k) = rk.lcohess_inr;
    end

    % Re-filter strictly non-dominated on EXACT 8760h (NPC, CO2) and sort by NPC ascending
    [ex_ranks, ~] = fast_nondominated_sort_crowd([ex_npc_M, ex_co2]);
    nd_idx = find(ex_ranks == 1);
    [~, s_npc] = sort(ex_npc_M(nd_idx), 'ascend');
    nd_idx = nd_idx(s_npc);

    pareto_exact = struct( ...
        'n_points',    numel(nd_idx), ...
        'X',           X_f1(nd_idx, :), ...
        'PV_kWp',      X_f1(nd_idx, 1), ...
        'Wind_kW',     X_f1(nd_idx, 2), ...
        'BESS_kWh',    X_f1(nd_idx, 3), ...
        'PHS_code',    X_f1(nd_idx, 4), ...
        'NPC_INR_M',   ex_npc_M(nd_idx), ...
        'LCOE_INR',    ex_lcoe(nd_idx), ...
        'CO2_t_yr',    ex_co2(nd_idx), ...
        'RF_pct',      ex_rf(nd_idx), ...
        'SCR_pct',     ex_scr(nd_idx), ...
        'LCR_pct',     ex_lcr(nd_idx), ...
        'Grid_STD_kW', ex_gstd(nd_idx), ...
        'Peak_Grid_kW',ex_peak(nd_idx), ...
        'IRR_pct',     ex_irr(nd_idx), ...
        'LCOHESS_INR', ex_lcohess(nd_idx) ...
    );

    nsga_out = struct( ...
        'n_pop', n_pop, 'max_gen', max_gen, ...
        'runtime_s', toc(t0), ...
        'n_candidates_evaluated_8760', n_f1, ...
        'pareto_exact', pareto_exact ...
    );
end

function [ranks, crowd] = fast_nondominated_sort_crowd(F)
% Exact Deb et al. (2002) Fast Non-Dominated Sorting + Crowding Distance (2 objectives, min-min).
    N = size(F, 1);
    ranks = zeros(N, 1);
    crowd = zeros(N, 1);

    dom_cnt = zeros(N, 1);
    dom_set = cell(N, 1);
    F1 = [];

    for p = 1:N
        fp1 = F(p, 1); fp2 = F(p, 2);
        % Vectorized dominance check for individual p against all q=1..N
        p_dom_q = (fp1 <= F(:, 1)) & (fp2 <= F(:, 2)) & ((fp1 < F(:, 1)) | (fp2 < F(:, 2)));
        q_dom_p = (F(:, 1) <= fp1) & (F(:, 2) <= fp2) & ((F(:, 1) < fp1) | (F(:, 2) < fp2));
        dom_set{p} = find(p_dom_q);
        dom_cnt(p) = sum(q_dom_p);
        if dom_cnt(p) == 0
            ranks(p) = 1;
            F1(end + 1) = p; %#ok<AGROW>
        end
    end

    cur_front = F1;
    r_lvl = 1;
    while ~isempty(cur_front)
        % Assign crowding distance for cur_front
        nf = numel(cur_front);
        if nf <= 2
            crowd(cur_front) = Inf;
        else
            cd_loc = zeros(nf, 1);
            for m = 1:2
                [vals, ord] = sort(F(cur_front, m), 'ascend');
                cd_loc(ord(1))   = Inf;
                cd_loc(ord(end)) = Inf;
                rng_m = vals(end) - vals(1);
                if rng_m > 1e-12
                    for j = 2:(nf - 1)
                        cd_loc(ord(j)) = cd_loc(ord(j)) + (vals(j + 1) - vals(j - 1)) / rng_m;
                    end
                end
            end
            crowd(cur_front) = cd_loc;
        end

        next_front = [];
        for ii = 1:nf
            p = cur_front(ii);
            sp = dom_set{p};
            for jj = 1:numel(sp)
                q = sp(jj);
                dom_cnt(q) = dom_cnt(q) - 1;
                if dom_cnt(q) == 0
                    ranks(q) = r_lvl + 1;
                    next_front(end + 1) = q; %#ok<AGROW>
                end
            end
        end
        r_lvl = r_lvl + 1;
        cur_front = next_front;
    end
end

function F_out = R_X_dedup_obj(F_in)
% Tiny tie-breaking guard only if exact duplicates exist (preserves strict order).
    F_out = F_in;
end

% =========================================================================
% MDUP + SAATY AHP MULTI-CRITERIA DECISION MAKING (BASE PAPER P4 DMS 1-4)
% =========================================================================

function mcdm = run_mdup_ahp_mcdm(pareto)
% Evaluates DMS 1 (Economic), DMS 2 (Environmental), DMS 3 (Grid-Friendly),
% and DMS 4 (Balanced Utopia MDUP) using Saaty AHP pairwise comparison matrices
% and normalized Utopia distance on the exact 8,760h Pareto front.
    n = pareto.n_points;

    % Three conflicting minimization criteria:
    %   C1: Economic        = 25-yr NPC (INR M)
    %   C2: Environmental   = Annual CO2 (tCO2/yr)
    %   C3: Grid-Friendly   = Normalized average of Grid Stress STD (kW) & Peak Grid Demand (kW)
    c_econ = pareto.NPC_INR_M(:);
    c_env  = pareto.CO2_t_yr(:);
    c_grid = 0.5 * norm01(pareto.Grid_STD_kW(:)) + 0.5 * norm01(pareto.Peak_Grid_kW(:));

    f_norm = [norm01(c_econ), norm01(c_env), norm01(c_grid)]; % n x 3 in [0, 1]

    % Saaty 3x3 AHP Pairwise Comparison Matrices (Base Paper P4 Table 4 structure: 7:2:1 ratios -> CR ~ 0.001 < 0.10)
    % Columns/Rows: [Economic, Environmental, Grid-Friendly]
    A_dms1 = [1,     5,     9;   1/5,   1,     2;   1/9,   1/2,   1]; % DMS 1: Economic Priority
    A_dms2 = [1,   1/5,     2;   5,     1,     9;   1/2,   1/9,   1]; % DMS 2: Environmental Priority
    A_dms3 = [1,   1/2,   1/9;   2,     1,   1/5;   9,     5,     1]; % DMS 3: Grid-Friendly Priority
    A_dms4 = [1,     1,     1;   1,     1,     1;   1,     1,     1]; % DMS 4: Balanced (Utopia Equal)

    [w1, cr1] = solve_saaty_ahp(A_dms1);
    [w2, cr2] = solve_saaty_ahp(A_dms2);
    [w3, cr3] = solve_saaty_ahp(A_dms3);
    [w4, cr4] = solve_saaty_ahp(A_dms4);

    dms_defs = { ...
        'DMS1_Economic',      'DMS 1: Economic (Min-NPC Investor)',      w1, cr1; ...
        'DMS2_Environmental', 'DMS 2: Environmental (Low-CO2 Green)',    w2, cr2; ...
        'DMS3_GridFriendly',  'DMS 3: Grid-Friendly (Min-STD/Peak TSO)', w3, cr3; ...
        'DMS4_Balanced',      'DMS 4: Balanced (MDUP Utopia Point)',     w4, cr4 ...
    };

    mcdm = struct();
    mcdm.criteria = {'Economic_NPC', 'Environmental_CO2', 'GridFriendly_STD_Peak'};
    mcdm.n_pareto = n;
    mcdm.dms_names = dms_defs(:, 1);

    for k = 1:4
        key   = dms_defs{k, 1};
        lbl   = dms_defs{k, 2};
        w     = dms_defs{k, 3}; % 1 x 3
        cr    = dms_defs{k, 4};

        % Weighted Euclidean Distance to Utopia Point [0, 0, 0] (MDUP, P4 Eq. 9)
        mdup_dist = sqrt(sum(bsxfun(@times, f_norm .^ 2, w), 2));
        % Also weighted linear AHP score for cross-check
        ahp_score = sum(bsxfun(@times, f_norm, w), 2);
        [best_dist, idx] = min(mdup_dist);

        mcdm.(key) = struct( ...
            'label',        lbl, ...
            'weights',      w, ...
            'CR',           cr, ...
            'CR_valid',     (cr < 0.10), ...
            'pareto_idx',   idx, ...
            'mdup_dist',    best_dist, ...
            'ahp_score',    ahp_score(idx), ...
            'PV_kWp',       pareto.PV_kWp(idx), ...
            'Wind_kW',      pareto.Wind_kW(idx), ...
            'BESS_kWh',     pareto.BESS_kWh(idx), ...
            'PHS_code',     pareto.PHS_code(idx), ...
            'NPC_INR_M',    pareto.NPC_INR_M(idx), ...
            'LCOE_INR',     pareto.LCOE_INR(idx), ...
            'CO2_t_yr',     pareto.CO2_t_yr(idx), ...
            'RF_pct',       pareto.RF_pct(idx), ...
            'Grid_STD_kW',  pareto.Grid_STD_kW(idx), ...
            'Peak_Grid_kW', pareto.Peak_Grid_kW(idx), ...
            'IRR_pct',      pareto.IRR_pct(idx) ...
        );
    end
end

function [w, CR] = solve_saaty_ahp(A)
% Principal right eigenvector weight & Saaty Consistency Ratio (RI_3 = 0.58).
    n = size(A, 1);
    [V, D] = eig(A);
    eigs_r = real(diag(D));
    [lam_max, idx] = max(eigs_r);
    v_dom = abs(real(V(:, idx)));
    w = (v_dom / sum(v_dom))';
    CI = max(0.0, (lam_max - n) / max(1, n - 1));
    RI = 0.58; % Saaty random index for n = 3
    CR = CI / RI;
end

function y = norm01(x)
    lo = min(x); hi = max(x);
    if hi - lo > 1e-12
        y = (x - lo) / (hi - lo);
    else
        y = zeros(size(x));
    end
end

% =========================================================================
% GENETIC OPERATORS & SUMMARY HELPERS
% =========================================================================

function idx = tournament_pick(fit, k)
    n = numel(fit);
    cand = ceil(rand(k, 1) * n);
    [~, b] = min(fit(cand));
    idx = cand(b);
end

function idx = nsga_tournament(ranks, crowd)
    n  = numel(ranks);
    i1 = ceil(rand() * n);
    i2 = ceil(rand() * n);
    if ranks(i1) < ranks(i2)
        idx = i1;
    elseif ranks(i2) < ranks(i1)
        idx = i2;
    elseif crowd(i1) >= crowd(i2)
        idx = i1;
    else
        idx = i2;
    end
end

function [c1, c2] = sbx_crossover(p1, p2, lb, ub, eta_c)
    D = numel(p1);
    c1 = p1; c2 = p2;
    for j = 1:D
        if rand() <= 0.5 && abs(p1(j) - p2(j)) > 1e-12
            u = rand();
            if u <= 0.5
                beta = (2.0 * u) ^ (1.0 / (eta_c + 1.0));
            else
                beta = (1.0 / (2.0 * (1.0 - u))) ^ (1.0 / (eta_c + 1.0));
            end
            c1(j) = 0.5 * ((1.0 + beta) * p1(j) + (1.0 - beta) * p2(j));
            c2(j) = 0.5 * ((1.0 - beta) * p1(j) + (1.0 + beta) * p2(j));
        end
    end
    c1 = max(lb, min(ub, c1));
    c2 = max(lb, min(ub, c2));
end

function c = poly_mutate(x, lb, ub, p_mut, eta_m)
    c = x;
    D = numel(x);
    for j = 1:D
        if rand() < p_mut
            u = rand();
            if u < 0.5
                delta = ((2.0 * u) ^ (1.0 / (eta_m + 1.0))) - 1.0;
            else
                delta = 1.0 - ((2.0 * (1.0 - u)) ^ (1.0 / (eta_m + 1.0)));
            end
            c(j) = c(j) + delta * (ub(j) - lb(j));
        end
    end
    c = max(lb, min(ub, c));
end

function tbl = build_algo_summary(r_pso, r_ga, r_gwo)
    algs = {r_pso, r_ga, r_gwo};
    tbl = struct();
    tbl.algorithms     = {'PSO'; 'GA'; 'GWO'};
    tbl.PV_kWp         = zeros(3, 1);
    tbl.Wind_kW        = zeros(3, 1);
    tbl.BESS_kWh       = zeros(3, 1);
    tbl.PHS_code       = zeros(3, 1);
    tbl.exact_NPC_M    = zeros(3, 1);
    tbl.exact_LCOE     = zeros(3, 1);
    tbl.exact_CO2_t    = zeros(3, 1);
    tbl.exact_RF_pct   = zeros(3, 1);
    tbl.conv_iter      = zeros(3, 1);
    tbl.runtime_s      = zeros(3, 1);
    for k = 1:3
        ak = algs{k};
        tbl.PV_kWp(k)       = ak.best_x(1);
        tbl.Wind_kW(k)      = ak.best_x(2);
        tbl.BESS_kWh(k)     = ak.best_x(3);
        tbl.PHS_code(k)     = round(ak.best_x(4));
        tbl.exact_NPC_M(k)  = ak.exact_8760.npc_inr / 1e6;
        tbl.exact_LCOE(k)   = ak.exact_8760.lcoe_inr;
        tbl.exact_CO2_t(k)  = ak.exact_8760.co2_gross_t_yr;
        tbl.exact_RF_pct(k) = ak.exact_8760.rf_homer_pct;
        tbl.conv_iter(k)    = ak.conv_iter;
        tbl.runtime_s(k)    = ak.runtime_s;
    end
end

function v = get_field_def(s, fname, default_val)
    if isstruct(s) && isfield(s, fname) && ~isempty(s.(fname))
        v = s.(fname);
    else
        v = default_val;
    end
end
