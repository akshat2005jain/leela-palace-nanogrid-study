function res = pv_single_diode_villalva(G_Wm2, T_cell_C, params, opts)
% PV_SINGLE_DIODE_VILLALVA 5-parameter Villalva single-diode PV array model.
%
% Implements the implicit single-diode equivalent circuit (Villalva et al.,
% IEEE TPEL 2009; Module 4 Report Eqs. 4-7) for the DS3 locked rooftop PV
% array at The Leela Palace, New Delhi:
%   414 x Jinko Tiger Neo JKM580N-72HL4 580 Wp N-Type TOPCon (9S x 46P).
%
% Usage:
%   res = pv_single_diode_villalva();
%   res = pv_single_diode_villalva(G_Wm2, T_cell_C, params, opts);
%
% Inputs:
%   G_Wm2    - Plane-of-array irradiance [W/m^2] (scalar or vector; default 1000)
%   T_cell_C - Cell temperature [deg C] (scalar or vector; default 25)
%   params   - Parameter struct from extend_nanogrid_params() (optional)
%   opts     - Optional struct with fields:
%       .fit_villalva  - true (default): run Villalva iterative STC (Rs, Rsh) fit
%                        false: use locked params.pv.Rs_ohm, Rsh_ohm, Iph_stc_A
%       .i0_model      - 'villalva' (default, Mod 4 Eq. 7) or 'bandgap' (Si Eg(T))
%       .n_pts         - Number of I-V/P-V sweep points (default 250)
%       .V_arr_V       - Optional voltage vector [V] for direct I-V evaluation
%       .fast_eval     - true: skip MPP/curve sweep when V_arr_V given (default false)
%       .N_series      - Override series modules per string (default params.pv.N_series)
%       .N_parallel    - Override parallel strings (default params.pv.N_parallel)
%
% Outputs:
%   res - Struct with array & module I-V/P-V curves, exact MPP (Vmp, Imp, Pmp),
%         Voc, Isc, fill factor, efficiency, cold-morning Voc (5 deg C),
%         extracted 5 parameters (Rs, Rsh, Iph, I0, a_ideality), bandgap scaling,
%         Newton-Raphson convergence diagnostics, and eval_current handle.
%         For vector inputs (G_Wm2, T_cell_C), returns summary vectors + .cases.
%
% Compatible with MATLAB R2022b+ and GNU Octave 10.3.0 (pure .m code).

    if nargin < 1 || isempty(G_Wm2)
        G_Wm2 = 1000.0;
    end
    if nargin < 2 || isempty(T_cell_C)
        T_cell_C = 25.0;
    end
    if nargin < 3 || isempty(params)
        params = extend_nanogrid_params(struct(), true);
    end
    if nargin < 4 || isempty(opts)
        opts = struct();
    end

    % Parse options with safe defaults
    fit_villalva = get_opt(opts, 'fit_villalva', true);
    i0_model     = get_opt(opts, 'i0_model', 'villalva');
    n_pts        = get_opt(opts, 'n_pts', 250);
    V_query      = get_opt(opts, 'V_arr_V', []);
    fast_eval    = get_opt(opts, 'fast_eval', false);

    pv = params.pv;
    Ns = get_opt(opts, 'N_series', pv.N_series);
    Np = get_opt(opts, 'N_parallel', pv.N_parallel);

    % Extract STC 5-parameter base model
    stc = extract_villalva_stc_params(pv, fit_villalva);

    % Broadcast scalar/vector inputs cleanly
    G_vec = G_Wm2(:);
    T_vec = T_cell_C(:);
    if numel(G_vec) == 1 && numel(T_vec) > 1
        G_vec = repmat(G_vec, numel(T_vec), 1);
    elseif numel(T_vec) == 1 && numel(G_vec) > 1
        T_vec = repmat(T_vec, numel(G_vec), 1);
    elseif numel(G_vec) ~= numel(T_vec)
        error('pv_single_diode_villalva:SizeMismatch', ...
              'G_Wm2 (%d) and T_cell_C (%d) must be scalar or same length.', ...
              numel(G_vec), numel(T_vec));
    end

    n_cases = numel(G_vec);
    if n_cases == 1
        res = evaluate_single_condition(G_vec(1), T_vec(1), pv, stc, Ns, Np, ...
                                        i0_model, n_pts, V_query, fast_eval);
    else
        res = struct();
        res.n_cases      = n_cases;
        res.G_Wm2        = G_vec;
        res.T_cell_C     = T_vec;
        res.Ns           = Ns;
        res.Np           = Np;
        res.N_modules    = Ns * Np;
        res.params_stc   = stc;
        res.i0_model     = i0_model;
        res.Vmp_arr_V    = zeros(n_cases, 1);
        res.Imp_arr_A    = zeros(n_cases, 1);
        res.Pmp_arr_kW   = zeros(n_cases, 1);
        res.Voc_arr_V    = zeros(n_cases, 1);
        res.Isc_arr_A    = zeros(n_cases, 1);
        res.FF           = zeros(n_cases, 1);
        res.eta_arr_pct  = zeros(n_cases, 1);
        res.Voc_cold_5C_V = compute_cold_voc(pv, stc, Ns, i0_model);

        cases_cell = cell(n_cases, 1);
        for k = 1:n_cases
            ck = evaluate_single_condition(G_vec(k), T_vec(k), pv, stc, Ns, Np, ...
                                           i0_model, n_pts, V_query, fast_eval);
            cases_cell{k}       = ck;
            res.Vmp_arr_V(k)    = ck.Vmp_arr_V;
            res.Imp_arr_A(k)    = ck.Imp_arr_A;
            res.Pmp_arr_kW(k)   = ck.Pmp_arr_kW;
            res.Voc_arr_V(k)    = ck.Voc_arr_V;
            res.Isc_arr_A(k)    = ck.Isc_arr_A;
            res.FF(k)           = ck.FF;
            res.eta_arr_pct(k)  = ck.eta_arr_pct;
        end
        res.cases = [cases_cell{:}];
    end
