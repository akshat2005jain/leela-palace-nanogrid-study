# Microsoft Visio & Lucidchart Step-by-Step Build and Import Specification

**Project:** *Swimming Pool as Pumped Hydro Storage: Techno-Economic Optimization, Hierarchical Power Management, and Islanding Detection of a PV/Wind/Battery/Pool-PHS Nanogrid for Sustainable Hotel Electrification*  
**Site:** The Leela Palace, New Delhi (`28.5801° N, 77.1894° E`, `254` keys, `1,572 m²` roof, `25 × 9 × 1.2 m` 11th-floor rooftop pool)  
**Purpose:** Provides (1) zero-effort native `.drawio` direct import instructions for **draw.io / diagrams.net**, **Lucidchart**, and **Microsoft Visio**, and (2) a complete manual node-by-node, stencil-by-stencil, and connector-by-connector engineering build specification synchronized 100% to [`04_simulink_control_ems/init_nanogrid_params.m`](../../04_simulink_control_ems/init_nanogrid_params.m) and [`08_matlab_nanogrid_suite/README.md`](../../08_matlab_nanogrid_suite/README.md).

---

## 1. Companion Vector, Raster & Editable Files

| # | Diagram Title | Editable Native XML (`.drawio`) | Vector Master (`.svg`) | Publication Raster (300-DPI `.png`, `3600 × 2240 px`) |
| :-: | :--- | :--- | :--- | :--- |
| **1** | High-Rise Commercial Building Single-Line Diagram (SLD) | [`01_single_line_diagram_sld.drawio`](01_single_line_diagram_sld.drawio) | [`01_single_line_diagram_sld.svg`](01_single_line_diagram_sld.svg) | [`01_single_line_diagram_sld.png`](01_single_line_diagram_sld.png) |
| **2** | System Architecture (Power Flow vs. Control/Signal Lines) | [`02_system_architecture_power_control.drawio`](02_system_architecture_power_control.drawio) | [`02_system_architecture_power_control.svg`](02_system_architecture_power_control.svg) | [`02_system_architecture_power_control.png`](02_system_architecture_power_control.png) |
| **3** | End-to-End 6-Stage Project Workflow Pipeline | [`03_project_workflow_pipeline.drawio`](03_project_workflow_pipeline.drawio) | [`03_project_workflow_pipeline.svg`](03_project_workflow_pipeline.svg) | [`03_project_workflow_pipeline.png`](03_project_workflow_pipeline.png) |

---

## 2. Direct One-Click Import Instructions (`.drawio` → draw.io, Lucidchart & Microsoft Visio)

All three `.drawio` files conform strictly to the `diagrams.net` `<mxfile><diagram><mxGraphModel><root>...</root></mxGraphModel></diagram></mxfile>` schema (validated via Python `xml.etree.ElementTree`, zero broken cell references).

### 2.1 Opening & Editing in draw.io / diagrams.net (Free, Recommended)
1. Go to `https://app.diagrams.net/` (or open the desktop **draw.io** app).
2. Choose **File → Open from → Device...** and select any `.drawio` file above.
3. Every busbar, converter, transformer, load bus, controller, and connector is an independent editable vector object with preserved port bindings, colors, line weights, and HTML-formatted engineering ratings.
4. To export directly to **Microsoft Visio (`.vsdx`)**: select **File → Export as → VSDX (beta)...** (uses the official draw.io VSDX exporter, preserving shapes, text, and orthogonal routing).

### 2.2 Importing Directly into Lucidchart
1. Log in to **Lucidchart** (`https://lucid.app/`).
2. Click **+ New → Lucidchart → Import Diagram → draw.io (`.drawio` / `.xml`)**.
3. Upload `01_single_line_diagram_sld.drawio`, `02_system_architecture_power_control.drawio`, or `03_project_workflow_pipeline.drawio`.
4. Lucidchart natively parses `<mxGraphModel>` vertices, HTML labels, fill/stroke hex colors, dashed line styles, and orthogonal waypoints into editable Lucidchart shapes.
5. Enable the **Circuit & Logic / Electrical Engineering** shape library (*Shapes → + Shape Library → Electrical*) if replacing generic converter boxes with IEC/IEEE graphical symbols.

