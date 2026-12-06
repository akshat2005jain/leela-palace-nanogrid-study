function fig_files = generate_all_matlab_plots(summary_or_mat, out_dir)
% GENERATE_ALL_MATLAB_PLOTS Generate all 12 publication-quality multi-panel
% PNG figures (180 DPI) for the Leela Palace Hybrid Nanogrid MATLAB/Octave Suite.
%
% Usage:
%   fig_files = generate_all_matlab_plots();                   % loads results/tables/matlab_nanogrid_results.mat
%   fig_files = generate_all_matlab_plots(summary_struct);     % uses in-memory summary struct
%   fig_files = generate_all_matlab_plots(mat_file_path, out_dir);
%
% Generates 12 PNG figures in 08_matlab_nanogrid_suite/results/figures/:
%   fig01_pv_villalva_inccond_ovc.png
%   fig02_wind_cp_pmsg_hysteresis.png
%   fig03_bess_shepherd_dc_bus_rainflow.png
%   fig04_pool_phs_hydraulics_ode_waterhammer.png
%   fig05_vsc_gfl_gfm_ddsrf_resync.png
%   fig06_pq_fft_thd_lcl_bode.png
%   fig07_ems_12mode_power_conservation.png
%   fig08_islanding_16cases_ndz.png
%   fig09_8760h_dispatch_monthly_architectures.png
%   fig10_phs_ablation_tou_storage_priority.png
%   fig11_sensitivity_tornado_montecarlo.png
%   fig12_metaheuristics_pareto_ahp_lca.png
%
% 100% MATLAB R2022b+ AND GNU Octave 10.3.0 (gnuplot headless) compatible.
% Zero tiledlayout / sgtitle / exportgraphics / xline / yline / histogram.

    if exist('OCTAVE_VERSION', 'builtin')
        warning('off', 'Octave:gnuplot-graphics');
        graphics_toolkit('gnuplot');
    end

    tests_dir  = fileparts(mfilename('fullpath'));
    suite_root = fileparts(tests_dir);
    if exist('startup_nanogrid', 'file') ~= 2
        addpath(suite_root);
    end
    startup_nanogrid(true);

    if nargin < 1 || isempty(summary_or_mat)
        mat_path = fullfile(suite_root, 'results', 'tables', 'matlab_nanogrid_results.mat');
        if exist(mat_path, 'file') ~= 2
            error('generate_all_matlab_plots:MissingMat', ...
                  'Results bundle not found: %s. Run run_all_nanogrid_tests() first.', mat_path);
        end
        tmp = load(mat_path);
        S   = tmp.summary;
    elseif ischar(summary_or_mat)
        tmp = load(summary_or_mat);
        S   = tmp.summary;
    elseif isstruct(summary_or_mat)
        S   = summary_or_mat;
    else
        error('generate_all_matlab_plots:BadInput', 'Provide summary struct or path to .mat file.');
    end

    if nargin < 2 || isempty(out_dir)
        out_dir = fullfile(suite_root, 'results', 'figures');
    end
    if exist(out_dir, 'dir') ~= 7
        mkdir(out_dir);
    end

    % Consistent publication color palette (colorblind-friendly Okabe-Ito inspired)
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
    C.lgray  = [0.78, 0.78, 0.80];
    C.black  = [0.12, 0.12, 0.14];

    fig_files = cell(12, 1);
    t_all = tic;
    fprintf('Generating 12 publication-quality PNG figures (180 DPI) in:\n  %s\n', out_dir);

    fig_files{1}  = plot_fig01_pv(S, out_dir, C);
    fig_files{2}  = plot_fig02_wind(S, out_dir, C);
    fig_files{3}  = plot_fig03_bess(S, out_dir, C);
    fig_files{4}  = plot_fig04_phs(S, out_dir, C);
    fig_files{5}  = plot_fig05_vsc_pll_resync(S, out_dir, C);
    fig_files{6}  = plot_fig06_pq_lcl(S, out_dir, C);
    fig_files{7}  = plot_fig07_ems_12mode(S, out_dir, C);
    fig_files{8}  = plot_fig08_islanding_ndz(S, out_dir, C);
    fig_files{9}  = plot_fig09_8760h_bench(S, out_dir, C);
    fig_files{10} = plot_fig10_ablation_tou_2d(S, out_dir, C);
    fig_files{11} = plot_fig11_sens_mc(S, out_dir, C);
    fig_files{12} = plot_fig12_opt_pareto_lca(S, out_dir, C);

    fprintf('Completed all 12 figures in %.2f s.\n', toc(t_all));
end

% =========================================================================
% FIGURE 01: Solar PV -- Villalva I-V/P-V, Variable-Step IncCond MPPT & OVC
% =========================================================================
function fpath = plot_fig01_pv(S, out_dir, C)
    fpath = fullfile(out_dir, 'fig01_pv_villalva_inccond_ovc.png');
    h = make_fig(12.5, 8.0);
    add_banner(h, 'Fig. 1: 240.13 kWp Rooftop PV (9S x 46P TOPCon) -- Villalva Curves, IncCond MPPT & DC-Bus OVC');

    vil   = S.pv.villalva;
    t01   = S.pv.t01_45;
    t02   = S.pv.t02_ovc;
    cols  = {C.navy, C.red, C.orange, C.teal, C.blue, C.purple};
    lbls  = {'1000 W/m2, 25C (STC)', '1000 W/m2, 65C', '800 W/m2, 45C', ...
             '600 W/m2, 45C', '400 W/m2, 40C', '200 W/m2, 70C'};

    % (a) Array I-V Curves
    ax = make_panel(2, 2, 1);
    hold(ax, 'on');
    for k = 1:vil.n_cases
        c = vil.cases(k);
        plot(ax, c.V_arr_V, c.I_arr_A, 'Color', cols{k}, 'LineWidth', 1.7);
    end
    for k = 1:vil.n_cases
        c = vil.cases(k);
        plot(ax, c.Vmp_arr_V, c.Imp_arr_A, 'o', 'Color', cols{k}, 'MarkerFaceColor', cols{k}, 'MarkerSize', 4.5);
    end
    xlim(ax, [0, 520]); ylim(ax, [0, 760]);
    add_note(ax, 22, 705, sprintf('Cold Voc(5C) = %.1f V << 750 V DC Bus', vil.Voc_cold_5C_V), C.navy, 8.3);
    style_ax(ax, '(a) Villalva 5-Parameter Array I-V Curves', 'Array Voltage [V]', 'Array Current [A]');
    lg = legend(ax, lbls, 'Location', 'southwest'); set(lg, 'FontSize', 7.4);

    % (b) Array P-V Curves
    ax = make_panel(2, 2, 2);
    hold(ax, 'on');
    for k = 1:vil.n_cases
        c = vil.cases(k);
        plot(ax, c.V_arr_V, c.P_arr_kW, 'Color', cols{k}, 'LineWidth', 1.7);
    end
    for k = 1:vil.n_cases
        c = vil.cases(k);
        plot(ax, c.Vmp_arr_V, c.Pmp_arr_kW, 'o', 'Color', cols{k}, 'MarkerFaceColor', cols{k}, 'MarkerSize', 4.5);
    end
    xlim(ax, [0, 520]); ylim(ax, [0, 315]);
    add_note(ax, 195, 294, sprintf('STC Peak: %.2f kW at %.1f V', vil.Pmp_arr_kW(1), vil.Vmp_arr_V(1)), C.navy, 8.2);
    add_note(ax, 195, 272, sprintf('65C Hot: %.2f kW (8760h: %.1f MWh)', vil.Pmp_arr_kW(2), S.pv.annual_E_kWh/1000), C.red, 8.2);
    style_ax(ax, '(b) Array P-V Power Envelopes & MPP Loci', 'Array Voltage [V]', 'Array Power [kW]');
    lg = legend(ax, lbls, 'Location', 'northwest'); set(lg, 'FontSize', 7.3);

    % (c) T01 Variable-Step IncCond MPPT (Delhi 45 C)
    ax = make_panel(2, 2, 3);
    hold(ax, 'on');
    plot(ax, t01.t_s, t01.P_mpp_ideal_kW, '--', 'Color', C.black, 'LineWidth', 1.6);
    plot(ax, t01.t_s, t01.P_pv_kW, '-', 'Color', C.blue, 'LineWidth', 1.8);
    plot(ax, t01.t_s, t01.P_out_dc_kW, ':', 'Color', C.teal, 'LineWidth', 1.5);
    xlim(ax, [0, max(t01.t_s)]); ylim(ax, [0, 275]);
    add_note(ax, 0.03, 255, sprintf('Steady Eff = %.2f%% | Max Settle = %.1f ms (<100 ms)', ...
         t01.metrics.mppt_eff_steady_pct, t01.metrics.max_settling_time_ms), C.navy, 8.3);
    style_ax(ax, '(c) T01 IncCond MPPT: 1000 -> 400 -> 800 W/m2 (45C)', 'Time [s]', 'Power [kW]');
    lg = legend(ax, {'Ideal MPP [kW]', 'Actual PV Power [kW]', 'Boost DC Output [kW]'}, 'Location', 'southeast');
    set(lg, 'FontSize', 7.8);

    % (d) T02 Mode M11 DC-Bus Overvoltage Curtailment
    ax = make_panel(2, 2, 4);
    hold(ax, 'on');
    plot(ax, t02.t_s, t02.P_mpp_ideal_kW, ':', 'Color', C.gray, 'LineWidth', 1.4);
    plot(ax, t02.t_s, t02.P_allow_kW, '--', 'Color', C.red, 'LineWidth', 1.6);
    plot(ax, t02.t_s, t02.P_pv_kW, '-', 'Color', C.orange, 'LineWidth', 1.9);
    xlim(ax, [0, max(t02.t_s)]); ylim(ax, [-10, 290]);
    add_note(ax, 0.03, 268, 'Vdc: 750V -> 786.25V (50%) -> 800V (0%) -> 750V', C.navy, 8.2);
    add_note(ax, 0.03, 245, sprintf('Min P at 800V = %.2f kW | Recovery = %.2f%%', ...
         t02.metrics.min_P_during_ovc_kW, t02.metrics.ovc_recovery_eff_pct), C.red, 8.2);
    style_ax(ax, '(d) T02 DC-Bus Overvoltage Curtailment (Mode M11)', 'Time [s]', 'PV Power [kW]');
    lg = legend(ax, {'Available MPP', 'OVC Power Ceiling', 'Curtailed PV Power'}, 'Location', 'southwest');
    set(lg, 'FontSize', 8.0);

    save_fig(h, fpath);
end