end

% =========================================================================
% LOCAL HELPER FUNCTIONS
% =========================================================================

function stc = extract_villalva_stc_params(pv, fit_villalva)
% Extract STC 5-parameter single-diode constants via Villalva (2009) iterative
% MPP derivative matching (synchronized with verify_control_models.py).

    Vmp   = pv.mod_Vmp_V;
    Imp   = pv.mod_Imp_A;
    Voc   = pv.mod_Voc_V;
    Isc   = pv.mod_Isc_A;
    Ncell = pv.mod_Ncell_eff;
    a_id  = pv.a_ideality;
    q_e   = pv.q_elec;
    k_B   = pv.k_boltz;
    T_stc = pv.T_stc_K;
    G_stc = pv.G_stc_Wm2;
    Eg_0  = pv.Eg_eV;

    Ki = (pv.mod_Ki_pct_K / 100.0) * Isc;
    Kv = (pv.mod_Kv_pct_K / 100.0) * Voc;

    Vt_stc = a_id * Ncell * k_B * T_stc / q_e;
    I0_stc = Isc / (exp(Voc / Vt_stc) - 1.0);

    if fit_villalva || ~isfield(pv, 'Rs_ohm') || ~isfield(pv, 'Rsh_ohm')
        best_err = 1e9;
        best_rs  = 0.130;
        best_rsh = 3469.95;

        for k = 1:139
            rs_try = 0.005 * k;
            ex     = exp((Vmp + Imp * rs_try) / Vt_stc) - 1.0;
            num    = Vmp + Imp * rs_try;
            den    = Isc - I0_stc * ex - Imp;
            if den <= 1e-4
                continue;
            end
            rsh_try = num / den;
            if rsh_try < 80.0 || rsh_try > 5000.0
                continue;
            end
            exp_t = (I0_stc / Vt_stc) * exp((Vmp + Imp * rs_try) / Vt_stc);
            dIdV  = -(exp_t + 1.0 / rsh_try) / (1.0 + rs_try * (exp_t + 1.0 / rsh_try));
            err   = abs(Imp + Vmp * dIdV);
            if err < best_err
                best_err = err;
                best_rs  = rs_try;
                best_rsh = rsh_try;
            end
        end
        Rs      = best_rs;
        Rsh     = best_rsh;
        Iph_stc = Isc * (Rsh + Rs) / Rsh;
        fit_err = best_err;
    else
        Rs      = pv.Rs_ohm;
        Rsh     = pv.Rsh_ohm;
        Iph_stc = pv.Iph_stc_A;
        exp_t   = (I0_stc / Vt_stc) * exp((Vmp + Imp * Rs) / Vt_stc);
        dIdV    = -(exp_t + 1.0 / Rsh) / (1.0 + Rs * (exp_t + 1.0 / Rsh));
        fit_err = abs(Imp + Vmp * dIdV);
    end

    stc = struct();
    stc.Rs_ohm       = Rs;
    stc.Rsh_ohm      = Rsh;
    stc.Iph_stc_A    = Iph_stc;
    stc.I0_stc_A     = I0_stc;
    stc.a_ideality   = a_id;
    stc.Vt_stc_V     = Vt_stc;
    stc.Ki_A_K       = Ki;
    stc.Kv_V_K       = Kv;
    stc.T_stc_K      = T_stc;
    stc.G_stc_Wm2    = G_stc;
    stc.Eg_stc_eV    = Eg_0;
    stc.Ncell        = Ncell;
    stc.Vmp_stc_V    = Vmp;
    stc.Imp_stc_A    = Imp;
    stc.Voc_stc_V    = Voc;
    stc.Isc_stc_A    = Isc;
    stc.mpp_fit_err  = fit_err;