### 2.3 Importing into Microsoft Visio (Desktop / Plan 2)
- **Path A (Fastest — via draw.io VSDX Export):** Open `.drawio` in `app.diagrams.net` → **File → Export as → VSDX** → open the resulting `.vsdx` natively in Microsoft Visio (`Page Setup`: Landscape, `12.0 in × 7.47 in` or A3 Landscape, scale `1:1`).
- **Path B (Native SVG Import for Publication Plates):** In Microsoft Visio → **Insert → Pictures → select `.svg`** → right-click → **Group → Ungroup** to convert SVG paths and labels directly into editable Visio vector shapes.
- **Path C (Manual Rebuild using Visio Stencils):** Use the complete stencil, color, node, and port-to-port connector tables in Sections 3–6 below.

---

## 3. Global Visual Standards, Color Palette & Line-Style Specification

Use these exact hex codes, stroke weights, and line patterns across Visio and Lucidchart so all three figures maintain consistent *IEEE Transactions* / *Applied Energy* styling:

| Flow / Signal Category | Hex Color | Stroke Weight | Line Pattern | Arrowhead Style | Applicable Diagrams |
| :--- | :---: | :---: | :--- | :--- | :--- |
| **11 kV HT Utility AC Feeder** | `#991B1B` | `2.5–3.0 pt` (`3.2–4.0 px`) | Solid | Bidirectional / Filled Classic | Diagrams 1, 2 |
| **415 V / 50 Hz LV AC Bus & Feeders** | `#0F2942` | `2.5–3.0 pt` (`3.2–4.0 px`) | Solid | Bidirectional / Filled Classic | Diagrams 1, 2 |
| **750 V Common DC Bus & DC Branches** | `#D97706` (Bus `#B45309`) | `2.5–3.2 pt` (`3.4–4.2 px`) | Solid | Bidirectional (BESS/VSC), Unidirectional (PV/Wind) | Diagrams 1, 2 |
| **Hydraulic Penstock Flow (`DN150`, `20 L/s`, `40 m`)** | `#0284C7` | `2.8–3.2 pt` (`3.6–4.2 px`) | Solid | Bidirectional (Pump / PAT) | Diagrams 1, 2 |
| **EMS / DSP Control & Protection Trips (`1 ms / 100 µs`)** | `#7C3AED` | `1.5–1.7 pt` (`1.8–2.2 px`) | Dashed (`6,3` or `6,4`) | Open / Classic Target | Diagrams 1, 2, 3 |
| **CT/PT Telemetry, Sensors & Status Feedback** | `#0D9488` | `1.5–1.7 pt` (`1.8–2.2 px`) | Short-Dashed (`4,3`) | Open / Classic Target | Diagrams 1, 2 |
| **Forward Workflow Handoff** | `#0F2942` | `2.7 pt` (`3.6 px`) | Solid | Filled Classic | Diagram 3 |
| **Feedback Loop B (LCA/MC Risk → Optimization)** | `#D97706` | `1.8 pt` (`2.3 px`) | Dashed (`6,4`) | Filled Classic | Diagram 3 |
| **Feedback Loop C (Automated QA / SHA-256 Gate)** | `#059669` | `1.8 pt` (`2.4 px`) | Dashed (`6,4`) | Filled Classic | Diagram 3 |

- **Canvas Size:** `1800 × 1120 px` (`12.0 in × 7.47 in` at `150/300 DPI`, Landscape, Grid `10 px`).
- **Typography:** Sans-serif headings (`Inter` / `Helvetica Neue` / `Arial`, `11–20 pt` bold); Monospace technical ratings (`SF Mono` / `Consolas`, `9.5–11.5 pt`).

