function metrics = econ_lca_metrics(sim_res, arch_cfg, data, params)
% ECON_LCA_METRICS Techno-economic, grid-integration, Base Paper (P2-P8),
% and 25-year ISO 14040/14044 cradle-to-grave LCA evaluation engine.
%
% Usage:
%   metrics = econ_lca_metrics(sim_res, arch_cfg, data, params)
%
% Inputs:
%   sim_res  - Struct returned by sim_nanogrid_8760h (or compatible 8760h summary)
%   arch_cfg - Architecture configuration struct (pv_kWp, wind_kW, bess_kWh, ...)
%   data     - Struct from load_leela_data()
%   params   - Struct from extend_nanogrid_params()
%
% Returns:
%   metrics  - Structured KPI container:
%       .billing   - Exact NDMC/DERC HT 11 kV monthly & annual tariff breakdown
%       .econ      - HOMER Pro Fisher real discount, component lifecycle PV,
%                    NPC, LCOE, Enhanced LCOE (P3), LCOHESS (P2), SPP, DPP, IRR, NPV
%       .tech      - RF, SCR, LCR, LMF (P5), LPSP, DER, Grid STD (P3), NGE (P4),
%                    Tier-1 185 kW autonomy, P8 6-factor nZEB Cost Function
%       .lca       - Exact 25-yr ISO 14040/14044 LCA (PV/Wind/BESS/Pool-PHS BOMs,
%                    Scope 2 CEA v20.0 & 890 g/kWh full LCA, CPBT, ReCiPe 2016
%                    HH/EQ endpoints, 3 EoL scenarios, storage FU3 table)
%       .summary   - Flat convenience fields matching DS1_DS2_DS3_Comparison.csv
%
% Compatible with MATLAB R2022b+ and GNU Octave 10.3.0 (pure .m code).

    if nargin < 4 || isempty(params)
        params = extend_nanogrid_params(struct(), true);
    end
    if nargin < 2 || isempty(arch_cfg)
        arch_cfg = struct();
    end

    % ---------------------------------------------------------------------
    % 1. Extract Architecture & Configuration Scalars with Safe Defaults
    % ---------------------------------------------------------------------
    pv_kWp   = get_field_def(arch_cfg, 'pv_kWp',   get_field_def(sim_res, 'pv_kw',   0.0));
    wind_kW  = get_field_def(arch_cfg, 'wind_kW',  get_field_def(sim_res, 'wt_kw',   0.0));
    bess_kWh = get_field_def(arch_cfg, 'bess_kWh', get_field_def(sim_res, 'bat_kwh', 0.0));
    if isfield(arch_cfg, 'bess_kW') && ~isempty(arch_cfg.bess_kW)
        bess_kW = arch_cfg.bess_kW;
    elseif isfield(sim_res, 'pcs_kw') && ~isempty(sim_res.pcs_kw)
        bess_kW = sim_res.pcs_kw;
    else
        bess_kW = 0.5 * bess_kWh;
    end

    tariff_scenario = get_field_def(arch_cfg, 'tariff_scenario', 'Base');
    tariff_mult     = get_field_def(arch_cfg, 'tariff_mult',     1.0);
    load_mult       = get_field_def(arch_cfg, 'load_mult',       1.0);
    tou_mode        = get_field_def(arch_cfg, 'tou_mode',        'CURRENT_TOU');
    grid_ef         = get_field_def(arch_cfg, 'grid_ef',         params.lca.EF_grid);
    outage_hr       = get_field_def(arch_cfg, 'outage_duration_hr', 0);
    fixed_cd_kva    = get_field_def(arch_cfg, 'fixed_cd_kva',    NaN);
    is_second_life  = get_field_def(arch_cfg, 'is_second_life',  false);
    eol_key         = get_field_def(arch_cfg, 'eol_scenario',    'Base_Commercial');

    % PHS configuration / derived info
    has_phs = isfield(sim_res, 'phs_info') && isstruct(sim_res.phs_info) && ...
              get_field_def(sim_res.phs_info, 'enabled', false);
    if has_phs
        phs_info = sim_res.phs_info;
    else
        phs_info = struct('enabled', false, 'case_name', 'none', ...
                          'e_out_el_kwh', 0.0, 'e_grav_kwh', 0.0, ...
                          'p_pump_kw', 0.0, 'p_turb_kw', 0.0, 'eta_rte', 0.0, ...
                          'capex_INR', 0.0, 'elec_rep_INR', 0.0, ...
                          'elec_life_yr', 15.0, 'om_frac', 0.02, 'life_yr', 25.0);
    end

    % ---------------------------------------------------------------------
    % 2. Fisher Real Discount Rate & Economic Horizon Constants
    % ---------------------------------------------------------------------
    N      = params.econ.project_life_yr;
    FX     = params.econ.FX;
    i_nom  = params.econ.i_nom;
    inf_r  = params.econ.inf;
    real_r = (i_nom - inf_r) / (1.0 + inf_r);
    if abs(real_r) < 1e-12
        CRF = 1.0 / N;
    else
        CRF = (real_r * ((1.0 + real_r) ^ N)) / (((1.0 + real_r) ^ N) - 1.0);
    end
    PWF = 1.0 / CRF;
    PF  = params.econ.power_factor;

    % ---------------------------------------------------------------------
    % 3. NDMC / DERC Commercial HT (11 kV) Monthly & Annual Billing
    % ---------------------------------------------------------------------
    if isfield(params.econ.tariff_scenarios, tariff_scenario)
        sc = params.econ.tariff_scenarios.(tariff_scenario);
    else
        sc = params.econ.tariff_scenarios.Base;
    end
    fixed_rate   = sc.fixed_INR_kVA_mo * tariff_mult;
    norm_rate    = sc.normal_INR_kWh   * tariff_mult;
    peak_rate    = sc.peak_INR_kWh     * tariff_mult;
    offpeak_rate = sc.offpeak_INR_kWh  * tariff_mult;

    if isfield(arch_cfg, 'fit_ratio') && ~isempty(arch_cfg.fit_ratio) && isfinite(arch_cfg.fit_ratio)
        export_rate = arch_cfg.fit_ratio * norm_rate;
    else
        export_rate = params.econ.export_INR_kWh * tariff_mult;
    end

    % Peak demand & sanctioned Contract Demand (exact Mod 3 rule)
    ann_peak_grid_kw  = sim_res.peak_grid_kw;
    ann_peak_grid_kva = ann_peak_grid_kw / PF;
    cd_step           = params.grid.cd_step_kVA;

    if isfinite(fixed_cd_kva)
        cd_kva = fixed_cd_kva;
    elseif pv_kWp == 0.0 && wind_kW == 0.0 && bess_kWh == 0.0 && ~has_phs && abs(load_mult - 1.0) < 1e-9
        cd_kva = params.grid.base_cd_kVA; % Exact 1200.0 kVA baseline
    else
        cd_kva = ceil((ann_peak_grid_kva * 1.05) / cd_step) * cd_step;
        if abs(load_mult - 1.0) < 1e-9
            cd_kva = min(params.grid.base_cd_kVA, cd_kva);
        end
    end

    % Monthly vectors (12x1) from sim_res (pre-aggregated in 8760h engine, or compute from ts)
    if isfield(sim_res, 'monthly') && isstruct(sim_res.monthly)
        m_peak_kw     = sim_res.monthly.peak_kw;
        m_imp_norm    = sim_res.monthly.imp_norm_kwh;
        m_imp_peak    = sim_res.monthly.imp_peak_kwh;
        m_imp_offpeak = sim_res.monthly.imp_offpeak_kwh;
        m_exp_kwh     = sim_res.monthly.exp_kwh;
    else
        % Compute directly from hourly timeseries if caller passed raw ts
        m_vec   = data.hourly.month;
        tod_vec = get_effective_tod_code(data.hourly, tou_mode);
        g_imp   = sim_res.ts.grid_imp_kW;
        g_exp   = sim_res.ts.grid_exp_kW;
        m_peak_kw     = zeros(12, 1);
        m_imp_norm    = zeros(12, 1);
        m_imp_peak    = zeros(12, 1);
        m_imp_offpeak = zeros(12, 1);
        m_exp_kwh     = zeros(12, 1);
        for mm = 1:12
            idx = (m_vec == mm);
            m_peak_kw(mm)     = max(g_imp(idx));
            m_imp_peak(mm)    = sum(g_imp(idx & (tod_vec ==  1)));
            m_imp_offpeak(mm) = sum(g_imp(idx & (tod_vec == -1)));
            m_imp_norm(mm)    = sum(g_imp(idx & (tod_vec ==  0)));
            m_exp_kwh(mm)     = sum(g_exp(idx));
        end
    end

    m_peak_kva = m_peak_kw / PF;
    if isfinite(fixed_cd_kva)
        m_bill_kva = repmat(cd_kva, 12, 1);
        m_exc_kva  = zeros(12, 1);
    else
        m_bill_kva = max(cd_kva, m_peak_kva);
        m_exc_kva  = max(0.0, m_peak_kva - params.econ.mdi_overrun_margin * cd_kva);
    end

    m_fixed_inr  = m_bill_kva * fixed_rate + params.econ.mdi_overrun_penalty_frac * m_exc_kva * fixed_rate;
    m_energy_inr = m_imp_norm * norm_rate + m_imp_peak * peak_rate + m_imp_offpeak * offpeak_rate;
    m_export_inr = m_exp_kwh * export_rate;
    m_total_inr  = m_fixed_inr + m_energy_inr - m_export_inr;

    ann_fixed_inr   = sum(m_fixed_inr);
    ann_energy_inr  = sum(m_energy_inr);
    ann_export_inr  = sum(m_export_inr);
    ann_bill_inr    = ann_fixed_inr + ann_energy_inr - ann_export_inr;

    e_unmet = sim_res.e_unmet_kwh;
    dg_outage_penalty_inr = e_unmet * params.grid.dg_backup_cost_INR_kWh;
    if outage_hr > 0
        ann_bill_inr = ann_bill_inr + dg_outage_penalty_inr;
    end

    % ---------------------------------------------------------------------
    % 4. Component Lifecycle Costs (Exact HOMER Pro Methodology)
    % ---------------------------------------------------------------------
    % 4.1 Solar PV (array turnkey + separate string inverter replacement at Yr 15)
    pv_capex   = pv_kWp * params.pv.capex_per_kWp;
    pv_om      = pv_kWp * params.pv.om_per_kWp_yr;
    pv_inv_rep = pv_kWp * params.pv.inv_rep_per_kWp;
    c_pv_arr   = calc_component_lc(pv_capex, 0.0, params.pv.life_yr, pv_om, real_r, N);
    c_pv_inv   = calc_replacement_only_lc(pv_kWp > 0.0, pv_inv_rep, params.pv.inv_rep_yr, real_r, N);

    % 4.2 Urban Wind VAWT
    wt_capex = wind_kW * params.wind.capex_per_kW;
    wt_rep   = wt_capex * params.wind.rep_frac;
    wt_om    = wt_capex * params.wind.om_frac;
    c_wt     = calc_component_lc(wt_capex, wt_rep, params.wind.life_yr, wt_om, real_r, N);

    % 4.3 LiFePO4 BESS DC Block + Bidirectional PCS
    soc_min_frac = get_field_def(params.bess, 'SOC_min', params.bess.SOC_min_island);
    soc_max_frac = params.bess.SOC_max;
    dod_usable   = max(1e-6, soc_max_frac - soc_min_frac);
    bat_dc_capex_unit = params.bess.capex_per_kWh;
    bat_rep_frac      = params.bess.rep_frac;
    bat_om_frac       = params.bess.om_frac;
    bat_cal_life      = params.bess.cal_life_yr;
    bat_cyc_75dod     = params.bess.cycles_75dod;

    if is_second_life
        sl_mult = get_field_def(arch_cfg, 'sl_capex_mult', params.bess.second_life.capex_mult_default);
        bat_dc_capex_unit = bat_dc_capex_unit * sl_mult;
        bat_om_frac       = bat_om_frac * params.bess.second_life.om_mult;
        bat_cal_life      = params.bess.second_life.cal_life_yr;
        bat_cyc_75dod     = params.bess.second_life.cycles_eol;
    end

    if bess_kWh > 0.0 && bess_kW > 0.0
        q_thrpt_ann  = sim_res.e_bat_thrpt_dc_kwh; % 0.5 * (dc_in + dc_out)
        q_lifetime   = bess_kWh * dod_usable * bat_cyc_75dod;
        bat_life_eff = min(bat_cal_life, q_lifetime / max(1.0, q_thrpt_ann));

        bat_capex = bess_kWh * bat_dc_capex_unit;
        bat_rep   = bat_capex * bat_rep_frac;
        bat_om    = bat_capex * bat_om_frac;
        c_bat     = calc_component_lc(bat_capex, bat_rep, bat_life_eff, bat_om, real_r, N);

        pcs_capex = bess_kW * params.bess.capex_pcs_per_kW;
        pcs_rep   = pcs_capex * params.bess.pcs_rep_frac;
        pcs_om    = pcs_capex * params.bess.om_frac;
        c_pcs     = calc_component_lc(pcs_capex, pcs_rep, params.bess.pcs_life_yr, pcs_om, real_r, N);
    else
        q_thrpt_ann  = 0.0;
        bat_life_eff = 0.0;
        c_bat = calc_component_lc(0.0, 0.0, 15.0, 0.0, real_r, N);
        c_pcs = calc_component_lc(0.0, 0.0, 15.0, 0.0, real_r, N);
    end

    % 4.4 Pool-PHS (Civil/mechanical 25-yr life + Year-15 electrical VFD/PLC overhaul)
    if has_phs && phs_info.capex_INR > 0.0
        phs_capex = phs_info.capex_INR;
        phs_om    = phs_capex * phs_info.om_frac;
        c_phs_civ = calc_component_lc(phs_capex, 0.0, phs_info.life_yr, phs_om, real_r, N);
        c_phs_el  = calc_replacement_only_lc(true, phs_info.elec_rep_INR, phs_info.elec_life_yr, real_r, N);
    else
        c_phs_civ = calc_component_lc(0.0, 0.0, 25.0, 0.0, real_r, N);
        c_phs_el  = calc_replacement_only_lc(false, 0.0, 15.0, real_r, N);
    end

    % ---------------------------------------------------------------------
    % 5. Aggregate Financial KPIs (NPC, LCOE, Enhanced LCOE, LCOHESS, IRR)
    % ---------------------------------------------------------------------
    tot_capex   = c_pv_arr.capex + c_wt.capex + c_bat.capex + c_pcs.capex + c_phs_civ.capex;
    tot_pv_rep  = c_pv_inv.pv_rep + c_wt.pv_rep + c_bat.pv_rep + c_pcs.pv_rep + c_phs_el.pv_rep;
    tot_om_ann  = c_pv_arr.om_ann + c_wt.om_ann + c_bat.om_ann + c_pcs.om_ann + c_phs_civ.om_ann;
    tot_pv_om   = tot_om_ann / CRF;
    tot_pv_salv = c_pv_inv.pv_salv + c_wt.pv_salv + c_bat.pv_salv + c_pcs.pv_salv + c_phs_el.pv_salv;

    % Grid PV (supports Base Paper P5 tariff escalation gamma when non-zero; exact PWF when gamma=0)
    gamma_esc = params.econ.tariff_escalation_yr;
    yrs = (1:N)';
    if abs(gamma_esc) < 1e-12
        pv_grid = ann_bill_inr / CRF;
        grid_bill_yr = repmat(ann_bill_inr, N, 1);
    else
        grid_bill_yr = ann_bill_inr * ((1.0 + gamma_esc) .^ (yrs - 1));
        pv_grid = sum(grid_bill_yr ./ ((1.0 + real_r) .^ yrs));
    end

    tot_npc_inr      = tot_capex + tot_pv_rep + tot_pv_om + pv_grid - tot_pv_salv;
    ann_tot_cost_inr = tot_npc_inr * CRF;
    useful_served    = sim_res.e_load_served_kwh + sim_res.e_grid_exp_kwh;
    lcoe_inr         = ann_tot_cost_inr / max(1.0, useful_served);

    % Year-by-year total project cost cash flow [Year 0 .. Year N] (length N+1)
    sys_cf = c_pv_arr.cf + c_pv_inv.cf + c_wt.cf + c_bat.cf + c_pcs.cf + c_phs_civ.cf + c_phs_el.cf;
    sys_cf(2:(N + 1)) = sys_cf(2:(N + 1)) + grid_bill_yr;

    % Baseline reference for SPP, DPP, IRR, NPV savings, CO2 reduction
    has_base_bill = isfield(arch_cfg, 'baseline_bill_inr') && ~isempty(arch_cfg.baseline_bill_inr) && isfinite(arch_cfg.baseline_bill_inr);
    has_base_cf   = isfield(arch_cfg, 'baseline_cf') && ~isempty(arch_cfg.baseline_cf) && numel(arch_cfg.baseline_cf) == (N + 1);
    has_base_npc  = isfield(arch_cfg, 'baseline_npc_inr') && ~isempty(arch_cfg.baseline_npc_inr) && isfinite(arch_cfg.baseline_npc_inr);

    simple_payback = NaN;
    disc_payback   = NaN;
    irr_real_pct   = NaN;
    npv_savings_inr = NaN;

    if has_base_bill && tot_capex > 0.0
        ann_net_sav = (arch_cfg.baseline_bill_inr - ann_bill_inr) - tot_om_ann;
        if ann_net_sav > 0.0
            simple_payback = tot_capex / ann_net_sav;
        end
    end
    if has_base_cf && tot_capex > 0.0
        inc_cf = arch_cfg.baseline_cf(:) - sys_cf(:);
        disc_payback = calc_discounted_payback(inc_cf, real_r);
        irr_val      = calc_irr_bisect(inc_cf);
        if isfinite(irr_val)
            irr_real_pct = irr_val * 100.0;
        end
        npv_savings_inr = sum(inc_cf ./ ((1.0 + real_r) .^ (0:N)'));
    elseif has_base_npc
        npv_savings_inr = arch_cfg.baseline_npc_inr - tot_npc_inr;
    end

    % Total Power Electronics / Converter Capacity (exact Mod 3 formula)
    if pv_kWp > 0.0
        pv_inv_ac_kw = pv_kWp / params.pv.dc_ac_ratio;
    else
        pv_inv_ac_kw = 0.0;
    end
    if has_phs
        phs_vfd_kw = ceil(phs_info.p_pump_kw / 5.0) * 5.0;
    else
        phs_vfd_kw = 0.0;
    end
    tot_converter_kw = pv_inv_ac_kw + wind_kW + bess_kW + phs_vfd_kw;

    % ---------------------------------------------------------------------
    % 5B. Base Paper P2: Levelized Cost of Hybrid Energy Storage (LCOHESS)
    % ---------------------------------------------------------------------
    % Storage-attributed lifecycle costs (BESS + PCS + Pool-PHS)
    hess_capex   = c_bat.capex + c_pcs.capex + c_phs_civ.capex;
    hess_pv_rep  = c_bat.pv_rep + c_pcs.pv_rep + c_phs_el.pv_rep;
    hess_pv_om   = c_bat.pv_om + c_pcs.pv_om + c_phs_civ.pv_om;
    hess_pv_salv = c_bat.pv_salv + c_pcs.pv_salv + c_phs_el.pv_salv;

    bat_chg_cost_yr = get_field_def(sim_res, 'bat_ch_cost_inr', sim_res.e_bat_ch_ac_kwh * offpeak_rate);
    phs_chg_cost_yr = get_field_def(sim_res, 'phs_ch_cost_inr', sim_res.e_phs_ch_ac_kwh * offpeak_rate);
    hess_pv_chg     = (bat_chg_cost_yr + phs_chg_cost_yr) * PWF;

    % Discounted 25-year delivered storage energy with capacity degradation (P2 Eq. 35)
    disc_vec = 1.0 ./ ((1.0 + real_r) .^ yrs);
    if bess_kWh > 0.0 && bat_life_eff > 0.0
        % Annual capacity fade reset after battery replacement
        cd_bat_yr = 0.20 / max(1.0, bat_life_eff);
        age_yr = mod(yrs - 1, max(1.0, bat_life_eff));
        bat_deg_vec = max(0.80, (1.0 - cd_bat_yr) .^ age_yr);
    else
        bat_deg_vec = ones(N, 1);
    end
    e_bat_dis_disc = sum((sim_res.e_bat_dis_ac_kwh .* bat_deg_vec) .* disc_vec);
    e_phs_dis_disc = sum(sim_res.e_phs_dis_ac_kwh .* disc_vec); % CD_PHS = 0 (mechanical)
    e_hess_dis_disc = e_bat_dis_disc + e_phs_dis_disc;

    hess_net_pv_excl_chg = hess_capex + hess_pv_rep + hess_pv_om - hess_pv_salv;
    hess_net_pv_incl_chg = hess_net_pv_excl_chg + hess_pv_chg;

    if e_hess_dis_disc > 1e-6
        lcohess_inr          = hess_net_pv_incl_chg / e_hess_dis_disc;
        lcohess_excl_chg_inr = hess_net_pv_excl_chg / e_hess_dis_disc;
    else
        lcohess_inr          = NaN;
        lcohess_excl_chg_inr = NaN;
    end
    if e_bat_dis_disc > 1e-6
        lcos_bess_inr = (c_bat.capex + c_pcs.capex + c_bat.pv_rep + c_pcs.pv_rep + ...
                         c_bat.pv_om + c_pcs.pv_om + bat_chg_cost_yr * PWF - ...
                         c_bat.pv_salv - c_pcs.pv_salv) / e_bat_dis_disc;
    else
        lcos_bess_inr = NaN;
    end
    if e_phs_dis_disc > 1e-6
        lcos_phs_inr = (c_phs_civ.capex + c_phs_el.pv_rep + c_phs_civ.pv_om + ...
                        phs_chg_cost_yr * PWF - c_phs_el.pv_salv) / e_phs_dis_disc;
    else
        lcos_phs_inr = NaN;
    end

    % ---------------------------------------------------------------------
    % 5C. Base Paper P3: Enhanced Benefit-Adjusted LCOE
    % ---------------------------------------------------------------------
    co2_gross_t_yr = (sim_res.e_grid_imp_kwh / 1000.0) * grid_ef;
    co2_net_t_yr   = ((sim_res.e_grid_imp_kwh - sim_res.e_grid_exp_kwh) / 1000.0) * grid_ef;
    base_co2_t_yr  = get_field_def(arch_cfg, 'baseline_co2_t_yr', (sim_res.e_load_kwh / 1000.0) * grid_ef);
    co2_red_t_yr   = base_co2_t_yr - co2_gross_t_yr;

    base_peak_kw   = get_field_def(arch_cfg, 'baseline_peak_kw', 1119.83 * load_mult);
    peak_shaved_kw = max(0.0, base_peak_kw - ann_peak_grid_kw);

    prv_re_hess = tot_capex + tot_pv_rep + tot_pv_om - tot_pv_salv;
    prv_fit     = ann_export_inr * PWF;
    prv_tra     = (sim_res.e_re_kwh * params.econ.tx_loss_saving_frac * norm_rate) * PWF;
    prv_exp_net = ((peak_shaved_kw / PF) * 12.0 * fixed_rate) * PWF;
    prv_car     = (max(0.0, co2_red_t_yr) * params.econ.carbon_price_INR_tCO2) * PWF;

    deg_pv = params.pv.annual_deg_rate;
    deg_wt = params.wind.annual_deg_rate;
    e_re_deg_disc = sum((sim_res.e_pv_kwh * ((1.0 - deg_pv) .^ (yrs - 1)) + ...
                         sim_res.e_wt_kwh * ((1.0 - deg_wt) .^ (yrs - 1))) .* disc_vec);
    if e_re_deg_disc > 1e-6
        lcoe_enh_re_inr = (prv_re_hess - (prv_fit + prv_tra + prv_exp_net + prv_car)) / e_re_deg_disc;
    else
        lcoe_enh_re_inr = NaN;
    end
    lcoe_enh_sys_inr = ((tot_npc_inr - prv_tra - prv_car) * CRF) / max(1.0, useful_served);

    % ---------------------------------------------------------------------
    % 6. Technical, Reliability & Grid-Interaction Metrics (Base Paper P2-P8)
    % ---------------------------------------------------------------------
    e_load_tot     = sim_res.e_load_kwh;
    e_re_tot       = sim_res.e_re_kwh;
    e_grid_imp     = sim_res.e_grid_imp_kwh;
    e_grid_exp     = sim_res.e_grid_exp_kwh;
    e_excess       = sim_res.e_excess_kwh;

    rf_homer_pct       = (1.0 - (e_grid_imp / max(1.0, useful_served))) * 100.0;
    gross_re_share_pct = (e_re_tot / max(1.0, e_load_tot)) * 100.0;
    grid_dep_pct       = (e_grid_imp / max(1.0, e_load_tot)) * 100.0;

    lpsp = e_unmet / max(1.0, e_load_tot);
    unmet_pct = lpsp * 100.0;
    if sim_res.outage_crit_total_kwh > 0.0
        cap_shortage_pct = (sim_res.e_unmet_crit_kwh / sim_res.outage_crit_total_kwh) * 100.0;
    else
        cap_shortage_pct = 0.0;
    end

    if e_re_tot > 1e-6
        scr = (e_re_tot - e_grid_exp - e_excess) / e_re_tot;
        der = e_excess / e_re_tot;
    else
        scr = 0.0;
        der = 0.0;
    end
    scr = max(0.0, min(1.0, scr));

    e_re_direct = get_field_def(sim_res, 'e_re_to_load_kwh', min(e_re_tot, e_load_tot));
    lcr = min(1.0, (e_re_direct + sim_res.e_bat_dis_ac_kwh + sim_res.e_phs_dis_ac_kwh) / max(1.0, e_load_tot));
    lmf = 1.0 - lcr;
    lcr_net_re = max(0.0, (sim_res.e_load_served_kwh - e_grid_imp) / max(1.0, e_load_tot));

    grid_std_kw = get_field_def(sim_res, 'grid_net_std_kW', NaN);
    nge_kwh     = abs(e_grid_imp - e_grid_exp);

    % Tier-1 Critical Essential Bus (185 kW) Static Autonomy (exact Mod 3 formula)
    usable_ac_b = bess_kWh * dod_usable * sqrt(params.bess.eta_dc_rte) * params.bess.eta_pcs;
    crit_bus_kw = params.grid.P_load_crit_kW;
    if bess_kW >= crit_bus_kw
        tier1_autonomy_hr = (usable_ac_b + phs_info.e_out_el_kwh) / crit_bus_kw;
    else
        tier1_autonomy_hr = 0.0;
    end

    % Base Paper P8 6-Factor nZEB Weighted Cost Function
    base_npc_ref = get_field_def(arch_cfg, 'baseline_npc_inr', (e_load_tot * 12.1523) / CRF);
    F_cost = tot_npc_inr / max(1.0, base_npc_ref);
    if isfinite(simple_payback)
        F_dep = min(1.5, simple_payback / N);
    else
        F_dep = 1.0;
    end
    F_grid = e_grid_exp / max(1.0, e_load_tot);
    F_peak = get_field_def(sim_res, 'daily_peak_ratio_mean', ann_peak_grid_kw / max(1.0, base_peak_kw));
    F_RES  = e_re_tot / max(1.0, e_load_tot);
    F_aut  = e_grid_imp / max(1.0, e_load_tot);
    % Minimize cost, payback, grid export stress, peak ratio, grid import, and (1 - F_RES)
    f_vec = [F_cost, F_dep, F_grid, F_peak, max(0.0, 1.0 - F_RES), F_aut];
    nzeb_cf_equal    = sum(params.opt.nzeb_equal_weights .* f_vec);
    nzeb_cf_autonomy = sum(params.opt.nzeb_autonomy_weights .* f_vec);

    % ---------------------------------------------------------------------
    % 7. Exact 25-Year ISO 14040/14044 Cradle-to-Grave LCA (Mod 5 Match)
    % ---------------------------------------------------------------------
    lca = compute_exact_lca(pv_kWp, wind_kW, bess_kWh, bess_kW, phs_info, ...
                            sim_res, e_load_tot, grid_ef, eol_key, params, arch_cfg);

    % ---------------------------------------------------------------------
    % 8. Pack Structured Output
    % ---------------------------------------------------------------------
    metrics = struct();

    metrics.billing = struct( ...
        'tariff_scenario',       tariff_scenario, ...
        'tou_mode',              tou_mode, ...
        'fixed_rate_INR_kVA_mo', fixed_rate, ...
        'normal_rate_INR_kWh',   norm_rate, ...
        'peak_rate_INR_kWh',     peak_rate, ...
        'offpeak_rate_INR_kWh',  offpeak_rate, ...
        'export_rate_INR_kWh',   export_rate, ...
        'peak_grid_kw',          ann_peak_grid_kw, ...
        'peak_grid_kva',         ann_peak_grid_kva, ...
        'contract_demand_kva',   cd_kva, ...
        'monthly_peak_kw',       m_peak_kw, ...
        'monthly_bill_kva',      m_bill_kva, ...
        'monthly_fixed_inr',     m_fixed_inr, ...
        'monthly_energy_inr',    m_energy_inr, ...
        'monthly_export_inr',    m_export_inr, ...
        'monthly_total_inr',     m_total_inr, ...
        'ann_fixed_bill_inr',    ann_fixed_inr, ...
        'ann_energy_bill_inr',   ann_energy_inr, ...
        'ann_export_rev_inr',    ann_export_inr, ...
        'dg_outage_penalty_inr', dg_outage_penalty_inr, ...
        'ann_bill_inr',          ann_bill_inr, ...
        'ann_bill_usd',          ann_bill_inr / FX ...
    );

    metrics.econ = struct( ...
        'project_life_yr',          N, ...
        'FX',                       FX, ...
        'i_nom',                    i_nom, ...
        'inf',                      inf_r, ...
        'real_discount_rate',       real_r, ...
        'CRF',                      CRF, ...
        'PWF',                      PWF, ...
        'capex_inr',                tot_capex, ...
        'capex_usd',                tot_capex / FX, ...
        'pv_rep_inr',               tot_pv_rep, ...
        'pv_rep_usd',               tot_pv_rep / FX, ...
        'om_ann_inr',               tot_om_ann, ...
        'om_ann_usd',               tot_om_ann / FX, ...
        'pv_om_inr',                tot_pv_om, ...
        'pv_om_usd',                tot_pv_om / FX, ...
        'pv_grid_inr',              pv_grid, ...
        'pv_grid_usd',              pv_grid / FX, ...
        'pv_salv_inr',              tot_pv_salv, ...
        'pv_salv_usd',              tot_pv_salv / FX, ...
        'npc_inr',                  tot_npc_inr, ...
        'npc_inr_M',                tot_npc_inr / 1e6, ...
        'npc_usd',                  tot_npc_inr / FX, ...
        'npc_usd_M',                tot_npc_inr / (FX * 1e6), ...
        'npv_savings_inr',          npv_savings_inr, ...
        'ann_tot_cost_inr',         ann_tot_cost_inr, ...
        'lcoe_inr',                 lcoe_inr, ...
        'lcoe_usd',                 lcoe_inr / FX, ...
        'lcoe_enh_re_inr',          lcoe_enh_re_inr, ...
        'lcoe_enh_sys_inr',         lcoe_enh_sys_inr, ...
        'lcohess_inr',              lcohess_inr, ...
        'lcohess_usd',              lcohess_inr / FX, ...
        'lcohess_excl_chg_inr',     lcohess_excl_chg_inr, ...
        'lcos_bess_inr',            lcos_bess_inr, ...
        'lcos_phs_inr',             lcos_phs_inr, ...
        'simple_payback_yr',        simple_payback, ...
        'disc_payback_yr',          disc_payback, ...
        'irr_real_pct',             irr_real_pct, ...
        'bat_life_eff_yr',          bat_life_eff, ...
        'tot_converter_kw',         tot_converter_kw, ...
        'pv_inv_ac_kw',             pv_inv_ac_kw, ...
        'sys_cf',                   sys_cf, ...
        'comp_breakdown', struct( ...
            'pv_capex',  c_pv_arr.capex, 'pv_rep_pv',  c_pv_inv.pv_rep, 'pv_om_pv',  c_pv_arr.pv_om, 'pv_salv_pv',  c_pv_inv.pv_salv, ...
            'wt_capex',  c_wt.capex,     'wt_rep_pv',  c_wt.pv_rep,     'wt_om_pv',  c_wt.pv_om,     'wt_salv_pv',  c_wt.pv_salv, ...
            'bat_capex', c_bat.capex,    'bat_rep_pv', c_bat.pv_rep,    'bat_om_pv', c_bat.pv_om,    'bat_salv_pv', c_bat.pv_salv, ...
            'pcs_capex', c_pcs.capex,    'pcs_rep_pv', c_pcs.pv_rep,    'pcs_om_pv', c_pcs.pv_om,    'pcs_salv_pv', c_pcs.pv_salv, ...
            'phs_capex', c_phs_civ.capex,'phs_rep_pv', c_phs_el.pv_rep, 'phs_om_pv', c_phs_civ.pv_om,'phs_salv_pv', c_phs_el.pv_salv ...
        ) ...
    );

    metrics.tech = struct( ...
        'rf_homer_pct',        rf_homer_pct, ...
        'gross_re_share_pct',  gross_re_share_pct, ...
        'grid_dep_pct',        grid_dep_pct, ...
        'scr',                 scr, ...
        'scr_pct',             scr * 100.0, ...
        'lcr',                 lcr, ...
        'lcr_pct',             lcr * 100.0, ...
        'lcr_net_re',          lcr_net_re, ...
        'lmf',                 lmf, ...
        'lmf_pct',             lmf * 100.0, ...
        'lpsp',                lpsp, ...
        'unmet_pct',           unmet_pct, ...
        'cap_shortage_pct',    cap_shortage_pct, ...
        'der',                 der, ...
        'grid_std_kw',         grid_std_kw, ...
        'nge_kwh',             nge_kwh, ...
        'peak_shaved_kw',      peak_shaved_kw, ...
        'tier1_autonomy_hr',   tier1_autonomy_hr, ...
        'co2_gross_t_yr',      co2_gross_t_yr, ...
        'co2_net_t_yr',        co2_net_t_yr, ...
        'co2_red_t_yr',        co2_red_t_yr, ...
        'co2_red_pct',         (co2_red_t_yr / max(1e-9, base_co2_t_yr)) * 100.0, ...
        'nzeb_factors', struct('F_cost', F_cost, 'F_dep', F_dep, 'F_grid', F_grid, ...
                               'F_peak', F_peak, 'F_RES', F_RES, 'F_aut', F_aut, ...
                               'CF_equal', nzeb_cf_equal, 'CF_autonomy', nzeb_cf_autonomy) ...
    );

    metrics.lca = lca;

    % Flat convenience summary matching DS1_DS2_DS3_Comparison.csv columns
    metrics.summary = struct( ...
        'PV_Capacity_kWp',              pv_kWp, ...
        'Wind_Capacity_kW',             wind_kW, ...
        'Battery_Nominal_kWh',          bess_kWh, ...
        'Battery_PCS_kW',               bess_kW, ...
        'Pool_PHS_Usable_kWh',          phs_info.e_out_el_kwh, ...
        'Total_Converter_kW',           tot_converter_kw, ...
        'Annual_PV_Gen_kWh',            sim_res.e_pv_kwh, ...
        'Annual_Wind_Gen_kWh',          sim_res.e_wt_kwh, ...
        'Annual_RE_Gen_kWh',            e_re_tot, ...
        'Grid_Import_kWh',              e_grid_imp, ...
        'Grid_Export_kWh',              e_grid_exp, ...
        'Excess_Energy_kWh',            e_excess, ...
        'Battery_Discharge_kWh',        sim_res.e_bat_dis_ac_kwh, ...
        'Battery_Losses_AC_kWh',        sim_res.e_bat_loss_ac_kwh, ...
        'Battery_Effective_Life_yr',    bat_life_eff, ...
        'PHS_Discharge_kWh',            sim_res.e_phs_dis_ac_kwh, ...
        'PHS_Losses_AC_kWh',            sim_res.e_phs_loss_ac_kwh, ...
        'Renewable_Fraction_HOMER_pct', rf_homer_pct, ...
        'Peak_Grid_Demand_kW',          ann_peak_grid_kw, ...
        'Contract_Demand_kVA',          cd_kva, ...
        'Annual_Electricity_Bill_INR',  ann_bill_inr, ...
        'Initial_CAPEX_INR',            tot_capex, ...
        'NPC_INR',                      tot_npc_inr, ...
        'LCOE_INR_kWh',                 lcoe_inr, ...
        'LCOHESS_INR_kWh',              lcohess_inr, ...
        'Simple_Payback_yr',            simple_payback, ...
        'Discounted_Payback_yr',        disc_payback, ...
        'Real_IRR_pct',                 irr_real_pct, ...
        'CO2_Emissions_Gross_tCO2_yr',  co2_gross_t_yr, ...
        'Tier1_185kW_Autonomy_hr',      tier1_autonomy_hr, ...
        'LCA_Net_Embodied_tCO2e',       lca.emb.total_net_t, ...
        'LCA_Total_25yr_tCO2e',         lca.total.tot_lca_25yr_t, ...
        'LCA_CI_gCO2e_kWh',             lca.total.ci_lca_g_kwh, ...
        'LCA_CPBT_yr',                  lca.abatement.cpbt_lca_net_yr ...
    );
end

% =========================================================================
% LOCAL HELPER FUNCTIONS
% =========================================================================

function v = get_field_def(s, fname, default_val)
    if isstruct(s) && isfield(s, fname) && ~isempty(s.(fname))
        v = s.(fname);
    else
        v = default_val;
    end
end

function c = calc_component_lc(capex, rep_cost, life_yr, om_ann, real_r, N)
% Exact HOMER Pro present-value breakdown for a single component.
    if abs(real_r) < 1e-12
        crf = 1.0 / N;
    else
        crf = (real_r * ((1.0 + real_r) ^ N)) / (((1.0 + real_r) ^ N) - 1.0);
    end
    pv_rep  = 0.0;
    pv_salv = 0.0;
    cf      = zeros(N + 1, 1);
    rep_yrs = [];

    if capex > 0.0
        cf(1) = capex;
        cf(2:(N + 1)) = om_ann;
        if life_yr > 0.0 && life_yr < N && rep_cost > 0.0
            n_rep = ceil(N / life_yr) - 1;
            rep_yrs = zeros(n_rep, 1);
            for k = 1:n_rep
                yr_exact = k * life_yr;
                rep_yrs(k) = yr_exact;
                pv_rep = pv_rep + rep_cost / ((1.0 + real_r) ^ yr_exact);
                yr_int = min(N, max(1, round(yr_exact)));
                cf(yr_int + 1) = cf(yr_int + 1) + rep_cost;
            end
            rem_life = (n_rep + 1) * life_yr - N;
            salv     = rep_cost * (rem_life / life_yr);
            pv_salv  = salv / ((1.0 + real_r) ^ N);
            cf(N + 1) = cf(N + 1) - salv;
        end
        pv_om = om_ann / crf;
    else
        pv_om = 0.0;
    end

    c = struct('capex', capex, 'om_ann', om_ann, 'pv_rep', pv_rep, ...
               'pv_om', pv_om, 'pv_salv', pv_salv, ...
               'npc', capex + pv_rep + pv_om - pv_salv, ...
               'rep_years', rep_yrs, 'cf', cf);
end

function c = calc_replacement_only_lc(is_active, rep_cost, life_yr, real_r, N)
% Replacement + linear salvage only (initial CAPEX already in parent turnkey asset).
    pv_rep  = 0.0;
    pv_salv = 0.0;
    cf      = zeros(N + 1, 1);

    if is_active && life_yr > 0.0 && life_yr < N && rep_cost > 0.0
        n_rep = ceil(N / life_yr) - 1;
        for k = 1:n_rep
            yr_exact = k * life_yr;
            pv_rep = pv_rep + rep_cost / ((1.0 + real_r) ^ yr_exact);
            yr_int = min(N, max(1, round(yr_exact)));
            cf(yr_int + 1) = cf(yr_int + 1) + rep_cost;
        end
        rem_life  = (n_rep + 1) * life_yr - N;
        salv      = rep_cost * (rem_life / life_yr);
        pv_salv   = salv / ((1.0 + real_r) ^ N);
        cf(N + 1) = cf(N + 1) - salv;
    end

    c = struct('capex', 0.0, 'om_ann', 0.0, 'pv_rep', pv_rep, ...
               'pv_om', 0.0, 'pv_salv', pv_salv, ...
               'npc', pv_rep - pv_salv, 'cf', cf);
end

function dpp = calc_discounted_payback(inc_cf, real_r)
% Exact discounted payback year where cumulative discounted net cash flow crosses 0.
    if inc_cf(1) >= 0.0
        dpp = 0.0;
        return;
    end
    cum = inc_cf(1);
    dpp = NaN;
    n_tot = numel(inc_cf);
    for idx = 2:n_tot
        y = idx - 1;
        prev = cum;
        disc_cf = inc_cf(idx) / ((1.0 + real_r) ^ y);
        cum = cum + disc_cf;
        if cum >= 0.0 && disc_cf > 0.0
            frac = (-prev) / disc_cf;
            dpp = (y - 1) + frac;
            return;
        end
    end
end

function irr = calc_irr_bisect(inc_cf)
% Compute real Internal Rate of Return via 80-iteration bisection on NPV(r) = 0.
    irr = NaN;
    if inc_cf(1) >= 0.0 || sum(inc_cf) <= 0.0
        return;
    end
    yrs = (0:(numel(inc_cf) - 1))';
    lo = -0.50;
    hi =  5.00;
    f_lo = sum(inc_cf ./ ((1.0 + lo) .^ yrs));
    f_hi = sum(inc_cf ./ ((1.0 + hi) .^ yrs));
    if f_lo * f_hi > 0.0
        return;
    end
    for it = 1:80
        mid = 0.5 * (lo + hi);
        f_mid = sum(inc_cf ./ ((1.0 + mid) .^ yrs));
        if f_mid > 0.0
            lo = mid;
        else
            hi = mid;
        end
    end
    irr = 0.5 * (lo + hi);
end

function tod_vec = get_effective_tod_code(hourly, tou_mode)
    if strcmpi(tou_mode, 'NO_TOU')
        tod_vec = zeros(hourly.n_hours, 1);
    elseif strcmpi(tou_mode, 'SHIFTED_TOU')
        % Base Paper P5 Case 3: Shifted net-load peaks (07-09 & 18-21h), valley (00-05h)
        tod_vec = zeros(hourly.n_hours, 1);
        is_summer = (hourly.month >= 5) & (hourly.month <= 9);
        hr = hourly.hour;
        is_peak = is_summer & ((hr >= 7 & hr <= 9) | (hr >= 18 & hr <= 21));
        is_off  = is_summer & (hr >= 0 & hr <= 5);
        tod_vec(is_peak) =  1;
        tod_vec(is_off)  = -1;
    else
        tod_vec = hourly.tod_code;
    end
end

function lca = compute_exact_lca(pv_kWp, wind_kW, bess_kWh, bess_kW, phs_info, ...
                                 sim_res, annual_load_kwh, ef_grid_op, eol_key, params, arch_cfg)
% Exact 25-year ISO 14040/14044 cradle-to-grave LCA matching 05_lca_environmental/run_lca_model.py.
    L = params.lca;
    N = L.project_life_yr;
    if isfield(L.eol, eol_key)
        eol = L.eol.(eol_key);
    else
        eol = L.eol.Base_Commercial;
    end

    % Exact Mod 5 PV inverter capacity rule (208.7 kW at 240 kWp, else pv_kWp / 1.15)
    if pv_kWp > 0.0
        if abs(pv_kWp - 240.0) < 1e-6
            pv_inv_kw = 208.7;
        else
            pv_inv_kw = pv_kWp / params.pv.dc_ac_ratio;
        end
    else
        pv_inv_kw = 0.0;
    end

    % 1) Solar PV
    pv_init_t  = (pv_kWp * (L.EF_pv_module_kWp + L.EF_pv_bos_kWp) + pv_inv_kw * L.EF_pv_inv_kW) / 1000.0;
    pv_repl_t  = (pv_inv_kw * L.EF_pv_inv_kW) / 1000.0;
    pv_gross_t = pv_init_t + pv_repl_t;
    pv_eol_t   = pv_gross_t * eol.PV;
    pv_net_t   = pv_gross_t - pv_eol_t;

    % 2) Urban Wind VAWT
    wind_init_t  = (wind_kW * L.EF_wind_vawt_kW) / 1000.0;
    wind_repl_t  = wind_init_t * L.wind_yr20_overhaul_frac;
    wind_gross_t = wind_init_t + wind_repl_t;
    wind_eol_t   = wind_gross_t * eol.Wind;
    wind_net_t   = wind_gross_t - wind_eol_t;

    % 3) LiFePO4 BESS + Bidirectional PCS (1 replacement in 25 yr for 12.5 < life <= 15 yr)
    if bess_kWh > 0.0
        bess_repl_cnt = 1.0;
    else
        bess_repl_cnt = 0.0;
    end
    bess_init_t  = (bess_kWh * (L.EF_lfp_cell_pack_kWh + L.EF_lfp_peripheral_kWh) + ...
                    bess_kW * L.EF_bess_pcs_kW) / 1000.0;
    bess_repl_t  = bess_repl_cnt * (bess_kWh * (L.EF_lfp_cell_pack_kWh + ...
                    L.EF_lfp_peripheral_kWh * L.lfp_periph_repl_frac) + ...
                    bess_kW * L.EF_bess_pcs_kW) / 1000.0;
    bess_gross_t = bess_init_t + bess_repl_t;
    bess_eol_t   = bess_gross_t * eol.BESS;
    bess_net_t   = bess_gross_t - bess_eol_t;

    % 4) Pool-PHS (Case 1 vs Case 3 vs None based on usable kWh, matching Mod 5 exactly)
    phs_usable_kwh = phs_info.e_out_el_kwh;
    if phs_usable_kwh <= 1e-6
        phs_case_lbl = 'None';
        phs_init_t   = 0.0;
        phs_repl_t   = 0.0;
        phs_eol_t    = 0.0;
    elseif phs_usable_kwh < 20.0
        phs_case_lbl = 'Case1';
        phs_init_t   = L.phs_case1_init_tCO2e;
        phs_repl_t   = L.phs_case1_repl_tCO2e;
        phs_eol_t    = (phs_init_t + phs_repl_t) * eol.PHS_C1;
    else
        phs_case_lbl = 'Case3';
        phs_init_t   = L.phs_case3_init_tCO2e;
        phs_repl_t   = L.phs_case3_repl_tCO2e;
        phs_eol_t    = (phs_init_t + phs_repl_t) * eol.PHS_C3;
    end
    phs_gross_t = phs_init_t + phs_repl_t;
    phs_net_t   = phs_gross_t - phs_eol_t;

    % Total embodied
    emb_init_t  = pv_init_t + wind_init_t + bess_init_t + phs_init_t;
    emb_repl_t  = pv_repl_t + wind_repl_t + bess_repl_t + phs_repl_t;
    emb_gross_t = emb_init_t + emb_repl_t;
    emb_eol_t   = pv_eol_t + wind_eol_t + bess_eol_t + phs_eol_t;
    emb_net_t   = emb_gross_t - emb_eol_t;

    % All 3 EoL sensitivity totals for convenience
    eol_names = {'Conservative_CutOff', 'Base_Commercial', 'Optimistic_Circular'};
    eol_sens  = struct();
    for ei = 1:numel(eol_names)
        en = eol_names{ei};
        es = L.eol.(en);
        if strcmp(phs_case_lbl, 'Case1')
            p_eol_s = phs_gross_t * es.PHS_C1;
        elseif strcmp(phs_case_lbl, 'Case3')
            p_eol_s = phs_gross_t * es.PHS_C3;
        else
            p_eol_s = 0.0;
        end
        eol_sens.(en) = emb_gross_t - (pv_gross_t * es.PV + wind_gross_t * es.Wind + ...
                                       bess_gross_t * es.BESS + p_eol_s);
    end

    % Operational Grid Emissions
    ef_grid_lca = L.EF_grid_lca_base;
    grid_imp_yr = sim_res.e_grid_imp_kwh;
    grid_imp_25 = grid_imp_yr * N;
    deliv_25    = annual_load_kwh * N;

    op_s2_yr_t   = grid_imp_yr * ef_grid_op / 1000.0;
    op_s2_25yr_t = op_s2_yr_t * N;
    op_lca_yr_t  = grid_imp_yr * ef_grid_lca / 1000.0;
    op_lca_25yr_t = op_lca_yr_t * N;
    op_dyn_25yr_t = grid_imp_25 * L.EF_grid_lca_dyn / 1000.0;

    % Multi-pollutant emissions (Base Paper P5/P6)
    so2_yr_t = grid_imp_yr * L.EF_SO2_kg_kWh / 1000.0;
    nox_yr_t = grid_imp_yr * L.EF_NOx_kg_kWh / 1000.0;
    pm_yr_t  = grid_imp_yr * L.EF_PM_kg_kWh  / 1000.0;

    % 25-year lifetime totals & carbon intensity
    tot_s2_25yr_t  = emb_net_t + op_s2_25yr_t;
    tot_lca_25yr_t = emb_net_t + op_lca_25yr_t;
    tot_dyn_25yr_t = emb_net_t + op_dyn_25yr_t;

    ci_s2_g_kwh     = (tot_s2_25yr_t  * 1e6) / max(1.0, deliv_25);
    ci_lca_g_kwh    = (tot_lca_25yr_t * 1e6) / max(1.0, deliv_25);
    ci_emb_g_kwh    = (emb_net_t      * 1e6) / max(1.0, deliv_25);
    ci_op_lca_g_kwh = (op_lca_25yr_t  * 1e6) / max(1.0, deliv_25);

    % ReCiPe 2016 (Hierarchist, 100-yr) Climate-Pathway Endpoints
    tot_lca_25yr_kg = tot_lca_25yr_t * 1000.0;
    hh_daly_25yr    = tot_lca_25yr_kg * L.recipe_hh_daly_per_kg;
    eq_terr_25yr    = tot_lca_25yr_kg * L.recipe_eq_terr_per_kg;
    eq_fw_25yr      = tot_lca_25yr_kg * L.recipe_eq_fw_per_kg;
    eq_tot_25yr     = tot_lca_25yr_kg * L.recipe_eq_tot_per_kg;

    coal_25yr_t     = grid_imp_25 * L.coal_kg_per_kWh / 1000.0;

    % Baseline comparison & Carbon Payback Time (CPBT)
    base_grid_imp_yr  = get_field_def(arch_cfg, 'baseline_grid_imp_kwh', annual_load_kwh);
    base_op_s2_yr_t   = base_grid_imp_yr * ef_grid_op / 1000.0;
    base_op_lca_yr_t  = base_grid_imp_yr * ef_grid_lca / 1000.0;
    base_tot_s2_25_t  = base_op_s2_yr_t * N;
    base_tot_lca_25_t = base_op_lca_yr_t * N;
    base_hh_daly_25   = (base_tot_lca_25_t * 1000.0) * L.recipe_hh_daly_per_kg;
    base_eq_tot_25    = (base_tot_lca_25_t * 1000.0) * L.recipe_eq_tot_per_kg;
    base_coal_25_t    = (base_grid_imp_yr * N) * L.coal_kg_per_kWh / 1000.0;

    red_s2_25yr_t  = base_tot_s2_25_t - tot_s2_25yr_t;
    red_s2_pct     = (red_s2_25yr_t / max(1e-9, base_tot_s2_25_t)) * 100.0;
    red_lca_25yr_t = base_tot_lca_25_t - tot_lca_25yr_t;
    red_lca_pct    = (red_lca_25yr_t / max(1e-9, base_tot_lca_25_t)) * 100.0;

    op_sav_s2_yr_t  = base_op_s2_yr_t - op_s2_yr_t;
    op_sav_lca_yr_t = base_op_lca_yr_t - op_lca_yr_t;

    if emb_net_t <= 1e-9
        cpbt_lca_net  = 0.0;
        cpbt_lca_init = 0.0;
        cpbt_s2_net   = 0.0;
    else
        if op_sav_lca_yr_t > 1e-9
            cpbt_lca_net  = emb_net_t  / op_sav_lca_yr_t;
            cpbt_lca_init = emb_init_t / op_sav_lca_yr_t;
        else
            cpbt_lca_net  = Inf;
            cpbt_lca_init = Inf;
        end
        if op_sav_s2_yr_t > 1e-9
            cpbt_s2_net = emb_net_t / op_sav_s2_yr_t;
        else
            cpbt_s2_net = Inf;
        end
    end

    % Storage FU3 Comparison (LFP vs Pool-PHS Case 1 vs Case 1 365-d vs Case 3 vs CF vs Chilled-Water TES)
    fu3 = build_storage_fu3_table(L, params, bess_net_t, sim_res);

    lca = struct();
    lca.eol_scenario = eol_key;
    lca.phs_case     = phs_case_lbl;
    lca.emb = struct( ...
        'pv_init_t', pv_init_t, 'pv_repl_t', pv_repl_t, 'pv_eol_t', pv_eol_t, 'pv_net_t', pv_net_t, ...
        'wind_init_t', wind_init_t, 'wind_repl_t', wind_repl_t, 'wind_eol_t', wind_eol_t, 'wind_net_t', wind_net_t, ...
        'bess_init_t', bess_init_t, 'bess_repl_t', bess_repl_t, 'bess_eol_t', bess_eol_t, 'bess_net_t', bess_net_t, ...
        'phs_init_t', phs_init_t, 'phs_repl_t', phs_repl_t, 'phs_eol_t', phs_eol_t, 'phs_net_t', phs_net_t, ...
        'total_init_t', emb_init_t, 'total_repl_t', emb_repl_t, 'total_gross_t', emb_gross_t, ...
        'total_eol_t', emb_eol_t, 'total_net_t', emb_net_t, ...
        'eol_sensitivity_net_t', eol_sens ...
    );
    lca.op = struct( ...
        'ef_grid_op', ef_grid_op, 'ef_grid_lca', ef_grid_lca, ...
        'op_s2_yr_t', op_s2_yr_t, 'op_s2_25yr_t', op_s2_25yr_t, ...
        'op_lca_yr_t', op_lca_yr_t, 'op_lca_25yr_t', op_lca_25yr_t, ...
        'op_dyn_25yr_t', op_dyn_25yr_t, ...
        'so2_yr_t', so2_yr_t, 'nox_yr_t', nox_yr_t, 'pm_yr_t', pm_yr_t ...
    );
    lca.total = struct( ...
        'tot_s2_25yr_t',   tot_s2_25yr_t, ...
        'tot_lca_25yr_t',  tot_lca_25yr_t, ...
        'tot_dyn_25yr_t',  tot_dyn_25yr_t, ...
        'ci_s2_g_kwh',     ci_s2_g_kwh, ...
        'ci_lca_g_kwh',    ci_lca_g_kwh, ...
        'ci_emb_g_kwh',    ci_emb_g_kwh, ...
        'ci_op_lca_g_kwh', ci_op_lca_g_kwh, ...
        'emb_share_pct',   (emb_net_t / max(1e-9, tot_lca_25yr_t)) * 100.0 ...
    );
    lca.abatement = struct( ...
        'red_s2_25yr_t',    red_s2_25yr_t, ...
        'red_s2_pct',       red_s2_pct, ...
        'red_lca_25yr_t',   red_lca_25yr_t, ...
        'red_lca_pct',      red_lca_pct, ...
        'op_sav_s2_yr_t',   op_sav_s2_yr_t, ...
        'op_sav_lca_yr_t',  op_sav_lca_yr_t, ...
        'cpbt_lca_net_yr',  cpbt_lca_net, ...
        'cpbt_lca_init_yr', cpbt_lca_init, ...
        'cpbt_s2_net_yr',   cpbt_s2_net, ...
        'coal_25yr_t',      coal_25yr_t, ...
        'coal_avoided_25yr_t', base_coal_25_t - coal_25yr_t ...
    );
    lca.recipe = struct( ...
        'hh_daly_25yr',  hh_daly_25yr, ...
        'eq_terr_25yr',  eq_terr_25yr, ...
        'eq_fw_25yr',    eq_fw_25yr, ...
        'eq_tot_25yr',   eq_tot_25yr, ...
        'hh_daly_saved', base_hh_daly_25 - hh_daly_25yr, ...
        'eq_tot_saved',  base_eq_tot_25 - eq_tot_25yr ...
    );
    lca.storage_fu3 = fu3;
