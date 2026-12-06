function summary = run_all_nanogrid_tests(opts)
% RUN_ALL_NANOGRID_TESTS Master verification harness for the Leela Palace
% Integrated Solar PV + Urban Wind VAWT + LiFePO4 BESS + Rooftop Pool-PHS
% MATLAB/Octave Nanogrid Suite.
%
% Executes:
%   - All 15 dynamic/control/physics verification scenarios (T01-T15) across
%     Solar PV, Wind VAWT, LiFePO4 BESS, Pool-PHS, VSC/LCL/DDSRF-PLL, Grid
%     Resync, Power Quality FFT/THD, 12-Mode EMS, and 16-Case Islanding
%     (IS-01 through IS-16).
%   - Module 2/3/4/5 system-level cross-checks:
%       * 10-architecture 8,760h benchmark vs DS1_DS2_DS3_Comparison.csv
%       * 25-yr ISO 14040/14044 LCA vs LCA_Assumptions_and_Results.csv
%       * 3x3 ToU x Storage Priority matrix (Base Paper P4/P5)
%       * 92-run S01-S17 sensitivity vs Sensitivity_Analysis_Results.csv
%         + PHS Ablation + 2D TariffxFiT + 2nd-Life BESS + 2,000x3 MC
%       * Metaheuristics (PSO/GA/GWO) + NSGA-II Exact Pareto + MDUP/AHP DMS 1-4
%       * Simulink builder dry-run (when verify_simulink_builder_dryrun exists)
%   - Exports 6 CSV result tables + 1 MATLAB -v7 .mat bundle into
%     08_matlab_nanogrid_suite/results/tables/.
%
% Usage:
%   summary = run_all_nanogrid_tests();
%   summary = run_all_nanogrid_tests(opts);
%
% Compatible with MATLAB R2022b+ and GNU Octave 10.3.0 (pure .m code).

    if nargin < 1 || isempty(opts)
        opts = struct();
    end
    verbose         = get_opt(opts, 'verbose',           true);
    save_outputs    = get_opt(opts, 'save_outputs',      true);
    run_sys_studies = get_opt(opts, 'run_system_studies',true);
    N_mc            = get_opt(opts, 'N_mc',              2000);
    mc_verify_n     = get_opt(opts, 'mc_verify_samples', 10);
    n_pop           = get_opt(opts, 'n_pop',             24);
    max_iter        = get_opt(opts, 'max_iter',          45);
    nsga_pop        = get_opt(opts, 'nsga_pop',          32);
    nsga_gen        = get_opt(opts, 'nsga_gen',          40);

    t_suite_start = tic;

    % ---------------------------------------------------------------------
    % 0. Path Setup, Locked Parameters & Reference CSV Datasets
    % ---------------------------------------------------------------------
    tests_dir  = fileparts(mfilename('fullpath'));
    suite_root = fileparts(tests_dir);
    if exist('startup_nanogrid', 'file') ~= 2
        addpath(suite_root);
    end
    [suite_root, repo_root] = startup_nanogrid(true);

    out_dir = get_opt(opts, 'out_dir', fullfile(suite_root, 'results', 'tables'));
    if save_outputs && exist(out_dir, 'dir') ~= 7
        mkdir(out_dir);
    end

    if verbose
        fprintf('================================================================================\n');
        fprintf('  LEELA PALACE HYBRID NANOGRID SUITE -- MASTER VERIFICATION HARNESS (T01-T15)\n');
        fprintf('================================================================================\n');
    end

    params = extend_nanogrid_params(struct(), true);
    data   = load_leela_data(repo_root);

    % Verification ledger accumulator
    ledger = struct('id', {}, 'category', {}, 'func', {}, 'pass', {}, ...
                    'runtime_s', {}, 'metric_name', {}, 'measured', {}, ...
                    'target', {}, 'criteria', {});

    % Container for plotting & .mat export
    res = struct();
    res.meta = struct( ...
        'suite_root',  suite_root, ...
        'repo_root',   repo_root, ...
        'runtime_env', get_runtime_env(), ...
        'timestamp',   datestr(now(), 'yyyy-mm-dd HH:MM:SS') ...
    );
    res.params_meta = params.meta;

    % =====================================================================
    % T01: Solar PV Villalva 5-Param I-V/P-V + IncCond MPPT + 8760h Yield
    % =====================================================================
    t0 = tic;
    G_sweep  = [1000; 1000; 800; 600; 400; 200];
    Tc_sweep = [  25;   65;  45;  45;  40;  70];
    pv_vil   = pv_single_diode_villalva(G_sweep, Tc_sweep, params, struct('n_pts', 220));
    pv_t01_25 = pv_boost_inccond_mppt(params, struct('scenario', 'T01_25C'));
    pv_t01_45 = pv_boost_inccond_mppt(params, struct('scenario', 'T01_45C'));
    pv_8760   = pv_hourly_8760(data.hourly, params, 240.0);
    pv_err_pct = 100.0 * abs(pv_8760.E_annual_kWh - 348202.29) / 348202.29;
    pass_t01 = (pv_t01_25.metrics.pass == 1) && (pv_t01_45.metrics.pass == 1) && ...
               (pv_vil.Voc_cold_5C_V < params.dc_bus.V_nom) && ...
               (pv_t01_45.metrics.mppt_eff_steady_pct > 99.0) && ...
               (pv_t01_45.metrics.max_settling_time_ms < 100.0) && ...
               (pv_err_pct < 0.01);
    rt = toc(t0);
    ledger = add_row(ledger, 'T01', 'Solar_PV', 'pv_single_diode_villalva+pv_boost_inccond_mppt+pv_hourly_8760', ...
        pass_t01, rt, 'MPPT_Eff_45C/Settle_ms/E_8760_kWh', ...
        sprintf('%.3f%% / %.1f ms / %.2f kWh', pv_t01_45.metrics.mppt_eff_steady_pct, pv_t01_45.metrics.max_settling_time_ms, pv_8760.E_annual_kWh), ...
        '>99% / <100 ms / 348202.29 kWh', 'Villalva NR<1e-9, Voc(5C)<750V, IncCond>99%, 8760h exact');

    res.pv = struct();
    res.pv.villalva  = strip_handles(pv_vil);
    res.pv.t01_25    = decimate_struct_ts(pv_t01_25, 4);
    res.pv.t01_45    = decimate_struct_ts(pv_t01_45, 4);
    res.pv.annual_E_kWh = pv_8760.E_annual_kWh;
    res.pv.CF_pct    = pv_8760.CF_pct;
    res.pv.PR_pct    = pv_8760.PR_pct;

    % =====================================================================
    % T02: Solar PV DC-Bus Overvoltage Curtailment (Mode M11, 772.5-800 V)
    % =====================================================================
    t0 = tic;
    pv_t02   = pv_boost_inccond_mppt(params, struct('scenario', 'T02'));
    pass_t02 = (pv_t02.metrics.pass == 1) && ...
               (pv_t02.metrics.min_P_during_ovc_kW < 1.0) && ...
               (pv_t02.metrics.ovc_recovery_eff_pct > 99.0);
    rt = toc(t0);
    ledger = add_row(ledger, 'T02', 'Solar_PV', 'pv_boost_inccond_mppt(T02)', ...
        pass_t02, rt, 'MinP@800V/Recovery_Eff', ...
        sprintf('%.3f kW / %.3f%%', pv_t02.metrics.min_P_during_ovc_kW, pv_t02.metrics.ovc_recovery_eff_pct), ...
        '<1.0 kW / >99.0%', 'Smooth rightward Vref->Voc derating & MPPT recovery');
    res.pv.t02_ovc = decimate_struct_ts(pv_t02, 4);

    % =====================================================================
    % T03: Wind VAWT Cp(lambda,beta) + PMSG d-q MPPT + Hysteresis + 8760h
    % =====================================================================
    t0 = tic;
    lam_grid   = linspace(0.2, 14.0, 277)';
    beta_grid  = [0, 5, 10, 15, 20];
    w_cp       = wind_cp_heier_vawt(lam_grid, beta_grid, params);
    w_t03      = wind_pmsg_mppt_ode(params, struct('scenario', 'T03'));
    w_gust     = wind_pmsg_mppt_ode(params, struct('scenario', 'T03_gust12'));
    w_8760     = wind_hourly_8760(data.hourly, params, 15.0);
    w_err_pct  = 100.0 * abs(w_8760.E_annual_kWh - 8691.01) / 8691.01;
    pass_t03   = (w_t03.metrics.pass == 1) && (w_gust.metrics.pass == 1) && ...
                 (abs(w_cp.Cp_max_heier - 0.4800) < 0.005) && ...
                 (abs(w_cp.Cp_max_vawt_urban - 0.2550) < 0.002) && ...
                 (w_t03.metrics.n_fsm_transitions == 2) && ...
                 (w_gust.metrics.max_P_elec_total_kW <= 15.05) && ...
                 (w_err_pct < 0.01);
    rt = toc(t0);
    ledger = add_row(ledger, 'T03', 'Wind_VAWT', 'wind_cp_heier_vawt+wind_pmsg_mppt_ode+wind_hourly_8760', ...
        pass_t03, rt, 'FSM_Trans/GustClamp_kW/E_8760_kWh', ...
        sprintf('%d / %.3f kW / %.2f kWh', w_t03.metrics.n_fsm_transitions, w_gust.metrics.max_P_elec_total_kW, w_8760.E_annual_kWh), ...
        '2 trans / <=15.0 kW / 8691.01 kWh', 'Zero hysteresis chatter, isd=0 FOC, 15 kW clamp, 8760h exact');

    res.wind = struct();
    res.wind.cp        = w_cp;
    res.wind.t03       = w_t03;
    res.wind.t03_gust  = w_gust;
    res.wind.annual_E_kWh = w_8760.E_annual_kWh;
    res.wind.CF_pct    = w_8760.CF_pct;

    % =====================================================================
    % T04: LiFePO4 BESS Shepherd+1-RC + Buck-Boost Dual-Loop PI + Rainflow
    % =====================================================================
    t0 = tic;
    b_sh       = bess_shepherd_thevenin([], 1.0, params, struct('compute_static_curves', true));
    b_step     = bess_buckboost_pi_ode(params, struct('scenario', 't04_step'));
    b_ovl      = bess_buckboost_pi_ode(params, struct('scenario', 'overload_clamp'));
    b_socb     = bess_buckboost_pi_ode(params, struct('scenario', 't04_soc_bounds'));
    % Synthetic 75% DoD daily 8,760h SOC test for Rainflow/Second-Life check
    hrs_yr     = (0:8759)';
    soc_75dod  = 0.525 + 0.375 * sin(2.0 * pi * hrs_yr / 24.0);
    b_age_fr   = bess_aging_soh(soc_75dod, data.hourly.T_amb_C, params, struct('is_second_life', false));
    b_age_sl   = bess_aging_soh(soc_75dod, data.hourly.T_amb_C, params, struct('is_second_life', true));
    pass_t04   = (b_step.pass_all == 1) && (b_ovl.pass_all == 1) && (b_socb.pass_all == 1) && ...
                 (b_step.max_vdc_dev_pct < 3.0) && (b_step.max_settle_ms < 50.0) && ...
                 (abs(b_sh.ac_rte_pct - 86.5628) < 0.05) && ...
                 (b_age_fr.eol_years > b_age_sl.eol_years);
    rt = toc(t0);
    ledger = add_row(ledger, 'T04', 'BESS_LFP', 'bess_shepherd_thevenin+bess_buckboost_pi_ode+bess_aging_soh', ...
        pass_t04, rt, 'Max|dVdc|%/Settle_ms/Fresh_vs_2L_EOL', ...
        sprintf('%.2f%% / %.2f ms / %.2f vs %.2f yr', b_step.max_vdc_dev_pct, b_step.max_settle_ms, b_age_fr.eol_years, b_age_sl.eol_years), ...
        '<3.0% / <50 ms / Fresh>2nd-Life', 'Vdc within 750+/-22.5V, settle<50ms, 15/20/90% SOC bounds');

    res.bess = struct();
    res.bess.shepherd   = b_sh;
    res.bess.t04_step   = decimate_struct_ts(b_step, 2);
    res.bess.overload   = decimate_struct_ts(b_ovl, 2);
    res.bess.soc_bounds = decimate_struct_ts(b_socb, 2);
    res.bess.aging_fresh = b_age_fr;
    res.bess.aging_2nd   = b_age_sl;

    % =====================================================================
    % T05: Pool-PHS Colebrook-White Hydraulics (Cases 1-3 + TES) & Cycle ODE
    % =====================================================================
    t0 = tic;
    phs_hyd    = phs_colebrook_hydraulics(params, 'all');
    phs_t05    = phs_coupled_ode_fsm(params, struct('scenario', 't05_full_cycle'));
    % Cross-check Case 1-3 against loaded PHS_Design_Calculations.csv
    c1_ref_eout = data.phs_ref.by_symbol.case1.E_out_el;
    c1_ref_rte  = data.phs_ref.by_symbol.case1.eta_RTE;
    c2_ref_eout = data.phs_ref.by_symbol.case2.E_out_el;
    c3_ref_eout = data.phs_ref.by_symbol.case3.E_out_el;
    phs_csv_err = max([ ...
        abs(phs_hyd.case1.E_out_kWh - c1_ref_eout) / c1_ref_eout, ...
        abs(phs_hyd.case1.RTE_pct   - c1_ref_rte)  / c1_ref_rte, ...
        abs(phs_hyd.case2.E_out_kWh - c2_ref_eout) / c2_ref_eout, ...
        abs(phs_hyd.case3.E_out_kWh - c3_ref_eout) / c3_ref_eout ...
    ]) * 100.0;
    % Hourly dispatch closed-cycle energy conservation check
    st_p = struct('V_upper_m3', 0.0, 'E_stored_kWh', 0.0, 'soc', 0.0);
    [p_ch1, st_p, inf_c1] = phs_hourly_dispatch(-20.0, 2, st_p, params, struct('case_name', 'case1', 'dt_hr', 1.25));
    [p_ds1, st_p, inf_d1] = phs_hourly_dispatch( 20.0, 4, st_p, params, struct('case_name', 'case1', 'dt_hr', 1.25));
    e_in_chk  = -p_ch1 * 1.25;
    e_out_chk =  p_ds1 * 1.25;
    disp_cons_err = abs(e_in_chk * (phs_hyd.case1.RTE_pct / 100.0) - e_out_chk) + ...
                    abs((e_in_chk - e_out_chk) - (inf_c1.E_loss_kWh + inf_d1.E_loss_kWh));
    pass_t05 = (phs_t05.pass_all == 1) && (phs_csv_err < 0.05) && ...
               (phs_t05.max_vol_err_m3 < 1e-9) && (disp_cons_err < 1e-9);
    rt = toc(t0);
    ledger = add_row(ledger, 'T05', 'Pool_PHS', 'phs_colebrook_hydraulics+phs_coupled_ode_fsm(T05)+phs_hourly_dispatch', ...
        pass_t05, rt, 'Case1_Eout/RTE/VolErr/CSVErr', ...
        sprintf('%.4f kWh / %.2f%% / %.2e m3 / %.4f%%', phs_hyd.case1.E_out_kWh, phs_hyd.case1.RTE_pct, phs_t05.max_vol_err_m3, phs_csv_err), ...
        '6.2157 kWh / 43.90% / <1e-9 m3 / <0.05%', 'Exact Colebrook-White CSV match & continuity conservation');

    % =====================================================================
    % T06: Pool-PHS Anti-Hunting FSM Interlocks & Water-Hammer Attenuation
    % =====================================================================
    t0 = tic;
    phs_t06  = phs_coupled_ode_fsm(params, struct('scenario', 't06_fsm_interlocks'));
    pass_t06 = (phs_t06.pass_all == 1) && ...
               (phs_t06.amenity_lockout_ok == 1) && ...
               (phs_t06.chatter_rejected_ok == 1) && ...
               (phs_t06.dwell_enforced_ok == 1) && ...
               (phs_t06.water_hammer.attenuation_pct > 99.0);
    rt = toc(t0);
    ledger = add_row(ledger, 'T06', 'Pool_PHS', 'phs_coupled_ode_fsm(T06)', ...
        pass_t06, rt, 'Lockout/WH_Atten%/dH_Abrupt_vs_Ramp', ...
        sprintf('OK / %.2f%% / %.1f->%.2f m', phs_t06.water_hammer.attenuation_pct, phs_t06.water_hammer.dH_abrupt_joukowsky_m, phs_t06.water_hammer.dH_ramped_m), ...
        '10:00 blocked / >99% surge atten', '06:00-21:59 lockout, 15m run/5m dwell, 15s VFD ramp');

    res.phs = struct();
    res.phs.hydraulics = phs_hyd;
    res.phs.t05_cycle  = decimate_struct_ts(phs_t05, 5);
    res.phs.t06_fsm    = decimate_struct_ts(phs_t06, 5);
    res.phs.csv_err_pct = phs_csv_err;

    % =====================================================================
    % T07 & T15: 12-Mode Hierarchical EMS + Global Power Conservation Audit
    % =====================================================================
    t0 = tic;
    ems_out  = ems_hierarchical_12mode([], params, struct('run_T15_audit', true));
    pass_t07 = (ems_out.metrics.pass_T07 == 1) && ...
               (ems_out.metrics.n_unique_modes == 12) && ...
               (ems_out.metrics.phs_lockout_violations == 0);
    rt_ems   = toc(t0);
    ledger = add_row(ledger, 'T07', 'EMS_12Mode', 'ems_hierarchical_12mode', ...
        pass_t07, rt_ems, 'Modes/LockoutViol/M04MaxGrid_kW', ...
        sprintf('%d/12 / %d / %.2f kW', ems_out.metrics.n_unique_modes, ems_out.metrics.phs_lockout_violations, ems_out.metrics.m04_max_grid_kW), ...
        '12/12 / 0 / <=989.68 kW', 'All 12 modes exercised, 0 lockout viol, M11 Bus A preserved');

    % =====================================================================
    % T08: VSC/LCL Planned Islanding Bumpless GFL->GFM Transfer
    % =====================================================================
    t0 = tic;
    vsc_t08  = vsc_lcl_dq_ode(params, struct('scenario', 'T08'));
    pass_t08 = (vsc_t08.metrics.pass == 1);
    rt = toc(t0);
    ledger = add_row(ledger, 'T08', 'VSC_LCL', 'vsc_lcl_dq_ode(T08)', ...
        pass_t08, rt, 'VacMaxDev%/|df|Max_Hz/VdcRange_V', ...
        sprintf('%.2f%% / %.4f Hz / [%.1f,%.1f]V', vsc_t08.metrics.V_ac_max_dev_pct, vsc_t08.metrics.f_max_dev_Hz, vsc_t08.metrics.V_dc_min_V, vsc_t08.metrics.V_dc_max_V), ...
        '<5% / <0.30 Hz / [727.5,772.5]V', 'Bumpless GFL->GFM integrator preload transfer');

    % =====================================================================
    % T09: DDSRF-PLL 15% Unbalance + 50.0->50.5 Hz Step vs Standard SRF-PLL
    % =====================================================================
    t0 = tic;
    pll_t09  = ddsrf_pll([], [], params, struct('compare_srf', true));
    pass_t09 = (pll_t09.metrics.pass_T09 == 1);
    rt = toc(t0);
    ledger = add_row(ledger, 'T09', 'DDSRF_PLL', 'ddsrf_pll(T09)', ...
        pass_t09, rt, 'VUI_est%/100Hz_Supp_dB/Settle_ms', ...
        sprintf('%.2f%% / %.1f dB / %.1f ms', pll_t09.metrics.vui_est_ss_pct, pll_t09.metrics.ripple_suppression_dB, pll_t09.metrics.settling_time_ms), ...
        '15.0% / >30 dB / <100 ms', 'DDSRF zero 100 Hz ripple under 15% neg-seq unbalance');

    % =====================================================================
    % T10: 16-Case IEEE 1547-2018 Islanding & Nuisance-Trip Matrix (IS-01..16)
    % =====================================================================
    t0 = tic;
    isl_mat  = run_islanding_matrix(params, data);
    % Also capture representative IS-03 passive-trip waveform for Figure 8
    isl_is03 = islanding_rocof_vui_detector([], params, struct('ieee_cat', 2, 'enable_sfs_backup', false));
    pass_t10 = (isl_mat.summary.pass_T10 == 1) && ...
               (isl_mat.summary.n_passed == 16) && ...
               (isl_mat.summary.n_false_trips == 0);
    rt = toc(t0);
    ledger = add_row(ledger, 'T10', 'Islanding', 'run_islanding_matrix(IS-01..IS-16)', ...
        pass_t10, rt, 'PassCount/FalseTrips/NDZ_Red%', ...
        sprintf('%d/16 / %d/6 / %.2f%%', isl_mat.summary.n_passed, isl_mat.summary.n_false_trips, isl_mat.ndz.reduction_hybrid_vs_rocof_pct), ...
        '16/16 / 0/6 / >70%', '10/10 islands <2s w/ SFS, 0/6 nuisance trips, hybrid NDZ cut');

    % =====================================================================
    % T11: Islanded GFM Bus A Critical Load Step (90 -> 185 kW)
    % =====================================================================
    t0 = tic;
    vsc_t11  = vsc_lcl_dq_ode(params, struct('scenario', 'T11'));
    pass_t11 = (vsc_t11.metrics.pass == 1);
    rt = toc(t0);
    ledger = add_row(ledger, 'T11', 'VSC_LCL', 'vsc_lcl_dq_ode(T11)', ...
        pass_t11, rt, 'Vac_ss_pu/f_ss_Hz/VdcRange_V', ...
        sprintf('%.4f pu / %.3f Hz / [%.1f,%.1f]V', vsc_t11.metrics.V_ac_ss_pu, vsc_t11.metrics.f_ss_Hz, vsc_t11.metrics.V_dc_min_V, vsc_t11.metrics.V_dc_max_V), ...
        '[0.95,1.05] / [49.5,50.5] / +/-3%', 'GFM droop regulation on 90->185 kW Bus A step');

    % =====================================================================
    % T12: Islanded DC-Bus Fault / 100% PV Loss + 50 kW Load Step Ride-Through
    % =====================================================================
    t0 = tic;
    vsc_t12  = vsc_lcl_dq_ode(params, struct('scenario', 'T12'));
    pass_t12 = (vsc_t12.metrics.pass == 1);
    rt = toc(t0);
    ledger = add_row(ledger, 'T12', 'VSC_LCL', 'vsc_lcl_dq_ode(T12)', ...
        pass_t12, rt, 'VdcMin_V/NoHWTrip/Settle_ms', ...
        sprintf('%.2f V / %d / %.1f ms', vsc_t12.metrics.V_dc_min_V, double(vsc_t12.metrics.V_dc_no_hw_trip), vsc_t12.metrics.V_dc_settle_ms), ...
        '>=700 V / 1 / <150 ms', '100% PV loss + 50 kW load step within droop band');

    % =====================================================================
    % T13: IEEE 1547-2018 Table 5 & CEA Active Grid Resynchronization
    % =====================================================================
    t0 = tic;
    sync_ieee = grid_resync_ieee1547(params, struct('standard', 'IEEE'));
    sync_cea  = grid_resync_ieee1547(params, struct('standard', 'CEA', 'inject_grid_glitch', true));
    pass_t13  = (sync_ieee.metrics.pass_T13 == 1) && (sync_cea.metrics.pass_T13 == 1);
    rt = toc(t0);
    ledger = add_row(ledger, 'T13', 'Grid_Sync', 'grid_resync_ieee1547(IEEE+CEA)', ...
        pass_t13, rt, 'df_Hz/dV%/dth_deg/dVstep%', ...
        sprintf('%.4f Hz / %.2f%% / %.2f deg / %.2f%%', abs(sync_ieee.metrics.df_at_close_Hz), abs(sync_ieee.metrics.dV_at_close_pct), abs(sync_ieee.metrics.dtheta_at_close_deg), sync_ieee.metrics.dV_pcc_step_pct), ...
        '<=0.05 Hz / <=2% / <=5 deg / <5%', 'IEEE 300s + CEA 60s glitch reset + 0.5s hold + 300s ramp');

    % =====================================================================
    % T14: Power Quality 10-Cycle FFT / THD / TRD & Damped LCL Bode
    % =====================================================================
    t0 = tic;
    pq_100   = pq_fft_thd_ieee1547([], [], [], params, struct('loading_pu', 1.0, 'window', 'rect'));
    pq_050   = pq_fft_thd_ieee1547([], [], [], params, struct('loading_pu', 0.5, 'window', 'hanning'));
    pass_t14 = (pq_100.pass_T14 == 1) && (pq_050.pass_T14 == 1);
    rt = toc(t0);
    ledger = add_row(ledger, 'T14', 'Power_Quality', 'pq_fft_thd_ieee1547', ...
        pass_t14, rt, 'TRD%/THDv%/fres_Hz/H10kHz_dB', ...
        sprintf('%.3f%% / %.3f%% / %.1f Hz / %.2f dB', pq_100.TRD_pct, pq_100.THD_v_pct, pq_100.lcl_bode.f_res_Hz, pq_100.lcl_bode.H_att_fsw_dB), ...
        '<5.0% / <3.0% / 500-5000 Hz / <-20 dB', 'IEEE 1547 Table 26 100% odd/even compliance & LCL Bode');

    % =====================================================================
    % T15: Global Multi-Bus Power Conservation & Table 10.2 Reference Audit
    % =====================================================================
    t0 = tic;
    max_res_all = max([ems_out.metrics.max_dc_res_kW, ems_out.metrics.max_ac_res_kW, ems_out.metrics.max_q_res_kVAR]);
    pass_t15    = (ems_out.metrics.pass_T15 == 1) && (max_res_all < 1e-6);
    rt = toc(t0);
    ledger = add_row(ledger, 'T15', 'Conservation', 'ems_hierarchical_12mode(audit_T15)', ...
        pass_t15, rt, 'Max|DC,AC,Q_Res|_kW_kVAR', ...
        sprintf('%.2e kW/kVAR', max_res_all), ...
        '<1.0e-06 kW/kVAR', 'Exact DC-bus, AC-bus P/Q balance & Table 10.2 snapshot match');

    % Store VSC / PLL / Resync / PQ / EMS / Islanding results
    res.vsc = struct();
    res.vsc.t08 = decimate_struct_ts(vsc_t08, 4);
    res.vsc.t11 = decimate_struct_ts(vsc_t11, 4);
    res.vsc.t12 = decimate_struct_ts(vsc_t12, 4);
    res.pll     = decimate_struct_ts(pll_t09, 2);
    res.sync    = struct('ieee', decimate_struct_ts(sync_ieee, 2), 'cea', decimate_struct_ts(sync_cea, 2));
    res.pq      = struct('full_load', pq_100, 'half_load', pq_050);
    res.ems     = ems_out;
    res.islanding = struct('matrix', isl_mat, 'is03_trace', decimate_struct_ts(isl_is03, 10));

    % =====================================================================
    % SYSTEM-LEVEL CROSS-CHECKS (MODULES 2, 3, 4, 5 & SIMULINK DRY-RUN)
    % =====================================================================
    res.sys = struct();
    if run_sys_studies
        % SYS01: 10-Architecture 8,760h Benchmark vs DS1_DS2_DS3_Comparison.csv
        t0 = tic;
        bench10 = sim_nanogrid_8760h('benchmark_10', data, params);
        pass_s01 = (bench10.verify.all_within_0p05pct == 1);
        rt = toc(t0);
        ledger = add_row(ledger, 'SYS01', 'System_8760h', 'sim_nanogrid_8760h(benchmark_10)', ...
            pass_s01, rt, 'MaxErr_NPC/LCOE/Imp/Peak/CO2', ...
            sprintf('%.4f/%.4f/%.4f/%.4f/%.4f%%', bench10.verify.max_err_npc_pct, bench10.verify.max_err_lcoe_pct, ...
                    bench10.verify.max_err_imp_pct, bench10.verify.max_err_peak_pct, bench10.verify.max_err_co2_pct), ...
            'all <0.05%', '10-arch exact match vs DS1_DS2_DS3_Comparison.csv');
        res.sys.benchmark_10 = bench10;

        % SYS02: 25-Yr ISO 14040/14044 LCA Audit vs LCA_Assumptions_and_Results.csv
        t0 = tic;
        lca_ds1 = bench10.cases.DS1_HPD.metrics.lca;
        lca_ds3 = bench10.cases.DS3_HPD.metrics.lca;
        lca_checks = [ ...
            pct_err(lca_ds1.emb.total_net_t,       data.lca_ref.by_id.LCA_104.Value); ...
            pct_err(lca_ds1.total.tot_lca_25yr_t,  data.lca_ref.by_id.LCA_110.Value); ...
            pct_err(lca_ds1.total.ci_lca_g_kwh,    data.lca_ref.by_id.LCA_112.Value); ...
            pct_err(lca_ds1.abatement.cpbt_lca_net_yr, data.lca_ref.by_id.LCA_116.Value); ...
            pct_err(lca_ds1.recipe.hh_daly_25yr,   data.lca_ref.by_id.LCA_118.Value); ...
            pct_err(lca_ds1.recipe.eq_tot_25yr,    data.lca_ref.by_id.LCA_119.Value); ...
            pct_err(lca_ds3.emb.total_net_t,       data.lca_ref.by_id.LCA_184.Value); ...
            pct_err(lca_ds3.total.tot_lca_25yr_t,  data.lca_ref.by_id.LCA_190.Value); ...
            pct_err(lca_ds3.total.ci_lca_g_kwh,    data.lca_ref.by_id.LCA_192.Value); ...
            pct_err(lca_ds3.abatement.cpbt_lca_net_yr, data.lca_ref.by_id.LCA_196.Value); ...
            pct_err(lca_ds3.recipe.hh_daly_25yr,   data.lca_ref.by_id.LCA_198.Value); ...
            pct_err(lca_ds3.recipe.eq_tot_25yr,    data.lca_ref.by_id.LCA_199.Value) ...
        ];
        max_lca_err = max(lca_checks);
        pass_s02 = (max_lca_err < 0.05);
        rt = toc(t0);
        ledger = add_row(ledger, 'SYS02', 'LCA_25yr', 'econ_lca_metrics(ISO14040+ReCiPe)', ...
            pass_s02, rt, 'MaxErr_12KPIs/DS3_Emb/DS3_CPBT', ...
            sprintf('%.5f%% / %.2f t / %.4f yr', max_lca_err, lca_ds3.emb.total_net_t, lca_ds3.abatement.cpbt_lca_net_yr), ...
            '<0.05% / 392.22 t / 1.2637 yr', 'Exact 25-yr LCA & ReCiPe 2016 match vs CSV');
        res.sys.lca_audit = struct('max_err_pct', max_lca_err, 'ds1', lca_ds1, 'ds3', lca_ds3);

        % SYS03: 3x3 ToU x Storage Priority Matrix (Base Paper P4/P5)
        t0 = tic;
        tou_mat  = sim_nanogrid_8760h('tou_priority_matrix', data, params);
        pass_s03 = all(isfinite(tou_mat.npc_inr_M(:))) && all(tou_mat.npc_inr_M(:) > 0);
        rt = toc(t0);
        ledger = add_row(ledger, 'SYS03', 'ToU_Priority', 'sim_nanogrid_8760h(tou_priority_matrix)', ...
            pass_s03, rt, 'NPC_Range_INR_M/PHS_Max_kWh', ...
            sprintf('[%.2f, %.2f]M / %.1f kWh', min(tou_mat.npc_inr_M(:)), max(tou_mat.npc_inr_M(:)), max(tou_mat.phs_dis_kwh(:))), ...
            '9/9 valid finite runs', '3 ToU regimes x 3 storage priorities (BESS/PHS/Split)');
        % Strip full nested results cells to keep .mat tidy
        tou_mat_save = rmfield(tou_mat, 'results');
        res.sys.tou_priority = tou_mat_save;

        % SYS04: 92-Run S01-S17 Sensitivity + PHS Ablation + 2D + 2nd-Life + 2,000x3 MC
        t0 = tic;
        sens_opts = struct('N_mc', N_mc, 'mc_verify_samples', mc_verify_n, 'verbose', false);
        sens_out  = run_sensitivity_and_mc(data, params, sens_opts);
        pass_s04  = (sens_out.verify_92.all_within_0p05pct == 1) && ...
                    (sens_out.mc.validation.max_err_npc_pct < 0.50);
        rt = toc(t0);
        ledger = add_row(ledger, 'SYS04', 'Sensitivity_MC', 'run_sensitivity_and_mc(92+MC2000x3)', ...
            pass_s04, rt, 'MaxErr92%/MC_ValErr%/Comb_P50_M', ...
            sprintf('%.4f%% / %.4f%% / %.2fM', max([sens_out.verify_92.max_err_npc_pct, sens_out.verify_92.max_err_lcoe_pct, sens_out.verify_92.max_err_co2_pct]), ...
                    sens_out.mc.validation.max_err_npc_pct, sens_out.mc.Combined.NPC_INR_M.P50), ...
            '<0.05% / <0.50% / finite', '92-run CSV match + PHS ablation + 2000x3 MC validated');
        res.sys.sensitivity_mc = sens_out;

        % SYS05: Metaheuristics (PSO/GA/GWO) + NSGA-II Exact Pareto + MDUP/AHP DMS 1-4
        t0 = tic;
        opt_opts = struct('n_pop', n_pop, 'max_iter', max_iter, 'nsga_pop', nsga_pop, ...
                          'nsga_gen', nsga_gen, 'verbose', false);
        opt_out  = run_metaheuristic_opt(data, params, opt_opts);
        cr_max   = max([opt_out.mcdm.DMS1_Economic.CR, opt_out.mcdm.DMS2_Environmental.CR, ...
                        opt_out.mcdm.DMS3_GridFriendly.CR, opt_out.mcdm.DMS4_Balanced.CR]);
        site_pso_ex_M = opt_out.site_constrained.pso.exact_8760.npc_inr / 1e6;
        ext_pso_ex_M  = opt_out.extended_nzeb.pso.exact_8760.npc_inr / 1e6;
        pass_s05 = (abs(site_pso_ex_M - bench10.cases.DS1_HPD.npc_inr / 1e6) < 0.05) && ...
                   (opt_out.nsga2.pareto_exact.n_points >= 3) && (cr_max < 0.10);
        rt = toc(t0);
        ledger = add_row(ledger, 'SYS05', 'Metaheuristics', 'run_metaheuristic_opt(PSO/GA/GWO+NSGA2+AHP)', ...
            pass_s05, rt, 'SitePSO8760_M/ExtPSO8760_M/ND_Pts/MaxCR', ...
            sprintf('%.3fM / %.3fM / %d pts / %.4f', site_pso_ex_M, ...
                    ext_pso_ex_M, opt_out.nsga2.pareto_exact.n_points, cr_max), ...
            '1077.263M / <850M / >=3 / <0.10', 'Exact-8760h PSO/GA/GWO + NSGA-II Pareto + AHP CR<0.10');
        res.sys.opt = opt_out;
    end

    % SYS06 (Conditional): Simulink Programmatic Builder Dry-Run
    if exist('verify_simulink_builder_dryrun', 'file') == 2
        t0 = tic;
        try
            sl_rep = verify_simulink_builder_dryrun(struct('quiet', true));
            pass_sl = logical(sl_rep.pass_all);
            rt = toc(t0);
            r_avg = sl_rep.report_avg;
            n_ss  = r_avg.n_subsystems;
            n_blk = r_avg.n_blocks;
            n_sig = r_avg.n_connections;
            n_mf  = sl_rep.mfunc_checks.n_passed;
            n_mft = sl_rep.mfunc_checks.n_total;
            ledger = add_row(ledger, 'SYS06', 'Simulink_DryRun', 'verify_simulink_builder_dryrun', ...
                pass_sl, rt, 'SS/Blocks/Signals/MFnc', ...
                sprintf('%d SS / %d blk / %d sig / %d/%d mfc', n_ss, n_blk, n_sig, n_mf, n_mft), ...
                '8 SS / 0 topo err / 100% params', 'Simulink builder dry-run + live embedded m-func audit');
            res.simulink_dryrun = struct( ...
                'pass_all', pass_sl, ...
                'n_subsystems', n_ss, ...
                'n_blocks', n_blk, ...
                'n_connections', n_sig, ...
                'n_masks', r_avg.n_masks, ...
                'n_mask_params', r_avg.n_mask_params, ...
                'param_checks_passed', r_avg.param_checks_passed, ...
                'executed_in_simulink', r_avg.executed_in_simulink, ...
                'mfunc_passed', n_mf, ...
                'mfunc_total', n_mft ...
            );
        catch err
            rt = toc(t0);
            ledger = add_row(ledger, 'SYS06', 'Simulink_DryRun', 'verify_simulink_builder_dryrun', ...
                false, rt, 'Error', err.message, '0 errors', 'Simulink builder dry-run failed');
            res.simulink_dryrun = struct('error', err.message);
        end
    end

    % =====================================================================
    % ASSEMBLE MASTER SUMMARY & EXPORT 6 CSV TABLES + .MAT BUNDLE
    % =====================================================================
    n_tests  = numel(ledger);
    n_passed = sum([ledger.pass]);
    all_pass = (n_passed == n_tests);
    total_s  = toc(t_suite_start);

    summary = res;
    summary.ledger        = ledger;
    summary.n_tests       = n_tests;
    summary.n_total       = n_tests;
    summary.n_passed      = n_passed;
    summary.n_failed      = n_tests - n_passed;
    summary.all_pass      = all_pass;
    summary.total_runtime_s = total_s;

    if save_outputs
        files = struct();
        files.verification_csv = fullfile(out_dir, 'matlab_test_verification_summary.csv');
        files.benchmark_csv    = fullfile(out_dir, 'matlab_ds1_ds2_ds3_benchmark.csv');
        files.phs_csv          = fullfile(out_dir, 'matlab_phs_hydraulics_tes_table.csv');
        files.islanding_csv    = fullfile(out_dir, 'matlab_islanding_16scenarios.csv');
        files.sens_mc_csv      = fullfile(out_dir, 'matlab_sensitivity_mc_summary.csv');
        files.opt_ahp_csv      = fullfile(out_dir, 'matlab_metaheuristic_pareto_ahp.csv');
        files.mat_bundle       = fullfile(out_dir, 'matlab_nanogrid_results.mat');

        write_verification_csv(files.verification_csv, ledger);
        write_phs_csv(files.phs_csv, phs_hyd, data.phs_ref);
        write_islanding_csv(files.islanding_csv, isl_mat);
        if run_sys_studies
            write_benchmark_csv(files.benchmark_csv, bench10, data.bench_ds);
            write_sens_mc_csv(files.sens_mc_csv, sens_out);
            write_opt_ahp_csv(files.opt_ahp_csv, opt_out);
        end

        summary.output_files = files;
        summary_clean = strip_handles(summary);
        summary = summary_clean;
        save(files.mat_bundle, '-v7', 'summary');
    end

    % ---------------------------------------------------------------------
    % Print Crisp PASS/FAIL Summary Table
    % ---------------------------------------------------------------------
    if verbose
        fprintf('\n%-7s | %-14s | %-6s | %6s | %-34s | %s\n', ...
            'Test_ID', 'Category', 'Status', 'Time_s', 'Measured_Key_Metric', 'Target_or_Ref');
        fprintf('%s\n', repmat('-', 1, 108));
        for k = 1:n_tests
            st_str = 'FAIL';
            if ledger(k).pass
                st_str = 'PASS';
            end
            fprintf('%-7s | %-14s | %-6s | %6.2f | %-34s | %s\n', ...
                ledger(k).id, ledger(k).category, st_str, ledger(k).runtime_s, ...
                trunc_str(ledger(k).measured, 34), ledger(k).target);
        end
        fprintf('%s\n', repmat('-', 1, 108));
        fprintf('OVERALL VERIFICATION: %d / %d PASSED (%.1f%%) | Total Runtime: %.2f s\n', ...
            n_passed, n_tests, 100.0 * n_passed / max(1, n_tests), total_s);
        if save_outputs
            fprintf('Exported 6 CSV tables + matlab_nanogrid_results.mat to:\n  %s\n', out_dir);
        end
        fprintf('================================================================================\n');
    end

    assert(all_pass, sprintf('run_all_nanogrid_tests: %d of %d tests FAILED!', n_tests - n_passed, n_tests));