---

## 4. Diagram 1 Build Specification — High-Rise Commercial Building Single-Line Diagram (SLD)

### 4.1 Node Inventory & Exact Visio / Lucidchart Stencils (`01_single_line_diagram_sld`)

| Node ID | Component Label & Verified Ratings | Visio Stencil / Shape (`EE_Power` / `Basic Electrical`) | Lucidchart Shape (`Electrical`) | Canvas Position `(x, y, w, h)` |
| :--- | :--- | :--- | :--- | :--- |
| `ndmc_ht` | **NDMC 11 kV / 50 Hz HT Incoming Feeder** — 3-Ph 3-W, `1,200 kVA` CD, ToD `₹9.09 / ₹11.36 / ₹13.63 / kWh` | *Alternating Current Source* (`AC Source`) | *AC Voltage Source* | `(38, 100, 224, 84)` |
| `ht_meter` | **HT Metering CT/PT** — PT `11 kV / 110 V`, CT `100 / 5 A` (`Cl 0.2s`), Bi-Dir ToD kVAh Meter | *Current Transformer* + *Potential Transformer* + *Meter* | *Instrument Transformer (CT/PT)* | `(300, 100, 184, 84)` |
| `ht_vcb` | **HT VCB (`52-HT`)** — `12 kV / 630 A / 25 kA`, Relay `50/51/50N/51N` | *Circuit Breaker (IEC/IEEE)* | *Circuit Breaker* | `(520, 100, 166, 84)` |
| `tx_n1` | **Step-Down Distribution Transformers `T1 & T2`** — **`11 kV / 415 V`, `2 × 1,250 kVA` (N+1), Vector Group `Dyn11`, `%Z = 6.0%`, Solidly Grounded Neutral (`YN`), Dry-Type** | *Two-Winding Transformer (Delta-Wye Grounded)* + *Earth Ground* | *Transformer (2-Winding)* + *Ground* | `(722, 96, 376, 92)` |
| `sts_pcc` | **STS / Motorized PCC Intertie Breaker (`CB-PCC`)** — Static Transfer Switch + `2,500 A` 4P ACB (`ANSI 52`) | *Static Transfer Switch* / *Circuit Breaker* | *Breaker / Transfer Switch* | `(688, 218, 344, 74)` |
| `relay_1547` | **IEEE 1547-2018 Anti-Islanding & Active Synchronizer** — `ROCOF` (`2.20/0.60 Hz/s`, `60 ms`) + `Phase-Shift` (`\|Δθ\| ≥ 5°` / SFS) + `ΔVUI` (`≥ 1.00%`) + `0.85 pu` LVRT Blocker (`<2.0 s` clear); Sync (`ANSI 25`): `0.05 Hz / 2% / 5°` (`300 s` IEEE / `60 s` CEA) | *Protective Relay Function Block* (`81R/47/78/25`) | *Control / Relay Container* | `(1136, 96, 628, 196)` |
| `bus_415` | **Main `415 V / 50 Hz` PCC & Nanogrid AC Bus** — 3-Ph 4-W, Agg. DER `438.7 kVA` (`0–500 kVA` IEEE 1547) | *Busbar (Thick Horizontal Line / Bar)* | *Bus Bar* | `(36, 318, 1728, 26)` |
| `phs_vfd` | **`15 kVA` 4-Quadrant Regenerative AFE VFD (`CB-PHS 63 A`)** — `η_vfd = 96%`, `15 s` Soft Ramp (`99.67%` water-hammer cut), `06:00–21:59 IST` lockout | *AC-AC Variable Frequency Drive* (`~ / ~`) | *Converter / VFD* | `(54, 396, 504, 68)` |
| `phs_mach` | **Centrifugal Pump (`11.33 kW`, `η_p=80%`, `η_m=92%`) + Reversible PAT Generator (`4.97 kW`, `η_t=74%`, `η_g=91%`, `43.90%` RTE)** | *Centrifugal Pump* + *Hydro Generator* (`M/G`) | *Motor / Generator* | `(54, 480, 504, 72)` |
| `phs_pool` | **Upper Reservoir: Rooftop Swimming Pool** — `25 × 9 × 1.2 m` (`270 m³` static), **`90 m³` usable** (`Δh = 0.40 m`), `6.22 kWh/cycle` | *Open Tank / Reservoir* (*Process Eng.*) | *Reservoir / Container* | `(54, 574, 246, 86)` |
| `phs_sump` | **Lower Reservoir: B3 Basement Sump** — `120 m³` enclosed (`60 m²`), `DN150` SS 316L (`L = 55 m`, `H = 40 m`, `f_D = 0.01687`, `h_loss = 0.7955 m`) | *Closed Storage Tank* (*Process Eng.*) | *Tank / Container* | `(314, 574, 244, 86)` |
| `lcl_filter` | **Damped LCL Harmonic Filter (`CB-VSC 800 A`)** — `L1 = 99.7 µH`, `Cf = 274.9 µF` (Y), `Rd = 0.107 Ω`, `L2 = 39.9 µH`, `f_res = 1,798.8 Hz`, `TRD = 1.13%`, `THD_v = 0.82%` | *Inductor* (`×2`) + *Capacitor* + *Resistor* + *Ground* | *LCL Schematic / Block* | `(606, 396, 504, 110)` |
| `vsc_425` | **`425 kVA` Bidirectional Interlinking VSC** — `415 V AC ↔ 750 V DC`, `f_sw = 10 kHz`, `η = 97%`, GFL (`PQ`) ↔ Bumpless GFM (`V/f` Droop), DDSRF-PLL | *Bi-Directional AC/DC Converter* (`~ / =`) | *Inverter / Rectifier* | `(606, 530, 504, 118)` |
| `bus_a` | **Bus A: Tier-1 Critical Loads (`185 kW`)** — `CB-CRIT (400 A)`, Life-Safety, BMS, IT, Chiller Controls, Fire Pumps, Cold Storage (`1.54 h` DS3 autonomy) | *Load Feeder Arrow / Switchboard Block* | *Protected Load Panel* | `(1140, 396, 296, 196)` |
| `bus_b` | **Bus B: Non-Critical Loads (`935 kW` Peak / `521 kW` Avg)** — Motorized `CB-SHED (1,600 A)`, Central Chillers, Banquet HVAC, Laundry, Spa (shed `≤ 60 ms` in `M11`) | *Motorized Breaker* + *Load Feeder Block* | *Sheddable Load Panel* | `(1456, 396, 308, 196)` |
| `dc_cap` | **DC-Link Capacitor Bank (`C_dc = 16 mF`)** — `±3%` Reg `727.5–772.5 V`, Droop `700–800 V` | *Capacitor (Polarized / Bank)* | *Capacitor* | `(1140, 608, 296, 58)` |
| `dc_chop` | **Dynamic Braking Chopper (`815 V` Activation)** — HW Trip `660 V` UV / `830 V` OV + DC SPD & GFDI | *Resistor + IGBT Switch* | *Braking Chopper Block* | `(1456, 608, 308, 58)` |
| `bus_750` | **`750 V` Common DC Bus** — `C_dc = 16 mF`, Braking Chopper `815 V` | *DC Busbar (Thick Amber Bar)* | *DC Bus Bar* | `(36, 684, 1728, 26)` |
| `pv_boost` | **`208.7 kW` DC-DC Boost Converter (PV)** — `10 kHz`, `L_pv = 0.380 mH`, `C_in = 315.5 µF`, `η = 98.3%`, IncCond MPPT + `M11` OVC | *DC-DC Converter* (`= / =`) | *DC-DC Boost Converter* | `(46, 754, 528, 94)` |
| `pv_arr` | **`240.13 kWp` Rooftop Solar PV Array** — `414 × 580 Wp` Jinko TOPCon (`9S × 46P`), `V_mp = 390.15 V`, `I_mp = 615.48 A`, `348.20 MWh/yr` | *Photovoltaic Solar Array* | *Solar Panel / PV* | `(46, 872, 528, 140)` |
| `wt_rect` | **Active Rectifier + DC-DC Boost MPPT (Wind)** — `K_opt = 1.1979`, `2.7 / 2.3 m/s` hysteresis, `15 kW` gust clamp, `η = 94%` | *AC-DC Rectifier / Converter* (`~ / =`) | *Rectifier + Boost* | `(626, 754, 548, 94)` |
| `wt_pmsg` | **`15.0 kW` Urban Wind VAWT + `d-q` PMSG** — `3 × 5 kW` Aeolos-V (`42 m` hub), `8p`, `ψ_f = 0.38 Wb`, `0.75×` derate, `8.69 MWh/yr` | *Wind Turbine* + *Synchronous Generator* (`G`) | *Wind Generator* | `(626, 872, 548, 140)` |
| `bess_pcs` | **`200 kW` Bidirectional Buck-Boost DC-DC PCS** — `10 kHz`, `L_b = 0.347 mH`, `η = 97%`, Dual-Loop PI (`V_dc` / `I_bat`) | *Bi-Directional DC-DC Converter* (`= ↔ =`) | *Bidirectional DC-DC* | `(1226, 754, 528, 94)` |
| `bess_rack` | **`400 kWh / 200 kW` LiFePO4 BESS** — `512 V` (`160S`, `781.25 Ah`), `15–90%` SOC, `92%` DC / `86.56%` AC RTE, `13.70 yr` Fresh Life | *Battery Bank / Multi-Cell Stack* | *Battery Storage* | `(1226, 872, 528, 140)` |

