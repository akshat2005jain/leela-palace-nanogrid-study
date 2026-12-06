function pv_out = pv_hourly_8760(hourly, params, pv_kWp_override)
% PV_HOURLY_8760 Exact 8760-hour Solar PV generation model synchronized with
% Module 3 (03_homer_technoecon/run_technoecon_sim.py compute_pv_unit_profile).
%
% Implements:
%   - Solar geometry (Cooper declination, Equation of Time, IST solar time)
%   - Erbs diffuse fraction correlation with Delhi Indo-Gangetic aerosol floor
%     (kd_aerosol_floor = 0.25)
%   - Liu-Jordan isotropic tilted POA transposition (15 deg due South, albedo 0.20)
%   - Exact HOMER Pro Duffie-Beckman NOCT cell temperature (NOCT = 45 C)
%   - Temperature power coefficient (gamma_P_K = -0.0029 /K) & composite
%     derating (f_PV_derate = 0.820)
%   - String inverter efficiency (0.983) and AC inverter clipping (DC/AC = 1.15)
%
% Usage:
%   pv_out = pv_hourly_8760(hourly, params);
%   pv_out = pv_hourly_8760(hourly, params, pv_kWp_override);
%
% Inputs:
%   hourly          - Struct from load_leela_data().hourly (8760x1 fields:
%                     day_of_year, hour, T_amb_C, GHI_Wm2)
%   params          - Struct from extend_nanogrid_params()
%   pv_kWp_override - Optional installed DC capacity [kWp]
%                     (default: params.pv.P_rated_mod3_kWp = 240.0; 0 handled cleanly)
%
% Output struct pv_out:
%   .P_ac_kW           - 8760x1 AC PV power delivered [kW]
%   .P_dc_kW           - 8760x1 DC PV array power before inverter [kW]
%   .POA_Wm2           - 8760x1 Plane-of-Array irradiance on 15 deg S tilt [W/m^2]
%   .T_cell_C          - 8760x1 Cell temperature [deg C]
%   .E_annual_kWh      - Annual AC PV energy generation [kWh/yr]
%   .CF_pct            - Annual AC capacity factor [%]
%   .PR_pct            - IEC 61724 Performance Ratio [%]
%   .P_unit_kW_per_kWp - 8760x1 Unit AC PV output per 1 kWp installed [kW/kWp]
%
% Benchmark Lock (Module 3 DS1/DS2/DS3 @ 240.0 kWp):
%   E_annual_kWh = 348,202.29 kWh/yr
%
% Compatible with MATLAB R2022b+ and GNU Octave 10.3.0 (pure .m code).

    if nargin < 2 || isempty(params)
        params = extend_nanogrid_params(struct(), true);
    end
    if nargin < 3 || isempty(pv_kWp_override)
        pv_kWp = params.pv.P_rated_mod3_kWp;
    else
        pv_kWp = double(pv_kWp_override);
    end

    % Extract hourly vectors as column vectors
    ghi_vec = hourly.GHI_Wm2(:);
    ta_vec  = hourly.T_amb_C(:);
    doy_vec = hourly.day_of_year(:);
    hr_vec  = hourly.hour(:);
    n_hrs   = numel(ghi_vec);

    % Extract locked site & PV physics parameters
    deg2r      = pi / 180.0;
    lat_r      = params.grid.site_lat_deg * deg2r;
    lon_deg    = params.grid.site_lon_deg;
    ist_merid  = params.grid.ist_meridian_deg;

    tilt_r     = params.pv.tilt_deg * deg2r;
    eta_stc    = params.pv.eta_stc;
    alpha_p    = params.pv.gamma_P_K;
    tau_alpha  = params.pv.tau_alpha;
    noct_diff  = params.pv.mod_NOCT_C - 20.0;
    f_pv       = params.pv.f_PV_derate;
    inv_eff    = params.pv.eta_boost;
    ac_clip_u  = 1.0 / params.pv.dc_ac_ratio;
    albedo     = params.pv.albedo;
    kd_floor   = params.pv.kd_aerosol_floor;

    % Pre-allocate 8760x1 arrays
    POA_Wm2    = zeros(n_hrs, 1);
    T_cell_C   = ta_vec;
    P_unit_dc  = zeros(n_hrs, 1);
    P_unit_ac  = zeros(n_hrs, 1);

    % Vectorized solar geometry & transposition over daytime hours (GHI > 0)
    day_idx = find(ghi_vec > 0.0);
    if ~isempty(day_idx)
        ghi = ghi_vec(day_idx);
        t_a = ta_vec(day_idx);
        doy = doy_vec(day_idx);
        hr  = hr_vec(day_idx);

        decl  = (23.45 * sin((360.0 * (284.0 + doy) / 365.0) * deg2r)) * deg2r;
        b     = (360.0 * (doy - 81.0) / 364.0) * deg2r;
        eot   = 9.87 * sin(2.0 * b) - 7.53 * cos(b) - 1.5 * sin(b);
        lst   = (hr + 0.5) + (4.0 * (lon_deg - ist_merid) + eot) / 60.0;
        ha    = (15.0 * (lst - 12.0)) * deg2r;
        cos_z = sin(lat_r) * sin(decl) + cos(lat_r) * cos(decl) .* cos(ha);

        % Low-sun fallback (cos_z <= 0.05): poa = ghi
        poa = ghi;
        hi_sun = cos_z > 0.05;
        if any(hi_sun)
            cz   = cos_z(hi_sun);
            dc   = decl(hi_sun);
            ha_h = ha(hi_sun);
            doy_h = doy(hi_sun);
            g_h  = ghi(hi_sun);

            cos_theta = sin(lat_r - tilt_r) * sin(dc) + ...
                        cos(lat_r - tilt_r) * cos(dc) .* cos(ha_h);
            rb = max(0.0, min(2.5, cos_theta ./ cz));

            g0 = 1367.0 * (1.0 + 0.033 * cos((360.0 * doy_h / 365.0) * deg2r)) .* cz;
            kt = min(0.85, max(0.0, g_h ./ max(1.0, g0)));

            % Erbs diffuse fraction correlation
            kd = 0.165 * ones(size(kt));
            m1 = kt <= 0.22;
            m2 = (~m1) & (kt <= 0.80);
            kd(m1) = 1.0 - 0.09 * kt(m1);
            kt2    = kt(m2);
            kd(m2) = 0.9511 - 0.1604 * kt2 + 4.388 * (kt2 .^ 2) ...
                     - 16.638 * (kt2 .^ 3) + 12.336 * (kt2 .^ 4);

            % Delhi Indo-Gangetic aerosol diffuse floor (Module 1 Sec 1.3 & Mod 3)
            kd = max(kd_floor, min(1.0, kd));

            gb = g_h .* (1.0 - kd);
            gd = g_h .* kd;

            % Liu-Jordan isotropic sky + ground reflection
            poa(hi_sun) = gb .* rb ...
                        + gd * (1.0 + cos(tilt_r)) / 2.0 ...
                        + g_h * albedo * (1.0 - cos(tilt_r)) / 2.0;
        end

        gt_kw = poa / 1000.0;

        % Exact HOMER Pro Duffie-Beckman NOCT cell temperature
        num = t_a + noct_diff * (gt_kw / 0.8) * (1.0 - eta_stc * (1.0 - alpha_p * 25.0) / tau_alpha);
        den = 1.0 + noct_diff * (gt_kw / 0.8) * (alpha_p * eta_stc / tau_alpha);
        tc  = num ./ den;

        p_dc_u = max(0.0, f_pv * gt_kw .* (1.0 + alpha_p * (tc - 25.0)));
        p_ac_u = min(ac_clip_u, max(0.0, p_dc_u * inv_eff));

        POA_Wm2(day_idx)   = poa;
        T_cell_C(day_idx)  = tc;
        P_unit_dc(day_idx) = p_dc_u;
        P_unit_ac(day_idx) = p_ac_u;
    end

    % Scale cleanly to pv_kWp_override (handles 0 cleanly with zero NaNs)
    POA_annual_kWh_m2 = sum(POA_Wm2) / 1000.0;
    GHI_annual_kWh_m2 = sum(max(0.0, ghi_vec)) / 1000.0;

    if pv_kWp <= 0.0
        pv_kWp_eff        = 0.0;
        P_dc_kW           = zeros(n_hrs, 1);
        P_ac_kW           = zeros(n_hrs, 1);
        E_annual_kWh      = 0.0;
        CF_pct            = 0.0;
        PR_pct            = 0.0;
        specific_yield    = 0.0;
        clipping_loss_kWh = 0.0;
        P_inv_limit_kW    = 0.0;
    else
        pv_kWp_eff        = pv_kWp;
        P_dc_kW           = pv_kWp_eff * P_unit_dc;
        P_ac_kW           = pv_kWp_eff * P_unit_ac;
        E_annual_kWh      = sum(P_ac_kW);
        CF_pct            = 100.0 * E_annual_kWh / (pv_kWp_eff * n_hrs);
        specific_yield    = E_annual_kWh / pv_kWp_eff;
        if POA_annual_kWh_m2 > 0.0
            PR_pct = 100.0 * specific_yield / POA_annual_kWh_m2;
        else
            PR_pct = 0.0;
        end
        P_ac_unclipped    = P_dc_kW * inv_eff;
        clipping_loss_kWh = sum(max(0.0, P_ac_unclipped - P_ac_kW));
        P_inv_limit_kW    = pv_kWp_eff * ac_clip_u;
    end

    if ~isempty(day_idx)
        mean_day_Tc = mean(T_cell_C(day_idx));
    else
        mean_day_Tc = mean(T_cell_C);
    end

    pv_out = struct();
    pv_out.P_ac_kW                = P_ac_kW;
    pv_out.P_dc_kW                = P_dc_kW;
    pv_out.POA_Wm2                = POA_Wm2;
    pv_out.T_cell_C               = T_cell_C;
    pv_out.E_annual_kWh           = E_annual_kWh;
    pv_out.CF_pct                 = CF_pct;
    pv_out.PR_pct                 = PR_pct;
    pv_out.P_unit_kW_per_kWp      = P_unit_ac;
    pv_out.pv_kWp                 = pv_kWp_eff;
    pv_out.P_inv_ac_limit_kW      = P_inv_limit_kW;
    pv_out.POA_annual_kWh_m2      = POA_annual_kWh_m2;
    pv_out.GHI_annual_kWh_m2      = GHI_annual_kWh_m2;
    pv_out.mean_daytime_T_cell_C  = mean_day_Tc;
    pv_out.specific_yield_kWh_kWp = specific_yield;
    pv_out.clipping_loss_kWh      = clipping_loss_kWh;
end
