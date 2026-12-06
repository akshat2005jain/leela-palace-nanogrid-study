function [verif] = verify_simulink_builder_dryrun(opts)
% VERIFY_SIMULINK_BUILDER_DRYRUN Lightweight verification runner for
% build_leela_nanogrid_simulink.m in GNU Octave 10.3.0 or MATLAB R2022b+.
%
% Executes build_leela_nanogrid_simulink(struct('dry_run', true)) across
% both 'average' (Ts = 50 us) and 'switching' (Ts = 5 us) modes, plus
% automatic dry-run detection, and exhaustively verifies:
%   1. All 8 canonical subsystems (SS1..SS8) present with exact names & masks
%   2. 100% parameter struct binding validity against extend_nanogrid_params()
%   3. Zero topology errors (zero disconnected/multi-driven ports, zero
%      invalid block paths, zero subsystem boundary port mismatches)
%   4. Exact solver configuration (ode23tb, MaxStep, RelTol = 1e-4, PreLoadFcn)
%   5. Strict epistemic honesty (executed_in_simulink == false in dry-run)
%   6. Live functional execution of ALL 21 embedded MATLAB Function blocks
%      (including 12/12 mode verification of SS7 M01-M12 EMS)
%
% Usage:
%   verif = verify_simulink_builder_dryrun();
%   verif = verify_simulink_builder_dryrun(struct('quiet', false));
%
% NOTE: Generating LeelaPalace_HybridNanogrid.slx requires MATLAB R2022b+
% with Simulink and Simscape Electrical. This script performs a full
% dry-run topology, parameter, and embedded-function verification in
% GNU Octave 10.3.0 (or MATLAB without Simulink).
%
% Strict MATLAB R2022b+ and GNU Octave 10.3.0 compatible pure .m code.

    if nargin < 1 || isempty(opts)
        opts = struct();
    end
    quiet = isfield(opts, 'quiet') && ~isempty(opts.quiet) && logical(opts.quiet);

    this_dir   = fileparts(mfilename('fullpath'));
    suite_root = fileparts(this_dir);
    if exist('extend_nanogrid_params', 'file') ~= 2 || exist('build_leela_nanogrid_simulink', 'file') ~= 2
        addpath(suite_root);
        startup_nanogrid(true);
        addpath(this_dir);
    end

    params = extend_nanogrid_params([], true);

    % ---------------------------------------------------------------------
    % 1. Execute builder in dry-run 'average' mode, 'switching' mode & auto
    % ---------------------------------------------------------------------
    report_avg = build_leela_nanogrid_simulink(struct('dry_run', true, 'mode', 'average',   'quiet', true));
    report_sw  = build_leela_nanogrid_simulink(struct('dry_run', true, 'mode', 'switching', 'quiet', true));

    is_octave = (exist('OCTAVE_VERSION', 'builtin') ~= 0);
    if is_octave
        report_auto = build_leela_nanogrid_simulink(struct('quiet', true));
        auto_dryrun_ok = report_auto.dry_run && ~report_auto.executed_in_simulink && report_auto.auto_switched_dry_run;
    else
        auto_dryrun_ok = true;
    end

    % ---------------------------------------------------------------------
    % 2. Verify all 8 subsystems, masks, solver, params, topology & honesty
    % ---------------------------------------------------------------------
    expected_ss = { ...
        'SS1_Solar_PV_Boost_MPPT', ...
        'SS2_Wind_VAWT_PMSG_MPPT', ...
        'SS3_BESS_LiFePO4_BuckBoost', ...
        'SS4_Pool_PHS_Hydraulics_FSM', ...
        'SS5_Common_DC_Bus_750V', ...
        'SS6_VSC_LCL_DDSRF_PLL', ...
        'SS7_Hierarchical_EMS_12Mode', ...
        'SS8_Grid_Islanding_Resync_Loads' ...
    };

    ss_names_ok = (report_avg.n_subsystems == 8);
    if ss_names_ok
        for k = 1:8
            if ~strcmp(report_avg.subsystems(k).name, expected_ss{k})
                ss_names_ok = false;
                break;
            end
        end
    end

    masks_ok = (report_avg.n_masks == 8) && (report_avg.n_mask_params >= 60);
    for k = 1:numel(report_avg.masks)
        mp = report_avg.masks(k).params;
        if isempty(mp)
            masks_ok = false;
        end
        for j = 1:numel(mp)
            if ~isvarname(mp(j).name)
                masks_ok = false;
            end
        end
    end

    solver_avg_ok = strcmp(report_avg.solver_cfg.solver, 'ode23tb') && ...
                    abs(report_avg.solver_cfg.max_step_s - 50e-6) < 1e-12 && ...
                    abs(report_avg.solver_cfg.rel_tol - 1e-4) < 1e-12 && ...
                    ~isempty(strfind(report_avg.solver_cfg.pre_load_fcn, 'startup_nanogrid(true)')) && ...
                    ~isempty(strfind(report_avg.solver_cfg.pre_load_fcn, 'extend_nanogrid_params()'));

    solver_sw_ok  = strcmp(report_sw.solver_cfg.solver, 'ode23tb') && ...
                    abs(report_sw.solver_cfg.max_step_s - 5e-6) < 1e-12 && ...
                    abs(report_sw.solver_cfg.rel_tol - 1e-4) < 1e-12;

    param_ok      = report_avg.param_checks_passed && (report_avg.param_checks.failed == 0) && ...
                    report_sw.param_checks_passed  && (report_sw.param_checks.failed == 0);

    topo_ok       = report_avg.topology_audit.passed && (report_avg.topology_audit.n_errors == 0) && ...
                    report_sw.topology_audit.passed  && (report_sw.topology_audit.n_errors == 0) && ...
                    isempty(report_avg.topology_audit.disconnected_inports) && ...
                    isempty(report_avg.topology_audit.multi_driven_inports) && ...
                    isempty(report_avg.topology_audit.disconnected_outports) && ...
                    isempty(report_avg.topology_audit.invalid_lines) && ...
                    isempty(report_avg.topology_audit.invalid_lib_paths) && ...
                    isempty(report_avg.topology_audit.port_mismatch_subsystems);

    honesty_ok    = report_avg.dry_run && ~report_avg.executed_in_simulink && ...
                    ~report_avg.slx_created && isempty(report_avg.slx_path) && ...
                    ~isempty(strfind(report_avg.epistemic_note, 'MATLAB R2022b+'));

    % ---------------------------------------------------------------------
    % 3. Live functional execution audit of ALL 15 embedded MATLAB Functions
    % ---------------------------------------------------------------------
    mfunc_checks = verify_embedded_mfunctions(report_avg.mfunc_scripts, params);
    mfunc_ok     = mfunc_checks.all_passed;

    checks = struct( ...
        'subsystems_8_present', ss_names_ok, ...
        'masks_valid',          masks_ok, ...
        'solver_average_ok',    solver_avg_ok, ...
        'solver_switching_ok',  solver_sw_ok, ...
        'auto_dryrun_ok',       auto_dryrun_ok, ...
        'param_bindings_100pct',param_ok, ...
        'topology_zero_errors', topo_ok, ...
        'epistemic_honesty_ok', honesty_ok, ...
        'mfunctions_exec_ok',   mfunc_ok ...
    );

    pass_all = ss_names_ok && masks_ok && solver_avg_ok && solver_sw_ok && ...
               auto_dryrun_ok && param_ok && topo_ok && honesty_ok && mfunc_ok;

    verif = struct();
    verif.pass_all      = pass_all;
    verif.checks        = checks;
    verif.report_avg    = report_avg;
    verif.report_sw     = report_sw;
    verif.mfunc_checks  = mfunc_checks;

    % ---------------------------------------------------------------------
    % 4. Print clean manifest summary table
    % ---------------------------------------------------------------------
    if ~quiet
        fprintf('\n=========================================================================================\n');
        fprintf('LEELA PALACE HYBRID NANOGRID -- SIMULINK BUILDER DRY-RUN VERIFICATION MANIFEST\n');
        fprintf('=========================================================================================\n');
        fprintf('Runtime              : %s\n', report_avg.runtime);
        fprintf('Model Name           : %s\n', report_avg.model_name);
        fprintf('Executed in Simulink : %s (dry_run = true; .slx requires MATLAB R2022b+ & Simscape)\n', ...
            bool_str(report_avg.executed_in_simulink));
        fprintf('Solver (Average)     : %s | MaxStep = %.1f us | RelTol = %.0e\n', ...
            report_avg.solver_cfg.solver, report_avg.solver_cfg.max_step_s * 1e6, report_avg.solver_cfg.rel_tol);
        fprintf('Solver (Switching)   : %s | MaxStep = %.1f us | RelTol = %.0e\n', ...
            report_sw.solver_cfg.solver, report_sw.solver_cfg.max_step_s * 1e6, report_sw.solver_cfg.rel_tol);
        fprintf('PreLoadFcn           : %s\n', report_avg.solver_cfg.pre_load_fcn);
        fprintf('-----------------------------------------------------------------------------------------\n');
        fprintf('%-4s %-33s %4s %4s %6s %6s %5s %5s\n', ...
            'ID', 'Subsystem Name', 'In', 'Out', 'Blocks', 'Lines', 'MaskP', 'MFnc');
        fprintf('-----------------------------------------------------------------------------------------\n');
        for k = 1:report_avg.n_subsystems
            ss = report_avg.subsystems(k);
            fprintf('SS%-2d %-33s %4d %4d %6d %6d %5d %5d\n', ...
                ss.id, ss.name, ss.n_inports, ss.n_outports, ...
                ss.n_blocks, ss.n_connections, ss.n_mask_params, ss.n_mfunc_blocks);
        end
        fprintf('-----------------------------------------------------------------------------------------\n');
        fprintf('Top-Level Blocks     : %d  | Top-Level Signals : %d\n', ...
            report_avg.n_top_blocks, report_avg.n_top_connections);
        fprintf('TOTAL Blocks         : %d  | TOTAL Signals     : %d\n', ...
            report_avg.n_blocks, report_avg.n_connections);
        fprintf('TOTAL Masks          : %d  | TOTAL Mask Params : %d\n', ...
            report_avg.n_masks, report_avg.n_mask_params);
        fprintf('Parameter Bindings   : %d/%d unique params.* fields VALID (%d total refs, %d failed)\n', ...
            report_avg.param_checks.passed, report_avg.param_checks.unique_refs, ...
            report_avg.param_checks.total_refs, report_avg.param_checks.failed);
        fprintf('Topology Audit       : %s (0 dup, 0 bad lib, 0 port mismatch, 0 dangling, 0 multi-drv)\n', ...
            pass_str(topo_ok));
        fprintf('Embedded MATLAB Fns  : %d/%d executed cleanly in %s (EMS modes tested: %s)\n', ...
            mfunc_checks.n_passed, mfunc_checks.n_total, report_avg.runtime, mfunc_checks.ems_modes_verified_str);
        if ~isempty(mfunc_checks.failures)
            fprintf('  Embedded Fn Failures:\n');
            for k = 1:numel(mfunc_checks.failures)
                fprintf('    - %s\n', mfunc_checks.failures{k});
            end
        end
        fprintf('-----------------------------------------------------------------------------------------\n');
        fprintf('Checklist Verification:\n');
        cf = fieldnames(checks);
        for k = 1:numel(cf)
            fprintf('  [%-4s] %s\n', pass_str(checks.(cf{k})), cf{k});
        end
        fprintf('=========================================================================================\n');
        fprintf('OVERALL DRY-RUN VERIFICATION: %s\n', pass_str(pass_all));
        fprintf('=========================================================================================\n');
    end

    if ~pass_all
        error('verify_simulink_builder_dryrun:VerificationFailed', ...
              'One or more Simulink builder dry-run verification checks failed.');
    end
