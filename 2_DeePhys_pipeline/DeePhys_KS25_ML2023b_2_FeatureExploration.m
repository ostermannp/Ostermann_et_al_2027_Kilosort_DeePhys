%% DeePhys - Script 2: Feature Exploration Pipeline

clear; clc;

% Activate DeePhys and paths
addpath('/path/to/DeePhys-main');
startup;

%% 1. Define Paths & Load FeatureStore
fsFile = '/path/to/your/output/DeePhys_Output/Condition_Name_FeatureStore.mat';
saveDir = '/path/to/your/output/DeePhys_Output/';

fprintf('Loading FeatureStore: %s...\n', fsFile);
fs = FeatureStore.load(fsFile);

fprintf('Loaded Units      : %d\n', height(fs.UnitTable));
fprintf('Loaded Recordings : %d\n', height(fs.RecordingTable));

%% 2. Analyze Column Structures
all_cols = string(fs.UnitTable.Properties.VariableNames)';
id_cols   = ["UnitID", "RecordingID"];
meta_cols = string(fs.MetadataTable.Properties.VariableNames(2:end))';

feat_cols = all_cols(~ismember(all_cols, [id_cols(:); meta_cols]));
fprintf('Found feature columns: %d total\n', numel(feat_cols));

% Separate into Child and Parent features
parent_feat_cols = feat_cols(startsWith(feat_cols, 'Parent_'));
child_feat_cols  = feat_cols(~startsWith(feat_cols, 'Parent_'));
fprintf('  -> Unit-level features (Child)   : %d\n', numel(child_feat_cols));
fprintf('  -> Higher-level features (Parent): %d\n', numel(parent_feat_cols));

%% 3. Extraction of Feature Matrices
fprintf('\n-> Extracting feature groups...\n');
[X_all, unit_ids] = fs.unitMatrix('all');
[X_act, ~]        = fs.unitMatrix('ActivityFeatures');
[X_wf, ~]         = fs.unitMatrix('WaveformFeatures');
[X_acg, ~]        = fs.unitMatrix('ACG');

fprintf('   Matrix "all"             : %d Units × %d Features\n', height(X_all), width(X_all));
fprintf('   Matrix "ActivityFeatures": %d features extracted\n', width(X_act));
fprintf('   Matrix "WaveformFeatures": %d features extracted\n', width(X_wf));
fprintf('   Matrix "ACG"             : %d features extracted\n', width(X_acg));

%% 4. Extract Network and Recording Features
[X_rec, rec_ids] = fs.recordingMatrix('all');
fprintf('   Matrix "recordingMatrix" : %d recordings × %d features\n', height(X_rec), width(X_rec));

