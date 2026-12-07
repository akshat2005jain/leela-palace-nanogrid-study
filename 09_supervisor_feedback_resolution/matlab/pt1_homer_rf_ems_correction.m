function res = pt1_homer_rf_ems_correction(opts)
% PT1_HOMER_RF_EMS_CORRECTION Supervisor Feedback Point 1 resolution:
% HOMER Pro Search Space, Rooftop PV Area Proof, 3-Track >50% Renewable
% Fraction & Wind Scaling Study, and Storage-Prioritized Load Following
% (LF_STORAGE_FIRST) vs. Naive LF vs. HPD EMS Comparison.
%
% Usage:
%   res = pt1_homer_rf_ems_correction();
%   res = pt1_homer_rf_ems_correction(struct('verbose', true, 'save_fig', true));
%
% Reuses 08_matlab_nanogrid_suite/ read-only via addpath/startup_nanogrid(true).
% Exports:
%   09_supervisor_feedback_resolution/results/tables/pt1_rf_tracks_and_homer_space.csv
%   09_supervisor_feedback_resolution/results/figures/fig_pt1_rf_scaling_and_ems.png
%
% Compatible with MATLAB R2022b+ and GNU Octave 10.3.0 (pure .m, zero toolboxes).

    if nargin < 1 || isempty(opts)
        opts = struct();
    end
    verbose  = get_opt(opts, 'verbose',  true);
    save_csv = get_opt(opts, 'save_csv', true);
    save_fig = get_opt(opts, 'save_fig', true);

    % ---------------------------------------------------------------------
    % 1. Resolve Paths & Initialize Locked 08_matlab_nanogrid_suite Read-Only
    % ---------------------------------------------------------------------
    this_dir  = fileparts(mfilename('fullpath'));
    fb_root   = fileparts(this_dir);
    repo_root = fileparts(fb_root);
    suite_dir = fullfile(repo_root, '08_matlab_nanogrid_suite');

    if exist('startup_nanogrid', 'file') ~= 2
        addpath(suite_dir);
    end
    startup_nanogrid(true);

    out_tables = fullfile(fb_root, 'results', 'tables');
    out_figs   = fullfile(fb_root, 'results', 'figures');
    if exist(out_tables, 'dir') ~= 7; mkdir(out_tables); end
    if exist(out_figs, 'dir') ~= 7;   mkdir(out_figs);   end

    csv_path = fullfile(out_tables, 'pt1_rf_tracks_and_homer_space.csv');
    fig_path = fullfile(out_figs,   'fig_pt1_rf_scaling_and_ems.png');

    % Load locked canonical parameters & 8,760h dataset
    params = extend_nanogrid_params(struct('quiet', true), true);
    data   = load_leela_data(repo_root);
    hourly = data.hourly;

    E_load_hotel_kWh = sum(hourly.load_kW);     % 6,184,561.34 kWh/yr
    P_load_avg_kW    = mean(hourly.load_kW);    % 706.00 kW
    P_load_peak_kW   = max(hourly.load_kW);     % 1,119.83 kW
    P_load_min_kW    = min(hourly.load_kW);     % 372.28 kW

    % Unit solar & wind profiles via locked 08_matlab_nanogrid_suite engines
    pv_roof_u_out = pv_hourly_8760(hourly, params, 1.0);
    pv_roof_u     = pv_roof_u_out.P_unit_kW_per_kWp(:);
    SY_roof       = pv_roof_u_out.E_annual_kWh; % 1,450.84 kWh/kWp/yr

    wt_urb_u_out  = wind_hourly_8760(hourly, params, 1.0);
    wt_urb_u      = wt_urb_u_out.P_unit_kW_per_kW(:);
    SY_wt_urb     = wt_urb_u_out.E_annual_kWh;  % 579.40 kWh/kW/yr (6.61% CF)
    CF_wt_urb_pct = wt_urb_u_out.CF_pct;

    % Multi-surface PV unit profiles (exact solar geometry via pv_hourly_8760)
    % 1) South/West Facade BIPV (vertical 90 deg tilt, slight urban shading derate 0.78)
    p_fac = params;
    p_fac.pv.tilt_deg    = 90.0;
    p_fac.pv.f_PV_derate = 0.78;
    pv_fac_u_out = pv_hourly_8760(hourly, p_fac, 1.0);
    pv_fac_u     = pv_fac_u_out.P_unit_kW_per_kWp(:);
    SY_fac       = pv_fac_u_out.E_annual_kWh;
    fac_derate_ratio = SY_fac / SY_roof;

    % 2) On-Site Parking Carport Canopy (10 deg tilt, standard derate 0.82)
    p_car = params;
    p_car.pv.tilt_deg = 10.0;
    pv_car_u_out = pv_hourly_8760(hourly, p_car, 1.0);
    pv_car_u     = pv_car_u_out.P_unit_kW_per_kWp(:);
    SY_car       = pv_car_u_out.E_annual_kWh;

    % 3) DERC Green Energy Open-Access / Group-Captive Utility Solar
    %    (28 deg latitude tilt, utility derate 0.84, 5% STU/wheeling loss)
    p_oa = params;
    p_oa.pv.tilt_deg    = 28.0;
    p_oa.pv.f_PV_derate = 0.84 * 0.95;
    pv_oa_u_out = pv_hourly_8760(hourly, p_oa, 1.0);
    pv_oa_u     = pv_oa_u_out.P_unit_kW_per_kWp(:);
    SY_oa       = pv_oa_u_out.E_annual_kWh;

    % 4) Commercial Open-Site Hybrid Wind (DERC Open-Access Class-III corridor:
    %    80 m hub height open terrain, urban_derate=0.95 vs 0.75 rooftop,
    %    mean hub speed ~5.71 m/s -> ~24.7% CF)
    p_wcom = params;
    p_wcom.wind.urban_derate = 0.95;
    h_wcom = hourly;
    h_wcom.wind_roof_ms = hourly.wind_roof_ms * 1.55;
    wt_com_u_out  = wind_hourly_8760(h_wcom, p_wcom, 1.0);
    wt_com_u      = wt_com_u_out.P_unit_kW_per_kW(:);
    SY_wt_com     = wt_com_u_out.E_annual_kWh;
    CF_wt_com_pct = wt_com_u_out.CF_pct;

    % ---------------------------------------------------------------------
    % 2. Rooftop PV Area & Search-Space Mathematical Derivation
    % ---------------------------------------------------------------------
    % Locked Leela Palace roof geometry:
    %   414 x 580 Wp Jinko TOPCon (2.278m x 1.134m = 2.583 m^2), eta = 22.45%
    %   Active module area = 414 * 2.583 = 1,069.36 m^2 (~1,069.4 m^2)
    %   Gross usable roof area @ GCR = 0.68 -> 1,572.59 m^2 (~1,572 m^2)
    mod_Wp       = 580.0;
    mod_area_m2  = params.pv.mod_area_m2;     % 2.583 m^2
    eta_leela    = params.pv.eta_stc;         % 0.2245
    gcr_leela    = params.pv.gcr;             % 0.68
    n_mod_leela  = 414;
    A_act_leela  = n_mod_leela * mod_area_m2; % 1,069.362 m^2
    A_gr_leela   = 1572.0;                    % Locked usable gross roof [m^2]
    P_leela_disc = n_mod_leela * mod_Wp / 1000.0;  % 240.12 kWp
    P_leela_cont = A_gr_leela * gcr_leela * eta_leela; % 239.98 kWp
    E_pv_240_kWh = 240.0 * SY_roof;           % 348,202.29 kWh/yr
    RF_pv_only_pct = 100.0 * E_pv_240_kWh / E_load_hotel_kWh; % 5.630%

    % Theoretical rooftop-only area required for 50% RF on whole hotel (zero curtailment lower bound)
    P_pv_for_50rf_kWp = (0.50 * E_load_hotel_kWh) / SY_roof;          % 2,131.37 kWp
    A_act_for_50rf_m2 = P_pv_for_50rf_kWp / eta_leela;                % 9,493.86 m^2
    A_gr_for_50rf_m2  = A_act_for_50rf_m2 / gcr_leela;                % 13,961.56 m^2
    roof_mult_50rf    = A_gr_for_50rf_m2 / A_gr_leela;                % 8.88x usable roof!

    % Evaluate parametric rooftop sizing cases (Leela 1,572 m^2 + Template 1,000 m^2 + eta sweep)
    area_cases = { ...
        'Leela_Locked_1572m2_GCR068_2245', 1572.0, 0.68, 0.2245, 'Locked Leela Palace Roof (414 x 580 Wp TOPCon)'; ...
        'Template_1000m2_GCR068_2245',     1000.0, 0.68, 0.2245, 'Supervisor 1,000 m2 Template (GCR=0.68, TOPCon 22.45%)'; ...
        'Template_1000m2_GCR075_2245',     1000.0, 0.75, 0.2245, 'Supervisor 1,000 m2 Template (GCR=0.75, TOPCon 22.45%)'; ...
        'Template_1000m2_GCR068_2000',     1000.0, 0.68, 0.2000, 'Supervisor 1,000 m2 Template (GCR=0.68, PERC 20.0%)'; ...
        'Template_1000m2_GCR075_2000',     1000.0, 0.75, 0.2000, 'Supervisor 1,000 m2 Template (GCR=0.75, PERC 20.0%)'; ...
        'Template_1000m2_GCR075_2250',     1000.0, 0.75, 0.2250, 'Supervisor 1,000 m2 Template (GCR=0.75, High-Eff 22.5%)'; ...
        'Hypothetical_50RF_RoofOnly',      A_gr_for_50rf_m2, 0.68, 0.2245, 'Roof Area Needed for 50% Hotel RF (8.88x Actual Roof!)' ...
    };
    n_ac = size(area_cases, 1);
    area_tbl = repmat(struct('id', '', 'A_gross_m2', 0, 'GCR', 0, 'A_active_m2', 0, ...
                             'eta_stc', 0, 'P_kWp', 0, 'n_mod_580W', 0, ...
                             'E_ann_kWh', 0, 'hotel_share_pct', 0, 'note', ''), n_ac, 1);
    for k = 1:n_ac
        Ag  = area_cases{k, 2};
        gcr = area_cases{k, 3};
        eta = area_cases{k, 4};
        Aa  = Ag * gcr;
        Pk  = Aa * eta * 1.0; % G_STC = 1.0 kW/m^2
        if k == 1
            % Lock exact discrete Leela Palace 414-module geometry
            Aa = A_act_leela;
            Pk = P_leela_disc;
        end
        nm  = floor(Aa / mod_area_m2);
        Ea  = Pk * SY_roof;
        area_tbl(k).id              = area_cases{k, 1};
        area_tbl(k).A_gross_m2      = Ag;
        area_tbl(k).GCR             = gcr;
        area_tbl(k).A_active_m2     = Aa;
        area_tbl(k).eta_stc         = eta;
        area_tbl(k).P_kWp           = Pk;
        area_tbl(k).n_mod_580W      = nm;
        area_tbl(k).E_ann_kWh       = Ea;
        area_tbl(k).hotel_share_pct = 100.0 * Ea / E_load_hotel_kWh;
        area_tbl(k).note            = area_cases{k, 5};
    end

    % ---------------------------------------------------------------------
    % 3. 3-Track Renewable Fraction Study (Live 8,760h Simulations)
    % ---------------------------------------------------------------------
    % Baseline Grid-Only (Whole Hotel)
    cfg_grid = struct('name', 'Grid-Only Baseline (Whole Hotel)', ...
                      'pv_kWp', 0.0, 'wind_kW', 0.0, 'bess_kWh', 0.0, 'bess_kW', 0.0, ...
                      'phs_case', 'none', 'dispatch_mode', 'LF', ...
                      'pv_unit_ac', pv_roof_u, 'wt_unit_ac', wt_urb_u, ...
                      'run_outage_sim', false, 'run_rainflow', false, 'return_timeseries', false);
    r_grid = sim_nanogrid_8760h(cfg_grid, data, params);

    % Track A: Locked Rooftop-Capped Leela Palace (DS3-HPD)
    cfg_trA = struct('name', 'Track A: Locked Rooftop DS3 (HPD)', ...
                     'pv_kWp', 240.0, 'wind_kW', 15.0, 'bess_kWh', 400.0, 'bess_kW', 200.0, ...
                     'phs_case', 'case1', 'dispatch_mode', 'HPD', ...
                     'pv_unit_ac', pv_roof_u, 'wt_unit_ac', wt_urb_u, ...
                     'run_outage_sim', false, 'run_rainflow', false, 'return_timeseries', true, ...
                     'baseline_bill_inr', r_grid.ann_bill_inr, 'baseline_cf', r_grid.sys_cf, ...
                     'baseline_npc_inr', r_grid.npc_inr, 'baseline_co2_t_yr', r_grid.co2_gross_t_yr);
    r_trA = sim_nanogrid_8760h(cfg_trA, data, params);

    % Track B Parameters (DERC Green Energy Open-Access 2023 + Commercial Utility Wind CAPEX)
    p_trB = params;
    p_trB.wind.capex_per_kW       = 70000.0; % Commercial utility wind INR 70k/kW (~$828/kW)
    p_trB.wind.om_frac            = 0.020;
    p_trB.wind.om_per_kW_yr       = 1400.0;
    p_trB.econ.net_metering_cap_kW = 1500.0; % DERC GEOA Open-Access banking limit [kW]

    % Track B1: Whole-Hotel >50% RF (240 Roof + 300 Facade + 200 Carport + 2,000 OA = 2,740 kWp PV
    %           + 200 kW Commercial Hybrid Wind + 2,000 kWh / 700 kW BESS + Pool-PHS Case 1)
    pv_B1_kWp = 240.0 + 300.0 + 200.0 + 2000.0; % 2,740 kWp
    pv_B1_u   = (240.0 * pv_roof_u + 300.0 * pv_fac_u + 200.0 * pv_car_u + 2000.0 * pv_oa_u) / pv_B1_kWp;
    cfg_trB1  = struct('name', 'Track B1: Whole-Hotel >50% RF (PHS C1, HPD)', ...
                       'pv_kWp', pv_B1_kWp, 'wind_kW', 200.0, 'bess_kWh', 2000.0, 'bess_kW', 700.0, ...
                       'phs_case', 'case1', 'dispatch_mode', 'HPD', ...
                       'pv_unit_ac', pv_B1_u, 'wt_unit_ac', wt_com_u, ...
                       'run_outage_sim', false, 'run_rainflow', false, 'return_timeseries', true, ...
                       'baseline_bill_inr', r_grid.ann_bill_inr, 'baseline_cf', r_grid.sys_cf, ...
                       'baseline_npc_inr', r_grid.npc_inr, 'baseline_co2_t_yr', r_grid.co2_gross_t_yr);
    r_trB1 = sim_nanogrid_8760h(cfg_trB1, data, p_trB);

    % Track B1-StrictNM: Identical hardware under strict 500 kW statutory net-metering cap
    p_trB_nm = p_trB;
    p_trB_nm.econ.net_metering_cap_kW = 500.0;
    cfg_trB1_nm = cfg_trB1;
    cfg_trB1_nm.name = 'Track B1-NM500: Whole-Hotel >50% RF (500 kW Cap)';
    cfg_trB1_nm.return_timeseries = false;
    r_trB1_nm = sim_nanogrid_8760h(cfg_trB1_nm, data, p_trB_nm);

    % Track B2: Whole-Hotel High-RF Portfolio (~60% RF)
    %           (240 Roof + 300 Facade + 200 Carport + 2,200 OA = 2,940 kWp PV
    %           + 250 kW Commercial Hybrid Wind + 2,500 kWh / 800 kW BESS + Pool-PHS Case 3)
    pv_B2_kWp = 240.0 + 300.0 + 200.0 + 2200.0; % 2,940 kWp
    pv_B2_u   = (240.0 * pv_roof_u + 300.0 * pv_fac_u + 200.0 * pv_car_u + 2200.0 * pv_oa_u) / pv_B2_kWp;
    cfg_trB2  = struct('name', 'Track B2: Whole-Hotel ~60% RF (PHS C3, HPD)', ...
                       'pv_kWp', pv_B2_kWp, 'wind_kW', 250.0, 'bess_kWh', 2500.0, 'bess_kW', 800.0, ...
                       'phs_case', 'case3', 'dispatch_mode', 'HPD', ...
                       'pv_unit_ac', pv_B2_u, 'wt_unit_ac', wt_com_u, ...
                       'run_outage_sim', false, 'run_rainflow', false, 'return_timeseries', true, ...
                       'baseline_bill_inr', r_grid.ann_bill_inr, 'baseline_cf', r_grid.sys_cf, ...
                       'baseline_npc_inr', r_grid.npc_inr, 'baseline_co2_t_yr', r_grid.co2_gross_t_yr);
    r_trB2 = sim_nanogrid_8760h(cfg_trB2, data, p_trB);

    % Track C: Dedicated Bus-A Critical-Load Nanogrid Feeder (185 kW avg = 1,620,600 kWh/yr)
    lm_busA = 185.0 / P_load_avg_kW;
    cfg_gridA = struct('name', 'Bus-A Grid-Only Baseline (185 kW)', ...
                       'pv_kWp', 0.0, 'wind_kW', 0.0, 'bess_kWh', 0.0, 'bess_kW', 0.0, ...
                       'phs_case', 'none', 'dispatch_mode', 'LF', 'load_mult', lm_busA, ...
                       'pv_unit_ac', pv_roof_u, 'wt_unit_ac', wt_urb_u, ...
                       'run_outage_sim', false, 'run_rainflow', false, 'return_timeseries', false);
    r_gridA = sim_nanogrid_8760h(cfg_gridA, data, params);

    % Track C1: Bus-A with Locked Rooftop 240 kWp + 15 kW VAWT + 400 kWh BESS + PHS C1
    cfg_trC1 = struct('name', 'Track C1: Bus-A Locked On-Site (240 kWp + 15 kW)', ...
                      'pv_kWp', 240.0, 'wind_kW', 15.0, 'bess_kWh', 400.0, 'bess_kW', 200.0, ...
                      'phs_case', 'case1', 'dispatch_mode', 'HPD', 'load_mult', lm_busA, ...
                      'pv_unit_ac', pv_roof_u, 'wt_unit_ac', wt_urb_u, ...
                      'run_outage_sim', false, 'run_rainflow', false, 'return_timeseries', false, ...
                      'baseline_bill_inr', r_gridA.ann_bill_inr, 'baseline_cf', r_gridA.sys_cf, ...
                      'baseline_npc_inr', r_gridA.npc_inr, 'baseline_co2_t_yr', r_gridA.co2_gross_t_yr);
    r_trC1 = sim_nanogrid_8760h(cfg_trC1, data, params);

    % Track C2: Bus-A 100% On-Site >50% RF (240 Roof + 300 Facade + 300 Carport/Canopy = 840 kWp
    %           + 50 kW Perimeter VAWT + 1,000 kWh / 300 kW BESS + Pool-PHS Case 1)
    pv_C2_kWp = 240.0 + 300.0 + 300.0; % 840 kWp 100% on-site
    pv_C2_u   = (240.0 * pv_roof_u + 300.0 * pv_fac_u + 300.0 * pv_car_u) / pv_C2_kWp;
    cfg_trC2  = struct('name', 'Track C2: Bus-A 100% On-Site >50% RF (840 kWp + 50 kW)', ...
                       'pv_kWp', pv_C2_kWp, 'wind_kW', 50.0, 'bess_kWh', 1000.0, 'bess_kW', 300.0, ...
                       'phs_case', 'case1', 'dispatch_mode', 'HPD', 'load_mult', lm_busA, ...
                       'pv_unit_ac', pv_C2_u, 'wt_unit_ac', wt_urb_u, ...
                       'run_outage_sim', false, 'run_rainflow', false, 'return_timeseries', false, ...
                       'baseline_bill_inr', r_gridA.ann_bill_inr, 'baseline_cf', r_gridA.sys_cf, ...
                       'baseline_npc_inr', r_gridA.npc_inr, 'baseline_co2_t_yr', r_gridA.co2_gross_t_yr);
    r_trC2 = sim_nanogrid_8760h(cfg_trC2, data, params);

    % ---------------------------------------------------------------------
    % 4. Wind Scaling Sensitivity (Urban VAWT 6.61% CF vs. Open-Access 24.7% CF)
    % ---------------------------------------------------------------------
    wind_caps_kW = [3, 15, 50, 100, 150, 200, 250];
    n_ws = numel(wind_caps_kW);
    wind_sens = struct();
    wind_sens.cap_kW          = wind_caps_kW(:);
    wind_sens.urb_E_kWh       = wind_caps_kW(:) * SY_wt_urb;
    wind_sens.urb_share_pct   = 100.0 * wind_sens.urb_E_kWh / E_load_hotel_kWh;
    wind_sens.urb_CF_pct      = repmat(CF_wt_urb_pct, n_ws, 1);
    wind_sens.com_E_kWh       = wind_caps_kW(:) * SY_wt_com;
    wind_sens.com_share_pct   = 100.0 * wind_sens.com_E_kWh / E_load_hotel_kWh;
    wind_sens.com_CF_pct      = repmat(CF_wt_com_pct, n_ws, 1);

    % ---------------------------------------------------------------------
    % 5. Storage-Prioritized Load Following (LF_STORAGE_FIRST) vs. LF vs. HPD
    % ---------------------------------------------------------------------
    % Track A (Locked 240 kWp + 15 kW + 400 kWh + PHS C1):
    cfg_trA_lf = cfg_trA;
    cfg_trA_lf.name = 'Track A: Naive LF (HOMER Default)';
    cfg_trA_lf.dispatch_mode = 'LF';
    cfg_trA_lf.return_timeseries = true;
    r_trA_lf = sim_nanogrid_8760h(cfg_trA_lf, data, params);

    r_trA_lfsf = run_lf_storage_first_8760h(cfg_trA, pv_roof_u, wt_urb_u, data, params);

    % Track B1 (2,740 kWp + 200 kW + 2,000 kWh / 700 kW + PHS C1):
    cfg_trB1_lf = cfg_trB1;
    cfg_trB1_lf.name = 'Track B1: Naive LF (HOMER Default)';
    cfg_trB1_lf.dispatch_mode = 'LF';
    cfg_trB1_lf.return_timeseries = true;
    r_trB1_lf = sim_nanogrid_8760h(cfg_trB1_lf, data, p_trB);

    r_trB1_lfsf = run_lf_storage_first_8760h(cfg_trB1, pv_B1_u, wt_com_u, data, p_trB);

    % ---------------------------------------------------------------------
    % 6. HOMER Pro Optimizer Search-Space Configuration Table
    % ---------------------------------------------------------------------
    homer_space = { ...
        'Solar_PV_OnSite_Rooftop',  'kWp', 0,    240,  40,   240,  'Locked 1,572 m2 roof @ GCR=0.68, eta=22.45% (414x580Wp)'; ...
        'Solar_PV_Facade_Carport',  'kWp', 0,    600,  100,  500,  '300 kWp S/W Facade BIPV (90 deg) + 200-300 kWp Carport'; ...
        'Solar_PV_DERC_OpenAccess', 'kWp', 0,    2600, 200,  2000, 'Group-Captive / DERC GEOA Utility Solar (28 deg, 5% wheeling)'; ...
        'Wind_Urban_VAWT_OnSite',   'kW',  0,    50,   5,    15,   'Aeolos-V 5 kW VAWTs (Delhi 6.61% CF; Bus-A / demo)'; ...
        'Wind_Commercial_Hybrid',   'kW',  0,    300,  50,   200,  'Open-Access Class-III Wind (24.67% CF; evening complementarity)'; ...
        'LiFePO4_BESS_Energy',      'kWh', 400,  3000, 200,  2000, 'Track A: 400 kWh; Track B >50% RF: 2,000-2,500 kWh (15-90% SOC)'; ...
        'BESS_Bidirectional_PCS',   'kW',  200,  1000, 100,  700,  '0.35C-0.50C continuous; >=200 kW for 185 kW Tier-1 Bus A'; ...
        'Pool_PHS_Storage',         'm3',  0,    500,  90,   90,   'Case 1: 90 m3 (6.22 kWh, 43.9% RTE); Case 3: 500 m3 (40.96 kWh)'; ...
        'Min_Renewable_Fraction',   '%',   50,   70,   5,    55,   'HOMER Optimizer Constraints -> Minimum Renewable Fraction >= 50%'; ...
        'Max_Annual_Cap_Shortage',  '%',   0,    0,    0,    0,    'Strict 0% grid-connected LPSP; Tier-1 islanding >= 1.5 h'; ...
        'Dispatch_Strategy',        'mode',0,    0,    0,    0,    'Enable HPD (Peak Shaving + ToD) & LF_STORAGE_FIRST (disable naive LF)'; ...
        'NDMC_ToD_Tariff_Schedule', 'INR', 9.09, 13.63, 2.27, 11.36, 'Off-Peak 9.09 / Normal 11.36 / Peak 13.63 INR/kWh + 325 INR/kVA/mo' ...
    };

    % ---------------------------------------------------------------------
    % 7. Export Consolidated RFC-4180 CSV Table
    % ---------------------------------------------------------------------
    track_list = { ...
        'Grid_Only_Hotel',   'Baseline',    r_grid,      'Whole Hotel (6,184.6 MWh/yr)'; ...
        'Track_A_DS3_HPD',   'Track_A',     r_trA,       'Locked Roof 240 kWp + 15 kW VAWT + 400 kWh + PHS C1 (HPD)'; ...
        'Track_A_DS3_LF',    'EMS_Comp_A',  r_trA_lf,    'Locked DS3 under Naive HOMER LF (0 kWh storage cycling)'; ...
        'Track_A_DS3_LFSF',  'EMS_Comp_A',  r_trA_lfsf,  'Locked DS3 under Storage-Prioritized LF (ToD + Evening)'; ...
        'Track_B1_HPD_C1',   'Track_B',     r_trB1,      'Whole Hotel >50% RF: 2,740 kWp PV + 200 kW Comm Wind + 2,000 kWh + PHS C1 (HPD)'; ...
        'Track_B1_LF_C1',    'EMS_Comp_B',  r_trB1_lf,   'Track B1 under Naive HOMER LF (surplus-only charging)'; ...
        'Track_B1_LFSF_C1',  'EMS_Comp_B',  r_trB1_lfsf, 'Track B1 under Storage-Prioritized LF (surplus + off-peak -> peak)'; ...
        'Track_B1_NM500',    'Track_B',     r_trB1_nm,   'Track B1 under strict 500 kW statutory net-metering export cap'; ...
        'Track_B2_HPD_C3',   'Track_B',     r_trB2,      'Whole Hotel ~60% RF: 2,940 kWp PV + 250 kW Comm Wind + 2,500 kWh + PHS C3 (HPD)'; ...
        'BusA_Grid_Only',    'Track_C',     r_gridA,     'Dedicated Bus-A Critical Feeder (185 kW avg = 1,620.6 MWh/yr)'; ...
        'Track_C1_BusA_240', 'Track_C',     r_trC1,      'Bus-A with Locked On-Site 240 kWp + 15 kW VAWT + 400 kWh + PHS C1'; ...
        'Track_C2_BusA_840', 'Track_C',     r_trC2,      'Bus-A 100% On-Site >50% RF: 840 kWp (Roof+Facade+Canopy) + 50 kW + 1,000 kWh' ...
    };

    if save_csv
        write_pt1_csv(csv_path, area_tbl, track_list, wind_sens, homer_space);
    end

    % ---------------------------------------------------------------------
    % 8. Generate Publication-Quality 2x2 180-DPI Figure
    % ---------------------------------------------------------------------
    if save_fig
        plot_pt1_figure(fig_path, area_tbl, r_grid, r_trA, r_trA_lf, r_trA_lfsf, ...
                        r_trB1, r_trB1_lf, r_trB1_lfsf, r_trB2, r_trC1, r_trC2, ...
                        wind_sens, A_gr_for_50rf_m2, SY_roof, E_load_hotel_kWh);
    end

    % ---------------------------------------------------------------------
    % 9. Pack Output Struct & Print Concise Verification Summary
    % ---------------------------------------------------------------------
    res = struct();
    res.csv_path         = csv_path;
    res.fig_path         = fig_path;
    res.area_derivation  = struct( ...
        'A_gross_leela_m2',   A_gr_leela, ...
        'A_active_leela_m2',  A_act_leela, ...
        'P_leela_disc_kWp',   P_leela_disc, ...
        'P_leela_cont_kWp',   P_leela_cont, ...
        'SY_roof_kWh_kWp',    SY_roof, ...
        'SY_facade_kWh_kWp',  SY_fac, ...
        'facade_derate_ratio',fac_derate_ratio, ...
        'SY_carport_kWh_kWp', SY_car, ...
        'SY_oa_kWh_kWp',      SY_oa, ...
        'RF_pv_only_pct',     RF_pv_only_pct, ...
        'P_pv_for_50rf_kWp',  P_pv_for_50rf_kWp, ...
        'A_gr_for_50rf_m2',   A_gr_for_50rf_m2, ...
        'roof_mult_for_50rf', roof_mult_50rf, ...
        'table',              area_tbl ...
    );
    res.tracks = struct( ...
        'Grid_Only',     r_grid, ...
        'Track_A',       r_trA, ...
        'Track_A_LF',    r_trA_lf, ...
        'Track_A_LFSF',  r_trA_lfsf, ...
        'Track_B1',      r_trB1, ...
        'Track_B1_LF',   r_trB1_lf, ...
        'Track_B1_LFSF', r_trB1_lfsf, ...
        'Track_B1_NM500',r_trB1_nm, ...
        'Track_B2',      r_trB2, ...
        'BusA_Grid',     r_gridA, ...
        'Track_C1',      r_trC1, ...
        'Track_C2',      r_trC2 ...
    );
    res.wind_sensitivity = wind_sens;
    res.homer_space      = homer_space;

    % Verify closed-loop invariants
    assert(abs(r_trA.rf_homer_pct - 5.639) < 0.05, 'Track A RF mismatch vs locked DS3-HPD!');
    assert(abs(r_trA.npc_inr / 1e6 - 1088.72) < 0.5, 'Track A NPC mismatch vs locked DS3-HPD!');
    assert(r_trB1.rf_homer_pct > 50.0, 'Track B1 failed to exceed 50% RF!');
    assert(r_trB1_nm.rf_homer_pct > 50.0, 'Track B1 (500 kW NM cap) failed to exceed 50% RF!');
    assert(r_trB2.rf_homer_pct > 55.0, 'Track B2 failed to exceed 55% RF!');
    assert(r_trC2.rf_homer_pct > 50.0, 'Track C2 (100% On-Site Bus-A) failed to exceed 50% RF!');
    assert(r_trA_lfsf.energy_balance_err_kwh < 1e-6, 'Track A LF_STORAGE_FIRST energy balance error!');
    assert(r_trB1_lfsf.energy_balance_err_kwh < 1e-6, 'Track B1 LF_STORAGE_FIRST energy balance error!');
    assert(r_trA_lfsf.e_bat_dis_ac_kwh > 1000.0 && r_trA_lfsf.e_phs_dis_ac_kwh > 100.0, ...
           'LF_STORAGE_FIRST did not activate storage on Track A!');
    assert(r_trA_lfsf.npc_inr < r_trA_lf.npc_inr, 'LF_STORAGE_FIRST must beat naive LF on Track A!');
    assert(r_trB1_lfsf.npc_inr < r_trB1_lf.npc_inr && r_trB1_lfsf.rf_homer_pct > 55.0, ...
           'LF_STORAGE_FIRST must beat naive LF and exceed 55% RF on Track B1!');

    if verbose
        fprintf('=== POINT 1: HOMER PRO >50%% RF, WIND SCALING & EMS CORRECTION ===\n');
        fprintf('  Leela Roof: 1,572 m2 @ GCR=0.68 -> %.1f m2 active (414x580Wp = %.2f kWp), SY=%.2f kWh/kWp\n', ...
                A_act_leela, P_leela_disc, SY_roof);
        fprintf('  Roof-Only 50%% RF lower bound: %.1f kWp -> %.0f m2 gross roof (%.2fx actual roof!)\n', ...
                P_pv_for_50rf_kWp, A_gr_for_50rf_m2, roof_mult_50rf);
        fprintf('  1,000 m2 Template @ 22.45%%: GCR=0.68 -> %.2f kWp | GCR=0.75 -> %.2f kWp\n', ...
                area_tbl(2).P_kWp, area_tbl(3).P_kWp);
        fprintf('  --- 3-Track 8,760h Results ---\n');
        for k = 1:size(track_list, 1)
            rk = track_list{k, 3};
            direct_rf = 100.0 * (1.0 - rk.e_grid_imp_kwh / max(1.0, rk.e_load_kwh));
            fprintf('  %-18s | RF_HOMER=%5.2f%% | RF_Direct=%5.2f%% | GrossRE=%5.2f%% | NPC=%7.2fM | LCOE=%5.2f | Peak=%7.1f kW | BatDis=%7.0f | PHSDis=%6.1f\n', ...
                    track_list{k, 1}, rk.rf_homer_pct, direct_rf, rk.gross_re_share_pct, ...
                    rk.npc_inr / 1e6, rk.lcoe_inr, rk.peak_grid_kw, rk.e_bat_dis_ac_kwh, rk.e_phs_dis_ac_kwh);
        end
        fprintf('  Wind Scaling (Hotel 6,184.6 MWh/yr): 3kW Urb=%.3f%% | 15kW Urb=%.3f%% | 200kW Comm=%.2f%% | 250kW Comm=%.2f%%\n', ...
                wind_sens.urb_share_pct(1), wind_sens.urb_share_pct(2), ...
                wind_sens.com_share_pct(6), wind_sens.com_share_pct(7));
        fprintf('  Energy Balance Residuals (LF_STORAGE_FIRST): TrackA=%.2e kWh | TrackB1=%.2e kWh\n', ...
                r_trA_lfsf.energy_balance_err_kwh, r_trB1_lfsf.energy_balance_err_kwh);
        fprintf('  CSV: %s\n  FIG: %s\n', csv_path, fig_path);
    end