end

% =========================================================================
% CSV WRITERS (100% Pure MATLAB/Octave fopen/fprintf -- Zero writetable)
% =========================================================================

function write_verification_csv(fpath, ledger)
    fid = fopen(fpath, 'w');
    assert(fid > 0, sprintf('Cannot open %s for writing', fpath));
    fprintf(fid, 'Test_ID,Category,Module_Function,Status,Runtime_s,Key_Metric_Name,Measured_Value,Target_or_Ref,Pass_Criteria\n');
    for k = 1:numel(ledger)
        st = 'FAIL';
        if ledger(k).pass; st = 'PASS'; end
        fprintf(fid, '%s,%s,%s,%s,%.3f,%s,%s,%s,%s\n', ...
            csv_q(ledger(k).id), csv_q(ledger(k).category), csv_q(ledger(k).func), ...
            st, ledger(k).runtime_s, csv_q(ledger(k).metric_name), ...
            csv_q(ledger(k).measured), csv_q(ledger(k).target), csv_q(ledger(k).criteria));
    end
    fclose(fid);
end

function write_benchmark_csv(fpath, bench10, bds)
    fid = fopen(fpath, 'w');
    assert(fid > 0, sprintf('Cannot open %s for writing', fpath));
    fprintf(fid, ['Case_Key,Architecture,Strategy,PV_kWp,Wind_kW,BESS_kWh,PHS_Usable_kWh,', ...
                  'MATLAB_NPC_INR_M,CSV_Ref_NPC_INR_M,NPC_Err_pct,LCOE_INR_kWh,LCOE_Err_pct,', ...
                  'Grid_Import_kWh,Imp_Err_pct,PV_kWh,Wind_kWh,PHS_Dis_kWh,Peak_Grid_kW,Peak_Err_pct,', ...
                  'CO2_Gross_t_yr,CO2_Err_pct,SPP_yr,IRR_real_pct,Tier1_Autonomy_hr,LCOHESS_INR_kWh,', ...
                  'LCA_Emb_Net_tCO2e,LCA_25yr_Total_tCO2e,LCA_CI_g_kWh,CPBT_yr\n']);
    for k = 1:numel(bench10.keys)
        key = bench10.keys{k};
        r   = bench10.cases.(key);
        ref = bds.by_key.(key);
        lca = r.metrics.lca;
        fprintf(fid, ['%s,%s,%s,%.1f,%.1f,%.1f,%.4f,', ...
                      '%.4f,%.4f,%.6f,%.4f,%.6f,', ...
                      '%.2f,%.6f,%.2f,%.2f,%.2f,%.2f,%.6f,', ...
                      '%.2f,%.6f,%s,%s,%.4f,%s,', ...
                      '%.4f,%.4f,%.4f,%s\n'], ...
            csv_q(key), csv_q(r.name), csv_q(r.strategy), ...
            r.pv_kw, r.wt_kw, r.bat_kwh, r.phs_usable_kwh, ...
            r.npc_inr / 1e6, ref.NPC_INR / 1e6, bench10.verify.err_npc_pct(k), ...
            r.lcoe_inr, bench10.verify.err_lcoe_pct(k), ...
            r.e_grid_imp_kwh, bench10.verify.err_imp_pct(k), ...
            r.e_pv_kwh, r.e_wt_kwh, r.e_phs_dis_ac_kwh, ...
            r.peak_grid_kw, bench10.verify.err_peak_pct(k), ...
            r.co2_gross_t_yr, bench10.verify.err_co2_pct(k), ...
            fmt_num(r.simple_payback_yr, '%.2f'), fmt_num(r.irr_real_pct, '%.2f'), ...
            r.tier1_autonomy_hr, fmt_num(r.lcohess_inr, '%.2f'), ...
            lca.emb.total_net_t, lca.total.tot_lca_25yr_t, lca.total.ci_lca_g_kwh, ...
            fmt_num(lca.abatement.cpbt_lca_net_yr, '%.4f'));
    end
    fclose(fid);
