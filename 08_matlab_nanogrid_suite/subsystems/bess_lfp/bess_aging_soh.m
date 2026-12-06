function aging = bess_aging_soh(soc_series, T_amb_C, params, opts)
% BESS_AGING_SOH Pure MATLAB/Octave LiFePO4 BESS degradation & SOH engine
% implementing ASTM E1049-85 4-point Rainflow cycle counting, Palmgren-Miner
% cumulative cycle fatigue damage, calendar aging, equivalent full cycles
% (EFC), Arrhenius thermal self-discharge, and Second-Life EV BESS support.
%
% EXACT SYSTEM ENGINE SIGNATURE:
%   aging = bess_aging_soh(soc_series, T_amb_C, params, opts)
%
% Inputs:
%   soc_series : [N x 1] SOC time series in fraction [0..1] OR percent [0..100]
%                (auto-detected: values > 1.5 are treated as percent)
%   T_amb_C    : scalar or [N x 1] ambient temperature [deg C] (default: 25.3)
%   params     : struct from extend_nanogrid_params() (optional)
%   opts       : optional struct with fields:
%       .is_second_life - logical (default: false; true uses params.bess.second_life
%                         per Base Paper P1 Sec. 3.4)
%       .years          - project horizon [yr] (default: 25)
%       .dt_hr          - sample interval [h] (default: 1.0)
%       .E_nom_kWh      - override nominal BESS energy [kWh] (default: params.bess.E_nom_kWh)
%       .sd_model       - 'p2_10deg' (Base Paper P2 Eq. 14, default) or 'arrhenius'
%       .aging_combine  - 'max' (Base Paper P2 Eq. 34: L = min(L_cal, 1/D_cyc), default)
%                         or 'sum' (additive D_tot = D_cyc + D_cal)
%
% Outputs:
%   aging : struct with required fields:
%       .rainflow_cycles      - struct(.ranges, .ranges_pct, .means, .counts,
%                               .n_cycles_total, .n_full_cycles, .n_half_cycles)
%       .efc_per_yr           - Equivalent Full Cycles per year [cyc/yr]
%       .D_cyc_yr             - Annual Palmgren-Miner cycling fatigue damage [1/yr]
%       .D_cal_yr             - Annual calendar aging damage [1/yr]
%       .D_tot_yr             - Combined annual life damage fraction [1/yr]
%       .soh_yr1              - State of Health at end of Year 1 [0..1]
%       .soh_trajectory       - [years x 1] annual SOH trajectory (with replacements)
%       .eol_years            - Effective years to EOL SOH threshold [yr]
%       .n_replacements_25yr  - Number of battery pack replacements over 25 years
%       .self_discharge_kWh_yr- Annual Arrhenius self-discharge energy loss [kWh/yr]
%     Plus diagnostics: .soh_no_replace, .n_replacements, .is_second_life,
%       .soh_init, .soh_eol, .cal_life_yr, .cycle_life_yr, .mean_dod_pct,
%       .sd_model, .aging_combine, .E_nom_kWh.
%
% Synchronized with Base Paper P1 (Second-Life BESS), P2 (Rainflow + Miner +
% Arrhenius 10-deg self-discharge Eq. 14/22/34), and Module 3 BESS parameters.
% Compatible with MATLAB R2022b+ and GNU Octave 10.3.0 (pure .m, zero toolboxes).

    if nargin < 3 || isempty(params)
        params = extend_nanogrid_params(struct('quiet', true), true);
    end
    if nargin < 4 || isempty(opts)
        opts = struct();
    end
    if nargin < 2 || isempty(T_amb_C)
        T_amb_C = 25.3; % New Delhi annual mean ambient temperature [deg C]
    end
    if nargin < 1 || isempty(soc_series)
        % Default synthetic 8760h daily cycling profile (20% <-> 90% SOC)
        t_h = (0:8759)';
        soc_series = 0.55 + 0.35 * sin(2.0 * pi * t_h / 24.0);
    end

    % Auto-detect [0..1] fraction vs [0..100] percent SOC
    soc_raw = double(soc_series(:));
    N = numel(soc_raw);
    if max(soc_raw) > 1.5
        soc_frac = soc_raw / 100.0;
    else
        soc_frac = soc_raw;
    end
    soc_frac = max(0.0, min(1.0, soc_frac));

    % Temperature vector alignment
    if isscalar(T_amb_C)
        T_amb = double(T_amb_C) * ones(N, 1);
    else
        T_amb = double(T_amb_C(:));
        if numel(T_amb) ~= N
            error('bess_aging_soh:TempSizeMismatch', ...
                  'T_amb_C length (%d) must be 1 or match soc_series (%d).', numel(T_amb), N);
        end
    end

    % Options & fresh vs second-life parameters
    b = params.bess;
    is_sl          = logical(get_opt(opts, 'is_second_life', b.second_life.enabled));
    years          = round(get_opt(opts, 'years', 25));
    dt_hr          = double(get_opt(opts, 'dt_hr', 1.0));
    E_nom_kWh      = double(get_opt(opts, 'E_nom_kWh', b.E_nom_kWh));
    sd_model       = lower(strtrim(get_opt(opts, 'sd_model', 'p2_10deg')));
    aging_combine  = lower(strtrim(get_opt(opts, 'aging_combine', 'max')));

    dod_curve = double(b.dod_curve_pct(:));
    ncf_curve = double(b.ncf_curve_cyc(:));
    k_exp     = double(b.rainflow_k_exp);

    if is_sl
        sl = b.second_life;
        soh_init    = sl.SOH_init;            % 0.80
        soh_eol     = sl.SOH_eol;             % 0.60
        cal_life_yr = sl.cal_life_yr;         % 8.0 yr
        cyc_scale   = sl.cycles_eol / max(b.cycles_75dod, 1.0); % 2500/5000 = 0.50
        ncf_curve   = ncf_curve * cyc_scale;
    else
        soh_init    = b.SOH_init;             % 1.00
        soh_eol     = b.SOH_eol;              % 0.80
        cal_life_yr = b.cal_life_yr;          % 15.0 yr
    end
    dSOH_eol = max(1e-6, soh_init - soh_eol); % 0.20 usable SOH window

    % Annualization factor (exact 1.0 for 8760 hourly points)
    total_hr = max(dt_hr, N * dt_hr);
    scale_to_yr = 8760.0 / total_hr;

    % ---------------------------------------------------------------------
    % 1. Pure MATLAB/Octave ASTM E1049-85 4-Point Rainflow Cycle Counting
    % ---------------------------------------------------------------------
    rf = astm_e1049_rainflow(soc_frac);

    % Equivalent Full Cycles per year:
    % Exact identity: sum(counts .* ranges) == 0.5 * sum(|diff(soc_frac)|)
    if isempty(rf.ranges)
        efc_per_yr   = 0.0;
        D_cyc_yr     = 0.0;
        mean_dod_pct = 0.0;
    else
        efc_per_yr = sum(rf.counts .* rf.ranges) * scale_to_yr;

        % Evaluate Cycles-to-Failure N_CF(DoD) on log-log Wöhler curve
        dod_k_pct = rf.ranges * 100.0;
        ncf_k = eval_ncf_curve(dod_k_pct, dod_curve, ncf_curve, k_exp);

        % Palmgren-Miner linear cumulative fatigue damage (Base Paper P2 Eq. 22)
        valid = (dod_k_pct > 1e-6) & (ncf_k > 0.0) & isfinite(ncf_k);
        if any(valid)
            D_cyc_yr = sum(rf.counts(valid) ./ ncf_k(valid)) * scale_to_yr;
            mean_dod_pct = sum(rf.counts(valid) .* dod_k_pct(valid)) / sum(rf.counts(valid));
        else
            D_cyc_yr = 0.0;
            mean_dod_pct = 0.0;
        end
    end

    % ---------------------------------------------------------------------
    % 2. Calendar Aging, Combined EOL Life & SOH Trajectory
    % ---------------------------------------------------------------------
    D_cal_yr = 1.0 / max(cal_life_yr, 1e-6);
    if strcmp(aging_combine, 'sum')
        D_tot_yr = D_cyc_yr + D_cal_yr;
    else
        % Base Paper P2 Eq. 34: L_bat = min(L_cal, 1 / CD_bat)
        D_tot_yr = max(D_cyc_yr, D_cal_yr);
    end

    if D_cyc_yr > 1e-12
        cycle_life_yr = 1.0 / D_cyc_yr;
    else
        cycle_life_yr = Inf;
    end

    if D_tot_yr > 1e-12
        eol_years = 1.0 / D_tot_yr;
    else
        eol_years = Inf;
    end

    % Number of replacements strictly prior to end of project horizon
    if isfinite(eol_years) && eol_years > 0.0
        n_repl_25 = max(0, ceil(25.0 / eol_years - 1e-12) - 1);
        n_repl    = max(0, ceil(years / eol_years - 1e-12) - 1);
    else
        n_repl_25 = 0;
        n_repl    = 0;
    end

    % Year-by-year SOH trajectory (with replacement resets at EOL)
    soh_yr1        = max(soh_eol, soh_init - dSOH_eol * D_tot_yr);
    soh_trajectory = zeros(years, 1);
    soh_no_replace = zeros(years, 1);
    cum_D = 0.0;
    for y = 1:years
        soh_no_replace(y) = max(0.0, soh_init - dSOH_eol * (y * D_tot_yr));
        cum_D = cum_D + D_tot_yr;
        if cum_D >= 1.0 - 1e-12 && y < years
            soh_trajectory(y) = soh_eol;
            cum_D = max(0.0, cum_D - 1.0);
        else
            soh_trajectory(y) = max(soh_eol, soh_init - dSOH_eol * cum_D);
        end
    end

    % ---------------------------------------------------------------------
    % 3. Arrhenius Thermal Self-Discharge Energy Loss (Base Paper P2 Eq. 14)
    % ---------------------------------------------------------------------
    T_op = T_amb + b.dT_int_C;
    if strcmp(sd_model, 'arrhenius')
        sigma_h = b.sigma_25 .* exp((b.Ea_J_mol / b.R_gas) .* ...
            (1.0 / (b.T_ref_sd_C + 273.15) - 1.0 ./ (T_op + 273.15)));
    else
        % Base Paper P2 Eq. 14: sigma_T(t) = sigma_r * 2^((T_op - T_r)/10)
        sigma_h = b.sigma_r_p2 .* (2.0 .^ ((T_op - b.T_r_p2_C) / 10.0));
    end
    self_discharge_kWh_yr = sum(sigma_h .* (soc_frac .* E_nom_kWh) .* dt_hr) * scale_to_yr;

    % ---------------------------------------------------------------------
    % 4. Assemble Output Struct (exact required schema)
    % ---------------------------------------------------------------------
    aging = struct();
    aging.rainflow_cycles       = rf;
    aging.efc_per_yr            = efc_per_yr;
    aging.D_cyc_yr              = D_cyc_yr;
    aging.D_cal_yr              = D_cal_yr;
    aging.D_tot_yr              = D_tot_yr;
    aging.soh_yr1               = soh_yr1;
    aging.soh_trajectory        = soh_trajectory;
    aging.eol_years             = eol_years;
    aging.n_replacements_25yr   = n_repl_25;
    aging.self_discharge_kWh_yr = self_discharge_kWh_yr;

    % Extended diagnostic fields
    aging.soh_no_replace        = soh_no_replace;
    aging.n_replacements        = n_repl;
    aging.is_second_life        = is_sl;
    aging.soh_init              = soh_init;
    aging.soh_eol               = soh_eol;
    aging.cal_life_yr           = cal_life_yr;
    aging.cycle_life_yr         = cycle_life_yr;
    aging.mean_dod_pct          = mean_dod_pct;
    aging.sd_model              = sd_model;
    aging.aging_combine         = aging_combine;
    aging.E_nom_kWh             = E_nom_kWh;