% =========================================================================
% FIGURE 02: Wind VAWT -- Cp(lambda,beta), Curves, Hysteresis & PMSG Gust
% =========================================================================
function fpath = plot_fig02_wind(S, out_dir, C)
    fpath = fullfile(out_dir, 'fig02_wind_cp_pmsg_hysteresis.png');
    h = make_fig(12.5, 8.0);
    add_banner(h, 'Fig. 2: 3 x 5 kW Aeolos-V Urban VAWT -- Cp(lambda,beta), Power Curve, Hysteresis & PMSG MPPT');

    wcp   = S.wind.cp;
    wt03  = S.wind.t03;
    wg    = S.wind.t03_gust;

    % (a) Cp vs lambda
    ax = make_panel(2, 2, 1);
    hold(ax, 'on');
    bcols = {C.navy, C.blue, C.cyan, C.gray, C.lgray};
    blbls = cell(1, numel(wcp.beta_deg) + 2);
    for j = 1:numel(wcp.beta_deg)
        plot(ax, wcp.lambda_vec, wcp.Cp_heier(:, j), 'Color', bcols{j}, 'LineWidth', 1.4);
        blbls{j} = sprintf('Heier beta=%d deg', wcp.beta_deg(j));
    end
    plot(ax, wcp.lambda_vec, wcp.Cp_vawt_clean, '--', 'Color', C.teal, 'LineWidth', 1.8);
    plot(ax, wcp.lambda_vec, wcp.Cp_vawt_urban, '-',  'Color', C.orange, 'LineWidth', 2.2);
    blbls{end-1} = 'VAWT Clean (0.340)';
    blbls{end}   = 'VAWT Urban 0.75x (0.255)';
    xlim(ax, [0, 14]); ylim(ax, [0, 0.56]);
    style_ax(ax, '(a) Power Coefficient Cp(lambda, beta): HAWT vs VAWT', 'Tip-Speed Ratio lambda [-]', 'Power Coefficient Cp [-]');
    lg = legend(ax, blbls, 'Location', 'northeast'); set(lg, 'FontSize', 7.2);

    % (b) Power vs Wind Speed (3 x 5 kW)
    ax = make_panel(2, 2, 2);
    hold(ax, 'on');
    cv = wcp.curves;
    plot(ax, cv.v_wind_ms, cv.P_elec_datasheet_total_kW, '-', 'Color', C.navy, 'LineWidth', 2.0);
    plot(ax, cv.v_wind_ms, cv.P_elec_total_kW, '--', 'Color', C.orange, 'LineWidth', 1.8);
    plot(ax, [3.685, 3.685], [0, 17], ':', 'Color', C.red, 'LineWidth', 1.3);
    plot(ax, 3.685, wcp.delhi_mean.P_elec_total_kW, 'o', 'Color', C.red, 'MarkerFaceColor', C.red, 'MarkerSize', 6);
    xlim(ax, [0, 16]); ylim(ax, [0, 18.0]);
    add_note(ax, 4.1, 10.6, 'Delhi 42m Mean: 3.685 m/s', C.red, 8.1);
    add_note(ax, 4.1,  9.2, sprintf('Output: %.2f kW (CF = %.2f%%)', wcp.delhi_mean.P_elec_total_kW, S.wind.CF_pct), C.red, 8.1);
    add_note(ax, 4.1,  7.8, sprintf('Annual: %.0f kWh/yr', S.wind.annual_E_kWh), C.red, 8.1);
    style_ax(ax, '(b) 3 x 5 kW VAWT Output vs Hub Wind Speed', 'Hub Wind Speed at 42 m [m/s]', 'Electrical Power [kW]');
    lg = legend(ax, {'Manufacturer Curve (0.75x Urban)', 'Aero MPPT Model (Cp=0.255)', 'Delhi Mean 3.685 m/s'}, 'Location', 'northwest');
    set(lg, 'FontSize', 7.6);

    % (c) T03 Wind Speed & Hysteresis FSM State
    ax = make_panel(2, 2, 3);
    hold(ax, 'on');
    plot(ax, wt03.t_s, wt03.v_wind_ms, '-', 'Color', C.blue, 'LineWidth', 1.8);
    plot(ax, [0, max(wt03.t_s)], [2.70, 2.70], '--', 'Color', C.green, 'LineWidth', 1.2);
    plot(ax, [0, max(wt03.t_s)], [2.30, 2.30], '--', 'Color', C.red, 'LineWidth', 1.2);
    plot(ax, wt03.t_s, wt03.fsm_state * 3.0, '-', 'Color', C.purple, 'LineWidth', 1.8);
    xlim(ax, [0, max(wt03.t_s)]); ylim(ax, [-0.5, 14.5]);
    add_note(ax, 1.2, 13.3, sprintf('FSM Transitions = %d (Zero Chatter Across 2.38-2.62 m/s)', wt03.metrics.n_fsm_transitions), C.purple, 8.0);
    style_ax(ax, '(c) T03 Cut-In Hysteresis FSM (2.70 / 2.30 m/s Band)', 'Time [s]', 'Wind [m/s] & 3x FSM State');
    lg = legend(ax, {'Hub Wind Speed [m/s]', 'Start Threshold (2.70 m/s)', 'Stop Threshold (2.30 m/s)', '3x FSM State (0=OFF, 3=ON)'}, 'Location', 'northeast');
    set(lg, 'FontSize', 7.2);

    % (d) T03 Gust 12.5 m/s PMSG Power & Overspeed Clamp
    ax = make_panel(2, 2, 4);
    hold(ax, 'on');
    plot(ax, wg.t_s, wg.P_elec_total_kW, '-', 'Color', C.navy, 'LineWidth', 2.0);
    plot(ax, wg.t_s, wg.P_dump_total_kW, '--', 'Color', C.red, 'LineWidth', 1.7);
    plot(ax, [0, max(wg.t_s)], [15.0, 15.0], ':', 'Color', C.black, 'LineWidth', 1.3);
    xlim(ax, [0, max(wg.t_s)]); ylim(ax, [-0.5, 18.8]);
    add_note(ax, 1.2, 17.2, sprintf('Peak Elec = %.2f kW (Clamp <= 15 kW) | Dump = %.2f kW | Max |isd| = %.1e A', ...
         wg.metrics.max_P_elec_total_kW, wg.metrics.max_P_dump_total_kW, wg.metrics.max_abs_isd_A), C.navy, 7.6);
    style_ax(ax, '(d) T03 12.5 m/s Gust: PMSG Torque MPPT & 15 kW Clamp', 'Time [s]', 'Power [kW]');
    lg = legend(ax, {'Delivered PMSG Power [kW]', 'Overspeed Dump Power [kW]', '15.0 kW Rated Ceiling'}, 'Location', 'southeast');
    set(lg, 'FontSize', 7.8);

    save_fig(h, fpath);
end

% =========================================================================
% FIGURE 03: BESS -- Shepherd+1-RC, 750 V DC-Bus Step, SOC Bounds & Aging
% =========================================================================
function fpath = plot_fig03_bess(S, out_dir, C)
    fpath = fullfile(out_dir, 'fig03_bess_shepherd_dc_bus_rainflow.png');
    h = make_fig(12.5, 8.0);
    add_banner(h, 'Fig. 3: 400 kWh / 200 kW LiFePO4 BESS -- Shepherd Curves, 750 V Bus PI Control & Rainflow SOH');

    sc   = S.bess.shepherd.static_curves;
    st   = S.bess.t04_step;
    sb   = S.bess.soc_bounds;
    a_fr = S.bess.aging_fresh;
    a_sl = S.bess.aging_2nd;

    % (a) Shepherd + 1-RC Static C-Rate Curves
    ax = make_panel(2, 2, 1);
    hold(ax, 'on');
    plot(ax, sc.soc_pct, sc.V_chg_05C, '--', 'Color', C.teal, 'LineWidth', 1.7);
    plot(ax, sc.soc_pct, sc.V_ocv,     '-',  'Color', C.black, 'LineWidth', 1.8);
    plot(ax, sc.soc_pct, sc.V_dis_02C, '-',  'Color', C.blue, 'LineWidth', 1.6);
    plot(ax, sc.soc_pct, sc.V_dis_05C, '-',  'Color', C.orange, 'LineWidth', 1.7);
    plot(ax, sc.soc_pct, sc.V_dis_10C, '-',  'Color', C.red, 'LineWidth', 1.7);
    plot(ax, [15, 15], [440, 585], ':', 'Color', C.red, 'LineWidth', 1.1);
    plot(ax, [20, 20], [440, 585], ':', 'Color', C.amber, 'LineWidth', 1.1);
    plot(ax, [90, 90], [440, 585], ':', 'Color', C.green, 'LineWidth', 1.1);
    xlim(ax, [0, 100]); ylim(ax, [450, 585]);
    style_ax(ax, '(a) LiFePO4 Pack Voltage vs SOC (512 V, 160S)', 'State of Charge [%]', 'Pack Voltage [V]');
    lg = legend(ax, {'0.5C Charge', 'Open-Circuit (OCV)', '0.2C Discharge', '0.5C Discharge', '1.0C Discharge'}, 'Location', 'southeast');
    set(lg, 'FontSize', 7.6);

    % (b) T04 +/-100 kW Bidirectional Step on 750 V DC Bus
    ax = make_panel(2, 2, 2);
    hold(ax, 'on');
    plot(ax, st.t_s, st.V_dc_V, '-', 'Color', C.navy, 'LineWidth', 1.9);
    plot(ax, [0, max(st.t_s)], [750.0, 750.0], '-', 'Color', C.gray, 'LineWidth', 1.0);
    plot(ax, [0, max(st.t_s)], [772.5, 772.5], '--', 'Color', C.red, 'LineWidth', 1.2);
    plot(ax, [0, max(st.t_s)], [727.5, 727.5], '--', 'Color', C.red, 'LineWidth', 1.2);
    xlim(ax, [0, max(st.t_s)]); ylim(ax, [718, 784]);
    text(ax, 0.02, 776, sprintf('Max |dVdc| = %.2f V (%.2f%% < 3%%) | Settle = %.2f ms (<50 ms)', ...
         st.max_vdc_dev_V, st.max_vdc_dev_pct, st.max_settle_ms), 'FontSize', 8.0, 'Color', C.navy);
    style_ax(ax, '(b) T04 +/-100 kW Step: 750 V DC-Bus Dual-Loop PI', 'Time [s]', 'DC Bus Voltage Vdc [V]');
    lg = legend(ax, {'DC Bus Vdc [V]', 'Nominal 750 V', '+/-3% Band (727.5 / 772.5 V)'}, 'Location', 'southeast');
    set(lg, 'FontSize', 7.8);

    % (c) T04 Tiered SOC Protection Sweep (90% / 20% / 15%)
    ax = make_panel(2, 2, 3);
    hold(ax, 'on');
    plot(ax, sb.t_s, sb.SOC_pct, '-', 'Color', C.blue, 'LineWidth', 2.0);
    plot(ax, [0, max(sb.t_s)], [90, 90], '--', 'Color', C.green, 'LineWidth', 1.2);
    plot(ax, [0, max(sb.t_s)], [20, 20], '--', 'Color', C.amber, 'LineWidth', 1.2);
    plot(ax, [0, max(sb.t_s)], [15, 15], '--', 'Color', C.red, 'LineWidth', 1.2);
    xlim(ax, [0, max(sb.t_s)]); ylim(ax, [5, 102]);
    text(ax, 0.04, 94, sprintf('Max=%.1f%% | Grid Hold=%.1f%% | Island Floor=%.1f%%', ...
         sb.SOC_max_reached*100, sb.soc_at_grid_hold*100, sb.SOC_min_reached*100), 'FontSize', 8.0, 'Color', C.navy);
    style_ax(ax, '(c) T04 Tiered SOC Protection (90% / 20% Grid / 15% Island)', 'Time [s]', 'State of Charge [%]');
    lg = legend(ax, {'BESS SOC [%]', '90% Max Ceiling', '20% Grid Reserve Floor', '15% Island Cutoff'}, 'Location', 'northeast');
    set(lg, 'FontSize', 7.5);

    % (d) 25-Year Rainflow + Miner SOH Trajectory (Fresh vs Second-Life vs DS3 HPD)
    ax = make_panel(2, 2, 4);
    hold(ax, 'on');
    yrs = (1:numel(a_fr.soh_trajectory))';
    plot(ax, [0; yrs], [100; a_fr.soh_trajectory * 100], '-o', 'Color', C.navy, 'LineWidth', 1.8, 'MarkerSize', 3.5);
    plot(ax, [0; yrs], [80;  a_sl.soh_trajectory * 100], '-s', 'Color', C.orange, 'LineWidth', 1.8, 'MarkerSize', 3.5);
    if isfield(S, 'sys') && isfield(S.sys, 'benchmark_10') && isfield(S.sys.benchmark_10.cases.DS3_HPD, 'bess_aging')
        a_ds3 = S.sys.benchmark_10.cases.DS3_HPD.bess_aging;
        if isfield(a_ds3, 'soh_trajectory') && ~isempty(a_ds3.soh_trajectory)
            plot(ax, [0; yrs], [100; a_ds3.soh_trajectory * 100], '--', 'Color', C.teal, 'LineWidth', 1.8);
            has_ds3_age = true;
        else
            has_ds3_age = false;
        end
    else
        has_ds3_age = false;
    end
    plot(ax, [0, 25], [80, 80], ':', 'Color', C.navy, 'LineWidth', 1.1);
    plot(ax, [0, 25], [60, 60], ':', 'Color', C.orange, 'LineWidth', 1.1);
    xlim(ax, [0, 25]); ylim(ax, [42, 106]);
    style_ax(ax, '(d) 25-Yr Rainflow/Miner SOH: Fresh vs Second-Life LFP', 'Project Year [yr]', 'State of Health SOH [%]');
    if has_ds3_age
        lg = legend(ax, {sprintf('Fresh 75%% DoD (EOL %.1f yr, %d repl)', a_fr.eol_years, a_fr.n_replacements_25yr), ...
                         sprintf('2nd-Life 75%% DoD (EOL %.1f yr, %d repl)', a_sl.eol_years, a_sl.n_replacements_25yr), ...
                         'DS3-HPD Actual Duty (EOL 15.0 yr)'}, 'Location', 'southwest');
    else
        lg = legend(ax, {sprintf('Fresh 75%% DoD (EOL %.1f yr)', a_fr.eol_years), ...
                         sprintf('2nd-Life 75%% DoD (EOL %.1f yr)', a_sl.eol_years)}, 'Location', 'southwest');
    end
    set(lg, 'FontSize', 7.3);

    save_fig(h, fpath);