end

function out = evaluate_single_condition(G, Tc_C, pv, stc, Ns, Np, i0_model, n_pts, V_query, fast_eval)
% Evaluate single-diode 5-parameter circuit at specified (G, T_cell_C).

    T_K = Tc_C + 273.15;
    dT  = T_K - stc.T_stc_K;
    q_e = pv.q_elec;
    k_B = pv.k_boltz;

    Vt = stc.a_ideality * stc.Ncell * k_B * T_K / q_e;
    Eg_T_eV = stc.Eg_stc_eV * (1.0 - 0.0002677 * dT);

    G_eff = max(0.0, G);
    Iph = max(0.0, (stc.Iph_stc_A + stc.Ki_A_K * dT) * (G_eff / stc.G_stc_Wm2));

    Voc_T = max(1.0, stc.Voc_stc_V + stc.Kv_V_K * dT);
    Isc_T = max(0.01, stc.Isc_stc_A + stc.Ki_A_K * dT);

    I0_villalva = Isc_T / (exp(Voc_T / Vt) - 1.0);
    I0_bandgap  = stc.I0_stc_A * ((T_K / stc.T_stc_K) ^ 3) * ...
                  exp((q_e / (stc.a_ideality * k_B)) * (stc.Eg_stc_eV / stc.T_stc_K - Eg_T_eV / T_K));

    if strcmpi(i0_model, 'bandgap')
        I0 = I0_bandgap;
    else
        I0 = I0_villalva;
    end

    Rs  = stc.Rs_ohm;
    Rsh = stc.Rsh_ohm;

    % Compute exact circuit open-circuit and short-circuit module values
    if G_eff <= 1e-6 || Iph <= 1e-9
        Voc_mod = 0.0;
        Isc_mod = 0.0;
    else
        Voc_mod = solve_module_voc(Iph, I0, Vt, Rsh);
        [Isc_mod, ~, ~] = solve_module_current_nr(0.0, Iph, I0, Vt, Rs, Rsh, Voc_mod);
    end

    Voc_arr = Ns * Voc_mod;
    Isc_arr = Np * Isc_mod;

    % Function handle for exact array current I_arr(V_arr)
    eval_fn = @(V_arr) eval_array_current(V_arr, Ns, Np, Iph, I0, Vt, Rs, Rsh, Voc_mod);

    % Build voltage grid or evaluate caller's V_query
    if ~isempty(V_query)
        V_arr_vec = V_query(:);
    else
        if Voc_arr > 0.0
            V_arr_vec = linspace(0.0, Voc_arr, n_pts)';
        else
            V_arr_vec = zeros(n_pts, 1);
        end
    end

    [I_mod_vec, max_it, max_res] = solve_module_current_nr(V_arr_vec / Ns, Iph, I0, Vt, Rs, Rsh, Voc_mod);
    I_arr_vec = Np * I_mod_vec;
    P_arr_kW  = (V_arr_vec .* I_arr_vec) / 1000.0;

    out = struct();
    out.G_Wm2            = G;
    out.T_cell_C         = Tc_C;
    out.T_cell_K         = T_K;
    out.Ns               = Ns;
    out.Np               = Np;
    out.N_modules        = Ns * Np;
    out.i0_model         = i0_model;
    out.V_arr_V          = V_arr_vec;
    out.I_arr_A          = I_arr_vec;
    out.P_arr_kW         = P_arr_kW;
    out.V_mod_V          = V_arr_vec / Ns;
    out.I_mod_A          = I_mod_vec;
    out.P_mod_W          = out.V_mod_V .* I_mod_vec;
    out.Voc_arr_V        = Voc_arr;
    out.Isc_arr_A        = Isc_arr;
    out.Voc_mod_V        = Voc_mod;
    out.Isc_mod_A        = Isc_mod;
    out.nr_max_iters     = max_it;
    out.nr_max_residual_A = max_res;
    out.eval_current     = eval_fn;

    % 5-parameter struct at operating condition
    p5 = struct();
    p5.Rs_ohm       = Rs;
    p5.Rsh_ohm      = Rsh;
    p5.Iph_A        = Iph;
    p5.I0_A         = I0;
    p5.I0_villalva_A = I0_villalva;
    p5.I0_bandgap_A = I0_bandgap;
    p5.a_ideality   = stc.a_ideality;
    p5.Vt_mod_V     = Vt;
    p5.Eg_T_eV      = Eg_T_eV;
    p5.Iph_stc_A    = stc.Iph_stc_A;
    p5.I0_stc_A     = stc.I0_stc_A;
    p5.mpp_fit_err  = stc.mpp_fit_err;
    out.params_5    = p5;

    % Compute exact MPP unless fast_eval requested with custom V_query
    if fast_eval && ~isempty(V_query)
        [Pmp_grid, idx_mp] = max(P_arr_kW);
        out.Vmp_arr_V   = V_arr_vec(idx_mp);
        out.Imp_arr_A   = I_arr_vec(idx_mp);
        out.Pmp_arr_kW  = Pmp_grid;
    else
        if Voc_arr <= 1e-6 || Isc_arr <= 1e-9
            out.Vmp_arr_V  = 0.0;
            out.Imp_arr_A  = 0.0;
            out.Pmp_arr_kW = 0.0;
        else
            % Coarse bracket on full [0, Voc_arr] + fminbnd refinement
            if isempty(V_query)
                V_coarse = V_arr_vec;
                P_coarse = P_arr_kW;
            else
                V_coarse = linspace(0.0, Voc_arr, 120)';
                I_c = eval_fn(V_coarse);
                P_coarse = (V_coarse .* I_c) / 1000.0;
            end
            [~, idx_c] = max(P_coarse);
            v_lo = V_coarse(max(1, idx_c - 2));
            v_hi = V_coarse(min(numel(V_coarse), idx_c + 2));
            if v_hi <= v_lo
                v_lo = 0.5 * Voc_arr;
                v_hi = 0.98 * Voc_arr;
            end
            fopt = optimset('TolX', 1e-5, 'Display', 'off');
            Vmp_exact = fminbnd(@(v) -(v * eval_fn(v)), v_lo, v_hi, fopt);
            Imp_exact = eval_fn(Vmp_exact);
            out.Vmp_arr_V  = Vmp_exact;
            out.Imp_arr_A  = Imp_exact;
            out.Pmp_arr_kW = (Vmp_exact * Imp_exact) / 1000.0;
        end
    end

    out.Vmp_mod_V = out.Vmp_arr_V / Ns;
    out.Imp_mod_A = out.Imp_arr_A / Np;
    out.Pmp_mod_W = (out.Pmp_arr_kW * 1000.0) / (Ns * Np);

    % Datasheet STC nominal MPP point verification (9S x 46P: 390.15 V, 615.48 A, 240.13 kW)
    V_nom_stc = Ns * stc.Vmp_stc_V;
    out.Vmp_stc_nom_V   = V_nom_stc;
    out.I_at_Vmp_stc_A  = eval_fn(V_nom_stc);
    out.P_at_Vmp_stc_kW = (V_nom_stc * out.I_at_Vmp_stc_A) / 1000.0;

    if Voc_arr > 0.0 && Isc_arr > 0.0
        out.FF = (out.Pmp_arr_kW * 1000.0) / (Voc_arr * Isc_arr);
    else
        out.FF = 0.0;
    end

    A_arr_m2 = (Ns * Np) * pv.mod_area_m2;
    out.A_arr_m2 = A_arr_m2;
    if G_eff > 0.0 && A_arr_m2 > 0.0
        out.eta_arr_pct = 100.0 * (out.Pmp_arr_kW * 1000.0) / (G_eff * A_arr_m2);
    else
        out.eta_arr_pct = 0.0;
    end

    out.Voc_cold_5C_V = compute_cold_voc(pv, stc, Ns, i0_model);
