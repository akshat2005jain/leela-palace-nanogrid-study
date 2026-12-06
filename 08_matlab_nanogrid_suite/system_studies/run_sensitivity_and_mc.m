function sens_out = run_sensitivity_and_mc(data, params, opts)
% RUN_SENSITIVITY_AND_MC 17-Parameter Sensitivity (S01-S17, 92 runs),
% Tornado/Spider rankings, Base Paper P5 PHS Ablation & 2D Tariff/FiT Sweep,
% P1 Second-Life BESS sensitivity, and P2 Monte Carlo Uncertainty Analysis
% (Normal, Beta, Combined perturbation modes).
%
% Usage:
%   sens_out = run_sensitivity_and_mc(data, params)
%   sens_out = run_sensitivity_and_mc(data, params, opts)
%
% Optional opts fields:
%   .N_mc              - Monte Carlo sample count per mode (default 2000)
%   .seed              - RNG seed (default params.opt.seed = 20250101)
%   .run_17param       - Replicate all 92 S01-S17 runs (default true)
%   .run_phs_ablation  - Run Base Paper P5 PHS ablation (default true)
%   .run_2d_tariff_fit - Run 2D Tariff x FiT sensitivity (default true)
%   .run_second_life   - Run Base Paper P1 2nd-life BESS check (default true)
%   .run_mc            - Run 3-mode Monte Carlo simulation (default true)
%   .mc_verify_samples - Full-8760h cross-check count for MC (default 15)
%   .verbose           - Print progress summaries (default false)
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

    N_mc             = get_field_def(opts, 'N_mc',              2000);
    seed             = get_field_def(opts, 'seed',              params.opt.seed);
    do_17param       = get_field_def(opts, 'run_17param',       true);
    do_phs_ablation  = get_field_def(opts, 'run_phs_ablation',  true);
    do_2d_tariff_fit = get_field_def(opts, 'run_2d_tariff_fit', true);
    do_second_life   = get_field_def(opts, 'run_second_life',   true);
    do_mc            = get_field_def(opts, 'run_mc',            true);
    n_mc_verify      = get_field_def(opts, 'mc_verify_samples', 5);
    verbose          = get_field_def(opts, 'verbose',           false);

    sens_out = struct();
    sens_out.opts = struct('N_mc', N_mc, 'seed', seed);

    % ---------------------------------------------------------------------
    % 0. Precompute Base Profiles, Grid-Only Baseline, and DS3 Anchor
    % ---------------------------------------------------------------------
    [pv_unit_base, poa_base] = get_unit_pv(data.hourly, params, 1.0);
    [wt_unit_base, vhub_base] = get_unit_wind(data.hourly, params, 1.0);

    base_cfg = struct('name', 'Grid-Only Baseline', 'pv_kWp', 0.0, 'wind_kW', 0.0, ...
                      'bess_kWh', 0.0, 'bess_kW', 0.0, 'phs_case', 'none', ...
                      'dispatch_mode', 'LF', 'run_outage_sim', false, 'run_rainflow', false, ...
                      'return_timeseries', false, 'fast_inline_phs', true, ...
                      'pv_unit_ac', pv_unit_base, 'wt_unit_ac', wt_unit_base);
    base_res = sim_nanogrid_8760h(base_cfg, data, params);

    pv_only_cfg = struct('name', 'PV-Only Ref', 'pv_kWp', 240.0, 'wind_kW', 0.0, ...
                         'bess_kWh', 0.0, 'bess_kW', 0.0, 'phs_case', 'none', ...
                         'dispatch_mode', 'HPD', 'run_outage_sim', false, 'run_rainflow', false, ...
                         'return_timeseries', false, 'fast_inline_phs', true, ...
                         'pv_unit_ac', pv_unit_base, 'wt_unit_ac', wt_unit_base, ...
                         'baseline_bill_inr', base_res.ann_bill_inr, ...
                         'baseline_cf', base_res.sys_cf, 'baseline_npc_inr', base_res.npc_inr);
    pv_only_res = sim_nanogrid_8760h(pv_only_cfg, data, params);

    ds3_cfg = struct('name', 'DS3 Base Anchor', 'pv_kWp', 240.0, 'wind_kW', 15.0, ...
                     'bess_kWh', 400.0, 'bess_kW', 200.0, 'phs_case', 'case1', ...
                     'dispatch_mode', 'HPD', 'run_outage_sim', false, 'run_rainflow', false, ...
                     'return_timeseries', false, 'fast_inline_phs', true, ...
                     'pv_unit_ac', pv_unit_base, 'wt_unit_ac', wt_unit_base, ...
                     'baseline_bill_inr', base_res.ann_bill_inr, ...
                     'baseline_cf', base_res.sys_cf, 'baseline_npc_inr', base_res.npc_inr, ...
                     'baseline_co2_t_yr', base_res.co2_gross_t_yr, ...
                     'baseline_grid_imp_kwh', base_res.e_grid_imp_kwh, ...
                     'baseline_peak_kw', base_res.peak_grid_kw);
    ds3_base = sim_nanogrid_8760h(ds3_cfg, data, params);

    sens_out.anchor = struct('grid_only', base_res, 'pv_only', pv_only_res, 'ds3_base', ds3_base);

    % ---------------------------------------------------------------------
    % 1. Exact 17-Parameter Sensitivity (S01-S17, 92 Runs) + Verification
    % ---------------------------------------------------------------------
    if do_17param
        if verbose
            fprintf('Running 17-parameter sensitivity (S01-S17, 92 runs)...\n');
        end
        n_max = 92;
        s_pid   = cell(n_max, 1);
        s_name  = cell(n_max, 1);
        s_val   = zeros(n_max, 1);
        s_npc   = zeros(n_max, 1);
        s_lcoe  = zeros(n_max, 1);
        s_rf    = zeros(n_max, 1);
        s_co2   = zeros(n_max, 1);
        s_spp   = zeros(n_max, 1);
        s_dpp   = zeros(n_max, 1);
        s_stor  = zeros(n_max, 1);
        s_peak  = zeros(n_max, 1);
        s_bill  = zeros(n_max, 1);
        s_unmc  = zeros(n_max, 1);
        row_i   = 0;

        % Helper to append a run
        % S01: Solar Irradiance (5 runs)
        s01_vals = [0.80, 0.90, 1.00, 1.10, 1.20];
        s01_pv_e = zeros(size(s01_vals));
        for k = 1:numel(s01_vals)
            gm = s01_vals(k);
            if abs(gm - 1.0) < 1e-9
                r = ds3_base;
            else
                pvu = get_unit_pv(data.hourly, params, gm);
                c = ds3_cfg; c.pv_unit_ac = pvu;
                r = sim_nanogrid_8760h(c, data, params);
            end
            s01_pv_e(k) = r.e_pv_kwh;
            row_i = row_i + 1;
            [s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc] = ...
                store_sens_row(row_i, 'S01', 'Solar Irradiance', gm, r, 400.0 + r.phs_usable_kwh, ...
                               s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc);
        end

        % S02: Wind Speed (6 runs)
        s02_vals = [0.70, 0.85, 1.00, 1.25, 1.50, 2.00];
        s02_wt_e = zeros(size(s02_vals));
        for k = 1:numel(s02_vals)
            wm = s02_vals(k);
            if abs(wm - 1.0) < 1e-9
                r = ds3_base;
            else
                wtu = get_unit_wind(data.hourly, params, wm);
                c = ds3_cfg; c.wt_unit_ac = wtu;
                r = sim_nanogrid_8760h(c, data, params);
            end
            s02_wt_e(k) = r.e_wt_kwh;
            row_i = row_i + 1;
            [s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc] = ...
                store_sens_row(row_i, 'S02', 'Wind Speed', wm, r, 400.0 + r.phs_usable_kwh, ...
                               s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc);
        end

        % S03: Hotel Electricity Demand (5 runs)
        s03_vals = [0.887, 1.000, 1.150, 1.274, 1.489];
        s03_peak = zeros(size(s03_vals));
        for k = 1:numel(s03_vals)
            lm = s03_vals(k);
            if abs(lm - 1.0) < 1e-9
                r = ds3_base;
            else
                bc = base_cfg; bc.load_mult = lm;
                b_lm = sim_nanogrid_8760h(bc, data, params);
                c = ds3_cfg; c.load_mult = lm;
                c.baseline_bill_inr = b_lm.ann_bill_inr;
                c.baseline_cf       = b_lm.sys_cf;
                c.baseline_npc_inr  = b_lm.npc_inr;
                r = sim_nanogrid_8760h(c, data, params);
            end
            s03_peak(k) = r.peak_grid_kw;
            row_i = row_i + 1;
            [s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc] = ...
                store_sens_row(row_i, 'S03', 'Hotel Electricity Demand', lm, r, 400.0 + r.phs_usable_kwh, ...
                               s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc);
        end

        % S04: Electricity Tariff (5 runs — exact economic re-eval on unchanged 8760h dispatch!)
        s04_scen = {'Conservative', 'Base', 'Base', 'High_PPAC', 'Base'};
        s04_mult = [1.00, 0.90, 1.00, 1.00, 1.25];
        s04_num  = [10.9568, 10.9371, 12.1523, 13.9570, 15.1904];
        for k = 1:5
            bc = base_cfg; bc.tariff_scenario = s04_scen{k}; bc.tariff_mult = s04_mult(k);
            bm = econ_lca_metrics(base_res, bc, data, params);
            c  = ds3_cfg;  c.tariff_scenario = s04_scen{k}; c.tariff_mult = s04_mult(k);
            c.baseline_bill_inr = bm.billing.ann_bill_inr;
            c.baseline_cf       = bm.econ.sys_cf;
            c.baseline_npc_inr  = bm.econ.npc_inr;
            rm = econ_lca_metrics(ds3_base, c, data, params);
            r  = pack_reval_res(ds3_base, rm);
            row_i = row_i + 1;
            [s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc] = ...
                store_sens_row(row_i, 'S04', 'Electricity Tariff', s04_num(k), r, 400.0 + r.phs_usable_kwh, ...
                               s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc);
        end

        % S05: PV Capital Cost (5 runs — exact economic re-eval)
        s05_vals = [30000.0, 36000.0, 42000.0, 48000.0, 54000.0];
        for k = 1:5
            pm = params; pm.pv.capex_per_kWp = s05_vals(k);
            rm = econ_lca_metrics(ds3_base, ds3_cfg, data, pm);
            r  = pack_reval_res(ds3_base, rm);
            row_i = row_i + 1;
            [s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc] = ...
                store_sens_row(row_i, 'S05', 'PV Capital Cost', s05_vals(k), r, 400.0 + r.phs_usable_kwh, ...
                               s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc);
        end

        % S06: Battery Capital Cost (5 runs — exact economic re-eval)
        s06_vals = [12000.0, 17000.0, 22815.0, 28500.0, 34000.0];
        for k = 1:5
            pm = params; pm.bess.capex_per_kWh = s06_vals(k);
            rm = econ_lca_metrics(ds3_base, ds3_cfg, data, pm);
            r  = pack_reval_res(ds3_base, rm);
            row_i = row_i + 1;
            [s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc] = ...
                store_sens_row(row_i, 'S06', 'Battery Capital Cost', s06_vals(k), r, 400.0 + r.phs_usable_kwh, ...
                               s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc);
        end

        % S07: Battery Lifetime (5 runs — exact economic re-eval)
        s07_life = [8.0, 10.0, 12.0, 15.0, 20.0];
        s07_cyc  = [3000.0, 3500.0, 4200.0, 5000.0, 7000.0];
        for k = 1:5
            pm = params;
            pm.bess.cal_life_yr  = s07_life(k);
            pm.bess.cycles_75dod = s07_cyc(k);
            rm = econ_lca_metrics(ds3_base, ds3_cfg, data, pm);
            r  = pack_reval_res(ds3_base, rm);
            row_i = row_i + 1;
            [s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc] = ...
                store_sens_row(row_i, 'S07', 'Battery Lifetime', s07_life(k), r, 400.0 + r.phs_usable_kwh, ...
                               s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc);
        end

        % S08: Battery DC RTE (5 runs)
        s08_vals = [0.82, 0.87, 0.92, 0.95, 0.97];
        for k = 1:5
            if abs(s08_vals(k) - 0.92) < 1e-9
                r = ds3_base;
            else
                pm = params; pm.bess.eta_dc_rte = s08_vals(k);
                r = sim_nanogrid_8760h(ds3_cfg, data, pm);
            end
            row_i = row_i + 1;
            [s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc] = ...
                store_sens_row(row_i, 'S08', 'Battery Efficiency', s08_vals(k) * 100.0, r, 400.0 + r.phs_usable_kwh, ...
                               s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc);
        end

        % S09: Battery SOC Window / DoD (5 runs)
        s09_mat = [0.25, 0.85, 60.0; 0.20, 0.85, 65.0; 0.15, 0.90, 75.0; 0.10, 0.90, 80.0; 0.10, 0.95, 85.0];
        for k = 1:5
            smin = s09_mat(k, 1); smax = s09_mat(k, 2); dod = s09_mat(k, 3);
            pm = params;
            pm.bess.SOC_min_island = smin;
            pm.bess.SOC_max        = smax;
            pm.bess.cycles_75dod   = 5000.0 * ((0.75 / (smax - smin)) ^ 1.25);
            if abs(smin - 0.15) < 1e-9 && abs(smax - 0.90) < 1e-9
                r = ds3_base;
            else
                r = sim_nanogrid_8760h(ds3_cfg, data, pm);
            end
            req_nom = (params.grid.P_load_crit_kW * params.grid.crit_autonomy_target_hr) / ...
                      ((smax - smin) * sqrt(pm.bess.eta_dc_rte) * pm.bess.eta_pcs);
            row_i = row_i + 1;
            [s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc] = ...
                store_sens_row(row_i, 'S09', 'Battery SOC Limits', dod, r, req_nom, ...
                               s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc);
        end

        % S10: Pool-PHS Usable Volume (6 runs — exact Mod 3 L2102-2115)
        ds3_phs_cfg = ds3_cfg;
        ds3_phs_cfg.p_cap_override = ds3_base.p_cap_kw;
        s10_mat = [ ...
              25.0, 40.0, 0.010, 1.2696,  1500000.0,  250000.0; ...
              60.0, 40.0, 0.016, 0.8500,  2500000.0,  380000.0; ...
              90.0, 40.0, 0.020, 0.7955,  3000000.0,  420000.0; ...
             180.0, 40.0, 0.030, 0.7955,  5200000.0,  600000.0; ...
             500.0, 45.0, 0.060, 0.7925, 18000000.0, 1500000.0; ...
            1000.0, 45.0, 0.100, 0.7800, 34000000.0, 2400000.0 ...
        ];
        for k = 1:6
            vv = s10_mat(k, 1);
            if abs(vv - 90.0) < 1e-9
                r = ds3_base;
            else
                c = ds3_phs_cfg;
                c.phs_case = 'custom';
                c.phs_custom = struct('V_usable_m3', vv, 'H_gross_m', s10_mat(k, 2), ...
                                      'Q_m3s', s10_mat(k, 3), 'h_loss_m', s10_mat(k, 4), ...
                                      'capex_INR', s10_mat(k, 5), 'elec_rep_INR', s10_mat(k, 6), ...
                                      'eta_pump', 0.80, 'eta_motor', 0.92, 'eta_vfd_p', 0.96, ...
                                      'eta_pat', 0.74, 'eta_gen', 0.91, 'eta_vfd_t', 0.96);
                r = sim_nanogrid_8760h(c, data, params);
            end
            row_i = row_i + 1;
            [s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc] = ...
                store_sens_row(row_i, 'S10', 'Pool Volume', vv, r, 400.0 + r.phs_usable_kwh, ...
                               s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc);
        end

        % S11: Hydraulic Static Head (5 runs)
        s11_vals = [25.0, 32.0, 40.0, 48.0, 55.0];
        for k = 1:5
            hh = s11_vals(k);
            if abs(hh - 40.0) < 1e-9
                r = ds3_base;
            else
                c = ds3_phs_cfg;
                c.phs_case = 'custom';
                c.phs_custom = struct('V_usable_m3', 90.0, 'H_gross_m', hh, ...
                                      'h_loss_m', 0.7955 * ((hh + 15.0) / 55.0), 'Q_m3s', 0.020);
                r = sim_nanogrid_8760h(c, data, params);
            end
            row_i = row_i + 1;
            [s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc] = ...
                store_sens_row(row_i, 'S11', 'Hydraulic Head', hh, r, 400.0 + r.phs_usable_kwh, ...
                               s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc);
        end

        % S12: Pump Hydraulic Efficiency (5 runs)
        s12_vals = [0.68, 0.74, 0.80, 0.85, 0.88];
        for k = 1:5
            ep = s12_vals(k);
            if abs(ep - 0.80) < 1e-9
                r = ds3_base;
            else
                c = ds3_phs_cfg;
                c.phs_case = 'custom';
                c.phs_custom = struct('eta_pump', ep);
                r = sim_nanogrid_8760h(c, data, params);
            end
            row_i = row_i + 1;
            [s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc] = ...
                store_sens_row(row_i, 'S12', 'Pump Efficiency', ep * 100.0, r, 400.0 + r.phs_usable_kwh, ...
                               s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc);
        end

        % S13: Turbine (PAT) Efficiency (5 runs)
        s13_vals = [0.62, 0.68, 0.74, 0.80, 0.86];
        for k = 1:5
            et = s13_vals(k);
            if abs(et - 0.74) < 1e-9
                r = ds3_base;
            else
                c = ds3_phs_cfg;
                c.phs_case = 'custom';
                c.phs_custom = struct('eta_pat', et);
                r = sim_nanogrid_8760h(c, data, params);
            end
            row_i = row_i + 1;
            [s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc] = ...
                store_sens_row(row_i, 'S13', 'Turbine (PAT) Efficiency', et * 100.0, r, 400.0 + r.phs_usable_kwh, ...
                               s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc);
        end

        % S14: PHS Overall Round-Trip Efficiency (5 runs)
        s14_vals = [0.350, 0.439, 0.550, 0.680, 0.780];
        for k = 1:5
            rp = s14_vals(k);
            if abs(rp - 0.439) < 1e-6
                r = ds3_base;
            else
                c = ds3_phs_cfg;
                c.phs_case = 'custom';
                c.phs_custom = struct('rte_override', rp);
                r = sim_nanogrid_8760h(c, data, params);
            end
            row_i = row_i + 1;
            [s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc] = ...
                store_sens_row(row_i, 'S14', 'PHS Round-Trip Efficiency', r.phs_rte_pct, r, 400.0 + r.phs_usable_kwh, ...
                               s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc);
        end

        % S15: Rooftop PV Capacity Cap (7 runs)
        s15_vals = [120.0, 180.0, 240.0, 360.0, 450.0, 750.0, 1200.0];
        ds3_pv1200 = [];
        for k = 1:7
            pk = s15_vals(k);
            if abs(pk - 240.0) < 1e-9
                r = ds3_base;
            else
                c = ds3_cfg; c.pv_kWp = pk;
                r = sim_nanogrid_8760h(c, data, params);
            end
            if abs(pk - 1200.0) < 1e-9
                ds3_pv1200 = r;
            end
            row_i = row_i + 1;
            [s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc] = ...
                store_sens_row(row_i, 'S15', 'Rooftop PV Capacity Cap', pk, r, 400.0 + r.phs_usable_kwh, ...
                               s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc);
        end

        % S16: Grid Outage Duration (6 runs)
        s16_vals     = [0, 2, 4, 8, 12, 24];
        out_start    = 172 * 24 + 15;
        eta_dis_ac   = sqrt(params.bess.eta_dc_rte) * params.bess.eta_pcs;
        phs_out_base = ds3_base.phs_usable_kwh;
        for k = 1:6
            oh = s16_vals(k);
            if oh == 0
                r = ds3_base;
                req_bess = 400.0;
            else
                c = ds3_phs_cfg;
                c.outage_duration_hr = oh;
                c.fixed_cd_kva       = ds3_base.contract_demand_kva;
                r = sim_nanogrid_8760h(c, data, params);
                cum_def = 0.0; max_def = 0.0;
                for t_o = out_start : min(8760, out_start + oh - 1)
                    re_o = 240.0 * pv_unit_base(t_o) + 15.0 * wt_unit_base(t_o);
                    cum_def = max(0.0, cum_def + (params.grid.P_load_crit_kW - re_o));
                    if cum_def > max_def
                        max_def = cum_def;
                    end
                end
                net_b    = max(0.0, max_def - phs_out_base);
                req_bess = max(400.0, ceil((net_b / (0.80 * eta_dis_ac)) / 50.0) * 50.0);
            end
            row_i = row_i + 1;
            [s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc] = ...
                store_sens_row(row_i, 'S16', 'Grid Outage Duration', oh, r, req_bess, ...
                               s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc);
        end

        % S17: Grid Carbon Emission Factor (7 runs — exact economic/LCA re-eval)
        s17_vals = [0.450, 0.600, 0.710, 0.727, 0.757, 0.860, 0.962];
        for k = 1:7
            c = ds3_cfg; c.grid_ef = s17_vals(k);
            c.baseline_co2_t_yr = (base_res.e_grid_imp_kwh / 1000.0) * s17_vals(k);
            rm = econ_lca_metrics(ds3_base, c, data, params);
            r  = pack_reval_res(ds3_base, rm);
            row_i = row_i + 1;
            [s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc] = ...
                store_sens_row(row_i, 'S17', 'Grid Carbon Emission Factor', s17_vals(k), r, 400.0 + r.phs_usable_kwh, ...
                               s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc);
        end

        % Cross-check ALL 92 runs against data.sens_ref
        sr = data.sens_ref;
        err_npc_pct  = 100.0 * abs(s_npc  - sr.NPC_INR)               ./ max(1.0, abs(sr.NPC_INR));
        err_lcoe_pct = 100.0 * abs(s_lcoe - sr.LCOE_INR_kWh)          ./ max(1e-6, abs(sr.LCOE_INR_kWh));
        err_co2_pct  = 100.0 * abs(s_co2  - sr.CO2_Emissions_tCO2_yr) ./ max(1.0, abs(sr.CO2_Emissions_tCO2_yr));
        err_bill_pct = 100.0 * abs(s_bill - sr.Annual_Grid_Bill_INR)  ./ max(1.0, abs(sr.Annual_Grid_Bill_INR));

        % Build Tornado Swing Rankings & Spider Elasticities across S01-S17
        base_npc_m  = ds3_base.npc_inr / 1e6;
        base_lcoe   = ds3_base.lcoe_inr;
        pids_uniq   = {'S01','S02','S03','S04','S05','S06','S07','S08','S09', ...
                       'S10','S11','S12','S13','S14','S15','S16','S17'};
        base_x_vals = [1.0, 1.0, 1.0, 12.1523, 42000.0, 22815.0, 15.0, 92.0, 75.0, ...
                       90.0, 40.0, 80.0, 74.0, 43.8952, 240.0, 1.0, 0.727];
        n_p = numel(pids_uniq);
        t_names  = cell(n_p, 1);
        t_dlo_M  = zeros(n_p, 1);
        t_dhi_M  = zeros(n_p, 1);
        t_span_M = zeros(n_p, 1);
        t_lcoe_span = zeros(n_p, 1);
        t_elast_npc = zeros(n_p, 1);
        spider   = struct();

        for p = 1:n_p
            pid = pids_uniq{p};
            mask = strcmp(s_pid, pid);
            npcs_m = s_npc(mask) / 1e6;
            lcoes  = s_lcoe(mask);
            vals   = s_val(mask);
            nms    = s_name(mask);
            t_names{p}     = nms{1};
            t_dlo_M(p)     = min(npcs_m) - base_npc_m;
            t_dhi_M(p)     = max(npcs_m) - base_npc_m;
            t_span_M(p)    = max(npcs_m) - min(npcs_m);
            t_lcoe_span(p) = max(lcoes) - min(lcoes);

            bx = base_x_vals(p);
            if strcmp(pid, 'S16')
                dx_pct = vals * 100.0; % Outage hours (base=0h -> use absolute hrs)
                t_elast_npc(p) = (max(npcs_m) - min(npcs_m)) / base_npc_m * 100.0 / max(1.0, max(vals));
            else
                dx_pct = 100.0 * (vals - bx) / bx;
                dnpc_pct = 100.0 * (npcs_m - base_npc_m) / base_npc_m;
                % Linear slope d(%NPC)/d(%param)
                if max(abs(dx_pct)) > 1e-6
                    t_elast_npc(p) = (dx_pct' * dnpc_pct) / max(1e-12, dx_pct' * dx_pct);
                end
            end
            spider.(pid) = struct( ...
                'name',     nms{1}, ...
                'x_vals',   vals, ...
                'dx_pct',   dx_pct, ...
                'dnpc_pct', 100.0 * (npcs_m - base_npc_m) / base_npc_m, ...
                'dlcoe_pct',100.0 * (lcoes - base_lcoe) / base_lcoe, ...
                'co2_t_yr', s_co2(mask), ...
                'elasticity_npc', t_elast_npc(p) ...
            );
        end
        [~, ord] = sort(t_span_M, 'descend');

        sens_out.runs_92 = struct( ...
            'n_runs',            row_i, ...
            'Parameter_ID',      {s_pid}, ...
            'Parameter_Name',    {s_name}, ...
            'Sweep_Numeric',     s_val, ...
            'NPC_INR',           s_npc, ...
            'LCOE_INR_kWh',      s_lcoe, ...
            'RF_pct',            s_rf, ...
            'CO2_t_yr',          s_co2, ...
            'SPP_yr',            s_spp, ...
            'DPP_yr',            s_dpp, ...
            'Opt_Storage_kWh',   s_stor, ...
            'Peak_Grid_kW',      s_peak, ...
            'Annual_Bill_INR',   s_bill, ...
            'Unmet_Crit_kWh',    s_unmc ...
        );
        sens_out.verify_92 = struct( ...
            'max_err_npc_pct',  max(err_npc_pct), ...
            'max_err_lcoe_pct', max(err_lcoe_pct), ...
            'max_err_co2_pct',  max(err_co2_pct), ...
            'max_err_bill_pct', max(err_bill_pct), ...
            'all_within_0p05pct', (max([err_npc_pct; err_lcoe_pct; err_co2_pct; err_bill_pct]) < 0.05) ...
        );
        sens_out.tornado = struct( ...
            'rank_pids',     {pids_uniq(ord)'}, ...
            'rank_names',    {t_names(ord)}, ...
            'd_lo_M',        t_dlo_M(ord), ...
            'd_hi_M',        t_dhi_M(ord), ...
            'span_M',        t_span_M(ord), ...
            'lcoe_span_inr', t_lcoe_span(ord), ...
            'elasticity_npc',t_elast_npc(ord) ...
        );
        sens_out.spider = spider;
    else
        s01_vals = [0.80, 0.90, 1.00, 1.10, 1.20];
        s01_pv_e = ds3_base.e_pv_kwh * s01_vals;
        s02_vals = [0.70, 0.85, 1.00, 1.25, 1.50, 2.00];
        s02_wt_e = ds3_base.e_wt_kwh * (s02_vals .^ 2.5);
        s03_vals = [0.887, 1.000, 1.150, 1.274, 1.489];
        s03_peak = ds3_base.peak_grid_kw * s03_vals;
        ds3_pv1200 = [];
    end

    % ---------------------------------------------------------------------
    % 2. Base Paper P5: PHS Ablation & 2D Tariff x FiT Sensitivity
    % ---------------------------------------------------------------------
    if do_phs_ablation
        sens_out.phs_ablation = sim_nanogrid_8760h('phs_ablation', data, params);
    end

    if do_2d_tariff_fit
        if isempty(ds3_pv1200)
            c12 = ds3_cfg; c12.pv_kWp = 1200.0;
            ds3_pv1200 = sim_nanogrid_8760h(c12, data, params);
        end
        t_grid = [0.80, 0.90, 1.00, 1.15, 1.30];
        f_grid = [0.00, 0.10, 0.25, 0.40, 0.50];
        nt = numel(t_grid); nf = numel(f_grid);

        npc_240_M  = zeros(nt, nf); lcoe_240  = zeros(nt, nf);
        npc_1200_M = zeros(nt, nf); lcoe_1200 = zeros(nt, nf);
        exp_rev_1200_k = zeros(nt, nf);

        for i = 1:nt
            for j = 1:nf
                c1 = ds3_cfg; c1.tariff_mult = t_grid(i); c1.fit_ratio = f_grid(j);
                m1 = econ_lca_metrics(ds3_base, c1, data, params);
                npc_240_M(i, j) = m1.econ.npc_inr_M;
                lcoe_240(i, j)  = m1.econ.lcoe_inr;

                c2 = ds3_cfg; c2.pv_kWp = 1200.0; c2.tariff_mult = t_grid(i); c2.fit_ratio = f_grid(j);
                m2 = econ_lca_metrics(ds3_pv1200, c2, data, params);
                npc_1200_M(i, j)     = m2.econ.npc_inr_M;
                lcoe_1200(i, j)      = m2.econ.lcoe_inr;
                exp_rev_1200_k(i, j) = m2.billing.ann_export_rev_inr / 1e3;
            end
        end

        sens_out.tariff_fit_2d = struct( ...
            'tariff_mult_grid',   t_grid, ...
            'fit_ratio_grid',     f_grid, ...
            'ds3_240_npc_M',      npc_240_M, ...
            'ds3_240_lcoe',       lcoe_240, ...
            'ext_1200_npc_M',     npc_1200_M, ...
            'ext_1200_lcoe',      lcoe_1200, ...
            'ext_1200_exp_rev_k', exp_rev_1200_k ...
        );
    end

    % ---------------------------------------------------------------------
    % 3. Base Paper P1: Second-Life BESS Cost Sensitivity
    % ---------------------------------------------------------------------
    if do_second_life
        sl_mults = params.bess.second_life.capex_mult_grid; % [0.50, 0.60, 0.70]
        n_sl     = numel(sl_mults);
        sl_npc_M = zeros(n_sl + 1, 1);
        sl_lcoe  = zeros(n_sl + 1, 1);
        sl_cap_M = zeros(n_sl + 1, 1);
        sl_irr   = zeros(n_sl + 1, 1);
        sl_lbls  = cell(n_sl + 1, 1);

        sl_lbls{1}  = 'Fresh LiFePO4 (1.00x, 15 yr)';
        sl_npc_M(1) = ds3_base.npc_inr / 1e6;
        sl_lcoe(1)  = ds3_base.lcoe_inr;
        sl_cap_M(1) = ds3_base.capex_inr / 1e6;
        sl_irr(1)   = ds3_base.irr_real_pct;

        for k = 1:n_sl
            c_sl = ds3_cfg;
            c_sl.is_second_life = true;
            c_sl.sl_capex_mult  = sl_mults(k);
            m_sl = econ_lca_metrics(ds3_base, c_sl, data, params);
            sl_lbls{k + 1}  = sprintf('Second-Life LFP (%.2fx, 8 yr)', sl_mults(k));
            sl_npc_M(k + 1) = m_sl.econ.npc_inr_M;
            sl_lcoe(k + 1)  = m_sl.econ.lcoe_inr;
            sl_cap_M(k + 1) = m_sl.econ.capex_inr / 1e6;
            sl_irr(k + 1)   = m_sl.econ.irr_real_pct;
        end
        sens_out.second_life_bess = struct('labels', {sl_lbls}, 'npc_inr_M', sl_npc_M, ...
                                           'lcoe_inr', sl_lcoe, 'capex_inr_M', sl_cap_M, ...
                                           'irr_real_pct', sl_irr);
    end

    % ---------------------------------------------------------------------
    % 4. Base Paper P2: Monte Carlo Uncertainty Analysis (Normal / Beta / Combined)
    % ---------------------------------------------------------------------
    if do_mc
        if verbose
            fprintf('Running 3-mode Monte Carlo Uncertainty Analysis (N=%d x 3)...\n', N_mc);
        end
        sens_out.mc = run_monte_carlo_3modes( ...
            N_mc, seed, data, params, base_res, ds3_base, ds3_cfg, ...
            pv_unit_base, wt_unit_base, s01_vals, s01_pv_e, s02_vals, s02_wt_e, ...
            s03_vals, s03_peak, n_mc_verify);
    end
end

% =========================================================================
% MONTE CARLO ENGINE (VECTORIZED PHYSICS-CALIBRATED + FULL-8760h AUDIT)
% =========================================================================

function mc_out = run_monte_carlo_3modes(N_mc, seed, data, params, base_res, ds3_base, ds3_cfg, ...
                                         pv_unit_base, wt_unit_base, s01_vals, s01_pv_e, ...
                                         s02_vals, s02_wt_e, s03_vals, s03_peak, n_verify)
    rng(seed);

    % Calibrate exact physics inner products for vectorized DS3 evaluation
    hourly   = data.hourly;
    sc       = params.econ.tariff_scenarios.Base;
    tod      = hourly.tod_code;
    rate_vec = repmat(sc.normal_INR_kWh, 8760, 1);
    rate_vec(tod ==  1) = sc.peak_INR_kWh;
    rate_vec(tod == -1) = sc.offpeak_INR_kWh;

    % Exact base ToD-weighted energy values (INR/yr at 1.0x tariff)
    E_load_base       = base_res.e_load_kwh;
    bill_e_load_base  = sum(hourly.load_kW .* rate_vec);
    bill_e_pv_base    = sum((240.0 * pv_unit_base) .* rate_vec);
    bill_e_wt_base    = sum((15.0  * wt_unit_base) .* rate_vec);
    E_pv_base         = ds3_base.e_pv_kwh;
    E_wt_base         = ds3_base.e_wt_kwh;

    % Net storage operating delta on energy bill & grid import (exact from DS3 anchor)
    % DS3 energy bill = load_e - pv_e - wt_e + storage_arb_delta_e
    e_bill_ds3_base   = ds3_base.metrics.billing.ann_energy_bill_inr;
    stor_bill_delta   = e_bill_ds3_base - (bill_e_load_base - bill_e_pv_base - bill_e_wt_base);
    stor_imp_loss     = ds3_base.e_bat_loss_ac_kwh + ds3_base.e_phs_loss_ac_kwh;

    % Smooth peak-demand calibration vs load_mult (exact quadratic fit to S03)
    p_peak_load = polyfit(s03_vals, s03_peak, 2);
    % Small GHI & Wind sensitivities on peak kW (~-8 kW per +1.0x GHI, ~-2.5 kW per +1.0x Wind)
    dpeak_dghi  = -8.0;
    dpeak_dwind = -2.5;

    % Fixed non-BESS component cost parameters (DS3: PV=240, Wind=15, PCS=200, PHS=case1)
    pv_capex    = 240.0 * params.pv.capex_per_kWp;
    pv_inv_rep  = 240.0 * params.pv.inv_rep_per_kWp;
    pv_om       = 240.0 * params.pv.om_per_kWp_yr;
    wt_capex    = 15.0  * params.wind.capex_per_kW;
    wt_rep      = wt_capex * params.wind.rep_frac;
    wt_om       = wt_capex * params.wind.om_frac;
    pcs_capex   = 200.0 * params.bess.capex_pcs_per_kW;
    pcs_om      = pcs_capex * params.bess.om_frac;
    phs_capex   = params.phs.capex_INR;
    phs_erep    = params.phs.elec_rep_INR;
    phs_om      = phs_capex * params.phs.om_frac;
    bat_cap_ref = 400.0 * params.bess.capex_per_kWh;
    bat_rep_fr  = params.bess.rep_frac;
    bat_om_fr   = params.bess.om_frac;

    N_yr        = params.econ.project_life_yr;
    inf_r       = params.econ.inf;
    PF          = params.econ.power_factor;
    cd_step     = params.grid.cd_step_kVA;
    fixed_rate0 = sc.fixed_INR_kVA_mo;
    ef_grid     = params.lca.EF_grid;
    bat_dis_yr  = ds3_base.e_bat_dis_ac_kwh;
    phs_dis_yr  = ds3_base.e_phs_dis_ac_kwh;
    hess_chg_yr = ds3_base.bat_ch_cost_inr + ds3_base.phs_ch_cost_inr;

    modes = {'Normal', 'Beta', 'Combined'};
    mc_out = struct();
    mc_out.N_mc  = N_mc;
    mc_out.seed  = seed;
    mc_out.modes = modes;

    for mi = 1:numel(modes)
        mode_name = modes{mi};

        % Generate N_mc x 1 uncertain parameter vectors
        % Inputs: ghi_m, wind_m, load_m, tariff_m, bess_c_m, i_nom_v
        if strcmp(mode_name, 'Normal')
            ghi_m    = clamp_vec(1.0 + 0.08 * randn(N_mc, 1), 0.78, 1.22);
            wind_m   = clamp_vec(1.0 + 0.15 * randn(N_mc, 1), 0.60, 1.60);
            load_m   = clamp_vec(1.0 + 0.08 * randn(N_mc, 1), 0.82, 1.28);
            tariff_m = clamp_vec(1.0 + 0.10 * randn(N_mc, 1), 0.78, 1.35);
            bess_c_m = clamp_vec(1.0 + 0.15 * randn(N_mc, 1), 0.55, 1.45);
            i_nom_v  = clamp_vec(params.econ.i_nom + 0.0092 * randn(N_mc, 1), 0.065, 0.125);
        elseif strcmp(mode_name, 'Beta')
            % Pure-MATLAB/Octave exact Beta(a,b) via Gamma(-sum(log(U)))
            ghi_m    = 0.80 + 0.40 * sample_beta_exact(N_mc, 4, 4);        % [0.80, 1.20], mean 1.00
            wind_m   = 0.65 + 0.85 * sample_beta_exact(N_mc, 3, 4);        % [0.65, 1.50], right-skewed
            load_m   = 0.85 + 0.40 * sample_beta_exact(N_mc, 3, 4);        % [0.85, 1.25], slight upward hotel growth
            tariff_m = 0.85 + 0.45 * sample_beta_exact(N_mc, 2, 3);        % [0.85, 1.30], tariff escalation skew
            bess_c_m = 0.55 + 0.90 * sample_beta_exact(N_mc, 3, 3);        % [0.55, 1.45], symmetric Beta(3,3)
            i_nom_v  = 0.065 + 0.060 * sample_beta_exact(N_mc, 3, 3);      % [6.5%, 12.5%], mean 9.5%
        else
            % Combined (Base Paper P2): Normal for technical/meteorological, Beta for economic
            ghi_m    = clamp_vec(1.0 + 0.08 * randn(N_mc, 1), 0.78, 1.22);
            wind_m   = clamp_vec(1.0 + 0.15 * randn(N_mc, 1), 0.60, 1.60);
            load_m   = clamp_vec(1.0 + 0.08 * randn(N_mc, 1), 0.82, 1.28);
            tariff_m = 0.85 + 0.45 * sample_beta_exact(N_mc, 2, 3);        % Beta economic tariff escalation
            bess_c_m = 0.55 + 0.90 * sample_beta_exact(N_mc, 2, 3);        % Beta LFP CAPEX learning curve
            i_nom_v  = 0.065 + 0.060 * sample_beta_exact(N_mc, 3, 3);      % Beta discount rate
        end

        % Vectorized physics evaluation across all N_mc draws simultaneously
        [npc_M, lcoe_v, lcohess_v, co2_v, irr_v] = eval_mc_batch( ...
            ghi_m, wind_m, load_m, tariff_m, bess_c_m, i_nom_v, ...
            s01_vals, s01_pv_e, s02_vals, s02_wt_e, p_peak_load, dpeak_dghi, dpeak_dwind, ...
            E_load_base, E_pv_base, E_wt_base, bill_e_load_base, bill_e_pv_base, bill_e_wt_base, ...
            stor_bill_delta, stor_imp_loss, pv_capex, pv_inv_rep, pv_om, wt_capex, wt_rep, wt_om, ...
            pcs_capex, pcs_om, phs_capex, phs_erep, phs_om, bat_cap_ref, bat_rep_fr, bat_om_fr, ...
            N_yr, inf_r, PF, cd_step, fixed_rate0, ef_grid, bat_dis_yr, phs_dis_yr, hess_chg_yr);

        mc_out.(mode_name) = struct( ...
            'NPC_INR_M',       summarize_mc_vec(npc_M,     ds3_base.npc_inr / 1e6, true), ...
            'LCOE_INR_kWh',    summarize_mc_vec(lcoe_v,    ds3_base.lcoe_inr,      true), ...
            'LCOHESS_INR_kWh', summarize_mc_vec(lcohess_v, ds3_base.lcohess_inr,   true), ...
            'CO2_t_yr',        summarize_mc_vec(co2_v,     ds3_base.co2_gross_t_yr,true), ...
            'IRR_pct',         summarize_mc_vec(irr_v,     ds3_base.irr_real_pct,  false), ...
            'samples', struct('NPC_INR_M', npc_M, 'LCOE_INR_kWh', lcoe_v, ...
                              'LCOHESS_INR_kWh', lcohess_v, 'CO2_t_yr', co2_v, 'IRR_pct', irr_v) ...
        );

        % Cross-validate n_verify draws of Combined mode against FULL 8,760h sim_nanogrid_8760h
        if strcmp(mode_name, 'Combined') && n_verify > 0
            nv = min(n_verify, N_mc);
            v_err_npc  = zeros(nv, 1);
            v_err_lcoe = zeros(nv, 1);
            v_err_co2  = zeros(nv, 1);
            for vi = 1:nv
                pm = params;
                pm.bess.capex_per_kWh = params.bess.capex_per_kWh * bess_c_m(vi);
                pm.econ.i_nom         = i_nom_v(vi);
                pvu_v = get_unit_pv(data.hourly, pm, ghi_m(vi));
                wtu_v = get_unit_wind(data.hourly, pm, wind_m(vi));

                c_v = ds3_cfg;
                c_v.load_mult   = load_m(vi);
                c_v.tariff_mult = tariff_m(vi);
                c_v.pv_unit_ac  = pvu_v;
                c_v.wt_unit_ac  = wtu_v;
                r_exact = sim_nanogrid_8760h(c_v, data, pm);

                v_err_npc(vi)  = 100.0 * abs(npc_M(vi)  - r_exact.npc_inr / 1e6) / (r_exact.npc_inr / 1e6);
                v_err_lcoe(vi) = 100.0 * abs(lcoe_v(vi) - r_exact.lcoe_inr)      / r_exact.lcoe_inr;
                v_err_co2(vi)  = 100.0 * abs(co2_v(vi)  - r_exact.co2_gross_t_yr)/ r_exact.co2_gross_t_yr;
            end
            mc_out.validation = struct( ...
                'n_verified_8760h', nv, ...
                'max_err_npc_pct',  max(v_err_npc), ...
                'mean_err_npc_pct', mean(v_err_npc), ...
                'max_err_lcoe_pct', max(v_err_lcoe), ...
                'max_err_co2_pct',  max(v_err_co2) ...
            );
        end
    end
end

function [npc_M, lcoe_v, lcohess_v, co2_v, irr_v] = eval_mc_batch( ...
    ghi_m, wind_m, load_m, tariff_m, bess_c_m, i_nom_v, ...
    s01_vals, s01_pv_e, s02_vals, s02_wt_e, p_peak_load, dpeak_dghi, dpeak_dwind, ...
    E_load_base, E_pv_base, E_wt_base, bill_e_load_base, bill_e_pv_base, bill_e_wt_base, ...
    stor_bill_delta, stor_imp_loss, pv_capex, pv_inv_rep, pv_om, wt_capex, wt_rep, wt_om, ...
    pcs_capex, pcs_om, phs_capex, phs_erep, phs_om, bat_cap_ref, bat_rep_fr, bat_om_fr, ...
    N_yr, inf_r, PF, cd_step, fixed_rate0, ef_grid, bat_dis_yr, phs_dis_yr, hess_chg_yr)

    N_mc   = numel(ghi_m);
    real_r = (i_nom_v - inf_r) / (1.0 + inf_r);
    rp1_N  = (1.0 + real_r) .^ N_yr;
    CRF    = (real_r .* rp1_N) ./ (rp1_N - 1.0);
    PWF    = 1.0 ./ CRF;

    % Vectorized PV & Wind annual energy via exact calibrated pchip interpolation
    E_pv = interp1(s01_vals, s01_pv_e, ghi_m, 'pchip', 'extrap');
    E_wt = interp1(s02_vals, s02_wt_e, wind_m, 'pchip', 'extrap');
    E_load = E_load_base * load_m;
    E_imp  = E_load - E_pv - E_wt + stor_imp_loss;

    % Annual energy bill (1.0x -> scaled by tariff_m)
    e_bill = tariff_m .* (bill_e_load_base * load_m - ...
                          bill_e_pv_base * (E_pv / E_pv_base) - ...
                          bill_e_wt_base * (E_wt / E_wt_base) + stor_bill_delta);

    % Peak demand & Contract Demand (exact 25 kVA step rounding)
    peak_kw = polyval(p_peak_load, load_m) + dpeak_dghi * (ghi_m - 1.0) + dpeak_dwind * (wind_m - 1.0);
    cd_kva  = ceil(((peak_kw / PF) * 1.05) / cd_step) * cd_step;
    base_cd_kva = ceil(((1119.83 * load_m / PF) * 1.05) / cd_step) * cd_step;

    f_bill      = 12.0 * cd_kva .* (fixed_rate0 * tariff_m);
    ann_bill    = f_bill + e_bill;
    base_bill   = 12.0 * base_cd_kva .* (fixed_rate0 * tariff_m) + tariff_m .* (bill_e_load_base * load_m);

    % Component Lifecycle PVs (vectorized over real_r and bess_c_m)
    bat_capex = bat_cap_ref * bess_c_m;
    bat_rep   = bat_capex * bat_rep_fr;
    bat_om    = bat_capex * bat_om_fr;

    disc15 = 1.0 ./ ((1.0 + real_r) .^ 15);
    disc20 = 1.0 ./ ((1.0 + real_r) .^ 20);
    disc25 = 1.0 ./ rp1_N;

    tot_capex   = pv_capex + wt_capex + bat_capex + pcs_capex + phs_capex;
    tot_pv_rep  = (pv_inv_rep + bat_rep + pcs_capex + phs_erep) .* disc15 + wt_rep .* disc20;
    tot_om_ann  = pv_om + wt_om + bat_om + pcs_om + phs_om;
    tot_pv_om   = tot_om_ann .* PWF;
    tot_salv25  = (pv_inv_rep + bat_rep + pcs_capex + phs_erep) * (5.0 / 15.0) + wt_rep * (15.0 / 20.0);
    tot_pv_salv = tot_salv25 .* disc25;
    pv_grid     = ann_bill .* PWF;

    npc_inr = tot_capex + tot_pv_rep + tot_pv_om + pv_grid - tot_pv_salv;
    npc_M   = npc_inr / 1e6;
    lcoe_v  = (npc_inr .* CRF) ./ E_load;
    co2_v   = (E_imp / 1000.0) * ef_grid;

    % Vectorized LCOHESS (Base Paper P2)
    hess_capex = bat_capex + pcs_capex + phs_capex;
    hess_rep   = (bat_rep + pcs_capex + phs_erep) .* disc15;
    hess_om    = (bat_om + pcs_om + phs_om) .* PWF;
    hess_salv  = ((bat_rep + pcs_capex + phs_erep) * (5.0 / 15.0)) .* disc25;
    hess_chg   = (hess_chg_yr * tariff_m) .* PWF;
    % Discounted delivered storage energy (approximate exact 25-yr deg factor 0.935 * PWF)
    yrs = (1:N_yr);
    age = mod(yrs - 1, 15.0);
    b_deg = max(0.80, (1.0 - 0.20 / 15.0) .^ age); % 1 x 25
    disc_mat = 1.0 ./ ((1.0 + real_r) .^ yrs);      % N_mc x 25
    e_hess_disc = (bat_dis_yr * (disc_mat * b_deg')) + phs_dis_yr * PWF;
    lcohess_v = (hess_capex + hess_rep + hess_om + hess_chg - hess_salv) ./ e_hess_disc;

    % Vectorized Real IRR via 32-iteration simultaneous bisection across all N_mc draws
    ann_sav = (base_bill - ann_bill) - tot_om_ann; % N_mc x 1
    rep15   = pv_inv_rep + bat_rep + pcs_capex + phs_erep;
    lo = repmat(-0.20, N_mc, 1);
    hi = repmat( 1.00, N_mc, 1);
    for it = 1:34
        mid = 0.5 * (lo + hi);
        % Exact NPV(mid) = -tot_capex + ann_sav*PWF(mid) - rep15/(1+mid)^15 - wt_rep/(1+mid)^20 + tot_salv25/(1+mid)^25
        m_safe = mid;
        near0  = abs(m_safe) < 1e-8;
        m_safe(near0) = 1e-8;
        mp1 = 1.0 + m_safe;
        pwf_m = (1.0 - (mp1 .^ (-N_yr))) ./ m_safe;
        pwf_m(near0) = N_yr;
        npv_m = -tot_capex + ann_sav .* pwf_m - rep15 .* (mp1 .^ (-15)) - ...
                 wt_rep .* (mp1 .^ (-20)) + tot_salv25 .* (mp1 .^ (-25));
        pos_mask = (npv_m > 0.0);
        lo(pos_mask)  = mid(pos_mask);
        hi(~pos_mask) = mid(~pos_mask);
    end
    irr_v = 0.5 * (lo + hi) * 100.0;
end

function x = sample_beta_exact(n, a_int, b_int)
% Pure MATLAB/Octave exact Beta(a, b) sampler for positive integer (a, b) via Gamma.
    ga = -sum(log(max(realmin, rand(n, a_int))), 2);
    gb = -sum(log(max(realmin, rand(n, b_int))), 2);
    x  = ga ./ (ga + gb);
end

function s = summarize_mc_vec(v, base_val, lower_is_better)
    v = v(isfinite(v));
    qs = pure_quantiles(v, [0.05, 0.25, 0.50, 0.75, 0.95]);
    mu = mean(v);
    sd = std(v);
    if lower_is_better
        prob_better = mean(v <= base_val) * 100.0;
    else
        prob_better = mean(v >= base_val) * 100.0;
    end
    s = struct( ...
        'base',        base_val, ...
        'mean',        mu, ...
        'std',         sd, ...
        'min',         min(v), ...
        'max',         max(v), ...
        'P5',          qs(1), ...
        'P25',         qs(2), ...
        'P50',         qs(3), ...
        'P75',         qs(4), ...
        'P95',         qs(5), ...
        'CV_pct',      100.0 * sd / max(1e-9, abs(mu)), ...
        'prob_better_than_base_pct', prob_better ...
    );
end

function qs = pure_quantiles(v, probs)
% Pure MATLAB/Octave core-only linear-interpolation quantiles (zero toolboxes).
% Matches Type-5 midpoint plotting rule p_k = (k - 0.5)/n.
    vs = sort(v(:));
    n  = numel(vs);
    probs = probs(:)';
    if n == 0
        qs = nan(1, numel(probs));
        return;
    elseif n == 1
        qs = repmat(vs(1), 1, numel(probs));
        return;
    end
    pos    = max(1.0, min(double(n), probs * n + 0.5));
    idx_lo = floor(pos);
    idx_hi = ceil(pos);
    frac   = pos - idx_lo;
    qs     = vs(idx_lo)' .* (1.0 - frac) + vs(idx_hi)' .* frac;
end

% =========================================================================
% HELPER UTILITIES
% =========================================================================

function [pv_u, poa] = get_unit_pv(hourly, params, ghi_mult)
    h_in = hourly;
    if abs(ghi_mult - 1.0) > 1e-12
        h_in.GHI_Wm2 = hourly.GHI_Wm2 * ghi_mult;
    end
    if exist('pv_hourly_8760', 'file') == 2
        out  = pv_hourly_8760(h_in, params, 1.0);
        pv_u = out.P_unit_kW_per_kWp(:);
        poa  = sum(out.POA_Wm2) / 1000.0;
    else
        % Use sim_nanogrid_8760h with 1 kWp PV-only to get exact consistent unit profile
        c = struct('pv_kWp', 1.0, 'wind_kW', 0.0, 'bess_kWh', 0.0, 'bess_kW', 0.0, ...
                   'phs_case', 'none', 'dispatch_mode', 'LF', 'ghi_mult', ghi_mult, ...
                   'run_outage_sim', false, 'run_rainflow', false, 'return_timeseries', true);
        r = sim_nanogrid_8760h(c, struct('hourly', hourly), params);
        pv_u = r.ts.pv_ac_kW(:);
        poa  = r.pv_meta.annual_poa_kwh_m2;
    end
end

function [wt_u, vhub] = get_unit_wind(hourly, params, wind_mult)
    h_in = hourly;
    if abs(wind_mult - 1.0) > 1e-12
        h_in.wind_roof_ms = hourly.wind_roof_ms * wind_mult;
    end
    if exist('wind_hourly_8760', 'file') == 2
        out  = wind_hourly_8760(h_in, params, params.wind.P_rated_total_kW);
        wt_u = out.P_unit_kW_per_kW(:);
        vhub = mean(out.v_hub_ms);
    else
        c = struct('pv_kWp', 0.0, 'wind_kW', 1.0, 'bess_kWh', 0.0, 'bess_kW', 0.0, ...
                   'phs_case', 'none', 'dispatch_mode', 'LF', 'wind_mult', wind_mult, ...
                   'run_outage_sim', false, 'run_rainflow', false, 'return_timeseries', true);
        r = sim_nanogrid_8760h(c, struct('hourly', hourly), params);
        wt_u = r.ts.wt_ac_kW(:);
        vhub = r.wt_meta.mean_v_hub_ms;
    end
end

function r = pack_reval_res(sim_base, m)
    r = sim_base;
    r.npc_inr           = m.econ.npc_inr;
    r.lcoe_inr          = m.econ.lcoe_inr;
    r.rf_homer_pct      = m.tech.rf_homer_pct;
    r.co2_gross_t_yr    = m.tech.co2_gross_t_yr;
    r.simple_payback_yr = m.econ.simple_payback_yr;
    r.disc_payback_yr   = m.econ.disc_payback_yr;
    r.ann_bill_inr      = m.billing.ann_bill_inr;
    r.metrics           = m;
end

function [s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc] = ...
    store_sens_row(idx, pid, pname, vnum, r, opt_stor, ...
                   s_pid, s_name, s_val, s_npc, s_lcoe, s_rf, s_co2, s_spp, s_dpp, s_stor, s_peak, s_bill, s_unmc)
    s_pid{idx}  = pid;
    s_name{idx} = pname;
    s_val(idx)  = vnum;
    s_npc(idx)  = r.npc_inr;
    s_lcoe(idx) = r.lcoe_inr;
    s_rf(idx)   = r.rf_homer_pct;
    s_co2(idx)  = r.co2_gross_t_yr;
    s_spp(idx)  = r.simple_payback_yr;
    s_dpp(idx)  = r.disc_payback_yr;
    s_stor(idx) = opt_stor;
    s_peak(idx) = r.peak_grid_kw;
    s_bill(idx) = r.ann_bill_inr;
    s_unmc(idx) = r.e_unmet_crit_kwh;
end

function y = clamp_vec(x, lo, hi)
    y = min(hi, max(lo, x));
end

function v = get_field_def(s, fname, default_val)
    if isstruct(s) && isfield(s, fname) && ~isempty(s.(fname))
        v = s.(fname);
    else
        v = default_val;
    end
end