end

function write_phs_csv(fpath, phs_hyd, phs_ref)
    fid = fopen(fpath, 'w');
    assert(fid > 0, sprintf('Cannot open %s for writing', fpath));
    fprintf(fid, ['Case_ID,Case_Name,V_usable_m3,H_gross_m,D_pipe_m,L_pipe_m,Q_Ls,v_ms,Re,', ...
                  'f_D,h_f_m,h_m_m,h_loss_m,H_turb_m,H_pump_m,P_pump_elec_kW,P_turb_elec_kW,', ...
                  'E_grav_kWh,E_in_kWh,E_out_kWh,CSV_Ref_E_out_kWh,t_cycle_hr,RTE_pct,', ...
                  'Pct_Daily_Load,Autonomy_Avg_s,TES_El_Equiv_kWh,TES_vs_PHS_Ratio\n']);
    cnames = {'case1', 'case2', 'case3'};
    for k = 1:3
        cn = cnames{k};
        c  = phs_hyd.(cn);
        ref_e = phs_ref.by_symbol.(cn).E_out_el;
        fprintf(fid, ['%s,%s,%.2f,%.2f,%.4f,%.2f,%.2f,%.4f,%.1f,', ...
                      '%.6f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,', ...
                      '%.4f,%.4f,%.4f,%.4f,%.4f,%.2f,', ...
                      '%.5f,%.2f,%.4f,%.2f\n'], ...
            cn, csv_q(c.name), c.V_usable_m3, c.H_gross_m, c.D_pipe_m, c.L_pipe_m, ...
            c.Q_Ls, c.v_ms, c.Re, c.f_D, c.h_f, c.h_m, c.h_loss, ...
            c.H_turb, c.H_pump, c.P_pump_elec_kW, c.P_turb_elec_kW, ...
            c.E_grav_kWh, c.E_in_kWh, c.E_out_kWh, ref_e, c.t_cycle_hr, c.RTE_pct, ...
            c.pct_daily_load, c.autonomy_avg_sec, c.E_tes_el_kWh, c.tes_vs_phs_ratio);
    end
    % Add Chilled-Water TES Reference Row (same 90 m3 volume)
    c1 = phs_hyd.case1;
    fprintf(fid, ['TES_90m3,"Chilled-Water TES Alternative (90 m3 dT=8C COP=4)",%.2f,0.00,0.0000,0.00,0.00,0.0000,0.0,', ...
                  '0.000000,0.0000,0.0000,0.0000,0.0000,0.0000,0.0000,0.0000,', ...
                  '%.4f,%.4f,%.4f,209.3023,0.0000,90.00,%.5f,%.2f,%.4f,1.00\n'], ...
        c1.V_usable_m3, c1.E_tes_th_kWh, c1.E_tes_el_kWh / 0.90, c1.E_tes_el_kWh, ...
        100.0 * c1.E_tes_el_kWh / (6184561.34 / 365.0), (c1.E_tes_el_kWh / 706.0) * 3600.0, c1.E_tes_el_kWh);
    fclose(fid);
