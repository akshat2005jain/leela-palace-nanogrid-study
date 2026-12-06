function data = load_leela_data(repo_root)
% LOAD_LEELA_DATA Load all canonical Leela Palace study CSV datasets using
% pure MATLAB R2022b+ and GNU Octave compatible file I/O (zero readtable/table).
%
% Usage:
%   data = load_leela_data();
%   data = load_leela_data(repo_root);
%
% Returns struct 'data' containing:
%   data.meta             - Resolved repo_root and exact CSV file paths
%   data.hourly           - 8760x1 numeric vectors from Hourly_8760_Load_Profile.csv
%   data.monthly          - 12x1 monthly vectors from Monthly_Load_Profile.csv
%   data.phs_ref          - 50-row Pool-PHS reference + by_symbol & by_id lookups
%   data.bench_ds         - 10-row x 49-col DS1/DS2/DS3/DS3-Ext KPIs + by_key lookup
%   data.ems_table        - 12-mode (M01-M12) EMS decision matrix + by_id lookup
%   data.island_scenarios - 16-scenario (IS-01..IS-16) islanding matrix + by_id lookup
%   data.sens_inputs      - 17-parameter (S01-S17) sensitivity definitions + by_id
%   data.sens_ref         - 92-run sensitivity benchmark outputs
%   data.lca_ref          - 362-record 25-yr ISO 14040/14044 LCA inventory + by_id
%
% Compatible with both MATLAB R2022b+ and GNU Octave (pure .m code).

    if nargin < 1 || isempty(repo_root)
        config_dir = fileparts(mfilename('fullpath'));
        suite_root = fileparts(config_dir);
        repo_root  = fileparts(suite_root);
    end

    files = struct();
    files.hourly           = fullfile(repo_root, '02_baseline_and_phs',    'Hourly_8760_Load_Profile.csv');
    files.monthly          = fullfile(repo_root, '02_baseline_and_phs',    'Monthly_Load_Profile.csv');
    files.phs_ref          = fullfile(repo_root, '02_baseline_and_phs',    'PHS_Design_Calculations.csv');
    files.bench_ds         = fullfile(repo_root, '03_homer_technoecon',    'DS1_DS2_DS3_Comparison.csv');
    files.ems_table        = fullfile(repo_root, '04_simulink_control_ems','EMS_Decision_Table.csv');
    files.island_scenarios = fullfile(repo_root, '04_simulink_control_ems','Islanding_Test_Scenarios.csv');
    files.sens_inputs      = fullfile(repo_root, '03_homer_technoecon',    'Sensitivity_Analysis_Inputs.csv');
    files.sens_ref         = fullfile(repo_root, '03_homer_technoecon',    'Sensitivity_Analysis_Results.csv');
    files.lca_ref          = fullfile(repo_root, '05_lca_environmental',   'LCA_Assumptions_and_Results.csv');

    fkeys = fieldnames(files);
    for k = 1:numel(fkeys)
        fpath = files.(fkeys{k});
        if exist(fpath, 'file') ~= 2
            error('load_leela_data:MissingFile', 'Canonical CSV not found: %s', fpath);
        end
    end

    data = struct();
    data.meta = struct('repo_root', repo_root, 'files', files);

    data.hourly           = load_hourly_csv(files.hourly);
    data.monthly          = load_monthly_csv(files.monthly);
    data.phs_ref          = load_phs_ref_csv(files.phs_ref);
    data.bench_ds         = load_bench_ds_csv(files.bench_ds);
    data.ems_table        = load_ems_table_csv(files.ems_table);
    data.island_scenarios = load_island_scenarios_csv(files.island_scenarios);
    data.sens_inputs      = load_sens_inputs_csv(files.sens_inputs);
    data.sens_ref         = load_sens_ref_csv(files.sens_ref);
    data.lca_ref          = load_lca_ref_csv(files.lca_ref);
end

% =========================================================================
% DATASET-SPECIFIC LOADERS
% =========================================================================