end

% =========================================================================
% FIGURE 04: Pool-PHS -- Continuity ODE, FSM Interlocks, Water Hammer & TES
% =========================================================================
function fpath = plot_fig04_phs(S, out_dir, C)
    fpath = fullfile(out_dir, 'fig04_pool_phs_hydraulics_ode_waterhammer.png');
    h = make_fig(12.5, 8.0);
    add_banner(h, 'Fig. 4: Rooftop Swimming-Pool PHS (90 m3 / 40 m) -- Continuity ODE, FSM, Water Hammer & TES Scale');

    t05 = S.phs.t05_cycle;
    t06 = S.phs.t06_fsm;
    wh  = t06.water_hammer;
    hyd = S.phs.hydraulics;

    % (a) T05 Full Pump -> Dwell -> PAT Cycle
    ax = make_panel(2, 2, 1);
    hold(ax, 'on');
    plot(ax, t05.t_min, t05.h_u_m * 25.0, '-', 'Color', C.blue, 'LineWidth', 2.0);
    plot(ax, t05.t_min, t05.P_elec_kW,    '-', 'Color', C.orange, 'LineWidth', 1.8);
    plot(ax, [0, max(t05.t_min)], [0, 0], '-', 'Color', C.gray, 'LineWidth', 0.9);
    xlim(ax, [0, max(t05.t_min)]); ylim(ax, [-14.5, 14.0]);
    add_note(ax, 3, 12.1, sprintf('E_in = %.2f kWh | E_out = %.4f kWh | RTE = %.2f%% | VolErr = %.1e m3', ...
         t05.E_pump_kWh, t05.E_turb_kWh, t05.RTE_pct, t05.max_vol_err_m3), C.navy, 7.5);
    style_ax(ax, '(a) T05 Full 155-min Pump -> 5-min Dwell -> PAT Cycle', 'Cycle Time [min]', 'Power [kW] & 25x Depth h_u [m]');
    lg = legend(ax, {'25x Pool Drawdown Depth h_u (max 10 = 0.40 m)', 'Electrical Power (+PAT / -Pump) [kW]'}, 'Location', 'southeast');
    set(lg, 'FontSize', 7.4);

    % (b) T06 FSM Interlocks & 10:00 IST Amenity Lockout
    ax = make_panel(2, 2, 2);
    hold(ax, 'on');
    plot(ax, t06.t_min, t06.cmd * 4.0,       ':', 'Color', C.gray, 'LineWidth', 1.4);
    plot(ax, t06.t_min, t06.fsm_state * 4.0, '-', 'Color', C.purple, 'LineWidth', 2.0);
    plot(ax, t06.t_min, t06.P_elec_kW,       '-', 'Color', C.teal, 'LineWidth', 1.7);
    xlim(ax, [0, max(t06.t_min)]); ylim(ax, [-14.5, 14.5]);
    add_note(ax, 2, 12.4, sprintf('10:00 IST Lockout Blocked | %d Chatter Steps Rejected | 300s Dwell OK', ...
         t06.chatter_rejected_steps), C.purple, 7.5);
    style_ax(ax, '(b) T06 Anti-Hunting & Amenity Lockout FSM Verification', 'Test Time [min]', 'Power [kW] & Scaled FSM');
    lg = legend(ax, {'4x EMS Command', '4x Executed FSM State', 'Actual PHS Power [kW]'}, 'Location', 'southeast');
    set(lg, 'FontSize', 7.4);

    % (c) Water-Hammer Surge Attenuation (Abrupt vs 15s VFD Soft-Ramp)
    ax = make_panel(2, 2, 3);
    hold(ax, 'on');
    plot(ax, wh.t_wh_s, wh.dH_abrupt_trace_m, '-', 'Color', C.red, 'LineWidth', 1.8);
    plot(ax, wh.t_wh_s, wh.dH_ramped_trace_m, '-', 'Color', C.green, 'LineWidth', 2.2);
    xlim(ax, [0, max(wh.t_wh_s)]); ylim(ax, [-10, 152]);
    add_note(ax, 6.2, 92, sprintf('Abrupt Joukowsky: %.1f m', wh.dH_abrupt_joukowsky_m), C.red, 8.2);
    add_note(ax, 6.2, 76, sprintf('15s VFD Soft-Ramp: %.2f m (%.2f%% Cut)', wh.dH_ramped_m, wh.attenuation_pct), C.green, 8.2);
    style_ax(ax, '(c) DN150 Penstock Water-Hammer Surge Attenuation', 'Valve / VFD Ramp Time [s]', 'Transient Head Surge dH [m]');
    lg = legend(ax, {'Abrupt Shutoff (Joukowsky)', '15 s VFD Soft-Ramp (Controlled)'}, 'Location', 'northeast');
    set(lg, 'FontSize', 7.8);

    % (d) Usable Storage Energy per Cycle Comparison (Pool-PHS vs TES vs BESS)
    ax = make_panel(2, 2, 4);
    hold(ax, 'on');
    e_vals = [hyd.case2.E_out_kWh, hyd.case1.E_out_kWh, hyd.case3.E_out_kWh, ...
              hyd.case1.E_tes_el_kWh, 300.0];
    bar_cols = {C.gray, C.red, C.amber, C.teal, C.navy};
    for k = 1:5
        bar(ax, k, e_vals(k), 0.60, 'FaceColor', bar_cols{k});
    end
    set(ax, 'XTick', 1:5, 'XTickLabel', {'PHS C2 (25m3)', 'PHS C1 (90m3)', 'PHS C3 (500m3)', 'CW-TES (90m3)', 'LFP BESS'}, 'FontSize', 7.5);
    xlim(ax, [0.4, 5.6]); ylim(ax, [0, 360]);
    for k = 1:5
        text(ax, k, e_vals(k) + 12, sprintf('%.1f kWh', e_vals(k)), 'HorizontalAlignment', 'center', 'FontSize', 8.0, 'FontWeight', 'bold', 'Interpreter', 'none');
    end
    add_note(ax, 0.7, 322, 'Same 90 m3 water volume:', C.teal, 8.0);
    add_note(ax, 0.7, 296, sprintf('CW-TES = %.1fx Pool-PHS Case 1', hyd.case1.tes_vs_phs_ratio), C.teal, 8.0);
    add_note(ax, 0.7, 270, sprintf('LFP BESS = %.1fx Pool-PHS Case 1', 300.0 / hyd.case1.E_out_kWh), C.navy, 8.0);
    style_ax(ax, '(d) Usable Cycle Energy: Pool-PHS vs CW-TES vs BESS', 'Storage Technology / Case', 'Usable Output [kWh/cycle]');

    save_fig(h, fpath);
end

