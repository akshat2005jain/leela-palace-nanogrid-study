function [res] = ddsrf_pll(t, v_abc, params, opts)
% DDSRF_PLL Decoupled Double Synchronous Reference Frame (DDSRF) PLL.
%
% Implements Rodriguez et al. (IEEE TPEL, 2007) & Phase 3 Report Eq. (56):
%   - Amplitude-invariant Clarke transform (abc -> alpha-beta)
%   - Dual Park transforms rotating at +theta (dq+1) and -theta (dq-1)
%   - Cross-coupling decoupling network with 1st-order LPF at
%     omega_f_ddsrf = omega_nom / sqrt(2) (222.144 rad/s)
%   - Synchronous PI loop filter (vsc.pll_Kp, vsc.pll_Ki)
%   - Positive/negative sequence magnitudes & VUI_pct = 100 * |V-| / |V+|
%   - Optional side-by-side standard SRF-PLL comparison for 100 Hz ripple
%     suppression benchmarking (Test T09 / T12).
%
% Usage:
%   res = ddsrf_pll();                         % Built-in T09 15% unbalance + freq step test
%   res = ddsrf_pll(t, v_abc, params, opts);
%
% Inputs:
%   t      : (N x 1) time vector [s] (uniform spacing Ts). If empty, generates T09 benchmark.
%   v_abc  : (N x 3) or (3 x N) 3-phase instantaneous voltage [V].
%   params : Struct from extend_nanogrid_params() (loaded automatically if omitted/empty).
%   opts   : Optional struct:
%              .compare_srf      (logical, default true)  Run standard SRF-PLL benchmark
%              .init_from_signal (logical, default true)  Initialize angle & Vd+ from t(1)
%              .f_step_t_s       (double,  default 0.25)  T09 built-in freq step time [s]
%              .f_step_Hz        (double,  default 50.5)  T09 built-in stepped freq [Hz]
%              .vui_inject_pct   (double,  default 15.0)  T09 built-in neg-seq injection [%]
%              .t_end_s          (double,  default 0.60)  T09 built-in duration [s]
%              .Ts_s             (double,  default 1e-4)  T09 built-in sample period [s]
%
% Outputs:
%   res : Struct with time series (Vd_pos, Vq_pos, Vd_neg, Vq_neg, V_pos_mag,
%         V_neg_mag, f_est_Hz, omega_est_rads, theta_rad, theta_unwrapped_rad,
%         VUI_pct, srf) and verification metrics struct (res.metrics).
%
% Compatible with MATLAB R2022b+ and GNU Octave 10.3.0 (pure .m code).

    if nargin < 3 || isempty(params)
        params = extend_nanogrid_params([], true);
    end
    if nargin < 4 || isempty(opts)
        opts = struct();
    end

    compare_srf      = get_opt(opts, 'compare_srf', true);
    init_from_signal = get_opt(opts, 'init_from_signal', true);

    V_ph_pk   = params.grid.V_ph_peak;
    f_nom     = params.grid.f_nom;
    omega_nom = params.grid.omega_nom;
    omega_f   = params.vsc.omega_f_ddsrf;
    Kp_pll    = params.vsc.pll_Kp;
    Ki_pll    = params.vsc.pll_Ki;

    built_in_t09 = (nargin < 2 || isempty(t) || isempty(v_abc));
    if built_in_t09
        Ts_s           = get_opt(opts, 'Ts_s', params.sim_cfg.Ts_ctrl);
        t_end_s        = get_opt(opts, 't_end_s', 0.60);
        f_step_t_s     = get_opt(opts, 'f_step_t_s', 0.25);
        f_step_Hz      = get_opt(opts, 'f_step_Hz', 50.5);
        vui_inject_pct = get_opt(opts, 'vui_inject_pct', 15.0);
        phi_neg_rad    = get_opt(opts, 'phi_neg_rad', pi / 6.0);

        t = (0:Ts_s:t_end_s)';
        N = length(t);
        f_true = f_nom * ones(N, 1);
        f_true(t >= f_step_t_s) = f_step_Hz;

        theta_true = zeros(N, 1);
        for k = 2:N
            theta_true(k) = theta_true(k - 1) + 2.0 * pi * 0.5 * (f_true(k - 1) + f_true(k)) * Ts_s;
        end

        V_pos_true = V_ph_pk * ones(N, 1);
        V_neg_true = (vui_inject_pct / 100.0) * V_ph_pk * ones(N, 1);
        % Positive-sequence (A-B-C) + negative-sequence (A-C-B) 3-phase voltage synthesis
        va = V_pos_true .* cos(theta_true)              + V_neg_true .* cos(theta_true + phi_neg_rad);
        vb = V_pos_true .* cos(theta_true - 2.0*pi/3.0) + V_neg_true .* cos(theta_true + phi_neg_rad + 2.0*pi/3.0);
        vc = V_pos_true .* cos(theta_true + 2.0*pi/3.0) + V_neg_true .* cos(theta_true + phi_neg_rad - 2.0*pi/3.0);
        v_abc = [va, vb, vc];
    else
        t = t(:);
        if size(v_abc, 2) ~= 3 && size(v_abc, 1) == 3
            v_abc = v_abc';
        end
        if size(v_abc, 2) ~= 3 || size(v_abc, 1) ~= length(t)
            error('ddsrf_pll:DimensionMismatch', ...
                  'v_abc must be N x 3 matching length(t).');
        end
        N = length(t);
        Ts_s = (t(end) - t(1)) / max(N - 1, 1);
        f_true = [];
        V_pos_true = [];
        V_neg_true = [];
        vui_inject_pct = NaN;
        f_step_t_s = NaN;
        f_step_Hz = NaN;
    end

    % Amplitude-invariant Clarke transform (vectorized over all N samples)
    inv_sqrt3 = 1.0 / sqrt(3.0);
    v_alpha = (2.0 / 3.0) * (v_abc(:, 1) - 0.5 * v_abc(:, 2) - 0.5 * v_abc(:, 3));
    v_beta  = inv_sqrt3 * (v_abc(:, 2) - v_abc(:, 3));

    % Exact ZOH exponential factor for decoupling LPF (d(v_bar)/dt = omega_f * (v_star - v_bar))
    alpha_f = 1.0 - exp(-omega_f * Ts_s);

    % Preallocate outputs
    Vd_pos     = zeros(N, 1);
    Vq_pos     = zeros(N, 1);
    Vd_neg     = zeros(N, 1);
    Vq_neg     = zeros(N, 1);
    Vd_pos_raw = zeros(N, 1);
    Vq_pos_raw = zeros(N, 1);
    omega_est  = zeros(N, 1);
    f_est_Hz   = zeros(N, 1);
    theta_unw  = zeros(N, 1);
    theta_rad  = zeros(N, 1);

    % Initial state
    if init_from_signal
        th = atan2(v_beta(1), v_alpha(1));
        if th < 0
            th = th + 2.0 * pi;
        end
        vd_p_bar = hypot(v_alpha(1), v_beta(1));
        vq_p_bar = 0.0;
        vd_n_bar = 0.0;
        vq_n_bar = 0.0;
    else
        th = 0.0;
        vd_p_bar = V_ph_pk;
        vq_p_bar = 0.0;
        vd_n_bar = 0.0;
        vq_n_bar = 0.0;
    end
    x_int = 0.0;
    dw_lim = 2.0 * pi * 15.0; % +/-15 Hz anti-windup clamp

    % Main DDSRF-PLL loop
    for k = 1:N
        va_k = v_alpha(k);
        vb_k = v_beta(k);

        c1 = cos(th);
        s1 = sin(th);
        c2 = c1 * c1 - s1 * s1;   % cos(2*theta)
        s2 = 2.0 * s1 * c1;       % sin(2*theta)

        % Positive (+theta) and Negative (-theta) Park frames
        vd_p =  c1 * va_k + s1 * vb_k;
        vq_p = -s1 * va_k + c1 * vb_k;
        vd_n =  c1 * va_k - s1 * vb_k;
        vq_n =  s1 * va_k + c1 * vb_k;

        Vd_pos_raw(k) = vd_p;
        Vq_pos_raw(k) = vq_p;

        % Cross-coupling decoupling network (Rodriguez et al., 2007)
        vd_p_star = vd_p - ( vd_n_bar * c2 + vq_n_bar * s2);
        vq_p_star = vq_p - (-vd_n_bar * s2 + vq_n_bar * c2);
        vd_n_star = vd_n - ( vd_p_bar * c2 - vq_p_bar * s2);
        vq_n_star = vq_n - ( vd_p_bar * s2 + vq_p_bar * c2);

        % Update decoupling LPFs
        vd_p_bar = vd_p_bar + alpha_f * (vd_p_star - vd_p_bar);
        vq_p_bar = vq_p_bar + alpha_f * (vq_p_star - vq_p_bar);
        vd_n_bar = vd_n_bar + alpha_f * (vd_n_star - vd_n_bar);
        vq_n_bar = vq_n_bar + alpha_f * (vq_n_star - vq_n_bar);

        Vd_pos(k) = vd_p_bar;
        Vq_pos(k) = vq_p_bar;
        Vd_neg(k) = vd_n_bar;
        Vq_neg(k) = vq_n_bar;

        % PLL PI loop filter driven by decoupled q-axis positive-sequence voltage
        err_q = vq_p_star;
        dw_unsat = Kp_pll * err_q + x_int;
        dw = min(dw_lim, max(-dw_lim, dw_unsat));
        if dw == dw_unsat
            x_int = x_int + Ki_pll * Ts_s * err_q;
        end

        w_k = omega_nom + dw;
        omega_est(k) = w_k;
        f_est_Hz(k)  = w_k / (2.0 * pi);
        theta_unw(k) = th;
        theta_rad(k) = mod(th, 2.0 * pi);

        th = th + w_k * Ts_s;
    end

    V_pos_mag = hypot(Vd_pos, Vq_pos);
    V_neg_mag = hypot(Vd_neg, Vq_neg);
    VUI_pct   = 100.0 * V_neg_mag ./ max(V_pos_mag, 1e-6);

    % Optional standard SRF-PLL comparison (identical PI gains, no decoupling cell)
    srf = struct();
    if compare_srf
        srf_Vd    = zeros(N, 1);
        srf_Vq    = zeros(N, 1);
        srf_f_Hz  = zeros(N, 1);
        srf_th    = zeros(N, 1);

        if init_from_signal
            th_s = atan2(v_beta(1), v_alpha(1));
            if th_s < 0
                th_s = th_s + 2.0 * pi;
            end
        else
            th_s = 0.0;
        end
        xi_s = 0.0;

        for k = 1:N
            va_k = v_alpha(k);
            vb_k = v_beta(k);
            c1 = cos(th_s);
            s1 = sin(th_s);
            vd_s =  c1 * va_k + s1 * vb_k;
            vq_s = -s1 * va_k + c1 * vb_k;

            srf_Vd(k) = vd_s;
            srf_Vq(k) = vq_s;

            dw_u = Kp_pll * vq_s + xi_s;
            dw_s = min(dw_lim, max(-dw_lim, dw_u));
            if dw_s == dw_u
                xi_s = xi_s + Ki_pll * Ts_s * vq_s;
            end

            w_s = omega_nom + dw_s;
            srf_f_Hz(k) = w_s / (2.0 * pi);
            srf_th(k)   = mod(th_s, 2.0 * pi);
            th_s = th_s + w_s * Ts_s;
        end

        srf.Vd_pos    = srf_Vd;
        srf.Vq_pos    = srf_Vq;
        srf.f_est_Hz  = srf_f_Hz;
        srf.theta_rad = srf_th;
    end

    % Compute quantitative tracking & 100 Hz ripple suppression metrics
    metrics = struct();
    fs_Hz = 1.0 / Ts_s;
    % Steady-state analysis window: last 0.20 s (10 cycles at 50 Hz) or last 35% of signal
    n_win = min(round(0.20 * fs_Hz), floor(0.40 * N));
    if n_win < 20
        n_win = N;
    end
    idx_ss = (N - n_win + 1):N;

    metrics.f_est_ss_mean_Hz = mean(f_est_Hz(idx_ss));
    metrics.f_est_ss_pp_Hz   = max(f_est_Hz(idx_ss)) - min(f_est_Hz(idx_ss));
    metrics.V_pos_ss_mean_V  = mean(V_pos_mag(idx_ss));
    metrics.V_neg_ss_mean_V  = mean(V_neg_mag(idx_ss));
    metrics.vui_est_ss_pct   = mean(VUI_pct(idx_ss));

    % Extract 100 Hz (2*f_nom) frequency-estimate ripple amplitude via coherent DFT
    f_2w = 2.0 * mean(f_est_Hz(idx_ss));
    t_ss = t(idx_ss) - t(idx_ss(1));
    df_ddsrf = f_est_Hz(idx_ss) - mean(f_est_Hz(idx_ss));
    ripple_100Hz_ddsrf = 2.0 * abs(mean(df_ddsrf .* exp(-1i * 2.0 * pi * f_2w * t_ss)));
    metrics.ripple_100Hz_ddsrf_Hz = ripple_100Hz_ddsrf;

    if compare_srf
        df_srf = srf.f_est_Hz(idx_ss) - mean(srf.f_est_Hz(idx_ss));
        ripple_100Hz_srf = 2.0 * abs(mean(df_srf .* exp(-1i * 2.0 * pi * f_2w * t_ss)));
        metrics.ripple_100Hz_srf_Hz = ripple_100Hz_srf;
        metrics.srf_ss_pp_Hz        = max(srf.f_est_Hz(idx_ss)) - min(srf.f_est_Hz(idx_ss));
        if ripple_100Hz_srf > 1e-12
            metrics.ripple_suppression_dB = 20.0 * log10(ripple_100Hz_srf / max(ripple_100Hz_ddsrf, 1e-12));
        else
            metrics.ripple_suppression_dB = Inf;
        end
    else
        metrics.ripple_100Hz_srf_Hz   = NaN;
        metrics.srf_ss_pp_Hz          = NaN;
        metrics.ripple_suppression_dB = NaN;
    end

    if built_in_t09
        metrics.pos_seq_err_pct = 100.0 * abs(metrics.V_pos_ss_mean_V - V_ph_pk) / V_ph_pk;
        metrics.vui_err_pct     = abs(metrics.vui_est_ss_pct - vui_inject_pct);
        metrics.freq_err_ss_Hz  = abs(metrics.f_est_ss_mean_Hz - f_step_Hz);

        % 2% settling time after frequency step (within +/-0.02 Hz of f_step_Hz)
        idx_after = find(t >= f_step_t_s);
        out_band  = find(abs(f_est_Hz(idx_after) - f_step_Hz) > 0.02);
        if isempty(out_band)
            metrics.settling_time_ms = 0.0;
        else
            last_out = idx_after(out_band(end));
            metrics.settling_time_ms = (t(min(last_out + 1, N)) - f_step_t_s) * 1e3;
        end

        metrics.pass_T09 = (metrics.pos_seq_err_pct < 0.5) && ...
                           (metrics.ripple_suppression_dB > 30.0) && ...
                           (metrics.vui_err_pct < 0.25) && ...
                           (metrics.freq_err_ss_Hz < 0.01) && ...
                           (metrics.f_est_ss_pp_Hz < 0.02);
    else
        metrics.pos_seq_err_pct  = NaN;
        metrics.vui_err_pct      = NaN;
        metrics.freq_err_ss_Hz   = NaN;
        metrics.settling_time_ms = NaN;
        metrics.pass_T09         = NaN;
    end

    % Package output struct
    res = struct();
    res.t                   = t;
    res.v_abc               = v_abc;
    res.Vd_pos              = Vd_pos;
    res.Vq_pos              = Vq_pos;
    res.Vd_neg              = Vd_neg;
    res.Vq_neg              = Vq_neg;
    res.Vd_pos_raw          = Vd_pos_raw;
    res.Vq_pos_raw          = Vq_pos_raw;
    res.V_pos_mag           = V_pos_mag;
    res.V_neg_mag           = V_neg_mag;
    res.f_est_Hz            = f_est_Hz;
    res.omega_est_rads      = omega_est;
    res.theta_rad           = theta_rad;
    res.theta_unwrapped_rad = theta_unw;
    res.VUI_pct             = VUI_pct;
    res.srf                 = srf;
    res.metrics             = metrics;
    if built_in_t09
        res.f_true_Hz  = f_true;
        res.V_pos_true = V_pos_true;
        res.V_neg_true = V_neg_true;
    end
end

function val = get_opt(s, field_name, default_val)
    if isstruct(s) && isfield(s, field_name) && ~isempty(s.(field_name))
        val = s.(field_name);
    else
        val = default_val;
    end
end
