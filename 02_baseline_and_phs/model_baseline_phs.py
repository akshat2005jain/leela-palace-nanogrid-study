#!/usr/bin/env python3
"""
Baseline Hotel Energy Modeling & Rooftop Swimming Pool Pumped Hydro Storage (Pool-PHS)
Feasibility Model for:
  "Swimming Pool as Pumped Hydro Storage: Techno-Economic Optimization, Hierarchical
   Power Management, and Islanding Detection of a PV/Wind/Battery/Pumped-Hydro Nanogrid
   for Sustainable Hotel Electrification — Case Study: The Leela Palace, New Delhi, India"

Module: 02_baseline_and_phs/
Author: Baseline Hotel Energy Modeling & Pool-PHS Feasibility Engineer

STRICT DATA INTEGRITY NOTE:
- No actual utility electricity bills, smart-meter logs, or proprietary balance-tank/structural
  drawings for The Leela Palace, New Delhi are publicly disclosed (the 11th-floor rooftop
  infinity pool dimensions 25.0 m x 9.0 m x 1.20 m = 270.0 m^3 ARE publicly verified).
- This script constructs a transparent, deterministic (SEED = 20250101), benchmark-calibrated
  surrogate 8760-hour hotel load model and synthetic TMY weather series calibrated strictly to
  verified Module 1 monthly IMD Safdarjung (1991-2020) / NASA POWER / Global Solar Atlas data,
  NDMC/DERC Commercial HT (11 kV) tariff orders, and CEA v20.0 grid emission factor.
- Uses ONLY the Python 3 standard library for 100% reproducible, zero-dependency execution.
"""

from __future__ import annotations

import csv
import json
import math
import random
import statistics
from pathlib import Path

# ==============================================================================
# 0. REPRODUCIBILITY & DIRECTORY CONFIGURATION
# ==============================================================================
SEED = 20250101
OUT_DIR = Path(__file__).resolve().parent

# Locked Site Constants from 01_site_lit_data/verified_site_data.md
LAT_DEG = 28.5801          # [VERIFIED SITE DATA] Africa Ave, Chanakyapuri, New Delhi
LON_DEG = 77.1894          # [VERIFIED SITE DATA]
ELEVATION_M = 216.0        # [VERIFIED SITE DATA] m AMSL
IST_MERIDIAN_DEG = 82.5    # [SECONDARY DATA] UTC+05:30 standard meridian
TOTAL_KEYS = 254           # [VERIFIED SITE DATA] 229 rooms + 25 suites
PLOT_AREA_M2 = 12140.0     # [VERIFIED SITE DATA] 3.0 acres
COND_AREA_M2 = 24810.0     # [VERIFIED SITE DATA] Above-ground hotel block (Smallwood)
BASEMENT_AREA_M2 = 17490.0 # [VERIFIED SITE DATA] 3-level basement & parking
TOTAL_BUA_M2 = 42300.0     # [VERIFIED SITE DATA] Base architectural total BUA
EC_EXPANDED_M2 = 62985.83  # [VERIFIED SITE DATA] MoEF&CC / SEIAA expansion EC envelope

# Locked Currency & Carbon Factor from 01_site_lit_data/meteorological_and_tariff_data.md
INR_PER_USD = 84.50        # [SECONDARY DATA] RBI reference benchmark
CEA_EF_T_PER_MWH = 0.727   # [SECONDARY DATA] CEA CO2 Baseline Database v20.0 (FY 2023-24)
CEA_EF_CM50_T_PER_MWH = 0.757  # [SECONDARY DATA] Combined Margin 50:50
CEA_EF_OM_T_PER_MWH = 0.962    # [SECONDARY DATA] Simple Operating Margin
CEA_EF_V21_T_PER_MWH = 0.710   # [SECONDARY DATA] CEA v21.0 sensitivity reference

# Locked Tariff Parameters (NDMC / DERC Non-Domestic HT 11 kV)
POWER_FACTOR = 0.98        # [ENGINEERING ASSUMPTION] APFC-corrected commercial hotel PF
BASE_FIXED_INR_KVA = 250.0 # [SECONDARY DATA] DERC FY21-22 Base Fixed Charge (INR/kVA/mo)
BASE_ENERGY_INR_KVAH = 8.50 # [SECONDARY DATA] Base Energy Charge (>3 kVA)
HV_REBATE_11KV = 0.03      # [SECONDARY DATA] 3.0% rebate for 11 kV supply
BASE_ENERGY_11KV_KWH = (BASE_ENERGY_INR_KVAH * (1.0 - HV_REBATE_11KV)) / POWER_FACTOR
# = 8.245 / 0.98 = 8.41326530612245 INR/kWh

# Three locked tariff scenarios: (Reg_Assets, Pension_Trust, PPAC, Elec_Duty)
TARIFF_SCENARIOS = {
    "Conservative": {"label": "Scenario A - Conservative / Low PPAC (8.75%)", "reg": 0.08, "pens": 0.00, "ppac": 0.0875, "tax": 0.05},
    "Base":         {"label": "Scenario B - Base Case (2024-25 NDMC, 22% PPAC)", "reg": 0.08, "pens": 0.00, "ppac": 0.2200, "tax": 0.05},
    "High_PPAC":    {"label": "Scenario C - High-PPAC / Stress (35% PPAC + 7% Pens)", "reg": 0.08, "pens": 0.07, "ppac": 0.3500, "tax": 0.05},
}

# Hellmann power-law shear exponent for urban Chanakyapuri roof (38 m) and 50 m
ALPHA_WIND = 0.28          # [ENGINEERING ASSUMPTION] Matched exactly to Module 1
ROOF_HEIGHT_M = 38.0       # [ENGINEERING ASSUMPTION] 11th-floor rooftop elevation
WIND_50M_HEIGHT = 50.0

# ==============================================================================
# 1. LOCKED 12-MONTH NEW DELHI METEOROLOGICAL DATA (EXACT MODULE 1 MATCH)
# ==============================================================================
# Source: 01_site_lit_data/meteorological_and_tariff_data.md Section 1.2
# (IMD Safdarjung 1991-2020 normals + NASA POWER / Global Solar Atlas GHI anchor)
MONTHLY_CLIMATE = [
    # (m_num, name, days, ghi, h0, kt, tmax, tmin, tmean, rain, rh0830, rh1730, rh_mean, w10_kmh, w10_ms, w38_ms, w50_ms)
    (1,  "Jan", 31, 3.50,  6.14, 0.570, 20.1,  7.5, 13.80,  19.2, 83, 57, 70.0,  8.3, 2.31, 3.35, 3.62),
    (2,  "Feb", 28, 4.45,  7.41, 0.600, 24.2, 10.6, 17.40,  21.5, 76, 46, 61.0,  9.4, 2.61, 3.79, 4.10),
    (3,  "Mar", 31, 5.55,  8.91, 0.623, 29.9, 15.6, 22.75,  19.1, 64, 37, 50.5,  9.5, 2.64, 3.83, 4.14),
    (4,  "Apr", 30, 6.35, 10.29, 0.617, 36.5, 21.3, 28.90,  12.5, 46, 25, 35.5, 10.0, 2.78, 4.04, 4.36),
    (5,  "May", 31, 6.65, 11.10, 0.599, 39.9, 25.8, 32.85,  29.4, 47, 28, 37.5, 10.2, 2.83, 4.12, 4.45),
    (6,  "Jun", 30, 5.95, 11.38, 0.523, 39.0, 27.7, 33.35,  80.6, 60, 43, 51.5, 10.6, 2.94, 4.28, 4.62),
    (7,  "Jul", 31, 4.65, 11.21, 0.415, 35.6, 27.5, 31.55, 195.8, 79, 63, 71.0,  9.5, 2.64, 3.83, 4.14),
    (8,  "Aug", 31, 4.50, 10.57, 0.426, 34.2, 26.7, 30.45, 226.8, 83, 68, 75.5,  8.8, 2.44, 3.55, 3.84),
    (9,  "Sep", 30, 5.05,  9.39, 0.538, 34.1, 25.0, 29.55, 128.0, 79, 60, 69.5,  8.3, 2.31, 3.35, 3.62),
    (10, "Oct", 31, 4.95,  7.83, 0.632, 33.0, 19.5, 26.25,  14.1, 68, 47, 57.5,  6.7, 1.86, 2.70, 2.92),
    (11, "Nov", 30, 3.95,  6.43, 0.615, 28.4, 13.0, 20.70,   4.1, 73, 52, 62.5,  7.6, 2.11, 3.07, 3.31),
    (12, "Dec", 31, 3.45,  5.77, 0.598, 22.8,  8.4, 15.60,   8.0, 81, 59, 70.0,  7.7, 2.14, 3.11, 3.36),
]

MONTH_TO_SEASON = {
    12: "Winter", 1: "Winter", 2: "Winter",
    3: "Summer",  4: "Summer", 5: "Summer", 6: "Summer",
    7: "Monsoon", 8: "Monsoon", 9: "Monsoon",
    10: "PostMonsoon", 11: "PostMonsoon",
}


# ==============================================================================
# 2. SYNTHETIC 8760-HOUR TMY WEATHER GENERATOR (CALIBRATED TO MODULE 1)
# ==============================================================================
def solar_elevation_sin(day_of_year: int, hour_mid_ist: float) -> float:
    """Compute sin(solar_altitude) at 28.5801 N, 77.1894 E for hour midpoint (IST)."""
    lat_rad = math.radians(LAT_DEG)
    # Cooper declination formula
    decl_rad = math.radians(23.45 * math.sin(math.radians(360.0 * (284 + day_of_year) / 365.0)))
    # Equation of time (minutes)
    b = math.radians(360.0 * (day_of_year - 81) / 364.0)
    eot_min = 9.87 * math.sin(2 * b) - 7.53 * math.cos(b) - 1.5 * math.sin(b)
    # Local Solar Time (hours)
    lstm_corr_hr = (4.0 * (LON_DEG - IST_MERIDIAN_DEG) + eot_min) / 60.0
    lst_hr = hour_mid_ist + lstm_corr_hr
    hour_angle_rad = math.radians(15.0 * (lst_hr - 12.0))
    sin_alpha = (
        math.sin(lat_rad) * math.sin(decl_rad)
        + math.cos(lat_rad) * math.cos(decl_rad) * math.cos(hour_angle_rad)
    )
    return max(0.0, sin_alpha)