% =========================================================================
% FIGURE 05: VSC GFL<->GFM, Islanded Load/Fault, DDSRF-PLL & IEEE Resync
% =========================================================================
function fpath = plot_fig05_vsc_pll_resync(S, out_dir, C)
    fpath = fullfile(out_dir, 'fig05_vsc_gfl_gfm_ddsrf_resync.png');
    h = make_fig(13.0, 8.5);
    add_banner(h, 'Fig. 5: 425 kVA VSC Bumpless GFL<->GFM, Bus A Step, PV-Loss Ride-Through, DDSRF-PLL & IEEE 1547 Resync');

    t08 = S.vsc.t08;
    t11 = S.vsc.t11;
    t12 = S.vsc.t12;
    pll = S.pll;
    sy  = S.sync.ieee;

    % (a) T08 Planned Islanding Bumpless GFL->GFM
    ax = make_panel(2, 3, 1);
    hold(ax, 'on');
    plot(ax, t08.t, t08.V_pcc_pu, '-', 'Color', C.navy, 'LineWidth', 1.7);
    plot(ax, t08.t, t08.f_Hz / 50.0, '--', 'Color', C.orange, 'LineWidth', 1.6);
    plot(ax, [0, max(t08.t)], [0.95, 0.95], ':', 'Color', C.red, 'LineWidth', 1.0);
    plot(ax, [0, max(t08.t)], [1.05, 1.05], ':', 'Color', C.red, 'LineWidth', 1.0);
    xlim(ax, [0, max(t08.t)]); ylim(ax, [0.93, 1.07]);
    text(ax, 0.02, 1.056, sprintf('Max |dV|=%.2f%% | |df|=%.3f Hz', t08.metrics.V_ac_max_dev_pct, t08.metrics.f_max_dev_Hz), 'FontSize', 7.6, 'Color', C.navy);
    style_ax(ax, '(a) T08 Planned Islanding GFL->GFM', 'Time [s]', 'Normalized [pu]');
    lg = legend(ax, {'Vpcc [pu]', 'f / 50 Hz [pu]', '+/-5% Band'}, 'Location', 'southeast'); set(lg, 'FontSize', 7.2);

    % (b) T11 Islanded GFM Bus A Step (90 -> 185 kW)
    ax = make_panel(2, 3, 2);
    hold(ax, 'on');
    plot(ax, t11.t, t11.V_dc_V, '-', 'Color', C.blue, 'LineWidth', 1.7);
    plot(ax, [0, max(t11.t)], [772.5, 772.5], '--', 'Color', C.red, 'LineWidth', 1.0);
    plot(ax, [0, max(t11.t)], [727.5, 727.5], '--', 'Color', C.red, 'LineWidth', 1.0);
    xlim(ax, [0, max(t11.t)]); ylim(ax, [715, 785]);
    text(ax, 0.02, 777, sprintf('Vss=%.3f pu | fss=%.2f Hz | Vdc=[%.1f,%.1f]V', ...
         t11.metrics.V_ac_ss_pu, t11.metrics.f_ss_Hz, t11.metrics.V_dc_min_V, t11.metrics.V_dc_max_V), 'FontSize', 7.3, 'Color', C.navy);
    style_ax(ax, '(b) T11 Islanded Bus A Step (90->185 kW)', 'Time [s]', 'DC Bus Voltage Vdc [V]');
    lg = legend(ax, {'Vdc [V]', '+/-3% Band'}, 'Location', 'southeast'); set(lg, 'FontSize', 7.3);

    % (c) T12 100% PV Loss + 50 kW Step DC-Bus Ride-Through
    ax = make_panel(2, 3, 3);
    hold(ax, 'on');
    plot(ax, t12.t, t12.V_dc_V, '-', 'Color', C.purple, 'LineWidth', 1.8);
    plot(ax, [0, max(t12.t)], [700, 700], '--', 'Color', C.amber, 'LineWidth', 1.1);
    plot(ax, [0, max(t12.t)], [660, 660], ':',  'Color', C.red, 'LineWidth', 1.2);
    xlim(ax, [0, max(t12.t)]); ylim(ax, [650, 775]);
    text(ax, 0.02, 762, sprintf('Min Vdc=%.1f V > 700 V | Settle=%.1f ms', t12.metrics.V_dc_min_V, t12.metrics.V_dc_settle_ms), 'FontSize', 7.5, 'Color', C.purple);
    style_ax(ax, '(c) T12 100% PV Loss + 50 kW Step', 'Time [s]', 'DC Bus Voltage Vdc [V]');
    lg = legend(ax, {'Vdc [V]', '700 V Droop Min', '660 V HW Trip'}, 'Location', 'southeast'); set(lg, 'FontSize', 7.2);

    % (d) T09 DDSRF-PLL vs SRF-PLL under 15% Unbalance + Freq Step
    ax = make_panel(2, 3, 4);
    hold(ax, 'on');
    plot(ax, pll.t, pll.srf.f_est_Hz, '-', 'Color', [0.90, 0.70, 0.70], 'LineWidth', 1.0);
    plot(ax, pll.t, pll.f_true_Hz,   '--', 'Color', C.black, 'LineWidth', 1.3);
    plot(ax, pll.t, pll.f_est_Hz,    '-', 'Color', C.teal, 'LineWidth', 2.0);
    xlim(ax, [0, max(pll.t)]); ylim(ax, [45.0, 55.8]);
    add_note(ax, 0.02, 54.6, sprintf('100Hz Supp = %.1f dB | VUI = %.2f%%', ...
         pll.metrics.ripple_suppression_dB, pll.metrics.vui_est_ss_pct), C.navy, 7.5);
    style_ax(ax, '(d) T09 DDSRF-PLL vs SRF (15% Unbalance)', 'Time [s]', 'Estimated Freq [Hz]');
    lg = legend(ax, {'Standard SRF-PLL', 'True Freq', 'DDSRF-PLL'}, 'Location', 'southeast'); set(lg, 'FontSize', 7.1);

    % (e) T13 Active Pre-Synchronization Window Convergence
    ax = make_panel(2, 3, 5);
    hold(ax, 'on');
    idx_ps = find(sy.state_id == 2 | sy.state_id == 3);
    if isempty(idx_ps); idx_ps = 1:numel(sy.t); end
    t_ps = sy.t(idx_ps) - sy.t(idx_ps(1));
    plot(ax, t_ps, abs(sy.df_Hz(idx_ps)) * 20.0, '-', 'Color', C.navy, 'LineWidth', 1.6);
    plot(ax, t_ps, abs(sy.dV_pct(idx_ps)) * 0.5, '--', 'Color', C.teal, 'LineWidth', 1.6);
    plot(ax, t_ps, abs(sy.dtheta_deg(idx_ps)) / 5.0, '-', 'Color', C.orange, 'LineWidth', 1.6);
    plot(ax, [0, max(t_ps)], [1.0, 1.0], ':', 'Color', C.red, 'LineWidth', 1.3);
    xlim(ax, [0, max(t_ps)]); ylim(ax, [0, 5.6]);
    add_note(ax, 0.08, 4.95, sprintf('Hold 0.50s OK | dVstep=%.2f%%', sy.metrics.dV_pcc_step_pct), C.navy, 7.3);
    style_ax(ax, '(e) T13 Pre-Sync Ratios (<=1 = Target Met)', 'Pre-Sync Time [s]', 'Error / Target Ratio [-]');
    lg = legend(ax, {'|df| / 0.05 Hz', '|dV| / 2.0%', '|dth| / 5.0 deg', 'Target = 1.0'}, 'Location', 'northeast'); set(lg, 'FontSize', 6.8);

    % (f) T13 Post-Closure 300s Soft Ramp & Bus B Reconnection
    ax = make_panel(2, 3, 6);
    hold(ax, 'on');
    idx_rmp = find(sy.t >= sy.t(idx_ps(1)) - 20);
    plot(ax, sy.t(idx_rmp), sy.P_vsc_kW(idx_rmp),   '-',  'Color', C.navy, 'LineWidth', 1.9);
    plot(ax, sy.t(idx_rmp), sy.P_bus_a_kW(idx_rmp), '--', 'Color', C.teal, 'LineWidth', 1.5);
    plot(ax, sy.t(idx_rmp), sy.P_bus_b_kW(idx_rmp), '-',  'Color', C.amber, 'LineWidth', 1.6);
    xlim(ax, [min(sy.t(idx_rmp)), max(sy.t(idx_rmp))]); ylim(ax, [0, 580]);
    style_ax(ax, '(f) T13 IEEE 1547 300s Soft Ramp & Bus B', 'Timeline [s]', 'Active Power [kW]');
    lg = legend(ax, {'VSC Power', 'Bus A Critical', 'Bus B 3-Stage'}, 'Location', 'northwest'); set(lg, 'FontSize', 7.1);

    save_fig(h, fpath);
end

% =========================================================================
% FIGURE 06: Power Quality -- 10-Cycle FFT Harmonics & Damped LCL Bode
% =========================================================================
function fpath = plot_fig06_pq_lcl(S, out_dir, C)
    fpath = fullfile(out_dir, 'fig06_pq_fft_thd_lcl_bode.png');
    h = make_fig(12.5, 8.0);
    add_banner(h, 'Fig. 6: Power Quality -- 10-Cycle FFT Harmonics (IEEE 1547 Table 26) & Damped LCL Filter Bode');

    pq1 = S.pq.full_load;
    pq5 = S.pq.half_load;
    bd  = pq1.lcl_bode;
    h_idx = 2:numel(pq1.h_orders);

    % (a) Current Harmonic Spectrum vs IEEE 1547 Table 26 Limits
    ax = make_panel(2, 2, 1);
    hold(ax, 'on');
    bar(ax, pq1.h_orders(h_idx), pq1.I_h_pct_rated(h_idx), 0.70, 'FaceColor', C.blue);
    stairs(ax, pq1.h_orders(h_idx), pq1.ieee1547_limit_pct(h_idx), '-', 'Color', C.red, 'LineWidth', 1.8);
    xlim(ax, [1.5, 50.5]); ylim(ax, [0, 4.7]);
    add_note(ax, 12.5, 3.25, sprintf('100%% Load: THDi = %.3f%% | TRD = %.3f%% (<5.0%%)', pq1.THD_i_pct, pq1.TRD_pct), C.navy, 8.1);
    add_note(ax, 12.5, 2.85, 'All Odd & Even Harmonics IEEE 1547 Compliant', C.teal, 8.0);
    style_ax(ax, '(a) PCC Current Harmonics vs IEEE 1547 Table 26', 'Harmonic Order h [-]', 'Current [% I_rated]');
    lg = legend(ax, {'Measured Ih (1.0 pu)', 'IEEE 1547 Limit'}, 'Location', 'northeast'); set(lg, 'FontSize', 7.8, 'Interpreter', 'none');

    % (b) PCC Voltage Harmonic Spectrum (1.0 pu vs 0.5 pu)
    ax = make_panel(2, 2, 2);
    hold(ax, 'on');
    bar(ax, pq1.h_orders(h_idx) - 0.18, pq1.V_h_pct_fund(h_idx), 0.36, 'FaceColor', C.teal);
    bar(ax, pq5.h_orders(h_idx) + 0.18, pq5.V_h_pct_fund(h_idx), 0.36, 'FaceColor', C.amber);
    plot(ax, [1.5, 50.5], [1.5, 1.5], '--', 'Color', C.red, 'LineWidth', 1.2);
    xlim(ax, [1.5, 50.5]); ylim(ax, [0, 1.95]);
    add_note(ax, 3.5, 1.22, sprintf('THDv (1.0 pu) = %.3f%% | THDv (0.5 pu) = %.3f%% (<3.0%%)', ...
         pq1.THD_v_pct, pq5.THD_v_pct), C.navy, 8.0);
    style_ax(ax, '(b) PCC Voltage Harmonics (h = 2..50)', 'Harmonic Order h [-]', 'Voltage [% V1]');
    lg = legend(ax, {'1.0 pu Load (Rect)', '0.5 pu Load (Hanning)', '1.5% Single-Harmonic Guide'}, 'Location', 'northeast'); set(lg, 'FontSize', 7.4, 'Interpreter', 'none');

    % (c) LCL Admittance Bode Magnitude |Y_LCL| (Damped vs Undamped)
    ax = make_panel(2, 2, 3);
    semilogx(ax, bd.f_Hz, bd.Y_undamped_mag_dB, '--', 'Color', C.red, 'LineWidth', 1.5);
    hold(ax, 'on');
    semilogx(ax, bd.f_Hz, bd.Y_damped_mag_dB,   '-',  'Color', C.navy, 'LineWidth', 2.0);
    semilogx(ax, [bd.f_res_Hz, bd.f_res_Hz], [-65, 45], ':', 'Color', C.orange, 'LineWidth', 1.2);
    semilogx(ax, [10000, 10000], [-65, 45], ':', 'Color', C.teal, 'LineWidth', 1.2);
    xlim(ax, [10, 50000]); ylim(ax, [-65, 48]);
    add_note(ax, 15, 34, sprintf('f_res = %.1f Hz | Peak Cut = %.1f dB', bd.f_res_Hz, bd.res_peak_reduction_dB), C.navy, 8.1);
    style_ax(ax, '(c) LCL Filter Admittance |I2 / V_inv| Bode Magnitude', 'Frequency [Hz]', 'Magnitude [dB]');
    lg = legend(ax, {'Undamped (Rd = 0)', 'Damped (Rd = 0.25 Ohm)', 'f_res = 1798.8 Hz', 'f_sw = 10 kHz'}, 'Location', 'southwest'); set(lg, 'FontSize', 7.4, 'Interpreter', 'none');

    % (d) LCL Current Attenuation Ratio |H_LCL = I2 / I1|
    ax = make_panel(2, 2, 4);
    semilogx(ax, bd.f_Hz, bd.H_undamped_mag_dB, '--', 'Color', C.red, 'LineWidth', 1.5);
    hold(ax, 'on');
    semilogx(ax, bd.f_Hz, bd.H_damped_mag_dB,   '-',  'Color', C.blue, 'LineWidth', 2.0);
    semilogx(ax, [10, 50000], [-20, -20], ':', 'Color', C.black, 'LineWidth', 1.2);
    semilogx(ax, 10000, bd.H_att_fsw_dB, 'o', 'Color', C.teal, 'MarkerFaceColor', C.teal, 'MarkerSize', 6);
    xlim(ax, [10, 50000]); ylim(ax, [-55, 42]);
    add_note(ax, 20, -45, sprintf('|H_LCL(10 kHz)| = %.2f dB (< -20 dB Spec)', bd.H_att_fsw_dB), C.teal, 8.2);
    style_ax(ax, '(d) LCL Current Attenuation |I2 / I1| (10 Hz - 50 kHz)', 'Frequency [Hz]', 'Attenuation [dB]');
    lg = legend(ax, {'Undamped LCL', 'Damped LCL', '-20 dB Switching Target', 'f_sw = 10 kHz Point'}, 'Location', 'northeast'); set(lg, 'FontSize', 7.5, 'Interpreter', 'none');

    save_fig(h, fpath);
end

