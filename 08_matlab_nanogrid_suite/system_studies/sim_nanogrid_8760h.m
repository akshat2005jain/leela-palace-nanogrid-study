function res = sim_nanogrid_8760h(arch_cfg, data, params)
% SIM_NANOGRID_8760H Full 8,760-hour integrated Solar PV + Urban Wind VAWT +
% LiFePO4 BESS + Rooftop Swimming-Pool PHS + NDMC 11 kV Grid simulation engine.
%
% Usage:
%   res   = sim_nanogrid_8760h(arch_cfg, data, params)
%   suite = sim_nanogrid_8760h('benchmark_10', data, params)
%   mat   = sim_nanogrid_8760h('tou_priority_matrix', data, params)
%   abl   = sim_nanogrid_8760h('phs_ablation', data, params)
%
% Inputs:
%   arch_cfg - Struct (or suite mode string) with optional fields (DS3 defaults):
%       .name                - Architecture label
%       .pv_kWp              - Solar PV DC capacity [kWp] (default 240.0)
%       .wind_kW             - Urban Wind VAWT rated capacity [kW] (default 15.0)
%       .bess_kWh            - LiFePO4 BESS nominal energy [kWh] (default 400.0)
%       .bess_kW             - Bidirectional PCS rating [kW] (default 0.5*bess_kWh)
%       .phs_case            - 'none' | 'case1' | 'case2' | 'case3' | 'custom' (default 'case1')
%       .phs_custom          - Custom PHS parameter struct when phs_case == 'custom'
%       .dispatch_mode       - 'LF' | 'CC' | 'HPD' (default 'HPD')
%       .tou_mode            - 'CURRENT_TOU' | 'NO_TOU' | 'SHIFTED_TOU' (default 'CURRENT_TOU')
%       .storage_priority    - 'BESS_FIRST' | 'PHS_FIRST' | 'POWER_SPLIT' (default 'BESS_FIRST')
%       .enforce_phs_lockout - true/false: 06:00-21:59 IST pool amenity lockout (default true)
%       .tariff_scenario     - 'Base' | 'Conservative' | 'High_PPAC' (default 'Base')
%       .tariff_mult         - Tariff multiplier (default 1.0)
%       .fit_ratio           - Optional FiT/Normal-tariff ratio override (default NaN)
%       .load_mult           - Hourly hotel load multiplier (default 1.0)
%       .ghi_mult            - Hourly GHI multiplier (default 1.0)
%       .wind_mult           - Hourly wind speed multiplier (default 1.0)
%       .grid_ef             - Grid Scope 2 CO2 EF [tCO2/MWh] (default 0.727)
%       .outage_duration_hr  - June 22 14:00 IST outage duration [h] (default 0)
%       .fixed_cd_kva        - Optional fixed Contract Demand during outage (default NaN)
%       .run_outage_sim      - Compute Tier-1 autonomy & auxiliary outage check (default true)
%       .run_rainflow        - Run bess_aging_soh Rainflow/Miner aging (default true)
%       .exact_mod3_mode     - Exact Module 3 benchmark fidelity mode (default true)
%       .return_timeseries   - Store 8760x1 time-series struct res.ts (default true)
%       .is_second_life      - Base Paper P1 second-life BESS flag (default false)
%       .pv_unit_ac          - Optional precomputed 8760x1 PV AC kW/kWp vector
%       .wt_unit_ac          - Optional precomputed 8760x1 Wind AC kW/kW vector
%       .baseline_bill_inr   - Optional Grid-Only annual bill for SPP
%       .baseline_cf         - Optional Grid-Only 26x1 cash flow for DPP/IRR
%       .baseline_npc_inr    - Optional Grid-Only NPC for savings
%       .baseline_co2_t_yr   - Optional Grid-Only CO2 for abatement
%   data     - Struct from load_leela_data()
%   params   - Struct from extend_nanogrid_params()
%
% Subsystem Integration Contract:
%   Automatically calls sibling subsystem functions when on path:
%     - pv_hourly_8760(hourly, params, pv_kWp)
%     - wind_hourly_8760(hourly, params, wind_kW)
%     - phs_hourly_dispatch(P_req_kW, hour_of_day, state, params, opts)
%     - bess_aging_soh(soc_series, T_amb_C, params, opts)
%   with exact internal physics fallbacks if a sibling file is not present.
%
% Compatible with MATLAB R2022b+ and GNU Octave 10.3.0 (pure .m code).

    if nargin < 3 || isempty(params)
        params = extend_nanogrid_params(struct(), true);
    end
    if nargin < 2 || isempty(data)
        data = load_leela_data();
    end
    if nargin < 1 || isempty(arch_cfg)
        arch_cfg = struct();
    end

    % Dispatch suite modes cleanly if caller passes string or arch_cfg.suite_mode
    if ischar(arch_cfg)
        suite_mode = arch_cfg;
        arch_cfg = struct('suite_mode', suite_mode);
    elseif isstruct(arch_cfg) && isfield(arch_cfg, 'suite_mode') && ~isempty(arch_cfg.suite_mode)
        suite_mode = arch_cfg.suite_mode;
    else
        suite_mode = '';
    end

    if ~isempty(suite_mode)
        if strcmpi(suite_mode, 'benchmark_10')
            res = run_benchmark_10_suite(data, params);
            return;
        elseif strcmpi(suite_mode, 'tou_priority_matrix')
            res = run_tou_priority_matrix(arch_cfg, data, params);
            return;
        elseif strcmpi(suite_mode, 'phs_ablation')
            res = run_phs_ablation_suite(data, params);
            return;
        else
            error('sim_nanogrid_8760h:UnknownSuiteMode', 'Unknown suite_mode: %s', suite_mode);
        end
    end

    % ---------------------------------------------------------------------
    % 1. Normalize arch_cfg with Sensible DS3 Defaults
    % ---------------------------------------------------------------------
    cfg    = normalize_arch_cfg(arch_cfg, params);
    hourly = data.hourly;
    n_hr   = hourly.n_hours;

    % ---------------------------------------------------------------------
    % 2. Compute Solar PV & Urban Wind 8760h AC Generation Profiles
    % ---------------------------------------------------------------------
    if isfield(arch_cfg, 'pv_unit_ac') && ~isempty(arch_cfg.pv_unit_ac)
        pv_unit_ac = arch_cfg.pv_unit_ac(:);
        pv_ac      = cfg.pv_kWp * pv_unit_ac;
        pv_meta    = struct('source', 'precomputed');
    else
        [pv_ac, pv_unit_ac, pv_meta] = eval_pv_8760(hourly, params, cfg.pv_kWp, cfg.ghi_mult);
    end

    if isfield(arch_cfg, 'wt_unit_ac') && ~isempty(arch_cfg.wt_unit_ac)
        wt_unit_ac = arch_cfg.wt_unit_ac(:);
        wt_ac      = cfg.wind_kW * wt_unit_ac;
        wt_meta    = struct('source', 'precomputed');
    else
        [wt_ac, wt_unit_ac, wt_meta] = eval_wind_8760(hourly, params, cfg.wind_kW, cfg.wind_mult);
    end

    re_ac  = pv_ac + wt_ac;
    loads  = hourly.load_kW * cfg.load_mult;
    net0   = loads - re_ac;
    months = hourly.month;
    hours  = hourly.hour;

    % Effective ToD period vector (+1 Peak, 0 Normal, -1 Off-Peak)
    tod_eff = compute_effective_tod(hourly, cfg.tou_mode);

    % Effective tariff rates for charging cost tracking
    if isfield(params.econ.tariff_scenarios, cfg.tariff_scenario)
        sc = params.econ.tariff_scenarios.(cfg.tariff_scenario);
    else
        sc = params.econ.tariff_scenarios.Base;
    end
    rate_norm    = sc.normal_INR_kWh  * cfg.tariff_mult;
    rate_peak    = sc.peak_INR_kWh    * cfg.tariff_mult;
    rate_offpeak = sc.offpeak_INR_kWh * cfg.tariff_mult;
    rate_vec     = repmat(rate_norm, n_hr, 1);
    rate_vec(tod_eff ==  1) = rate_peak;
    rate_vec(tod_eff == -1) = rate_offpeak;

    % ---------------------------------------------------------------------
    % 3. Battery & Pool-PHS Physics Parameters
    % ---------------------------------------------------------------------
    bat_kwh      = cfg.bess_kWh;
    pcs_kw       = cfg.bess_kW;
    eta_bat_ch   = sqrt(params.bess.eta_dc_rte);
    eta_bat_dis  = sqrt(params.bess.eta_dc_rte);
    eta_pcs      = params.bess.eta_pcs;
    eta_ch_ac    = eta_pcs * eta_bat_ch;
    eta_dis_ac   = eta_pcs * eta_bat_dis;
    inv_eta_ch   = 1.0 / eta_ch_ac;
    inv_eta_dis  = 1.0 / eta_dis_ac;
    soc_min_frac = get_field_def(params.bess, 'SOC_min', params.bess.SOC_min_island);
    soc_min      = soc_min_frac * bat_kwh;
    soc_max      = params.bess.SOC_max * bat_kwh;
    soc_emerg    = min(soc_min, params.bess.SOC_min_emerg_mod3 * bat_kwh);

    phs_info = resolve_phs_info(cfg, params);
    has_phs  = phs_info.enabled;

    % Check whether real sibling phs_hourly_dispatch is available
    use_sibling_phs = has_phs && ~strcmpi(phs_info.case_name, 'custom') && ...
                      ~cfg.fast_inline_phs && (exist('phs_hourly_dispatch', 'file') == 2);

    % ---------------------------------------------------------------------
    % 4. HPD Peak-Shaving Cap Binary Search (Bit-Exact Fast Sparse Solver)
    % ---------------------------------------------------------------------
    p_cap       = max(net0);
    rem_need_dc = zeros(n_hr, 1);
    is_hpd      = strcmpi(cfg.dispatch_mode, 'HPD');
    is_cc       = strcmpi(cfg.dispatch_mode, 'CC');
    is_lf       = strcmpi(cfg.dispatch_mode, 'LF');

    if is_hpd && bat_kwh > 0.0 && pcs_kw > 0.0
        if isfield(arch_cfg, 'p_cap_override') && ~isempty(arch_cfg.p_cap_override) && isfinite(arch_cfg.p_cap_override)
            p_cap = arch_cfg.p_cap_override;
        else
            p_cap = solve_hpd_peak_cap(net0, pcs_kw, soc_min, soc_max, eta_ch_ac, eta_dis_ac);
        end
        need_mat = reshape(max(0.0, net0 - p_cap) * inv_eta_dis, 24, 365);
        csum_rev = flipud(cumsum(flipud(need_mat), 1));
        rem_mat  = [csum_rev(2:24, :); zeros(1, 365)];
        rem_need_dc = rem_mat(:);
    end

    % ---------------------------------------------------------------------
    % 5. Outage Window & Fast Vectorized / Lean 8,760h Dispatch
    % ---------------------------------------------------------------------
    outage_start = 172 * 24 + 15; % June 22, 14:00 IST (1-based)
    outage_end   = min(n_hr, outage_start + cfg.outage_duration_hr - 1);
    has_outage   = (cfg.outage_duration_hr > 0);
    crit_bus_kw  = params.grid.P_load_crit_kW * cfg.load_mult;
    nm_cap_kw    = params.econ.net_metering_cap_kW;

    need_soc_ts  = cfg.return_timeseries || (cfg.run_rainflow && bat_kwh > 0.0);

    if bat_kwh <= 0.0 && ~has_phs && ~has_outage
        % Exact vectorized fast path (zero storage, zero outage)
        load_served        = loads;
        surp               = max(0.0, -net0);
        grid_imp           = max(0.0,  net0);
        grid_exp           = min(surp, nm_cap_kw);
        excess_re          = max(0.0, surp - grid_exp);
        unmet_load         = zeros(n_hr, 1);
        unmet_crit         = zeros(n_hr, 1);
        bat_ch_ac_s        = zeros(n_hr, 1);
        bat_dis_ac_s       = zeros(n_hr, 1);
        phs_ch_ac_s        = zeros(n_hr, 1);
        phs_dis_ac_s       = zeros(n_hr, 1);
        soc_pct_s          = zeros(n_hr, 1);
        phs_soc_s          = zeros(n_hr, 1);
        thrpt_bat_dc       = 0.0;
        delta_bat_dc       = 0.0;
        delta_phs_grav     = 0.0;
        outage_crit_served = 0.0;
        outage_crit_total  = 0.0;
        outage_survived_hrs= 0;
        bat_ch_cost_inr    = 0.0;
        phs_ch_cost_inr    = 0.0;
        e_re_to_load       = sum(min(loads, re_ac));
        e_re_to_bat        = 0.0;
        e_re_to_phs        = 0.0;
    else
        % Initialize storage states (Jan 1, 00:00 IST)
        if is_lf
            soc_init     = soc_min;
            phs_init_soc = 0.0;
        else
            soc_init     = soc_max;
            phs_init_soc = 1.0;
        end
        soc              = soc_init;
        phs_grav_max     = phs_info.e_grav_kwh;
        phs_grav_init    = phs_init_soc * phs_grav_max;
        phs_grav         = phs_grav_init;
        phs_eta_ch       = phs_info.eta_ch;
        phs_eta_dis      = phs_info.eta_dis;
        inv_phs_eta_ch   = 0.0;
        inv_phs_eta_dis  = 0.0;
        if has_phs
            inv_phs_eta_ch  = 1.0 / phs_eta_ch;
            inv_phs_eta_dis = 1.0 / phs_eta_dis;
        end
        phs_p_pump       = phs_info.p_pump_kw;
        phs_p_turb       = phs_info.p_turb_kw;
        phs_refill_early = (phs_info.t_cycle_h > 2.0);
        enforce_lock     = cfg.enforce_phs_lockout;

        % Initialize sibling phs_hourly_dispatch state & cached hyd struct (avoids repeated Colebrook!)
        phs_state = struct();
        phs_opts  = struct('case_name', phs_info.case_name, ...
                           'enforce_lockout', enforce_lock, ...
                           'dt_hr', 1.0, ...
                           'init_soc', phs_init_soc);
        if use_sibling_phs
            if exist('phs_colebrook_hydraulics', 'file') == 2
                phs_opts.hyd = phs_colebrook_hydraulics(params, phs_info.case_name);
            end
            [~, phs_state, ~] = phs_hourly_dispatch(0.0, 0, [], params, phs_opts);
            phs_state.soc = phs_init_soc;
            if isfield(phs_state, 'V_upper_m3')
                phs_state.V_upper_m3 = phs_init_soc * phs_info.v_usable_m3;
            end
            if isfield(phs_state, 'E_stored_kWh')
                phs_state.E_stored_kWh = phs_init_soc * phs_info.e_out_el_kwh;
            end
            if isfield(phs_state, 'E_grav_kWh')
                phs_state.E_grav_kWh = phs_init_soc * phs_grav_max;
            end
        end

        use_exact_mod3_loop = cfg.exact_mod3_mode && ...
                              strcmpi(cfg.tou_mode, 'CURRENT_TOU') && ...
                              strcmpi(cfg.storage_priority, 'BESS_FIRST') && ...
                              enforce_lock;

        % Pre-allocate baseline arrays (only touch active hours in fast branch!)
        grid_imp     = max(0.0, net0);
        grid_exp     = zeros(n_hr, 1);
        excess_re    = zeros(n_hr, 1);
        unmet_load   = zeros(n_hr, 1);
        unmet_crit   = zeros(n_hr, 1);
        load_served  = loads;
        bat_ch_ac_s  = zeros(n_hr, 1);
        bat_dis_ac_s = zeros(n_hr, 1);
        phs_ch_ac_s  = zeros(n_hr, 1);
        phs_dis_ac_s = zeros(n_hr, 1);
        soc_pct_s    = zeros(n_hr, 1);
        phs_soc_s    = zeros(n_hr, 1);

        thrpt_bat_dc        = 0.0;
        outage_crit_served  = 0.0;
        outage_crit_total   = 0.0;
        outage_survived_hrs = 0;
        bat_ch_cost_inr     = 0.0;
        phs_ch_cost_inr     = 0.0;
        e_re_to_load        = sum(min(loads, re_ac));
        e_re_to_bat         = 0.0;
        e_re_to_phs         = 0.0;

        if use_exact_mod3_loop && ~has_outage && is_hpd
            % =============================================================
            % FAST LEAN EXACT MODULE 3 HPD LOOP (Bit-Identical to Mod 3!)
            % =============================================================
            is_sum_v   = (months >= 5) & (months <= 9);
            is_surp_v  = (net0 < 0.0);
            is_over_v  = (net0 > p_cap);
            is_pk_v    = is_sum_v & (tod_eff == 1);
            is_chg_v   = (is_sum_v & (tod_eff == -1)) | ((~is_sum_v) & (hours <= 7));
            is_need_v  = (rem_need_dc > 1e-6) & (tod_eff ~= 1);
            is_pdis_v  = has_phs & is_sum_v & ((hours == 22) | (hours == 23));
            if phs_refill_early
                is_pch_v = has_phs & ((hours == 3) | (hours == 4) | (hours == 5));
            else
                is_pch_v = has_phs & ((hours == 4) | (hours == 5));
            end

            % Fast path: track exact active hours (or all 8760 if soc_ts needed)
            if need_soc_ts
                t_list = (1:n_hr)';
            else
                t_list = find(is_surp_v | is_over_v | is_pk_v | is_chg_v | is_need_v | is_pdis_v | is_pch_v);
            end
            n_act = numel(t_list);
            has_bat = (bat_kwh > 0.0 && pcs_kw > 0.0);
            inv_bat_pct = 0.0;
            if bat_kwh > 0.0
                inv_bat_pct = 100.0 / bat_kwh;
            end
            inv_phs_pct = 0.0;
            if has_phs && phs_grav_max > 0.0
                inv_phs_pct = 100.0 / phs_grav_max;
            end

            for idx = 1:n_act
                t  = t_list(idx);
                nl = net0(t);
                if nl < 0.0
                    surp = -nl;
                    if has_bat && soc < soc_max - 1e-9
                        ch_ac = (soc_max - soc) * inv_eta_ch;
                        if ch_ac > pcs_kw; ch_ac = pcs_kw; end
                        if ch_ac > surp;   ch_ac = surp;   end
                        if ch_ac > 1e-9
                            dc_in = ch_ac * eta_ch_ac;
                            soc = soc + dc_in;
                            thrpt_bat_dc = thrpt_bat_dc + dc_in;
                            bat_ch_ac_s(t) = ch_ac;
                            e_re_to_bat = e_re_to_bat + ch_ac;
                            surp = surp - ch_ac;
                        end
                    end
                    if has_phs && surp > 1e-9 && phs_grav < phs_grav_max - 1e-9
                        if use_sibling_phs
                            phs_opts.enforce_lockout = false;
                            [P_net, phs_state, ~] = phs_hourly_dispatch(-surp, hours(t), phs_state, params, phs_opts);
                            ch_p = max(0.0, -P_net);
                            phs_grav = phs_state.E_grav_kWh;
                        else
                            ch_p = (phs_grav_max - phs_grav) * inv_phs_eta_ch;
                            if ch_p > phs_p_pump; ch_p = phs_p_pump; end
                            if ch_p > surp;       ch_p = surp;       end
                            if ch_p > 1e-9
                                phs_grav = phs_grav + ch_p * phs_eta_ch;
                            else
                                ch_p = 0.0;
                            end
                        end
                        if ch_p > 1e-9
                            phs_ch_ac_s(t) = ch_p;
                            e_re_to_phs = e_re_to_phs + ch_p;
                            surp = surp - ch_p;
                        end
                    end
                    if surp > nm_cap_kw
                        grid_exp(t)  = nm_cap_kw;
                        excess_re(t) = surp - nm_cap_kw;
                    else
                        grid_exp(t)  = surp;
                    end
                    grid_imp(t) = 0.0;
                else
                    rem = nl;
                    if has_bat
                        if is_over_v(t)
                            if soc > soc_min + 1e-9
                                dis_ac = (soc - soc_min) * eta_dis_ac;
                                d_req  = nl - p_cap;
                                if dis_ac > pcs_kw; dis_ac = pcs_kw; end
                                if dis_ac > d_req;  dis_ac = d_req;  end
                                if dis_ac > 1e-9
                                    dc_out = dis_ac * inv_eta_dis;
                                    soc = soc - dc_out;
                                    thrpt_bat_dc = thrpt_bat_dc + dc_out;
                                    bat_dis_ac_s(t) = dis_ac;
                                    rem = rem - dis_ac;
                                end
                            end
                        elseif is_pk_v(t)
                            avail_dc = soc - soc_min - rem_need_dc(t);
                            if avail_dc > 1e-9
                                dis_ac = avail_dc * eta_dis_ac;
                                if dis_ac > pcs_kw; dis_ac = pcs_kw; end
                                if dis_ac > rem;    dis_ac = rem;    end
                                if dis_ac > 1e-9
                                    dc_out = dis_ac * inv_eta_dis;
                                    soc = soc - dc_out;
                                    thrpt_bat_dc = thrpt_bat_dc + dc_out;
                                    bat_dis_ac_s(t) = dis_ac;
                                    rem = rem - dis_ac;
                                end
                            end
                        elseif soc < soc_max - 1e-9
                            ch_ac = 0.0;
                            if is_chg_v(t)
                                hr_cap = p_cap - rem;
                                if hr_cap > 0.0
                                    if hr_cap > pcs_kw; hr_cap = pcs_kw; end
                                    ch_ac = (soc_max - soc) * inv_eta_ch;
                                    if ch_ac > hr_cap; ch_ac = hr_cap; end
                                end
                            elseif is_need_v(t)
                                need_pk = soc_min + rem_need_dc(t) - soc;
                                if need_pk > 1e-6
                                    hr_cap = p_cap - rem;
                                    if hr_cap > 0.0
                                        if hr_cap > pcs_kw; hr_cap = pcs_kw; end
                                        ch_ac = need_pk * inv_eta_ch;
                                        if ch_ac > hr_cap; ch_ac = hr_cap; end
                                    end
                                end
                            end
                            if ch_ac > 1e-9
                                dc_in = ch_ac * eta_ch_ac;
                                soc = soc + dc_in;
                                thrpt_bat_dc = thrpt_bat_dc + dc_in;
                                bat_ch_ac_s(t) = ch_ac;
                                bat_ch_cost_inr = bat_ch_cost_inr + ch_ac * rate_vec(t);
                                rem = rem + ch_ac;
                            end
                        end
                    end

                    if has_phs
                        if is_pdis_v(t) && phs_grav > 1e-9
                            if use_sibling_phs
                                phs_opts.enforce_lockout = true;
                                [P_net, phs_state, ~] = phs_hourly_dispatch(rem, hours(t), phs_state, params, phs_opts);
                                dis_p = max(0.0, P_net);
                                phs_grav = phs_state.E_grav_kWh;
                            else
                                dis_p = phs_grav * phs_eta_dis;
                                if dis_p > phs_p_turb; dis_p = phs_p_turb; end
                                if dis_p > rem;        dis_p = rem;        end
                                if dis_p > 1e-9
                                    phs_grav = phs_grav - dis_p * inv_phs_eta_dis;
                                else
                                    dis_p = 0.0;
                                end
                            end
                            if dis_p > 1e-9
                                phs_dis_ac_s(t) = dis_p;
                                rem = rem - dis_p;
                            end
                        elseif is_pch_v(t) && phs_grav < phs_grav_max - 1e-9
                            if has_bat
                                req_p = p_cap - rem;
                                if req_p > phs_p_pump; req_p = phs_p_pump; end
                            else
                                req_p = phs_p_pump;
                            end
                            if req_p > 1e-9
                                if use_sibling_phs
                                    phs_opts.enforce_lockout = true;
                                    [P_net, phs_state, ~] = phs_hourly_dispatch(-req_p, hours(t), phs_state, params, phs_opts);
                                    ch_p = max(0.0, -P_net);
                                    phs_grav = phs_state.E_grav_kWh;
                                else
                                    ch_p = (phs_grav_max - phs_grav) * inv_phs_eta_ch;
                                    if ch_p > req_p; ch_p = req_p; end
                                    if ch_p > 1e-9
                                        phs_grav = phs_grav + ch_p * phs_eta_ch;
                                    else
                                        ch_p = 0.0;
                                    end
                                end
                                if ch_p > 1e-9
                                    phs_ch_ac_s(t) = ch_p;
                                    phs_ch_cost_inr = phs_ch_cost_inr + ch_p * rate_vec(t);
                                    rem = rem + ch_p;
                                end
                            end
                        end
                    end
                    grid_imp(t) = rem;
                end

                if need_soc_ts
                    soc_pct_s(t) = soc * inv_bat_pct;
                    phs_soc_s(t) = phs_grav * inv_phs_pct;
                end
            end

        else
            % =============================================================
            % GENERAL 8760h LOOP (LF / CC / Outage / Base Paper P4-P5 EMS)
            % =============================================================
            is_phs_first   = strcmpi(cfg.storage_priority, 'PHS_FIRST');
            is_power_split = strcmpi(cfg.storage_priority, 'POWER_SPLIT');
            is_no_tou      = strcmpi(cfg.tou_mode, 'NO_TOU');
            if is_power_split
                net0_smooth = movmean(net0, 3);
            else
                net0_smooth = net0;
            end
            has_bat     = (bat_kwh > 0.0 && pcs_kw > 0.0);
            inv_bat_pct = 0.0;
            if bat_kwh > 0.0
                inv_bat_pct = 100.0 / bat_kwh;
            end
            inv_phs_pct = 0.0;
            if has_phs && phs_grav_max > 0.0
                inv_phs_pct = 100.0 / phs_grav_max;
            end
            e_re_to_load = 0.0;

            for t = 1:n_hr
                hr     = hours(t);
                m      = months(t);
                tod_t  = tod_eff(t);
                load_t = loads(t);
                re_t   = re_ac(t);

                if has_outage && (t >= outage_start) && (t <= outage_end)
                    % ISLANDED GRID-OUTAGE OPERATION (EMS Mode M11)
                    crit_req = min(load_t, crit_bus_kw);
                    outage_crit_total = outage_crit_total + crit_req;
                    e_re_to_load = e_re_to_load + min(crit_req, re_t);
                    nl_crit = crit_req - re_t;

                    if nl_crit < 0.0
                        surp = -nl_crit;
                        if has_bat && soc < soc_max - 1e-9
                            ch_ac = min(surp, min(pcs_kw, (soc_max - soc) * inv_eta_ch));
                            if ch_ac > 1e-9
                                dc_in = ch_ac * eta_ch_ac;
                                soc = soc + dc_in;
                                thrpt_bat_dc = thrpt_bat_dc + dc_in;
                                bat_ch_ac_s(t) = ch_ac;
                                e_re_to_bat = e_re_to_bat + ch_ac;
                                surp = surp - ch_ac;
                            end
                        end
                        if has_phs && surp > 1e-9 && phs_grav < phs_grav_max - 1e-9
                            [ch_p, phs_grav, phs_state] = do_phs_ch( ...
                                surp, hr, phs_grav, phs_grav_max, phs_p_pump, phs_eta_ch, inv_phs_eta_ch, ...
                                false, use_sibling_phs, phs_state, params, phs_opts);
                            phs_ch_ac_s(t) = ch_p;
                            e_re_to_phs = e_re_to_phs + ch_p;
                            surp = surp - ch_p;
                        end
                        excess_re(t)   = surp;
                        grid_imp(t)    = 0.0;
                        load_served(t) = crit_req;
                        outage_crit_served  = outage_crit_served + crit_req;
                        outage_survived_hrs = outage_survived_hrs + 1;
                    else
                        rem = nl_crit;
                        if has_bat && soc > soc_emerg + 1e-9
                            dis_ac = min(rem, min(pcs_kw, (soc - soc_emerg) * eta_dis_ac));
                            if dis_ac > 1e-9
                                dc_out = dis_ac * inv_eta_dis;
                                soc = soc - dc_out;
                                thrpt_bat_dc = thrpt_bat_dc + dc_out;
                                bat_dis_ac_s(t) = dis_ac;
                                rem = rem - dis_ac;
                            end
                        end
                        if has_phs && rem > 1e-9 && phs_grav > 1e-9
                            [dis_p, phs_grav, phs_state] = do_phs_dis( ...
                                rem, hr, phs_grav, phs_p_turb, phs_eta_dis, inv_phs_eta_dis, ...
                                false, use_sibling_phs, phs_state, params, phs_opts);
                            phs_dis_ac_s(t) = dis_p;
                            rem = rem - dis_p;
                        end
                        if rem > 1e-6
                            unmet_crit(t) = rem;
                        else
                            outage_survived_hrs = outage_survived_hrs + 1;
                        end
                        served_now = crit_req - rem;
                        outage_crit_served = outage_crit_served + served_now;
                        load_served(t)     = served_now;
                        unmet_load(t)      = load_t - served_now;
                        grid_imp(t)        = 0.0;
                    end
                else
                    % NORMAL GRID-CONNECTED OPERATION
                    nl = net0(t);
                    e_re_to_load = e_re_to_load + min(load_t, re_t);

                    if nl < 0.0
                        surp = -nl;
                        if use_exact_mod3_loop || (~is_phs_first && ~is_power_split)
                            if has_bat && soc < soc_max - 1e-9
                                ch_ac = min(surp, min(pcs_kw, (soc_max - soc) * inv_eta_ch));
                                if ch_ac > 1e-9
                                    dc_in = ch_ac * eta_ch_ac;
                                    soc = soc + dc_in;
                                    thrpt_bat_dc = thrpt_bat_dc + dc_in;
                                    bat_ch_ac_s(t) = ch_ac;
                                    e_re_to_bat = e_re_to_bat + ch_ac;
                                    surp = surp - ch_ac;
                                end
                            end
                            if has_phs && surp > 1e-9 && phs_grav < phs_grav_max - 1e-9
                                lock_s = enforce_lock && ~use_exact_mod3_loop;
                                [ch_p, phs_grav, phs_state] = do_phs_ch( ...
                                    surp, hr, phs_grav, phs_grav_max, phs_p_pump, phs_eta_ch, inv_phs_eta_ch, ...
                                    lock_s, use_sibling_phs, phs_state, params, phs_opts);
                                phs_ch_ac_s(t) = ch_p;
                                e_re_to_phs = e_re_to_phs + ch_p;
                                surp = surp - ch_p;
                            end
                        elseif is_phs_first
                            if has_phs && surp > 1e-9 && phs_grav < phs_grav_max - 1e-9
                                [ch_p, phs_grav, phs_state] = do_phs_ch( ...
                                    surp, hr, phs_grav, phs_grav_max, phs_p_pump, phs_eta_ch, inv_phs_eta_ch, ...
                                    enforce_lock, use_sibling_phs, phs_state, params, phs_opts);
                                phs_ch_ac_s(t) = ch_p;
                                e_re_to_phs = e_re_to_phs + ch_p;
                                surp = surp - ch_p;
                            end
                            if has_bat && surp > 1e-9 && soc < soc_max - 1e-9
                                ch_ac = min(surp, min(pcs_kw, (soc_max - soc) * inv_eta_ch));
                                if ch_ac > 1e-9
                                    dc_in = ch_ac * eta_ch_ac;
                                    soc = soc + dc_in;
                                    thrpt_bat_dc = thrpt_bat_dc + dc_in;
                                    bat_ch_ac_s(t) = ch_ac;
                                    e_re_to_bat = e_re_to_bat + ch_ac;
                                    surp = surp - ch_ac;
                                end
                            end
                        else
                            base_surp = max(0.0, min(surp, -net0_smooth(t)));
                            if has_phs && base_surp > 1e-9 && phs_grav < phs_grav_max - 1e-9
                                [ch_p, phs_grav, phs_state] = do_phs_ch( ...
                                    base_surp, hr, phs_grav, phs_grav_max, phs_p_pump, phs_eta_ch, inv_phs_eta_ch, ...
                                    enforce_lock, use_sibling_phs, phs_state, params, phs_opts);
                                phs_ch_ac_s(t) = ch_p;
                                e_re_to_phs = e_re_to_phs + ch_p;
                                surp = surp - ch_p;
                            end
                            if has_bat && surp > 1e-9 && soc < soc_max - 1e-9
                                ch_ac = min(surp, min(pcs_kw, (soc_max - soc) * inv_eta_ch));
                                if ch_ac > 1e-9
                                    dc_in = ch_ac * eta_ch_ac;
                                    soc = soc + dc_in;
                                    thrpt_bat_dc = thrpt_bat_dc + dc_in;
                                    bat_ch_ac_s(t) = ch_ac;
                                    e_re_to_bat = e_re_to_bat + ch_ac;
                                    surp = surp - ch_ac;
                                end
                            end
                        end
                        grid_exp(t)  = min(surp, nm_cap_kw);
                        excess_re(t) = max(0.0, surp - grid_exp(t));
                        grid_imp(t)  = 0.0;
                    else
                        rem = nl;
                        is_summer = (m >= 5) && (m <= 9);

                        if use_exact_mod3_loop
                            if is_lf
                                if has_bat && soc > soc_min + 1e-9
                                    dis_ac = min(rem, min(pcs_kw, (soc - soc_min) * eta_dis_ac));
                                    if dis_ac > 1e-9
                                        dc_out = dis_ac * inv_eta_dis;
                                        soc = soc - dc_out;
                                        thrpt_bat_dc = thrpt_bat_dc + dc_out;
                                        bat_dis_ac_s(t) = dis_ac;
                                        rem = rem - dis_ac;
                                    end
                                end
                                if has_phs && phs_grav > 1e-9 && rem > 1e-9 && (hr >= 22 || hr < 6)
                                    [dis_p, phs_grav, phs_state] = do_phs_dis( ...
                                        rem, hr, phs_grav, phs_p_turb, phs_eta_dis, inv_phs_eta_dis, ...
                                        true, use_sibling_phs, phs_state, params, phs_opts);
                                    phs_dis_ac_s(t) = dis_p;
                                    rem = rem - dis_p;
                                end
                            elseif is_cc
                                if has_bat
                                    if (is_summer && tod_t == 1) || (~is_summer && (hr == 18 || hr == 19 || hr == 20))
                                        if soc > soc_min + 1e-9
                                            dis_ac = min(rem, min(pcs_kw, (soc - soc_min) * eta_dis_ac));
                                            if dis_ac > 1e-9
                                                dc_out = dis_ac * inv_eta_dis;
                                                soc = soc - dc_out;
                                                thrpt_bat_dc = thrpt_bat_dc + dc_out;
                                                bat_dis_ac_s(t) = dis_ac;
                                                rem = rem - dis_ac;
                                            end
                                        end
                                    elseif (is_summer && tod_t == -1) || (hr >= 1 && hr <= 5)
                                        if soc < soc_max - 1e-9
                                            ch_ac = min(pcs_kw, (soc_max - soc) * inv_eta_ch);
                                            if ch_ac > 1e-9
                                                dc_in = ch_ac * eta_ch_ac;
                                                soc = soc + dc_in;
                                                thrpt_bat_dc = thrpt_bat_dc + dc_in;
                                                bat_ch_ac_s(t) = ch_ac;
                                                bat_ch_cost_inr = bat_ch_cost_inr + ch_ac * rate_vec(t);
                                                rem = rem + ch_ac;
                                            end
                                        end
                                    end
                                end
                                if has_phs
                                    if (hr == 22 || hr == 23) && phs_grav > 1e-9
                                        [dis_p, phs_grav, phs_state] = do_phs_dis( ...
                                            rem, hr, phs_grav, phs_p_turb, phs_eta_dis, inv_phs_eta_dis, ...
                                            true, use_sibling_phs, phs_state, params, phs_opts);
                                        phs_dis_ac_s(t) = dis_p;
                                        rem = rem - dis_p;
                                    elseif (hr == 3 || hr == 4 || hr == 5) && phs_grav < phs_grav_max - 1e-9
                                        [ch_p, phs_grav, phs_state] = do_phs_ch( ...
                                            phs_p_pump, hr, phs_grav, phs_grav_max, phs_p_pump, phs_eta_ch, inv_phs_eta_ch, ...
                                            true, use_sibling_phs, phs_state, params, phs_opts);
                                        phs_ch_ac_s(t) = ch_p;
                                        phs_ch_cost_inr = phs_ch_cost_inr + ch_p * rate_vec(t);
                                        rem = rem + ch_p;
                                    end
                                end
                            else
                                % HPD during non-outage hours when outage_duration_hr > 0
                                if has_bat
                                    if nl > p_cap
                                        dis_ac = min(nl - p_cap, min(pcs_kw, (soc - soc_min) * eta_dis_ac));
                                        if dis_ac > 1e-9
                                            dc_out = dis_ac * inv_eta_dis;
                                            soc = soc - dc_out;
                                            thrpt_bat_dc = thrpt_bat_dc + dc_out;
                                            bat_dis_ac_s(t) = dis_ac;
                                            rem = rem - dis_ac;
                                        end
                                    elseif is_summer && tod_t == 1
                                        avail_dc = max(0.0, soc - soc_min - rem_need_dc(t));
                                        dis_ac = min(rem, min(pcs_kw, avail_dc * eta_dis_ac));
                                        if dis_ac > 1e-9
                                            dc_out = dis_ac * inv_eta_dis;
                                            soc = soc - dc_out;
                                            thrpt_bat_dc = thrpt_bat_dc + dc_out;
                                            bat_dis_ac_s(t) = dis_ac;
                                            rem = rem - dis_ac;
                                        end
                                    else
                                        need_pk = max(0.0, soc_min + rem_need_dc(t) - soc);
                                        if (is_summer && tod_t == -1) || (~is_summer && hr <= 7)
                                            hr_cap = min(pcs_kw, max(0.0, p_cap - rem));
                                            ch_ac  = min(hr_cap, (soc_max - soc) * inv_eta_ch);
                                        elseif need_pk > 1e-6 && tod_t ~= 1
                                            hr_cap = min(pcs_kw, max(0.0, p_cap - rem));
                                            ch_ac  = min(hr_cap, need_pk * inv_eta_ch);
                                        else
                                            ch_ac = 0.0;
                                        end
                                        if ch_ac > 1e-9
                                            dc_in = ch_ac * eta_ch_ac;
                                            soc = soc + dc_in;
                                            thrpt_bat_dc = thrpt_bat_dc + dc_in;
                                            bat_ch_ac_s(t) = ch_ac;
                                            bat_ch_cost_inr = bat_ch_cost_inr + ch_ac * rate_vec(t);
                                            rem = rem + ch_ac;
                                        end
                                    end
                                end
                                if has_phs
                                    is_ref_h = (hr == 4 || hr == 5) || (phs_refill_early && hr == 3);
                                    if is_summer && (hr == 22 || hr == 23) && phs_grav > 1e-9
                                        [dis_p, phs_grav, phs_state] = do_phs_dis( ...
                                            rem, hr, phs_grav, phs_p_turb, phs_eta_dis, inv_phs_eta_dis, ...
                                            true, use_sibling_phs, phs_state, params, phs_opts);
                                        phs_dis_ac_s(t) = dis_p;
                                        rem = rem - dis_p;
                                    elseif is_ref_h && phs_grav < phs_grav_max - 1e-9
                                        if has_bat
                                            req_p = min(phs_p_pump, max(0.0, p_cap - rem));
                                        else
                                            req_p = phs_p_pump;
                                        end
                                        if req_p > 1e-9
                                            [ch_p, phs_grav, phs_state] = do_phs_ch( ...
                                                req_p, hr, phs_grav, phs_grav_max, phs_p_pump, phs_eta_ch, inv_phs_eta_ch, ...
                                                true, use_sibling_phs, phs_state, params, phs_opts);
                                            phs_ch_ac_s(t) = ch_p;
                                            phs_ch_cost_inr = phs_ch_cost_inr + ch_p * rate_vec(t);
                                            rem = rem + ch_p;
                                        end
                                    end
                                end
                            end
                        else
                            % GENERALIZED BASE PAPER P4 / P5 EMS (NO_TOU / CURRENT_TOU / SHIFTED_TOU x Priorities x Lockout)
                            phs_ok = (~enforce_lock) || (hr >= 22 || hr < 6);
                            if is_no_tou
                                if is_hpd && has_bat
                                    if nl > p_cap
                                        if is_phs_first && has_phs && phs_ok && phs_grav > 1e-9
                                            [dis_p, phs_grav, phs_state] = do_phs_dis( ...
                                                nl - p_cap, hr, phs_grav, phs_p_turb, phs_eta_dis, inv_phs_eta_dis, ...
                                                enforce_lock, use_sibling_phs, phs_state, params, phs_opts);
                                            phs_dis_ac_s(t) = dis_p;
                                            rem = rem - dis_p;
                                        end
                                        need_sh = max(0.0, rem - p_cap);
                                        dis_ac = min(need_sh, min(pcs_kw, (soc - soc_min) * eta_dis_ac));
                                        if dis_ac > 1e-9
                                            dc_out = dis_ac * inv_eta_dis;
                                            soc = soc - dc_out;
                                            thrpt_bat_dc = thrpt_bat_dc + dc_out;
                                            bat_dis_ac_s(t) = dis_ac;
                                            rem = rem - dis_ac;
                                        end
                                    else
                                        need_pk = max(0.0, soc_min + rem_need_dc(t) - soc);
                                        if (hr <= 6 || need_pk > 1e-6) && soc < soc_max - 1e-9
                                            hr_cap = min(pcs_kw, max(0.0, p_cap - rem));
                                            ch_ac  = min(hr_cap, (soc_max - soc) * inv_eta_ch);
                                            if ch_ac > 1e-9
                                                dc_in = ch_ac * eta_ch_ac;
                                                soc = soc + dc_in;
                                                thrpt_bat_dc = thrpt_bat_dc + dc_in;
                                                bat_ch_ac_s(t) = ch_ac;
                                                bat_ch_cost_inr = bat_ch_cost_inr + ch_ac * rate_vec(t);
                                                rem = rem + ch_ac;
                                            end
                                        end
                                        if has_phs && phs_ok && (hr >= 3 && hr <= 5) && phs_grav < phs_grav_max - 1e-9
                                            req_p = min(phs_p_pump, max(0.0, p_cap - rem));
                                            [ch_p, phs_grav, phs_state] = do_phs_ch( ...
                                                req_p, hr, phs_grav, phs_grav_max, phs_p_pump, phs_eta_ch, inv_phs_eta_ch, ...
                                                enforce_lock, use_sibling_phs, phs_state, params, phs_opts);
                                            phs_ch_ac_s(t) = ch_p;
                                            phs_ch_cost_inr = phs_ch_cost_inr + ch_p * rate_vec(t);
                                            rem = rem + ch_p;
                                        end
                                    end
                                end
                            else
                                is_peak_dis = (tod_t == 1);
                                is_off_chg  = (tod_t == -1) || (~is_summer && hr <= 6);
                                if nl > p_cap && is_hpd
                                    shave_req = nl - p_cap;
                                    if (is_phs_first || is_power_split) && has_phs && phs_ok && phs_grav > 1e-9
                                        [dis_p, phs_grav, phs_state] = do_phs_dis( ...
                                            shave_req, hr, phs_grav, phs_p_turb, phs_eta_dis, inv_phs_eta_dis, ...
                                            enforce_lock, use_sibling_phs, phs_state, params, phs_opts);
                                        phs_dis_ac_s(t) = dis_p;
                                        rem = rem - dis_p;
                                        shave_req = max(0.0, shave_req - dis_p);
                                    end
                                    if has_bat && shave_req > 1e-9 && soc > soc_min + 1e-9
                                        dis_ac = min(shave_req, min(pcs_kw, (soc - soc_min) * eta_dis_ac));
                                        if dis_ac > 1e-9
                                            dc_out = dis_ac * inv_eta_dis;
                                            soc = soc - dc_out;
                                            thrpt_bat_dc = thrpt_bat_dc + dc_out;
                                            bat_dis_ac_s(t) = dis_ac;
                                            rem = rem - dis_ac;
                                        end
                                    end
                                elseif is_peak_dis
                                    if is_phs_first || is_power_split
                                        if has_phs && phs_ok && phs_grav > 1e-9
                                            p_req_d = rem;
                                            if is_power_split
                                                p_req_d = min(rem, max(0.0, net0_smooth(t)));
                                            end
                                            [dis_p, phs_grav, phs_state] = do_phs_dis( ...
                                                p_req_d, hr, phs_grav, phs_p_turb, phs_eta_dis, inv_phs_eta_dis, ...
                                                enforce_lock, use_sibling_phs, phs_state, params, phs_opts);
                                            phs_dis_ac_s(t) = dis_p;
                                            rem = rem - dis_p;
                                        end
                                        if has_bat && rem > 1e-9
                                            avail_dc = max(0.0, soc - soc_min - rem_need_dc(t));
                                            dis_ac = min(rem, min(pcs_kw, avail_dc * eta_dis_ac));
                                            if dis_ac > 1e-9
                                                dc_out = dis_ac * inv_eta_dis;
                                                soc = soc - dc_out;
                                                thrpt_bat_dc = thrpt_bat_dc + dc_out;
                                                bat_dis_ac_s(t) = dis_ac;
                                                rem = rem - dis_ac;
                                            end
                                        end
                                    else
                                        if has_bat
                                            avail_dc = max(0.0, soc - soc_min - rem_need_dc(t));
                                            dis_ac = min(rem, min(pcs_kw, avail_dc * eta_dis_ac));
                                            if dis_ac > 1e-9
                                                dc_out = dis_ac * inv_eta_dis;
                                                soc = soc - dc_out;
                                                thrpt_bat_dc = thrpt_bat_dc + dc_out;
                                                bat_dis_ac_s(t) = dis_ac;
                                                rem = rem - dis_ac;
                                            end
                                        end
                                        if has_phs && phs_ok && phs_grav > 1e-9 && rem > 1e-9
                                            [dis_p, phs_grav, phs_state] = do_phs_dis( ...
                                                rem, hr, phs_grav, phs_p_turb, phs_eta_dis, inv_phs_eta_dis, ...
                                                enforce_lock, use_sibling_phs, phs_state, params, phs_opts);
                                            phs_dis_ac_s(t) = dis_p;
                                            rem = rem - dis_p;
                                        end
                                    end
                                elseif is_off_chg
                                    if has_bat && soc < soc_max - 1e-9
                                        hr_cap = min(pcs_kw, max(0.0, p_cap - rem));
                                        ch_ac  = min(hr_cap, (soc_max - soc) * inv_eta_ch);
                                        if ch_ac > 1e-9
                                            dc_in = ch_ac * eta_ch_ac;
                                            soc = soc + dc_in;
                                            thrpt_bat_dc = thrpt_bat_dc + dc_in;
                                            bat_ch_ac_s(t) = ch_ac;
                                            bat_ch_cost_inr = bat_ch_cost_inr + ch_ac * rate_vec(t);
                                            rem = rem + ch_ac;
                                        end
                                    end
                                    if has_phs && phs_ok && phs_grav < phs_grav_max - 1e-9
                                        req_p = min(phs_p_pump, max(0.0, p_cap - rem));
                                        if req_p > 1e-9
                                            [ch_p, phs_grav, phs_state] = do_phs_ch( ...
                                                req_p, hr, phs_grav, phs_grav_max, phs_p_pump, phs_eta_ch, inv_phs_eta_ch, ...
                                                enforce_lock, use_sibling_phs, phs_state, params, phs_opts);
                                            phs_ch_ac_s(t) = ch_p;
                                            phs_ch_cost_inr = phs_ch_cost_inr + ch_p * rate_vec(t);
                                            rem = rem + ch_p;
                                        end
                                    end
                                else
                                    if has_bat && is_hpd
                                        need_pk = max(0.0, soc_min + rem_need_dc(t) - soc);
                                        if need_pk > 1e-6
                                            hr_cap = min(pcs_kw, max(0.0, p_cap - rem));
                                            ch_ac  = min(hr_cap, need_pk * inv_eta_ch);
                                            if ch_ac > 1e-9
                                                dc_in = ch_ac * eta_ch_ac;
                                                soc = soc + dc_in;
                                                thrpt_bat_dc = thrpt_bat_dc + dc_in;
                                                bat_ch_ac_s(t) = ch_ac;
                                                bat_ch_cost_inr = bat_ch_cost_inr + ch_ac * rate_vec(t);
                                                rem = rem + ch_ac;
                                            end
                                        end
                                    end
                                    % When amenity lockout is OFF, allow PHS daytime refill between afternoon & night peaks
                                    if ~enforce_lock && has_phs && is_summer && ((hr >= 10 && hr <= 13) || (hr >= 17 && hr <= 21)) && phs_grav < phs_grav_max - 1e-9
                                        req_p = min(phs_p_pump, max(0.0, p_cap - rem));
                                        if req_p > 1e-9
                                            [ch_p, phs_grav, phs_state] = do_phs_ch( ...
                                                req_p, hr, phs_grav, phs_grav_max, phs_p_pump, phs_eta_ch, inv_phs_eta_ch, ...
                                                false, use_sibling_phs, phs_state, params, phs_opts);
                                            phs_ch_ac_s(t) = ch_p;
                                            phs_ch_cost_inr = phs_ch_cost_inr + ch_p * rate_vec(t);
                                            rem = rem + ch_p;
                                        end
                                    end
                                end
                            end
                        end
                        grid_imp(t) = rem;
                    end
                end

                if need_soc_ts
                    soc_pct_s(t) = soc * inv_bat_pct;
                    phs_soc_s(t) = phs_grav * inv_phs_pct;
                end
            end
        end

        delta_bat_dc   = soc - soc_init;
        delta_phs_grav = phs_grav - phs_grav_init;
    end

    % ---------------------------------------------------------------------
    % 6. Strict Energy Balance Check & Annual/Monthly Aggregations
    % ---------------------------------------------------------------------
    e_load_tot    = sum(loads);
    e_load_served = sum(load_served);
    e_pv_tot      = sum(pv_ac);
    e_wt_tot      = sum(wt_ac);
    e_re_tot      = e_pv_tot + e_wt_tot;
    e_grid_imp    = sum(grid_imp);
    e_grid_exp    = sum(grid_exp);
    e_excess      = sum(excess_re);
    e_unmet       = sum(unmet_load);
    e_unmet_crit  = sum(unmet_crit);
    bat_ch_tot    = sum(bat_ch_ac_s);
    bat_dis_tot   = sum(bat_dis_ac_s);
    bat_loss_ac   = bat_ch_tot - bat_dis_tot;
    phs_ch_tot    = sum(phs_ch_ac_s);
    phs_dis_tot   = sum(phs_dis_ac_s);
    phs_loss_ac   = phs_ch_tot - phs_dis_tot;

    ann_lhs = e_re_tot + e_grid_imp;
    ann_rhs = e_load_served + e_grid_exp + e_excess + bat_loss_ac + phs_loss_ac;
    energy_balance_err_kwh = abs(ann_lhs - ann_rhs);

    if has_phs && phs_info.e_out_el_kwh > 1e-9
        phs_cycles = phs_dis_tot / phs_info.e_out_el_kwh;
    else
        phs_cycles = 0.0;
    end

    % Monthly aggregates (12x1 vectorized)
    m_peak_kw     = zeros(12, 1);
    m_imp_norm    = zeros(12, 1);
    m_imp_peak    = zeros(12, 1);
    m_imp_offpeak = zeros(12, 1);
    m_exp_kwh     = zeros(12, 1);
    m_pv_kwh      = zeros(12, 1);
    m_wt_kwh      = zeros(12, 1);
    m_load_kwh    = zeros(12, 1);
    m_phs_dis_kwh = zeros(12, 1);
    for mm = 1:12
        idx = (months == mm);
        m_peak_kw(mm)     = max(grid_imp(idx));
        m_imp_peak(mm)    = sum(grid_imp(idx & (tod_eff ==  1)));
        m_imp_offpeak(mm) = sum(grid_imp(idx & (tod_eff == -1)));
        m_imp_norm(mm)    = sum(grid_imp(idx & (tod_eff ==  0)));
        m_exp_kwh(mm)     = sum(grid_exp(idx));
        m_pv_kwh(mm)      = sum(pv_ac(idx));
        m_wt_kwh(mm)      = sum(wt_ac(idx));
        m_load_kwh(mm)    = sum(loads(idx));
        m_phs_dis_kwh(mm) = sum(phs_dis_ac_s(idx));
    end

    g_day_max = max(reshape(grid_imp, 24, 365), [], 1);
    l_day_max = max(reshape(loads,    24, 365), [], 1);
    daily_peak_ratio_mean = mean(g_day_max ./ max(1.0, l_day_max));
    grid_net_std_kW       = std(grid_imp - grid_exp);

    % ---------------------------------------------------------------------
    % 7. Optional BESS Rainflow/Miner Aging via Sibling bess_aging_soh
    % ---------------------------------------------------------------------
    bess_aging = struct();
    if cfg.run_rainflow && bat_kwh > 0.0
        aging_opts = struct('is_second_life', cfg.is_second_life, ...
                            'years', params.econ.project_life_yr, ...
                            'E_nom_kWh', bat_kwh);
        if exist('bess_aging_soh', 'file') == 2
            bess_aging = bess_aging_soh(soc_pct_s / 100.0, hourly.T_amb_C, params, aging_opts);
            bess_aging.source = 'bess_aging_soh';
        else
            bess_aging = fallback_bess_aging(soc_pct_s / 100.0, hourly.T_amb_C, ...
                                             0.5 * thrpt_bat_dc, bat_kwh, params, aging_opts);
            bess_aging.source = 'fallback_rainflow';
        end
    end

    % ---------------------------------------------------------------------
    % 8. Build Result Struct & Evaluate econ_lca_metrics
    % ---------------------------------------------------------------------
    res = struct();
    res.name               = cfg.name;
    res.cfg                = cfg;
    res.strategy           = cfg.dispatch_mode;
    res.tou_mode           = cfg.tou_mode;
    res.storage_priority   = cfg.storage_priority;
    res.pv_kw              = cfg.pv_kWp;
    res.wt_kw              = cfg.wind_kW;
    res.bat_kwh            = bat_kwh;
    res.pcs_kw             = pcs_kw;
    res.phs_info           = phs_info;
    res.phs_usable_kwh     = phs_info.e_out_el_kwh;
    res.phs_grav_kwh       = phs_info.e_grav_kwh;
    res.phs_pump_kw        = phs_info.p_pump_kw;
    res.phs_turb_kw        = phs_info.p_turb_kw;
    res.phs_rte_pct        = phs_info.eta_rte * 100.0;
    res.used_sibling_phs   = use_sibling_phs;
    res.pv_meta            = pv_meta;
    res.wt_meta            = wt_meta;

    res.e_load_kwh         = e_load_tot;
    res.e_load_served_kwh  = e_load_served;
    res.e_pv_kwh           = e_pv_tot;
    res.e_wt_kwh           = e_wt_tot;
    res.e_re_kwh           = e_re_tot;
    res.e_re_to_load_kwh   = e_re_to_load;
    res.e_re_to_bat_kwh    = e_re_to_bat;
    res.e_re_to_phs_kwh    = e_re_to_phs;
    res.e_grid_imp_kwh     = e_grid_imp;
    res.e_grid_exp_kwh     = e_grid_exp;
    res.e_excess_kwh       = e_excess;
    res.e_unmet_kwh        = e_unmet;
    res.e_unmet_crit_kwh   = e_unmet_crit;
    res.outage_crit_total_kwh  = outage_crit_total;
    res.outage_crit_served_kwh = outage_crit_served;
    res.outage_survived_hrs    = outage_survived_hrs;

    res.e_bat_ch_ac_kwh    = bat_ch_tot;
    res.e_bat_dis_ac_kwh   = bat_dis_tot;
    res.e_bat_loss_ac_kwh  = bat_loss_ac;
    res.e_bat_thrpt_dc_kwh = 0.5 * thrpt_bat_dc;
    res.bat_ch_cost_inr    = bat_ch_cost_inr;
    res.e_phs_ch_ac_kwh    = phs_ch_tot;
    res.e_phs_dis_ac_kwh   = phs_dis_tot;
    res.e_phs_loss_ac_kwh  = phs_loss_ac;
    res.phs_cycles_yr      = phs_cycles;
    res.phs_ch_cost_inr    = phs_ch_cost_inr;
    res.delta_bat_dc_kwh   = delta_bat_dc;
    res.delta_phs_grav_kwh = delta_phs_grav;
    res.energy_balance_err_kwh = energy_balance_err_kwh;

    res.peak_grid_kw       = max(grid_imp);
    res.p_cap_kw           = p_cap;
    res.grid_net_std_kW    = grid_net_std_kW;
    res.daily_peak_ratio_mean = daily_peak_ratio_mean;
    res.monthly = struct( ...
        'peak_kw',         m_peak_kw, ...
        'imp_norm_kwh',    m_imp_norm, ...
        'imp_peak_kwh',    m_imp_peak, ...
        'imp_offpeak_kwh', m_imp_offpeak, ...
        'exp_kwh',         m_exp_kwh, ...
        'pv_kwh',          m_pv_kwh, ...
        'wt_kwh',          m_wt_kwh, ...
        'load_kwh',        m_load_kwh, ...
        'phs_dis_kwh',     m_phs_dis_kwh ...
    );
    res.bess_aging = bess_aging;

    if cfg.return_timeseries
        res.ts = struct( ...
            'load_kW',       loads, ...
            'load_served_kW',load_served, ...
            'pv_ac_kW',      pv_ac, ...
            'wt_ac_kW',      wt_ac, ...
            're_ac_kW',      re_ac, ...
            'grid_imp_kW',   grid_imp, ...
            'grid_exp_kW',   grid_exp, ...
            'excess_kW',     excess_re, ...
            'unmet_kW',      unmet_load, ...
            'unmet_crit_kW', unmet_crit, ...
            'bat_ch_ac_kW',  bat_ch_ac_s, ...
            'bat_dis_ac_kW', bat_dis_ac_s, ...
            'phs_ch_ac_kW',  phs_ch_ac_s, ...
            'phs_dis_ac_kW', phs_dis_ac_s, ...
            'soc_pct',       soc_pct_s, ...
            'phs_soc_pct',   phs_soc_s, ...
            'tod_code',      tod_eff ...
        );
    end

    metrics = econ_lca_metrics(res, cfg, data, params);
    res.metrics = metrics;

    res.contract_demand_kva = metrics.billing.contract_demand_kva;
    res.ann_bill_inr        = metrics.billing.ann_bill_inr;
    res.ann_bill_usd        = metrics.billing.ann_bill_usd;
    res.capex_inr           = metrics.econ.capex_inr;
    res.pv_rep_inr          = metrics.econ.pv_rep_inr;
    res.om_ann_inr          = metrics.econ.om_ann_inr;
    res.pv_om_inr           = metrics.econ.pv_om_inr;
    res.pv_salv_inr         = metrics.econ.pv_salv_inr;
    res.npc_inr             = metrics.econ.npc_inr;
    res.npc_usd             = metrics.econ.npc_usd;
    res.lcoe_inr            = metrics.econ.lcoe_inr;
    res.lcoe_usd            = metrics.econ.lcoe_usd;
    res.lcohess_inr         = metrics.econ.lcohess_inr;
    res.simple_payback_yr   = metrics.econ.simple_payback_yr;
    res.disc_payback_yr     = metrics.econ.disc_payback_yr;
    res.irr_real_pct        = metrics.econ.irr_real_pct;
    res.bat_life_eff_yr     = metrics.econ.bat_life_eff_yr;
    res.tot_converter_kw    = metrics.econ.tot_converter_kw;
    res.sys_cf              = metrics.econ.sys_cf;
    res.rf_homer_pct        = metrics.tech.rf_homer_pct;
    res.gross_re_share_pct  = metrics.tech.gross_re_share_pct;
    res.grid_dep_pct        = metrics.tech.grid_dep_pct;
    res.scr_pct             = metrics.tech.scr_pct;
    res.lcr_pct             = metrics.tech.lcr_pct;
    res.lmf_pct             = metrics.tech.lmf_pct;
    res.lpsp                = metrics.tech.lpsp;
    res.co2_gross_t_yr      = metrics.tech.co2_gross_t_yr;
    res.tier1_autonomy_hr   = metrics.tech.tier1_autonomy_hr;

    if cfg.run_outage_sim && ~has_outage
        res.outage_check = calc_aux_outage_check(pv_ac, wt_ac, bat_kwh, pcs_kw, ...
                                                 phs_info, params, cfg.load_mult);
    end