def generate_calibrated_8760_weather(rng: random.Random) -> list[dict]:
    """
    Generate a reproducible 8760-hour synthetic TMY weather record calibrated
    EXACTLY to the locked 12-month Module 1 New Delhi climatology:
      - Monthly mean Ambient_Temp_C matches IMD Tmean to <0.001 C
      - Monthly mean daily GHI matches locked Module 1 GHI (kWh/m2/day) to <0.001
      - Monthly mean Wind_10m_m_s matches locked IMD Wind_10m to <0.001 m/s
      - Wind_Roof_m_s = Wind_10m_m_s * (38 / 10)^0.28 (exact Hellmann profile)
    """
    records = []
    hour_of_year = 0
    day_of_year = 0

    # Day-of-week anchor: Jan 1 = Wednesday (2025 calendar, non-leap 365-day year)
    # Weekday: Mon(0)..Thu(3); Hotel Weekend/Event Surge: Fri(4), Sat(5), Sun(6)
    # Standard Weekend tag in CSV: Sat(5), Sun(6) as Weekend, Mon-Fri as Weekday
    # (Fri evening banquet uplift handled explicitly via day_of_week == 4).
    dow = 2  # 0=Mon, 1=Tue, 2=Wed (Jan 1, 2025)

    # Pre-build monthly blocks so each month can be exact-mean calibrated
    for (m_num, m_name, n_days, ghi_target, h0, kt, tmax, tmin, tmean,
         rain, rh0830, rh1730, rh_mean, w10_kmh, w10_target, w38_target, w50_target) in MONTHLY_CLIMATE:

        month_rows = []
        # Autocorrelated synoptic day-to-day anomalies
        temp_anom = 0.0
        wind_anom = 1.0

        # Cloudiness variability higher in monsoon (Jul-Aug) and winter fog (Dec-Jan)
        cloud_sigma = 0.24 if m_num in (7, 8) else (0.16 if m_num in (6, 9, 12, 1) else 0.08)

        for day in range(1, n_days + 1):
            day_of_year += 1
            is_weekend = dow in (5, 6)  # Saturday, Sunday
            is_friday = (dow == 4)
            day_type = "Weekend" if is_weekend else "Weekday"

            # Daily AR(1) synoptic weather states
            temp_anom = 0.65 * temp_anom + rng.gauss(0.0, 1.35)
            temp_anom = max(-4.5, min(4.5, temp_anom))
            daily_cloud_factor = max(0.28, min(1.18, rng.gauss(1.0, cloud_sigma)))
            wind_anom = max(0.35, min(2.2, 0.55 * wind_anom + 0.45 * rng.weibullvariate(1.0, 1.9)))

            # Diurnal temperature half-amplitude
            half_amp = 0.5 * (tmax - tmin)
            # Subtle day-to-day diurnal amplitude jitter
            amp_day = half_amp * max(0.75, min(1.20, rng.gauss(1.0, 0.08)))

            for hr in range(24):
                hour_of_year += 1
                # Asymmetric realistic diurnal temperature curve: min ~05:00, max ~15:00 IST
                phase = 2.0 * math.pi * (hr - 15.0) / 24.0
                diurnal_t = 0.88 * math.cos(phase) + 0.12 * math.cos(2.0 * phase - 0.5)
                raw_temp = tmean + temp_anom + amp_day * diurnal_t + rng.gauss(0.0, 0.22)

                # Solar geometry clear-sky shape (midpoint of hour hr..hr+1)
                sin_a = solar_elevation_sin(day_of_year, hr + 0.5)
                if sin_a > 0.0:
                    # Kasten-like air-mass attenuation shape + winter morning fog factor
                    am_factor = math.pow(sin_a, 1.15)
                    fog_att = 1.0
                    if m_num in (12, 1) and hr in (7, 8, 9):
                        fog_att = 0.72 + 0.08 * (hr - 7)  # Delhi winter morning fog attenuation
                    hr_cloud = max(0.20, daily_cloud_factor + rng.gauss(0.0, 0.05))
                    raw_ghi = 1000.0 * am_factor * fog_att * hr_cloud
                else:
                    raw_ghi = 0.0

                # Wind speed diurnal mixing curve (peaks ~14:00-16:00, calmer pre-dawn)
                diurnal_w = 1.0 + 0.24 * math.cos(2.0 * math.pi * (hr - 14.5) / 24.0)
                w_noise = rng.weibullvariate(1.0, 2.0)
                raw_w10 = max(0.15, w10_target * wind_anom * diurnal_w * (0.65 + 0.35 * w_noise))

                # DERC Summer ToD classification (May-Sep)
                if m_num in (5, 6, 7, 8, 9):
                    if hr in (14, 15, 16, 22, 23, 0):
                        tod = "Peak"
                    elif hr in (4, 5, 6, 7, 8, 9):
                        tod = "Off-Peak"
                    else:
                        tod = "Normal"
                else:
                    tod = "Normal"

                month_rows.append({
                    "Hour_of_Year": hour_of_year,
                    "Month": m_num,
                    "Month_Name": m_name,
                    "Day": day,
                    "Day_of_Year": day_of_year,
                    "Hour": hr,
                    "DOW": dow,
                    "Day_Type": day_type,
                    "Is_Friday": is_friday,
                    "ToD_Period": tod,
                    "raw_temp": raw_temp,
                    "raw_ghi": raw_ghi,
                    "raw_w10": raw_w10,
                    "rh_month": rh_mean,
                })

            dow = (dow + 1) % 7

        # Exact monthly calibration so monthly means match Module 1 strictly
        mean_raw_t = statistics.fmean(r["raw_temp"] for r in month_rows)
        t_shift = tmean - mean_raw_t

        sum_raw_ghi_kwh = sum(r["raw_ghi"] for r in month_rows) / 1000.0
        target_ghi_kwh = ghi_target * n_days
        ghi_scale = target_ghi_kwh / sum_raw_ghi_kwh

        mean_raw_w10 = statistics.fmean(r["raw_w10"] for r in month_rows)
        w10_scale = w10_target / mean_raw_w10
        roof_factor = math.pow(ROOF_HEIGHT_M / 10.0, ALPHA_WIND)

        for r in month_rows:
            r["Ambient_Temp_C"] = round(r["raw_temp"] + t_shift, 2)
            r["GHI_W_m2"] = round(r["raw_ghi"] * ghi_scale, 2)
            w10 = r["raw_w10"] * w10_scale
            r["Wind_10m_m_s"] = round(w10, 3)
            r["Wind_Roof_m_s"] = round(w10 * roof_factor, 3)
            records.append(r)

    return records


# ==============================================================================
# 3. 14-CATEGORY LUXURY HOTEL SURROGATE LOAD MODEL
# ==============================================================================
# Calibrated for The Leela Palace, New Delhi:
#   - 254 keys, 24,810 m2 above-ground conditioned hotel + 17,490 m2 3-level basements
#   - LEED Platinum (2012) & EDGE Advanced (>41% modeled energy savings vs baseline)
#   - Target Annual Energy: ~6.10 GWh/yr (~16,710 kWh/day; ~65.8 kWh/key/day;
#     conditioned EPI ~246 kWh/m2/yr; total BUA EPI ~144 kWh/m2/yr)
#   - End-use shares aligned to TERI / USAID ECO-III Indian 5-star hotel audits
#     (HVAC total ~45.5%, Lighting ~11.0% public + room/banquet, Kitchen ~9.5%,
#      Water+DHW ~8.5%, Laundry ~4.5%, etc.)

LOAD_CATEGORIES = [
    "HVAC_Chillers_kW",
    "Ventilation_AHU_TFA_kW",
    "Lighting_Indoor_Outdoor_kW",
    "Guest_Rooms_Plug_kW",
    "Kitchen_FB_kW",
    "Banquet_Events_kW",
    "Laundry_Housekeeping_kW",
    "Elevators_Transport_kW",
    "Water_Pumps_STP_kW",
    "DHW_HeatPumps_Aux_kW",
    "Pool_Filtration_Heating_kW",
    "Spa_Wellness_Fitness_kW",
    "IT_Servers_BMS_kW",
    "Admin_BOH_Parking_kW",
]

# Normalized 24-hour base diurnal shapes (00:00..23:00 IST) — each list has mean = 1.00 after normalization
RAW_DIURNAL_SHAPES = {
    # 1. Central Chillers (internal heat-gain + occupancy/thermal-mass factor; ambient T_lag & COP carry weather swing)
    "HVAC_Chillers_kW": [
        0.87, 0.85, 0.83, 0.82, 0.82, 0.84, 0.88, 0.93, 0.98, 1.02, 1.05, 1.07,
        1.09, 1.11, 1.13, 1.15, 1.16, 1.15, 1.13, 1.11, 1.07, 1.02, 0.96, 0.90,
    ],
    # 2. AHUs / TFA / Kitchen & Basement Exhaust: continuous 24/7 minimum fresh air, elevated daytime/evening
    "Ventilation_AHU_TFA_kW": [
        0.82, 0.80, 0.78, 0.78, 0.80, 0.85, 0.92, 1.00, 1.06, 1.08, 1.10, 1.11,
        1.12, 1.12, 1.12, 1.12, 1.13, 1.15, 1.18, 1.20, 1.16, 1.10, 0.98, 0.88,
    ],
    # 3. Public Indoor, Architectural Facade & Landscape Lighting: dips slightly midday (daylighting), sharp evening peak 18-23h
    "Lighting_Indoor_Outdoor_kW": [
        0.82, 0.76, 0.72, 0.70, 0.72, 0.78, 0.86, 0.88, 0.84, 0.80, 0.78, 0.78,
        0.78, 0.78, 0.80, 0.84, 0.94, 1.12, 1.38, 1.50, 1.52, 1.46, 1.30, 1.02,
    ],
    # 4. Guest Rooms Plug/FCU/TV/Kettle/Lighting (254 keys): morning wake-up 06-09h, midday trough, strong evening return 18-23h
    "Guest_Rooms_Plug_kW": [
        0.76, 0.68, 0.64, 0.62, 0.64, 0.72, 0.96, 1.16, 1.14, 0.98, 0.84, 0.78,
        0.76, 0.78, 0.84, 0.90, 0.98, 1.14, 1.34, 1.44, 1.46, 1.40, 1.20, 0.94,
    ],
    # 5. Commercial Kitchens & 4 Signature Restaurants + Cold Rooms: 24/7 refrigeration + breakfast/lunch/dinner spikes
    "Kitchen_FB_kW": [
        0.52, 0.48, 0.46, 0.46, 0.50, 0.68, 1.02, 1.22, 1.24, 1.12, 1.06, 1.18,
        1.26, 1.24, 1.08, 0.96, 1.04, 1.22, 1.42, 1.52, 1.48, 1.32, 0.98, 0.68,
    ],
    # 6. Grand & Royal Ballrooms / Banquets & Events: low overnight, daytime conferences, heavy evening social/wedding peak
    "Banquet_Events_kW": [
        0.24, 0.18, 0.16, 0.16, 0.16, 0.20, 0.30, 0.54, 0.84, 1.06, 1.18, 1.24,
        1.24, 1.18, 1.12, 1.08, 1.22, 1.50, 1.84, 2.04, 2.08, 1.90, 1.40, 0.68,
    ],
    # 7. Commercial Laundry & Housekeeping: strongly daytime operational (07:00-18:00), near-zero standby overnight
    "Laundry_Housekeeping_kW": [
        0.18, 0.16, 0.16, 0.16, 0.18, 0.28, 0.62, 1.26, 1.70, 1.94, 2.04, 2.06,
        1.96, 1.86, 1.80, 1.72, 1.50, 1.16, 0.74, 0.44, 0.30, 0.24, 0.20, 0.18,
    ],
    # 8. Guest & Service High-Speed Elevators: morning breakfast/checkout, afternoon check-in, evening dining/banquet peaks
    "Elevators_Transport_kW": [
        0.48, 0.40, 0.36, 0.36, 0.40, 0.56, 0.86, 1.22, 1.40, 1.34, 1.20, 1.12,
        1.14, 1.18, 1.22, 1.20, 1.20, 1.30, 1.44, 1.48, 1.40, 1.24, 0.96, 0.68,
    ],
    # 9. Domestic Water Booster Pumps & STP/ETP: continuous STP aeration + morning/evening shower & utility peaks
    "Water_Pumps_STP_kW": [
        0.72, 0.68, 0.66, 0.66, 0.72, 0.88, 1.16, 1.34, 1.36, 1.24, 1.14, 1.08,
        1.04, 1.02, 1.00, 1.02, 1.08, 1.20, 1.32, 1.34, 1.24, 1.12, 0.94, 0.78,
    ],
    # 10. Domestic Hot Water Heat Pumps & Aux Circulation: morning shower peak + evening return peak
    "DHW_HeatPumps_Aux_kW": [
        0.66, 0.60, 0.58, 0.60, 0.74, 1.02, 1.36, 1.50, 1.44, 1.24, 1.04, 0.94,
        0.90, 0.88, 0.86, 0.90, 1.02, 1.22, 1.40, 1.42, 1.30, 1.12, 0.88, 0.74,
    ],
    # 11. 11th-Floor Temperature-Controlled Pool (25m x 9m): 24/7 filtration + pre-dawn/evening heat-pump heating
    "Pool_Filtration_Heating_kW": [
        1.08, 1.10, 1.12, 1.14, 1.18, 1.22, 1.16, 1.04, 0.92, 0.84, 0.78, 0.74,
        0.74, 0.76, 0.80, 0.86, 0.94, 1.04, 1.12, 1.16, 1.14, 1.10, 1.06, 1.06,
    ],
    # 12. ESPA Spa (>502 m2), Steam/Sauna & Fitness Studio: opens 06:00 gym, 09:00-21:00 spa
    "Spa_Wellness_Fitness_kW": [
        0.26, 0.24, 0.24, 0.24, 0.26, 0.44, 0.78, 1.02, 1.22, 1.42, 1.52, 1.54,
        1.50, 1.46, 1.50, 1.56, 1.62, 1.66, 1.60, 1.44, 1.14, 0.70, 0.38, 0.28,
    ],
    # 13. IT Servers, Network, PMS, BMS & Security CCTV: near-flat 24/7 mission-critical baseload
    "IT_Servers_BMS_kW": [
        0.96, 0.95, 0.95, 0.95, 0.95, 0.96, 0.98, 1.00, 1.02, 1.04, 1.05, 1.05,
        1.05, 1.05, 1.04, 1.04, 1.03, 1.03, 1.03, 1.02, 1.01, 1.00, 0.98, 0.97,
    ],
    # 14. Admin Offices, BOH, 3-Level Basement Parking Lighting & EV Bays
    "Admin_BOH_Parking_kW": [
        0.68, 0.62, 0.60, 0.60, 0.62, 0.68, 0.78, 0.94, 1.12, 1.22, 1.26, 1.26,
        1.24, 1.22, 1.22, 1.20, 1.20, 1.24, 1.30, 1.30, 1.22, 1.10, 0.92, 0.76,
    ],
}