function h = load_hourly_csv(csv_path)
    fid = fopen(csv_path, 'r');
    if fid == -1
        error('load_leela_data:OpenFailed', 'Cannot open %s', csv_path);
    end
    fgetl(fid); % Skip header row
    cols = textscan(fid, '%f%f%f%f%s%s%f%f%f%f%f', 'Delimiter', ',');
    fclose(fid);

    n = numel(cols{1});
    if n ~= 8760
        error('load_leela_data:RowCount', 'Expected 8760 hourly rows, got %d', n);
    end

    day_type_cell   = strtrim(cols{5});
    tod_period_cell = strtrim(cols{6});

    is_weekend = double(strcmp(day_type_cell, 'Weekend'));
    tod_code   = zeros(n, 1);
    tod_code(strcmp(tod_period_cell, 'Peak'))     =  1;
    tod_code(strcmp(tod_period_cell, 'Off-Peak')) = -1;

    h = struct();
    h.n_hours      = n;
    h.hour_of_year = cols{1};
    h.month        = cols{2};
    h.day          = cols{3};
    h.day_of_year  = floor(((1:n)' - 1) / 24) + 1;
    h.hour         = cols{4};
    h.is_weekend   = is_weekend;
    h.tod_code     = tod_code;       % 0 = Normal, 1 = Peak, -1 = Off-Peak
    h.day_type     = day_type_cell;
    h.tod_period   = tod_period_cell;
    h.T_amb_C      = cols{7};
    h.GHI_Wm2      = cols{8};
    h.wind_10m_ms  = cols{9};
    h.wind_roof_ms = cols{10};
    h.load_kW      = cols{11};
end

function m = load_monthly_csv(csv_path)
    [headers, rows] = read_csv_cells(csv_path);
    n = size(rows, 1);

    m = struct();
    m.n_months              = n;
    m.headers               = headers;
    m.month_name            = rows(:, 1);
    m.month_num             = col_to_double(rows, 2);
    m.days                  = col_to_double(rows, 3);
    m.mean_temp_C           = col_to_double(rows, 4);
    m.cdd                   = col_to_double(rows, 5);
    m.energy_kWh            = col_to_double(rows, 6);
    m.daily_avg_kWh         = col_to_double(rows, 7);
    m.avg_demand_kW         = col_to_double(rows, 8);
    m.peak_demand_kW        = col_to_double(rows, 9);
    m.load_factor           = col_to_double(rows, 10);
    m.peak_demand_kVA       = col_to_double(rows, 11);
    m.billing_demand_kVA    = col_to_double(rows, 12);
    m.bill_base_INR         = col_to_double(rows, 13);
    m.bill_conservative_INR = col_to_double(rows, 14);
    m.bill_high_ppac_INR    = col_to_double(rows, 15);
    m.grid_co2_tonnes       = col_to_double(rows, 16);
end

function p = load_phs_ref_csv(csv_path)
    [headers, rows] = read_csv_cells(csv_path);
    n = size(rows, 1);

    p = struct();
    p.n_rows           = n;
    p.headers          = headers;
    p.param_id         = rows(:, 1);
    p.category         = rows(:, 2);
    p.parameter        = rows(:, 3);
    p.symbol           = rows(:, 4);
    p.units            = rows(:, 5);
    p.case1            = col_to_double(rows, 6);
    p.case2            = col_to_double(rows, 7);
    p.case3            = col_to_double(rows, 8);
    p.formula_or_basis = rows(:, 9);
    p.data_class       = rows(:, 10);

    p.by_symbol = struct('case1', struct(), 'case2', struct(), 'case3', struct());
    p.by_id     = struct();
    for r = 1:n
        sym_key = sanitize_field_name(p.symbol{r});
        p.by_symbol.case1.(sym_key) = p.case1(r);
        p.by_symbol.case2.(sym_key) = p.case2(r);
        p.by_symbol.case3.(sym_key) = p.case3(r);

        id_key = sanitize_field_name(p.param_id{r});
        p.by_id.(id_key) = struct( ...
            'param_id',  p.param_id{r}, ...
            'parameter', p.parameter{r}, ...
            'symbol',    p.symbol{r}, ...
            'units',     p.units{r}, ...
            'case1',     p.case1(r), ...
            'case2',     p.case2(r), ...
            'case3',     p.case3(r) ...
        );
    end
end

function b = load_bench_ds_csv(csv_path)
    [headers, rows] = read_csv_cells(csv_path);
    n_rows = size(rows, 1);
    n_cols = numel(headers);

    b = struct();
    b.n_rows  = n_rows;
    b.headers = headers;

    text_cols = {'Architecture', 'Configuration', 'Dispatch_Strategy'};
    col_fields = cell(1, n_cols);
    is_text    = false(1, n_cols);

    for c = 1:n_cols
        fn = sanitize_field_name(headers{c});
        col_fields{c} = fn;
        if any(strcmp(headers{c}, text_cols))
            is_text(c) = true;
            b.(fn) = rows(:, c);
        else
            b.(fn) = col_to_double(rows, c);
        end
    end

    % Build clean short-key row lookup (immune to UTF-8 em-dash variations)
    b.by_key = struct();
    for r = 1:n_rows
        arch = rows{r, 1};
        key  = map_ds_arch_key(arch, r);
        rec  = struct();
        for c = 1:n_cols
            fn = col_fields{c};
            if is_text(c)
                rec.(fn) = b.(fn){r};
            else
                rec.(fn) = b.(fn)(r);
            end
        end
        b.by_key.(key) = rec;
    end
end

function e = load_ems_table_csv(csv_path)
    [headers, rows] = read_csv_cells(csv_path);
    n_rows = size(rows, 1);
    n_cols = numel(headers);

    e = struct();
    e.n_modes = n_rows;
    e.headers = headers;
    col_fields = cell(1, n_cols);
    for c = 1:n_cols
        fn = sanitize_field_name(headers{c});
        col_fields{c} = fn;
        e.(fn) = rows(:, c);
    end

    e.by_id = struct();
    for r = 1:n_rows
        id_key = sanitize_field_name(rows{r, 1});
        rec = struct();
        for c = 1:n_cols
            rec.(col_fields{c}) = rows{r, c};
        end
        e.by_id.(id_key) = rec;
    end
end

function s = load_island_scenarios_csv(csv_path)
    [headers, rows] = read_csv_cells(csv_path);
    n_rows = size(rows, 1);
    n_cols = numel(headers);

    num_cols = { ...
        'Delta_P_pct', 'Delta_Q_pct', 'Load_Unbalance_pct', ...
        'RLC_Quality_Factor_Qf', 'Expected_Peak_ROCOF_Hz_s', ...
        'Expected_Peak_VUI_pct', 'Expected_Delta_VUI_pct', ...
        'Expected_V1_pu', 'Max_Allowed_Clearing_Time_s', ...
        'Target_Detection_Time_ms' ...
    };

    s = struct();
    s.n_scenarios = n_rows;
    s.headers     = headers;
    col_fields    = cell(1, n_cols);
    is_num        = false(1, n_cols);

    for c = 1:n_cols
        fn = sanitize_field_name(headers{c});
        col_fields{c} = fn;
        if any(strcmp(headers{c}, num_cols))
            is_num(c) = true;
            s.(fn) = col_to_double(rows, c);
        else
            s.(fn) = rows(:, c);
        end
    end

    s.by_id = struct();
    for r = 1:n_rows
        id_key = sanitize_field_name(rows{r, 1});
        rec = struct();
        for c = 1:n_cols
            fn = col_fields{c};
            if is_num(c)
                rec.(fn) = s.(fn)(r);
            else
                rec.(fn) = s.(fn){r};
            end
        end
        s.by_id.(id_key) = rec;
    end
end

function si = load_sens_inputs_csv(csv_path)
    [headers, rows] = read_csv_cells(csv_path);
    n_rows = size(rows, 1);
    n_cols = numel(headers);

    si = struct();
    si.n_params = n_rows;
    si.headers  = headers;
    col_fields  = cell(1, n_cols);
    for c = 1:n_cols
        fn = sanitize_field_name(headers{c});
        col_fields{c} = fn;
        si.(fn) = rows(:, c);
    end

    si.by_id = struct();
    for r = 1:n_rows
        id_key = sanitize_field_name(rows{r, 1});
        rec = struct();
        for c = 1:n_cols
            rec.(col_fields{c}) = rows{r, c};
        end
        si.by_id.(id_key) = rec;
    end
end

function sr = load_sens_ref_csv(csv_path)
    [headers, rows] = read_csv_cells(csv_path);
    n_rows = size(rows, 1);
    n_cols = numel(headers);

    text_cols = { ...
        'Parameter_ID', 'Parameter_Name', 'Units', ...
        'Base_Value', 'Sweep_Value', 'Engineering_Note' ...
    };

    sr = struct();
    sr.n_runs  = n_rows;
    sr.headers = headers;
    for c = 1:n_cols
        fn = sanitize_field_name(headers{c});
        if any(strcmp(headers{c}, text_cols))
            sr.(fn) = rows(:, c);
        else
            sr.(fn) = col_to_double(rows, c);
        end
    end
end

function lca = load_lca_ref_csv(csv_path)
    [headers, rows] = read_csv_cells(csv_path);
    n_rows = size(rows, 1);

    lca = struct();
    lca.n_records            = n_rows;
    lca.headers              = headers;
    lca.Record_ID            = rows(:, 1);
    lca.Section              = rows(:, 2);
    lca.Category             = rows(:, 3);
    lca.Architecture_or_Item = rows(:, 4);
    lca.Parameter_Name       = rows(:, 5);
    lca.Value_str            = rows(:, 6);
    lca.Value                = col_to_double(rows, 6);
    lca.Units                = rows(:, 7);
    lca.Formula_or_Reference = rows(:, 8);
    lca.Data_Class           = rows(:, 9);

    lca.by_id = struct();
    for r = 1:n_rows
        id_key = sanitize_field_name(lca.Record_ID{r});
        lca.by_id.(id_key) = struct( ...
            'Record_ID',            lca.Record_ID{r}, ...
            'Section',              lca.Section{r}, ...
            'Category',             lca.Category{r}, ...
            'Architecture_or_Item', lca.Architecture_or_Item{r}, ...
            'Parameter_Name',       lca.Parameter_Name{r}, ...
            'Value',                lca.Value(r), ...
            'Value_str',            lca.Value_str{r}, ...
            'Units',                lca.Units{r}, ...
            'Formula_or_Reference', lca.Formula_or_Reference{r}, ...
            'Data_Class',           lca.Data_Class{r} ...
        );
    end
end

% =========================================================================
% RFC-4180 CSV PARSING & SANITIZATION HELPERS (MATLAB + OCTAVE COMPATIBLE)
% =========================================================================

function [headers, rows] = read_csv_cells(csv_path)
    fid = fopen(csv_path, 'r');
    if fid == -1
        error('load_leela_data:OpenFailed', 'Cannot open %s', csv_path);
    end

    hdr_line = fgetl(fid);
    if ~ischar(hdr_line)
        fclose(fid);
        error('load_leela_data:EmptyFile', 'CSV file is empty: %s', csv_path);
    end

    % Strip UTF-8 BOM (0xEF 0xBB 0xBF) if present
    if length(hdr_line) >= 3 && ...
       double(hdr_line(1)) == 239 && double(hdr_line(2)) == 187 && double(hdr_line(3)) == 191
        hdr_line = hdr_line(4:end);
    end

    headers = parse_csv_line(hdr_line);
    n_cols  = numel(headers);
    for c = 1:n_cols
        headers{c} = strtrim(headers{c});
    end

    raw_rows = {};
    r_idx = 0;
    while true
        line = fgetl(fid);
        if ~ischar(line)
            break;
        end
        trimmed = strip_crlf(line);
        if isempty(strtrim(trimmed))
            continue;
        end
        fields = parse_csv_line(trimmed);
        if numel(fields) < n_cols
            fields(end + 1 : n_cols) = {''};
        elseif numel(fields) > n_cols
            fields = fields(1:n_cols);
        end
        r_idx = r_idx + 1;
        raw_rows(r_idx, 1:n_cols) = fields; %#ok<AGROW>
    end
    fclose(fid);

    if r_idx == 0
        rows = cell(0, n_cols);
    else
        rows = raw_rows;
    end
end

function line = strip_crlf(line)
    while ~isempty(line) && (line(end) == char(13) || line(end) == char(10))
        line(end) = [];
    end
end

function fields = parse_csv_line(line)
    line = strip_crlf(line);
    dq = char(34);
    if isempty(strfind(line, dq))
        fields = strsplit(line, ',', 'CollapseDelimiters', false);
        return;
    end
    n = length(line);
    fields = {};
    buf = '';
    in_quotes = false;
    idx = 1;
    col = 1;

    while idx <= n
        ch = line(idx);
        if in_quotes
            if ch == dq
                if idx < n && line(idx + 1) == dq
                    buf(end + 1) = dq; %#ok<AGROW>
                    idx = idx + 2;
                    continue;
                else
                    in_quotes = false;
                end
            else
                buf(end + 1) = ch; %#ok<AGROW>
            end
        else
            if ch == dq
                in_quotes = true;
            elseif ch == ','
                fields{col} = buf; %#ok<AGROW>
                col = col + 1;
                buf = '';
            else
                buf(end + 1) = ch; %#ok<AGROW>
            end
        end
        idx = idx + 1;
    end
    fields{col} = buf;
end

function vec = col_to_double(rows, col_idx)
    n = size(rows, 1);
    vec = zeros(n, 1);
    for r = 1:n
        vec(r) = parse_num_str(rows{r, col_idx});
    end
end

function val = parse_num_str(s)
    s = strtrim(s);
    if isempty(s) || strcmpi(s, 'N/A') || strcmpi(s, 'NaN')
        val = NaN;
    elseif strcmpi(s, 'INF_NO_PAYBACK') || strcmpi(s, 'Inf') || strcmpi(s, '+Inf')
        val = Inf;
    elseif strcmpi(s, '-Inf')
        val = -Inf;
    else
        val = str2double(s);
    end
end

function fname = sanitize_field_name(raw)
    s = strtrim(raw);
    fname = regexprep(s, '[^A-Za-z0-9_]', '_');
    fname = regexprep(fname, '_+', '_');
    if isempty(fname)
        fname = 'field';
    end
    if fname(1) >= '0' && fname(1) <= '9'
        fname = ['f_' fname];
    end
    if length(fname) > 1 && fname(end) == '_'
        fname = fname(1:end - 1);
    end
    if length(fname) > 63
        fname = fname(1:63);
    end
end

function key = map_ds_arch_key(arch, row_idx)
    if strncmp(arch, 'Grid-Only', 9)
        key = 'Grid_Only';
    elseif strncmp(arch, 'PV-Only', 7)
        key = 'PV_Only';
    elseif strncmp(arch, 'DS1 (HPD', 8)
        key = 'DS1_HPD';
    elseif strncmp(arch, 'DS1 (LF', 7)
        key = 'DS1_LF';
    elseif strncmp(arch, 'DS1 (CC', 7)
        key = 'DS1_CC';
    elseif strncmp(arch, 'DS2 (HPD', 8)
        key = 'DS2_HPD';
    elseif strncmp(arch, 'DS3 (HPD', 8)
        key = 'DS3_HPD';
    elseif strncmp(arch, 'DS3 (LF', 7)
        key = 'DS3_LF';
    elseif strncmp(arch, 'DS3 (CC', 7)
        key = 'DS3_CC';
    elseif strncmp(arch, 'DS3-Ext', 7)
        key = 'DS3_Ext_HPD';
    else
        key = sprintf('Row_%02d', row_idx);
    end
end