end

% =========================================================================
% SUITE RUNNERS
% =========================================================================

function suite = run_benchmark_10_suite(data, params)
    [~, pv_u, pv_m] = eval_pv_8760(data.hourly, params, 240.0, 1.0);
    [~, wt_u, wt_m] = eval_wind_8760(data.hourly, params, 15.0, 1.0);

    base_cfg = struct('name', 'Grid-Only Baseline', 'pv_kWp', 0.0, 'wind_kW', 0.0, ...
                      'bess_kWh', 0.0, 'bess_kW', 0.0, 'phs_case', 'none', ...
                      'dispatch_mode', 'LF', 'run_outage_sim', false, 'run_rainflow', false, ...
                      'return_timeseries', false, 'pv_unit_ac', pv_u, 'wt_unit_ac', wt_u);
    r_base = sim_nanogrid_8760h(base_cfg, data, params);

    specs = { ...
        'Grid_Only',   'Grid-Only Baseline',                0.0,  0.0,   0.0,   0.0, 'none',  'LF'; ...
        'PV_Only',     'PV-Only (Unconstrained Opt)',     240.0,  0.0,   0.0,   0.0, 'none',  'HPD'; ...
        'DS1_HPD',     'DS1 (HPD - Recommended)',         240.0,  0.0, 400.0, 200.0, 'none',  'HPD'; ...
        'DS1_LF',      'DS1 (LF - HOMER Default)',        240.0,  0.0, 400.0, 200.0, 'none',  'LF'; ...
        'DS1_CC',      'DS1 (CC - Daily Cycling)',        240.0,  0.0, 400.0, 200.0, 'none',  'CC'; ...
        'DS2_HPD',     'DS2 (HPD - Conditional Wind)',    240.0, 15.0, 400.0, 200.0, 'none',  'HPD'; ...
        'DS3_HPD',     'DS3 (HPD - Locked Pool-PHS)',     240.0, 15.0, 400.0, 200.0, 'case1', 'HPD'; ...
        'DS3_LF',      'DS3 (LF - HOMER Default)',        240.0, 15.0, 400.0, 200.0, 'case1', 'LF'; ...
        'DS3_CC',      'DS3 (CC - Daily Cycling)',        240.0, 15.0, 400.0, 200.0, 'case1', 'CC'; ...
        'DS3_Ext_HPD', 'DS3-Ext (HPD - 500m3 Multi-Tank)',240.0, 15.0, 400.0, 200.0, 'case3', 'HPD' ...
    };

    n_cases = size(specs, 1);
    cases   = struct();
    rows    = cell(n_cases, 1);

    bds = data.bench_ds;
    err_npc_pct  = zeros(n_cases, 1);
    err_lcoe_pct = zeros(n_cases, 1);
    err_imp_pct  = zeros(n_cases, 1);
    err_peak_pct = zeros(n_cases, 1);
    err_co2_pct  = zeros(n_cases, 1);
    err_irr_abs  = zeros(n_cases, 1);
    err_spp_abs  = zeros(n_cases, 1);
    err_aut_abs  = zeros(n_cases, 1);

    for k = 1:n_cases
        key = specs{k, 1};
        if k == 1
            rk = r_base;
        else
            cfg_k = struct( ...
                'name',              specs{k, 2}, ...
                'pv_kWp',            specs{k, 3}, ...
                'wind_kW',           specs{k, 4}, ...
                'bess_kWh',          specs{k, 5}, ...
                'bess_kW',           specs{k, 6}, ...
                'phs_case',          specs{k, 7}, ...
                'dispatch_mode',     specs{k, 8}, ...
                'run_outage_sim',    true, ...
                'run_rainflow',      strcmp(key, 'DS3_HPD') || strcmp(key, 'DS1_HPD'), ...
                'return_timeseries', strcmp(key, 'DS3_HPD'), ...
                'pv_unit_ac',        pv_u, ...
                'wt_unit_ac',        wt_u, ...
                'baseline_bill_inr', r_base.ann_bill_inr, ...
                'baseline_cf',       r_base.sys_cf, ...
                'baseline_npc_inr',  r_base.npc_inr, ...
                'baseline_co2_t_yr', r_base.co2_gross_t_yr, ...
                'baseline_grid_imp_kwh', r_base.e_grid_imp_kwh, ...
                'baseline_peak_kw',  r_base.peak_grid_kw ...
            );
            rk = sim_nanogrid_8760h(cfg_k, data, params);
        end
        cases.(key) = rk;
        rows{k}     = rk;

        ref = bds.by_key.(key);
        err_npc_pct(k)  = 100.0 * abs(rk.npc_inr - ref.NPC_INR) / max(1.0, abs(ref.NPC_INR));
        err_lcoe_pct(k) = 100.0 * abs(rk.lcoe_inr - ref.LCOE_INR_kWh) / max(1e-6, abs(ref.LCOE_INR_kWh));
        err_imp_pct(k)  = 100.0 * abs(rk.e_grid_imp_kwh - ref.Grid_Import_kWh) / max(1.0, abs(ref.Grid_Import_kWh));
        err_peak_pct(k) = 100.0 * abs(rk.peak_grid_kw - ref.Peak_Grid_Demand_kW) / max(1.0, abs(ref.Peak_Grid_Demand_kW));
        err_co2_pct(k)  = 100.0 * abs(rk.co2_gross_t_yr - ref.CO2_Emissions_Gross_tCO2_yr) / max(1.0, abs(ref.CO2_Emissions_Gross_tCO2_yr));
        if isfinite(ref.Real_IRR_pct)
            err_irr_abs(k) = abs(rk.irr_real_pct - ref.Real_IRR_pct);
        end
        if isfinite(ref.Simple_Payback_yr)
            err_spp_abs(k) = abs(rk.simple_payback_yr - ref.Simple_Payback_yr);
        end
        err_aut_abs(k) = abs(rk.tier1_autonomy_hr - ref.Tier1_185kW_Autonomy_hr);
    end

    suite = struct();
    suite.keys    = specs(:, 1);
    suite.names   = specs(:, 2);
    suite.cases   = cases;
    suite.rows    = rows;
    suite.pv_meta = pv_m;
    suite.wt_meta = wt_m;
    suite.verify  = struct( ...
        'err_npc_pct',      err_npc_pct, ...
        'err_lcoe_pct',     err_lcoe_pct, ...
        'err_imp_pct',      err_imp_pct, ...
        'err_peak_pct',     err_peak_pct, ...
        'err_co2_pct',      err_co2_pct, ...
        'err_irr_abs_pp',   err_irr_abs, ...
        'err_spp_abs_yr',   err_spp_abs, ...
        'err_aut_abs_hr',   err_aut_abs, ...
        'max_err_npc_pct',  max(err_npc_pct), ...
        'max_err_lcoe_pct', max(err_lcoe_pct), ...
        'max_err_imp_pct',  max(err_imp_pct), ...
        'max_err_peak_pct', max(err_peak_pct), ...
        'max_err_co2_pct',  max(err_co2_pct), ...
        'all_within_0p05pct', (max([err_npc_pct; err_lcoe_pct; err_imp_pct; err_peak_pct; err_co2_pct]) < 0.05) ...
    );