end

% =========================================================================
% STORAGE-PRIORITIZED LOAD FOLLOWING (LF_STORAGE_FIRST) 8,760h ENGINE
% =========================================================================
function res = run_lf_storage_first_8760h(arch_cfg, pv_unit_ac, wt_unit_ac, data, params)
% Renewable-Surplus-First & Peak-Aware Storage-Prioritized Load Following:
%   1) Surplus hours (P_RE > P_Load): Charge BESS first, then Pool-PHS, then export.
%   2) Deficit hours (P_Load > P_RE):
%      - Priority 1: Shave any demand above p_cap using BESS + Pool-PHS ahead of grid.
%      - Priority 2: Discharge BESS + Pool-PHS ahead of grid import during Peak ToD
%        and evening/deficit hours (discharging stored RE surplus to maximize direct RF
%        while preserving minimal rem_need_dc reserve for daily demand peaks).
%      - Priority 3: On surplus-free sites (Track A), pre-charge during profitable
%        summer off-peak ToD (1.50x spread > 1/RTE) and refill Pool-PHS at 04:00-05:59.
%        On high-RE surplus-rich sites (Track B), preserve morning BESS headroom for
%        free midday solar surplus (only grid-charging minimal peak-shaving reserve
%        on cloudy/monsoon days!).

    hourly = data.hourly;
    n_hr   = hourly.n_hours;
    months = hourly.month(:);
    hours  = hourly.hour(:);
    tod    = hourly.tod_code(:);

    load_mult = get_opt(arch_cfg, 'load_mult', 1.0);
    pv_kWp    = arch_cfg.pv_kWp;
    wind_kW   = arch_cfg.wind_kW;
    bat_kwh   = arch_cfg.bess_kWh;
    pcs_kw    = arch_cfg.bess_kW;
    phs_case  = arch_cfg.phs_case;

    pv_ac  = pv_kWp * pv_unit_ac(:);
    wt_ac  = wind_kW * wt_unit_ac(:);
    re_ac  = pv_ac + wt_ac;
    loads  = hourly.load_kW(:) * load_mult;
    net0   = loads - re_ac;
    has_re_surplus_site = (sum(net0 < -1.0) > 100);

    sc = params.econ.tariff_scenarios.Base;
    rate_vec = repmat(sc.normal_INR_kWh, n_hr, 1);
    rate_vec(tod ==  1) = sc.peak_INR_kWh;
    rate_vec(tod == -1) = sc.offpeak_INR_kWh;

    % Battery physics (exact match to sim_nanogrid_8760h)
    eta_ch_ac    = params.bess.eta_pcs * sqrt(params.bess.eta_dc_rte);
    eta_dis_ac   = params.bess.eta_pcs * sqrt(params.bess.eta_dc_rte);
    inv_eta_ch   = 1.0 / eta_ch_ac;
    inv_eta_dis  = 1.0 / eta_dis_ac;
    soc_min_frac = get_opt(params.bess, 'SOC_min', params.bess.SOC_min_island);
    soc_min      = soc_min_frac * bat_kwh;
    soc_max      = params.bess.SOC_max * bat_kwh;
    soc_init     = soc_max;
    if has_re_surplus_site
        soc_init = soc_min; % Start with headroom for solar surplus
    end
    soc = soc_init;

    % Compute tight feasible peak-shaving cap & look-ahead daily peak reserve
    p_cap = solve_peak_cap_local(net0, pcs_kw, soc_min, soc_max, eta_ch_ac, eta_dis_ac);
    need_mat    = reshape(max(0.0, net0 - p_cap) * inv_eta_dis, 24, 365);
    csum_rev    = flipud(cumsum(flipud(need_mat), 1));
    rem_mat     = [csum_rev(2:24, :); zeros(1, 365)];
    rem_need_dc = rem_mat(:);

    % Pool-PHS via exact phs_colebrook_hydraulics + phs_hourly_dispatch
    has_phs = ~strcmpi(phs_case, 'none');
    if has_phs
        hyd = phs_colebrook_hydraulics(params, phs_case);
        pc  = params.phs.cases.(phs_case);
        phs_info = struct('enabled', true, 'case_name', phs_case, ...
                          'v_usable_m3', hyd.V_usable_m3, 'h_gross_m', hyd.H_gross_m, ...
                          'h_loss_m', hyd.h_loss, 'e_grav_kwh', hyd.E_grav_kWh, ...
                          'eta_ch', hyd.eta_ch, 'eta_dis', hyd.eta_dis, 'eta_rte', hyd.eta_rte, ...
                          'e_out_el_kwh', hyd.E_out_kWh, 'e_in_el_kwh', hyd.E_in_kWh, ...
                          'p_turb_kw', hyd.P_turb_elec_kW, 'p_pump_kw', hyd.P_pump_elec_kW, ...
                          't_cycle_h', hyd.t_cycle_hr, 'capex_INR', pc.capex_INR, ...
                          'elec_rep_INR', pc.elec_rep_INR, 'elec_life_yr', pc.elec_life_yr, ...
                          'om_frac', pc.om_frac, 'life_yr', pc.life_yr);
        phs_init_soc = 0.90;
        if has_re_surplus_site; phs_init_soc = 0.10; end
        phs_opts  = struct('case_name', phs_case, 'enforce_lockout', true, ...
                           'dt_hr', 1.0, 'init_soc', phs_init_soc, 'hyd', hyd);
        [~, phs_state, ~] = phs_hourly_dispatch(0.0, 0, [], params, phs_opts);
    else
        phs_info = struct('enabled', false, 'case_name', 'none', 'e_out_el_kwh', 0, ...
                          'e_grav_kwh', 0, 'p_pump_kw', 0, 'p_turb_kw', 0, 'eta_rte', 0, ...
                          'capex_INR', 0, 'elec_rep_INR', 0, 'elec_life_yr', 15, ...
                          'om_frac', 0.02, 'life_yr', 25);
        phs_state = struct('soc', 0.0, 'E_grav_kWh', 0.0);
        phs_opts  = struct();
    end

    nm_cap_kw    = params.econ.net_metering_cap_kW;
    grid_imp     = zeros(n_hr, 1);
    grid_exp     = zeros(n_hr, 1);
    excess_re    = zeros(n_hr, 1);
    bat_ch_ac_s  = zeros(n_hr, 1);
    bat_dis_ac_s = zeros(n_hr, 1);
    phs_ch_ac_s  = zeros(n_hr, 1);
    phs_dis_ac_s = zeros(n_hr, 1);
    soc_pct_s    = zeros(n_hr, 1);
    phs_soc_s    = zeros(n_hr, 1);

    thrpt_bat_dc    = 0.0;
    bat_ch_cost_inr = 0.0;
    phs_ch_cost_inr = 0.0;
    e_re_to_load    = sum(min(loads, re_ac));
    e_re_to_bat     = 0.0;
    e_re_to_phs     = 0.0;

    for t = 1:n_hr
        hr     = hours(t);
        m      = months(t);
        nl     = net0(t);
        is_sum = (m >= 5) && (m <= 9);

        if nl < 0.0
            % Surplus RE: charge BESS first, then Pool-PHS, then export
            surp = -nl;
            if bat_kwh > 0.0 && soc < soc_max - 1e-9
                ch_ac = min([surp, pcs_kw, (soc_max - soc) * inv_eta_ch]);
                if ch_ac > 1e-9
                    dc_in = ch_ac * eta_ch_ac;
                    soc = soc + dc_in;
                    thrpt_bat_dc = thrpt_bat_dc + dc_in;
                    bat_ch_ac_s(t) = ch_ac;
                    e_re_to_bat = e_re_to_bat + ch_ac;
                    surp = surp - ch_ac;
                end
            end
            if has_phs && surp > 1e-9 && phs_state.soc < 0.999
                phs_opts.enforce_lockout = false;
                [P_net, phs_state, ~] = phs_hourly_dispatch(-surp, hr, phs_state, params, phs_opts);
                ch_p = max(0.0, -P_net);
                phs_ch_ac_s(t) = ch_p;
                e_re_to_phs = e_re_to_phs + ch_p;
                surp = surp - ch_p;
            end
            grid_exp(t)  = min(surp, nm_cap_kw);
            excess_re(t) = max(0.0, surp - grid_exp(t));
            grid_imp(t)  = 0.0;
        else
            rem = nl;
            if bat_kwh > 0.0
                if nl > p_cap
                    % Priority 1: Shave demand exceedance above p_cap ahead of grid
                    d_req = nl - p_cap;
                    if soc > soc_min + 1e-9
                        dis_ac = min([d_req, pcs_kw, (soc - soc_min) * eta_dis_ac]);
                        if dis_ac > 1e-9
                            dc_out = dis_ac * inv_eta_dis;
                            soc = soc - dc_out;
                            thrpt_bat_dc = thrpt_bat_dc + dc_out;
                            bat_dis_ac_s(t) = dis_ac;
                            rem = rem - dis_ac;
                        end
                    end
                elseif (is_sum && tod(t) == 1) || (has_re_surplus_site && (hr >= 16 || hr <= 6))
                    % Priority 2: Discharge BESS ahead of grid during Peak ToD or
                    % stored-RE evening/night deficits (holding rem_need_dc peak reserve!)
                    avail_dc = max(0.0, soc - soc_min - rem_need_dc(t));
                    if avail_dc > 1e-9
                        dis_ac = min([rem, pcs_kw, avail_dc * eta_dis_ac]);
                        if dis_ac > 1e-9
                            dc_out = dis_ac * inv_eta_dis;
                            soc = soc - dc_out;
                            thrpt_bat_dc = thrpt_bat_dc + dc_out;
                            bat_dis_ac_s(t) = dis_ac;
                            rem = rem - dis_ac;
                        end
                    end
                else
                    % Priority 3: Smart pre-charging
                    %   - Low-RE site: charge during profitable summer off-peak ToD + peak reserve
                    %   - High-RE site: ONLY charge minimal peak reserve (preserve solar headroom!)
                    ch_ac = 0.0;
                    need_pk = max(0.0, soc_min + rem_need_dc(t) - soc);
                    hr_cap  = min(pcs_kw, max(0.0, p_cap - rem));
                    if ~has_re_surplus_site && is_sum && tod(t) == -1 && soc < soc_max - 1e-9
                        ch_ac = min(hr_cap, (soc_max - soc) * inv_eta_ch);
                    elseif need_pk > 1e-6 && tod(t) ~= 1
                        ch_ac = min(hr_cap, need_pk * inv_eta_ch);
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

            % Pool-PHS priority dispatch
            if has_phs
                if has_re_surplus_site
                    % High-RE Track B: discharge solar-pumped Pool-PHS during evening/night peak
                    if (hr >= 18 || hr == 0) && phs_state.soc > 0.10 && rem > 1e-9
                        phs_opts.enforce_lockout = false;
                        [P_net, phs_state, ~] = phs_hourly_dispatch(rem, hr, phs_state, params, phs_opts);
                        dis_p = max(0.0, P_net);
                        phs_dis_ac_s(t) = dis_p;
                        rem = rem - dis_p;
                    end
                else
                    % Low-RE Track A: nocturnal ToD peak discharge (22-23h) & off-peak refill (04-05h)
                    if is_sum && (hr == 22 || hr == 23) && phs_state.soc > 0.05 && rem > 1e-9
                        phs_opts.enforce_lockout = true;
                        [P_net, phs_state, ~] = phs_hourly_dispatch(rem, hr, phs_state, params, phs_opts);
                        dis_p = max(0.0, P_net);
                        phs_dis_ac_s(t) = dis_p;
                        rem = rem - dis_p;
                    elseif (hr == 4 || hr == 5) && phs_state.soc < 0.95
                        phs_opts.enforce_lockout = true;
                        req_p = min(phs_info.p_pump_kw, max(0.0, p_cap - rem));
                        if req_p > 1e-9
                            [P_net, phs_state, ~] = phs_hourly_dispatch(-req_p, hr, phs_state, params, phs_opts);
                            ch_p = max(0.0, -P_net);
                            phs_ch_ac_s(t) = ch_p;
                            phs_ch_cost_inr = phs_ch_cost_inr + ch_p * rate_vec(t);
                            rem = rem + ch_p;
                        end
                    end
                end
            end
            grid_imp(t) = rem;
        end

        soc_pct_s(t) = 100.0 * soc / max(1.0, bat_kwh);
        phs_soc_s(t) = 100.0 * phs_state.soc;
    end

    % Aggregate & evaluate exact NDMC/HOMER/LCA metrics via econ_lca_metrics
    e_load_tot  = sum(loads);
    e_pv_tot    = sum(pv_ac);
    e_wt_tot    = sum(wt_ac);
    e_re_tot    = e_pv_tot + e_wt_tot;
    e_grid_imp  = sum(grid_imp);
    e_grid_exp  = sum(grid_exp);
    e_excess    = sum(excess_re);
    bat_ch_tot  = sum(bat_ch_ac_s);
    bat_dis_tot = sum(bat_dis_ac_s);
    bat_loss_ac = bat_ch_tot - bat_dis_tot;
    phs_ch_tot  = sum(phs_ch_ac_s);
    phs_dis_tot = sum(phs_dis_ac_s);
    phs_loss_ac = phs_ch_tot - phs_dis_tot;

    eb_err = abs((e_re_tot + e_grid_imp) - (e_load_tot + e_grid_exp + e_excess + bat_loss_ac + phs_loss_ac));

    m_peak_kw     = zeros(12, 1);
    m_imp_norm    = zeros(12, 1);
    m_imp_peak    = zeros(12, 1);
    m_imp_offpeak = zeros(12, 1);
    m_exp_kwh     = zeros(12, 1);
    for mm = 1:12
        idx = (months == mm);
        m_peak_kw(mm)     = max(grid_imp(idx));
        m_imp_peak(mm)    = sum(grid_imp(idx & (tod ==  1)));
        m_imp_offpeak(mm) = sum(grid_imp(idx & (tod == -1)));
        m_imp_norm(mm)    = sum(grid_imp(idx & (tod ==  0)));
        m_exp_kwh(mm)     = sum(grid_exp(idx));
    end

    res = struct();
    res.name               = [arch_cfg.name ' [LF_STORAGE_FIRST]'];
    res.strategy           = 'LF_STORAGE_FIRST';
    res.pv_kw              = pv_kWp;
    res.wt_kw              = wind_kW;
    res.bat_kwh            = bat_kwh;
    res.pcs_kw             = pcs_kw;
    res.phs_info           = phs_info;
    res.e_load_kwh         = e_load_tot;
    res.e_load_served_kwh  = e_load_tot;
    res.e_pv_kwh           = e_pv_tot;
    res.e_wt_kwh           = e_wt_tot;
    res.e_re_kwh           = e_re_tot;
    res.e_re_to_load_kwh   = e_re_to_load;
    res.e_re_to_bat_kwh    = e_re_to_bat;
    res.e_re_to_phs_kwh    = e_re_to_phs;
    res.e_grid_imp_kwh     = e_grid_imp;
    res.e_grid_exp_kwh     = e_grid_exp;
    res.e_excess_kwh       = e_excess;
    res.e_unmet_kwh        = 0.0;
    res.e_unmet_crit_kwh   = 0.0;
    res.outage_crit_total_kwh = 0.0;
    res.e_bat_ch_ac_kwh    = bat_ch_tot;
    res.e_bat_dis_ac_kwh   = bat_dis_tot;
    res.e_bat_loss_ac_kwh  = bat_loss_ac;
    res.e_bat_thrpt_dc_kwh = 0.5 * thrpt_bat_dc;
    res.bat_ch_cost_inr    = bat_ch_cost_inr;
    res.e_phs_ch_ac_kwh    = phs_ch_tot;
    res.e_phs_dis_ac_kwh   = phs_dis_tot;
    res.e_phs_loss_ac_kwh  = phs_loss_ac;
    res.phs_ch_cost_inr    = phs_ch_cost_inr;
    res.peak_grid_kw       = max(grid_imp);
    res.grid_net_std_kW    = std(grid_imp - grid_exp);
    res.daily_peak_ratio_mean = mean(max(reshape(grid_imp, 24, 365), [], 1) ./ max(1.0, max(reshape(loads, 24, 365), [], 1)));
    res.energy_balance_err_kwh = eb_err;
    res.monthly = struct('peak_kw', m_peak_kw, 'imp_norm_kwh', m_imp_norm, ...
                         'imp_peak_kwh', m_imp_peak, 'imp_offpeak_kwh', m_imp_offpeak, ...
                         'exp_kwh', m_exp_kwh);
    res.ts = struct('load_kW', loads, 'pv_ac_kW', pv_ac, 'wt_ac_kW', wt_ac, ...
                    're_ac_kW', re_ac, 'grid_imp_kW', grid_imp, 'grid_exp_kW', grid_exp, ...
                    'bat_ch_ac_kW', bat_ch_ac_s, 'bat_dis_ac_kW', bat_dis_ac_s, ...
                    'phs_ch_ac_kW', phs_ch_ac_s, 'phs_dis_ac_kW', phs_dis_ac_s, ...
                    'soc_pct', soc_pct_s, 'phs_soc_pct', phs_soc_s);

    metrics = econ_lca_metrics(res, arch_cfg, data, params);
    res.metrics            = metrics;
    res.contract_demand_kva = metrics.billing.contract_demand_kva;
    res.ann_bill_inr       = metrics.billing.ann_bill_inr;
    res.capex_inr          = metrics.econ.capex_inr;
    res.npc_inr            = metrics.econ.npc_inr;
    res.lcoe_inr           = metrics.econ.lcoe_inr;
    res.simple_payback_yr  = metrics.econ.simple_payback_yr;
    res.irr_real_pct       = metrics.econ.irr_real_pct;
    res.rf_homer_pct       = metrics.tech.rf_homer_pct;
    res.gross_re_share_pct = metrics.tech.gross_re_share_pct;
    res.co2_gross_t_yr     = metrics.tech.co2_gross_t_yr;