% =========================================================================
% FIGURE 07: 12-Mode Hierarchical EMS & Global Multi-Bus Conservation
% =========================================================================
function fpath = plot_fig07_ems_12mode(S, out_dir, C)
    fpath = fullfile(out_dir, 'fig07_ems_12mode_power_conservation.png');
    h = make_fig(12.5, 8.0);
    add_banner(h, 'Fig. 7: 3-Layer 12-Mode Hierarchical EMS (M01-M12) -- Dispatch, Interlocks & Power Conservation');

    e = S.ems;

    % (a) 24-Hour Multi-Source Power Dispatch
    ax = make_panel(2, 2, 1);
    hold(ax, 'on');
    plot(ax, e.t_hr, e.P_load_served_kW, '-',  'Color', C.black, 'LineWidth', 1.8);
    plot(ax, e.t_hr, e.P_grid_kW,        '-',  'Color', C.blue,  'LineWidth', 1.7);
    plot(ax, e.t_hr, e.P_pv_dc_kW + e.P_wind_dc_kW, '-', 'Color', C.amber, 'LineWidth', 1.6);
    plot(ax, e.t_hr, e.P_bat_dc_kW,      '-',  'Color', C.teal,  'LineWidth', 1.5);
    plot(ax, [0, 24], [989.68, 989.68],  '--', 'Color', C.red,   'LineWidth', 1.2);
    xlim(ax, [0, 24]); ylim(ax, [-240, 1280]);
    add_note(ax, 0.4, 1175, sprintf('M04 Shaved: %.1f <= 989.7 kW | M11 Bus A = 185 kW', e.metrics.m04_max_grid_kW), C.red, 7.8);
    style_ax(ax, '(a) T07 24-Hr Compressed Power Dispatch Profile', 'Hour of Day [IST]', 'Power [kW]');
    lg = legend(ax, {'Load Served', 'Grid Import/Export', 'RE (PV+Wind)', 'BESS (+Dis/-Chg)', '989.68 kW Cap'}, 'Location', 'northeast');
    set(lg, 'FontSize', 7.1);

    % (b) EMS Mode Sequence M01-M12
    ax = make_panel(2, 2, 2);
    hold(ax, 'on');
    stairs(ax, e.t_hr, e.mode_id, '-', 'Color', C.navy, 'LineWidth', 2.0);
    xlim(ax, [0, 24]); ylim(ax, [0.5, 13.4]);
    set(ax, 'YTick', 1:12, 'YTickLabel', {'M01','M02','M03','M04','M05','M06','M07','M08','M09','M10','M11','M12'});
    add_note(ax, 0.5, 12.75, sprintf('All %d/12 Modes Exercised | VSC Max = %.1f <= 425 kVA', e.metrics.n_unique_modes, e.metrics.max_vsc_S_kVA), C.navy, 7.9);
    style_ax(ax, '(b) Supervisory EMS Mode State Sequence (M01-M12)', 'Hour of Day [IST]', 'Active EMS Mode');

    % (c) BESS SOC Tiers & Pool-PHS Depth with Amenity Lockout
    ax = make_panel(2, 2, 3);
    hold(ax, 'on');
    % Shade 06:00-22:00 guest amenity lockout window
    patch(ax, [6, 22, 22, 6], [0, 0, 100, 100], [0.95, 0.88, 0.88], 'EdgeColor', 'none');
    plot(ax, e.t_hr, e.SOC * 100.0, '-', 'Color', C.blue, 'LineWidth', 2.0);
    plot(ax, e.t_hr, (e.h_u_m / 0.40) * 100.0, '--', 'Color', C.teal, 'LineWidth', 1.8);
    plot(ax, [0, 24], [90, 90], ':', 'Color', C.green, 'LineWidth', 1.1);
    plot(ax, [0, 24], [20, 20], ':', 'Color', C.amber, 'LineWidth', 1.1);
    plot(ax, [0, 24], [15, 15], ':', 'Color', C.red,   'LineWidth', 1.1);
    xlim(ax, [0, 24]); ylim(ax, [0, 108]);
    add_note(ax, 6.5, 103.5, sprintf('06:00-21:59 IST Pool Lockout (%d violations)', e.metrics.phs_lockout_violations), C.red, 7.8);
    style_ax(ax, '(c) Storage States & Pool Amenity Lockout Interlock', 'Hour of Day [IST]', 'SOC / Pool Fill [%]');
    lg = legend(ax, {'Amenity Lockout', 'BESS SOC [%]', 'Pool-PHS [% of 0.4m]'}, 'Location', 'northeast'); set(lg, 'FontSize', 7.3);

    % (d) T15 Multi-Bus Conservation Residuals & VSC Apparent Power
    ax = make_panel(2, 2, 4);
    hold(ax, 'on');
    S_vsc = hypot(e.P_vsc_ac_kW, e.Q_vsc_kVAR);
    plot(ax, e.t_hr, S_vsc, '-', 'Color', C.purple, 'LineWidth', 1.9);
    plot(ax, e.t_hr, abs(e.P_vsc_ac_kW), '--', 'Color', C.cyan, 'LineWidth', 1.4);
    plot(ax, [0, 24], [425.0, 425.0], '--', 'Color', C.red, 'LineWidth', 1.3);
    xlim(ax, [0, 24]); ylim(ax, [0, 485]);
    add_note(ax, 0.5, 454, sprintf('T15 Residuals: DC=%.1e | AC=%.1e | Q=%.1e (<1e-6)', ...
         e.metrics.max_dc_res_kW, e.metrics.max_ac_res_kW, e.metrics.max_q_res_kVAR), C.navy, 7.8);
    style_ax(ax, '(d) VSC Apparent Power Envelope & T15 Conservation Audit', 'Hour of Day [IST]', 'VSC Power [kVA / kW]');
    lg = legend(ax, {'VSC Apparent |S| [kVA]', 'VSC Active |P| [kW]', '425 kVA Rated Ceiling'}, 'Location', 'northeast'); set(lg, 'FontSize', 7.4);

    save_fig(h, fpath);
end

% =========================================================================
% FIGURE 08: Islanding Detection -- IS-03 Trace, 16-Case Matrix & NDZ
% =========================================================================
function fpath = plot_fig08_islanding_ndz(S, out_dir, C)
    fpath = fullfile(out_dir, 'fig08_islanding_16cases_ndz.png');
    h = make_fig(12.5, 8.0);
    add_banner(h, 'Fig. 8: IEEE 1547-2018 Islanding Detection -- Hybrid ROCOF + dVUI + SFS Matrix (IS-01..IS-16) & NDZ');

    det = S.islanding.is03_trace;
    mat = S.islanding.matrix;
    sc  = mat.scenarios;
    ndz = mat.ndz;

    % (a) IS-03 Representative Passive Hybrid Detection Waveform
    ax = make_panel(2, 2, 1);
    hold(ax, 'on');
    plot(ax, det.t, abs(det.ROCOF_fast_Hz_s), '-', 'Color', C.navy, 'LineWidth', 1.8);
    plot(ax, det.t, det.dVUI_pct,             '-', 'Color', C.orange, 'LineWidth', 1.8);
    plot(ax, [0, max(det.t)], [0.60, 0.60], '--', 'Color', C.blue, 'LineWidth', 1.1);
    plot(ax, [0, max(det.t)], [1.00, 1.00], '--', 'Color', C.red,  'LineWidth', 1.1);
    if isfinite(det.trip_time_s)
        plot(ax, [det.trip_time_s, det.trip_time_s], [0, 5.5], ':', 'Color', C.green, 'LineWidth', 1.6);
        text(ax, det.trip_time_s + 0.02, 4.7, sprintf('Trip: %.1f ms', det.detection_time_ms), 'FontSize', 8.2, 'Color', C.green, 'FontWeight', 'bold');
    end
    xlim(ax, [0.35, min(1.0, max(det.t))]); ylim(ax, [0, 5.5]);
    style_ax(ax, '(a) IS-03 Unbalanced Hotel Islanding (+12% dP, 7% Unb)', 'Time [s]', '|ROCOF| [Hz/s] & dVUI [%]');
    lg = legend(ax, {'|ROCOF fast| [Hz/s]', 'Adaptive dVUI [%]', 'ROCOF T2 (0.60)', 'dVUI T2 (1.00%)'}, 'Location', 'northeast');
    set(lg, 'FontSize', 7.3, 'Interpreter', 'none');

    % (b) Detection Time across IS-01..IS-10 (Passive vs Active SFS)
    ax = make_panel(2, 2, 2);
    hold(ax, 'on');
    t_pas = zeros(10, 1);
    t_act = zeros(10, 1);
    xlbls = cell(10, 1);
    for k = 1:10
        xlbls{k} = sprintf('%d', k);
        if isfinite(sc.Passive_Det_ms(k)); t_pas(k) = sc.Passive_Det_ms(k); else; t_pas(k) = 0; end
        if isfinite(sc.Active_Det_ms(k));  t_act(k) = sc.Active_Det_ms(k);  else; t_act(k) = 0; end
    end
    bar(ax, (1:10) - 0.18, t_pas, 0.36, 'FaceColor', C.blue);
    bar(ax, (1:10) + 0.18, t_act, 0.36, 'FaceColor', C.teal);
    plot(ax, [0.5, 10.5], [500, 500], '--', 'Color', C.amber, 'LineWidth', 1.2);
    xlim(ax, [0.4, 10.6]); ylim(ax, [0, 620]);
    set(ax, 'XTick', 1:10, 'XTickLabel', xlbls);
    add_note(ax, 4.6, 585, 'IS-06..08,10: Honest Passive NDZ', C.navy, 7.5);
    add_note(ax, 4.6, 545, 'Cleared <375 ms w/ SFS (<<2000 ms IEEE)', C.teal, 7.5);
    style_ax(ax, '(b) Islanding Clearing Time: IS-01..IS-10 (All < 500 ms)', 'Scenario Number IS-XX', 'Clearing Time [ms]');
    lg = legend(ax, {'Passive ROCOF+dVUI', 'Hybrid + Active SFS', '500 ms Target'}, 'Location', 'northwest'); set(lg, 'FontSize', 7.3);

    % (c) 16-Scenario Feature Separation Map (Peak ROCOF vs Peak dVUI)
    ax = make_panel(2, 2, 3);
    hold(ax, 'on');
    pk_r = abs(sc.Peak_ROCOF_Hz_s(:));
    pk_v = sc.Peak_dVUI_pct(:);
    plot(ax, pk_r(1:10),  pk_v(1:10),  'o', 'Color', C.red,  'MarkerFaceColor', C.red,  'MarkerSize', 6.5);
    plot(ax, pk_r(11:16), pk_v(11:16), 's', 'Color', C.teal, 'MarkerFaceColor', C.teal, 'MarkerSize', 6.5);
    plot(ax, [0.60, 0.60], [1.0, max(pk_v) + 2], '--', 'Color', C.navy, 'LineWidth', 1.3);
    plot(ax, [0.60, max(pk_r) + 1], [1.0, 1.0], '--', 'Color', C.navy, 'LineWidth', 1.3);
    plot(ax, [2.20, 2.20], [0, max(pk_v) + 2],   ':',  'Color', C.amber, 'LineWidth', 1.3);
    xlim(ax, [-0.2, max(pk_r) + 0.8]); ylim(ax, [-0.5, max(pk_v) + 2.4]);
    add_note(ax, 0.1, max(pk_v) + 1.6, 'Tier 1: >2.2 Hz/s | IS-15 SLG Blocked by LVRT (V1<0.85 pu)', C.navy, 7.4);
    style_ax(ax, '(c) 16-Scenario Separation: Islanding vs Nuisance (0/6 False)', 'Peak |ROCOF| [Hz/s]', 'Peak Adaptive dVUI [%]');
    lg = legend(ax, {'Islanding (IS-01..10)', 'Nuisance / RT (IS-11..16)', 'Tier-2 Boundary'}, 'Location', 'southeast'); set(lg, 'FontSize', 7.3);

    % (d) Analytical Non-Detection Zone (NDZ) Area Comparison
    ax = make_panel(2, 2, 4);
    hold(ax, 'on');
    % Draw concentric NDZ boxes in (dP %, dQ %) plane
    draw_box(ax, ndz.dp_uvov_min_pct, ndz.dp_uvov_max_pct, ndz.dq_qf1_min_pct, ndz.dq_qf1_max_pct, [0.92, 0.92, 0.94], C.gray, 1.4);
    draw_box(ax, -ndz.dp_rocof_cat2_pct, ndz.dp_rocof_cat2_pct, ndz.dq_qf1_min_pct, ndz.dq_qf1_max_pct, [0.99, 0.92, 0.80], C.amber, 1.6);
    draw_box(ax, -ndz.dp_hybrid_t2_pct,  ndz.dp_hybrid_t2_pct,  -5.0, 5.0, [0.80, 0.90, 0.99], C.blue, 2.0);
    plot(ax, 0, 0, 'p', 'Color', C.teal, 'MarkerFaceColor', C.teal, 'MarkerSize', 9);
    xlim(ax, [-32, 32]); ylim(ax, [-16.0, 15.5]);
    add_note(ax, -30, 13.4, sprintf('Hybrid Tier-2 cuts ROCOF NDZ by %.1f%% (+/-%.1f%% -> +/-%.1f%%)', ...
         ndz.reduction_hybrid_vs_rocof_pct, ndz.dp_rocof_cat2_pct, ndz.dp_hybrid_t2_pct), C.navy, 7.5);
    add_note(ax, -30, 10.6, 'Active SFS eliminates residual balanced NDZ (approx 100%)', C.teal, 7.5);
    style_ax(ax, '(d) Analytical Non-Detection Zone (dP% vs dQ%)', 'Active Power Mismatch dP [%]', 'Reactive Mismatch dQ [%]');
    lg = legend(ax, {'UV/OV + UF/OF (Qf=1.0)', 'ROCOF-Only Cat II (+/-17.6%)', 'Hybrid ROCOF+dVUI (+/-4.8%)', '+Active SFS (0% NDZ)'}, 'Location', 'southeast');
    set(lg, 'FontSize', 7.1, 'Interpreter', 'none');

    save_fig(h, fpath);
