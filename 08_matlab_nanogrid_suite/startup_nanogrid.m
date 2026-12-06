function [suite_root, repo_root] = startup_nanogrid(quiet)
% STARTUP_NANOGRID Configure MATLAB/Octave path for the Leela Palace Nanogrid Suite.
%
% Usage:
%   startup_nanogrid;
%   [suite_root, repo_root] = startup_nanogrid();
%   [suite_root, repo_root] = startup_nanogrid(true);  % quiet mode
%
% Adds 08_matlab_nanogrid_suite and all its modular subdirectories to the
% active MATLAB R2022b+ or GNU Octave search path relative to this file.
%
% Compatible with both MATLAB R2022b+ and GNU Octave (pure .m code).

    if nargin < 1 || isempty(quiet)
        quiet = false;
    end

    suite_root = fileparts(mfilename('fullpath'));
    repo_root  = fileparts(suite_root);

    subdirs = { ...
        'config', ...
        fullfile('subsystems', 'solar_pv'), ...
        fullfile('subsystems', 'wind_vawt'), ...
        fullfile('subsystems', 'bess_lfp'), ...
        fullfile('subsystems', 'phs_pool'), ...
        fullfile('subsystems', 'vsc_grid_islanding'), ...
        'system_studies', ...
        'simulink', ...
        'tests' ...
    };

    addpath(suite_root);
    added_count = 1;

    for k = 1:numel(subdirs)
        sub_path = fullfile(suite_root, subdirs{k});
        if exist(sub_path, 'dir') == 7
            addpath(sub_path);
            added_count = added_count + 1;
        end
    end

    if ~quiet
        if exist('OCTAVE_VERSION', 'builtin') ~= 0
            runtime_str = ['GNU Octave ' version];
        else
            runtime_str = ['MATLAB ' version];
        end
        fprintf('Leela Palace Nanogrid MATLAB Suite initialized (%s).\n', runtime_str);
        fprintf('  Suite root : %s (%d paths added)\n', suite_root, added_count);
        fprintf('  Repo root  : %s\n', repo_root);
    end
end