end

% =========================================================================
% LOCAL HELPER FUNCTIONS
% =========================================================================

function rf = astm_e1049_rainflow(x)
% Pure MATLAB/Octave ASTM E1049-85 4-point stack-based Rainflow counter.
% Guarantees exact travel conservation: sum(2 * counts .* ranges) == sum(|diff(x)|).

    x = x(:);
    % Step 1: Compress consecutive equal points and extract turning points
    if numel(x) >= 2
        keep = [true; diff(x) ~= 0.0];
        x = x(keep);
    end
    if numel(x) >= 3
        d = diff(x);
        is_turn = [true; (d(1:end-1) .* d(2:end)) < 0.0; true];
        tp = x(is_turn);
    else
        tp = x;
    end

    n_tp = numel(tp);
    if n_tp < 2
        rf = struct('ranges', zeros(0, 1), 'ranges_pct', zeros(0, 1), ...
                    'means', zeros(0, 1), 'counts', zeros(0, 1), ...
                    'n_cycles_total', 0.0, 'n_full_cycles', 0, 'n_half_cycles', 0);
        return;
    end

    % Step 2: 4-point stack extraction (O(n_tp))
    S = zeros(n_tp, 1);
    top = 0;

    ranges = zeros(n_tp, 1);
    means  = zeros(n_tp, 1);
    counts = zeros(n_tp, 1);
    n_out  = 0;

    for k = 1:n_tp
        top = top + 1;
        S(top) = tp(k);

        while top >= 4
            A = S(top - 3);
            B = S(top - 2);
            C = S(top - 1);
            D = S(top);

            r_AB = abs(B - A);
            r_BC = abs(C - B);
            r_CD = abs(D - C);

            % ASTM E1049 4-point criterion: inner range B-C enclosed by A-B and C-D
            if r_BC <= r_AB && r_BC <= r_CD
                n_out = n_out + 1;
                ranges(n_out) = r_BC;
                means(n_out)  = 0.5 * (B + C);
                counts(n_out) = 1.0;

                % Remove B and C; shift D down onto top-2
                S(top - 2) = D;
                top = top - 2;
            else
                break;
            end
        end
    end

    % Step 3: Remaining stack segments are half-cycles (count = 0.5)
    for j = 1:(top - 1)
        n_out = n_out + 1;
        ranges(n_out) = abs(S(j + 1) - S(j));
        means(n_out)  = 0.5 * (S(j) + S(j + 1));
        counts(n_out) = 0.5;
    end

    ranges = ranges(1:n_out);
    means  = means(1:n_out);
    counts = counts(1:n_out);

    rf = struct();
    rf.ranges         = ranges;
    rf.ranges_pct     = ranges * 100.0;
    rf.means          = means;
    rf.counts         = counts;
    rf.n_cycles_total = sum(counts);
    rf.n_full_cycles  = sum(counts == 1.0);
    rf.n_half_cycles  = sum(counts == 0.5);