end

function mat = run_tou_priority_matrix(arch_cfg, data, params)
    [~, pv_u] = eval_pv_8760(data.hourly, params, 240.0, 1.0);
    [~, wt_u] = eval_wind_8760(data.hourly, params, 15.0, 1.0);
    pv_kWp   = get_field_def(arch_cfg, 'pv_kWp',   240.0);
    wind_kW  = get_field_def(arch_cfg, 'wind_kW',   15.0);
    bess_kWh = get_field_def(arch_cfg, 'bess_kWh', 400.0);
    bess_kW  = get_field_def(arch_cfg, 'bess_kW',  200.0);
    phs_case = get_field_def(arch_cfg, 'phs_case', 'case1');

    tou_modes = {'NO_TOU', 'CURRENT_TOU', 'SHIFTED_TOU'};
    prios     = {'BESS_FIRST', 'PHS_FIRST', 'POWER_SPLIT'};
    n_t = numel(tou_modes);
    n_p = numel(prios);

    mat = struct();
    mat.tou_modes          = tou_modes;
    mat.storage_priorities = prios;
    mat.npc_inr_M          = zeros(n_t, n_p);
    mat.lcoe_inr           = zeros(n_t, n_p);
    mat.ann_bill_inr_M     = zeros(n_t, n_p);
    mat.scr_pct            = zeros(n_t, n_p);
    mat.lcr_pct            = zeros(n_t, n_p);
    mat.lmf_pct            = zeros(n_t, n_p);
    mat.co2_t_yr           = zeros(n_t, n_p);
    mat.bat_dis_kwh        = zeros(n_t, n_p);
    mat.phs_dis_kwh        = zeros(n_t, n_p);
    mat.grid_std_kw        = zeros(n_t, n_p);
    mat.results            = cell(n_t, n_p);

    for i = 1:n_t
        for j = 1:n_p
            cfg = struct('name', sprintf('DS3_%s_%s', tou_modes{i}, prios{j}), ...
                         'pv_kWp', pv_kWp, 'wind_kW', wind_kW, ...
                         'bess_kWh', bess_kWh, 'bess_kW', bess_kW, ...
                         'phs_case', phs_case, 'dispatch_mode', 'HPD', ...
                         'tou_mode', tou_modes{i}, 'storage_priority', prios{j}, ...
                         'enforce_phs_lockout', true, ...
                         'exact_mod3_mode', strcmp(tou_modes{i}, 'CURRENT_TOU') && strcmp(prios{j}, 'BESS_FIRST'), ...
                         'run_outage_sim', false, 'run_rainflow', false, ...
                         'return_timeseries', false, ...
                         'pv_unit_ac', pv_u, 'wt_unit_ac', wt_u);
            r = sim_nanogrid_8760h(cfg, data, params);
            mat.results{i, j}       = r;
            mat.npc_inr_M(i, j)     = r.npc_inr / 1e6;
            mat.lcoe_inr(i, j)      = r.lcoe_inr;
            mat.ann_bill_inr_M(i, j)= r.ann_bill_inr / 1e6;
            mat.scr_pct(i, j)       = r.scr_pct;
            mat.lcr_pct(i, j)       = r.lcr_pct;
            mat.lmf_pct(i, j)       = r.lmf_pct;
            mat.co2_t_yr(i, j)      = r.co2_gross_t_yr;
            mat.bat_dis_kwh(i, j)   = r.e_bat_dis_ac_kwh;
            mat.phs_dis_kwh(i, j)   = r.e_phs_dis_ac_kwh;
            mat.grid_std_kw(i, j)   = r.grid_net_std_kW;
        end
    end