end

function write_islanding_csv(fpath, isl_mat)
    fid = fopen(fpath, 'w');
    assert(fid > 0, sprintf('Cannot open %s for writing', fpath));
    fprintf(fid, ['Scenario_ID,Category,IEEE_Cat,Peak_ROCOF_Hz_s,Peak_VUI_pct,Peak_dVUI_pct,', ...
                  'Extreme_V1_pu,Expected_Decision,Passive_Decision,Passive_Tier,Passive_Det_ms,', ...
                  'Active_Decision,Active_Det_ms,Pass\n']);
    sc = isl_mat.scenarios;
    n_sc = numel(sc.Scenario_ID);
    for k = 1:n_sc
        fprintf(fid, '%s,%s,%d,%.4f,%.4f,%.4f,%.4f,%s,%s,%s,%s,%s,%s,%d\n', ...
            csv_q(sc.Scenario_ID{k}), csv_q(sc.Category{k}), sc.IEEE_Cat(k), ...
            sc.Peak_ROCOF_Hz_s(k), sc.Peak_VUI_pct(k), sc.Peak_dVUI_pct(k), ...
            sc.Extreme_V1_pu(k), csv_q(sc.Expected_Decision{k}), ...
            csv_q(sc.Passive_Decision{k}), csv_q(sc.Passive_Tier{k}), ...
            fmt_num(sc.Passive_Det_ms(k), '%.2f'), csv_q(sc.Active_Decision{k}), ...
            fmt_num(sc.Active_Det_ms(k), '%.2f'), double(sc.Pass(k)));
    end
    fclose(fid);