end

function ncf = eval_ncf_curve(dod_pct_vec, dod_curve, ncf_curve, k_exp)
% Log-log piecewise interpolation of manufacturer N_CF(DoD) curve with
% Coffin-Manson power-law extrapolation below min(dod_curve).
    ncf = Inf(size(dod_pct_vec));
    log_dod = log(dod_curve);
    log_ncf = log(ncf_curve);
    d_min   = dod_curve(1);
    d_max   = dod_curve(end);

    pos = dod_pct_vec > 1e-6;
    if ~any(pos)
        return;
    end

    d_pos = dod_pct_vec(pos);
    n_pos = zeros(size(d_pos));

    % Interior range: exact log-log linear interpolation
    m_in = (d_pos >= d_min) & (d_pos <= d_max);
    if any(m_in)
        n_pos(m_in) = exp(interp1(log_dod, log_ncf, log(d_pos(m_in)), 'linear'));
    end

    % Shallow micro-cycles (< 10% DoD): power-law extension N = N_min*(d_min/d)^k_exp
    m_lo = d_pos < d_min;
    if any(m_lo)
        n_pos(m_lo) = ncf_curve(1) .* ((d_min ./ d_pos(m_lo)) .^ k_exp);
    end

    % Above 100% DoD (numerical guard)
    m_hi = d_pos > d_max;
    if any(m_hi)
        n_pos(m_hi) = ncf_curve(end);
    end

    ncf(pos) = n_pos;
end

function val = get_opt(s, field, default_val)
    if isstruct(s) && isfield(s, field) && ~isempty(s.(field))
        val = s.(field);
    else
        val = default_val;
    end
end