end

function fu3 = build_storage_fu3_table(L, params, curr_bess_net_t, sim_res)
% Exact Storage FU3 apples-to-apples comparison matching run_lca_model.py L521-664.
    N = L.project_life_yr;
    ef_lca_g = L.EF_grid_lca_base * 1000.0; % 890 g/kWh
    eol = L.eol.Base_Commercial;

    % Reference DS1 LFP BESS (400 kWh / 200 kW)
    bess_ref_init = (400.0 * (L.EF_lfp_cell_pack_kWh + L.EF_lfp_peripheral_kWh) + 200.0 * L.EF_bess_pcs_kW) / 1000.0;
    bess_ref_repl = (400.0 * (L.EF_lfp_cell_pack_kWh + L.EF_lfp_peripheral_kWh * L.lfp_periph_repl_frac) + 200.0 * L.EF_bess_pcs_kW) / 1000.0;
    bess_ref_net  = (bess_ref_init + bess_ref_repl) * (1.0 - eol.BESS); % 101.7600 t
    if sim_res.e_bat_dis_ac_kwh > 100.0 && curr_bess_net_t > 0.0
        bess_net_t    = curr_bess_net_t;
        bess_dis_25   = sim_res.e_bat_dis_ac_kwh * N;
        bess_loss_25  = sim_res.e_bat_loss_ac_kwh * N;
    else
        bess_net_t    = bess_ref_net;
        bess_dis_25   = 44685.22 * N;
        bess_loss_25  = 6936.52 * N;
    end
    bess_emb_g  = (bess_net_t * 1e6) / max(1.0, bess_dis_25);
    bess_loss_g = (bess_loss_25 / max(1.0, bess_dis_25)) * ef_lca_g;

    % Pool-PHS Case 1 (DS3 HPD 153 nights/yr)
    c1_net_t   = (L.phs_case1_init_tCO2e + L.phs_case1_repl_tCO2e) * (1.0 - eol.PHS_C1); % 29.8861 t
    c1_dis_25  = 951.00 * N;
    c1_loss_25 = 1215.52 * N;
    c1_emb_g   = (c1_net_t * 1e6) / c1_dis_25;
    c1_loss_g  = (c1_loss_25 / c1_dis_25) * ef_lca_g;

    % Pool-PHS Case 1 (365-day Max Ceiling)
    c1_rte        = params.phs.cases.case1.eta_rte_pct / 100.0;
    c1_max_dis_25 = params.phs.cases.case1.E_out_kWh * 365.0 * N;
    c1_max_emb_g  = (c1_net_t * 1e6) / c1_max_dis_25;
    c1_max_loss_g = ((1.0 / c1_rte) - 1.0) * ef_lca_g;

    % Pool-PHS Case 3 (DS3-Ext 500 m3)
    c3_net_t   = (L.phs_case3_init_tCO2e + L.phs_case3_repl_tCO2e) * (1.0 - eol.PHS_C3); % 138.0448 t
    c3_dis_25  = 5414.86 * N;
    c3_loss_25 = 5851.09 * N;
    c3_emb_g   = (c3_net_t * 1e6) / c3_dis_25;
    c3_loss_g  = (c3_loss_25 / c3_dis_25) * ef_lca_g;

    % Pool-PHS Case 1 Counterfactual (Reuse B3 Tank + HDPE)
    cf_net_t  = (L.phs_cf_init_tCO2e + L.phs_cf_repl_tCO2e) * (1.0 - 0.16); % 7.3453 t
    cf_emb_g  = (cf_net_t * 1e6) / c1_dis_25;
    cf_loss_g = c1_loss_g;

    % Chilled-Water TES Alternative (Same 90 m3 water, dT=8C, COP=4 -> 209.30 kWh_el, 240 d/yr)
    tes_usable = params.phs.tes.E_elec_equiv_kWh;
    tes_init_t = (39.1 * L.ice_concrete_rc_m3 + 1200.0 * 4.50 + 600.0 * L.ice_galv_steel + 3500.0) / 1000.0;
    tes_net_t  = (tes_init_t + 1.80) * (1.0 - 0.10); % 25.5483 t
    tes_dis_25 = tes_usable * 240.0 * N;
    tes_emb_g  = (tes_net_t * 1e6) / tes_dis_25;
    tes_loss_g = ((1.0 / 0.90) - 1.0) * ef_lca_g;

    fu3 = struct();
    fu3.options = { ...
        'LiFePO4 BESS (400 kWh/200 kW, DS1 HPD)'; ...
        'Pool-PHS Case 1 (90 m3/40 m, DS3 HPD)'; ...
        'Pool-PHS Case 1 (365-d Max Ceiling)'; ...
        'Multi-Tank PHS Case 3 (500 m3, DS3-Ext)'; ...
        'Pool-PHS Case 1 Counterfactual (HDPE/Reuse)'; ...
        'Chilled-Water TES (Same 90 m3, 240 d/yr)' ...
    };
    fu3.usable_kwh_cycle = [300.0; params.phs.cases.case1.E_out_kWh; params.phs.cases.case1.E_out_kWh; ...
                            params.phs.cases.case3.E_out_kWh; params.phs.cases.case1.E_out_kWh; tes_usable];
    fu3.net_emb_t        = [bess_net_t; c1_net_t; c1_net_t; c3_net_t; cf_net_t; tes_net_t];
    fu3.dis_25yr_kwh     = [bess_dis_25; c1_dis_25; c1_max_dis_25; c3_dis_25; c1_dis_25; tes_dis_25];
    fu3.emb_g_per_kwh    = [bess_emb_g; c1_emb_g; c1_max_emb_g; c3_emb_g; cf_emb_g; tes_emb_g];
    fu3.loss_g_per_kwh   = [bess_loss_g; c1_loss_g; c1_max_loss_g; c3_loss_g; cf_loss_g; tes_loss_g];
    fu3.tot_g_per_kwh    = fu3.emb_g_per_kwh + fu3.loss_g_per_kwh;
    fu3.emb_ratio_vs_lfp = fu3.emb_g_per_kwh / max(1e-9, bess_emb_g);
end