end

function write_sens_mc_csv(fpath, sens_out)
    fid = fopen(fpath, 'w');
    assert(fid > 0, sprintf('Cannot open %s for writing', fpath));
    fprintf(fid, 'Section,ID_or_Mode,Label_or_Metric,Base_Value,Low_or_Mean,High_or_Std,Span_M_or_P5,Elast_or_P50,LCOE_Span_or_P95,Notes\n');

    % 1. Tornado 17-Parameter Rankings
    tor = sens_out.tornado;
    base_npc_M = sens_out.anchor.ds3_base.npc_inr / 1e6;
    for k = 1:numel(tor.rank_pids)
        fprintf(fid, 'Tornado_S01_S17,%s,%s,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%s\n', ...
            csv_q(tor.rank_pids{k}), csv_q(tor.rank_names{k}), base_npc_M, ...
            tor.d_lo_M(k), tor.d_hi_M(k), tor.span_M(k), tor.elasticity_npc(k), ...
            tor.lcoe_span_inr(k), sprintf('Rank_%d_of_17', k));
    end

    % 2. 92-Run Benchmark Verification
    v92 = sens_out.verify_92;
    fprintf(fid, 'Verify_92Runs,CSV_Audit,"Max Pct Error vs Sensitivity_Analysis_Results.csv",0.0000,%.6f,%.6f,%.6f,%.6f,0.0500,%s\n', ...
        v92.max_err_npc_pct, v92.max_err_lcoe_pct, v92.max_err_co2_pct, v92.max_err_bill_pct, ...
        csv_q('Cols:Low=NPC_Err;High=LCOE_Err;Span=CO2_Err;Elast=Bill_Err'));

    % 3. PHS Ablation (6 cases)
    abl = sens_out.phs_ablation;
    for k = 1:numel(abl.labels)
        fprintf(fid, 'PHS_Ablation,ABL_%02d,%s,%.4f,%.4f,%.2f,%.2f,%.2f,%.4f,%s\n', ...
            k, csv_q(abl.labels{k}), abl.npc_inr_M(k), abl.lcoe_inr(k), ...
            abl.phs_dis_kwh(k), abl.phs_loss_kwh(k), abl.co2_t_yr(k), ...
            abl.lca_emb_net_t(k), csv_q('Base=NPC_M;Low=LCOE;High=Dis_kWh;Span=Loss_kWh;Elast=CO2_t;P95=Emb_t'));
    end

    % 4. Second-Life BESS (Base Paper P1)
    sl = sens_out.second_life_bess;
    for k = 1:numel(sl.labels)
        fprintf(fid, 'SecondLife_BESS,SL_%02d,%s,%.4f,%.4f,%.4f,%.2f,0.0000,0.0000,%s\n', ...
            k, csv_q(sl.labels{k}), sl.npc_inr_M(k), sl.lcoe_inr(k), ...
            sl.capex_inr_M(k), sl.irr_real_pct(k), csv_q('Base=NPC_M;Low=LCOE;High=CAPEX_M;Span=IRR_pct'));
    end

    % 5. Monte Carlo 2000 x 3 Modes
    modes = {'Normal', 'Beta', 'Combined'};
    kpis  = {'NPC_INR_M', 'LCOE_INR_kWh', 'LCOHESS_INR_kWh', 'CO2_t_yr', 'IRR_pct'};
    for m = 1:numel(modes)
        mn = modes{m};
        for j = 1:numel(kpis)
            kn = kpis{j};
            s  = sens_out.mc.(mn).(kn);
            fprintf(fid, 'MonteCarlo_2000,%s,%s,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%s\n', ...
                mn, kn, s.base, s.mean, s.std, s.P5, s.P50, s.P95, ...
                csv_q(sprintf('CV=%.2f%%;ProbBetter=%.1f%%', s.CV_pct, s.prob_better_than_base_pct)));
        end
    end

    % 6. MC Full-8760h Validation
    mv = sens_out.mc.validation;
    fprintf(fid, 'MC_Validation,8760h_CrossCheck,"Full 8760h Audit of Combined MC Draws",%d,%.5f,%.5f,%.5f,%.5f,0.5000,%s\n', ...
        mv.n_verified_8760h, mv.mean_err_npc_pct, mv.max_err_npc_pct, ...
        mv.max_err_lcoe_pct, mv.max_err_co2_pct, csv_q('Low=MeanNPC_Err%;High=MaxNPC_Err%;Span=MaxLCOE_Err%;Elast=MaxCO2_Err%'));
    fclose(fid);