end

function abl = run_phs_ablation_suite(data, params)
    [~, pv_u] = eval_pv_8760(data.hourly, params, 240.0, 1.0);
    [~, wt_u] = eval_wind_8760(data.hourly, params, 15.0, 1.0);

    base_cfg = struct('name', 'Grid-Only', 'pv_kWp', 0, 'wind_kW', 0, ...
                      'bess_kWh', 0, 'bess_kW', 0, 'phs_case', 'none', ...
                      'dispatch_mode', 'LF', 'run_outage_sim', false, 'run_rainflow', false, ...
                      'return_timeseries', false, 'pv_unit_ac', pv_u, 'wt_unit_ac', wt_u);
    r_base = sim_nanogrid_8760h(base_cfg, data, params);

    defs = { ...
        'No_PHS_DS2',          'No-PHS Baseline (DS2 HPD)',           'none',  true; ...
        'Case1_Lockout_ON',    'Pool-PHS Case 1 (Lockout ON, DS3)',   'case1', true; ...
        'Case1_Lockout_OFF',   'Pool-PHS Case 1 (Lockout OFF, 24h)',  'case1', false; ...
        'Case3_Lockout_ON',    'Multi-Tank PHS Case 3 (Lockout ON)',  'case3', true; ...
        'Case3_Lockout_OFF',   'Multi-Tank PHS Case 3 (Lockout OFF)', 'case3', false ...
    };

    n_d = size(defs, 1);
    abl = struct();
    abl.labels           = cell(n_d + 1, 1);
    abl.npc_inr_M        = zeros(n_d + 1, 1);
    abl.lcoe_inr         = zeros(n_d + 1, 1);
    abl.ann_bill_inr_M   = zeros(n_d + 1, 1);
    abl.phs_dis_kwh      = zeros(n_d + 1, 1);
    abl.phs_loss_kwh     = zeros(n_d + 1, 1);
    abl.co2_t_yr         = zeros(n_d + 1, 1);
    abl.lca_emb_net_t    = zeros(n_d + 1, 1);
    abl.cases            = struct();

    for k = 1:n_d
        cfg = struct('name', defs{k, 2}, 'pv_kWp', 240.0, 'wind_kW', 15.0, ...
                     'bess_kWh', 400.0, 'bess_kW', 200.0, 'phs_case', defs{k, 3}, ...
                     'dispatch_mode', 'HPD', 'enforce_phs_lockout', defs{k, 4}, ...
                     'exact_mod3_mode', defs{k, 4}, ...
                     'run_outage_sim', false, 'run_rainflow', false, ...
                     'return_timeseries', false, ...
                     'pv_unit_ac', pv_u, 'wt_unit_ac', wt_u, ...
                     'baseline_bill_inr', r_base.ann_bill_inr, ...
                     'baseline_cf', r_base.sys_cf, ...
                     'baseline_npc_inr', r_base.npc_inr);
        rk = sim_nanogrid_8760h(cfg, data, params);
        abl.cases.(defs{k, 1}) = rk;
        abl.labels{k}          = defs{k, 2};
        abl.npc_inr_M(k)       = rk.npc_inr / 1e6;
        abl.lcoe_inr(k)        = rk.lcoe_inr;
        abl.ann_bill_inr_M(k)  = rk.ann_bill_inr / 1e6;
        abl.phs_dis_kwh(k)     = rk.e_phs_dis_ac_kwh;
        abl.phs_loss_kwh(k)    = rk.e_phs_loss_ac_kwh;
        abl.co2_t_yr(k)        = rk.co2_gross_t_yr;
        abl.lca_emb_net_t(k)   = rk.metrics.lca.emb.total_net_t;
    end

    % Chilled-Water TES Alternative (Same 90 m^3 water, 209.3 kWh_el/d x 153 May-Sep ToD days)
    r_ds2        = abl.cases.No_PHS_DS2;
    tes_e_d      = params.phs.tes.E_elec_equiv_kWh;
    tes_rte      = params.phs.tes.thermal_rte;
    tes_dis      = tes_e_d * 153.0;
    tes_ch       = tes_dis / tes_rte;
    tes_loss     = tes_ch - tes_dis;
    sc_b         = params.econ.tariff_scenarios.Base;
    tes_bill_sav = tes_dis * sc_b.peak_INR_kWh - tes_ch * sc_b.offpeak_INR_kWh;
    tes_capex    = 3500000.0;
    tes_om_ann   = 70000.0;
    PWF          = params.econ.PWF;
    tes_npc_inr  = r_ds2.npc_inr + tes_capex + (tes_om_ann - tes_bill_sav) * PWF;
    abl.labels{n_d + 1}         = 'Chilled-Water TES Alt (90 m3, 209.3 kWh_el)';
    abl.npc_inr_M(n_d + 1)      = tes_npc_inr / 1e6;
    abl.lcoe_inr(n_d + 1)       = (tes_npc_inr * params.econ.CRF) / r_ds2.e_load_served_kwh;
    abl.ann_bill_inr_M(n_d + 1) = (r_ds2.ann_bill_inr - tes_bill_sav) / 1e6;
    abl.phs_dis_kwh(n_d + 1)    = tes_dis;
    abl.phs_loss_kwh(n_d + 1)   = tes_loss;
    abl.co2_t_yr(n_d + 1)       = r_ds2.co2_gross_t_yr + (tes_loss / 1000.0) * params.lca.EF_grid;
    abl.lca_emb_net_t(n_d + 1)  = r_ds2.metrics.lca.emb.total_net_t + params.phs.tes.embodied_net_tCO2e;
