%% DeePhys - Script 3: Phenotype and Cluster Analysis

clear; clc;

% Activate DeePhys and paths
addpath('/path/to/DeePhys-main');
startup;


%% 1. Define Paths & Load Processors
saveDir = '/path/to/your/output/DeePhys_Output/';

proc_paths = { ...
    fullfile(saveDir, 'RecordingProcessor_Condition_Name_Rep1.mat'), ...
    fullfile(saveDir, 'RecordingProcessor_Condition_Name_Rep2.mat'), ...
    fullfile(saveDir, 'RecordingProcessor_Condition_Name_Rep3.mat') ...
};

fprintf('Loading RecordingProcessors into memory...\n');
procs = RecordingProcessor.loadMany(proc_paths);

%% 2. Build Experiment Object
fprintf('Creating DeePhys Experiment class...\n');
exp = Experiment.fromProcessors(procs);

% Verify structure
fprintf('Units in experiment: %d neurons\n', height(exp.FeatureStore.UnitTable));

%% 3. Unit-Level Dimensionality Reduction via UMAP
fprintf('\nComputing UMAP at unit level...\n');

opts_umap = struct();
opts_umap.Method       = 'UMAP';
opts_umap.FeatureGroups = 'all'; 

exp.reduce('Unit', opts_umap);

reduction = exp.Results.DimReduction.Unit.UMAP;
embedding = reduction.Reduction;

%% 3b. Safe K-Means Clustering on Purely Numeric Columns
fprintf('Computing K-Means clustering directly via MATLAB (Seurat-style)...\n');

% Retrieve column names
allVars = exp.FeatureStore.UnitTable.Properties.VariableNames;

% Metadata variables to exclude
metaVars = {'UnitID', 'UID', 'ChipID', 'RecordingID', 'Channel', 'ChannelID', 'Position', 'Template', 'Waveform'};
potentialFeatures = setdiff(allVars, metaVars);

% Loop to keep ONLY columns that are numeric and one-dimensional
validFeatureIdx = false(size(potentialFeatures));
for v = 1:numel(potentialFeatures)
    colData = exp.FeatureStore.UnitTable.(potentialFeatures{v});
    if isnumeric(colData) && ismatrix(colData) && size(colData, 2) == 1
        validFeatureIdx(v) = true;
    end
end
featureVars = potentialFeatures(validFeatureIdx);

% Convert to matrix
featureMatrix = table2array(exp.FeatureStore.UnitTable(:, featureVars));

% Data cleaning: replace NaN values with 0
featureMatrix(isnan(featureMatrix)) = 0;

% Z-score normalization
featureMatrix_norm = zscore(featureMatrix);

% =========================================================================
% AUTOMATIC CLUSTER NUMBER ESTIMATION & K-MEANS CLUSTERING
% =========================================================================
fprintf('Automatically estimating optimal number of clusters (Silhouette criterion)...\n');

max_k = 10;
eva = evalclusters(featureMatrix_norm, 'kmeans', 'silhouette', 'KList', 2:max_k);

% Automatically select the mathematically optimal number of clusters
num_clusters = eva.OptimalK; 
fprintf('-> The optimal number of clusters based on your data is: %d\n', num_clusters);

% Execute K-Means with the dynamically determined number of clusters
rng(42); % Seed for reproducibility
[kmeans_idx, ~] = kmeans(featureMatrix_norm, num_clusters, 'Replicates', 5);

cluster_tags = "Cluster " + string(kmeans_idx);
% =========================================================================