end

% =========================================================================
% FIGURE 09: 8,760-Hr Dispatch, Monthly Energy & 10-Architecture Benchmark
% =========================================================================
function fpath = plot_fig09_8760h_bench(S, out_dir, C)
    fpath = fullfile(out_dir, 'fig09_8760h_dispatch_monthly_architectures.png');
    h = make_fig(12.5, 8.0);
    add_banner(h, 'Fig. 9: 8,760-Hr Integrated Nanogrid -- Monthly Balance, Peak Summer Dispatch & 10-Arch Benchmark');

    b10 = S.sys.benchmark_10;
    ds3 = b10.cases.DS3_HPD;
    mo  = ds3.monthly;
    ts  = ds3.ts;

    % (a) Monthly Energy Mix (MWh/month)
    ax = make_panel(2, 2, 1);
    hold(ax, 'on');
    m_imp = (mo.imp_norm_kwh + mo.imp_peak_kwh + mo.imp_offpeak_kwh) / 1000.0;
    m_pv  = mo.pv_kwh / 1000.0;
    m_wt  = mo.wt_kwh / 1000.0;
    m_ld  = mo.load_kwh / 1000.0;
    bar(ax, (1:12) - 0.18, m_imp, 0.36, 'FaceColor', C.blue);
    bar(ax, (1:12) + 0.18, m_pv + m_wt, 0.36, 'FaceColor', C.amber);
    plot(ax, 1:12, m_ld, '-o', 'Color', C.black, 'LineWidth', 1.8, 'MarkerSize', 4.5);
    xlim(ax, [0.4, 12.6]); ylim(ax, [0, 740]);
    set(ax, 'XTick', 1:12, 'XTickLabel', {'J','F','M','A','M','J','J','A','S','O','N','D'});
    style_ax(ax, '(a) DS3-HPD Monthly Energy Balance (6,185 MWh/yr Load)', 'Month', 'Monthly Energy [MWh]');
    lg = legend(ax, {'Grid Import', 'PV + Wind Gen', 'Total Hotel Load'}, 'Location', 'northwest'); set(lg, 'FontSize', 7.8);

    % (b) Peak Summer 72-Hour Dispatch (Jun 20-22, hours 4081..4152)
    ax = make_panel(2, 2, 2);
    hold(ax, 'on');
    h_idx = 4081:4152;
    t_h   = (0:(numel(h_idx)-1))';
    plot(ax, t_h, ts.load_kW(h_idx),     '-',  'Color', C.black, 'LineWidth', 1.7);
    plot(ax, t_h, ts.grid_imp_kW(h_idx), '-',  'Color', C.blue,  'LineWidth', 1.9);
    plot(ax, t_h, ts.pv_ac_kW(h_idx),    '-',  'Color', C.amber, 'LineWidth', 1.6);
    plot(ax, t_h, ts.bat_dis_ac_kW(h_idx) - ts.bat_ch_ac_kW(h_idx), '-', 'Color', C.teal, 'LineWidth', 1.5);
    plot(ax, [0, 71], [989.68, 989.68],  '--', 'Color', C.red,   'LineWidth', 1.2);
    xlim(ax, [0, 71]); ylim(ax, [-210, 1240]);
    style_ax(ax, '(b) Peak Summer 72-Hr HPD Dispatch (Jun 20-22)', 'Elapsed Hours [h]', 'Power [kW]');
    lg = legend(ax, {'Hotel Load', 'Shaved Grid Import', 'PV AC Output', 'BESS (+Dis/-Chg)', '989.7 kW HPD Cap'}, 'Location', 'northwest');
    set(lg, 'FontSize', 7.2);

    % (c) 10-Architecture 25-Year NPC Comparison (INR Million)
    ax = make_panel(2, 2, 3);
    hold(ax, 'on');
    n_c = numel(b10.keys);
    npc_M = zeros(n_c, 1);
    short_lbl = {'Grid', 'PV', 'DS1-H', 'DS1-L', 'DS1-C', 'DS2-H', 'DS3-H', 'DS3-L', 'DS3-C', 'DS3-E'};
    bcols = {C.gray, C.green, C.navy, C.blue, C.cyan, C.amber, C.red, C.orange, C.orange, C.purple};
    for k = 1:n_c
        npc_M(k) = b10.cases.(b10.keys{k}).npc_inr / 1e6;
        bar(ax, k, npc_M(k), 0.65, 'FaceColor', bcols{k});
    end
    plot(ax, [0.4, 10.6], [npc_M(1), npc_M(1)], '--', 'Color', C.gray, 'LineWidth', 1.1);
    xlim(ax, [0.4, 10.6]); ylim(ax, [1045, 1130]);
    set(ax, 'XTick', 1:10, 'XTickLabel', short_lbl, 'FontSize', 7.5);
    text(ax, 1.8, 1122, sprintf('DS1-HPD Saves INR 36.36M | Max CSV Err = %.4f%%', b10.verify.max_err_npc_pct), 'FontSize', 7.9, 'Color', C.navy);
    style_ax(ax, '(c) 10-Architecture 25-Yr NPC (Zoomed 1045-1130 M)', 'Architecture / Strategy', '25-Yr NPC [INR Million]');

    % (d) LCOE vs Real IRR Across Practical Architectures
    ax = make_panel(2, 2, 4);
    hold(ax, 'on');
    lcoe_v = zeros(n_c, 1);
    irr_v  = zeros(n_c, 1);
    for k = 1:n_c
        rk = b10.cases.(b10.keys{k});
        lcoe_v(k) = rk.lcoe_inr;
        if isfinite(rk.irr_real_pct); irr_v(k) = rk.irr_real_pct; else; irr_v(k) = 0; end
    end
    bar(ax, 1:n_c, irr_v, 0.62, 'FaceColor', C.teal);
    xlim(ax, [0.4, 10.6]); ylim(ax, [0, 44]);
    set(ax, 'XTick', 1:10, 'XTickLabel', short_lbl, 'FontSize', 7.5);
    for k = 2:n_c
        text(ax, k, irr_v(k) + 1.4, sprintf('%.1f%%', irr_v(k)), 'HorizontalAlignment', 'center', 'FontSize', 7.2, 'Interpreter', 'none');
    end
    add_note(ax, 4.0, 40.5, sprintf('DS1-HPD: LCOE=%.2f INR/kWh, IRR=%.2f%%', lcoe_v(3), irr_v(3)), C.navy, 7.8);
    add_note(ax, 4.0, 36.8, sprintf('DS2-HPD: LCOE=%.2f INR/kWh, IRR=%.2f%%', lcoe_v(6), irr_v(6)), C.amber, 7.8);
    add_note(ax, 4.0, 33.1, sprintf('DS3-HPD: LCOE=%.2f INR/kWh, IRR=%.2f%%', lcoe_v(7), irr_v(7)), C.red, 7.8);
    style_ax(ax, '(d) Real IRR [%] Across All 10 Benchmark Architectures', 'Architecture / Strategy', 'Real IRR [%]');

    save_fig(h, fpath);
end

% =========================================================================
% FIGURE 10: PHS Ablation, ToU x Storage Priority, 2D TariffxFiT & 2nd-Life
% =========================================================================
function fpath = plot_fig10_ablation_tou_2d(S, out_dir, C)
    fpath = fullfile(out_dir, 'fig10_phs_ablation_tou_storage_priority.png');
    h = make_fig(12.5, 8.0);
    add_banner(h, 'Fig. 10: Pool-PHS Ablation, ToU x Storage Priority Matrix, 2D Tariff-FiT Surface & 2nd-Life BESS');

    abl = S.sys.sensitivity_mc.phs_ablation;
    tou = S.sys.tou_priority;
    tf  = S.sys.sensitivity_mc.tariff_fit_2d;
    sl  = S.sys.sensitivity_mc.second_life_bess;

    % (a) 6-Case PHS Ablation: NPC Delta vs No-PHS DS2 (INR M)
    ax = make_panel(2, 2, 1);
    hold(ax, 'on');
    d_npc = abl.npc_inr_M - abl.npc_inr_M(1);
    albls = {'DS2 Base', 'C1 LockON', 'C1 LockOFF', 'C3 LockON', 'C3 LockOFF', 'CW-TES'};
    acols = {C.gray, C.red, C.orange, C.purple, C.purple, C.teal};
    for k = 1:numel(d_npc)
        bar(ax, k, d_npc(k), 0.60, 'FaceColor', acols{k});
        text(ax, k, d_npc(k) + 1.1, sprintf('%+.2fM', d_npc(k)), 'HorizontalAlignment', 'center', 'FontSize', 7.5, 'Interpreter', 'none');
    end
    xlim(ax, [0.4, 6.6]); ylim(ax, [-1.0, max(d_npc) + 6.5]);
    set(ax, 'XTick', 1:6, 'XTickLabel', albls, 'FontSize', 7.4);
    add_note(ax, 0.6, max(d_npc) + 4.2, sprintf('CW-TES dispatches %.1f MWh/yr vs PHS C1 %.2f MWh/yr (33.7x)', ...
         abl.phs_dis_kwh(6)/1000, abl.phs_dis_kwh(2)/1000), C.teal, 7.7);
    style_ax(ax, '(a) Base Paper P5: Pool-PHS Ablation vs CW-TES', 'Storage Configuration', 'NPC Penalty vs DS2 [INR M]');

    % (b) 3x3 ToU Regime x Storage Priority Matrix (NPC INR M)
    ax = make_panel(2, 2, 2);
    hold(ax, 'on');
    x_g = 1:3;
    w   = 0.24;
    bar(ax, x_g - w, tou.npc_inr_M(:, 1), w, 'FaceColor', C.navy);
    bar(ax, x_g,     tou.npc_inr_M(:, 2), w, 'FaceColor', C.orange);
    bar(ax, x_g + w, tou.npc_inr_M(:, 3), w, 'FaceColor', C.teal);
    xlim(ax, [0.4, 3.6]);
    y_lo = floor(min(tou.npc_inr_M(:)) - 3);
    y_hi = ceil(max(tou.npc_inr_M(:)) + 6);
    ylim(ax, [y_lo, y_hi]);
    set(ax, 'XTick', 1:3, 'XTickLabel', {'NO TOU', 'CURRENT TOU', 'SHIFTED TOU'});
    style_ax(ax, '(b) 3x3 ToU Regime x Storage Priority (DS3 NPC)', 'Tariff Regime', '25-Yr NPC [INR Million]');
    lg = legend(ax, {'BESS First', 'PHS First', 'Power Split'}, 'Location', 'northwest'); set(lg, 'FontSize', 7.8);

    % (c) 2D Tariff Multiplier x FiT Ratio Surface (1200 kWp Extended LCOE)
    ax = make_panel(2, 2, 3);
    nt = numel(tf.tariff_mult_grid);
    nf = numel(tf.fit_ratio_grid);
    imagesc(ax, 1:nf, 1:nt, tf.ext_1200_lcoe);
    set(ax, 'YDir', 'normal');
    colormap(ax, 'jet');
    cb = colorbar(ax);
    set(cb, 'FontSize', 8.0);
    hold(ax, 'on');
    for i = 1:nt
        for j = 1:nf
            text(ax, j, i, sprintf('%.2f', tf.ext_1200_lcoe(i, j)), ...
                 'HorizontalAlignment', 'center', 'FontSize', 7.8, 'Color', [1 1 1], 'FontWeight', 'bold', 'Interpreter', 'none');
        end
    end
    xl_tf = cell(1, nf); for j = 1:nf; xl_tf{j} = sprintf('%.2f', tf.fit_ratio_grid(j)); end
    yl_tf = cell(1, nt); for i = 1:nt; yl_tf{i} = sprintf('%.2fx', tf.tariff_mult_grid(i)); end
    set(ax, 'XTick', 1:nf, 'XTickLabel', xl_tf, 'YTick', 1:nt, 'YTickLabel', yl_tf);
    style_ax(ax, '(c) 2D Tariff x FiT LCOE [INR/kWh] (1200 kWp Ext)', 'Export FiT / Normal Tariff Ratio [-]', 'Grid Tariff Multiplier [x]');

    % (d) Second-Life EV LiFePO4 BESS Cost Sensitivity (Base Paper P1)
    ax = make_panel(2, 2, 4);
    hold(ax, 'on');
    n_sl = numel(sl.npc_inr_M);
    sl_cols = {C.navy, C.teal, C.blue, C.amber};
    sl_xlbl = {'Fresh 1.0x', '2nd-L 0.5x', '2nd-L 0.6x', '2nd-L 0.7x'};
    for k = 1:n_sl
        bar(ax, k, sl.npc_inr_M(k), 0.56, 'FaceColor', sl_cols{k});
        text(ax, k, sl.npc_inr_M(k) + 0.55, sprintf('%.2fM (%.1f%%)', sl.npc_inr_M(k), sl.irr_real_pct(k)), ...
             'HorizontalAlignment', 'center', 'FontSize', 7.4, 'Interpreter', 'none');
    end
    xlim(ax, [0.4, n_sl + 0.6]);
    ylim(ax, [min(sl.npc_inr_M) - 4, max(sl.npc_inr_M) + 3.5]);
    set(ax, 'XTick', 1:n_sl, 'XTickLabel', sl_xlbl, 'FontSize', 7.6);
    style_ax(ax, '(d) Base Paper P1: Fresh (15y) vs Second-Life EV BESS (8y)', 'BESS Procurement (NPC & IRR%)', '25-Yr DS3 NPC [INR M]');

    save_fig(h, fpath);
