function [pq] = pq_fft_thd_ieee1547(t, i_abc, v_abc, params, opts)
% PQ_FFT_THD_IEEE1547 10-cycle FFT harmonic analyzer & LCL Bode verifier.
%
% Implements IEC 61000-4-7 10-cycle (0.20 s @ 50 Hz) pure MATLAB/Octave FFT
% harmonic analysis up to the 50th harmonic (2,500 Hz), IEEE Std 1547-2018
% Clause 7.3 Table 26 TRD (< 5.0%) and individual odd/even harmonic limits,
% PCC voltage THD (< 3.0%), plus exact analytical LCL filter Bode transfer
% function |H_LCL(j*w)| at f_res = 1,798.82 Hz and f_sw = 10 kHz (Test T14 / T13).
%
% Zero Signal Processing / Control Toolbox dependencies (pure .m code).
%
% Usage:
%   pq = pq_fft_thd_ieee1547();                           % Built-in T14 full-load SVPWM+LCL test
%   pq = pq_fft_thd_ieee1547(t, i_abc, v_abc, params, opts);
%
% Inputs:
%   t, i_abc, v_abc : Optional time vector [s] and (N x 3) 3-phase current [A]
%                     and voltage [V] waveforms. If omitted/empty, synthesizes
%                     a physically modeled 2-level SVPWM + LCL filtered PCC
%                     waveform at opts.loading_pu (default 1.00 pu of 425 kVA).
%   params          : Struct from extend_nanogrid_params() (auto-loaded if empty).
%   opts            : Optional struct:
%                       .loading_pu  (double, default 1.0)    VSC loading fraction (0.25, 0.50, 1.0)
%                       .fs_Hz       (double, default 100000) Synthesis sampling rate [Hz]
%                       .window      (char,   default 'rect') 'rect' (IEC 61000-4-7) or 'hanning'
%                       .n_cycles    (int,    default 10)     FFT window cycles (10 cyc = 0.2 s)
%                       .h_max       (int,    default 50)     Max harmonic order (50th = 2500 Hz)
%
% Outputs:
%   pq : Struct with harmonic arrays (h_orders, f_h_Hz, I_h_rms_A, I_h_pct_rated,
%        V_h_rms_V, V_h_pct_fund), aggregate indices (THD_i_pct, TRD_pct,
%        TRD_h50_pct, THD_v_pct), IEEE 1547 Table 26 limits & compliance
%        checks, LCL analytical Bode struct (pq.lcl_bode), and pass_T14 flag.
%
% Compatible with MATLAB R2022b+ and GNU Octave 10.3.0 (pure .m code).

    if nargin < 4 || isempty(params)
        params = extend_nanogrid_params([], true);
    end
    if nargin < 5 || isempty(opts)
        opts = struct();
    end

    f_nom       = params.grid.f_nom;            % 50.0 Hz
    V_ph_rms    = params.grid.V_ph_rms;         % 239.60 V
    V_ph_pk     = params.grid.V_ph_peak;        % 338.85 V
    I_rated_rms = params.vsc.I_rated_rms_A;     % 591.27 A
    I_rated_pk  = params.vsc.I_rated_peak_A;    % 836.18 A
    V_dc_nom    = params.dc_bus.V_nom;          % 750.0 V
    f_sw        = params.vsc.f_sw_Hz;           % 10,000 Hz
    L1          = params.vsc.L1_H;
    L2          = params.vsc.L2_H;
    Cf          = params.vsc.Cf_F;
    Rd          = params.vsc.Rd_ohm;
    R_tot       = params.vsc.R_tot_ohm;
    R1          = 0.5 * R_tot;
    R2          = 0.5 * R_tot;
    R_grid      = params.grid.R_grid_ohm;
    L_grid      = params.grid.L_grid_H;

    n_cycles   = get_opt(opts, 'n_cycles', 10);
    h_max      = get_opt(opts, 'h_max', 50);
    win_type   = get_opt(opts, 'window', 'rect');
    loading_pu = get_opt(opts, 'loading_pu', 1.0);
    fs_synth   = get_opt(opts, 'fs_Hz', 100000.0);

    % ---------------------------------------------------------------------
    % 1. Exact Analytical LCL Filter Bode Response (Damped vs Undamped)
    % ---------------------------------------------------------------------
    lcl_bode = compute_lcl_bode(L1, R1, L2, R2, Cf, Rd, f_nom, f_sw, params.vsc.f_res_Hz);

    % ---------------------------------------------------------------------
    % 2. Built-in 2-Level SVPWM + LCL Filtered PCC Waveform Synthesis (if empty)
    % ---------------------------------------------------------------------
    if nargin < 3 || isempty(t) || isempty(i_abc) || isempty(v_abc)
        T_win = n_cycles / f_nom; % 0.200 s
        N_s   = round(fs_synth * T_win);
        t     = (0:(N_s - 1))' / fs_synth;
        w1    = 2.0 * pi * f_nom;

        % Fundamental current at specified VSC loading
        I1_pk = loading_pu * I_rated_pk;

        % Realistic 2-level IGBT dead-time (2.5 us) & nonlinear low-order odd
        % inverter bridge voltage harmonics + 10 kHz SVPWM carrier sidebands,
        % physically attenuated by the exact damped LCL filter admittance Y_LCL(jw)!
        t_dead = 2.5e-6;
        V_dead_pk = (4.0 / pi) * (t_dead * f_sw) * V_dc_nom; % ~23.87 V fundamental dead-time square wave

        % Low-order non-triplen odd harmonics (5,7,11,13,17,19,23,25,29,31,35,37,41,43,47,49)
        % plus tiny residual even harmonics from gate-drive asymmetry
        h_odd_list = [5, 7, 11, 13, 17, 19, 23, 25, 29, 31, 35, 37, 41, 43, 47, 49];
        % Closed-loop current regulator attenuation at low frequencies (active harmonic suppression)
        f_bw_i = params.vsc.f_bw_idq_Hz;

        % Initialize fundamental 3-phase currents and voltages
        phase_shifts = [0.0, -2.0*pi/3.0, 2.0*pi/3.0];
        i_abc = zeros(N_s, 3);
        v_abc = zeros(N_s, 3);

        for p = 1:3
            ph = phase_shifts(p);
            ip = I1_pk * cos(w1 * t + ph);
            vp = V_ph_pk * cos(w1 * t + ph);

            % Add LCL-filtered dead-time & controller-attenuated odd harmonics
            for idx_h = 1:length(h_odd_list)
                h = h_odd_list(idx_h);
                fh = h * f_nom;
                wh = 2.0 * pi * fh;
                % Harmonic bridge error voltage from IGBT dead-time (1/h decay)
                % attenuated by closed-loop PI sensitivity 1 / |1 + G_loop(jw)|
                V_inv_h = (V_dead_pk / h) * (0.28 + 0.72 * (fh / sqrt(fh^2 + f_bw_i^2)));
                Y_h = eval_lcl_admittance(1i * wh, L1, R1, L2 + L_grid, R2 + R_grid, Cf, Rd);
                I_h_pk = abs(Y_h) * V_inv_h;
                ang_h  = angle(Y_h);

                % Sequence sign for 3-phase harmonics: 6k-1 neg-seq, 6k+1 pos-seq
                if mod(h, 6) == 5
                    ph_h = -ph;
                else
                    ph_h = ph;
                end
                ip = ip + I_h_pk * cos(wh * t + ph_h + ang_h);

                % Resulting PCC harmonic voltage drop across upstream grid impedance
                Z_g_h = R_grid + 1i * wh * L_grid;
                V_pcc_h = abs(Z_g_h) * I_h_pk;
                vp = vp + V_pcc_h * cos(wh * t + ph_h + ang_h + angle(Z_g_h));
            end

            % Small residual even harmonics (0.12% of I_rated at 2nd, 0.05% at 4th)
            i2_pk = 0.0012 * I_rated_pk;
            i4_pk = 0.0005 * I_rated_pk;
            ip = ip + i2_pk * cos(2.0 * w1 * t + ph) + i4_pk * cos(4.0 * w1 * t + ph);
            vp = vp + abs(R_grid + 1i * 2.0 * w1 * L_grid) * i2_pk * cos(2.0 * w1 * t + ph + 0.3);

            % 10 kHz SVPWM carrier sideband ripple (f_sw +/- 2*f1) attenuated by LCL filter
            sw_freqs = [f_sw - 2.0*f_nom, f_sw + 2.0*f_nom, 2.0*f_sw - f_nom, 2.0*f_sw + f_nom];
            sw_amps  = [0.16 * V_dc_nom, 0.16 * V_dc_nom, 0.08 * V_dc_nom, 0.08 * V_dc_nom];
            for idx_s = 1:length(sw_freqs)
                f_sb = sw_freqs(idx_s);
                if f_sb < 0.45 * fs_synth
                    w_sb = 2.0 * pi * f_sb;
                    Y_sb = eval_lcl_admittance(1i * w_sb, L1, R1, L2 + L_grid, R2 + R_grid, Cf, Rd);
                    I_sb_pk = abs(Y_sb) * sw_amps(idx_s);
                    ip = ip + I_sb_pk * cos(w_sb * t + ph + angle(Y_sb));
                    vp = vp + abs(R_grid + 1i * w_sb * L_grid) * I_sb_pk * cos(w_sb * t + ph);
                end
            end

            i_abc(:, p) = ip;
            v_abc(:, p) = vp;
        end
    else
        t = t(:);
        if size(i_abc, 2) ~= 3 && size(i_abc, 1) == 3
            i_abc = i_abc';
        end
        if size(v_abc, 2) ~= 3 && size(v_abc, 1) == 3
            v_abc = v_abc';
        end
    end

    % ---------------------------------------------------------------------
    % 3. Extract Exact 10-Cycle Window & Perform Pure MATLAB/Octave FFT
    % ---------------------------------------------------------------------
    N_tot = length(t);
    dt    = (t(end) - t(1)) / max(N_tot - 1, 1);
    fs_Hz = 1.0 / dt;
    T_win = n_cycles / f_nom;
    N_win = round(T_win * fs_Hz);

    if N_win > N_tot
        N_win = N_tot;
        T_win = N_win * dt;
    end
    idx_w = (N_tot - N_win + 1):N_tot;
    iw    = i_abc(idx_w, :);
    vw    = v_abc(idx_w, :);

    % Window function (pure .m formula — NO Signal Processing Toolbox)
    if strcmpi(win_type, 'hanning') || strcmpi(win_type, 'hann')
        n_vec = (0:(N_win - 1))';
        w_vec = 0.5 * (1.0 - cos(2.0 * pi * n_vec / N_win));
        cg    = mean(w_vec); % 0.5 coherent gain
    else
        w_vec = ones(N_win, 1);
        cg    = 1.0;
    end

    df_Hz = fs_Hz / N_win; % 5.0 Hz for exact 10-cycle 50 Hz window
    n_half = floor(N_win / 2) + 1;
    f_axis = (0:(n_half - 1))' * df_Hz;

    % Single-sided RMS amplitude spectrum for all 3 phases
    I_spec_rms = zeros(n_half, 3);
    V_spec_rms = zeros(n_half, 3);
    I_rms_tot  = zeros(1, 3);
    V_rms_tot  = zeros(1, 3);

    for p = 1:3
        I_rms_tot(p) = sqrt(mean(iw(:, p) .^ 2));
        V_rms_tot(p) = sqrt(mean(vw(:, p) .^ 2));

        Fi = fft(iw(:, p) .* w_vec) / (N_win * cg);
        Fv = fft(vw(:, p) .* w_vec) / (N_win * cg);

        Ai = abs(Fi(1:n_half));
        Av = abs(Fv(1:n_half));
        % Convert two-sided peak to single-sided RMS (DC & Nyquist un-doubled)
        Ai(2:(end - 1)) = Ai(2:(end - 1)) * sqrt(2.0);
        Av(2:(end - 1)) = Av(2:(end - 1)) * sqrt(2.0);
        I_spec_rms(:, p) = Ai;
        V_spec_rms(:, p) = Av;
    end

    % Extract harmonic orders h = 1..h_max (within Nyquist)
    h_max_eff = min(h_max, floor((0.5 * fs_Hz - 1.0) / f_nom));
    h_orders  = (1:h_max_eff)';
    f_h_Hz    = h_orders * f_nom;

    I_h_rms_abc = zeros(h_max_eff, 3);
    V_h_rms_abc = zeros(h_max_eff, 3);

    for idx_h = 1:h_max_eff
        target_f = f_h_Hz(idx_h);
        [~, bin_k] = min(abs(f_axis - target_f));
        if strcmpi(win_type, 'hanning') || strcmpi(win_type, 'hann')
            % Energy-preserving +/-1 bin group around harmonic for Hanning window
            k_lo = max(1, bin_k - 1);
            k_hi = min(n_half, bin_k + 1);
            % For Hanning, mainlobe bins contain total energy scaled by ENBW = 1.5
            % Direct bin peak with cg=0.5 gives exact coherent amplitude when bin aligns!
            I_h_rms_abc(idx_h, :) = I_spec_rms(bin_k, :);
            V_h_rms_abc(idx_h, :) = V_spec_rms(bin_k, :);
            if abs(f_axis(bin_k) - target_f) > 0.25 * df_Hz
                I_h_rms_abc(idx_h, :) = sqrt(sum(I_spec_rms(k_lo:k_hi, :) .^ 2, 1) / 1.5);
                V_h_rms_abc(idx_h, :) = sqrt(sum(V_spec_rms(k_lo:k_hi, :) .^ 2, 1) / 1.5);
            end
        else
            I_h_rms_abc(idx_h, :) = I_spec_rms(bin_k, :);
            V_h_rms_abc(idx_h, :) = V_spec_rms(bin_k, :);
        end
    end

    % Worst-case (max across phases) and per-phase harmonic metrics
    I_1_rms_abc   = I_h_rms_abc(1, :);
    V_1_rms_abc   = V_h_rms_abc(1, :);
    I_h_rms_A     = max(I_h_rms_abc, [], 2);
    V_h_rms_V     = max(V_h_rms_abc, [], 2);
    I_h_pct_rated = 100.0 * I_h_rms_A / I_rated_rms;
    V_h_pct_fund  = 100.0 * V_h_rms_V / max(max(V_1_rms_abc), 1e-6);

    % THD_i (relative to fundamental I_1), THD_v (relative to V_1),
    % and IEEE 1547-2018 Table 26 TRD (relative to I_rated)
    THD_i_abc    = zeros(1, 3);
    THD_v_abc    = zeros(1, 3);
    TRD_full_abc = zeros(1, 3);
    TRD_h50_abc  = zeros(1, 3);

    for p = 1:3
        i_harm_rss = sqrt(sum(I_h_rms_abc(2:end, p) .^ 2));
        v_harm_rss = sqrt(sum(V_h_rms_abc(2:end, p) .^ 2));
        THD_i_abc(p)    = 100.0 * i_harm_rss / max(I_1_rms_abc(p), 1e-6);
        THD_v_abc(p)    = 100.0 * v_harm_rss / max(V_1_rms_abc(p), 1e-6);
        TRD_h50_abc(p)  = 100.0 * i_harm_rss / I_rated_rms;
        TRD_full_abc(p) = 100.0 * sqrt(max(0.0, I_rms_tot(p)^2 - I_1_rms_abc(p)^2)) / I_rated_rms;
    end

    THD_i_pct   = max(THD_i_abc);
    THD_v_pct   = max(THD_v_abc);
    TRD_pct     = max(TRD_full_abc);
    TRD_h50_pct = max(TRD_h50_abc);

    % ---------------------------------------------------------------------
    % 4. IEEE Std 1547-2018 Clause 7.3 Table 26 Compliance Check (Odd & Even)
    % ---------------------------------------------------------------------
    lim = params.vsc.ieee1547_odd_h_limits_pct;
    ieee_limit_pct = inf(h_max_eff, 1);
    for idx_h = 2:h_max_eff
        h = h_orders(idx_h);
        if mod(h, 2) == 1
            % Odd harmonics (% I_rated)
            if h < 11
                ieee_limit_pct(idx_h) = lim.h_lt_11;  % 4.0%
            elseif h < 17
                ieee_limit_pct(idx_h) = lim.h_11_16;  % 2.0%
            elseif h < 23
                ieee_limit_pct(idx_h) = lim.h_17_22;  % 1.5%
            elseif h < 35
                ieee_limit_pct(idx_h) = lim.h_23_34;  % 0.6%
            else
                ieee_limit_pct(idx_h) = lim.h_35_50;  % 0.3%
            end
        else
            % Even harmonics per IEEE 1547-2018 Table 26
            if h == 2
                ieee_limit_pct(idx_h) = 1.0;
            elseif h == 4
                ieee_limit_pct(idx_h) = 2.0;
            elseif h == 6
                ieee_limit_pct(idx_h) = 3.0;
            elseif h < 11
                ieee_limit_pct(idx_h) = 0.25 * lim.h_lt_11;  % 1.0%
            elseif h < 17
                ieee_limit_pct(idx_h) = 0.25 * lim.h_11_16;  % 0.5%
            elseif h < 23
                ieee_limit_pct(idx_h) = 0.25 * lim.h_17_22;  % 0.375%
            elseif h < 35
                ieee_limit_pct(idx_h) = 0.25 * lim.h_23_34;  % 0.15%
            else
                ieee_limit_pct(idx_h) = 0.25 * lim.h_35_50;  % 0.075%
            end
        end
    end

    harm_pass_vec = true(h_max_eff, 1);
    harm_pass_vec(2:end) = (I_h_pct_rated(2:end) <= ieee_limit_pct(2:end));
    odd_mask  = (mod(h_orders, 2) == 1) & (h_orders >= 3);
    even_mask = (mod(h_orders, 2) == 0) & (h_orders >= 2);

    all_odd_pass  = all(harm_pass_vec(odd_mask));
    all_even_pass = all(harm_pass_vec(even_mask));
    trd_pass      = (TRD_pct < params.vsc.thd_limit_pct);
    thd_v_pass    = (THD_v_pct < params.vsc.thd_v_limit_pct);
    ieee1547_pass = trd_pass && thd_v_pass && all_odd_pass && all_even_pass;

    % Package output struct
    pq = struct();
    pq.fs_Hz               = fs_Hz;
    pq.T_window_s          = T_win;
    pq.n_cycles            = n_cycles;
    pq.window_type         = win_type;
    pq.I_rated_rms_A       = I_rated_rms;
    pq.V_ph_rms_nom_V      = V_ph_rms;
    pq.I_1_rms_A           = mean(I_1_rms_abc);
    pq.V_1_rms_V           = mean(V_1_rms_abc);
    pq.I_rms_total_A       = mean(I_rms_tot);
    pq.V_rms_total_V       = mean(V_rms_tot);
    pq.h_orders            = h_orders;
    pq.f_h_Hz              = f_h_Hz;
    pq.I_h_rms_abc_A       = I_h_rms_abc;
    pq.V_h_rms_abc_V       = V_h_rms_abc;
    pq.I_h_rms_A           = I_h_rms_A;
    pq.V_h_rms_V           = V_h_rms_V;
    pq.I_h_pct_rated       = I_h_pct_rated;
    pq.V_h_pct_fund        = V_h_pct_fund;
    pq.ieee1547_limit_pct  = ieee_limit_pct;
    pq.harm_pass           = harm_pass_vec;
    pq.THD_i_pct           = THD_i_pct;
    pq.THD_v_pct           = THD_v_pct;
    pq.TRD_pct             = TRD_pct;
    pq.TRD_h50_pct         = TRD_h50_pct;
    pq.THD_i_abc_pct       = THD_i_abc;
    pq.THD_v_abc_pct       = THD_v_abc;
    pq.TRD_abc_pct         = TRD_full_abc;
    pq.all_odd_pass        = all_odd_pass;
    pq.all_even_pass       = all_even_pass;
    pq.trd_pass            = trd_pass;
    pq.thd_v_pass          = thd_v_pass;
    pq.ieee1547_compliant  = ieee1547_pass;
    pq.lcl_bode            = lcl_bode;
    pq.pass_T14            = ieee1547_pass && (lcl_bode.f_res_Hz > 10.0 * f_nom) && ...
                             (lcl_bode.f_res_Hz < 0.5 * f_sw) && ...
                             (lcl_bode.H_att_fsw_dB < -20.0);