end

function p_cap = solve_peak_cap_local(net0, pcs_kw, soc_min, soc_max, eta_ch_ac, eta_dis_ac)
    max_n   = max(net0);
    lo      = max(0.0, max_n - pcs_kw - 1e-4);
    hi      = max_n;
    n_hr    = numel(net0);
    inv_dis = 1.0 / eta_dis_ac;
    for it = 1:24
        mid = 0.5 * (lo + hi);
        if max_n - mid > pcs_kw + 1e-6
            lo = mid; continue;
        end
        over_idx = find(net0 > mid);
        if isempty(over_idx)
            hi = mid; continue;
        end
        soc_tmp = soc_max;
        ok = true;
        for t = over_idx(1):n_hr
            nl = net0(t);
            if nl > mid
                soc_tmp = soc_tmp - (nl - mid) * inv_dis;
                if soc_tmp < soc_min - 1e-6
                    ok = false; break;
                end
            else
                hr_cap = min(pcs_kw, mid - nl);
                soc_tmp = min(soc_max, soc_tmp + hr_cap * eta_ch_ac);
            end
        end
        if ok; hi = mid; else; lo = mid; end
    end
    p_cap = hi + 0.02;
end

% =========================================================================
% RFC-4180 CSV EXPORT
% =========================================================================
function write_pt1_csv(csv_path, area_tbl, track_list, wind_sens, homer_space)
    fid = fopen(csv_path, 'w');
    if fid == -1
        error('pt1_homer_rf_ems_correction:FileOpen', 'Cannot write %s', csv_path);
    end

    fprintf(fid, 'Section,Case_ID,Track_Or_Group,PV_kWp,Wind_kW,BESS_kWh,BESS_kW,PHS_Case,Dispatch_Mode,Load_kWh_yr,RE_Gen_kWh_yr,Grid_Imp_kWh_yr,Grid_Exp_kWh_yr,Excess_kWh_yr,RF_HOMER_pct,RF_Direct_pct,Gross_RE_pct,Peak_Grid_kW,Contract_Demand_kVA,BESS_Dis_kWh_yr,PHS_Dis_kWh_yr,CAPEX_INR_M,Ann_Bill_INR_M,NPC_INR_M,LCOE_INR_kWh,CO2_t_yr,Notes\n');

    % 1) 3-Track & EMS Comparison rows
    for k = 1:size(track_list, 1)
        cid = track_list{k, 1};
        grp = track_list{k, 2};
        r   = track_list{k, 3};
        nt  = track_list{k, 4};
        direct_rf = 100.0 * (1.0 - r.e_grid_imp_kwh / max(1.0, r.e_load_kwh));
        phs_c = 'none';
        if isfield(r, 'phs_info') && isfield(r.phs_info, 'case_name')
            phs_c = r.phs_info.case_name;
        end
        fprintf(fid, '%s,%s,%s,%.2f,%.2f,%.1f,%.1f,%s,%s,%.2f,%.2f,%.2f,%.2f,%.2f,%.4f,%.4f,%.4f,%.2f,%.1f,%.2f,%.2f,%.3f,%.3f,%.3f,%.4f,%.2f,%s\n', ...
                csv_q('RF_TRACKS_AND_EMS'), csv_q(cid), csv_q(grp), ...
                r.pv_kw, r.wt_kw, r.bat_kwh, r.pcs_kw, csv_q(phs_c), csv_q(r.strategy), ...
                r.e_load_kwh, r.e_re_kwh, r.e_grid_imp_kwh, r.e_grid_exp_kwh, r.e_excess_kwh, ...
                r.rf_homer_pct, direct_rf, r.gross_re_share_pct, r.peak_grid_kw, r.contract_demand_kva, ...
                r.e_bat_dis_ac_kwh, r.e_phs_dis_ac_kwh, r.capex_inr / 1e6, r.ann_bill_inr / 1e6, ...
                r.npc_inr / 1e6, r.lcoe_inr, r.co2_gross_t_yr, csv_q(nt));
    end

    % 2) Rooftop Area Derivation rows
    for k = 1:numel(area_tbl)
        a = area_tbl(k);
        nt = sprintf('%s | Gross=%.1f m2, GCR=%.2f, Active=%.1f m2, eta=%.2f%%, N_580W=%d', ...
                     a.note, a.A_gross_m2, a.GCR, a.A_active_m2, a.eta_stc * 100.0, a.n_mod_580W);
        fprintf(fid, '%s,%s,%s,%.2f,0.00,0.0,0.0,none,AREA_MODEL,6184561.34,%.2f,0.00,0.00,0.00,%.4f,%.4f,%.4f,0.00,0.0,0.00,0.00,0.000,0.000,0.000,0.0000,0.00,%s\n', ...
                csv_q('ROOFTOP_PV_AREA'), csv_q(a.id), csv_q('PV_Area_Calc'), ...
                a.P_kWp, a.E_ann_kWh, a.hotel_share_pct, a.hotel_share_pct, a.hotel_share_pct, csv_q(nt));
    end

    % 3) Wind Scaling Sensitivity rows
    for k = 1:numel(wind_sens.cap_kW)
        wk = wind_sens.cap_kW(k);
        nt_u = sprintf('Urban Rooftop VAWT @ 6.61%% CF: %.1f kWh/yr (%.3f%% of hotel load)', ...
                       wind_sens.urb_E_kWh(k), wind_sens.urb_share_pct(k));
        fprintf(fid, '%s,%s,%s,0.00,%.2f,0.0,0.0,none,WIND_URBAN,6184561.34,%.2f,0.00,0.00,0.00,%.4f,%.4f,%.4f,0.00,0.0,0.00,0.00,0.000,0.000,0.000,0.0000,0.00,%s\n', ...
                csv_q('WIND_SCALING'), csv_q(sprintf('Wind_Urban_%dkW', round(wk))), csv_q('Urban_VAWT_6p61CF'), ...
                wk, wind_sens.urb_E_kWh(k), wind_sens.urb_share_pct(k), wind_sens.urb_share_pct(k), wind_sens.urb_share_pct(k), csv_q(nt_u));

        nt_c = sprintf('Open-Access Commercial Wind @ %.2f%% CF: %.1f kWh/yr (%.2f%% of hotel load)', ...
                       wind_sens.com_CF_pct(k), wind_sens.com_E_kWh(k), wind_sens.com_share_pct(k));
        fprintf(fid, '%s,%s,%s,0.00,%.2f,0.0,0.0,none,WIND_COMM,6184561.34,%.2f,0.00,0.00,0.00,%.4f,%.4f,%.4f,0.00,0.0,0.00,0.00,0.000,0.000,0.000,0.0000,0.00,%s\n', ...
                csv_q('WIND_SCALING'), csv_q(sprintf('Wind_Comm_%dkW', round(wk))), csv_q('Comm_Wind_24p67CF'), ...
                wk, wind_sens.com_E_kWh(k), wind_sens.com_share_pct(k), wind_sens.com_share_pct(k), wind_sens.com_share_pct(k), csv_q(nt_c));
    end

    % 4) HOMER Pro Optimizer Search-Space Configuration rows
    for k = 1:size(homer_space, 1)
        nt_h = sprintf('Min=%.2f, Max=%.2f, Step=%.2f, Target=%.2f [%s] | %s', ...
                       homer_space{k, 3}, homer_space{k, 4}, homer_space{k, 5}, ...
                       homer_space{k, 6}, homer_space{k, 2}, homer_space{k, 7});
        fprintf(fid, '%s,%s,%s,%.2f,%.2f,%.1f,%.1f,config,HOMER_OPT,0.00,0.00,0.00,0.00,0.00,0.0000,0.0000,0.0000,0.00,0.0,0.00,0.00,0.000,0.000,0.000,0.0000,0.00,%s\n', ...
                csv_q('HOMER_SEARCH_SPACE'), csv_q(homer_space{k, 1}), csv_q(homer_space{k, 2}), ...
                homer_space{k, 3}, homer_space{k, 4}, homer_space{k, 5}, homer_space{k, 6}, csv_q(nt_h));
    end

    fclose(fid);