end

function write_opt_ahp_csv(fpath, opt_out)
    fid = fopen(fpath, 'w');
    assert(fid > 0, sprintf('Cannot open %s for writing', fpath));
    fprintf(fid, ['Section,Space_or_ID,Algorithm_or_DMS,PV_kWp,Wind_kW,BESS_kWh,PHS_Code,', ...
                  'NPC_INR_M,LCOE_INR_kWh,CO2_t_yr,Peak_Grid_kW,Grid_STD_kW,IRR_pct,', ...
                  'Conv_Iter_or_CR,MDUP_Dist_or_Runtime_s\n']);

    % 1. Single-Objective Site-Constrained & Extended nZEB (Exact 8,760h Polished KPIs)
    spaces = {'site_constrained', 'extended_nzeb'};
    algos  = {'pso', 'ga', 'gwo'};
    for si = 1:2
        sp = spaces{si};
        for ai = 1:3
            ag = opt_out.(sp).(algos{ai});
            ex = ag.exact_8760;
            fprintf(fid, 'SingleObj_%s,%s,%s,%.2f,%.2f,%.2f,%d,%.4f,%.4f,%.2f,%.2f,%.2f,%.2f,%d,%.3f\n', ...
                sp, sp, ag.algorithm, ag.best_x(1), ag.best_x(2), ag.best_x(3), round(ag.best_x(4)), ...
                ex.npc_inr / 1e6, ex.lcoe_inr, ex.co2_gross_t_yr, ex.peak_grid_kw, ...
                ex.grid_net_std_kW, ex.irr_real_pct, ag.conv_iter, ag.runtime_s);
        end
    end

    % 2. NSGA-II Exact 8,760h Pareto Front (Extended nZEB)
    pe = opt_out.nsga2.pareto_exact;
    for k = 1:pe.n_points
        fprintf(fid, 'NSGA2_Pareto_Ext,PAR_EXT_%02d,NSGA-II_Exact8760,%.2f,%.2f,%.2f,%d,%.4f,%.4f,%.2f,%.2f,%.2f,%.2f,0,%.3f\n', ...
            k, pe.PV_kWp(k), pe.Wind_kW(k), pe.BESS_kWh(k), round(pe.PHS_code(k)), ...
            pe.NPC_INR_M(k), pe.LCOE_INR(k), pe.CO2_t_yr(k), pe.Peak_Grid_kW(k), ...
            pe.Grid_STD_kW(k), pe.IRR_pct(k), opt_out.nsga2.runtime_s);
    end

    % 3. NSGA-II Exact 8,760h Pareto Front (Site-Constrained)
    ps = opt_out.nsga2_site.pareto_exact;
    for k = 1:ps.n_points
        fprintf(fid, 'NSGA2_Pareto_Site,PAR_SITE_%02d,NSGA-II_Exact8760,%.2f,%.2f,%.2f,%d,%.4f,%.4f,%.2f,%.2f,%.2f,%.2f,0,%.3f\n', ...
            k, ps.PV_kWp(k), ps.Wind_kW(k), ps.BESS_kWh(k), round(ps.PHS_code(k)), ...
            ps.NPC_INR_M(k), ps.LCOE_INR(k), ps.CO2_t_yr(k), ps.Peak_Grid_kW(k), ...
            ps.Grid_STD_kW(k), ps.IRR_pct(k), opt_out.nsga2_site.runtime_s);
    end

    % 4. MDUP + Saaty AHP Stakeholder Designs (DMS 1-4 Extended & Site)
    dms_keys = {'DMS1_Economic', 'DMS2_Environmental', 'DMS3_GridFriendly', 'DMS4_Balanced'};
    for k = 1:4
        d = opt_out.mcdm.(dms_keys{k});
        fprintf(fid, 'MDUP_AHP_Ext,%s,%s,%.2f,%.2f,%.2f,%d,%.4f,%.4f,%.2f,%.2f,%.2f,%.2f,%.6f,%.5f\n', ...
            dms_keys{k}, csv_q(d.label), d.PV_kWp, d.Wind_kW, d.BESS_kWh, round(d.PHS_code), ...
            d.NPC_INR_M, d.LCOE_INR, d.CO2_t_yr, d.Peak_Grid_kW, d.Grid_STD_kW, d.IRR_pct, ...
            d.CR, d.mdup_dist);
    end
    for k = 1:4
        d = opt_out.mcdm_site.(dms_keys{k});
        fprintf(fid, 'MDUP_AHP_Site,%s,%s,%.2f,%.2f,%.2f,%d,%.4f,%.4f,%.2f,%.2f,%.2f,%.2f,%.6f,%.5f\n', ...
            dms_keys{k}, csv_q(d.label), d.PV_kWp, d.Wind_kW, d.BESS_kWh, round(d.PHS_code), ...
            d.NPC_INR_M, d.LCOE_INR, d.CO2_t_yr, d.Peak_Grid_kW, d.Grid_STD_kW, d.IRR_pct, ...
            d.CR, d.mdup_dist);
    end
    fclose(fid);