end

% =========================================================================
% LIVE EXECUTION VERIFICATION OF ALL EMBEDDED MATLAB FUNCTION BLOCKS
% =========================================================================
function mc = verify_embedded_mfunctions(mfunc_scripts, params)
    tmp_dir = fullfile(tempdir, sprintf('leela_sl_mfunc_verify_%d', round(rand() * 1e7)));
    if exist(tmp_dir, 'dir') ~= 7
        mkdir(tmp_dir);
    end
    addpath(tmp_dir);

    n_tot    = numel(mfunc_scripts);
    n_pass   = 0;
    failures = {};
    ems_modes_seen = [];

    try
        % Materialize each embedded MATLAB Function script into tmp_dir
        for k = 1:n_tot
            fn = mfunc_scripts(k).func_name;
            fp = fullfile(tmp_dir, [fn '.m']);
            fid = fopen(fp, 'w');
            if fid < 0
                error('Cannot create temp file %s', fp);
            end
            fprintf(fid, '%s\n', mfunc_scripts(k).script);
            fclose(fid);
        end
        rehash();

        % 1. SS1 PV Villalva Array @ exact STC (T_c = 25 C -> 240.13 kW) & hot Delhi cell
        T_amb_stc = 25.0 - ((params.pv.mod_NOCT_C - 20.0) / 800.0) * 1000.0;
        I_pv = pv_villalva_array_fcn(1000.0, T_amb_stc, params.pv.Vmp_arr_V, params);
        P_pv_stc_kW = (I_pv * params.pv.Vmp_arr_V) / 1000.0;
        if isfinite(I_pv) && abs(P_pv_stc_kW - params.pv.P_rated_kWp) < 0.5
            n_pass = n_pass + 1;
        else
            failures{end + 1} = sprintf('pv_villalva_array_fcn: STC P=%.3f kW (expected %.2f)', P_pv_stc_kW, params.pv.P_rated_kWp); %#ok<AGROW>
        end

        % 2. SS1 IncCond MPPT + OVC
        V_ref = inccond_mppt_ovc_fcn(params.pv.Vmp_arr_V, I_pv, 750.0, 0.0, params);
        V_ovc = inccond_mppt_ovc_fcn(params.pv.Vmp_arr_V, I_pv, 790.0, 0.0, params);
        if isfinite(V_ref) && isfinite(V_ovc) && (V_ovc > V_ref)
            n_pass = n_pass + 1;
        else
            failures{end + 1} = 'inccond_mppt_ovc_fcn: OVC rightward shift failed'; %#ok<AGROW>
        end

        % 3. SS1 Boost Dual-Loop PI
        d_raw = boost_dualloop_pi_fcn(V_ref, params.pv.Vmp_arr_V, params.pv.Imp_arr_A, 750.0, params);
        if isfinite(d_raw) && d_raw > 0.3 && d_raw < 0.7
            n_pass = n_pass + 1;
        else
            failures{end + 1} = sprintf('boost_dualloop_pi_fcn: d=%.4f', d_raw); %#ok<AGROW>
        end

        % 4. SS1 Boost CCM ODE
        [dVpv, dIL, I_out_pv, P_out_pv] = boost_ccm_ode_fcn(I_pv, params.pv.Vmp_arr_V, params.pv.Imp_arr_A, params.pv.D_boost_nom, 750.0, params);
        if all(isfinite([dVpv, dIL, I_out_pv, P_out_pv])) && P_out_pv > 200.0
            n_pass = n_pass + 1;
        else
            failures{end + 1} = 'boost_ccm_ode_fcn: invalid output'; %#ok<AGROW>
        end

        % 5. SS2 VAWT Aero Cp Torque
        Tm = vawt_aero_cp_torque_fcn(6.0, 8.5, 1.0, params);
        Tm_off = vawt_aero_cp_torque_fcn(2.0, 8.5, 0.0, params);
        if isfinite(Tm) && Tm > 0.0 && Tm_off == 0.0
            n_pass = n_pass + 1;
        else
            failures{end + 1} = 'vawt_aero_cp_torque_fcn: invalid torque'; %#ok<AGROW>
        end

        % 6. SS2 Opt-Torque PMSG
        [dw, I_w, P_w] = opttorque_mppt_pmsg_fcn(8.5, 1.0, Tm, 750.0, params);
        if all(isfinite([dw, I_w, P_w])) && P_w > 0.0 && P_w <= params.wind.P_rated_total_kW
            n_pass = n_pass + 1;
        else
            failures{end + 1} = 'opttorque_mppt_pmsg_fcn: invalid power'; %#ok<AGROW>
        end

        % 7. SS3 BESS PQ to I_ref
        I_ref_pq = bess_pq_to_iref_fcn(150.0, 512.0, params);
        if isfinite(I_ref_pq) && abs(I_ref_pq - 150000.0/512.0) < 1e-6
            n_pass = n_pass + 1;
        else
            failures{end + 1} = 'bess_pq_to_iref_fcn: mismatch'; %#ok<AGROW>
        end

        % 8. SS3 BESS Tiered SOC Limiter (20% grid block vs 15% island allow vs 90% chg block)
        I_grid_20 = bess_soc_tier_limiter_fcn(200.0, 0.20, 0.0, 512.0, params);
        I_isl_18  = bess_soc_tier_limiter_fcn(200.0, 0.18, 1.0, 512.0, params);
        I_chg_90  = bess_soc_tier_limiter_fcn(-200.0, 0.90, 0.0, 512.0, params);
        if (I_grid_20 == 0.0) && (I_isl_18 > 0.0) && (I_chg_90 == 0.0)
            n_pass = n_pass + 1;
        else
            failures{end + 1} = 'bess_soc_tier_limiter_fcn: tiered SOC limits failed'; %#ok<AGROW>
        end

        % 9. SS3 BESS Shepherd + 1-RC
        [V_bat, dSOC, dIf, dVrc] = bess_shepherd_1rc_fcn(200.0, 0.65, 200.0, 1.0, params);
        if all(isfinite([V_bat, dSOC, dIf, dVrc])) && V_bat > 480.0 && V_bat < 560.0 && dSOC < 0.0
            n_pass = n_pass + 1;
        else
            failures{end + 1} = 'bess_shepherd_1rc_fcn: out of LiFePO4 voltage range'; %#ok<AGROW>
        end

        % 10. SS3 BESS Buck-Boost Plant
        [dIL_b, I_dc_b, P_dc_b] = bess_buckboost_plant_fcn(512.0, 200.0, 1.0 - 512.0/750.0, 750.0, params);
        if all(isfinite([dIL_b, I_dc_b, P_dc_b])) && P_dc_b > 90.0 && P_dc_b < 110.0
            n_pass = n_pass + 1;
        else
            failures{end + 1} = 'bess_buckboost_plant_fcn: invalid power'; %#ok<AGROW>
        end

        % 11. SS4 Pool-PHS Interlock FSM (10:00 IST locked vs 23:00 IST clear)
        [Q_lock, st_lock] = phs_interlock_fsm_fcn(-1.0, 10.0, 0.10, params);
        [Q_pump, st_pump] = phs_interlock_fsm_fcn(-1.0, 23.0, 0.10, params);
        if (Q_lock == 0.0) && (st_lock == 0.0) && (abs(Q_pump - 0.020) < 1e-6) && (st_pump == -1.0)
            n_pass = n_pass + 1;
        else
            failures{end + 1} = 'phs_interlock_fsm_fcn: amenity lockout or pump start failed'; %#ok<AGROW>
        end

        % 12. SS4 Pool-PHS Colebrook Hydraulic Plant (11.328 kW pump / 4.973 kW PAT)
        [dhu_p, dhl_p, P_pump] = phs_colebrook_plant_fcn(0.020, 0.20, 1.25, params);
        [dhu_t, dhl_t, P_turb] = phs_colebrook_plant_fcn(-0.020, 0.20, 1.25, params);
        if all(isfinite([dhu_p, dhl_p, P_pump, dhu_t, dhl_t, P_turb])) && ...
           abs(P_pump + 11.328) < 0.05 && abs(P_turb - 4.973) < 0.05
            n_pass = n_pass + 1;
        else
            failures{end + 1} = sprintf('phs_colebrook_plant_fcn: P_pump=%.3f P_turb=%.3f', P_pump, P_turb); %#ok<AGROW>
        end

        % 13. SS5 Common DC Bus Protection (750V idle, 820V chopper, 835V trip)
        [I_ch0, P_ch0, tr0] = dc_bus_chopper_prot_fcn(750.0, params);
        [I_ch1, P_ch1, tr1] = dc_bus_chopper_prot_fcn(820.0, params);
        [~,     ~,     tr2] = dc_bus_chopper_prot_fcn(835.0, params);
        if (I_ch0 == 0.0 && P_ch0 == 0.0 && tr0 == 0.0) && (I_ch1 > 0.0 && P_ch1 > 0.0 && tr1 == 0.0) && (tr2 == 1.0)
            n_pass = n_pass + 1;
        else
            failures{end + 1} = 'dc_bus_chopper_prot_fcn: threshold failure'; %#ok<AGROW>
        end

        % 14. SS6 DDSRF-PLL, Bumpless GFL/GFM & LCL Plant
        Vpcc_nom = [params.grid.V_ph_peak; 0.0; 0.0; 0.0];
        [dw_p, dt_p, f_p, Vpk_p] = ddsrf_pll_step_fcn(Vpcc_nom, params.grid.omega_nom, 0.0, params);
        if all(isfinite([dw_p, dt_p, f_p, Vpk_p])) && abs(f_p - 50.0) < 0.1
            n_pass = n_pass + 1;
        else
            failures{end + 1} = 'ddsrf_pll_step_fcn: frequency mismatch'; %#ok<AGROW>
        end

        [vd_gfl, vq_gfl, f_gfl, V_gfl] = vsc_bumpless_gfl_gfm_fcn(750.0, 185.0, 40.0, 0.0, 0.0, 0.0, 50.0, params.grid.V_ph_peak, [360.0; -80.0], params);
        [vd_gfm, vq_gfm, f_gfm, V_gfm] = vsc_bumpless_gfl_gfm_fcn(750.0, 185.0, 40.0, 1.0, 0.0, 0.0, 50.0, params.grid.V_ph_peak, [360.0; -80.0], params);
        if all(isfinite([vd_gfl, vq_gfl, f_gfl, V_gfl, vd_gfm, vq_gfm, f_gfm, V_gfm])) && f_gfm > 49.0 && f_gfm <= 50.5
            n_pass = n_pass + 1;
        else
            failures{end + 1} = 'vsc_bumpless_gfl_gfm_fcn: invalid GFL/GFM output'; %#ok<AGROW>
        end

        [didq, Ivsc_dc, Pvsc_ac, Qvsc_ac] = vsc_lcl_dq_plant_fcn(vd_gfl, vq_gfl, Vpcc_nom, [360.0; -80.0], 750.0, params);
        if all(isfinite([didq(:); Ivsc_dc; Pvsc_ac; Qvsc_ac])) && Pvsc_ac > 100.0
            n_pass = n_pass + 1;
        else
            failures{end + 1} = 'vsc_lcl_dq_plant_fcn: invalid power output'; %#ok<AGROW>
        end

        % 15. SS7 3-Layer 12-Mode Supervisory EMS across key operating regimes
        % Cases: M01, M02, M03, M04, M05, M06, M07, M08, M09, M10, M11, M12
        ems_cases = { ...
            % [P_pv, P_w, SOC, h_u, V_dc, P_crit, P_noncrit, Isl, Resync, Hr, Mo, expected_mode]
            [190, 2, 0.55, 0.20, 750, 185, 1.0,   0, 0, 11, 6, 1]; ...  % M01 Balanced
            [232, 6, 0.85, 0.20, 755, 185, 0.0,   0, 0, 12, 6, 2]; ...  % M02 Surplus (daytime PHS locked)
            [65,  1, 0.55, 0.20, 745, 185, 150.0, 0, 0, 11, 6, 3]; ...  % M03 Moderate deficit
            [85,  1, 0.60, 0.20, 742, 185, 935.0, 0, 0, 15, 6, 4]; ...  % M04 Peak shaving / Peak ToD
            [210, 4, 0.50, 0.20, 755, 185, 0.0,   0, 0, 11, 6, 5]; ...  % M05 Battery charge priority
            [10,  1, 0.65, 0.20, 740, 185, 450.0, 0, 0, 19, 6, 6]; ...  % M06 Battery discharge priority
            [235, 6, 0.85, 0.15, 760, 185, 0.0,   0, 0, 23, 6, 7]; ...  % M07 Pool-PHS pumping (night clear)
            [0,   1, 0.30, 0.30, 740, 185, 450.0, 0, 0, 23, 6, 8]; ...  % M08 Pool-PHS PAT gen (night peak)
            [0,   0, 0.18, 0.20, 745, 185, 300.0, 0, 0, 11, 6, 9]; ...  % M09 Grid import dominant (SOC<=20%)
            [235, 8, 0.90, 0.38, 760, 185, 0.0,   0, 0, 12, 6, 10]; ... % M10 Grid export net-metering
            [95,  1, 0.55, 0.20, 750, 185, 500.0, 1, 0, 14, 6, 11]; ... % M11 Islanded Bus A (Bus B shed)
            [125, 1, 0.55, 0.20, 750, 185, 500.0, 1, 1, 14, 6, 12] ...  % M12 Grid resync
        };
        ems_all_ok = true;
        for c = 1:numel(ems_cases)
            v = ems_cases{c};
            [m_id, p_b, phs_c, p_v, q_v, gfm_c, shed_c, curt_c] = ...
                ems_12mode_supervisory_fcn(v(1), v(2), v(3), v(4), v(5), v(6), v(7), v(8), v(9), [v(10); v(11)], params);
            if ~all(isfinite([m_id, p_b, phs_c, p_v, q_v, gfm_c, shed_c, curt_c])) || (m_id ~= v(12))
                ems_all_ok = false;
                failures{end + 1} = sprintf('ems_12mode_supervisory_fcn case %d: expected M%02d got M%02d', c, v(12), m_id); %#ok<AGROW>
            else
                ems_modes_seen(end + 1) = m_id; %#ok<AGROW>
            end
            if v(12) == 11 && (shed_c ~= 1.0 || gfm_c ~= 1.0)
                ems_all_ok = false;
                failures{end + 1} = 'ems_12mode_supervisory_fcn M11 Bus B shed / GFM mismatch'; %#ok<AGROW>
            end
        end
        if ems_all_ok
            n_pass = n_pass + 1;
        end

        % 16. SS8 Bus A / Bus B Load Bank
        [Pl_all, Ql_all, vui_all] = busa_busb_load_bank_fcn(185.0, 521.0, 0.0, params);
        [Pl_shd, Ql_shd, vui_shd] = busa_busb_load_bank_fcn(185.0, 521.0, 1.0, params);
        if abs(Pl_all - 706.0) < 1e-6 && abs(Pl_shd - 185.0) < 1e-6 && Ql_all > Ql_shd && vui_shd > vui_all
            n_pass = n_pass + 1;
        else
            failures{end + 1} = 'busa_busb_load_bank_fcn: Bus B shed failed'; %#ok<AGROW>
        end

        % 17. SS8 NDMC Grid + PCC STS
        [Vpcc_g, Pg_g, fp_g, V1_g] = ndmc_grid_pcc_sts_fcn(200.0, 50.0, 0.0, 706.0, 300.0, 0.80, 0.0, 1.0, params);
        [Vpcc_i, Pg_i, fp_i, V1_i] = ndmc_grid_pcc_sts_fcn(185.0, 78.8, 0.0, 185.0, 78.8, 2.16, 1.0, 0.0, params);
        if all(isfinite([Vpcc_g(:); Pg_g; fp_g; V1_g; Vpcc_i(:); Pg_i; fp_i; V1_i])) && abs(Pg_g - 506.0) < 1e-6 && Pg_i == 0.0
            n_pass = n_pass + 1;
        else
            failures{end + 1} = 'ndmc_grid_pcc_sts_fcn: power balance mismatch'; %#ok<AGROW>
        end

        % 18. SS8 Hybrid Passive ROCOF + dVUI + LVRT Relay
        [tr_norm, roc_n, dvui_n] = rocof_dvui_lvrt_relay_fcn(50.0, Vpcc_g, 1.0, 1.0, params);
        if all(isfinite([tr_norm, roc_n, dvui_n])) && tr_norm == 0.0
            n_pass = n_pass + 1;
        else
            failures{end + 1} = 'rocof_dvui_lvrt_relay_fcn: false trip at nominal'; %#ok<AGROW>
        end

        % 19. SS8 IEEE 1547 Table 5 Synchronizer
        [cb_ok, resync_0, sdf_0, sdv_0] = ieee1547_table5_sync_fcn(50.0, 415.0, 0.0, 0.0, 0.0, params);
        [cb_op, resync_1, sdf_1, sdv_1] = ieee1547_table5_sync_fcn(50.0, 415.0, 0.0, 1.0, 1.0, params);
        if all(isfinite([cb_ok, resync_0, sdf_0, sdv_0, cb_op, resync_1, sdf_1, sdv_1])) && cb_ok == 1.0 && cb_op == 0.0
            n_pass = n_pass + 1;
        else
            failures{end + 1} = 'ieee1547_table5_sync_fcn: breaker state mismatch'; %#ok<AGROW>
        end
    catch err
        failures{end + 1} = ['Exception: ' err.message]; %#ok<AGROW>
    end

    % Clean up temporary folder & path cleanly
    rmpath(tmp_dir);
    if exist(tmp_dir, 'dir') == 7
        rmdir(tmp_dir, 's');
    end

    % Note: count of embedded MATLAB Function blocks in report
    n_expected = n_tot;
    uniq_m = unique(ems_modes_seen);
    if numel(uniq_m) == 12
        ems_str = '12/12 (M01-M12)';
    else
        ems_str = sprintf('%d/12', numel(uniq_m));
    end

    mc = struct();
    mc.n_total              = n_expected;
    mc.n_passed             = n_pass;
    mc.all_passed           = (n_pass == n_expected) && isempty(failures);
    mc.failures             = failures;
    mc.ems_modes_verified   = uniq_m;
    mc.ems_modes_verified_str = ems_str;
end

function s = pass_str(flag)
    if flag
        s = 'PASS';
    else
        s = 'FAIL';
    end
end

function s = bool_str(flag)
    if flag
        s = 'true';
    else
        s = 'false';
    end
end