### 4.2 Port-to-Port Connector Table (Diagram 1)

| Edge ID | Source Node (Port) | Target Node (Port) | Direction | Line Style & Color | Label |
| :--- | :--- | :--- | :---: | :--- | :--- |
| `e1–e3` | `ndmc_ht` (E) → `ht_meter` (W/E) → `ht_vcb` (W/E) | `tx_n1` (W) | `→` | Solid `3 pt` `#991B1B` | `11 kV / 50 Hz HT` |
| `e4–e5` | `tx_n1` (S) → `sts_pcc` (N/S) | `bus_415` (N, center) | `↔` | Solid `3.2 pt` `#0F2942` | `415 V LV Incomer` |
| `e6 / e7` | `sts_pcc` (E) | `relay_1547` (W) | `→` / `←` | Dashed `1.8 pt` `#0D9488` / `#7C3AED` | `V_pcc, f, VUI` / `Trip & Sync` |
| `e8` | `relay_1547` (S-E) | `bus_b` (`CB-SHED`, N) | `→` | Dashed `1.8 pt` `#7C3AED` | `M11 Shed Trip ≤ 60 ms` |
| `e9–e10` | `bus_415` (S-W) → `phs_vfd` (N/S) | `phs_mach` (N) | `↔` | Solid `2.8 pt` `#0F2942` | `CB-PHS (63 A)` |
| `e11–e12` | `phs_mach` (S-W / S-E) | `phs_pool` (N) & `phs_sump` (N) | `↔` | Solid `3.4 pt` `#0284C7` | `DN150 SS 316L (20 L/s, H=40 m)` |
| `e13–e14` | `bus_415` (S, center) → `lcl_filter` (N/S) | `vsc_425` (N) | `↔` | Solid `3.2 pt` `#0F2942` | `CB-VSC (800 A)` |
| `e15` | `vsc_425` (S) | `bus_750` (N, center) | `↔` | Solid `3.5 pt` `#D97706` | `750 V Common DC` |
| `e16–e17` | `bus_415` (S-E) | `bus_a` (N) & `bus_b` (N) | `→` | Solid `3.0 pt` `#0F2942` | `CB-CRIT (400 A)` / `CB-SHED (1,600 A)` |
| `e18–e19` | `dc_cap` (S) & `dc_chop` (S) | `bus_750` (N-E) | `—` | Solid `2.5 pt` `#D97706` | Shunt DC-Link Tap |
| `e20–e21` | `pv_arr` (N) → `pv_boost` (S/N) | `bus_750` (S-W) | `→` | Solid `3.2 pt` `#D97706` | `DC-CB + aR/gPV Fuse (800 A)` |
| `e22–e23` | `wt_pmsg` (N) → `wt_rect` (S/N) | `bus_750` (S, center) | `→` | Solid `3.0 pt` `#0D9488` / `#D97706` | `3-Ph AC` / `DC-CB (40 A)` |
| `e24–e25` | `bess_rack` (N) → `bess_pcs` (S/N) | `bus_750` (S-E) | `↔` | Solid `3.2 pt` `#D97706` | `DC-CB + Pyro-Fuse + Pre-Chg` |