# Normalize each 24h shape strictly to mean = 1.0
DIURNAL_SHAPES = {
    k: [v / (sum(vals) / 24.0) for v in vals]
    for k, vals in RAW_DIURNAL_SHAPES.items()
}

# Target annual average power (kW) per category -> Sum = 696.35 kW => ~6,100,000 kWh/yr
# (Exact sums are verified post-simulation; seasonal multipliers are normalized to annual mean ~1.0)
TARGET_ANNUAL_AVG_KW = {
    "HVAC_Chillers_kW":            248.0,  # ~35.6% (Chillers + cooling towers + CHW/CW pumps)
    "Ventilation_AHU_TFA_kW":       66.0,  # ~9.5%  (HVAC total = ~45.1%, inside TERI 45-55%)
    "Lighting_Indoor_Outdoor_kW":   76.5,  # ~11.0% (Public, lobby, facade, landscape)
    "Guest_Rooms_Plug_kW":          59.0,  # ~8.5%  (254 keys FCU/plug/room lighting)
    "Kitchen_FB_kW":                66.0,  # ~9.5%  (4 specialty restaurants + cold storage)
    "Banquet_Events_kW":            29.0,  # ~4.2%  (Grand/Royal Ballrooms, conferences)
    "Laundry_Housekeeping_kW":      31.0,  # ~4.5%  (On-site commercial laundry)
    "Elevators_Transport_kW":       17.5,  # ~2.5%  (Passenger & service lifts)
    "Water_Pumps_STP_kW":           28.0,  # ~4.0%  (Booster pumps, STP/ETP recycling)
    "DHW_HeatPumps_Aux_kW":         31.5,  # ~4.5%  (Water+DHW = 8.5%, inside TERI 8-12%)
    "Pool_Filtration_Heating_kW":   11.0,  # ~1.6%  (25x9m heated infinity pool: ~4 kW base + winter HP)
    "Spa_Wellness_Fitness_kW":      14.0,  # ~2.0%  (ESPA spa >502 m2 + gym)
    "IT_Servers_BMS_kW":            15.5,  # ~2.2%  (24/7 critical IT/BMS/security)
    "Admin_BOH_Parking_kW":         13.0,  # ~1.9%  (BOH, 3 basements lighting, EV bays)
}
# Sum = 706.0 kW => 706.0 * 8760 = 6,184,560 kWh/yr (~6.18 GWh/yr)
# Check KPIs:
#   - Daily Avg: 16,944 kWh/day
#   - Per Key: 66.7 kWh/key/day (LEED Platinum / EDGE Advanced vs 95-110 legacy Delhi 5-star)
#   - Conditioned EPI (24,810 m2): 249.3 kWh/m2/yr (green 5-star range 200-280, below ECO-III 279)
#   - Total BUA EPI (42,300 m2): 146.2 kWh/m2/yr (LEED Platinum target 140-180)

# New Delhi Luxury Hotel Monthly Occupancy Index (Oct-Mar peak diplomatic/wedding season; May-Aug shoulder)
MONTHLY_OCC_FACTOR = {
    1: 1.04, 2: 1.08, 3: 1.06, 4: 0.98, 5: 0.89, 6: 0.86,
    7: 0.87, 8: 0.90, 9: 0.96, 10: 1.08, 11: 1.15, 12: 1.13,
}


def simulate_8760_hotel_loads(weather: list[dict], rng: random.Random) -> tuple[list[dict], dict[str, list[float]]]:
    """
    Generate physically grounded 8760-hour 14-category hotel electrical loads coupled to
    hourly ambient temperature, humidity/monsoon latent cooling, solar thermal lag,
    Delhi hospitality occupancy seasonality, and weekend/Friday banquet dynamics.
    """
    n = len(weather)
    raw_cat_series: dict[str, list[float]] = {cat: [0.0] * n for cat in LOAD_CATEGORIES}

    # Precompute 3-hour moving average temperature to capture masonry/sandstone thermal mass lag
    temps = [r["Ambient_Temp_C"] for r in weather]
    lag_temps = []
    for i in range(n):
        t0 = temps[i]
        t1 = temps[i - 1] if i >= 1 else t0
        t2 = temps[i - 2] if i >= 2 else t1
        t3 = temps[i - 3] if i >= 3 else t2
        lag_temps.append(0.45 * t0 + 0.30 * t1 + 0.15 * t2 + 0.10 * t3)

    # Daily occupancy / banquet event stochastic multipliers (1 per day, 365 days)
    day_occ_jitter = [max(0.88, min(1.12, rng.gauss(1.0, 0.045))) for _ in range(365)]
    day_banquet_event = []
    for d in range(365):
        # Luxury diplomatic/wedding events capped cleanly within Grand+Royal Ballroom ratings
        day_banquet_event.append(max(0.55, min(1.42, rng.gauss(1.0, 0.16))))

    for i, r in enumerate(weather):
        m = r["Month"]
        hr = r["Hour"]
        d_idx = r["Day_of_Year"] - 1
        t_amb = r["Ambient_Temp_C"]
        t_lag = lag_temps[i]
        rh = r["rh_month"]
        occ = MONTHLY_OCC_FACTOR[m] * day_occ_jitter[d_idx]
        is_wknd = (r["Day_Type"] == "Weekend")
        is_fri = r["Is_Friday"]

        # 1. HVAC Chillers: sensible cooling above 16 C + condenser COP derating >32 C + monsoon latent load
        #    Non-zero internal-zone / kitchen / server / wine-cellar cooling base even in winter (~0.48 floor)
        sensible_cool = max(0.0, t_lag - 16.0) / 18.0
        # Chiller condenser approach COP degradation during extreme Delhi summer (>32 C dry-bulb)
        cop_derate = 1.0 + 0.015 * max(0.0, t_amb - 32.0)
        # Monsoon latent load boost when T > 24 C and RH > 55% (Jul-Sep)
        latent_boost = 0.0
        if t_lag > 24.0 and rh > 55.0:
            latent_boost = 0.22 * ((rh - 55.0) / 25.0) * min(1.0, (t_lag - 24.0) / 8.0)
        # Mild winter heat-pump space heating supplement when T_amb < 13 C (Dec-Jan nights)
        winter_heat = 0.12 * max(0.0, 13.0 - t_amb) / 6.0
        hvac_weather_mult = (0.48 + 0.72 * sensible_cool + latent_boost + winter_heat) * cop_derate
        # Evening occupancy / banquet cooling boost
        hvac_occ = 0.92 + 0.08 * occ + (0.03 if (is_wknd or is_fri) and hr >= 18 else 0.0)
        raw_cat_series["HVAC_Chillers_kW"][i] = (
            DIURNAL_SHAPES["HVAC_Chillers_kW"][hr] * hvac_weather_mult * hvac_occ * max(0.94, min(1.06, rng.gauss(1.0, 0.02)))
        )

        # 2. Ventilation / AHUs / TFA: rises in summer/monsoon for higher airflow/latent removal
        vent_mult = (0.86 + 0.20 * sensible_cool + 0.09 * latent_boost) * (0.92 + 0.08 * occ)
        raw_cat_series["Ventilation_AHU_TFA_kW"][i] = (
            DIURNAL_SHAPES["Ventilation_AHU_TFA_kW"][hr] * vent_mult * max(0.95, min(1.05, rng.gauss(1.0, 0.015)))
        )

        # 3. Public Indoor / Facade / Landscape Lighting: earlier dusk in Nov-Feb (17:00-18:00)
        dusk_boost = 1.14 if (m in (11, 12, 1, 2) and hr == 17) else (0.92 if (m in (5, 6, 7) and hr == 18) else 1.0)
        raw_cat_series["Lighting_Indoor_Outdoor_kW"][i] = (
            DIURNAL_SHAPES["Lighting_Indoor_Outdoor_kW"][hr] * dusk_boost * (0.94 + 0.06 * occ) * max(0.96, min(1.04, rng.gauss(1.0, 0.015)))
        )

        # 4. Guest Rooms Plug / TV / Kettle / FCU: driven by occupancy + weekend late morning
        wknd_room = 1.05 if (is_wknd and hr in (9, 10, 11, 19, 20, 21)) else 1.0
        raw_cat_series["Guest_Rooms_Plug_kW"][i] = (
            DIURNAL_SHAPES["Guest_Rooms_Plug_kW"][hr] * occ * wknd_room * max(0.92, min(1.08, rng.gauss(1.0, 0.025)))
        )

        # 5. Kitchen & F&B (4 signature restaurants + 24/7 cold storage)
        wknd_fb = 1.10 if ((is_wknd or is_fri) and hr in (12, 13, 14, 19, 20, 21, 22)) else 1.0
        raw_cat_series["Kitchen_FB_kW"][i] = (
            DIURNAL_SHAPES["Kitchen_FB_kW"][hr] * (0.60 + 0.40 * occ) * wknd_fb * max(0.92, min(1.08, rng.gauss(1.0, 0.03)))
        )

        # 6. Banquet & Events (Grand & Royal Ballrooms): realistic Fri-Sun evening & Oct-Mar wedding/diplomatic surge
        season_banquet = 1.18 if m in (10, 11, 12, 1, 2, 3) else (0.82 if m in (6, 7, 8) else 0.94)
        wknd_banquet = 1.24 if ((is_wknd or is_fri) and hr >= 17) else (1.08 if (not is_wknd and 9 <= hr <= 16) else 0.88)
        raw_cat_series["Banquet_Events_kW"][i] = (
            DIURNAL_SHAPES["Banquet_Events_kW"][hr] * season_banquet * wknd_banquet * day_banquet_event[d_idx]
            * max(0.90, min(1.10, rng.gauss(1.0, 0.03)))
        )

        # 7. Laundry & Housekeeping: tracks occupancy, slightly busier morning after weekend banquets
        raw_cat_series["Laundry_Housekeeping_kW"][i] = (
            DIURNAL_SHAPES["Laundry_Housekeeping_kW"][hr] * (0.45 + 0.55 * occ) * max(0.90, min(1.10, rng.gauss(1.0, 0.035)))
        )

        # 8. Elevators & Vertical Transport
        wknd_elev = 1.06 if ((is_wknd or is_fri) and hr >= 18) else 1.0
        raw_cat_series["Elevators_Transport_kW"][i] = (
            DIURNAL_SHAPES["Elevators_Transport_kW"][hr] * (0.50 + 0.50 * occ) * wknd_elev * max(0.92, min(1.08, rng.gauss(1.0, 0.03)))
        )

        # 9. Water Booster Pumps & STP/ETP: slightly higher in hot summer (cooling tower make-up & landscaping)
        water_season = 1.0 + 0.12 * sensible_cool
        raw_cat_series["Water_Pumps_STP_kW"][i] = (
            DIURNAL_SHAPES["Water_Pumps_STP_kW"][hr] * water_season * (0.65 + 0.35 * occ) * max(0.94, min(1.06, rng.gauss(1.0, 0.02)))
        )

        # 10. DHW Heat Pumps & Aux Circulation: INVERSE temperature dependence (colder inlet water & lower COP in winter)
        dhw_temp_mult = 1.0 + 0.36 * max(0.0, 26.0 - t_amb) / 18.0 - 0.10 * max(0.0, t_amb - 30.0) / 10.0
        raw_cat_series["DHW_HeatPumps_Aux_kW"][i] = (
            DIURNAL_SHAPES["DHW_HeatPumps_Aux_kW"][hr] * dhw_temp_mult * (0.50 + 0.50 * occ) * max(0.93, min(1.07, rng.gauss(1.0, 0.025)))
        )

        # 11. 11th-Floor Temperature-Controlled Infinity Pool (25m x 9m):
        #     Base 24/7 circulation/filtration/UV (~4.2 kW) + air-source heat pump maintaining 27.5 C
        pool_circ_kw = 4.2 * (0.95 + 0.05 * DIURNAL_SHAPES["Pool_Filtration_Heating_kW"][hr])
        pool_heat_kw = max(0.0, 27.5 - t_amb) * 1.12 * (0.85 + 0.25 * DIURNAL_SHAPES["Pool_Filtration_Heating_kW"][hr])
        raw_cat_series["Pool_Filtration_Heating_kW"][i] = (pool_circ_kw + pool_heat_kw) * max(0.95, min(1.05, rng.gauss(1.0, 0.02)))

        # 12. ESPA Spa (>502 m2) & Fitness Studio: higher steam/sauna use in cool months & weekends
        spa_season = 1.0 + 0.14 * max(0.0, 22.0 - t_amb) / 15.0
        spa_wknd = 1.10 if is_wknd else 1.0
        raw_cat_series["Spa_Wellness_Fitness_kW"][i] = (
            DIURNAL_SHAPES["Spa_Wellness_Fitness_kW"][hr] * spa_season * spa_wknd * (0.65 + 0.35 * occ)
            * max(0.92, min(1.08, rng.gauss(1.0, 0.03)))
        )

        # 13. IT Servers, BMS & Security: flat 24/7 critical infrastructure
        raw_cat_series["IT_Servers_BMS_kW"][i] = (
            DIURNAL_SHAPES["IT_Servers_BMS_kW"][hr] * max(0.98, min(1.02, rng.gauss(1.0, 0.008)))
        )

        # 14. Admin, BOH, 3-Level Basement Parking & EV Charging
        ev_wknd = 1.08 if ((is_wknd or is_fri) and hr >= 18) else 1.0
        raw_cat_series["Admin_BOH_Parking_kW"][i] = (
            DIURNAL_SHAPES["Admin_BOH_Parking_kW"][hr] * ev_wknd * max(0.95, min(1.05, rng.gauss(1.0, 0.02)))
        )

    # Scale each category so its exact 8760h annual mean equals TARGET_ANNUAL_AVG_KW[cat]
    scaled_cat_series: dict[str, list[float]] = {}
    for cat in LOAD_CATEGORIES:
        raw_mean = statistics.fmean(raw_cat_series[cat])
        scale = TARGET_ANNUAL_AVG_KW[cat] / raw_mean
        scaled_cat_series[cat] = [round(v * scale, 2) for v in raw_cat_series[cat]]

    # Exact total Load_kW = exact sum of all 14 rounded 2-decimal categories (0.00 kWh monthly/annual closure!)
    for i in range(n):
        tot = round(sum(scaled_cat_series[cat][i] for cat in LOAD_CATEGORIES), 2)
        weather[i]["Load_kW"] = tot

    return weather, scaled_cat_series