end

% =========================================================================
% SMALL PURE-.M HELPERS
% =========================================================================

function ledger = add_row(ledger, id, cat, fn, pass_flag, rt, mname, meas, tgt, crit)
    idx = numel(ledger) + 1;
    ledger(idx).id          = id;
    ledger(idx).category    = cat;
    ledger(idx).func        = fn;
    ledger(idx).pass        = logical(pass_flag);
    ledger(idx).runtime_s   = rt;
    ledger(idx).metric_name = mname;
    ledger(idx).measured    = meas;
    ledger(idx).target      = tgt;
    ledger(idx).criteria    = crit;
end

function e = pct_err(val, ref)
    e = 100.0 * abs(val - ref) / max(1e-9, abs(ref));
end

function s = fmt_num(x, fmt)
    if isempty(x) || ~isfinite(x)
        s = 'N/A';
    else
        s = sprintf(fmt, x);
    end
end

function out = csv_q(str)
    if isempty(str)
        out = '';
        return;
    end
    s = char(str);
    if ~isempty(strfind(s, ',')) || ~isempty(strfind(s, '"')) || ~isempty(strfind(s, sprintf('\n')))
        s = strrep(s, '"', '""');
        out = ['"', s, '"'];
    else
        out = s;
    end
end

function s = trunc_str(str, max_len)
    if numel(str) <= max_len
        s = str;
    else
        s = [str(1:(max_len - 3)), '...'];
    end