end

% =========================================================================
% CORE SUBSYSTEM DISPATCH & PHYSICS HELPERS
% =========================================================================

function cfg = normalize_arch_cfg(in_cfg, params)
    cfg = in_cfg;
    cfg.name                = get_field_def(in_cfg, 'name',                'DS3 (HPD - Locked Pool-PHS)');
    cfg.pv_kWp              = get_field_def(in_cfg, 'pv_kWp',              params.pv.P_rated_mod3_kWp);
    cfg.wind_kW             = get_field_def(in_cfg, 'wind_kW',             params.wind.P_rated_total_kW);
    cfg.bess_kWh            = get_field_def(in_cfg, 'bess_kWh',            params.bess.E_nom_kWh);
    if isfield(in_cfg, 'bess_kW') && ~isempty(in_cfg.bess_kW)
        cfg.bess_kW = in_cfg.bess_kW;
    else
        cfg.bess_kW = 0.5 * cfg.bess_kWh;
    end
    phs_c = lower(strtrim(get_field_def(in_cfg, 'phs_case', 'case1')));
    if strcmp(phs_c, 'base')
        phs_c = 'case1';
    elseif strcmp(phs_c, 'ext')
        phs_c = 'case3';
    end
    cfg.phs_case            = phs_c;
    cfg.dispatch_mode       = upper(strtrim(get_field_def(in_cfg, 'dispatch_mode', 'HPD')));
    cfg.tou_mode            = upper(strtrim(get_field_def(in_cfg, 'tou_mode',      'CURRENT_TOU')));
    cfg.storage_priority    = upper(strtrim(get_field_def(in_cfg, 'storage_priority', 'BESS_FIRST')));
    cfg.enforce_phs_lockout = logical(get_field_def(in_cfg, 'enforce_phs_lockout', true));
    cfg.tariff_scenario     = get_field_def(in_cfg, 'tariff_scenario',     'Base');
    cfg.tariff_mult         = get_field_def(in_cfg, 'tariff_mult',         1.0);
    cfg.fit_ratio           = get_field_def(in_cfg, 'fit_ratio',           NaN);
    cfg.load_mult           = get_field_def(in_cfg, 'load_mult',           1.0);
    cfg.ghi_mult            = get_field_def(in_cfg, 'ghi_mult',            1.0);
    cfg.wind_mult           = get_field_def(in_cfg, 'wind_mult',           1.0);
    cfg.grid_ef             = get_field_def(in_cfg, 'grid_ef',             params.lca.EF_grid);
    cfg.outage_duration_hr  = get_field_def(in_cfg, 'outage_duration_hr',  0);
    cfg.fixed_cd_kva        = get_field_def(in_cfg, 'fixed_cd_kva',        NaN);
    cfg.run_outage_sim      = logical(get_field_def(in_cfg, 'run_outage_sim', true));
    cfg.run_rainflow        = logical(get_field_def(in_cfg, 'run_rainflow',   true));
    cfg.exact_mod3_mode     = logical(get_field_def(in_cfg, 'exact_mod3_mode', true));
    cfg.return_timeseries   = logical(get_field_def(in_cfg, 'return_timeseries', true));
    cfg.is_second_life      = logical(get_field_def(in_cfg, 'is_second_life', false));
    cfg.fast_inline_phs     = logical(get_field_def(in_cfg, 'fast_inline_phs', false));