# ==============================================================================
# 4. NDMC / DERC COMMERCIAL HT (11 kV) BILLING ENGINE (3 SCENARIOS)
# ==============================================================================
def compute_tariff_rates(sc: dict) -> dict:
    """Return exact effective fixed and energy rates for a tariff scenario."""
    fixed_mult = 1.0 + sc["reg"] + sc["pens"] + sc["ppac"]
    energy_mult = 1.0 + sc["reg"] + sc["pens"] + sc["ppac"] + sc["tax"]
    fixed_rate = BASE_FIXED_INR_KVA * fixed_mult
    e_normal = BASE_ENERGY_11KV_KWH * energy_mult
    e_peak = e_normal * 1.20
    e_offpeak = e_normal * 0.80
    return {
        "fixed_inr_kva_mo": fixed_rate,
        "normal_inr_kwh": e_normal,
        "peak_inr_kwh": e_peak,
        "offpeak_inr_kwh": e_offpeak,
    }


def compute_monthly_bills(weather: list[dict], contract_demand_kva: float) -> tuple[list[dict], dict]:
    """
    Compute exact monthly metrics and bills across all 3 DERC/NDMC tariff scenarios
    directly from the 8760-hour load series (guaranteeing 100% energy & bill closure).
    """
    scenario_rates = {k: compute_tariff_rates(v) for k, v in TARIFF_SCENARIOS.items()}
    monthly_rows = []
    annual_totals = {
        k: {"fixed_inr": 0.0, "energy_inr": 0.0, "total_inr": 0.0,
            "normal_kwh": 0.0, "peak_kwh": 0.0, "offpeak_kwh": 0.0}
        for k in TARIFF_SCENARIOS
    }

    for (m_num, m_name, n_days, ghi, h0, kt, tmax, tmin, tmean,
         rain, rh0830, rh1730, rh_mean, w10_kmh, w10_ms, w38_ms, w50_ms) in MONTHLY_CLIMATE:

        m_hrs = [r for r in weather if r["Month"] == m_num]
        m_kwh = sum(r["Load_kW"] for r in m_hrs)
        m_avg_kw = m_kwh / len(m_hrs)
        m_daily_kwh = m_kwh / n_days
        m_peak_kw = max(r["Load_kW"] for r in m_hrs)
        m_lf = m_avg_kw / m_peak_kw
        m_peak_kva = m_peak_kw / POWER_FACTOR
        m_billing_kva = max(contract_demand_kva, m_peak_kva)

        # Cooling Degree Days (Base 18.0 C) computed from calibrated daily mean temperatures
        cdd = 0.0
        for d in range(1, n_days + 1):
            d_mean_t = statistics.fmean(r["Ambient_Temp_C"] for r in m_hrs if r["Day"] == d)
            cdd += max(0.0, d_mean_t - 18.0)

        # Energy split by ToD period
        e_norm = sum(r["Load_kW"] for r in m_hrs if r["ToD_Period"] == "Normal")
        e_peak = sum(r["Load_kW"] for r in m_hrs if r["ToD_Period"] == "Peak")
        e_offp = sum(r["Load_kW"] for r in m_hrs if r["ToD_Period"] == "Off-Peak")

        bills_m = {}
        for sk, rates in scenario_rates.items():
            # Load violation surcharge (+30% on excess fixed if recorded MDI > 1.05 * Contract Demand)
            excess_kva = max(0.0, m_peak_kva - 1.05 * contract_demand_kva)
            fixed_inr = m_billing_kva * rates["fixed_inr_kva_mo"] + 0.30 * excess_kva * rates["fixed_inr_kva_mo"]
            energy_inr = (
                e_norm * rates["normal_inr_kwh"]
                + e_peak * rates["peak_inr_kwh"]
                + e_offp * rates["offpeak_inr_kwh"]
            )
            tot_inr = fixed_inr + energy_inr
            bills_m[sk] = tot_inr
            annual_totals[sk]["fixed_inr"] += fixed_inr
            annual_totals[sk]["energy_inr"] += energy_inr
            annual_totals[sk]["total_inr"] += tot_inr
            annual_totals[sk]["normal_kwh"] += e_norm
            annual_totals[sk]["peak_kwh"] += e_peak
            annual_totals[sk]["offpeak_kwh"] += e_offp

        co2_tonnes = (m_kwh / 1000.0) * CEA_EF_T_PER_MWH

        monthly_rows.append({
            "Month": m_name,
            "Month_Num": m_num,
            "Days": n_days,
            "Mean_Temp_C": round(statistics.fmean(r["Ambient_Temp_C"] for r in m_hrs), 2),
            "Cooling_Degree_Days": round(cdd, 1),
            "Monthly_Energy_kWh": round(m_kwh, 2),
            "Daily_Avg_kWh": round(m_daily_kwh, 2),
            "Avg_Demand_kW": round(m_avg_kw, 2),
            "Peak_Demand_kW": round(m_peak_kw, 2),
            "Load_Factor": round(m_lf, 4),
            "Peak_Demand_kVA": round(m_peak_kva, 2),
            "Billing_Demand_kVA": round(m_billing_kva, 2),
            "Estimated_Bill_Base_INR": round(bills_m["Base"], 2),
            "Estimated_Bill_Conservative_INR": round(bills_m["Conservative"], 2),
            "Estimated_Bill_HighPPAC_INR": round(bills_m["High_PPAC"], 2),
            "Grid_CO2_Tonnes": round(co2_tonnes, 2),
        })

    return monthly_rows, annual_totals


# ==============================================================================
# 5. ROOFTOP POOL-PHS HYDRAULIC, DARCY-WEISBACH & ENERGY MODEL (3 CASES)
# ==============================================================================
def solve_colebrook_white(re: float, rel_rough: float) -> float:
    """Solve the implicit Colebrook-White equation iteratively to <1e-12 accuracy."""
    # Swamee-Jain initial guess
    f = 0.25 / (math.log10(rel_rough / 3.7 + 5.74 / math.pow(re, 0.9)) ** 2)
    for _ in range(50):
        rhs = -2.0 * math.log10(rel_rough / 3.7 + 2.51 / (re * math.sqrt(f)))
        f_new = 1.0 / (rhs * rhs)
        if abs(f_new - f) < 1e-12:
            return f_new
        f = f_new
    return f


