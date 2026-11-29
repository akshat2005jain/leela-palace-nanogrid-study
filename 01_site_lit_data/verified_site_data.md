# Verified Site Characterization: The Leela Palace, New Delhi

**Study Title:** *Swimming Pool as Pumped Hydro Storage: Techno-Economic Optimization, Hierarchical Power Management, and Islanding Detection of a PV/Wind/Battery/Pumped-Hydro Nanogrid for Sustainable Hotel Electrification — Case Study: The Leela Palace, New Delhi, India*  
**Module:** `01_site_lit_data` (Site Characterization, Tariff, Meteorology & Literature Review)  
**Document Purpose:** Provide a strictly audited, publicly verifiable baseline of physical, architectural, operational, and spatial attributes of The Leela Palace, New Delhi, explicitly separating verified public facts from unavailable proprietary hotel data and engineering assumptions for downstream modeling.

---

## 1. Strict Data Integrity Classification Taxonomy

Every factual statement, parameter, and constraint in this document—and throughout this study—is explicitly tagged using the following five-class provenance schema:

| Tag | Definition |
| :--- | :--- |
| **`[VERIFIED SITE DATA]`** | Publicly disclosed, verifiable information specific to The Leela Palace, New Delhi (official hotel web pages, architectural firm records, MoEF&CC / SEIAA Delhi environmental clearance filings, IGBC/USGBC/IFC certification announcements, geographic coordinates). |
| **`[SECONDARY DATA]`** | Authoritative published external benchmarks, statutory regulations, climatological normals, emission factors, or peer-reviewed literature not measured directly at the hotel meter. |
| **`[ENGINEERING ASSUMPTION]`** | Transparent, physically bounded engineering estimate required where site-proprietary hotel data (e.g., permissible pool drawdown, structural slab load rating, usable PV roof fraction, power factor) are not publicly available. |
| **`[CALCULATED/SIMULATED RESULT]`** | Quantity derived mathematically or via reproducible simulation from verified inputs and stated assumptions. |
| **`[PROPOSED DESIGN]`** | Proposed engineering system configuration, component sizing, or control architecture introduced by this study. |

> **Zero-Fabrication Declaration:** No actual utility electricity bills, interval smart-meter logs, chiller plant logs, HVAC tonnage schedules, diesel generator capacities, structural slab drawings, or pool balance-tank drawings for The Leela Palace, New Delhi are publicly accessible. None are fabricated in this study. All energy load modeling (`02_baseline_and_phs/`) and nanogrid optimization (`03_homer_technoecon/`) therefore construct a transparent, benchmark-calibrated **surrogate hotel model** anchored strictly to the verified physical site parameters documented below.

---

## 2. Geographic, Administrative & Utility Identification