%% 5. Plot Waveform Overlays
[X_refwf, ~] = fs.unitMatrix('ReferenceWaveform');
if width(X_refwf) > 0
    wf_mat = X_refwf.Variables;
    
    % Select a maximum of 50 units
    n_plot = min(50, height(wf_mat));
    
    % Time axis in milliseconds (2.5 ms total window across 500 interpolated samples)
    t_ms = linspace(0, 2.5, size(wf_mat, 2));
    
    figure('Color', 'w', 'Name', 'Waveform Overlays');
    plot(t_ms, wf_mat(1:n_plot, :)', 'Color', [0 0 0 0.25], 'LineWidth', 1.5);
    
    % End X-axis exactly at 2.5 ms
    xlim([0 2.5]);
    
    grid on;
    xlabel('Time (ms)', 'FontSize', 11, 'FontWeight', 'bold');
    ylabel('Normalized Amplitude', 'FontSize', 11, 'FontWeight', 'bold');
    title(sprintf('Reference Waveforms (first %d of %d DRG units)', n_plot, height(wf_mat)), 'FontSize', 13);
    
    % Save as PNG
    saveas(gcf, fullfile(saveDir, 'DRG_Waveform_Overlays.png'));
    
    % Save as PDF
    exportgraphics(gcf, fullfile(saveDir, 'DRG_Waveform_Overlays.pdf'), 'ContentType', 'vector');
    fprintf('-> Waveform plot saved.\n');
else
    warning('No reference waveforms found in FeatureStore.');
end


%% 6. Plot ACG Distributions (Autocorrelations)
if width(X_acg) > 0
    acg_mat = X_acg.Variables;
    n_bins  = width(X_acg);
    lag_ms  = linspace(-100, 100, n_bins);
    
    figure('Color', 'w', 'Name', 'ACG Distributions');
    imagesc(lag_ms, 1:height(acg_mat), acg_mat);
    colormap(jet);
    xlabel('Lag (ms)', 'FontSize', 11, 'FontWeight', 'bold');
    ylabel('Neuron - Unit Index', 'FontSize', 11, 'FontWeight', 'bold');
    colorbar;
    
    % Save as PNG
    saveas(gcf, fullfile(saveDir, 'DRG_ACG_Distributions.png'));
    
    % Save as PDF
    exportgraphics(gcf, fullfile(saveDir, 'DRG_ACG_Distributions.pdf'), 'ContentType', 'vector');
    fprintf('-> ACG distribution plot saved.\n');

else
    warning('No ACG data found in FeatureStore.');
end


%% 7. Break Down Firing Rate Distribution by Replicate (ChipID)
% Changed from 'Replicate' to 'ChipID' to match the loading loop in Script 1
if ismember('ChipID', string(fs.UnitTable.Properties.VariableNames))
    
    % Retrieve unique chip names (e.g., MaxOne_Chip_Rep1, etc.)
    replicates = unique(string(fs.UnitTable.ChipID));
    fr_col = 'FiringRate';
    
    if ismember(fr_col, X_act.Properties.VariableNames)
        figure('Color', 'w', 'Name', 'Firing Rate by ChipID'); 
        hold on;
        
        for r = 1:numel(replicates)
            % Filter mask cleanly by ChipID
            mask = string(fs.UnitTable.ChipID) == replicates(r);
            
            % Histogram plot
            histogram(X_act.(fr_col)(mask), 'BinWidth', 0.1, 'Normalization', 'count', ...
                'DisplayName', char(replicates(r)), 'FaceAlpha', 0.5);
        end
        hold off;
        grid on;
        xlabel('Mean Firing Rate (Hz)', 'FontSize', 11, 'FontWeight', 'bold');
        ylabel('Number of Neurons', 'FontSize', 11, 'FontWeight', 'bold');
        legend('Location', 'best', 'Interpreter', 'none'); % 'none' prevents TeX formatting issues with underscores
        title('Firing Rate Distribution by Replicate', 'FontSize', 13);
        
        % Save as PNG
        saveas(gcf, fullfile(saveDir, 'DRG_FiringRate_by_Replicate.png'));

        % Save as PDF
        exportgraphics(gcf, fullfile(saveDir, 'DRG_FiringRate_by_Replicate.pdf'), 'ContentType', 'vector');
        fprintf('-> Firing rate histogram saved successfully.\n');

    else
        warning('The column FiringRate was not found in X_act.');
    end
else
    warning('The metadata column "ChipID" does not exist in UnitTable. Plot aborted.');
end

%% 8. Check for Missing Values (NaNs) Before Phenotyping
X_mat = table2array(fs.unitMatrix('all'));
nan_frac_col = mean(isnan(X_mat), 1);
nan_frac_row = mean(isnan(X_mat), 2);
fprintf('\n--- Missing Value Analysis ---\n');
fprintf('Features with more than 10%% NaN: %d / %d\n', sum(nan_frac_col > 0.1), numel(nan_frac_col));
fprintf('Units with at least one NaN: %d / %d\n', sum(nan_frac_row > 0), numel(nan_frac_row));

fprintf('\n==================================================\n');
fprintf('SCRIPT 2 COMPLETED SUCCESSFULLY!\n');
fprintf('Plots have been saved in the DeePhys_Output folder.\n');
fprintf('==================================================\n');