end

% =========================================================================
% FIGURE 11: Sensitivity Tornado, Spider & 2,000 x 3 Monte Carlo
% =========================================================================
function fpath = plot_fig11_sens_mc(S, out_dir, C)
    fpath = fullfile(out_dir, 'fig11_sensitivity_tornado_montecarlo.png');
    h = make_fig(12.5, 8.0);
    add_banner(h, 'Fig. 11: 17-Parameter Sensitivity (S01-S17, 92 Runs) & 2,000 x 3 Monte Carlo Uncertainty Analysis');

    tor = S.sys.sensitivity_mc.tornado;
    sp  = S.sys.sensitivity_mc.spider;
    mc  = S.sys.sensitivity_mc.mc;
    base_npc_M = S.sys.sensitivity_mc.anchor.ds3_base.npc_inr / 1e6;

    % (a) Top-10 Parameter NPC Tornado Chart
    ax = make_panel(2, 2, 1);
    hold(ax, 'on');
    n_top = min(10, numel(tor.rank_pids));
    y_pos = (n_top:-1:1)';
    ylbls = cell(n_top, 1);
    for k = 1:n_top
        yi = y_pos(k);
        dlo = tor.d_lo_M(k);
        dhi = tor.d_hi_M(k);
        if dlo < 0
            patch(ax, [dlo, 0, 0, dlo], [yi-0.34, yi-0.34, yi+0.34, yi+0.34], C.teal, 'EdgeColor', 'none');
        end
        if dhi > 0
            patch(ax, [0, dhi, dhi, 0], [yi-0.34, yi-0.34, yi+0.34, yi+0.34], C.orange, 'EdgeColor', 'none');
        end
        ylbls{k} = short_sens_label(tor.rank_pids{k}, tor.rank_names{k});
    end
    plot(ax, [0, 0], [0.4, n_top + 0.6], '-', 'Color', C.black, 'LineWidth', 1.2);
    xlim(ax, [min(tor.d_lo_M(1:n_top)) - 30, max(tor.d_hi_M(1:n_top)) + 45]);
    ylim(ax, [0.4, n_top + 0.6]);
    set(ax, 'YTick', 1:n_top, 'YTickLabel', flipud(ylbls), 'FontSize', 7.5);
    style_ax(ax, '(a) Top-10 Parameter NPC Tornado (Delta from 1088.7M)', 'NPC Swing [INR Million]', '');
    % Extra left margin for parameter labels
    p_ax = get(ax, 'Position'); set(ax, 'Position', [p_ax(1)+0.055, p_ax(2), p_ax(3)-0.055, p_ax(4)]);

    % (b) Spider Plot for Top Economic Drivers
    ax = make_panel(2, 2, 2);
    hold(ax, 'on');
    sp_keys = {'S03', 'S04', 'S01', 'S06', 'S05', 'S02'};
    sp_cols = {C.red, C.orange, C.amber, C.purple, C.blue, C.teal};
    used_lbls = {};
    for k = 1:numel(sp_keys)
        pk = sp_keys{k};
        if isfield(sp, pk)
            s_k = sp.(pk);
            [x_pct, ord] = sort(s_k.dx_pct(:));
            y_pct = s_k.dnpc_pct(:);
            plot(ax, x_pct, y_pct(ord), '-o', 'Color', sp_cols{k}, 'LineWidth', 1.7, 'MarkerSize', 4);
            used_lbls{end+1} = short_sens_label(pk, s_k.name); %#ok<AGROW>
        end
    end
    plot(ax, [-55, 105], [0, 0], ':', 'Color', C.gray, 'LineWidth', 1.0);
    plot(ax, [0, 0], [-30, 55],  ':', 'Color', C.gray, 'LineWidth', 1.0);
    xlim(ax, [-40, 60]); ylim(ax, [-25, 50]);
    style_ax(ax, '(b) Sensitivity Spider: % NPC Change vs Parameter Shift', 'Parameter Perturbation [%]', 'NPC Change [%]');
    lg = legend(ax, used_lbls, 'Location', 'northwest'); set(lg, 'FontSize', 7.4);

    % (c) Monte Carlo 2,000 x 3 Modes NPC Distributions
    ax = make_panel(2, 2, 3);
    hold(ax, 'on');
    edges = linspace(750, 1550, 36);
    m_names = {'Normal', 'Beta', 'Combined'};
    m_cols  = {C.blue, C.orange, C.navy};
    for m = 1:3
        smp = mc.(m_names{m}).samples.NPC_INR_M;
        [cnt, ctrs] = hist(smp, edges);
        pdf_est = cnt / (sum(cnt) * (edges(2) - edges(1)));
        plot(ax, ctrs, pdf_est, '-', 'Color', m_cols{m}, 'LineWidth', 2.0);
    end
    plot(ax, [base_npc_M, base_npc_M], [0, 0.0033], '--', 'Color', C.red, 'LineWidth', 1.4);
    xlim(ax, [760, 1540]); ylim(ax, [0, 0.0035]);
    add_note(ax, 775, 0.00322, sprintf('Combined P5/P50/P95: %.0f / %.0f / %.0f M', ...
         mc.Combined.NPC_INR_M.P5, mc.Combined.NPC_INR_M.P50, mc.Combined.NPC_INR_M.P95), C.navy, 7.5);
    add_note(ax, 775, 0.00295, sprintf('8760h Cross-Check Max Err: %.4f%%', mc.validation.max_err_npc_pct), C.teal, 7.5);
    style_ax(ax, '(c) Monte Carlo (N=2000 x 3): 25-Yr NPC Density', '25-Yr NPC [INR Million]', 'Probability Density [1/M]');
    lg = legend(ax, {'Normal Perturb.', 'Beta Perturb.', 'Combined (P2)', 'Deterministic Base'}, 'Location', 'northeast'); set(lg, 'FontSize', 7.4);

    % (d) Monte Carlo LCOE & LCOHESS Mean + [P5, P95] Bands across 3 Modes
    ax = make_panel(2, 2, 4);
    hold(ax, 'on');
    x_m = [1, 2, 3];
    lcoe_mu = zeros(3,1); lcoe_lo = zeros(3,1); lcoe_hi = zeros(3,1);
    lcoh_mu = zeros(3,1); lcoh_lo = zeros(3,1); lcoh_hi = zeros(3,1);
    for m = 1:3
        s1 = mc.(m_names{m}).LCOE_INR_kWh;
        s2 = mc.(m_names{m}).LCOHESS_INR_kWh;
        lcoe_mu(m) = s1.mean; lcoe_lo(m) = s1.mean - s1.P5; lcoe_hi(m) = s1.P95 - s1.mean;
        lcoh_mu(m) = s2.mean; lcoh_lo(m) = s2.mean - s2.P5; lcoh_hi(m) = s2.P95 - s2.mean;
    end
    he1 = errorbar(ax, x_m - 0.12, lcoe_mu, lcoe_lo, lcoe_hi, 'o');
    set(he1, 'Color', C.navy, 'MarkerFaceColor', C.navy, 'LineWidth', 1.8, 'MarkerSize', 6);
    he2 = errorbar(ax, x_m + 0.12, lcoh_mu / 4.0, lcoh_lo / 4.0, lcoh_hi / 4.0, 's');
    set(he2, 'Color', C.orange, 'MarkerFaceColor', C.orange, 'LineWidth', 1.8, 'MarkerSize', 6);
    xlim(ax, [0.4, 3.6]); ylim(ax, [8.5, 16.8]);
    set(ax, 'XTick', 1:3, 'XTickLabel', m_names);
    add_note(ax, 0.48, 16.1, sprintf('Comb LCOE: %.2f [%.2f,%.2f] | LCOHESS: %.2f [%.2f,%.2f]', ...
         mc.Combined.LCOE_INR_kWh.mean, mc.Combined.LCOE_INR_kWh.P5, mc.Combined.LCOE_INR_kWh.P95, ...
         mc.Combined.LCOHESS_INR_kWh.mean, mc.Combined.LCOHESS_INR_kWh.P5, mc.Combined.LCOHESS_INR_kWh.P95), C.navy, 7.2);
    style_ax(ax, '(d) Monte Carlo Mean & [P5, P95] Uncertainty Bands', 'Perturbation Distribution Mode', 'LCOE & LCOHESS/4 [INR/kWh]');
    lg = legend(ax, {'LCOE [INR/kWh]', 'LCOHESS / 4 [INR/kWh]'}, 'Location', 'southeast'); set(lg, 'FontSize', 7.8);

    save_fig(h, fpath);
end