| Parameter | Verified Value / Description | Provenance Tag | Primary Source(s) |
| :--- | :--- | :--- | :--- |
| **Property Name** | The Leela Palace, New Delhi (flagship urban palace property of The Leela Palaces, Hotels and Resorts / Schloss Bangalore) | `[VERIFIED SITE DATA]` | The Leela official portal (`theleela.com`) |
| **Street Address** | Africa Avenue, Diplomatic Enclave, Chanakyapuri, New Delhi – 110023, India | `[VERIFIED SITE DATA]` | The Leela official portal (`theleela.com`) |
| **Exact Geographic Coordinates** | **28.5801° N, 77.1894° E** *(Locked coordinates for all solar/wind/climate extraction; distinct from the Connaught Place city centroid at 28.635° N, 77.225° E)* | `[VERIFIED SITE DATA]` | The Leela official portal (`theleela.com`); geographic verification of Africa Avenue, Chanakyapuri |
| **Site Ground Elevation** | **~215–216 m** above mean sea level (AMSL) *(Locked reference: **216 m** AMSL, matching nearby IMD Safdarjung Observatory)* | `[VERIFIED SITE DATA]` | Topographic elevation databases; IMD New Delhi (Safdarjung) datum |
| **Climate Zone (India ECBC / NBC)** | **Composite Climate** (Köppen–Geiger: hot semi-arid / monsoon-influenced humid subtropical, `BSh`/`Cwa`) | `[SECONDARY DATA]` | Bureau of Energy Efficiency (BEE) ECBC 2017; IMD |
| **Municipal & Electricity Distribution Licensee** | **New Delhi Municipal Council (NDMC)** — deemed electricity distribution licensee under the NDMC Act, 1994, regulated by the **Delhi Electricity Regulatory Commission (DERC)** | `[VERIFIED SITE DATA]` | NDMC (`ndmc.gov.in`); DERC (`derc.gov.in`) |
| **Nearest IMD Meteorological Observatory** | **New Delhi (Safdarjung)** (~2.5 km east of Chanakyapuri; 28.58° N, 77.20° E; 216 m AMSL) | `[SECONDARY DATA]` | India Meteorological Department (`imd.gov.in`) |
| **Commercial Opening Date** | **April 2011** | `[VERIFIED SITE DATA]` | Hotel records & architectural publications |
| **Architects & Interior Designers** | Architecture: **Smallwood, Reynolds, Stewart, Stewart**; Interiors: **KNA Interior Design** & **DesignWilkes** | `[VERIFIED SITE DATA]` | Smallwood (`smallwood-us.com`); Delhi Tourism |
| **Architectural Typology** | Butterfly-plan monumental low/mid-rise modern palace inspired by Sir Edwin Lutyens' New Delhi civic geometry and North Indian Mughal/Rajput heritage (Agra sandstone facade, domes, colonnades, courtyards) | `[VERIFIED SITE DATA]` | Smallwood (`smallwood-us.com`); The Leela (`theleela.com`) |

---

## 3. Building Scale, Plot Area, Floor Configuration & Area Reconciliation

Because multiple authoritative public sources report different area definitions (original architectural development area vs. MoEF&CC / SEIAA Delhi environmental clearance submissions), **all published figures are disclosed and reconciled below** to prevent silent double-counting in downstream load modeling:

