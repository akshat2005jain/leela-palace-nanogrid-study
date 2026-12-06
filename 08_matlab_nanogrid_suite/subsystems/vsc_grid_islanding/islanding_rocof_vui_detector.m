function [det] = islanding_rocof_vui_detector(sim_input, params, opts)
% ISLANDING_ROCOF_VUI_DETECTOR Hybrid Passive ROCOF + Adaptive dVUI Islanding
% Detection Relay with LVRT Fault Blocking & Optional Active SFS Backup.
%
% Implements Phase 3 Report Section 7 (Eqs. 44-50, Algorithm 7.6):
%   1. Pure .m 2nd-order Butterworth anti-aliasing LPF (fc=1 kHz, fs=10 kHz)
%      via exact bilinear transform biquad (zero Signal Processing Toolbox).
%   2. DDSRF-PLL instantaneous frequency tracking f_inst(t) & angle theta(t)
%      plus 1-cycle (20 ms) frequency smoothing for transient-immune ROCOF.
%   3. Frequency-adaptive 1-cycle DFT + Fortescue symmetrical component
%      extractor (V0, V1, V2, V1_pu, VUI_pct = 100 * |V2| / |V1|) with zero
%      off-nominal frequency spectral leakage during bulk-grid ROCOF ramps.
%   4. Dual sliding-window ROCOF: 60 ms fast transient slope (ROCOF_fast) and
%      100 ms IEEE 1547 Clause 6.5.2.5 ride-through window (ROCOF_rt).
%   5. Adaptive 1.0 s moving-average VUI_ref with 40 ms pre-event freeze
%      (Td = 0.040 s) computing relative step shift dVUI(t).
%   6. LVRT external asymmetric fault-blocking interlock (V1 < 0.85 pu +
%      50 ms post-clearing holdover) preserving IEEE 1547 LVRT immunity.
%   7. Coordinated 3-Tier Decision Logic with 80 ms persistence confirmation:
%        - Tier 1: |ROCOF_rt| > 2.20 Hz/s (Cat II) or > 3.20 Hz/s (Cat III)
%        - Tier 2: |ROCOF_fast| >= 0.60 Hz/s AND (dVUI >= 1.00% OR VUI >= 2.50%)
%        - Tier 3: IEEE 1547 / CEA UV/OV/UF/OF timers + Passive Alert flag
%          (|ROCOF_fast| >= 0.30 Hz/s OR dVUI >= 1.00%) arming active SFS backup.
%
% Usage:
%   det = islanding_rocof_vui_detector();                      % Built-in IS-03 test
%   det = islanding_rocof_vui_detector(sim_input, params, opts);
%
% Inputs:
%   sim_input : Struct with fields:
%                 .t          (N x 1) time vector [s]
%                 .v_abc      (N x 3) 3-phase PCC instantaneous voltage [V]
%                 .t_event_s  (double, optional, default 0.50 s) disturbance onset
%               If omitted or empty, synthesizes Scenario IS-03 (+12% dP, +5% dQ,
%               7% unbalanced hotel load islanding at t=0.50 s).
%   params    : Struct from extend_nanogrid_params() (auto-loaded if empty).
%   opts      : Optional struct:
%                 .ieee_cat          (2 | 3, default 2) IEEE 1547 ROCOF RT category
%                 .enable_sfs_backup (logical, default false) Active SFS trip reporting
%                 .pll_decim         (int, default 4 when fs>=8kHz) DDSRF-PLL rate divider
%
% Outputs:
%   det : Struct with filtered signals, f_est_Hz, ROCOF_fast_Hz_s, ROCOF_rt_Hz_s,
%         V1_pu, VUI_pct, VUI_ref_pct, dVUI_pct, fault_block, tier1_trip,
%         tier2_trip, tier3_backup_trip, passive_alert, trip_latched,
%         trip_time_s, detection_time_ms, trip_source, decision, and peaks.
%
% Compatible with MATLAB R2022b+ and GNU Octave 10.3.0 (pure .m code).

    if nargin < 2 || isempty(params)
        params = extend_nanogrid_params([], true);
    end
    if nargin < 3 || isempty(opts)
        opts = struct();
    end

    ieee_cat          = get_opt(opts, 'ieee_cat', 2);
    enable_sfs_backup = get_opt(opts, 'enable_sfs_backup', false);
    sfs_active_flag   = get_opt(opts, 'sfs_active_triggered', false);

    % Extract locked islanding relay settings
    f_nom         = params.grid.f_nom;                   % 50.0 Hz
    V_ph_pk       = params.grid.V_ph_peak;               % 338.85 V
    fc_lpf        = params.islanding.fc_lpf_Hz;          % 1000.0 Hz
    T_rocof_fast  = params.islanding.T_rocof_win_s;      % 0.060 s
    T_rocof_rt    = params.islanding.T_rt_avg_s;         % 0.100 s
    ROCOF_T2      = params.islanding.ROCOF_tier2;        % 0.60 Hz/s
    dVUI_T2       = params.islanding.dVUI_tier2_pct;     % 1.00 %
    VUI_abs       = params.islanding.VUI_abs_pct;        % 2.50 %
    T_vui_avg     = params.islanding.T_vui_baseline_s;   % 1.00 s
    T_vui_freeze  = params.islanding.T_vui_freeze_s;     % 0.040 s
    V1_blk_pu     = params.islanding.V1_fault_block_pu;  % 0.85 pu
    T_confirm     = params.islanding.T_confirm_s;        % 0.080 s
    ROCOF_alert   = params.islanding.ROCOF_alert_Hz_s;   % 0.30 Hz/s
    OV2_pu        = params.islanding.OV2_pu;             % 1.20 pu
    OV2_t         = params.islanding.OV2_t_s;            % 0.16 s
    OV1_pu        = params.islanding.OV1_pu;             % 1.10 pu
    OV1_t         = params.islanding.OV1_t_s;            % 2.00 s
    OF_Hz         = params.islanding.OF_CEA_Hz;          % 52.0 Hz
    UF_Hz         = params.islanding.UF_CEA_Hz;          % 47.5 Hz

    if ieee_cat == 3
        ROCOF_T1 = params.islanding.ROCOF_tier1_cat3;    % 3.20 Hz/s
        UV1_pu   = params.islanding.UV1_pu;              % 0.88 pu
        UV1_t    = params.islanding.UV1_cat3_t_s;        % 21.0 s
        UV2_pu   = params.islanding.UV2_pu;              % 0.50 pu
        UV2_t    = params.islanding.UV2_cat3_t_s;        % 2.00 s
    else
        ROCOF_T1 = params.islanding.ROCOF_tier1_cat2;    % 2.20 Hz/s
        UV1_pu   = params.islanding.UV1_cat2_pu;         % 0.70 pu
        UV1_t    = params.islanding.UV1_cat2_t_s;        % 10.0 s
        UV2_pu   = params.islanding.UV2_cat2_pu;         % 0.45 pu
        UV2_t    = params.islanding.UV2_cat2_t_s;        % 0.16 s
    end

    % Default built-in IS-03 test waveform if sim_input omitted/empty
    if nargin < 1 || isempty(sim_input)
        fs_def    = params.islanding.fs_Hz;
        t_event_s = 0.50;
        t         = (0:(1.0/fs_def):1.20)';
        tau       = max(0.0, t - t_event_s);
        active    = double(t >= t_event_s);
        f_sig     = f_nom - active .* (1.50 * tau .* exp(-max(0.0, tau - 0.25) / 1.50));
        v1_sig    = 1.0 - active .* (0.05 * (1.0 - exp(-tau / 0.02)));
        vui_sig   = params.islanding.VUI_baseline_amb_pct + active .* (2.60 * (1.0 - exp(-tau / 0.015)));
        th_sig    = cumtrapz(t, 2.0 * pi * f_sig);
        vp        = V_ph_pk * v1_sig;
        vn        = vp .* (vui_sig / 100.0);
        v_abc     = [ ...
            vp .* cos(th_sig)              + vn .* cos(th_sig + 0.4), ...
            vp .* cos(th_sig - 2.0*pi/3.0) + vn .* cos(th_sig + 0.4 + 2.0*pi/3.0), ...
            vp .* cos(th_sig + 2.0*pi/3.0) + vn .* cos(th_sig + 0.4 - 2.0*pi/3.0) ...
        ];
        sim_input = struct('t', t, 'v_abc', v_abc, 't_event_s', t_event_s);
    end

    t         = sim_input.t(:);
    v_abc     = sim_input.v_abc;
    t_event_s = get_opt(sim_input, 't_event_s', 0.50);
    if size(v_abc, 2) ~= 3 && size(v_abc, 1) == 3
        v_abc = v_abc';
    end
    N     = length(t);
    Ts    = (t(end) - t(1)) / max(N - 1, 1);
    fs_Hz = 1.0 / Ts;
    N_cyc = max(4, round(fs_Hz / f_nom));

    % ---------------------------------------------------------------------
    % Stage 1: Pure .m 2nd-Order Butterworth Anti-Aliasing LPF (Bilinear)
    % ---------------------------------------------------------------------
    K_b    = tan(pi * min(fc_lpf, 0.45 * fs_Hz) / fs_Hz);
    norm_d = 1.0 + sqrt(2.0) * K_b + K_b * K_b;
    b_lpf  = [K_b * K_b, 2.0 * K_b * K_b, K_b * K_b] / norm_d;
    a_lpf  = [1.0, 2.0 * (K_b * K_b - 1.0) / norm_d, (1.0 - sqrt(2.0) * K_b + K_b * K_b) / norm_d];

    % Prepend 1-cycle periodic prefix to eliminate filter startup transient
    n_pre   = min(N_cyc, N);
    v_abc_f = zeros(N, 3);
    for p = 1:3
        x_ext = [v_abc(1:n_pre, p); v_abc(:, p)];
        y_ext = filter(b_lpf, a_lpf, x_ext);
        v_abc_f(:, p) = y_ext((n_pre + 1):end);
    end

    % ---------------------------------------------------------------------
    % Stage 2: DDSRF-PLL Frequency & Angle Tracking (Post-LPF Decimation Safe)
    % ---------------------------------------------------------------------
    if fs_Hz >= 8000.0
        def_dec = 4; % 2.5 kHz DSP PLL rate (>50x fundamental, >2.5x LPF fc)
    else
        def_dec = 1;
    end
    pll_dec = get_opt(opts, 'pll_decim', def_dec);
    if pll_dec > 1 && N > 40
        idx_d = 1:pll_dec:N;
        if idx_d(end) ~= N
            idx_d = [idx_d, N];
        end
        t_d   = t(idx_d);
        v_d   = v_abc_f(idx_d, :);
        pll_d = ddsrf_pll(t_d, v_d, params, struct('compare_srf', false, 'init_from_signal', true));
        f_raw     = interp1(t_d, pll_d.f_est_Hz, t, 'linear');
        theta_unw = interp1(t_d, pll_d.theta_unwrapped_rad, t, 'linear');
    else
        pll_d     = ddsrf_pll(t, v_abc_f, params, struct('compare_srf', false, 'init_from_signal', true));
        f_raw     = pll_d.f_est_Hz;
        theta_unw = pll_d.theta_unwrapped_rad;
    end

    % 1-cycle (20 ms) causal moving-average smoothing on f_inst removes brief
    % phase-step derivative spikes without slowing 60 ms / 100 ms ROCOF windows
    f_inst = movmean_causal_real(f_raw, N_cyc);

    % ---------------------------------------------------------------------
    % Stage 3: Frequency-Adaptive 1-Cycle DFT + Fortescue Symmetrical Extractor
    % ---------------------------------------------------------------------
    a_op   = exp(1i * 2.0 * pi / 3.0);
    a2_op  = a_op * a_op;
    v_ab   = (2.0 / 3.0) * (v_abc_f(:, 1) + a_op * v_abc_f(:, 2) + a2_op * v_abc_f(:, 3));
    v_zero = (v_abc_f(:, 1) + v_abc_f(:, 2) + v_abc_f(:, 3)) / 3.0;

    ej_pos = exp(1i * theta_unw);
    ej_neg = conj(ej_pos);

    % O(N) causal 1-cycle sliding DFT for positive, negative & zero sequence
    V1_ph    = movmean_causal_complex(v_ab .* ej_neg, N_cyc);
    v_ab_neg = v_ab - V1_ph .* ej_pos;
    V2_ph    = conj(movmean_causal_complex(v_ab_neg .* ej_pos, N_cyc));
    V0_ph    = 2.0 * movmean_causal_complex(v_zero .* ej_neg, N_cyc);

    V1_mag  = abs(V1_ph);
    V2_mag  = abs(V2_ph);
    V0_mag  = abs(V0_ph);
    V1_pu   = V1_mag / V_ph_pk;
    VUI_pct = 100.0 * V2_mag ./ max(V1_mag, 1e-3);

    if N > N_cyc
        V1_pu(1:N_cyc)   = V1_pu(N_cyc + 1);
        VUI_pct(1:N_cyc) = VUI_pct(N_cyc + 1);
    end

    % ---------------------------------------------------------------------
    % Stage 4: Vectorized Sliding-Window ROCOF (60/100 ms) & 1.0 s Frozen VUI_ref
    % ---------------------------------------------------------------------
    N_60  = max(1, round(T_rocof_fast * fs_Hz));
    N_100 = max(1, round(T_rocof_rt * fs_Hz));
    N_avg = max(1, round(T_vui_avg * fs_Hz));
    N_frz = max(1, round(T_vui_freeze * fs_Hz));

    ROCOF_fast = zeros(N, 1);
    ROCOF_rt   = zeros(N, 1);
    if N > N_60
        ROCOF_fast((N_60 + 1):end) = (f_inst((N_60 + 1):end) - f_inst(1:(end - N_60))) / T_rocof_fast;
    end
    if N > N_100
        ROCOF_rt((N_100 + 1):end) = (f_inst((N_100 + 1):end) - f_inst(1:(end - N_100))) / T_rocof_rt;
    end
    n_mask = min(N, round(0.14 * fs_Hz));
    ROCOF_fast(1:n_mask) = 0.0;
    ROCOF_rt(1:n_mask)   = 0.0;

    % Vectorized O(N) 1.0 s moving average delayed by 40 ms pre-event freeze (Eq. 47)
    cs_vui   = [0.0; cumsum(VUI_pct)];
    k_vec    = (1:N)';
    i_hi     = k_vec - N_frz;
    valid_m  = (i_hi >= 1);
    VUI_ref  = VUI_pct(min(N, N_cyc + 1)) * ones(N, 1);
    ih_v     = i_hi(valid_m);
    il_v     = max(1, ih_v - N_avg + 1);
    VUI_ref(valid_m) = (cs_vui(ih_v + 1) - cs_vui(il_v)) ./ (ih_v - il_v + 1);
    dVUI_pct = VUI_pct - VUI_ref;

    % ---------------------------------------------------------------------
    % Stage 5: Fully Vectorized LVRT Blocker & 3-Tier Persistence Timers
    % ---------------------------------------------------------------------
    % LVRT fault blocker: V1_pu < 0.85 pu + 50 ms post-clearing holdover
    N_hold_blk  = max(1, round(0.050 * fs_Hz));
    raw_low_v1  = double(V1_pu < V1_blk_pu);
    blk_conv    = conv(raw_low_v1, ones(N_hold_blk, 1));
    fault_block = (blk_conv(1:N) > 0.5);
    blk_ever    = any(fault_block);

    % Tier 1 (100 ms ROCOF > Cat II/III RT limit, sustained >= 80 ms)
    N_conf     = max(1, round(T_confirm * fs_Hz));
    cond_T1    = (abs(ROCOF_rt) > ROCOF_T1) & (~fault_block);
    tier1_trip = check_persistence(cond_T1, N_conf);

    % Tier 2 (Hybrid 60 ms ROCOF >= 0.60 Hz/s AND (dVUI >= 1.0% OR VUI >= 2.5%))
    cond_T2    = (abs(ROCOF_fast) >= ROCOF_T2) & ...
                 ((dVUI_pct >= dVUI_T2) | (VUI_pct >= VUI_abs)) & (~fault_block);
    tier2_trip = check_persistence(cond_T2, N_conf);

    % Tier 3 (IEEE 1547 / CEA UV/OV/UF/OF standard backup timers)
    t3_ov2 = check_persistence(V1_pu >= OV2_pu, max(1, round(OV2_t * fs_Hz)));
    t3_ov1 = check_persistence(V1_pu >= OV1_pu, max(1, round(OV1_t * fs_Hz)));
    t3_uv2 = check_persistence(V1_pu <= UV2_pu, max(1, round(UV2_t * fs_Hz)));
    t3_uv1 = check_persistence(V1_pu <= UV1_pu, max(1, round(UV1_t * fs_Hz)));
    t3_of  = check_persistence(f_inst >= OF_Hz, max(1, round(0.16 * fs_Hz)));
    t3_uf  = check_persistence(f_inst <= UF_Hz, max(1, round(0.16 * fs_Hz)));
    tier3_backup_trip = t3_ov2 | t3_ov1 | t3_uv2 | t3_uv1 | t3_of | t3_uf;

    % Passive Alert Flag (40 ms sustained dVUI >= 1.0% OR |ROCOF| >= 0.30 Hz/s)
    cond_alert    = ((dVUI_pct >= dVUI_T2) | (abs(ROCOF_fast) >= ROCOF_alert)) & (~fault_block);
    passive_alert = check_persistence(cond_alert, max(1, round(0.040 * fs_Hz)));

    % Latch first trip index
    any_trip = tier1_trip | tier2_trip | tier3_backup_trip;
    idx_trip = find(any_trip, 1, 'first');
    idx_alrt = find(passive_alert, 1, 'first');

    trip_latched = false(N, 1);
    if ~isempty(idx_trip)
        latched     = true;
        trip_time_s = t(idx_trip);
        detect_ms   = (trip_time_s - t_event_s) * 1e3;
        trip_latched(idx_trip:end) = true;
        decision_str = 'TRIP';
        t1_at = tier1_trip(idx_trip);
        t2_at = tier2_trip(idx_trip);
        if t1_at && t2_at
            trip_source = 'Tier_1_ROCOF_and_Tier_2_Hybrid';
        elseif t1_at
            if enable_sfs_backup && sfs_active_flag
                trip_source = 'Active_SFS_Backup_Tier1';
            else
                trip_source = 'Tier_1_ROCOF_Standalone';
            end
        elseif t2_at
            if enable_sfs_backup && sfs_active_flag
                trip_source = 'Active_SFS_Backup_Tier2';
            else
                trip_source = 'Tier_2_Hybrid_ROCOF_VUI';
            end
        else
            if enable_sfs_backup && sfs_active_flag
                trip_source = 'Active_SFS_Backup_OFUF';
            else
                trip_source = 'Tier_3_UV_OV_UF_OF_Backup';
            end
        end
    elseif ~isempty(idx_alrt)
        latched      = false;
        trip_time_s  = NaN;
        detect_ms    = NaN;
        trip_source  = 'NONE';
        decision_str = 'ALERT_NEEDS_ACTIVE_BACKUP';
    else
        latched      = false;
        trip_time_s  = NaN;
        detect_ms    = NaN;
        trip_source  = 'NONE';
        decision_str = 'NO_TRIP';
    end

    alert_ever = ~isempty(idx_alrt);
    if alert_ever
        alert_t_s = t(idx_alrt);
    else
        alert_t_s = NaN;
    end

    % Post-event peak diagnostics
    idx_post = find(t >= t_event_s);
    if isempty(idx_post)
        idx_post = (1:N)';
    end
    [~, i_pk_r] = max(abs(ROCOF_fast(idx_post)));
    peak_rocof_signed = ROCOF_fast(idx_post(i_pk_r));
    peak_vui          = max(VUI_pct(idx_post));
    peak_dvui         = max(dVUI_pct(idx_post));
    [~, i_ext_v1]     = max(abs(V1_pu(idx_post) - 1.0));
    ext_v1_pu         = V1_pu(idx_post(i_ext_v1));

    det = struct();
    det.t                     = t;
    det.v_abc_filt            = v_abc_f;
    det.b_lpf                 = b_lpf;
    det.a_lpf                 = a_lpf;
    det.f_est_Hz              = f_inst;
    det.ROCOF_fast_Hz_s       = ROCOF_fast;
    det.ROCOF_rt_Hz_s         = ROCOF_rt;
    det.V0_mag_V              = V0_mag;
    det.V1_mag_V              = V1_mag;
    det.V2_mag_V              = V2_mag;
    det.V1_pu                 = V1_pu;
    det.VUI_pct               = VUI_pct;
    det.VUI_ref_pct           = VUI_ref;
    det.dVUI_pct              = dVUI_pct;
    det.fault_block           = fault_block;
    det.fault_block_engaged   = blk_ever;
    det.tier1_trip            = tier1_trip;
    det.tier2_trip            = tier2_trip;
    det.tier3_backup_trip     = tier3_backup_trip;
    det.passive_alert         = passive_alert;
    det.passive_alert_ever    = alert_ever;
    det.alert_time_s          = alert_t_s;
    det.trip_latched          = trip_latched;
    det.tripped               = latched;
    det.trip_time_s           = trip_time_s;
    det.detection_time_ms     = detect_ms;
    det.trip_source           = trip_source;
    det.decision              = decision_str;
    det.ieee_cat              = ieee_cat;
    det.peak_rocof_Hz_s       = peak_rocof_signed;
    det.peak_vui_pct          = peak_vui;
    det.peak_dvui_pct         = peak_dvui;
    det.extreme_v1_pu         = ext_v1_pu;