end

function env_str = get_runtime_env()
    if exist('OCTAVE_VERSION', 'builtin')
        env_str = ['GNU Octave ', version()];
    else
        env_str = ['MATLAB ', version()];
    end
end

function val = get_opt(s, fname, def)
    if isstruct(s) && isfield(s, fname) && ~isempty(s.(fname))
        val = s.(fname);
    else
        val = def;
    end
end

function out = strip_handles(in)
% Recursively remove function handles so save(...,'-v7') succeeds cleanly
% in both GNU Octave 10.3.0 and MATLAB R2022b+.
    if isa(in, 'function_handle')
        out = func2str(in);
    elseif isstruct(in)
        fns = fieldnames(in);
        out = in;
        for k = 1:numel(in)
            for j = 1:numel(fns)
                fn = fns{j};
                out(k).(fn) = strip_handles(in(k).(fn));
            end
        end
    elseif iscell(in)
        out = in;
        for k = 1:numel(in)
            out{k} = strip_handles(in{k});
        end
    else
        out = in;
    end
end

function s_out = decimate_struct_ts(s_in, stride)
% Decimate long 1D/2D time-series arrays (length > 1500) by stride to keep
% matlab_nanogrid_results.mat compact while preserving exact metrics/scalars.
    s_out = s_in;
    if stride <= 1 || ~isstruct(s_in) || numel(s_in) ~= 1
        return;
    end
    fns = fieldnames(s_in);
    % Detect primary time vector length
    n_t = 0;
    if isfield(s_in, 't_s') && isnumeric(s_in.t_s)
        n_t = numel(s_in.t_s);
    elseif isfield(s_in, 't') && isnumeric(s_in.t)
        n_t = numel(s_in.t);
    end
    if n_t <= 1500
        return;
    end
    idx = unique([1:stride:n_t, n_t]);
    for j = 1:numel(fns)
        fn = fns{j};
        v  = s_in.(fn);
        if isnumeric(v) || islogical(v)
            if isvector(v) && numel(v) == n_t
                s_out.(fn) = v(idx);
            elseif size(v, 1) == n_t && ndims(v) == 2
                s_out.(fn) = v(idx, :);
            end
        elseif isstruct(v) && numel(v) == 1 && (strcmp(fn, 'srf') || strcmp(fn, 'water_hammer'))
            s_out.(fn) = decimate_struct_ts_len(v, n_t, idx);
        end
    end
end

function sub_out = decimate_struct_ts_len(sub_in, n_t, idx)
    sub_out = sub_in;
    fns = fieldnames(sub_in);
    for j = 1:numel(fns)
        fn = fns{j};
        v  = sub_in.(fn);
        if (isnumeric(v) || islogical(v)) && isvector(v) && numel(v) == n_t
            sub_out.(fn) = v(idx);
        end
    end
end