| Spatial / Structural Attribute | Published Value(s) | Provenance Tag | Source & Engineering Reconciliation Notes |
| :--- | :--- | :--- | :--- |
| **Total Land Plot Area** | **~3.0 acres (approx. 12,140 m² / 1.214 ha)** | `[VERIFIED SITE DATA]` | Smallwood (`smallwood-us.com`); MoEF&CC / SEIAA Delhi Environmental Clearance filing (`environmentclearance.nic.in`) |
| **Total Built-Up Area (Architectural Summary)** | **~42,300 m²** (~455,300 sq. ft.), disaggregated as: <br>• **Above-ground hotel block:** **~24,810 m²** <br>• **3-level basement & parking:** **~17,490 m²** | `[VERIFIED SITE DATA]` | Smallwood, Reynolds, Stewart, Stewart project dossier (`smallwood-us.com`) |
| **Built-Up Area (Environmental Clearance Filings)** | • Initial approved EC built-up area: **40,682.61 m²** <br>• Subsequent vertical expansion EC application: **62,985.83 m²** (~650,000 sq. ft., with no added plot area or tree felling) | `[VERIFIED SITE DATA]` | MoEF&CC / SEIAA Delhi (`environmentclearance.nic.in`); RKA India |
| **Recommended Locked Conditioned Floor Area for Surrogate Load Model** | **~24,810 m²** conditioned above-ground hotel GFA (base architectural hotel block) + **~17,490 m²** mechanically ventilated 3-level basement/BOH/parking = **~42,300 m²** total developed area *(with sensitivity range spanning 24,810–35,000 m² conditioned GFA to reflect the EC expansion envelope)* | `[ENGINEERING ASSUMPTION]` | Prevents misapplying conditioned-space BEE EPI (kWh/m²/yr) benchmarks across unconditioned basement parking slabs |
| **Storeys / Floor Configuration** | • **Above ground:** Architectural dossier describes a **7-storey** main guestroom palace block above podium; official hotel room/amenity listings and EC records specify **Ground + 11 to 12 storeys** (standard guest rooms across floors 2–7, luxury specialty suites up to 9th floor, **rooftop infinity pool on the 11th floor**) <br>• **Subterranean:** **3 basement levels (B1–B3)** | `[VERIFIED SITE DATA]` | Smallwood (`smallwood-us.com`); The Leela (`theleela.com`); ACIL / EC records (`environmentclearance.nic.in`) |
| **Exact Architectural Building / Roof Height (m)** | **NOT PUBLICLY DISCLOSED** *(Lutyens' Delhi / Diplomatic Enclave height regulations govern maximum elevation)* | `[VERIFIED SITE DATA]` (Confirmed Public Gap) | No public architectural elevation drawing discloses exact roof slab height in meters |
| **Estimated Rooftop Pool Elevation & Static Head Range** | • Estimated 11th-floor rooftop elevation above ground grade: **~33–38 m** *(assuming double-height lobby/ballroom podium ~6–7 m + ~9 upper levels @ 3.2–3.5 m floor-to-floor)* <br>• Estimated vertical elevation from **Basement B3 sump** (~9–10.5 m below grade) to 11th-floor rooftop pool water surface: **~42–48 m gross static head** *(Recommended locked nominal design head for Pool-PHS base case: **H = 40.0 m** net/nominal static head to basement B2/B3 sump, with sensitivity sweep **25–55 m**)* | `[ENGINEERING ASSUMPTION]` | Bounded physically from verified Ground + 11th-floor pool location + 3 basements; sensitivity required by `02_baseline_and_phs` & `03_homer_technoecon` |

---

## 4. Hospitality Program, Guest Facilities & Energy-Driving Amenities

Verified hospitality amenities directly establish the **14 end-use electrical load categories** modeled in Phase 1 (`02_baseline_and_phs/`):

| Facility Category | Verified Specifications | Provenance Tag | Energy-Modeling Relevance |
| :--- | :--- | :--- | :--- |
| **Guest Rooms & Suites (Total Keys)** | **254 total keys**: **~229 guest rooms** (Grande Deluxe, Premiere, Royal Premiere, Royal Club — starting at **550 sq. ft. / ~51 m²**) + **25 luxury suites** (Executive, Luxury, Royal Suites with private plunge pools, Maharaja Suite, Presidential Suite) | `[VERIFIED SITE DATA]` | Drives 24/7 HVAC cooling/reheat, domestic hot water (DHW), guestroom plug loads, lighting, and occupancy-driven evening load peaks |
| **Signature Dining & F&B Outlets** | **4 major restaurants + 2 lounges/bars**: <br>• *The Qube* (all-day glasshouse dining with live cooking stations) <br>• *Jamavar* (Indian fine dining) <br>• *Le Cirque* (Franco-Italian fine dining with walk-in wine cellar) <br>• *MEGU* (modern Japanese + M Lounge open-air terrace) <br>• *The Library Bar* & *The Lobby Lounge* | `[VERIFIED SITE DATA]` | High commercial kitchen exhaust/make-up air, induction/refrigeration/cold-room baseload, morning breakfast & evening dinner peaks (19:00–23:00) |
| **Banquets, Ballrooms & Event Venues** | • **Grand Ballroom:** 4,214 sq. ft. (**391 m²**; 86 × 49 × 25 ft; pillarless; divisible into Ballroom I 2,238 sq. ft. & Ballroom II 1,920 sq. ft.; capacity up to 320 theatre / 300 banquet) <br>• **Royal Ballroom:** 1,147 sq. ft. (**107 m²**; 49 × 23 × 11 ft; divisible; up to 70 theatre / 48 reception) <br>• Additional meeting rooms (Chairman's Boardroom, *Diya*, *Maya*), pre-function galleries, terraces, and **~1,000 m²** outdoor event lawn | `[VERIFIED SITE DATA]` | Creates strong **weekend and evening banquet/HVAC/lighting load spikes** characteristic of diplomatic & luxury wedding venues in New Delhi |
| **Wellness & Spa (ESPA)** | **ESPA Spa / *The Spa*** (>5,400 sq. ft. / **>502 m²**), fitness studio, steam rooms, saunas, jacuzzi, salon, and spa treatment suites with whirlpool balconies | `[VERIFIED SITE DATA]` | Continuous thermal/water-heating, steam/sauna electrical load, specialized HVAC dehumidification |
| **Basement Parking & Mobility** | **3 basement levels** (~17,490 m²), **500–540+ vehicle parking capacity**, valet services, and **EV charging infrastructure** | `[VERIFIED SITE DATA]` | Continuous basement jet-fan/exhaust ventilation, lighting, lifts, and emerging EV charging demand |
| **Green Building Certifications & Sustainability Initiatives** | • **LEED Platinum** (awarded June 2012 via IGBC/USGBC — first new hotel in New Delhi to achieve LEED Platinum) <br>• **EDGE Advanced Certification** (IFC, World Bank Group — certifying **>41% modeled energy savings**, water savings, and lower embodied carbon vs. baseline) <br>• IGBC Net Zero Waste to Landfill initiatives, rainwater harvesting, in-house glass water bottling plant | `[VERIFIED SITE DATA]` | Critical benchmark constraint: validates that the hotel's surrogate EPI should reflect a **high-efficiency LEED Platinum / EDGE Advanced 5-star property**, NOT an unoptimized legacy hotel |

---

## 5. Rooftop Temperature-Controlled Infinity Pool: Verified Facts vs. Explicit Unknowns

Because the central scientific inquiry of this study is the techno-economic, dynamic, and environmental feasibility of utilizing the hotel's rooftop swimming pool as the upper reservoir of a building-integrated Pumped Hydro Storage (Pool-PHS) system, **strict separation of verified pool facts from unverified unknowns is mandatory**:

### 5.1 Publicly Verified Pool Facts `[VERIFIED SITE DATA]`
1. **Location:** Situated on the **rooftop (11th floor)** of the hotel, overlooking the Lutyens' Delhi / Chanakyapuri skyline (`theleela.com`).
2. **Pool Type:** **Infinity-edge** outdoor luxury swimming pool (recognized as a signature rooftop infinity pool in New Delhi).
3. **Thermal Conditioning:** **Temperature-controlled** for year-round guest use across New Delhi's extreme seasonal swings (7.5 °C winter lows to 39.9 °C summer highs).
4. **Published Dimensions (Length × Width × Depth):** **25.0 m length × 9.0 m width × 1.2 m depth** (`theleela.com`) `[VERIFIED SITE DATA]`.
5. **Derived Surface Area & Static Water Volume `[CALCULATED/SIMULATED RESULT]`:**
   - Surface area: $A_{\text{pool}} = 25.0\text{ m} \times 9.0\text{ m} = \mathbf{225.0\text{ m}^2}$.
   - Nominal static water volume (assuming uniform 1.2 m nominal depth): $V_{\text{pool,total}} = 25.0\text{ m} \times 9.0\text{ m} \times 1.2\text{ m} = \mathbf{270.0\text{ m}^3}$ (water mass $\approx \mathbf{270.0\text{ tonnes}}$ at $\rho = 1000\text{ kg/m}^3$).
6. **Separate Private Plunge Pools:** Select upper-floor specialty suites (Royal Suites, Maharaja Suite) include private plunge pools `[VERIFIED SITE DATA]`; these are **excluded** from the Pool-PHS engineering design due to guest privacy, small volume, and hydraulic isolation `[PROPOSED DESIGN]`.

### 5.2 Proprietary Site Data EXPLICITLY NOT Publicly Available (Confirmed Public Gaps)
The following site-specific parameters **are NOT published in any verified public source** and MUST be treated explicitly as `[ENGINEERING ASSUMPTION]` with sensitivity bounds in downstream models (`02_baseline_and_phs/`, `03_homer_technoecon/`, `04_simulink_control_ems/`, `05_lca_environmental/`):
1. **Pool Floor-Slope Geometry, Freeboard & Exact Usable Depth Profile:** While nominal pool depth is publicly stated as **1.2 m** `[VERIFIED SITE DATA]`, exact internal basin slope/step details, gutter freeboard, and skimmer/suction submergence clearances are **not publicly disclosed**.
2. **Permissible Amenity Water-Level Drawdown ($\Delta h$):** An infinity-edge pool relies visually and hydraulically on maintaining water at the weir crest during operating hours; permissible active PHS drawdown without violating infinity-edge aesthetics, skimmer/suction submergence, or guest safety (e.g., nighttime-only modest drawdown $\Delta h \approx 0.25\text{–}0.40\text{ m}$ within the 1.2 m nominal depth vs. structural/aesthetic upper bound) is an `[ENGINEERING ASSUMPTION]` requiring rigorous critique!
3. **Existing Surge/Balance Tank & Basement Sump Volumes:** Exact volumes of the infinity pool balance tank, domestic underground water tank (UGT), and NBC-mandated fire-fighting static storage tanks in Basements B1–B3 are **not publicly disclosed**.
4. **Structural Roof Slab Live-Load Reserve & Waterproofing Specification:** Exact structural dead/live load reserve (kN/m²), seismic detailing (Delhi is **IS 1893 Seismic Zone IV — High Damage Risk** `[SECONDARY DATA]`), and post-tensioned slab penetrations for penstock risers are **not publicly disclosed**.
5. **Pool Heating & Filtration Equipment:** Exact thermal heater type (air-to-water heat pump vs. heat recovery from chillers vs. boiler), circulation pump kW, and chlorine/ozone/UV water-treatment specifications are **not publicly disclosed**.
6. **Actual Hotel Electrical Meter Data & Installed Mechanical/Electrical Plant:** Actual monthly/annual kWh or kVAh consumption, peak demand (kVA), NDMC sanctioned contract demand, transformer ratings, chiller plant tonnage/COP, backup diesel generator (DG) kVA, and any existing on-site solar PV/thermal installations are **not publicly disclosed**.

---

## 6. Usable Rooftop PV Area & Urban Rooftop Wind Constraints

### 6.1 Realistic Usable Rooftop PV Area Derivation
Rather than assuming an unrealistic fraction of the 12,140 m² land plot (which includes landscaped lawns, courtyards, driveways, and porticoes), the realistic usable rooftop PV envelope is bounded physically from the verified building footprint:

1. **Plot Area `[VERIFIED SITE DATA]`:** $12,140\text{ m}^2$ (3 acres).
2. **Estimated Gross Building Roof Footprint `[ENGINEERING ASSUMPTION]`:** Given the verified above-ground hotel block area (~24,810 m²) arranged in a butterfly plan across 7–11 above-ground storeys (including lower banquet/podium wings), gross roof plan area (main upper roof + lower podium roof terraces) is bounded at approximately **$3,400\text{–}4,200\text{ m}^2$** (~28–35% ground coverage ratio, consistent with NDMC/Lutyens' Delhi urban plot coverage norms).
3. **Mandatory Non-PV Roof Deductions `[ENGINEERING ASSUMPTION]`:**
   - Rooftop infinity pool basin (**225 m²** `[CALCULATED/SIMULATED RESULT]`) + surrounding guest sundeck, cabanas, bar, and safety perimeter (~450–600 m²).
   - Architectural sandstone domes, heritage parapets, decorative chhatris/cornices, and aesthetic sightline setbacks required for luxury hotel ambiance (~500–700 m²).
   - Rooftop MEP equipment: cooling towers / heat-rejection chillers, AHUs, elevator machine rooms, staircase headrooms, lightning protection, and fire-fighting clearance walkways (~700–900 m²).
   - Shading losses from upper elevator cores, domes, and parapet walls.
4. **Net Usable Rooftop Area for Solar PV (`A_roof,net`) `[ENGINEERING ASSUMPTION]`:**
   - **Base Case Realistic Rooftop Envelope:** **$1,400\text{–}1,800\text{ m}^2$** net usable flat/canopy roof area (midpoint locked reference: **$1,600\text{ m}^2$**).
   - Accounting for fixed-tilt row spacing at **28.58° N** (optimal annual fixed tilt $\approx 26^\circ\text{–}28^\circ$ south-facing, or lower 10°–15° ballasted east-west / low-tilt layout to maximize kWp and minimize wind uplift on a 38 m roof), the Ground Coverage Ratio (GCR) is typically **0.60–0.75** `[SECONDARY DATA]`.
   - With modern high-efficiency commercial C&I N-type TOPCon / mono-PERC modules ($\eta \approx 21.5\%\text{–}22.5\%$, ~215–225 Wp/m² active module area `[SECONDARY DATA]`), the **maximum physically realistic rooftop PV capacity** is:
     - **Base Case Rooftop Cap:** **$1,600\text{ m}^2 \times 0.68\text{ GCR} \times 0.220\text{ kWp/m}^2 \approx \mathbf{240\text{ kWp}}$** (plausible physical range: **180–300 kWp**, and up to **~400–450 kWp** ONLY in an extended sensitivity scenario incorporating structural pergola canopies over the podium terrace/surface parking bays) `[CALCULATED/SIMULATED RESULT]`.
   - **Engineering Implication:** Because a 254-room 5-star luxury hotel in New Delhi typically consumes several GWh/year (continuous HVAC/baseload of several hundred kW), **rooftop PV alone is physically space-constrained** and cannot achieve 100% net-zero electrification on-site — making battery peak-shaving, energy efficiency, and honest techno-economic evaluation essential!

### 6.2 Urban Rooftop Wind Deployment Constraints
Deploying wind turbines on The Leela Palace, New Delhi faces severe, documented physical and regulatory limitations that must be evaluated honestly rather than ignored:
1. **Low Mean Urban Wind Resource `[SECONDARY DATA]`:** IMD Safdarjung 10 m annual mean wind speed is only **2.47 m/s** (8.9 km/h), scaling to roughly **~3.5–3.9 m/s** at 38–50 m height under urban shear — right near or below the typical 2.5–3.5 m/s cut-in speed of commercial small wind turbines (`meteorological_and_tariff_data.md`).
2. **Urban Surface Roughness & Roof-Edge Turbulence `[ENGINEERING ASSUMPTION]`:** Chanakyapuri's mature tree canopy, embassy complexes, and the hotel's own sandstone domes/parapets induce high turbulence intensity ($TI > 20\%$), lowering effective aerodynamic capacity factor by 15–30% relative to smooth laminar power curves.
3. **Acoustic, Structural Vibration & Luxury Hospitality Constraints `[ENGINEERING ASSUMPTION]`:** Guest rooms and the 11th-floor luxury pool/suites are directly adjacent to the roof slab; structural-borne vibration and aerodynamic noise strictly prohibit large high-speed horizontal-axis turbines.
4. **Diplomatic Enclave, Heritage & Aviation Controls `[VERIFIED SITE DATA]` / `[ENGINEERING ASSUMPTION]`:** Proximity to diplomatic missions in Chanakyapuri, Lutyens' architectural skyline controls, and Safdarjung Airport (~3 km east) restrict vertical mast protrusions.
5. **Consequence for Comparative Modeling `[PROPOSED DESIGN]`:** Only compact, low-noise roof-edge Vertical-Axis Wind Turbines (VAWTs) or micro-HAWTs (e.g., 10–30 kW total conditional array in DS2/DS3) can be plausibly considered as a **conditional comparative research scenario** — and downstream optimization (`03_homer_technoecon/`) must rigorously report their true low capacity factor and economic penalty rather than inflating wind performance.

---

## 7. Locked Site Parameter Summary for Downstream Modules

| Locked Parameter | Value | Data Class | Consuming Modules |
| :--- | :--- | :--- | :--- |
| Coordinates (Lat, Lon) | **28.5801° N, 77.1894° E** | `[VERIFIED SITE DATA]` | All modules |
| Elevation | **216 m AMSL** | `[VERIFIED SITE DATA]` | `02`, `03` |
| Total Keys | **254** (229 rooms + 25 suites) | `[VERIFIED SITE DATA]` | `02` |
| Plot Area | **12,140 m²** (3 acres) | `[VERIFIED SITE DATA]` | `02`, `03` |
| Verified Built-Up Area (Base) | **42,300 m²** (24,810 m² hotel block + 17,490 m² 3 basements); EC initial 40,682.61 m² / expanded 62,985.83 m² | `[VERIFIED SITE DATA]` | `02` |
| Green Certifications | **LEED Platinum** (2012) & **EDGE Advanced** (>41% modeled energy savings) | `[VERIFIED SITE DATA]` | `02`, `05` |
| Rooftop Pool Floor & Dimensions | **11th Floor**, **25.0 m × 9.0 m × 1.2 m depth** ($A = 225.0\text{ m}^2$, static volume $V_{\text{total}} = 270.0\text{ m}^3$), temperature-controlled infinity pool | `[VERIFIED SITE DATA]` / `[CALCULATED/SIMULATED RESULT]` | `02`, `03`, `04`, `05` |
| Usable Pool Drawdown / Balance Tank / Gross Head | **Not public** — modeled parametrically within verified 1.2 m depth (e.g., amenity drawdown $\Delta h$ analyzed strictly in `02_baseline_and_phs/`, nominal static head ~40 m to B2/B3 sump) | `[ENGINEERING ASSUMPTION]` | `02`, `03`, `04`, `05` |
| Net Usable Rooftop PV Area (Base) | **~1,600 m²** (range 1,400–1,800 m² → **~240 kWp** realistic base cap; up to ~400–450 kWp extended canopy sensitivity) | `[ENGINEERING ASSUMPTION]` | `03`, `04`, `05` |
| Distribution Utility / Regulator | **NDMC / DERC** (Non-Domestic HT, 11 kV supply) | `[VERIFIED SITE DATA]` | `02`, `03`, `04` |

---

## 8. Verified Site Data Sources

1. **The Leela Palaces, Hotels and Resorts — Official Property Portal:** *The Leela Palace New Delhi (Rooms, Suites, Dining, Venues, Rooftop Swimming Pool & Wellness)*, Africa Avenue, Diplomatic Enclave, Chanakyapuri, New Delhi 110023. Available: `https://www.theleela.com/the-leela-palace-new-delhi` (verified coordinates, 254 rooms/suites, 11th-floor 25 m × 9 m × 1.2 m temperature-controlled rooftop infinity pool, Grand Ballroom 4,214 sq. ft., Royal Ballroom 1,147 sq. ft., signature restaurants, EDGE Advanced certification).
2. **Smallwood, Reynolds, Stewart, Stewart (Project Architects):** *The Leela Palace Kempinski / The Leela Palace New Delhi Project Profile*. Available: `https://www.smallwood-us.com/` (verified 3-acre plot, ~42,300 m² total development, ~24,810 m² hotel block, ~17,490 m² 3-level basement parking for 540+ cars, 1,000 m² function lawn, >5,400 sq. ft. ESPA spa, Lutyens' architectural design).
3. **Ministry of Environment, Forest and Climate Change (MoEF&CC) / SEIAA Delhi:** *Environmental Clearance Portal Records — The Leela Palace Hotel, Diplomatic Enclave, Chanakyapuri / Netaji Nagar, New Delhi*. Available: `https://environmentclearance.nic.in/` (verified 12,140 m² plot area, 40,682.61 m² initial approved built-up area, 62,985.83 m² expansion filing).
4. **Indian Green Building Council (IGBC) / USGBC & IFC EDGE Announcements:** *LEED Platinum Certification (June 2012)* and *EDGE Advanced Certification for The Leela Palace New Delhi*. Available: `https://www.theleela.com/sustainability` (verified green building certifications and >41% EDGE energy efficiency benchmark).
5. **New Delhi Municipal Council (NDMC) & Delhi Electricity Regulatory Commission (DERC):** *Deemed Distribution Licensee Jurisdiction for Chanakyapuri / Lutyens' Delhi*. Available: `https://www.ndmc.gov.in/` and `https://www.derc.gov.in/`.