end

function [pv_ac, pv_unit_ac, pv_meta] = eval_pv_8760(hourly, params, pv_kWp, ghi_mult)
    hourly_in = hourly;
    if abs(ghi_mult - 1.0) > 1e-12
        hourly_in.GHI_Wm2 = hourly.GHI_Wm2 * ghi_mult;
    end
    if exist('pv_hourly_8760', 'file') == 2
        k_call = pv_kWp;
        if k_call <= 0.0
            k_call = 1.0;
        end
        pv_out     = pv_hourly_8760(hourly_in, params, k_call);
        pv_unit_ac = pv_out.P_unit_kW_per_kWp(:);
        pv_ac      = pv_kWp * pv_unit_ac;
        pv_meta    = struct('source', 'pv_hourly_8760', ...
                            'annual_poa_kwh_m2', sum(pv_out.POA_Wm2) / 1000.0, ...
                            'CF_pct', pv_out.CF_pct, 'PR_pct', pv_out.PR_pct);
    else
        [pv_unit_ac, poa_ann, mean_tc] = fallback_pv_unit_8760(hourly_in, params);
        pv_ac   = pv_kWp * pv_unit_ac;
        pv_meta = struct('source', 'fallback_pv_8760', ...
                         'annual_poa_kwh_m2', poa_ann, 'mean_tc_C', mean_tc);
    end