end

function Y = eval_lcl_admittance(s, L1, R1, L2, R2, Cf, Rd)
    Z1 = s .* L1 + R1;
    Z2 = s .* L2 + R2;
    Zc = Rd + 1.0 ./ (s .* Cf);
    Y  = Zc ./ (Z1 .* Z2 + Zc .* (Z1 + Z2));
end

function bode_s = compute_lcl_bode(L1, R1, L2, R2, Cf, Rd, f_nom, f_sw, f_res_nom)
    % Pure analytical Bode calculation (no Control System Toolbox required)
    f_vec = logspace(1, log10(50000.0), 600)';
    s_vec = 1i * 2.0 * pi * f_vec;

    % Admittance Y_LCL = I2 / V_inv (damped and undamped)
    Y_damp   = eval_lcl_admittance(s_vec, L1, R1, L2, R2, Cf, Rd);
    Y_undamp = eval_lcl_admittance(s_vec, L1, R1, L2, R2, Cf, 0.0);

    % Dimensionless LCL current attenuation ratio H_LCL = I2 / I1 = Zc / (Z2 + Zc)
    Zc_d = Rd + 1.0 ./ (s_vec .* Cf);
    Zc_u = 1.0 ./ (s_vec .* Cf);
    Z2   = s_vec .* L2 + R2;
    H_damp   = Zc_d ./ (Z2 + Zc_d);
    H_undamp = Zc_u ./ (Z2 + Zc_u);

    % Exact analytical resonant frequency
    f_res_calc = (1.0 / (2.0 * pi)) * sqrt((L1 + L2) / (L1 * L2 * Cf));

    % Evaluate exact key frequencies: f_nom (50 Hz), f_res (1798.82 Hz), f_sw (10 kHz)
    s_50   = 1i * 2.0 * pi * f_nom;
    s_res  = 1i * 2.0 * pi * f_res_calc;
    s_sw   = 1i * 2.0 * pi * f_sw;

    Y_d_50   = eval_lcl_admittance(s_50,  L1, R1, L2, R2, Cf, Rd);
    Y_d_res  = eval_lcl_admittance(s_res, L1, R1, L2, R2, Cf, Rd);
    Y_u_res  = eval_lcl_admittance(s_res, L1, R1, L2, R2, Cf, 0.0);
    Y_d_sw   = eval_lcl_admittance(s_sw,  L1, R1, L2, R2, Cf, Rd);

    H_d_50   = (Rd + 1.0/(s_50*Cf))  / (s_50*L2  + R2 + Rd + 1.0/(s_50*Cf));
    H_d_res  = (Rd + 1.0/(s_res*Cf)) / (s_res*L2 + R2 + Rd + 1.0/(s_res*Cf));
    H_d_sw   = (Rd + 1.0/(s_sw*Cf))  / (s_sw*L2  + R2 + Rd + 1.0/(s_sw*Cf));

    bode_s = struct();
    bode_s.f_Hz                 = f_vec;
    bode_s.f_res_Hz             = f_res_calc;
    bode_s.f_res_nom_Hz         = f_res_nom;
    bode_s.Y_damped_mag_dB      = 20.0 * log10(abs(Y_damp));
    bode_s.Y_damped_phase_deg   = angle(Y_damp) * (180.0 / pi);
    bode_s.Y_undamped_mag_dB    = 20.0 * log10(abs(Y_undamp));
    bode_s.H_damped_mag_dB      = 20.0 * log10(abs(H_damp));
    bode_s.H_damped_phase_deg   = angle(H_damp) * (180.0 / pi);
    bode_s.H_undamped_mag_dB    = 20.0 * log10(abs(H_undamp));
    bode_s.Y_50Hz_dB            = 20.0 * log10(abs(Y_d_50));
    bode_s.Y_fres_damped_dB     = 20.0 * log10(abs(Y_d_res));
    bode_s.Y_fres_undamped_dB   = 20.0 * log10(abs(Y_u_res));
    bode_s.res_peak_reduction_dB= 20.0 * log10(abs(Y_u_res) / abs(Y_d_res));
    bode_s.Y_fsw_damped_dB      = 20.0 * log10(abs(Y_d_sw));
    bode_s.H_att_50Hz_dB        = 20.0 * log10(abs(H_d_50));
    bode_s.H_att_fres_dB        = 20.0 * log10(abs(H_d_res));
    bode_s.H_att_fsw_dB         = 20.0 * log10(abs(H_d_sw));
end

function val = get_opt(s, field_name, default_val)
    if isstruct(s) && isfield(s, field_name) && ~isempty(s.(field_name))
        val = s.(field_name);
    else
        val = default_val;
    end
end