---

## 5. Diagram 2 Build Specification — Power Flow vs. Control/Signal Architecture

### 5.1 Layered Architectural Swimlanes (`02_system_architecture_power_control`)

Organize Visio / Lucidchart into **two master horizontal planes** with **five domain containers**:
1. **Upper Cyber-Physical Control & Protection Plane (`y = 90–444`):**
   - **Row 1 (Supervisory & Protection Tier):** `ext_in` (Meteorology, ToD Tariff, Guest Lockout Clock) → `ems_l2` (**Layer 2: 12-Mode Hierarchical EMS, `T_s = 1 ms`**) ↔ `prot_l3` (**Layer 3: Multi-Rate Islanding `ROCOF + Phase-Shift + ΔVUI + 0.85 pu LVRT` & ANSI 25 Synchronizer, `T_s = 100 µs`**).
   - **Dual Horizontal Control/Telemetry Signal Bus (`y = 282 / 296`):** Upper dashed purple rail (`Supervisory Command Bus, 1 ms`) + Lower short-dashed teal rail (`Telemetry & Sensor Bus, 100 µs`).
   - **Row 2 (Layer 1 Local Fast Digital Controllers, `T_s = 100 µs` DSP):** Five horizontally aligned controller blocks (`c1_pv`, `c2_wt`, `c3_bess`, `c4_vsc`, `c5_phs`) linking upward to the Dual Signal Bus and downward to their respective power converters.