end

function [wt_ac, wt_unit_ac, wt_meta] = eval_wind_8760(hourly, params, wind_kW, wind_mult)
    hourly_in = hourly;
    if abs(wind_mult - 1.0) > 1e-12
        hourly_in.wind_roof_ms = hourly.wind_roof_ms * wind_mult;
    end
    if exist('wind_hourly_8760', 'file') == 2
        k_call = wind_kW;
        if k_call <= 0.0
            k_call = params.wind.P_rated_total_kW;
        end
        wt_out     = wind_hourly_8760(hourly_in, params, k_call);
        wt_unit_ac = wt_out.P_unit_kW_per_kW(:);
        wt_ac      = wind_kW * wt_unit_ac;
        wt_meta    = struct('source', 'wind_hourly_8760', ...
                            'mean_v_hub_ms', mean(wt_out.v_hub_ms), ...
                            'CF_pct', wt_out.CF_pct);
    else
        [wt_unit_ac, v_hub] = fallback_wind_unit_8760(hourly_in, params);
        wt_ac   = wind_kW * wt_unit_ac;
        wt_meta = struct('source', 'fallback_wind_8760', ...
                         'mean_v_hub_ms', mean(v_hub));
    end
end

function [unit_ac, poa_kwh_m2, mean_tc] = fallback_pv_unit_8760(hourly, params)
    lat_r     = params.grid.site_lat_deg * pi / 180.0;
    lon_deg   = params.grid.site_lon_deg;
    ist_mer   = params.grid.ist_meridian_deg;
    tilt_r    = params.pv.tilt_deg * pi / 180.0;
    eta_stc   = params.pv.eta_stc;
    alpha_p   = params.pv.gamma_P_K;
    tau_alpha = params.pv.tau_alpha;
    noct_diff = params.pv.mod_NOCT_C - 20.0;
    f_pv      = params.pv.f_PV_derate;
    inv_eff   = params.pv.eta_boost;
    ac_clip   = 1.0 / params.pv.dc_ac_ratio;
    albedo    = params.pv.albedo;
    kd_floor  = params.pv.kd_aerosol_floor;

    ghi = hourly.GHI_Wm2(:);
    doy = hourly.day_of_year(:);
    hr  = hourly.hour(:);
    t_a = hourly.T_amb_C(:);

    unit_ac = zeros(numel(ghi), 1);
    pos     = (ghi > 0.0);
    if ~any(pos)
        poa_kwh_m2 = 0.0;
        mean_tc    = 25.0;
        return;
    end

    g_p  = ghi(pos);
    d_p  = doy(pos);
    h_p  = hr(pos);
    ta_p = t_a(pos);

    decl  = (23.45 * sin((360.0 * (284.0 + d_p) / 365.0) * pi / 180.0)) * pi / 180.0;
    b_ang = (360.0 * (d_p - 81.0) / 364.0) * pi / 180.0;
    eot   = 9.87 * sin(2.0 * b_ang) - 7.53 * cos(b_ang) - 1.5 * sin(b_ang);
    lst   = (h_p + 0.5) + (4.0 * (lon_deg - ist_mer) + eot) / 60.0;
    ha    = (15.0 * (lst - 12.0)) * pi / 180.0;
    cos_z = sin(lat_r) * sin(decl) + cos(lat_r) * cos(decl) .* cos(ha);

    poa  = g_p;
    hi_z = (cos_z > 0.05);
    if any(hi_z)
        cz_h = cos_z(hi_z); dc_h = decl(hi_z); ha_h = ha(hi_z);
        d_h  = d_p(hi_z);   g_h  = g_p(hi_z);
        cos_th = sin(lat_r - tilt_r) * sin(dc_h) + cos(lat_r - tilt_r) * cos(dc_h) .* cos(ha_h);
        rb = max(0.0, min(2.5, cos_th ./ cz_h));
        g0 = 1367.0 * (1.0 + 0.033 * cos((360.0 * d_h / 365.0) * pi / 180.0)) .* cz_h;
        kt = min(0.85, max(0.0, g_h ./ max(1.0, g0)));
        kd = repmat(0.165, size(kt));
        m1 = (kt <= 0.22);
        m2 = (~m1) & (kt <= 0.80);
        kd(m1) = 1.0 - 0.09 * kt(m1);
        kt2 = kt(m2);
        kd(m2) = 0.9511 - 0.1604 * kt2 + 4.388 * (kt2 .^ 2) - 16.638 * (kt2 .^ 3) + 12.336 * (kt2 .^ 4);
        kd = max(kd_floor, min(1.0, kd));
        gb = g_h .* (1.0 - kd);
        gd = g_h .* kd;
        poa(hi_z) = gb .* rb + gd * (1.0 + cos(tilt_r)) / 2.0 + g_h * albedo * (1.0 - cos(tilt_r)) / 2.0;
    end

    poa_kwh_m2 = sum(poa) / 1000.0;
    gt_kw = poa / 1000.0;
    num = ta_p + noct_diff * (gt_kw / 0.8) * (1.0 - eta_stc * (1.0 - alpha_p * 25.0) / tau_alpha);
    den = 1.0 + noct_diff * (gt_kw / 0.8) * (alpha_p * eta_stc / tau_alpha);
    tc  = num ./ den;
    mean_tc = mean(tc);

    p_dc = f_pv * gt_kw .* (1.0 + alpha_p * (tc - 25.0));
    unit_ac(pos) = min(ac_clip, max(0.0, p_dc * inv_eff));
end

function [unit_ac, v_hub] = fallback_wind_unit_8760(hourly, params)
    elev_m    = params.grid.elev_m;
    p_atm     = 101325.0 * ((1.0 - 2.25577e-5 * elev_m) ^ 5.25588);
    hub_scale = (params.wind.hub_height_m / params.wind.roof_ref_m) ^ params.wind.alpha_shear;
    urb_elec  = params.wind.urban_derate * params.wind.eta_conv;
    unit_kw   = params.wind.P_unit_kW;

    v_hub   = hourly.wind_roof_ms(:) * hub_scale;
    rho_air = p_atm ./ (287.05 * (hourly.T_amb_C(:) + 273.15));

    p_raw = interp1(params.wind.curve_v, params.wind.curve_p_kW, v_hub, 'linear', 0.0);
    p_raw(v_hub < params.wind.v_cut_in | v_hub > params.wind.v_cut_out) = 0.0;
    unit_ac = (p_raw .* (rho_air / params.wind.rho_air_sea_level) * urb_elec) / unit_kw;
end

function phs_info = resolve_phs_info(cfg, params)
    c_name = cfg.phs_case;
    if strcmpi(c_name, 'none')
        phs_info = struct('enabled', false, 'case_name', 'none', ...
                          'v_usable_m3', 0.0, 'h_gross_m', 0.0, 'h_loss_m', 0.0, ...
                          'e_grav_kwh', 0.0, 'eta_ch', 0.0, 'eta_dis', 0.0, 'eta_rte', 0.0, ...
                          'e_out_el_kwh', 0.0, 'e_in_el_kwh', 0.0, ...
                          'p_turb_kw', 0.0, 'p_pump_kw', 0.0, 't_cycle_h', 0.0, ...
                          'capex_INR', 0.0, 'elec_rep_INR', 0.0, 'elec_life_yr', 15.0, ...
                          'om_frac', 0.02, 'life_yr', 25.0);
        return;
    end

    if strcmpi(c_name, 'custom') && isfield(cfg, 'phs_custom') && isstruct(cfg.phs_custom)
        pc = cfg.phs_custom;
        v_use  = get_field_def(pc, 'V_usable_m3',  90.0);
        h_gr   = get_field_def(pc, 'H_gross_m',    40.0);
        h_ls   = get_field_def(pc, 'h_loss_m',     0.7955);
        q_s    = get_field_def(pc, 'Q_m3s',        0.020);
        ep     = get_field_def(pc, 'eta_pump',     0.80);
        em     = get_field_def(pc, 'eta_motor',    0.92);
        evp    = get_field_def(pc, 'eta_vfd_p',    0.96);
        et     = get_field_def(pc, 'eta_pat',      0.74);
        eg     = get_field_def(pc, 'eta_gen',      0.91);
        evt    = get_field_def(pc, 'eta_vfd_t',    0.96);
        rte_ov = get_field_def(pc, 'rte_override', NaN);
        cap    = get_field_def(pc, 'capex_INR',    params.phs.capex_INR);
        erep   = get_field_def(pc, 'elec_rep_INR', params.phs.elec_rep_INR);
        elife  = get_field_def(pc, 'elec_life_yr', params.phs.elec_life_yr);
        omf    = get_field_def(pc, 'om_frac',      params.phs.om_frac);
        ly     = get_field_def(pc, 'life_yr',      params.phs.life_yr);
    else
        if ~isfield(params.phs.cases, c_name)
            c_name = 'case1';
        end
        pc = params.phs.cases.(c_name);
        v_use  = pc.V_usable_m3;
        h_gr   = pc.H_gross_m;
        h_ls   = pc.h_loss_m;
        q_s    = pc.Q_m3s;
        ep     = pc.eta_pump;
        em     = pc.eta_motor;
        evp    = pc.eta_vfd_p;
        et     = pc.eta_pat;
        eg     = pc.eta_gen;
        evt    = pc.eta_vfd_t;
        rte_ov = NaN;
        cap    = pc.capex_INR;
        erep   = pc.elec_rep_INR;
        elife  = pc.elec_life_yr;
        omf    = pc.om_frac;
        ly     = pc.life_yr;
    end

    rho_g      = 1000.0 * 9.81;
    h_turb     = max(1.0, h_gr - h_ls);
    h_pump     = h_gr + h_ls;
    e_grav_kwh = (rho_g * v_use * h_gr) / 3.6e6;
    eta_ch     = (h_gr / h_pump) * ep * em * evp;
    eta_dis    = (h_turb / h_gr) * et * eg * evt;
    eta_rte    = eta_ch * eta_dis;

    if isfinite(rte_ov)
        scale   = sqrt(rte_ov / max(1e-9, eta_rte));
        eta_ch  = min(0.95, eta_ch * scale);
        eta_dis = min(0.95, eta_dis * scale);
        eta_rte = eta_ch * eta_dis;
    end

    e_out_el  = e_grav_kwh * eta_dis;
    e_in_el   = e_grav_kwh / eta_ch;
    p_turb_el = (rho_g * q_s * h_gr / 1000.0) * eta_dis;
    p_pump_el = (rho_g * q_s * h_gr / 1000.0) / eta_ch;
    t_cycle_h = (v_use / max(1e-9, q_s)) / 3600.0;

    phs_info = struct( ...
        'enabled',      true, ...
        'case_name',    c_name, ...
        'v_usable_m3',  v_use, ...
        'h_gross_m',    h_gr, ...
        'h_turb_m',     h_turb, ...
        'h_pump_m',     h_pump, ...
        'h_loss_m',     h_ls, ...
        'e_grav_kwh',   e_grav_kwh, ...
        'eta_ch',       eta_ch, ...
        'eta_dis',      eta_dis, ...
        'eta_rte',      eta_rte, ...
        'e_out_el_kwh', e_out_el, ...
        'e_in_el_kwh',  e_in_el, ...
        'p_turb_kw',    p_turb_el, ...
        'p_pump_kw',    p_pump_el, ...
        't_cycle_h',    t_cycle_h, ...
        'capex_INR',    cap, ...
        'elec_rep_INR', erep, ...
        'elec_life_yr', elife, ...
        'om_frac',      omf, ...
        'life_yr',      ly ...
    );