end

function Voc_cold = compute_cold_voc(pv, stc, Ns, i0_model)
% Evaluate cold Delhi winter morning (5 deg C, 1000 W/m^2) open-circuit voltage
% to verify Voc_cold << 750 V common DC bus.

    T_K = 5.0 + 273.15;
    dT  = T_K - stc.T_stc_K;
    q_e = pv.q_elec;
    k_B = pv.k_boltz;
    Vt  = stc.a_ideality * stc.Ncell * k_B * T_K / q_e;
    Eg_T = stc.Eg_stc_eV * (1.0 - 0.0002677 * dT);
    Iph = max(0.0, stc.Iph_stc_A + stc.Ki_A_K * dT);
    Voc_T = max(1.0, stc.Voc_stc_V + stc.Kv_V_K * dT);
    Isc_T = max(0.01, stc.Isc_stc_A + stc.Ki_A_K * dT);
    if strcmpi(i0_model, 'bandgap')
        I0 = stc.I0_stc_A * ((T_K / stc.T_stc_K) ^ 3) * ...
             exp((q_e / (stc.a_ideality * k_B)) * (stc.Eg_stc_eV / stc.T_stc_K - Eg_T / T_K));
    else
        I0 = Isc_T / (exp(Voc_T / Vt) - 1.0);
    end
    Voc_cold = Ns * solve_module_voc(Iph, I0, Vt, stc.Rsh_ohm);