2. **Lower Physical Power & Hydraulic Plant (`y = 468–1012`, Left-to-Right Energy Flow):**
   - **Left Domain (`x = 28–748`, Amber):** Stacked `pv_src → pv_conv`, `wt_src → wt_conv`, `bess_src ↔ bess_conv` all feeding vertical **`750 V Common DC Bus`** (`dc_bus`, with `C_dc = 16 mF` and `815 V` braking chopper at bottom).
   - **Center Interlinking Bridge (`x = 762–1012`):** **`425 kVA Interlinking VSC`** (`vsc`) ↔ **`Damped LCL Filter`** (`lcl`, `f_res = 1,798.8 Hz`) bridging vertical `750 V DC Bus` to vertical `415 V AC Bus`.
   - **Right Domain (`x = 1026–1772`, Navy AC + Cyan Hydraulic):** Vertical **`415 V / 50 Hz PCC AC Bus`** (`ac_bus`) feeding three stacked AC branches:
     1. Utility Intertie: `sts` ↔ `tx` (`2×1,250 kVA Dyn11`) ↔ `grid` (`11 kV NDMC`).
     2. Split Load Buses: `bus_a` (`185 kW` Critical) & `bus_b` (`935 kW` Peak, `CB-SHED` in `M11`).
     3. Pool-PHS Loop: `phs_vfd` (`15 kVA`) ↔ `phs_unit` (`11.33 kW` Pump / `4.97 kW` PAT) ↔ **Thick Cyan Hydraulic Loop (`20 L/s, H = 40 m, DN150`)** ↔ `pool_up` (`90 m³`, `6.22 kWh`) & `sump_lo` (`120 m³`).