end

function s = csv_q(raw)
    dq = char(34);
    str = char(raw);
    needs_q = ~isempty(strfind(str, ',')) || ~isempty(strfind(str, dq)) || ...
              ~isempty(strfind(str, char(10))) || ~isempty(strfind(str, char(13)));
    if needs_q
        str = strrep(str, dq, [dq dq]);
        s = [dq str dq];
    else
        s = str;
    end
end

% =========================================================================
% PUBLICATION-QUALITY 2x2 180-DPI FIGURE (MATLAB + OCTAVE GNUPLOT)
% =========================================================================
function plot_pt1_figure(fpath, area_tbl, r_grid, r_trA, r_trA_lf, r_trA_lfsf, ...
                         r_trB1, r_trB1_lf, r_trB1_lfsf, r_trB2, r_trC1, r_trC2, ...
                         wind_sens, A_gr_50rf, SY_roof, E_load_hotel)
    if exist('OCTAVE_VERSION', 'builtin')
        warning('off', 'Octave:gnuplot-graphics');
        graphics_toolkit('gnuplot');
    end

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
    C.black  = [0.12, 0.12, 0.14];

    h = make_fig(13.2, 8.6);
    add_banner(h, 'Point 1 Resolution: Rooftop PV Area Physics, 3-Track >50% RF Scaling, Wind Sensitivity & Storage-First EMS');

    % (a) Rooftop Area vs. PV Capacity Curve & 50% RF Proof
    ax = make_panel(2, 2, 1);
    hold(ax, 'on');
    A_vec = linspace(200, 2200, 50);
    plot(ax, A_vec, A_vec * 0.75 * 0.2245, '--', 'Color', C.teal,   'LineWidth', 1.6);
    plot(ax, A_vec, A_vec * 0.68 * 0.2245, '-',  'Color', C.navy,   'LineWidth', 2.0);
    plot(ax, A_vec, A_vec * 0.75 * 0.2000, '-.', 'Color', C.amber,  'LineWidth', 1.5);
    plot(ax, A_vec, A_vec * 0.68 * 0.2000, ':',  'Color', C.gray,   'LineWidth', 1.5);

    plot(ax, 1000.0, area_tbl(2).P_kWp, 's', 'Color', C.orange, 'MarkerFaceColor', C.orange, 'MarkerSize', 7);
    plot(ax, 1000.0, area_tbl(3).P_kWp, '^', 'Color', C.teal,   'MarkerFaceColor', C.teal,   'MarkerSize', 7);
    plot(ax, 1572.0, area_tbl(1).P_kWp, 'o', 'Color', C.red,    'MarkerFaceColor', C.red,    'MarkerSize', 8);
    plot(ax, [1572, 1572], [0, area_tbl(1).P_kWp], ':', 'Color', C.red, 'LineWidth', 1.1);
    plot(ax, [1000, 1000], [0, area_tbl(3).P_kWp], ':', 'Color', C.orange, 'LineWidth', 1.1);

    xlim(ax, [200, 2200]); ylim(ax, [0, 415]);
    % Single-line text() calls only (gnuplot 6.0.4 safe!)
    text(ax, 1340, 348, 'Leela Roof: 1,572 m2', ...
         'HorizontalAlignment', 'center', 'FontSize', 7.4, 'FontWeight', 'bold', 'Color', C.red, 'Interpreter', 'none');
    text(ax, 1340, 326, '240.1 kWp (5.64% RF)', ...
         'HorizontalAlignment', 'center', 'FontSize', 7.3, 'FontWeight', 'bold', 'Color', C.red, 'Interpreter', 'none');
    text(ax, 1000, 96, '1,000 m2 Template:', ...
         'HorizontalAlignment', 'center', 'FontSize', 7.2, 'FontWeight', 'bold', 'Color', C.orange, 'Interpreter', 'none');
    text(ax, 1000, 76, '152.7 / 168.4 kWp', ...
         'HorizontalAlignment', 'center', 'FontSize', 7.2, 'Color', C.orange, 'Interpreter', 'none');
    text(ax, 920, 36, sprintf('50%% Hotel RF (Roof-Only): %.0f m2', A_gr_50rf), ...
         'FontSize', 7.4, 'FontWeight', 'bold', 'Color', C.navy, 'Interpreter', 'none');
    text(ax, 920, 16, '(8.88x usable roof -> needs BIPV + Open Access)', ...
         'FontSize', 7.1, 'Color', C.navy, 'Interpreter', 'none');
    style_ax(ax, '(a) Rooftop Gross Area vs. Installed PV Capacity', 'Gross Usable Roof Area [m2]', 'Installed PV Capacity [kWp]');
    lg = legend(ax, {'GCR=0.75, eta=22.45%', 'GCR=0.68, eta=22.45% (Leela)', ...
                     'GCR=0.75, eta=20.0%', 'GCR=0.68, eta=20.0%'}, 'Location', 'northwest');
    set(lg, 'FontSize', 7.0);

    % (b) 3-Track Renewable Fraction (%) & 25-Yr NPC Comparison (clean spaced patch bars)
    ax = make_panel(2, 2, 2);
    hold(ax, 'on');
    rf_vals  = [0.0, r_trA.rf_homer_pct, r_trC1.rf_homer_pct, r_trC2.rf_homer_pct, r_trB1_lfsf.rf_homer_pct, r_trB2.rf_homer_pct];
    npc_vals = [r_grid.npc_inr, r_trA.npc_inr, r_trC1.npc_inr, r_trC2.npc_inr, r_trB1_lfsf.npc_inr, r_trB2.npc_inr] / 1e6;
    bcols    = {C.gray, C.orange, C.blue, C.teal, C.green, C.navy};

    bw = 0.29;
    for k = 1:6
        patch(ax, [k - bw, k + bw, k + bw, k - bw], [0, 0, rf_vals(k), rf_vals(k)], ...
              bcols{k}, 'EdgeColor', C.black, 'LineWidth', 0.7);
        text(ax, k, rf_vals(k) + 2.4, sprintf('%.1f%%', rf_vals(k)), ...
             'HorizontalAlignment', 'center', 'FontSize', 7.6, 'FontWeight', 'bold', 'Color', C.black, 'Interpreter', 'none');
        text(ax, k, rf_vals(k) + 7.2, sprintf('(%.0fM)', npc_vals(k)), ...
             'HorizontalAlignment', 'center', 'FontSize', 6.9, 'Color', C.gray, 'Interpreter', 'none');
    end
    plot(ax, [0.4, 6.6], [50.0, 50.0], '--', 'Color', C.red, 'LineWidth', 1.7);
    text(ax, 0.55, 53.2, 'Supervisor Target: RF >= 50%', 'FontSize', 7.7, 'FontWeight', 'bold', 'Color', C.red, 'Interpreter', 'none');
    xlim(ax, [0.4, 6.6]); ylim(ax, [0, 80]);
    set(ax, 'XTick', 1:6, 'XTickLabel', {'Grid', 'Trk A', 'Trk C1', 'Trk C2', 'Trk B1', 'Trk B2'});
    text(ax, 0.55, 73.5, 'Labels: HOMER RF% & (25-yr NPC in INR M)', 'FontSize', 7.3, 'Color', C.navy, 'Interpreter', 'none');
    style_ax(ax, '(b) 3-Track Renewable Fraction & 25-Yr NPC', 'System Track (Trk C = 185 kW Bus A; Trk A/B = Whole Hotel)', 'HOMER Renewable Fraction [%]');

    % (c) Wind Scaling Sensitivity: Urban VAWT vs. Open-Access Commercial Wind
    ax = make_panel(2, 2, 3);
    hold(ax, 'on');
    plot(ax, wind_sens.cap_kW, wind_sens.com_share_pct, '-o', 'Color', C.teal, 'LineWidth', 2.0, 'MarkerFaceColor', C.teal, 'MarkerSize', 5.5);
    plot(ax, wind_sens.cap_kW, wind_sens.urb_share_pct, '-s', 'Color', C.red,  'LineWidth', 2.0, 'MarkerFaceColor', C.red,  'MarkerSize', 5.5);
    plot(ax, 15.0, wind_sens.urb_share_pct(2), 'o', 'Color', C.orange, 'MarkerFaceColor', C.orange, 'MarkerSize', 8);
    plot(ax, 200.0, wind_sens.com_share_pct(6), 'd', 'Color', C.navy,  'MarkerFaceColor', C.navy,   'MarkerSize', 8);

    xlim(ax, [0, 270]); ylim(ax, [0, 11.2]);
    text(ax, 114, 3.25, sprintf('3 kW VAWT: %.3f%% | 15 kW VAWT: %.2f%% (<0.15%%)', ...
         wind_sens.urb_share_pct(1), wind_sens.urb_share_pct(2)), 'FontSize', 7.2, 'FontWeight', 'bold', 'Color', C.red, 'Interpreter', 'none');
    text(ax, 114, 2.55, 'Urban Delhi 6.61% CF cannot drive >50% RF alone', ...
         'FontSize', 7.0, 'Color', C.red, 'Interpreter', 'none');
    text(ax, 115, 8.65, 'Track B1: 200 kW Comm Wind', ...
         'FontSize', 7.4, 'FontWeight', 'bold', 'Color', C.navy, 'Interpreter', 'none');
    text(ax, 115, 7.90, sprintf('= %.2f%% of Hotel Load (432 MWh/yr)', wind_sens.com_share_pct(6)), ...
         'FontSize', 7.3, 'Color', C.navy, 'Interpreter', 'none');
    style_ax(ax, '(c) Wind Scaling: Urban VAWT vs. Open-Access Hybrid Wind', 'Installed Wind Capacity [kW]', 'Annual Hotel Load Share [%]');
    lg = legend(ax, {'Commercial Open-Access Wind (24.7% CF)', 'Urban Delhi Rooftop VAWT (6.61% CF)'}, 'Location', 'northwest');
    set(lg, 'FontSize', 7.3);

    % (d) EMS Dispatch Comparison: LF vs. LF-StorageFirst vs. HPD
    ax = make_panel(2, 2, 4);
    hold(ax, 'on');
    M_npc  = [r_trA_lf.npc_inr, r_trA_lfsf.npc_inr, r_trA.npc_inr; ...
              r_trB1_lf.npc_inr, r_trB1_lfsf.npc_inr, r_trB1.npc_inr] / 1e6;
    M_peak = [r_trA_lf.peak_grid_kw, r_trA_lfsf.peak_grid_kw, r_trA.peak_grid_kw; ...
              r_trB1_lf.peak_grid_kw, r_trB1_lfsf.peak_grid_kw, r_trB1.peak_grid_kw];

    hb = bar(ax, [1, 2], M_npc, 0.72);
    set(hb(1), 'FaceColor', C.red);
    set(hb(2), 'FaceColor', C.amber);
    set(hb(3), 'FaceColor', C.teal);

    offsets = [-0.24, 0.0, 0.24];
    for g = 1:2
        for j = 1:3
            xp = g + offsets(j);
            yp = M_npc(g, j);
            text(ax, xp, yp + 26, sprintf('%.0fM', yp), ...
                 'HorizontalAlignment', 'center', 'FontSize', 7.3, 'FontWeight', 'bold', 'Color', C.black, 'Interpreter', 'none');
            text(ax, xp, yp + 78, sprintf('%.0f kW', M_peak(g, j)), ...
                 'HorizontalAlignment', 'center', 'FontSize', 6.8, 'Color', C.navy, 'Interpreter', 'none');
        end
    end

    xlim(ax, [0.45, 2.55]); ylim(ax, [0, 1380]);
    set(ax, 'XTick', [1, 2], 'XTickLabel', {'Track A (Locked DS3)', 'Track B1 (>50% RF)'});
    text(ax, 0.50, 1295, 'Top label: Peak Grid Demand [kW]', 'FontSize', 7.3, 'FontWeight', 'bold', 'Color', C.navy, 'Interpreter', 'none');
    style_ax(ax, '(d) EMS Strategy: Naive LF vs. LF-StorageFirst vs. HPD', 'System Track', '25-Year Net Present Cost [INR Million]');
    lg = legend(ax, {'Naive LF (HOMER Default)', 'LF-StorageFirst (RE+Peak Priority)', 'HPD (Peak-Shaving + ToD)'}, 'Location', 'northeast');
    set(lg, 'FontSize', 7.0);

    save_fig(h, fpath);