def evaluate_phs_case(cfg: dict, daily_hotel_kwh: float, avg_hotel_kw: float) -> dict:
    """
    Step-by-step exact hydraulic & electromechanical PHS energy calculation:
      - E_grav = rho * g * V * H / 3.6e6
      - Darcy-Weisbach friction loss h_f = f * (L/D) * (v^2 / 2g)
      - Minor loss h_m = sum(K) * (v^2 / 2g)
      - H_turb = H_gross - h_loss ; H_pump = H_gross + h_loss
      - Exact electrical discharge/charge powers, energies, duration, RTE & hotel share
    """
    rho = 1000.0          # kg/m3 standard water density (note: 996.5 at 27 C = -0.35%)
    g = 9.81              # m/s2
    nu = 1.004e-6         # m2/s kinematic viscosity of water at 20 C

    L_pool = cfg["pool_length_m"]
    W_pool = cfg["pool_width_m"]
    A_pool = L_pool * W_pool
    d_total = cfg["pool_total_depth_m"]
    V_pool_total = A_pool * d_total

    dh = cfg["drawdown_m"]
    V_usable = cfg["usable_volume_m3"]
    d_remaining = max(0.0, d_total - dh)
    mass_usable_kg = rho * V_usable
    V_sump_m3 = cfg["sump_volume_m3"]

    H_gross = cfg["gross_head_m"]
    D = cfg["pipe_diameter_m"]
    L_pipe = cfg["pipe_length_m"]
    eps = cfg["pipe_roughness_m"]
    K_sum = cfg["minor_loss_K"]
    Q = cfg["flow_rate_m3_s"]

    A_pipe = math.pi * (D ** 2) / 4.0
    v = Q / A_pipe
    re = (v * D) / nu
    rel_rough = eps / D
    f_darcy = solve_colebrook_white(re, rel_rough)

    vel_head = (v ** 2) / (2.0 * g)
    h_f = f_darcy * (L_pipe / D) * vel_head
    h_m = K_sum * vel_head
    h_loss = h_f + h_m

    H_turb = H_gross - h_loss
    H_pump = H_gross + h_loss
    head_ratio = H_turb / H_pump

    eta_pump = cfg["eta_pump"]
    eta_motor = cfg["eta_motor"]
    eta_vfd_p = cfg["eta_vfd_p"]
    eta_pat = cfg["eta_pat"]
    eta_gen = cfg["eta_gen"]
    eta_vfd_t = cfg["eta_vfd_t"]

    eta_chg_em = eta_pump * eta_motor * eta_vfd_p
    eta_dis_em = eta_pat * eta_gen * eta_vfd_t
    eta_rte = head_ratio * eta_chg_em * eta_dis_em

    # Step-by-step energies
    E_grav_MJ = (rho * g * V_usable * H_gross) / 1e6
    E_grav_kWh = (rho * g * V_usable * H_gross) / 3.6e6
    E_hyd_turb_kWh = (rho * g * V_usable * H_turb) / 3.6e6
    E_mech_shaft_kWh = E_hyd_turb_kWh * eta_pat
    E_out_el_kWh = E_mech_shaft_kWh * eta_gen * eta_vfd_t

    E_hyd_pump_kWh = (rho * g * V_usable * H_pump) / 3.6e6
    E_in_el_kWh = E_hyd_pump_kWh / eta_chg_em

    # Exact consistency check: E_out_el_kWh / E_in_el_kWh == eta_rte
    assert abs((E_out_el_kWh / E_in_el_kWh) - eta_rte) < 1e-9

    # Powers and duration
    duration_h = (V_usable / Q) / 3600.0
    P_turb_el_kW = (rho * g * Q * H_turb * eta_dis_em) / 1000.0
    P_pump_el_kW = (rho * g * Q * H_pump) / (1000.0 * eta_chg_em)

    # Energy consistency check: P * duration == E
    assert abs(P_turb_el_kW * duration_h - E_out_el_kWh) < 1e-9
    assert abs(P_pump_el_kW * duration_h - E_in_el_kWh) < 1e-9

    # Annual throughput (assuming max 1 full cycle/day = 365 cycles/yr)
    E_annual_max_kWh = E_out_el_kWh * 365.0
    pct_daily_load = (E_out_el_kWh / daily_hotel_kwh) * 100.0
    autonomy_avg_sec = (E_out_el_kWh / avg_hotel_kw) * 3600.0
    # Critical IT/BMS/Emergency Lighting bus (~40 kW)
    autonomy_crit40_min = (E_out_el_kWh / 40.0) * 60.0

    # Absolute theoretical ceiling if 100% of main pool volume drained (physically impossible operationally)
    E_full_drain_grav_kWh = (rho * g * V_pool_total * H_gross) / 3.6e6
    E_full_drain_el_kWh = E_full_drain_grav_kWh * (H_turb / H_gross) * eta_dis_em

    # Chilled-Water Thermal Energy Storage (TES) benchmark using identical usable water volume
    # dT = 8.0 C, cp = 4.186 kJ/(kg K), chiller COP = 4.0
    E_tes_th_kWh = (mass_usable_kg * 4.186 * 8.0) / 3600.0
    E_tes_el_equiv_kWh = E_tes_th_kWh / 4.0
    tes_vs_phs_ratio = E_tes_el_equiv_kWh / E_out_el_kWh

    return {
        "L_pool": L_pool, "W_pool": W_pool, "A_pool": A_pool,
        "d_total": d_total, "V_pool_total": V_pool_total,
        "dh": dh, "d_remaining": d_remaining, "V_usable": V_usable,
        "mass_usable_kg": mass_usable_kg, "V_sump_m3": V_sump_m3,
        "H_gross": H_gross, "D": D, "L_pipe": L_pipe, "eps_mm": eps * 1000.0,
        "Q_m3_s": Q, "Q_L_s": Q * 1000.0, "v_m_s": v, "Re": re,
        "f_darcy": f_darcy, "h_f": h_f, "K_sum": K_sum, "h_m": h_m, "h_loss": h_loss,
        "H_turb": H_turb, "H_pump": H_pump, "head_ratio": head_ratio,
        "eta_pump": eta_pump, "eta_motor": eta_motor, "eta_vfd_p": eta_vfd_p,
        "eta_pat": eta_pat, "eta_gen": eta_gen, "eta_vfd_t": eta_vfd_t,
        "eta_chg_em": eta_chg_em, "eta_dis_em": eta_dis_em, "eta_rte_pct": eta_rte * 100.0,
        "E_grav_MJ": E_grav_MJ, "E_grav_kWh": E_grav_kWh,
        "E_hyd_turb_kWh": E_hyd_turb_kWh, "E_mech_shaft_kWh": E_mech_shaft_kWh,
        "E_out_el_kWh": E_out_el_kWh, "E_in_el_kWh": E_in_el_kWh,
        "P_turb_el_kW": P_turb_el_kW, "P_pump_el_kW": P_pump_el_kW,
        "duration_h": duration_h, "E_annual_max_kWh": E_annual_max_kWh,
        "pct_daily_load": pct_daily_load, "autonomy_avg_sec": autonomy_avg_sec,
        "autonomy_crit40_min": autonomy_crit40_min,
        "E_full_drain_grav_kWh": E_full_drain_grav_kWh,
        "E_full_drain_el_kWh": E_full_drain_el_kWh,
        "E_tes_el_equiv_kWh": E_tes_el_equiv_kWh,
        "tes_vs_phs_ratio": tes_vs_phs_ratio,
    }


