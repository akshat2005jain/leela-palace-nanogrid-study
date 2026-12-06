function wt_out = wind_hourly_8760(hourly, params, wind_kW_override)
% WIND_HOURLY_8760 Exact 8760-hour Urban Wind VAWT generation model
% synchronized with Module 3 (03_homer_technoecon/run_technoecon_sim.py
% interp_wt_5kw & compute_wind_unit_profile).
%
% Implements:
%   - Hellmann power-law vertical wind shear scaling from 38 m hotel roof
%     to 42 m VAWT hub height (alpha_shear = 0.28)
%   - Site elevation (216 m AMSL) & hourly ambient temperature air-density
%     correction (rho_air / 1.225)
%   - Piecewise linear Aeolos-V 5 kW VAWT manufacturer power curve
%     (cut-in 2.5 m/s, rated 11.0 m/s, cut-out 25.0 m/s)
%   - Urban rooftop turbulence derating (0.75) and PMG/inverter efficiency (0.94)
%   - Exact linear scaling to wind_kW_override (default 15.0 kW = 3 x 5 kW)
%
% Usage:
%   wt_out = wind_hourly_8760(hourly, params);
%   wt_out = wind_hourly_8760(hourly, params, wind_kW_override);
%
% Inputs:
%   hourly           - Struct from load_leela_data().hourly (8760x1 fields:
%                      wind_roof_ms, T_amb_C)
%   params           - Struct from extend_nanogrid_params()
%   wind_kW_override - Optional installed rated wind capacity [kW]
%                      (default: params.wind.P_rated_total_kW = 15.0; 0 handled cleanly)
%
% Output struct wt_out:
%   .P_ac_kW          - 8760x1 AC wind power delivered [kW]
%   .v_hub_ms         - 8760x1 Hub-height wind speed at 42 m [m/s]
%   .E_annual_kWh     - Annual AC wind energy generation [kWh/yr]
%   .CF_pct           - Annual AC capacity factor [%]
%   .P_unit_kW_per_kW - 8760x1 Unit AC wind output per 1 kW rated [kW/kW]
%
% Benchmark Lock (Module 3 DS2/DS3 @ 15.0 kW):
%   E_annual_kWh = 8,691.01 kWh/yr (CF = 6.61%)
%
% Compatible with MATLAB R2022b+ and GNU Octave 10.3.0 (pure .m code).

    if nargin < 2 || isempty(params)
        params = extend_nanogrid_params(struct(), true);
    end
    if nargin < 3 || isempty(wind_kW_override)
        wind_kW = params.wind.P_rated_total_kW;
    else
        wind_kW = double(wind_kW_override);
    end

    w = params.wind;
    v_roof = hourly.wind_roof_ms(:);
    t_amb  = hourly.T_amb_C(:);
    n_hrs  = numel(v_roof);

    % Barometric pressure at New Delhi elevation (216 m AMSL)
    elev_m    = params.grid.elev_m;
    p_atm     = 101325.0 * ((1.0 - 2.25577e-5 * elev_m) ^ 5.25588);
    hub_scale = (w.hub_height_m / w.roof_ref_m) ^ w.alpha_shear;
    urb_elec  = w.urban_derate * w.eta_conv;
    unit_rat  = w.P_unit_kW;
    rho_0     = w.rho_air_sea_level;

    % Hub-height wind speed & hourly air density
    v_hub_ms = v_roof * hub_scale;
    rho_air  = p_atm ./ (287.05 * (t_amb + 273.15));

    % Piecewise linear Aeolos-V 5 kW power curve (exact match to interp_wt_5kw)
    p_5kw_raw = interp1(w.curve_v, w.curve_p_kW, v_hub_ms, 'linear', 0.0);
    p_5kw_raw(v_hub_ms < w.v_cut_in | v_hub_ms > w.v_cut_out) = 0.0;

    p_5kw = p_5kw_raw .* (rho_air / rho_0) * urb_elec;
    P_unit_kW_per_kW = p_5kw / unit_rat;

    % Scale cleanly to wind_kW_override (handles 0 cleanly with zero NaNs)
    if wind_kW <= 0.0
        wind_kW_eff  = 0.0;
        P_ac_kW      = zeros(n_hrs, 1);
        E_annual_kWh = 0.0;
        CF_pct       = 0.0;
        active_hrs   = 0;
    else
        wind_kW_eff  = wind_kW;
        P_ac_kW      = wind_kW_eff * P_unit_kW_per_kW;
        E_annual_kWh = sum(P_ac_kW);
        CF_pct       = 100.0 * E_annual_kWh / (wind_kW_eff * n_hrs);
        active_hrs   = sum(P_ac_kW > 0.0);
    end

    wt_out = struct();
    wt_out.P_ac_kW           = P_ac_kW;
    wt_out.v_hub_ms          = v_hub_ms;
    wt_out.E_annual_kWh      = E_annual_kWh;
    wt_out.CF_pct            = CF_pct;
    wt_out.P_unit_kW_per_kW  = P_unit_kW_per_kW;
    wt_out.wind_kW           = wind_kW_eff;
    wt_out.rho_air_kgm3      = rho_air;
    wt_out.hub_scale         = hub_scale;
    wt_out.mean_v_hub_ms     = mean(v_hub_ms);
    wt_out.mean_rho_air_kgm3 = mean(rho_air);
    wt_out.active_hours      = active_hrs;
    wt_out.active_pct        = 100.0 * active_hrs / n_hrs;
end