%% 4. Visualization by Replicates (Without Overlapping Legend)
if ~isempty(embedding) && size(embedding, 2) >= 2
    fprintf('Generating UMAP scatter plot (by replicates)...\n');

    labels = string(exp.FeatureStore.UnitTable.ChipID);
    labels = strrep(labels, 'MaxOne_Chip_', ''); 
    
    % Define unique labels and color palette (identical for plot & legend!)
    unique_labels = unique(labels, 'sorted'); 
    num_reps = numel(unique_labels);
    rep_colors = lines(num_reps);

    % 1. MAIN PLOT WITHOUT LEGEND ('off' at the end of gscatter)
    fig_main = figure('Color', 'w', 'Position', [100, 100, 800, 600], 'Name', 'UMAP by Replicates');
    gscatter(embedding(:,1), embedding(:,2), labels, rep_colors, '.', 25, 'off');
    
    grid on; box on;
    xlabel('UMAP Dimension 1', 'FontSize', 12, 'FontWeight', 'bold');
    ylabel('UMAP Dimension 2', 'FontSize', 12, 'FontWeight', 'bold');
    title('DeePhys DRG Unit UMAP (Colored by Replicates)', 'FontSize', 14);
    
    % Save main plot (PNG & PDF)
    saveas(fig_main, fullfile(saveDir, 'DRG_Neurons_UMAP_by_Replikat.png'));
    exportgraphics(fig_main, fullfile(saveDir, 'DRG_Neurons_UMAP_by_Replikat.pdf'), 'ContentType', 'vector');

    % 2. SEPARATE FIGURE ONLY FOR THE LEGEND (No clipping!)
    fprintf('Generating separate legend file for replicates...\n');
    
    fig_leg = figure('Color', 'w', 'Position', [100, 100, 1000, 800], 'Name', 'Legend Replicates');
    ax_leg = axes(fig_leg, 'Position', [0.05, 0.05, 0.9, 0.9]);
    hold(ax_leg, 'on');
    
    % Create invisible dummy plots for each entry
    h_dummy = gobjects(num_reps, 1);
    for i = 1:num_reps
        h_dummy(i) = plot(ax_leg, NaN, NaN, '.', 'Color', rep_colors(i, :), 'MarkerSize', 25);
    end
    
    % Hide axes completely
    axis(ax_leg, 'off');
    
    % Create legend (4 columns -> compact and clear)
    lgd = legend(ax_leg, h_dummy, cellstr(unique_labels), ...
        'Location', 'north', ...
        'NumColumns', 4, ...
        'FontSize', 9, ...
        'Box', 'on');

    
    % Force MATLAB to calculate the exact pixel dimensions of the legend
    drawnow; 
    lgd.Units = 'pixels';
    leg_pos = lgd.Position;
    
    % Adjust figure size precisely to legend size + 20 pixels padding
    padding = 20;
    fig_leg.Position = [100, 100, leg_pos(3) + 2*padding, leg_pos(4) + 2*padding];
    lgd.Position = [padding, padding, leg_pos(3), leg_pos(4)];
    drawnow;
    
    % Save legend separately
    exportgraphics(fig_leg, fullfile(saveDir, 'DRG_Neurons_UMAP_by_Replikat_Legende.png'), 'Resolution', 300);
    exportgraphics(fig_leg, fullfile(saveDir, 'DRG_Neurons_UMAP_by_Replikat_Legende.pdf'), 'ContentType', 'vector');

    %% 4b. Visualization by Biological Clusters
    fprintf('Generating UMAP scatter plot (by biological clusters)...\n');
    
    figure('Color', 'w', 'Position', [150, 150, 800, 600], 'Name', 'UMAP by Clusters');
    gscatter(embedding(:,1), embedding(:,2), cluster_tags, lines(num_clusters), '.', 25, 'on');
    
    grid on; box on;
    xlabel('UMAP Dimension 1', 'FontSize', 12, 'FontWeight', 'bold');
    ylabel('UMAP Dimension 2', 'FontSize', 12, 'FontWeight', 'bold');
    title(sprintf('DeePhys DRG Unit UMAP (Colored by %d Feature Clusters)', num_clusters), 'FontSize', 14);
    legend('Location', 'best');
    
    plotFileClusters = fullfile(saveDir, 'DRG_Neurons_UMAP_by_Biochemical_Clusters.png');
    saveas(gcf, plotFileClusters);
    exportgraphics(gcf, fullfile(saveDir, 'DRG_Neurons_UMAP_by_Biochemical_Clusters.pdf'), 'ContentType', 'vector');
    fprintf('-> Biological cluster UMAP plot saved to: %s\n', plotFileClusters);
else
    error('UMAP coordinates could not be computed.');