# ==============================================================================
# 6. MAIN EXECUTION & CSV GENERATION
# ==============================================================================
def main() -> None:
    rng = random.Random(SEED)

    # Step 1: Generate calibrated 8760h TMY weather series
    weather = generate_calibrated_8760_weather(rng)

    # Step 2: Generate 8760h 14-category luxury hotel load profile
    weather, cat_series = simulate_8760_hotel_loads(weather, rng)

    # Headline annual load statistics
    annual_kwh = sum(r["Load_kW"] for r in weather)
    daily_avg_kwh = annual_kwh / 365.0
    avg_kw = annual_kwh / 8760.0
    peak_kw = max(r["Load_kW"] for r in weather)
    min_kw = min(r["Load_kW"] for r in weather)
    annual_lf = avg_kw / peak_kw
    peak_kva = peak_kw / POWER_FACTOR
    # Size sanctioned contract demand at standard 50 kVA increment ~5% above annual peak kVA
    contract_demand_kva = math.ceil((peak_kva * 1.04) / 50.0) * 50.0

    # Peak hour & day/night split (Day = 06:00-18:00 [hrs 6..17], Night = 18:00-06:00 [hrs 18..23, 0..5])
    peak_rec = max(weather, key=lambda r: r["Load_kW"])
    min_rec = min(weather, key=lambda r: r["Load_kW"])
    day_kwh = sum(r["Load_kW"] for r in weather if 6 <= r["Hour"] < 18)
    night_kwh = annual_kwh - day_kwh
    day_pct = 100.0 * day_kwh / annual_kwh
    night_pct = 100.0 * night_kwh / annual_kwh

    # Step 3: Compute Monthly Load Profile & 3-Scenario NDMC/DERC Bills
    monthly_rows, annual_bills = compute_monthly_bills(weather, contract_demand_kva)

    # Strict Energy Closure Check
    monthly_sum_kwh = sum(r["Monthly_Energy_kWh"] for r in monthly_rows)
    assert abs(monthly_sum_kwh - annual_kwh) < 0.25, f"Closure drift: {monthly_sum_kwh} vs {annual_kwh}"

    # ------------------------------------------------------------------
    # CSV 1: Baseline_Load_Profile.csv (24-hour 14 categories + seasonal)
    # ------------------------------------------------------------------
    baseline_24h_rows = []
    for hr in range(24):
        idx_all = [i for i, r in enumerate(weather) if r["Hour"] == hr]
        idx_sum = [i for i in idx_all if MONTH_TO_SEASON[weather[i]["Month"]] == "Summer"]
        idx_mon = [i for i in idx_all if MONTH_TO_SEASON[weather[i]["Month"]] == "Monsoon"]
        idx_pmo = [i for i in idx_all if MONTH_TO_SEASON[weather[i]["Month"]] == "PostMonsoon"]
        idx_win = [i for i in idx_all if MONTH_TO_SEASON[weather[i]["Month"]] == "Winter"]

        row = {
            "Hour": hr,
            "Time_Interval_IST": f"{hr:02d}:00-{(hr + 1) % 24:02d}:00",
        }
        cat_sum = 0.0
        for cat in LOAD_CATEGORIES:
            val = round(statistics.fmean(cat_series[cat][i] for i in idx_all), 3)
            row[cat] = val
            cat_sum += val
        row["Total_kW"] = round(cat_sum, 3)
        row["Summer_Mar_Jun_kW"] = round(statistics.fmean(weather[i]["Load_kW"] for i in idx_sum), 3)
        row["Monsoon_Jul_Sep_kW"] = round(statistics.fmean(weather[i]["Load_kW"] for i in idx_mon), 3)
        row["PostMonsoon_Oct_Nov_kW"] = round(statistics.fmean(weather[i]["Load_kW"] for i in idx_pmo), 3)
        row["Winter_Dec_Feb_kW"] = round(statistics.fmean(weather[i]["Load_kW"] for i in idx_win), 3)
        baseline_24h_rows.append(row)

    # Verify 24h average sum * 365 == annual_kwh (within rounding)
    sum_24h_daily = sum(r["Total_kW"] for r in baseline_24h_rows)
    assert abs(sum_24h_daily * 365.0 - annual_kwh) < 10.0, f"24h closure drift: {sum_24h_daily*365} vs {annual_kwh}"

    csv1_fields = (
        ["Hour", "Time_Interval_IST"]
        + LOAD_CATEGORIES
        + ["Total_kW", "Summer_Mar_Jun_kW", "Monsoon_Jul_Sep_kW", "PostMonsoon_Oct_Nov_kW", "Winter_Dec_Feb_kW"]
    )
    with open(OUT_DIR / "Baseline_Load_Profile.csv", "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=csv1_fields)
        w.writeheader()
        w.writerows(baseline_24h_rows)

    # ------------------------------------------------------------------
    # CSV 2: Monthly_Load_Profile.csv (12 months)
    # ------------------------------------------------------------------
    csv2_fields = [
        "Month", "Month_Num", "Days", "Mean_Temp_C", "Cooling_Degree_Days",
        "Monthly_Energy_kWh", "Daily_Avg_kWh", "Avg_Demand_kW", "Peak_Demand_kW",
        "Load_Factor", "Peak_Demand_kVA", "Billing_Demand_kVA",
        "Estimated_Bill_Base_INR", "Estimated_Bill_Conservative_INR",
        "Estimated_Bill_HighPPAC_INR", "Grid_CO2_Tonnes",
    ]
    with open(OUT_DIR / "Monthly_Load_Profile.csv", "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=csv2_fields)
        w.writeheader()
        w.writerows(monthly_rows)

    # ------------------------------------------------------------------
    # CSV 3: Hourly_8760_Load_Profile.csv (8760 synthetic surrogate hours)
    # ------------------------------------------------------------------
    csv3_fields = [
        "Hour_of_Year", "Month", "Day", "Hour", "Day_Type", "ToD_Period",
        "Ambient_Temp_C", "GHI_W_m2", "Wind_10m_m_s", "Wind_Roof_m_s", "Load_kW",
    ]
    with open(OUT_DIR / "Hourly_8760_Load_Profile.csv", "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=csv3_fields)
        w.writeheader()
        for r in weather:
            w.writerow({k: r[k] for k in csv3_fields})

    # ------------------------------------------------------------------
    # CSV 4: Meteorological_Data_or_Data_Extraction_Guide.csv
    # ------------------------------------------------------------------
    csv4_fields = [
        "Month", "Days", "GHI_kWh_m2_day", "H0_kWh_m2_day", "Clearness_Index_KT",
        "Mean_Max_Temp_C", "Mean_Min_Temp_C", "Mean_Temp_C", "Rainfall_mm",
        "Mean_RH_pct", "Wind_10m_m_s", "Wind_38m_Roof_m_s", "Wind_50m_m_s",
        "Site_Lat_N", "Site_Lon_E", "Elevation_m_AMSL", "Data_Class",
        "NASA_POWER_and_PVGIS_Extraction_Parameters",
    ]
    api_note = (
        "NASA POWER Hourly API: https://power.larc.nasa.gov/api/temporal/hourly/point"
        "?parameters=ALLSKY_SFC_SW_DWN,ALLSKY_SFC_SW_DNI,ALLSKY_SFC_SW_DIFF,T2M,WS10M,WS50M,RH2M"
        "&community=RE&longitude=77.1894&latitude=28.5801&start=20230101&end=20231231&format=CSV&time-standard=LST"
        " | PVGIS v5.3 TMY API: https://re.jrc.ec.europa.eu/api/v5_3/tmy?lat=28.5801&lon=77.1894&usehorizon=1&outputformat=csv"
    )
    with open(OUT_DIR / "Meteorological_Data_or_Data_Extraction_Guide.csv", "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=csv4_fields)
        w.writeheader()
        for (m_num, m_name, n_days, ghi, h0, kt, tmax, tmin, tmean,
             rain, rh0830, rh1730, rh_mean, w10_kmh, w10_ms, w38_ms, w50_ms) in MONTHLY_CLIMATE:
            w.writerow({
                "Month": m_name,
                "Days": n_days,
                "GHI_kWh_m2_day": ghi,
                "H0_kWh_m2_day": h0,
                "Clearness_Index_KT": kt,
                "Mean_Max_Temp_C": tmax,
                "Mean_Min_Temp_C": tmin,
                "Mean_Temp_C": tmean,
                "Rainfall_mm": rain,
                "Mean_RH_pct": rh_mean,
                "Wind_10m_m_s": w10_ms,
                "Wind_38m_Roof_m_s": w38_ms,
                "Wind_50m_m_s": w50_ms,
                "Site_Lat_N": LAT_DEG,
                "Site_Lon_E": LON_DEG,
                "Elevation_m_AMSL": ELEVATION_M,
                "Data_Class": "[SECONDARY DATA] IMD Safdarjung 1991-2020 & NASA POWER/GSA + [CALCULATED/SIMULATED RESULT]",
                "NASA_POWER_and_PVGIS_Extraction_Parameters": api_note,
            })

    # ------------------------------------------------------------------
    # CSV 5: PHS_Design_Calculations.csv (3 Engineering Cases)
    # ------------------------------------------------------------------
    phs_configs = {
        # Case 1: LOCKED STUDY BASE CASE for DS3 (Constrained overnight/bypass rooftop pool drawdown)
        "Case1": {
            "pool_length_m": 25.0,
            "pool_width_m": 9.0,
            "pool_total_depth_m": 1.20,     # [VERIFIED SITE DATA] theleela.com: 25m x 9m x 1.2m -> 270 m3
            "drawdown_m": 0.40,             # Leaves 0.80 m standing depth during closed overnight hours
            "usable_volume_m3": 90.0,       # 25 * 9 * 0.40 (33.3% of verified 270 m3 pool)
            "sump_volume_m3": 120.0,        # Dedicated hygienic B3 sump (90 m3 + 33% NPSH/freeboard margin)
            "gross_head_m": 40.0,           # 11th-floor rooftop pool to Basement B2/B3 sump centroid
            "pipe_diameter_m": 0.150,       # 150 mm (6 in) SS 316L chlorine-resistant fire-rated riser
            "pipe_length_m": 55.0,          # 40 m vertical + 15 m horizontal plant runs
            "pipe_roughness_m": 0.000015,   # 0.015 mm SS 316L commercial drawn
            "minor_loss_K": 6.0,            # Bellmouth, screen, 6 elbows, 2 isolation + 1 control valve, tee, exit
            "flow_rate_m3_s": 0.020,        # 20 L/s (72 m3/h) -> v = 1.13 m/s (<1.5 m/s silent hotel limit)
            "eta_pump": 0.80,
            "eta_motor": 0.92,
            "eta_vfd_p": 0.96,
            "eta_pat": 0.74,                # Reverse centrifugal PAT near BEP
            "eta_gen": 0.91,
            "eta_vfd_t": 0.96,
        },
        # Case 2: Zero-Amenity-Impact Case (Pool weir untouched; only dedicated surge/balance tank cycled)
        "Case2": {
            "pool_length_m": 25.0,
            "pool_width_m": 9.0,
            "pool_total_depth_m": 1.20,     # [VERIFIED SITE DATA]
            "drawdown_m": 0.00,             # Zero drawdown in main infinity pool basin
            "usable_volume_m3": 25.0,       # Dedicated active modulation inside oversized balance tank (~9.3% of pool)
            "sump_volume_m3": 35.0,         # Dedicated B3 sump
            "gross_head_m": 38.0,           # Balance tank sits ~2 m below pool water surface
            "pipe_diameter_m": 0.100,       # 100 mm (4 in) SS 316L riser
            "pipe_length_m": 52.0,
            "pipe_roughness_m": 0.000015,
            "minor_loss_K": 6.0,
            "flow_rate_m3_s": 0.010,        # 10 L/s (36 m3/h) -> v = 1.27 m/s
            "eta_pump": 0.76,
            "eta_motor": 0.90,
            "eta_vfd_p": 0.95,
            "eta_pat": 0.70,                # Smaller PAT suffers slightly lower hydraulic efficiency
            "eta_gen": 0.89,
            "eta_vfd_t": 0.95,
        },
        # Case 3: Augmented Multi-Tank Experimental Alternative (Dedicated non-fire structural multi-tank retrofit)
        "Case3": {
            "pool_length_m": 25.0,
            "pool_width_m": 9.0,
            "pool_total_depth_m": 1.20,     # [VERIFIED SITE DATA]
            "drawdown_m": 0.40,             # 90 m3 pool + 410 m3 dedicated structural roof/podium tanks = 500 m3
            "usable_volume_m3": 500.0,
            "sump_volume_m3": 600.0,        # Large B3 subterranean cistern (~300 m2 x 2 m deep)
            "gross_head_m": 45.0,           # Elevated roof tank + deeper B3 cistern
            "pipe_diameter_m": 0.250,       # 250 mm (10 in) SS 316L penstock
            "pipe_length_m": 65.0,
            "pipe_roughness_m": 0.000015,
            "minor_loss_K": 6.5,
            "flow_rate_m3_s": 0.060,        # 60 L/s (216 m3/h) -> v = 1.22 m/s
            "eta_pump": 0.82,
            "eta_motor": 0.93,
            "eta_vfd_p": 0.96,
            "eta_pat": 0.77,                # Larger PAT / custom Francis micro-turbine
            "eta_gen": 0.92,
            "eta_vfd_t": 0.96,
        },
    }

    c1 = evaluate_phs_case(phs_configs["Case1"], daily_avg_kwh, avg_kw)
    c2 = evaluate_phs_case(phs_configs["Case2"], daily_avg_kwh, avg_kw)
    c3 = evaluate_phs_case(phs_configs["Case3"], daily_avg_kwh, avg_kw)

    phs_rows = [
        ("PHS-01", "Geometry", "Rooftop Infinity Pool Length", "L_pool", "m", c1["L_pool"], c2["L_pool"], c3["L_pool"], "Published Leela Palace 11th-floor rooftop pool length", "[VERIFIED SITE DATA]"),
        ("PHS-02", "Geometry", "Rooftop Infinity Pool Width", "W_pool", "m", c1["W_pool"], c2["W_pool"], c3["W_pool"], "Published Leela Palace 11th-floor rooftop pool width", "[VERIFIED SITE DATA]"),
        ("PHS-03", "Geometry", "Rooftop Pool Surface Area", "A_pool", "m^2", c1["A_pool"], c2["A_pool"], c3["A_pool"], "A_pool = L_pool * W_pool", "[CALCULATED/SIMULATED RESULT]"),
        ("PHS-04", "Geometry", "Rooftop Infinity Pool Water Depth", "d_total", "m", c1["d_total"], c2["d_total"], c3["d_total"], "Published Leela Palace 11th-floor rooftop pool depth (theleela.com)", "[VERIFIED SITE DATA]"),
        ("PHS-05", "Geometry", "Total Static Pool Water Volume", "V_pool_total", "m^3", c1["V_pool_total"], c2["V_pool_total"], c3["V_pool_total"], "V_pool_total = A_pool * d_total (25m x 9m x 1.2m = 270.0 m^3)", "[CALCULATED/SIMULATED RESULT]"),
        ("PHS-06", "Amenity Constraint", "Permissible Pool Basin Drawdown", "Delta_h", "m", c1["dh"], c2["dh"], c3["dh"], "Case1: overnight/bypass 0.40m; Case2: 0m (balance tank only); Case3: 0.40m + aux tanks", "[ENGINEERING ASSUMPTION]"),
        ("PHS-07", "Amenity Constraint", "Minimum Standing Water Depth in Pool", "d_min", "m", round(c1["d_remaining"], 2), round(c2["d_remaining"], 2), round(c3["d_remaining"], 2), "d_min = d_total - Delta_h (protects waterproofing/fittings)", "[CALCULATED/SIMULATED RESULT]"),
        ("PHS-08", "Storage Reservoir", "Usable Active Storage Water Volume", "V_usable", "m^3", c1["V_usable"], c2["V_usable"], c3["V_usable"], "Case1: A_pool*Delta_h; Case2: surge tank 25 m3; Case3: 90 m3 pool + 410 m3 aux tanks", "[PROPOSED DESIGN]"),
        ("PHS-09", "Storage Reservoir", "Usable Water Mass (rho = 1000 kg/m^3)", "m_water", "kg", round(c1["mass_usable_kg"], 1), round(c2["mass_usable_kg"], 1), round(c3["mass_usable_kg"], 1), "m = rho * V_usable", "[CALCULATED/SIMULATED RESULT]"),
        ("PHS-10", "Storage Reservoir", "Dedicated Hygienic Lower Sump Tank Volume (B3)", "V_sump", "m^3", c1["V_sump_m3"], c2["V_sump_m3"], c3["V_sump_m3"], "Closed chlorine-compatible B3 tank >= 1.20-1.33 * V_usable (NPSH + freeboard)", "[PROPOSED DESIGN]"),
        ("PHS-11", "Hydraulics", "Gross Static Elevation Head (Centroid-to-Centroid)", "H_gross", "m", c1["H_gross"], c2["H_gross"], c3["H_gross"], "11th-floor rooftop pool (~35-38m) to Basement B2/B3 sump (~5-7m below grade)", "[ENGINEERING ASSUMPTION]"),
        ("PHS-12", "Hydraulics", "Penstock / Riser Pipe Internal Diameter (SS 316L)", "D", "m", c1["D"], c2["D"], c3["D"], "Fire-rated, chlorine-corrosion-resistant SS 316L vertical shaft riser", "[PROPOSED DESIGN]"),
        ("PHS-13", "Hydraulics", "Total Equivalent Penstock Pipe Length", "L_pipe", "m", c1["L_pipe"], c2["L_pipe"], c3["L_pipe"], "Vertical shaft drop + horizontal rooftop/B3 plant-room manifolds", "[ENGINEERING ASSUMPTION]"),
        ("PHS-14", "Hydraulics", "Pipe Wall Absolute Roughness (SS 316L)", "epsilon", "mm", round(c1["eps_mm"], 4), round(c2["eps_mm"], 4), round(c3["eps_mm"], 4), "Commercial drawn stainless steel roughness standard", "[SECONDARY DATA]"),
        ("PHS-15", "Hydraulics", "Design Volumetric Flow Rate", "Q", "m^3/s", round(c1["Q_m3_s"], 4), round(c2["Q_m3_s"], 4), round(c3["Q_m3_s"], 4), "Sized to keep pipe velocity < 1.5 m/s (luxury hotel acoustic limit)", "[PROPOSED DESIGN]"),
        ("PHS-16", "Hydraulics", "Design Volumetric Flow Rate (L/s)", "Q_L", "L/s", round(c1["Q_L_s"], 2), round(c2["Q_L_s"], 2), round(c3["Q_L_s"], 2), "Q_L = Q * 1000", "[CALCULATED/SIMULATED RESULT]"),
        ("PHS-17", "Hydraulics", "Mean Penstock Flow Velocity", "v", "m/s", round(c1["v_m_s"], 4), round(c2["v_m_s"], 4), round(c3["v_m_s"], 4), "v = Q / (pi * D^2 / 4)", "[CALCULATED/SIMULATED RESULT]"),
        ("PHS-18", "Hydraulics", "Reynolds Number (nu = 1.004e-6 m^2/s)", "Re", "dimensionless", round(c1["Re"], 1), round(c2["Re"], 1), round(c3["Re"], 1), "Re = v * D / nu (fully turbulent flow)", "[CALCULATED/SIMULATED RESULT]"),
        ("PHS-19", "Hydraulics", "Darcy Friction Factor (Colebrook-White)", "f", "dimensionless", round(c1["f_darcy"], 5), round(c2["f_darcy"], 5), round(c3["f_darcy"], 5), "Iterative Colebrook-White solution", "[CALCULATED/SIMULATED RESULT]"),
        ("PHS-20", "Hydraulics", "Major Friction Head Loss (Darcy-Weisbach)", "h_f", "m", round(c1["h_f"], 4), round(c2["h_f"], 4), round(c3["h_f"], 4), "h_f = f * (L_pipe / D) * (v^2 / 2g)", "[CALCULATED/SIMULATED RESULT]"),
        ("PHS-21", "Hydraulics", "Sum of Minor Fitting/Valve Loss Coefficients", "sum_K", "dimensionless", c1["K_sum"], c2["K_sum"], c3["K_sum"], "Intake bellmouth, screen, 6 elbows, 2 isolation valves, control valve, tee, exit", "[ENGINEERING ASSUMPTION]"),
        ("PHS-22", "Hydraulics", "Minor Fitting & Valve Head Loss", "h_m", "m", round(c1["h_m"], 4), round(c2["h_m"], 4), round(c3["h_m"], 4), "h_m = sum_K * (v^2 / 2g)", "[CALCULATED/SIMULATED RESULT]"),
        ("PHS-23", "Hydraulics", "Total Hydraulic Head Loss (One-Way)", "h_loss", "m", round(c1["h_loss"], 4), round(c2["h_loss"], 4), round(c3["h_loss"], 4), "h_loss = h_f + h_m", "[CALCULATED/SIMULATED RESULT]"),
        ("PHS-24", "Hydraulics", "Net Generating Head (Turbine/PAT Mode)", "H_turb", "m", round(c1["H_turb"], 4), round(c2["H_turb"], 4), round(c3["H_turb"], 4), "H_turb = H_gross - h_loss", "[CALCULATED/SIMULATED RESULT]"),
        ("PHS-25", "Hydraulics", "Total Dynamic Pumping Head (Pump Mode)", "H_pump", "m", round(c1["H_pump"], 4), round(c2["H_pump"], 4), round(c3["H_pump"], 4), "H_pump = H_gross + h_loss", "[CALCULATED/SIMULATED RESULT]"),
        ("PHS-26", "Hydraulics", "Hydraulic Round-Trip Head Ratio", "H_turb/H_pump", "dimensionless", round(c1["head_ratio"], 4), round(c2["head_ratio"], 4), round(c3["head_ratio"], 4), "H_turb / H_pump", "[CALCULATED/SIMULATED RESULT]"),
        ("PHS-27", "Efficiencies", "Centrifugal Pump Hydraulic Efficiency", "eta_pump", "fraction", c1["eta_pump"], c2["eta_pump"], c3["eta_pump"], "Commercial multistage/end-suction centrifugal pump at BEP", "[SECONDARY DATA]"),
        ("PHS-28", "Efficiencies", "Drive Motor Efficiency (IE3/IE4)", "eta_motor", "fraction", c1["eta_motor"], c2["eta_motor"], c3["eta_motor"], "IE3/IE4 3-phase induction/PMSM motor rated 5-45 kW", "[SECONDARY DATA]"),
        ("PHS-29", "Efficiencies", "Bidirectional VFD / Power Converter Eff (Charge)", "eta_vfd_p", "fraction", c1["eta_vfd_p"], c2["eta_vfd_p"], c3["eta_vfd_p"], "Active Front-End (AFE) regenerative VFD", "[SECONDARY DATA]"),
        ("PHS-30", "Efficiencies", "Pump-as-Turbine (PAT) Hydraulic Efficiency", "eta_PAT", "fraction", c1["eta_pat"], c2["eta_pat"], c3["eta_pat"], "Reverse centrifugal pump at BEP (70-77% micro-scale range)", "[SECONDARY DATA]"),
        ("PHS-31", "Efficiencies", "Generator Electrical Efficiency", "eta_gen", "fraction", c1["eta_gen"], c2["eta_gen"], c3["eta_gen"], "Induction/PMSM operating in regenerative mode", "[SECONDARY DATA]"),
        ("PHS-32", "Efficiencies", "Bidirectional VFD / Power Converter Eff (Discharge)", "eta_vfd_t", "fraction", c1["eta_vfd_t"], c2["eta_vfd_t"], c3["eta_vfd_t"], "Regenerative VFD / inverter stage", "[SECONDARY DATA]"),
        ("PHS-33", "Efficiencies", "Overall Electrical Round-Trip Efficiency", "eta_RTE", "%", round(c1["eta_rte_pct"], 2), round(c2["eta_rte_pct"], 2), round(c3["eta_rte_pct"], 2), "eta_RTE = (H_turb/H_pump)*eta_pump*eta_motor*eta_vfd_p*eta_PAT*eta_gen*eta_vfd_t*100", "[CALCULATED/SIMULATED RESULT]"),
        ("PHS-34", "Energy & Power", "Theoretical Gravitational Potential Energy (MJ)", "E_grav_MJ", "MJ", round(c1["E_grav_MJ"], 4), round(c2["E_grav_MJ"], 4), round(c3["E_grav_MJ"], 4), "E_grav = rho * g * V_usable * H_gross / 1e6", "[CALCULATED/SIMULATED RESULT]"),
        ("PHS-35", "Energy & Power", "Theoretical Gravitational Potential Energy (kWh)", "E_grav_kWh", "kWh", round(c1["E_grav_kWh"], 4), round(c2["E_grav_kWh"], 4), round(c3["E_grav_kWh"], 4), "E_grav_kWh = rho * g * V_usable * H_gross / 3.6e6", "[CALCULATED/SIMULATED RESULT]"),
        ("PHS-36", "Energy & Power", "Net Hydraulic Energy Available at PAT Inlet", "E_hyd_turb", "kWh", round(c1["E_hyd_turb_kWh"], 4), round(c2["E_hyd_turb_kWh"], 4), round(c3["E_hyd_turb_kWh"], 4), "E_hyd = rho * g * V_usable * H_turb / 3.6e6", "[CALCULATED/SIMULATED RESULT]"),
        ("PHS-37", "Energy & Power", "Recoverable Mechanical Shaft Energy", "E_mech", "kWh", round(c1["E_mech_shaft_kWh"], 4), round(c2["E_mech_shaft_kWh"], 4), round(c3["E_mech_shaft_kWh"], 4), "E_mech = E_hyd * eta_PAT", "[CALCULATED/SIMULATED RESULT]"),
        ("PHS-38", "Energy & Power", "Net Recoverable Electrical Output Energy per Cycle", "E_out_el", "kWh", round(c1["E_out_el_kWh"], 4), round(c2["E_out_el_kWh"], 4), round(c3["E_out_el_kWh"], 4), "E_out_el = E_mech * eta_gen * eta_vfd_t", "[CALCULATED/SIMULATED RESULT]"),
        ("PHS-39", "Energy & Power", "Electrical Energy Required per Full Pumping Cycle", "E_in_el", "kWh", round(c1["E_in_el_kWh"], 4), round(c2["E_in_el_kWh"], 4), round(c3["E_in_el_kWh"], 4), "E_in_el = (rho*g*V_usable*H_pump/3.6e6) / (eta_pump*eta_motor*eta_vfd_p)", "[CALCULATED/SIMULATED RESULT]"),
        ("PHS-40", "Energy & Power", "Maximum Electrical Generating Power (PAT Output)", "P_turb_el", "kW", round(c1["P_turb_el_kW"], 3), round(c2["P_turb_el_kW"], 3), round(c3["P_turb_el_kW"], 3), "P_turb = rho * g * Q * H_turb * eta_PAT * eta_gen * eta_vfd_t / 1000", "[CALCULATED/SIMULATED RESULT]"),
        ("PHS-41", "Energy & Power", "Maximum Electrical Pumping Power (Motor Input)", "P_pump_el", "kW", round(c1["P_pump_el_kW"], 3), round(c2["P_pump_el_kW"], 3), round(c3["P_pump_el_kW"], 3), "P_pump = (rho * g * Q * H_pump / 1000) / (eta_pump * eta_motor * eta_vfd_p)", "[CALCULATED/SIMULATED RESULT]"),
        ("PHS-42", "Energy & Power", "Full Discharge / Charge Cycle Duration", "t_cycle", "h", round(c1["duration_h"], 4), round(c2["duration_h"], 4), round(c3["duration_h"], 4), "t_cycle = (V_usable / Q) / 3600", "[CALCULATED/SIMULATED RESULT]"),
        ("PHS-43", "Hotel Comparison", "Max Annual Deliverable Energy (1 cycle/day, 365 d)", "E_ann_max", "kWh/yr", round(c1["E_annual_max_kWh"], 1), round(c2["E_annual_max_kWh"], 1), round(c3["E_annual_max_kWh"], 1), "E_ann_max = E_out_el * 365", "[CALCULATED/SIMULATED RESULT]"),
        ("PHS-44", "Hotel Comparison", "Share of Hotel Daily Average Electricity Load", "Share_Daily", "%", round(c1["pct_daily_load"], 4), round(c2["pct_daily_load"], 4), round(c3["pct_daily_load"], 4), "Share = (E_out_el / Daily_Avg_Hotel_kWh) * 100", "[CALCULATED/SIMULATED RESULT]"),
        ("PHS-45", "Hotel Comparison", "Equivalent Whole-Hotel Autonomy at Avg Demand", "t_aut_avg", "seconds", round(c1["autonomy_avg_sec"], 1), round(c2["autonomy_avg_sec"], 1), round(c3["autonomy_avg_sec"], 1), "t_aut = (E_out_el / Avg_Hotel_kW) * 3600", "[CALCULATED/SIMULATED RESULT]"),
        ("PHS-46", "Hotel Comparison", "Equivalent Critical IT/Emergency Bus (40 kW) Autonomy", "t_aut_40kW", "minutes", round(c1["autonomy_crit40_min"], 2), round(c2["autonomy_crit40_min"], 2), round(c3["autonomy_crit40_min"], 2), "t_aut_40kW = (E_out_el / 40 kW) * 60", "[CALCULATED/SIMULATED RESULT]"),
        ("PHS-47", "Upper Bound Check", "Theoretical 100% Pool Drain Ceiling (Impractical)", "E_drain_grav", "kWh", round(c1["E_full_drain_grav_kWh"], 3), round(c2["E_full_drain_grav_kWh"], 3), round(c3["E_full_drain_grav_kWh"], 3), "100% of verified 270.0 m^3 pool drained (operationally impossible)", "[CALCULATED/SIMULATED RESULT]"),
        ("PHS-48", "Upper Bound Check", "Net Electrical 100% Pool Drain Ceiling (Impractical)", "E_drain_el", "kWh", round(c1["E_full_drain_el_kWh"], 3), round(c2["E_full_drain_el_kWh"], 3), round(c3["E_full_drain_el_kWh"], 3), "Max electrical output if entire 270.0 m^3 pool emptied", "[CALCULATED/SIMULATED RESULT]"),
        ("PHS-49", "Benchmark Alternative", "Chilled-Water TES Equiv Electrical Offset (Same V, dT=8C, COP=4)", "E_TES_el", "kWh_el", round(c1["E_tes_el_equiv_kWh"], 2), round(c2["E_tes_el_equiv_kWh"], 2), round(c3["E_tes_el_equiv_kWh"], 2), "E_TES_el = (m * 4.186 * 8.0 / 3600) / 4.0", "[CALCULATED/SIMULATED RESULT]"),
        ("PHS-50", "Benchmark Alternative", "Energy Density Ratio: Chilled-Water TES vs Gravity Pool-PHS", "TES/PHS", "ratio", round(c1["tes_vs_phs_ratio"], 1), round(c2["tes_vs_phs_ratio"], 1), round(c3["tes_vs_phs_ratio"], 1), "E_TES_el / E_out_el (demonstrates low gravity density)", "[CALCULATED/SIMULATED RESULT]"),
    ]

    csv5_fields = [
        "Parameter_ID", "Category", "Parameter", "Symbol", "Units",
        "Case1_Base_Constrained_Pool_PHS", "Case2_Zero_Amenity_BalanceTank",
        "Case3_Augmented_MultiTank_Alt", "Formula_or_Basis", "Data_Class",
    ]
    with open(OUT_DIR / "PHS_Design_Calculations.csv", "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(csv5_fields)
        w.writerows(phs_rows)

    # ------------------------------------------------------------------
    # VERIFICATION & SUMMARY REPORT TO STDOUT (JSON-STRUCTURED)
    # ------------------------------------------------------------------
    # Verify exact monthly weather calibration against Module 1
    max_t_err = 0.0
    max_ghi_err = 0.0
    max_w10_err = 0.0
    for (m_num, m_name, n_days, ghi_t, _, _, _, _, tmean_t, _, _, _, _, _, w10_t, w38_t, _) in MONTHLY_CLIMATE:
        m_hrs = [r for r in weather if r["Month"] == m_num]
        t_m = statistics.fmean(r["Ambient_Temp_C"] for r in m_hrs)
        ghi_m = sum(r["GHI_W_m2"] for r in m_hrs) / (1000.0 * n_days)
        w10_m = statistics.fmean(r["Wind_10m_m_s"] for r in m_hrs)
        max_t_err = max(max_t_err, abs(t_m - tmean_t))
        max_ghi_err = max(max_ghi_err, abs(ghi_m - ghi_t))
        max_w10_err = max(max_w10_err, abs(w10_m - w10_t))

    # Category annual shares
    cat_summary = {}
    for cat in LOAD_CATEGORIES:
        cat_kwh = sum(cat_series[cat])
        cat_summary[cat] = {
            "annual_kwh": round(cat_kwh, 2),
            "avg_kw": round(cat_kwh / 8760.0, 2),
            "peak_kw": round(max(cat_series[cat]), 2),
            "min_kw": round(min(cat_series[cat]), 2),
            "share_pct": round(100.0 * cat_kwh / annual_kwh, 2),
        }

    # Annual weather checks
    ann_ghi_kwh_m2 = sum(r["GHI_W_m2"] for r in weather) / 1000.0
    ann_tmean = statistics.fmean(r["Ambient_Temp_C"] for r in weather)
    ann_w10 = statistics.fmean(r["Wind_10m_m_s"] for r in weather)
    ann_w38 = statistics.fmean(r["Wind_Roof_m_s"] for r in weather)
    ann_cdd = sum(r["Cooling_Degree_Days"] for r in monthly_rows)

    # 24h peak/min hours
    peak_24h_row = max(baseline_24h_rows, key=lambda r: r["Total_kW"])
    min_24h_row = min(baseline_24h_rows, key=lambda r: r["Total_kW"])

    summary = {
        "seed": SEED,
        "weather_calibration_max_abs_err": {
            "temp_C": round(max_t_err, 4),
            "ghi_kWh_m2_day": round(max_ghi_err, 4),
            "wind10m_m_s": round(max_w10_err, 4),
        },
        "annual_weather": {
            "annual_ghi_kWh_m2_yr": round(ann_ghi_kwh_m2, 2),
            "daily_mean_ghi_kWh_m2_day": round(ann_ghi_kwh_m2 / 365.0, 3),
            "annual_mean_temp_C": round(ann_tmean, 2),
            "annual_cdd_base18C": round(ann_cdd, 1),
            "annual_wind_10m_m_s": round(ann_w10, 3),
            "annual_wind_38m_roof_m_s": round(ann_w38, 3),
        },
        "baseline_load": {
            "annual_energy_kWh": round(annual_kwh, 2),
            "monthly_sum_check_kWh": round(monthly_sum_kwh, 2),
            "daily_avg_kWh": round(daily_avg_kwh, 2),
            "avg_demand_kW": round(avg_kw, 2),
            "peak_demand_kW": round(peak_kw, 2),
            "peak_timestamp": f"Month {peak_rec['Month']} Day {peak_rec['Day']} Hour {peak_rec['Hour']:02d}:00 (T={peak_rec['Ambient_Temp_C']} C)",
            "min_baseload_kW": round(min_kw, 2),
            "min_timestamp": f"Month {min_rec['Month']} Day {min_rec['Day']} Hour {min_rec['Hour']:02d}:00 (T={min_rec['Ambient_Temp_C']} C)",
            "annual_load_factor": round(annual_lf, 4),
            "avg_daily_peak_kW": peak_24h_row["Total_kW"],
            "avg_daily_peak_hour": peak_24h_row["Time_Interval_IST"],
            "avg_daily_min_kW": min_24h_row["Total_kW"],
            "avg_daily_min_hour": min_24h_row["Time_Interval_IST"],
            "avg_daily_load_factor": round(avg_kw / peak_24h_row["Total_kW"], 4),
            "day_06_18_kWh": round(day_kwh, 2),
            "day_06_18_pct": round(day_pct, 2),
            "night_18_06_kWh": round(night_kwh, 2),
            "night_18_06_pct": round(night_pct, 2),
            "peak_demand_kVA": round(peak_kva, 2),
            "contract_demand_kVA": contract_demand_kva,
            "epi_conditioned_24810m2": round(annual_kwh / COND_AREA_M2, 2),
            "epi_total_bua_42300m2": round(annual_kwh / TOTAL_BUA_M2, 2),
            "kwh_per_key_day": round(daily_avg_kwh / TOTAL_KEYS, 2),
        },
        "tariff_scenarios": {
            sk: {
                "rates": {rk: round(rv, 4) for rk, rv in compute_tariff_rates(TARIFF_SCENARIOS[sk]).items()},
                "fixed_annual_INR": round(annual_bills[sk]["fixed_inr"], 2),
                "energy_annual_INR": round(annual_bills[sk]["energy_inr"], 2),
                "total_annual_INR": round(annual_bills[sk]["total_inr"], 2),
                "total_annual_USD": round(annual_bills[sk]["total_inr"] / INR_PER_USD, 2),
                "blended_INR_per_kWh": round(annual_bills[sk]["total_inr"] / annual_kwh, 4),
                "blended_USD_per_kWh": round((annual_bills[sk]["total_inr"] / annual_kwh) / INR_PER_USD, 4),
                "tod_normal_kWh": round(annual_bills[sk]["normal_kwh"], 2),
                "tod_peak_kWh": round(annual_bills[sk]["peak_kwh"], 2),
                "tod_offpeak_kWh": round(annual_bills[sk]["offpeak_kwh"], 2),
            }
            for sk in TARIFF_SCENARIOS
        },
        "grid_co2_baseline": {
            "cea_v20_weighted_avg_tCO2_yr": round((annual_kwh / 1000.0) * CEA_EF_T_PER_MWH, 2),
            "cea_v20_cm50_tCO2_yr": round((annual_kwh / 1000.0) * CEA_EF_CM50_T_PER_MWH, 2),
            "cea_v20_om_tCO2_yr": round((annual_kwh / 1000.0) * CEA_EF_OM_T_PER_MWH, 2),
            "cea_v21_sensitivity_tCO2_yr": round((annual_kwh / 1000.0) * CEA_EF_V21_T_PER_MWH, 2),
            "tCO2_per_key_yr": round(((annual_kwh / 1000.0) * CEA_EF_T_PER_MWH) / TOTAL_KEYS, 2),
        },
        "category_summary": cat_summary,
        "phs_cases": {
            "Case1_Base": {k: round(v, 4) for k, v in c1.items()},
            "Case2_ZeroAmenity": {k: round(v, 4) for k, v in c2.items()},
            "Case3_MultiTank": {k: round(v, 4) for k, v in c3.items()},
        },
    }

    print(json.dumps(summary, indent=2))


if __name__ == "__main__":
    main()