end

function I_arr = eval_array_current(V_arr, Ns, Np, Iph, I0, Vt, Rs, Rsh, Voc_mod)
    [I_mod, ~, ~] = solve_module_current_nr(V_arr / Ns, Iph, I0, Vt, Rs, Rsh, Voc_mod);
    I_arr = Np * I_mod;
end

function Voc_mod = solve_module_voc(Iph, I0, Vt, Rsh)
% Solve Iph - I0*(exp(V/Vt) - 1) - V/Rsh = 0 for module Voc via damped NR.

    if Iph <= 1e-12 || I0 <= 0.0
        Voc_mod = 0.0;
        return;
    end
    V = Vt * log(1.0 + Iph / I0);
    for it = 1:40
        arg = min(80.0, max(-80.0, V / Vt));
        e_a = exp(arg);
        g   = Iph - I0 * (e_a - 1.0) - V / Rsh;
        if abs(g) < 1e-12
            break;
        end
        dg   = -(I0 / Vt) * e_a - 1.0 / Rsh;
        step = g / dg;
        max_step = 3.0 * Vt;
        if abs(step) > max_step
            step = sign(step) * max_step;
        end
        V_new = max(0.0, V - step);
        if abs(V_new - V) < 1e-11
            V = V_new;
            break;
        end
        V = V_new;
    end
    Voc_mod = V;