end

% =========================================================================
% SHARED FIGURE / OPTION HELPERS
% =========================================================================
function v = get_opt(s, fname, def_val)
    if isstruct(s) && isfield(s, fname) && ~isempty(s.(fname))
        v = s.(fname);
    else
        v = def_val;
    end
end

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
         'VerticalAlignment', 'middle', 'FontSize', 11.2, 'FontWeight', 'bold', ...
         'Color', [0.08, 0.14, 0.28], 'Interpreter', 'none');
end

function ax = make_panel(nrows, ncols, idx)
    left_m  = 0.075;
    right_m = 0.030;
    bot_m   = 0.085;
    top_m   = 0.085;
    h_gap   = 0.075;
    v_gap   = 0.125;
    w  = (1.0 - left_m - right_m - (ncols - 1) * h_gap) / ncols;
    ht = (1.0 - bot_m - top_m - (nrows - 1) * v_gap) / nrows;
    row = ceil(idx / ncols);
    col = idx - (row - 1) * ncols;
    x0 = left_m + (col - 1) * (w + h_gap);
    y0 = bot_m  + (nrows - row) * (ht + v_gap);
    ax = subplot('Position', [x0, y0, w, ht]);
end

function style_ax(ax, ttl, xlbl, ylbl)
    grid(ax, 'on');
    box(ax, 'on');
    set(ax, 'FontSize', 8.3, 'LineWidth', 0.8);
    title(ax, ttl, 'FontSize', 9.2, 'FontWeight', 'bold', 'Interpreter', 'none');
    if ~isempty(xlbl); xlabel(ax, xlbl, 'FontSize', 8.6, 'Interpreter', 'none'); end
    if ~isempty(ylbl); ylabel(ax, ylbl, 'FontSize', 8.6, 'Interpreter', 'none'); end
end

function save_fig(h, fpath)
    print(h, fpath, '-dpng', '-r180');
    close(h);
end