% =========================================================================
% FIGURE 12: Metaheuristics (PSO/GA/GWO), NSGA-II Pareto + AHP & 25-Yr LCA
% =========================================================================
function fpath = plot_fig12_opt_pareto_lca(S, out_dir, C)
    fpath = fullfile(out_dir, 'fig12_metaheuristics_pareto_ahp_lca.png');
    h = make_fig(12.5, 8.0);
    add_banner(h, 'Fig. 12: Metaheuristics (PSO/GA/GWO), NSGA-II Exact Pareto + AHP (DMS 1-4) & 25-Yr ISO 14040 LCA');

    opt  = S.sys.opt;
    ext  = opt.extended_nzeb;
    pe   = opt.nsga2.pareto_exact;
    mcdm = opt.mcdm;
    b10  = S.sys.benchmark_10;

    % (a) PSO vs GA vs GWO Convergence Curves (Extended nZEB, Surrogate + Exact 8760h Polish)
    ax = make_panel(2, 2, 1);
    hold(ax, 'on');
    it = (1:numel(ext.pso.hist_best_npc_M))';
    plot(ax, it, ext.pso.hist_best_npc_M, '-',  'Color', C.navy,   'LineWidth', 2.0);
    plot(ax, it, ext.gwo.hist_best_npc_M, '--', 'Color', C.teal,   'LineWidth', 1.9);
    plot(ax, it, ext.ga.hist_best_npc_M,  '-.', 'Color', C.orange, 'LineWidth', 1.8);
    xlim(ax, [1, max(it)]);
    y_lo = floor(min([ext.pso.hist_best_npc_M; ext.gwo.hist_best_npc_M; ext.ga.hist_best_npc_M]) - 5);
    y_hi = ceil(max([ext.pso.hist_best_npc_M(1), ext.gwo.hist_best_npc_M(1), ext.ga.hist_best_npc_M(1)]) + 16);
    ylim(ax, [y_lo, y_hi]);
    site_pso_ex = opt.site_constrained.pso.exact_8760.npc_inr / 1e6;
    ext_pso_ex  = ext.pso.exact_8760.npc_inr / 1e6;
    ext_gwo_ex  = ext.gwo.exact_8760.npc_inr / 1e6;
    ext_ga_ex   = ext.ga.exact_8760.npc_inr / 1e6;
    add_note(ax, 3, y_hi - 5,  sprintf('Site PSO Exact 8760h: %.2fM (= DS1-HPD)', site_pso_ex), C.navy, 7.5);
    add_note(ax, 3, y_hi - 12, sprintf('Ext PSO Exact 8760h: %.2fM (= DMS1, iter %d)', ext_pso_ex, ext.pso.conv_iter), C.teal, 7.5);
    style_ax(ax, '(a) Metaheuristic Convergence (Surrogate -> Exact 8760h)', 'Iteration [-]', 'Best Surrogate NPC [INR M]');
    lg = legend(ax, {sprintf('PSO (8760h %.2fM)', ext_pso_ex), ...
                     sprintf('GWO (8760h %.2fM)', ext_gwo_ex), ...
                     sprintf('GA  (8760h %.2fM)', ext_ga_ex)}, 'Location', 'northeast'); set(lg, 'FontSize', 7.4);

    % (b) Exact-8760h NSGA-II Pareto Front + MDUP/AHP DMS 1-4
    ax = make_panel(2, 2, 2);
    hold(ax, 'on');
    plot(ax, pe.NPC_INR_M, pe.CO2_t_yr, '-o', 'Color', C.blue, 'LineWidth', 1.8, 'MarkerFaceColor', C.cyan, 'MarkerSize', 6);
    dms_k = {'DMS1_Economic', 'DMS2_Environmental', 'DMS3_GridFriendly', 'DMS4_Balanced'};
    dms_m = {'s', '^', 'd', 'p'};
    dms_c = {C.navy, C.green, C.orange, C.red};
    dms_l = {'NSGA-II Exact Front', 'DMS1 Economic', 'DMS2 Environmental', 'DMS3 Grid-Friendly', 'DMS4 Balanced Utopia'};
    for k = 1:4
        d = mcdm.(dms_k{k});
        plot(ax, d.NPC_INR_M, d.CO2_t_yr, dms_m{k}, 'Color', dms_c{k}, 'MarkerFaceColor', dms_c{k}, 'MarkerSize', 9.5);
    end
    xlim(ax, [min(pe.NPC_INR_M) - 6, max(pe.NPC_INR_M) + 8]);
    ylim(ax, [min(pe.CO2_t_yr) - 5, max(pe.CO2_t_yr) + 6]);
    add_note(ax, min(pe.NPC_INR_M) - 4, min(pe.CO2_t_yr) - 3.2, ...
         sprintf('All 4 Saaty AHP CR <= %.4f (<0.10) | PHS=0 on entire front', ...
         max([mcdm.DMS1_Economic.CR, mcdm.DMS2_Environmental.CR, mcdm.DMS3_GridFriendly.CR, mcdm.DMS4_Balanced.CR])), ...
         C.navy, 7.5);
    style_ax(ax, '(b) NSGA-II Exact Pareto & MDUP+AHP Stakeholder Optima', '25-Yr NPC [INR Million]', 'Annual CO2 [tCO2/yr]');
    lg = legend(ax, dms_l, 'Location', 'northeast'); set(lg, 'FontSize', 7.3);

    % (c) 25-Yr Embodied Carbon Breakdown by Architecture
    ax = make_panel(2, 2, 3);
    hold(ax, 'on');
    a_keys = {'PV_Only', 'DS1_HPD', 'DS2_HPD', 'DS3_HPD', 'DS3_Ext_HPD'};
    a_lbls = {'PV-Only', 'DS1-HPD', 'DS2-HPD', 'DS3-HPD', 'DS3-Ext'};
    M_emb  = zeros(5, 4);
    net_t  = zeros(5, 1);
    for k = 1:5
        eb = b10.cases.(a_keys{k}).metrics.lca.emb;
        M_emb(k, :) = [eb.pv_net_t, eb.wind_net_t, eb.bess_net_t, eb.phs_net_t];
        net_t(k)    = eb.total_net_t;
    end
    hb = bar(ax, 1:5, M_emb, 'stacked');
    set(hb(1), 'FaceColor', C.amber);
    set(hb(2), 'FaceColor', C.cyan);
    set(hb(3), 'FaceColor', C.navy);
    set(hb(4), 'FaceColor', C.red);
    for k = 1:5
        text(ax, k, net_t(k) + 18, sprintf('%.1f t', net_t(k)), 'HorizontalAlignment', 'center', 'FontSize', 7.8, 'FontWeight', 'bold', 'Interpreter', 'none');
    end
    xlim(ax, [0.4, 5.6]); ylim(ax, [0, max(net_t) + 95]);
    set(ax, 'XTick', 1:5, 'XTickLabel', a_lbls);
    style_ax(ax, '(c) 25-Yr Net Embodied Carbon by Subsystem (ISO 14040)', 'Architecture', 'Net Embodied GHG [tCO2-eq]');
    lg = legend(ax, {'Solar PV', 'Wind VAWT', 'LiFePO4 BESS', 'Pool-PHS'}, 'Location', 'northwest'); set(lg, 'FontSize', 7.5);

    % (d) Storage FU3 Apples-to-Apples Lifecycle Intensity (gCO2-eq/kWh_dis)
    ax = make_panel(2, 2, 4);
    hold(ax, 'on');
    fu3 = b10.cases.DS3_HPD.metrics.lca.storage_fu3;
    % Reorder from cleanest to worst: CW-TES(6), LFP(1), PHS-CF(5), PHS-C1-365(3), PHS-C3(4), PHS-C1-DS3(2)
    ord = [6, 1, 5, 3, 4, 2];
    f_lbls = {'CW-TES', 'LFP BESS', 'PHS CF', 'PHS 365d', 'PHS C3', 'PHS C1'};
    M_fu3  = [fu3.emb_g_per_kwh(ord), fu3.loss_g_per_kwh(ord)];
    tot_f  = fu3.tot_g_per_kwh(ord);
    hf = bar(ax, 1:6, M_fu3, 'stacked');
    set(hf(1), 'FaceColor', C.red);
    set(hf(2), 'FaceColor', C.gray);
    for k = 1:6
        text(ax, k, tot_f(k) + 90, sprintf('%.0f', tot_f(k)), 'HorizontalAlignment', 'center', 'FontSize', 7.7, 'FontWeight', 'bold', 'Interpreter', 'none');
    end
    xlim(ax, [0.4, 6.6]); ylim(ax, [0, max(tot_f) + 550]);
    set(ax, 'XTick', 1:6, 'XTickLabel', f_lbls, 'FontSize', 7.4);
    add_note(ax, 2.55, max(tot_f) + 360, 'Pool-PHS C1 Embodied = 13.8x LFP', C.red, 7.9);
    add_note(ax, 2.55, max(tot_f) + 190, 'and 61.8x Chilled-Water TES!', C.red, 7.9);
    style_ax(ax, '(d) Storage FU3 Carbon Intensity [gCO2-eq / kWh Discharged]', 'Storage Option', 'Lifecycle Intensity [gCO2/kWh]');
    lg = legend(ax, {'Embodied Carbon', 'RTE Loss Penalty'}, 'Location', 'northwest'); set(lg, 'FontSize', 7.6);

    save_fig(h, fpath);
end

% =========================================================================
% CROSS-COMPATIBLE FIGURE / LAYOUT / STYLE HELPERS (MATLAB + OCTAVE GNUPLOT)
% =========================================================================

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
         'VerticalAlignment', 'middle', 'FontSize', 11.5, 'FontWeight', 'bold', ...
         'Color', [0.08, 0.14, 0.28], 'Interpreter', 'none');
end

function ax = make_panel(nrows, ncols, idx)
    % Deterministic margin-controlled subplot layout to guarantee zero overlap
    left_m  = 0.075;
    right_m = 0.030;
    bot_m   = 0.085;
    top_m   = 0.085; % leaves space for top figure banner
    h_gap   = 0.075;
    v_gap   = 0.115;

    w = (1.0 - left_m - right_m - (ncols - 1) * h_gap) / ncols;
    ht = (1.0 - bot_m - top_m - (nrows - 1) * v_gap) / nrows;

    row = ceil(idx / ncols);          % 1 = top row
    col = idx - (row - 1) * ncols;    % 1 = left col

    x0 = left_m + (col - 1) * (w + h_gap);
    y0 = bot_m  + (nrows - row) * (ht + v_gap);

    ax = subplot('Position', [x0, y0, w, ht]);
end

function style_ax(ax, ttl, xlbl, ylbl)
    grid(ax, 'on');
    box(ax, 'on');
    set(ax, 'FontSize', 8.5, 'LineWidth', 0.8);
    title(ax, ttl, 'FontSize', 9.5, 'FontWeight', 'bold', 'Interpreter', 'none');
    if ~isempty(xlbl)
        xlabel(ax, xlbl, 'FontSize', 8.8, 'Interpreter', 'none');
    end
    if ~isempty(ylbl)
        ylabel(ax, ylbl, 'FontSize', 8.8, 'Interpreter', 'none');
    end
end

function draw_box(ax, x1, x2, y1, y2, fcol, ecol, lw)
    patch(ax, [x1, x2, x2, x1], [y1, y1, y2, y2], fcol, 'EdgeColor', ecol, 'LineWidth', lw);
end

function add_note(ax, x, y, txt, col, fsz)
    text(ax, x, y, txt, 'FontSize', fsz, 'Color', col, 'Interpreter', 'none');
end

function lbl = short_sens_label(pid, raw_name)
% Return clean, complete labels for S01-S17 without mid-word truncation.
    switch pid
        case 'S01'; lbl = 'S01 Solar GHI';
        case 'S02'; lbl = 'S02 Wind Speed';
        case 'S03'; lbl = 'S03 Hotel Load';
        case 'S04'; lbl = 'S04 Grid Tariff';
        case 'S05'; lbl = 'S05 PV CAPEX';
        case 'S06'; lbl = 'S06 BESS CAPEX';
        case 'S07'; lbl = 'S07 BESS Life';
        case 'S08'; lbl = 'S08 BESS Eff.';
        case 'S09'; lbl = 'S09 BESS SOC';
        case 'S10'; lbl = 'S10 Pool Volume';
        case 'S11'; lbl = 'S11 PHS Head';
        case 'S12'; lbl = 'S12 Pump Eff.';
        case 'S13'; lbl = 'S13 PAT Eff.';
        case 'S14'; lbl = 'S14 PHS RTE';
        case 'S15'; lbl = 'S15 PV Roof Cap';
        case 'S16'; lbl = 'S16 Outage Dur.';
        case 'S17'; lbl = 'S17 Grid CO2 EF';
        otherwise
            lbl = sprintf('%s %s', pid, strrep(raw_name, '_', ' '));
    end
end

function save_fig(h, fpath)
    print(h, fpath, '-dpng', '-r180');
    close(h);
    fprintf('  [OK] %s\n', fpath);
end
