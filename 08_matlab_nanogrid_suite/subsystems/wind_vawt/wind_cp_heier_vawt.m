function res = wind_cp_heier_vawt(lambda_vec, beta_deg, params)
% WIND_CP_HEIER_VAWT Aerodynamic Cp(lambda, beta) evaluator for both the
% canonical Heier/Simulink HAWT reference and the DS3 urban-derated
% Aeolos-V 5 kW H-Darrieus VAWT, plus power & torque curves vs wind speed
% and rotor RPM.
%
% Implements Module 4 Eqs. (15)-(16) and (21) synchronized with
% verify_control_models.py (verify_wind_cp_pmsg) and init_nanogrid_params.m:
%   - Heier reference: Cp_max = 0.4800 at lambda_opt = 8.10, beta = 0 deg
%   - Aeolos-V 5 kW VAWT: D = 4.5 m, H = 5.2 m (A = 23.40 m^2, R = 2.25 m),
%     Cp_vawt_nom = 0.34, urban_derate = 0.75 -> Cp_vawt_urban_eff = 0.2550
%     at lambda_opt_vawt = 3.20, K_opt_vawt = 1.19786 N*m*s^2/rad^2.
%
% Usage:
%   res = wind_cp_heier_vawt();
%   res = wind_cp_heier_vawt(lambda_vec, beta_deg, params);
%
% Inputs:
%   lambda_vec - Tip-speed ratio vector [-] (default linspace(0.2, 14.0, 277)')
%   beta_deg   - Blade pitch angle [deg] (scalar or vector; default 0.0)
%   params     - Parameter struct from extend_nanogrid_params() (optional)
%
% Outputs:
%   res - Struct with:
%       .lambda_vec         - N x 1 tip-speed ratio vector
%       .beta_deg           - 1 x Nb pitch angle vector [deg]
%       .Cp_heier           - N x Nb Heier Cp(lambda, beta) matrix/vector
%       .Cp_heier_beta0     - N x 1 Heier Cp(lambda, 0) reference curve
%       .Cp_max_heier       - Exact peak Heier Cp at beta=0 (~0.4800)
%       .lambda_opt_heier   - Exact peak Heier TSR at beta=0 (~8.10)
%       .Cp_vawt_clean      - N x 1 Clean-flow VAWT Cp(lambda) (peak 0.3400)
%       .Cp_vawt_urban      - N x 1 Urban-derated VAWT Cp(lambda) (peak 0.2550)
%       .Cp_max_vawt_clean  - 0.3400
%       .Cp_max_vawt_urban  - 0.2550
%       .lambda_opt_vawt    - 3.20
%       .K_opt_vawt         - Optimal MPPT torque gain [N*m*s^2/rad^2]
%       .curves             - Power & torque vs wind speed and vs rotor RPM
%       .delhi_mean         - Output metrics at Delhi 42 m mean hub wind speed
%
% Compatible with MATLAB R2022b+ and GNU Octave 10.3.0 (pure .m code).

    if nargin < 1 || isempty(lambda_vec)
        lambda_vec = linspace(0.2, 14.0, 277)';
    end
    if nargin < 2 || isempty(beta_deg)
        beta_deg = 0.0;
    end
    if nargin < 3 || isempty(params)
        params = extend_nanogrid_params(struct(), true);
    end

    w = params.wind;
    lam = lambda_vec(:);
    betas = beta_deg(:)';
    n_lam = numel(lam);
    n_b   = numel(betas);

    % ---------------------------------------------------------------------
    % 1. Canonical Heier / Simulink Cp(lambda, beta) (Eq. 16)
    % ---------------------------------------------------------------------
    c = w.cp_heier_coeffs;
    Cp_heier = zeros(n_lam, n_b);
    for j = 1:n_b
        Cp_heier(:, j) = eval_cp_heier(lam, betas(j), c);
    end
    Cp_heier_beta0 = eval_cp_heier(lam, 0.0, c);

    % Refine exact analytical peak of Heier Cp(lambda, 0)
    fopt = optimset('TolX', 1e-6, 'Display', 'off');
    lam_opt_h = fminbnd(@(l) -eval_cp_heier(l, 0.0, c), 4.0, 12.0, fopt);
    cp_max_h  = eval_cp_heier(lam_opt_h, 0.0, c);

    % ---------------------------------------------------------------------
    % 2. Aeolos-V 5 kW H-Darrieus VAWT Cp(lambda) (Clean & Urban-Derated)
    % ---------------------------------------------------------------------
    Cp_nom    = w.Cp_vawt_nom;
    derate    = w.urban_derate;
    Cp_urb    = Cp_nom * derate;
    lam_opt_v = w.lambda_opt_vawt;

    shape_v = eval_vawt_shape(lam, lam_opt_v);
    Cp_vawt_clean = Cp_nom * shape_v;
    Cp_vawt_urban = Cp_urb * shape_v;

    R       = w.R_rotor_m;
    A_swept = w.A_swept_m2;
    rho     = w.rho_air;
    eta_c   = w.eta_conv;
    N_units = w.N_units;
    P_u_kW  = w.P_unit_kW;
    v_in    = w.v_cut_in;
    v_rated = w.v_rated;
    v_out   = w.v_cut_out;

    K_opt_calc = 0.5 * rho * A_swept * (R ^ 3) * Cp_urb / (lam_opt_v ^ 3);

    % ---------------------------------------------------------------------
    % 3. Power & Torque Curves vs Wind Speed (0 to 26 m/s)
    % ---------------------------------------------------------------------
    v_grid = (0.0:0.25:26.0)';
    nv = numel(v_grid);
    omega_rated = lam_opt_v * v_rated / R;
    P_mech_rated_kW = P_u_kW / eta_c;

    omega_opt_v = zeros(nv, 1);
    rpm_opt_v   = zeros(nv, 1);
    P_mech_u    = zeros(nv, 1);
    P_elec_u    = zeros(nv, 1);
    P_elec_tot  = zeros(nv, 1);
    T_mech_u    = zeros(nv, 1);
    P_ds_u      = zeros(nv, 1);

    for i = 1:nv
        vw = v_grid(i);
        if vw >= v_in && vw <= v_out
            om = min(omega_rated, lam_opt_v * vw / R);
            pm_raw_kW = 0.5 * rho * A_swept * Cp_urb * (vw ^ 3) / 1000.0;
            pm_kW     = min(P_mech_rated_kW, pm_raw_kW);
            pe_kW     = min(P_u_kW, pm_kW * eta_c);

            omega_opt_v(i) = om;
            rpm_opt_v(i)   = om * 30.0 / pi;
            P_mech_u(i)    = pm_kW;
            P_elec_u(i)    = pe_kW;
            P_elec_tot(i)  = N_units * pe_kW;
            T_mech_u(i)    = (pm_kW * 1000.0) / max(om, 1e-6);

            % Manufacturer piecewise datasheet curve with Delhi density + derate
            p_raw_5 = interp1(w.curve_v, w.curve_p_kW, vw, 'linear', 0.0);
            P_ds_u(i) = p_raw_5 * (rho / w.rho_air_sea_level) * derate * eta_c;
        end
    end

    % ---------------------------------------------------------------------
    % 4. Power & Torque Family vs Rotor RPM (and MPPT Locus)
    % ---------------------------------------------------------------------
    rpm_grid   = linspace(5.0, 220.0, 216)';
    omega_grid = rpm_grid * (pi / 30.0);
    v_fam      = [w.v_mean_hub_ms, 6.0, 8.5, 11.0, 12.0];
    n_rpm      = numel(rpm_grid);
    n_fam      = numel(v_fam);

    P_vs_rpm = zeros(n_rpm, n_fam);
    T_vs_rpm = zeros(n_rpm, n_fam);
    for j = 1:n_fam
        vw = v_fam(j);
        lam_f = (omega_grid * R) / vw;
        cp_f  = Cp_urb * eval_vawt_shape(lam_f, lam_opt_v);
        pm_f  = min(P_mech_rated_kW, 0.5 * rho * A_swept * (vw ^ 3) * cp_f / 1000.0);
        P_vs_rpm(:, j) = pm_f;
        T_vs_rpm(:, j) = (pm_f * 1000.0) ./ omega_grid;
    end

    P_mppt_locus_kW = (K_opt_calc * (omega_grid .^ 3)) / 1000.0;
    T_mppt_locus_Nm = K_opt_calc * (omega_grid .^ 2);

    % ---------------------------------------------------------------------
    % 5. Delhi 42 m Hub Mean Wind Speed Benchmark
    % ---------------------------------------------------------------------
    v_mean_42 = w.v_mean_hub_ms;
    P_mean_mech_u = 0.5 * rho * A_swept * Cp_urb * (v_mean_42 ^ 3) / 1000.0;
    P_mean_elec_u = P_mean_mech_u * eta_c;
    P_mean_elec_tot = N_units * P_mean_elec_u;
    omega_mean = lam_opt_v * v_mean_42 / R;

    delhi_mean = struct();
    delhi_mean.v_mean_hub_ms      = v_mean_42;
    delhi_mean.omega_opt_rads     = omega_mean;
    delhi_mean.rpm_opt            = omega_mean * 30.0 / pi;
    delhi_mean.P_mech_unit_kW     = P_mean_mech_u;
    delhi_mean.P_elec_unit_kW     = P_mean_elec_u;
    delhi_mean.P_elec_total_kW    = P_mean_elec_tot;
    delhi_mean.T_mech_unit_Nm     = (P_mean_mech_u * 1000.0) / omega_mean;

    curves = struct();
    curves.v_wind_ms                 = v_grid;
    curves.omega_opt_rads            = omega_opt_v;
    curves.rpm_opt                   = rpm_opt_v;
    curves.P_mech_unit_kW            = P_mech_u;
    curves.P_elec_unit_kW            = P_elec_u;
    curves.P_elec_total_kW           = P_elec_tot;
    curves.T_mech_opt_Nm             = T_mech_u;
    curves.P_elec_datasheet_unit_kW  = P_ds_u;
    curves.P_elec_datasheet_total_kW = N_units * P_ds_u;
    curves.rpm_grid                  = rpm_grid;
    curves.omega_grid_rads           = omega_grid;
    curves.v_family_ms               = v_fam;
    curves.P_mech_vs_rpm_kW          = P_vs_rpm;
    curves.T_mech_vs_rpm_Nm          = T_vs_rpm;
    curves.P_mppt_locus_kW           = P_mppt_locus_kW;
    curves.T_mppt_locus_Nm           = T_mppt_locus_Nm;

    res = struct();
    res.lambda_vec        = lam;
    res.beta_deg          = betas;
    res.Cp_heier          = Cp_heier;
    res.Cp_heier_beta0    = Cp_heier_beta0;
    res.Cp_max_heier      = cp_max_h;
    res.lambda_opt_heier  = lam_opt_h;
    res.Cp_vawt_clean     = Cp_vawt_clean;
    res.Cp_vawt_urban     = Cp_vawt_urban;
    res.Cp_max_vawt_clean = Cp_nom;
    res.Cp_max_vawt_urban = Cp_urb;
    res.urban_derate      = derate;
    res.lambda_opt_vawt   = lam_opt_v;
    res.K_opt_vawt        = K_opt_calc;
    res.A_swept_m2        = A_swept;
    res.R_rotor_m         = R;
    res.rho_air_kgm3      = rho;
    res.curves            = curves;
    res.delhi_mean        = delhi_mean;
end

% =========================================================================
% LOCAL HELPER FUNCTIONS
% =========================================================================

function cp = eval_cp_heier(lam, beta_deg, c)
% Heier / Slootweg canonical Cp(lambda, beta) (Module 4 Eq. 16).
    cp = zeros(size(lam));
    valid = lam > 0.1;
    if ~any(valid)
        return;
    end
    lv = lam(valid);
    inv_li = 1.0 ./ (lv + 0.08 * beta_deg) - 0.035 / ((beta_deg ^ 3) + 1.0);
    cp_v = c(1) * (c(2) * inv_li - c(3) * beta_deg - c(4)) .* exp(-c(5) * inv_li) + c(6) * lv;
    cp(valid) = max(0.0, cp_v);
end

function s = eval_vawt_shape(lam, lam_opt)
% Unimodal H-Darrieus VAWT Cp shape function peaking identically at 1.0
% when lam = lam_opt (synchronized with verify_control_models.py).
    s = zeros(size(lam));
    mask = (lam > 0.2) & (lam < 6.4);
    if any(mask)
        x = lam(mask) / lam_opt;
        s(mask) = max(0.0, (x .^ 2) .* exp(2.0 * (1.0 - x)));
    end
end