end

function [Im_vec, max_iters, max_res] = solve_module_current_nr(Vm_vec, Iph, I0, Vt, Rs, Rsh, Voc_mod)
% Damped Newton-Raphson solver for implicit single-diode equation:
%   f(Im) = Iph - I0*(exp((Vm + Im*Rs)/Vt) - 1) - (Vm + Im*Rs)/Rsh - Im = 0
% Enforces Im >= 0 (blocking diode) and quadratic convergence across 5-70 C.

    n_v = numel(Vm_vec);
    Im_vec = zeros(size(Vm_vec));
    max_iters = 0;
    max_res = 0.0;

    if Iph <= 1e-12
        return;
    end

    max_dIm = 4.0 * Vt / max(Rs, 1e-6);

    for k = 1:n_v
        Vm = Vm_vec(k);
        if Vm >= Voc_mod && Voc_mod > 0.0
            Im_vec(k) = 0.0;
            continue;
        end

        if Vm <= 0.0
            Im = Iph * Rsh / (Rsh + Rs);
        else
            ratio = min(1.0, max(0.0, Vm / max(Voc_mod, 1e-3)));
            Im = Iph * max(0.0, 1.0 - (ratio ^ 8));
        end

        it_used = 0;
        f_val = 0.0;

        for it = 1:50
            it_used = it;
            arg = min(80.0, max(-80.0, (Vm + Im * Rs) / Vt));
            e_a = exp(arg);
            f_val = Iph - I0 * (e_a - 1.0) - (Vm + Im * Rs) / Rsh - Im;

            if abs(f_val) < 1e-11
                break;
            end
            if Im <= 0.0 && f_val <= 0.0
                Im = 0.0;
                f_val = 0.0;
                break;
            end

            df = -I0 * (Rs / Vt) * e_a - Rs / Rsh - 1.0;
            step = f_val / df;
            if abs(step) > max_dIm
                step = sign(step) * max_dIm;
            end

            % Backtracking damping to guarantee monotonic residual reduction
            alpha = 1.0;
            Im_new = max(0.0, Im - alpha * step);
            for bt = 1:8
                arg_t = min(80.0, max(-80.0, (Vm + Im_new * Rs) / Vt));
                f_try = Iph - I0 * (exp(arg_t) - 1.0) - (Vm + Im_new * Rs) / Rsh - Im_new;
                if abs(f_try) <= abs(f_val) || (Im_new <= 0.0 && f_try <= 0.0)
                    break;
                end
                alpha = 0.5 * alpha;
                Im_new = max(0.0, Im - alpha * step);
            end

            dIm = abs(Im_new - Im);
            Im = Im_new;
            if dIm < 1e-11
                arg_t = min(80.0, max(-80.0, (Vm + Im * Rs) / Vt));
                f_val = Iph - I0 * (exp(arg_t) - 1.0) - (Vm + Im * Rs) / Rsh - Im;
                if Im <= 0.0 && f_val <= 0.0
                    f_val = 0.0;
                end
                break;
            end
        end

        Im_vec(k) = max(0.0, Im);
        if it_used > max_iters
            max_iters = it_used;
        end
        if abs(f_val) > max_res
            max_res = abs(f_val);
        end
    end
end

function val = get_opt(s, field_name, default_val)
    if isstruct(s) && isfield(s, field_name) && ~isempty(s.(field_name))
        val = s.(field_name);
    else
        val = default_val;
    end
end