end

function trig = check_persistence(cond_vec, n_req)
% Exact O(N) vectorized consecutive-sample persistence timer.
    N = length(cond_vec);
    trig = false(N, 1);
    if n_req <= 1
        trig = logical(cond_vec);
        return;
    end
    if n_req > N
        return;
    end
    cs = [0.0; cumsum(double(cond_vec))];
    run_sum = cs((n_req + 1):(N + 1)) - cs(1:(N - n_req + 1));
    trig(n_req:N) = (run_sum >= (n_req - 0.5));
end

function y = movmean_causal_real(x, win_n)
    N  = length(x);
    cs = [0.0; cumsum(x)];
    y  = zeros(N, 1);
    n1 = min(win_n - 1, N);
    if n1 >= 1
        y(1:n1) = cs(2:(n1 + 1)) ./ (1:n1)';
    end
    if N >= win_n
        y(win_n:N) = (cs((win_n + 1):(N + 1)) - cs(1:(N - win_n + 1))) / win_n;
    end
end

function y = movmean_causal_complex(x, win_n)
    N  = length(x);
    cs = [0.0; cumsum(x)];
    y  = zeros(N, 1);
    n1 = min(win_n - 1, N);
    if n1 >= 1
        y(1:n1) = cs(2:(n1 + 1)) ./ (1:n1)';
    end
    if N >= win_n
        y(win_n:N) = (cs((win_n + 1):(N + 1)) - cs(1:(N - win_n + 1))) / win_n;
    end
end

function val = get_opt(s, field_name, default_val)
    if isstruct(s) && isfield(s, field_name) && ~isempty(s.(field_name))
        val = s.(field_name);
    else
        val = default_val;
    end
end