end

    %% 4c. Second Silhouette Optimization & UMAP Purely on the 22 investigator-curated Biological Features
    fprintf('\n--- Starting secondary analysis purely on the 22 export features ---\n');
    
    % 1. Extract and normalize ONLY the 22 biological values
    features_22 = { ...
        'FiringRate', 'MeanInterSpikeInterval', 'VarianceInterSpikeInterval', ...
        'CVInterSpikeInterval', 'CV2InterSpikeInterval', 'LocalVariation', ...
        'RevisedLocalVariation', 'FanoFactor', 'PartialAutocorrelation', ...
        'ISIBimodality', 'AUC_peak_1', 'AUC_trough', 'AUC_peak_2', ...
        'Rise', 'Decay', 'HalfWidth', 'Asymmetry', 'T2Pdelay', ...
        'T2Pratio', 'RegularityFrequency', 'RegularityMagnitude', 'RegularityFit' ...
    };
    valid_idx_22 = cellfun(@(v) any(strcmp(exp.FeatureStore.UnitTable.Properties.VariableNames, v)), features_22);
    matrix_22 = table2array(exp.FeatureStore.UnitTable(:, features_22(valid_idx_22)));
    matrix_22(isnan(matrix_22)) = 0;
    matrix_22_norm = zscore(matrix_22);
    
    % 2. Calculate the second Silhouette score (independent of the first)
    fprintf('Estimating optimal number of clusters for the 22 features...\n');
    max_k_22 = 10;
    eva_22 = evalclusters(matrix_22_norm, 'kmeans', 'silhouette', 'KList', 2:max_k_22);
    num_clusters_22 = eva_22.OptimalK; 
    fprintf('-> The optimal number of clusters for the 22 features is: %d\n', num_clusters_22);
    
    % 3. Execute K-Means with the newly found optimal number of clusters
    rng(42); % Identical seed for reproducibility
    [kmeans_22_idx, ~] = kmeans(matrix_22_norm, num_clusters_22, 'Replicates', 5);
    cluster_22_tags = "22-Feat Cluster " + string(kmeans_22_idx);
    
    % 4. Plot new UMAP – uses EXACTLY the same coordinates as before (no shape change)
    fprintf('Generating UMAP scatter plot (colored by 22-feature clusters)...\n');
    figure('Color', 'w', 'Position', [150, 150, 800, 600], 'Name', 'UMAP by 22-Feature Clusters');
    gscatter(embedding(:,1), embedding(:,2), cluster_22_tags, lines(num_clusters_22), '.', 25, 'on');
    
    grid on; box on;
    xlabel('UMAP Dimension 1', 'FontSize', 12, 'FontWeight', 'bold');
    ylabel('UMAP Dimension 2', 'FontSize', 12, 'FontWeight', 'bold');
    title(sprintf('DeePhys DRG Unit UMAP (Colored by %d Clusters from 22 Core Features)', num_clusters_22), 'FontSize', 12);
    legend('Location', 'best');
    
    % Save graphics
    plotFile22 = fullfile(saveDir, 'DRG_Neurons_UMAP_22Biological.png');
    saveas(gcf, plotFile22);
    exportgraphics(gcf, fullfile(saveDir, 'DRG_Neurons_UMAP_22Biological.pdf'), 'ContentType', 'vector');
    
    % 5. Export the corresponding CSV table for the 22 values separately
    eva_table_22 = table(eva_22.InspectedK', eva_22.CriterionValues', ...
        'VariableNames', {'K_Clusters', 'Silhouette_Score'});
    csvFileName22 = fullfile(saveDir, 'Silhouette_Evaluation_Results_22Biological.csv');
    writetable(eva_table_22, csvFileName22);
    fprintf('-> 22-feature results saved as CSV to:\n   %s\n', csvFileName22);

%% 5. Recording-Level PCA (Comparison of Replicates)
fprintf('\nComputing PCA at recording level...\n');
exp.reduce('Recording', struct('Method', 'PCA'));

pca_result = exp.Results.DimReduction.Recording.PCA;
rec_embedding = pca_result.Reduction;

if ~isempty(rec_embedding)
    rec_labels = repmat("Rep", height(exp.FeatureStore.RecordingTable), 1) + string(1:height(exp.FeatureStore.RecordingTable))';
    
    % FIXED: Comma syntax error resolved, position values entered
    figure('Color', 'w', 'Position', [200, 200, 600, 500], 'Name', 'Network PCA');
    gscatter(rec_embedding(:,1), rec_embedding(:,2), rec_labels, lines(numel(unique(rec_labels))), 's', 12, 'on');
    grid on; box on;
    xlabel('PC 1', 'FontSize', 11, 'FontWeight', 'bold');
    ylabel('PC 2', 'FontSize', 11, 'FontWeight', 'bold');
    title('PCA of Network Features (Replicates)', 'FontSize', 13);
    legend('Location', 'best');
    
    saveas(gcf, fullfile(saveDir, 'DRG_Network_PCA.png'));
end

%% 6. Display Silhouette Scores & Save as CSV
fprintf('\n============================================================\n');
fprintf('   SILHOUETTE EVALUATION RESULTS (DETAILS)\n');
fprintf('============================================================\n');

% Create a clean table from the evalclusters results
eva_table = table(eva.InspectedK', eva.CriterionValues', ...
    'VariableNames', {'K_Clusters', 'Silhouette_Score'});
disp(eva_table);

fprintf('-> Maximum cluster separation at k = %d with a score of %.4f\n', ...
    eva.OptimalK, eva.CriterionValues(eva.OptimalK - 1));

% Define path and export as CSV
csvFileName = fullfile(saveDir, 'Silhouette_Evaluation_Results.csv');
writetable(eva_table, csvFileName);
fprintf('-> Silhouette results successfully saved as CSV to:\n   %s\n', csvFileName);

%% 7. Save Cluster Assignment for Script 4
fprintf('\nSaving cluster assignment for Script 4...\n');

repClean = strrep(string(exp.FeatureStore.UnitTable.ChipID), 'MaxOne_Chip_', '');

clusterMappingTable = table();
clusterMappingTable.UnitID    = exp.FeatureStore.UnitTable.UnitID;
clusterMappingTable.Replicate = repClean;
clusterMappingTable.Cluster   = cluster_tags; % Contains "Cluster 1", "Cluster 2", etc.

clusterMapFile = fullfile(saveDir, 'DRG_Unit_Cluster_Mapping.mat');
save(clusterMapFile, 'clusterMappingTable');
fprintf('-> Saved to: %s\n', clusterMapFile);