### 5.2 Power-vs-Control Routing Rule for Visio/Lucidchart
- Keep **all physical power/hydraulic lines horizontal/vertical on thick `3.2–4.2 px` solid strokes** (`#0F2942` AC, `#D97706` DC, `#0284C7` Hydraulic).
- Route **all control (`#7C3AED`, dashed) and telemetry (`#0D9488`, short-dashed) signals** along dedicated vertical gutters between containers so zero signal lines obscure component text.

---

## 6. Diagram 3 Build Specification — End-to-End 6-Stage Project Workflow Pipeline

### 6.1 Six Structured Stage Cards (`03_project_workflow_pipeline`)

Use Visio **Flowchart → Process / Subprocess Container** or Lucidchart **Swimlane / Structured Card** (`524 × 372 px` each, arranged in a `2 rows × 3 columns` grid with 3 internal horizontal sub-bands: *Inputs*, *Equations / Tools / Solvers*, and *Verified Outputs*):

| Stage | Card ID | Grid Slot `(x, y)` | Header Color | Forward Output Handoff | Closed-Loop Feedback Connections |
| :---: | :--- | :---: | :---: | :--- | :--- |
| **Stage 1** | `st1` | Row 1, Col 1 `(38, 98)` | `#1E3A8A` | `8,760 h` Profiles → `st2` | Locked baseline anchor (`6,184.56 MWh/yr`) |
| **Stage 2** | `st2` | Row 1, Col 2 `(638, 98)` | `#0369A1` | PHS/TES Hydraulics → `st3` | Case 1–3 (`6.22 / 1.48 / 40.96 kWh`) vs. CW-TES (`209.30 kWh_el`) |
| **Stage 3** | `st3` | Row 1, Col 3 `(1238, 98)` | `#B45309` | DS1–DS3 & Track B (`>50%` RF) → `st4` (via S-bus `y=496`) | Receives **Feedback A** (from `st4`) & **Feedback B** (from `st5`) |
| **Stage 4** | `st4` | Row 2, Col 1 `(38, 582)` | `#5B21B6` | Validated Dynamics → `st5` | Sends **Feedback A** (`y=532`, purple dashed: `V_dc / THD / Islanding` bounds → `st3`) |
| **Stage 5** | `st5` | Row 2, Col 2 `(638, 582)` | `#0F766E` | LCA + MC Evidence → `st6` | Sends **Feedback B** (`y=560`, amber dashed: LCA + `S01–S17` + `2,000×3` MC → `st3`) |
| **Stage 6** | `st6` | Row 2, Col 3 `(1238, 582)` | `#065F46` | Final Sign-Off Package (`09_`) | Sends **Feedback C** (`y=996`, emerald dashed: `21/21` Octave + `52/52` SHA-256 Gate → `st4`, `st5`) |

### 6.2 Zero-Crossing Routing Coordinates (Middle & Bottom Lanes)
To preserve zero line-crossings when editing in Visio or Lucidchart, pin the orthogonal waypoints of the three middle-lane connectors to distinct Y-tracks:
- **Forward S-Transfer (`st3` → `st4`):** Exit `st3` bottom at `x = 1350`, horizontal at `y = 496`, enter `st4` top at `x = 210`.
- **Feedback A (`st4` → `st3`):** Exit `st4` top at `x = 420`, horizontal at `y = 532`, enter `st3` bottom at `x = 1500`.
- **Feedback B (`st5` → `st3`):** Exit `st5` top at `x = 900`, horizontal at `y = 560`, enter `st3` bottom at `x = 1650`.
- **Feedback C (`st6` → `st4` & `st5`):** Exit `st6` bottom at `x = 1500`, horizontal at `y = 996`, branch upward into `st5` (`x = 900`) and `st4` (`x = 300`).