end

function [ch_ac, phs_grav, phs_state] = do_phs_ch(req_kw, hr, phs_grav, phs_grav_max, ...
                                                  p_pump, eta_ch, inv_eta_ch, enforce_lock, ...
                                                  use_sibling, phs_state, params, phs_opts)
    ch_ac = 0.0;
    if req_kw <= 1e-9 || phs_grav >= phs_grav_max - 1e-9
        return;
    end
    if enforce_lock && (hr >= 6 && hr <= 21)
        return;
    end
    if use_sibling
        phs_opts.enforce_lockout = enforce_lock;
        [P_net, phs_state, ~] = phs_hourly_dispatch(-req_kw, hr, phs_state, params, phs_opts);
        if P_net < -1e-9
            ch_ac    = -P_net;
            phs_grav = phs_state.E_grav_kWh;
        end
    else
        ch_p = (phs_grav_max - phs_grav) * inv_eta_ch;
        if ch_p > p_pump; ch_p = p_pump; end
        if ch_p > req_kw; ch_p = req_kw; end
        if ch_p > 1e-9
            phs_grav = phs_grav + ch_p * eta_ch;
            ch_ac    = ch_p;
        end
    end
end

function [dis_ac, phs_grav, phs_state] = do_phs_dis(req_kw, hr, phs_grav, ...
                                                    p_turb, eta_dis, inv_eta_dis, enforce_lock, ...
                                                    use_sibling, phs_state, params, phs_opts)
    dis_ac = 0.0;
    if req_kw <= 1e-9 || phs_grav <= 1e-9
        return;
    end
    if enforce_lock && (hr >= 6 && hr <= 21)
        return;
    end
    if use_sibling
        phs_opts.enforce_lockout = enforce_lock;
        [P_net, phs_state, ~] = phs_hourly_dispatch(req_kw, hr, phs_state, params, phs_opts);
        if P_net > 1e-9
            dis_ac   = P_net;
            phs_grav = phs_state.E_grav_kWh;
        end
    else
        dis_p = phs_grav * eta_dis;
        if dis_p > p_turb; dis_p = p_turb; end
        if dis_p > req_kw; dis_p = req_kw; end
        if dis_p > 1e-9
            phs_grav = phs_grav - dis_p * inv_eta_dis;
            dis_ac   = dis_p;
        end
    end
end

function p_cap = solve_hpd_peak_cap(net0, pcs_kw, soc_min, soc_max, eta_ch_ac, eta_dis_ac)
% Exact fast sparse binary search for tightest feasible HPD peak-shaving cap.
% Mathematically identical to run_technoecon_sim.py L614-639 while skipping
% idle full-SOC hours and instant-accepting guaranteed-feasible bounds.
    max_n   = max(net0);
    lo      = max(min(net0), max_n - pcs_kw - 1e-4);
    hi      = max_n;
    n_hr    = numel(net0);
    inv_dis = 1.0 / eta_dis_ac;
    cap_dc  = soc_max - soc_min;
    cap_ac  = cap_dc * eta_dis_ac;

    for it = 1:24
        mid = 0.5 * (lo + hi);
        if max_n - mid > pcs_kw + 1e-6
            lo = mid;
            continue;
        end
        over_idx = find(net0 > mid);
        n_over   = numel(over_idx);
        if n_over == 0
            hi = mid;
            continue;
        end
        if sum(net0(over_idx) - mid) <= cap_ac - 1e-6
            hi = mid;
            continue;
        end

        soc_tmp = soc_max;
        ok = true;
        k = 1;
        t = over_idx(1);
        while t <= n_hr
            nl = net0(t);
            if nl > mid
                soc_tmp = soc_tmp - (nl - mid) * inv_dis;
                if soc_tmp < soc_min - 1e-6
                    ok = false;
                    break;
                end
                t = t + 1;
            else
                headroom = mid - nl;
                if headroom > pcs_kw
                    headroom = pcs_kw;
                end
                soc_tmp = soc_tmp + headroom * eta_ch_ac;
                if soc_tmp >= soc_max
                    soc_tmp = soc_max;
                    while k <= n_over && over_idx(k) <= t
                        k = k + 1;
                    end
                    if k > n_over
                        break;
                    end
                    t = over_idx(k);
                else
                    t = t + 1;
                end
            end
        end

        if ok
            hi = mid;
        else
            lo = mid;
        end
    end
    p_cap = hi + 0.02;
end

function tod_eff = compute_effective_tod(hourly, tou_mode)
    if strcmpi(tou_mode, 'NO_TOU')
        tod_eff = zeros(hourly.n_hours, 1);
    elseif strcmpi(tou_mode, 'SHIFTED_TOU')
        tod_eff = zeros(hourly.n_hours, 1);
        is_sum  = (hourly.month >= 5) & (hourly.month <= 9);
        hr      = hourly.hour;
        tod_eff(is_sum & ((hr >= 7 & hr <= 9) | (hr >= 18 & hr <= 21))) =  1;
        tod_eff(is_sum & (hr >= 0 & hr <= 5))                           = -1;
    else
        tod_eff = hourly.tod_code;
    end
end

function oc = calc_aux_outage_check(pv_ac, wt_ac, bat_kwh, pcs_kw, phs_info, params, load_mult)
    out_start   = 172 * 24 + 15;
    crit_kw     = params.grid.P_load_crit_kW * load_mult;
    eta_dis_ac  = sqrt(params.bess.eta_dc_rte) * params.bess.eta_pcs;
    avail_bat   = bat_kwh * max(0.0, params.bess.SOC_max - params.bess.SOC_min_emerg_mod3) * eta_dis_ac;
    avail_phs   = phs_info.e_out_el_kwh;
    durs        = [2, 4, 8, 12, 24];
    n_d         = numel(durs);
    survived_h  = zeros(1, n_d);
    unmet_kwh   = zeros(1, n_d);
    req_bess    = zeros(1, n_d);

    for k = 1:n_d
        oh = durs(k);
        rem_b = avail_bat; rem_p = avail_phs;
        cum_def = 0.0; max_def = 0.0; surv = 0; unm = 0.0;
        for h_i = 0:(oh - 1)
            idx = min(8760, out_start + h_i);
            def = crit_kw - (pv_ac(idx) + wt_ac(idx));
            cum_def = max(0.0, cum_def + def);
            if cum_def > max_def; max_def = cum_def; end
            if def <= 0.0
                surv = surv + 1;
            else
                d_b = min(def, min(pcs_kw, rem_b));
                rem_b = rem_b - d_b;
                r_now = def - d_b;
                d_p = min(r_now, min(phs_info.p_turb_kw, rem_p));
                rem_p = rem_p - d_p;
                r_now = r_now - d_p;
                if r_now <= 1e-6; surv = surv + 1; else; unm = unm + r_now; end
            end
        end
        survived_h(k) = surv;
        unmet_kwh(k)  = unm;
        net_b         = max(0.0, max_def - avail_phs);
        req_bess(k)   = max(400.0, ceil((net_b / (0.80 * eta_dis_ac)) / 50.0) * 50.0);
    end
    oc = struct('durations_hr', durs, 'survived_hr', survived_h, ...
                'unmet_crit_kwh', unmet_kwh, 'min_bess_for_zero_unmet_kwh', req_bess);
end

function aging = fallback_bess_aging(soc_frac, T_amb_C, e_thrpt_dc_yr, bat_kwh, params, opts)
    n_yr = get_field_def(opts, 'years', 25);
    is_sl = get_field_def(opts, 'is_second_life', false);
    if is_sl
        soh0 = params.bess.second_life.SOH_init; soh_eol = params.bess.second_life.SOH_eol;
        cal_life = params.bess.second_life.cal_life_yr; n_ref = params.bess.second_life.cycles_eol;
    else
        soh0 = params.bess.SOH_init; soh_eol = params.bess.SOH_eol;
        cal_life = params.bess.cal_life_yr; n_ref = params.bess.cycles_75dod;
    end
    x = soc_frac(:); dx = diff(x); x = x([true; abs(dx) > 1e-9]);
    if numel(x) >= 3
        d1 = diff(x); tp = x([true; (d1(1:end-1) .* d1(2:end)) < 0; true]);
    else
        tp = x;
    end
    n_tp = numel(tp); stk = zeros(n_tp, 1); top = 0;
    ranges = zeros(n_tp, 1); means = zeros(n_tp, 1); counts = zeros(n_tp, 1); nc = 0;
    for k = 1:n_tp
        top = top + 1; stk(top) = tp(k);
        while top >= 4
            r1 = abs(stk(top-3)-stk(top-2)); r2 = abs(stk(top-2)-stk(top-1)); r3 = abs(stk(top-1)-stk(top));
            if r2 <= r1 && r2 <= r3
                nc = nc + 1; ranges(nc) = r2; means(nc) = 0.5*(stk(top-2)+stk(top-1)); counts(nc) = 1.0;
                stk(top-2) = stk(top); top = top - 2;
            else
                break;
            end
        end
    end
    for k = 1:(top-1)
        nc = nc + 1; ranges(nc) = abs(stk(k+1)-stk(k)); means(nc) = 0.5*(stk(k+1)+stk(k)); counts(nc) = 0.5;
    end
    ranges = ranges(1:nc); means = means(1:nc); counts = counts(1:nc);
    dod_pct = max(1.0, ranges * 100.0);
    ncf = interp1(params.bess.dod_curve_pct, params.bess.ncf_curve_cyc, min(100.0, max(10.0, dod_pct)), 'pchip');
    if is_sl; ncf = ncf * (n_ref / params.bess.cycles_75dod); end
    D_cyc_yr = sum(counts ./ max(1.0, ncf)); D_cal_yr = 1.0 / max(1.0, cal_life);
    D_tot_yr = max(D_cyc_yr, D_cal_yr); eol_years = 1.0 / max(1e-9, D_tot_yr);
    soh_traj = zeros(n_yr, 1); d_fade = (soh0 - soh_eol) * D_tot_yr; soh_cur = soh0;
    for y = 1:n_yr
        soh_cur = soh_cur - d_fade;
        if soh_cur <= soh_eol; soh_cur = soh0 - (soh_eol - soh_cur); end
        soh_traj(y) = soh_cur;
    end
    T_op = T_amb_C(:) + params.bess.dT_int_C;
    sd_kwh = sum((params.bess.sigma_r_p2 * (2.0 .^ ((T_op - params.bess.T_r_p2_C) / 10.0))) .* (soc_frac(:) * bat_kwh));
    aging = struct('rainflow_cycles', struct('ranges', ranges, 'means', means, 'counts', counts), ...
                   'efc_per_yr', e_thrpt_dc_yr / max(1.0, bat_kwh), ...
                   'D_cyc_yr', D_cyc_yr, 'D_cal_yr', D_cal_yr, 'D_tot_yr', D_tot_yr, ...
                   'soh_yr1', soh_traj(1), 'soh_trajectory', soh_traj, 'eol_years', eol_years, ...
                   'n_replacements_25yr', max(0, ceil(n_yr / eol_years) - 1), ...
                   'self_discharge_kWh_yr', sd_kwh);
end

function v = get_field_def(s, fname, default_val)
    if isstruct(s) && isfield(s, fname) && ~isempty(s.(fname))
        v = s.(fname);
    else
        v = default_val;
    end
end
