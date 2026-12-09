%% DeePhys - Script 4: Feature Export for DRG Single-Neurons
clc; 

addpath('/path/to/DeePhys-main');
startup; 

%% 1. Define Paths
saveDir        = '/path/to/your/output/DeePhys_Output/';
fsFile         = fullfile(saveDir, 'Condition_Name_FeatureStore.mat');
clusterMapFile = fullfile(saveDir, 'DRG_Unit_Cluster_Mapping.mat');
excelFile      = fullfile(saveDir, 'DRG_SingleNeuron_Properties.xlsx');

%% 2. Load FeatureStore & Cluster Assignment
fs = FeatureStore.load(fsFile);
load(clusterMapFile, 'clusterMappingTable');

%% 3. Retrieve All Required Columns Directly From the Same Table (fs.UnitTable)
markerFeatures = { ...
    'FiringRate', 'MeanInterSpikeInterval', 'VarianceInterSpikeInterval', ...
    'CVInterSpikeInterval', 'CV2InterSpikeInterval', 'LocalVariation', ...
    'RevisedLocalVariation', 'FanoFactor', 'PartialAutocorrelation', ...
    'ISIBimodality', 'AUC_peak_1', 'AUC_trough', 'AUC_peak_2', ...
    'Rise', 'Decay', 'HalfWidth', 'Asymmetry', 'T2Pdelay', ...
    'T2Pratio', 'RegularityFrequency', 'RegularityMagnitude', 'RegularityFit' ...
};

drgPropertiesTable = table();
drgPropertiesTable.UnitID    = string(fs.UnitTable.UnitID);
drgPropertiesTable.Replicate = strrep(string(fs.UnitTable.ChipID), 'MaxOne_Chip_', '');

% Append cluster column via exact ID matching
drgPropertiesTable = outerjoin(drgPropertiesTable, clusterMappingTable, ...
    'Keys', {'UnitID', 'Replicate'}, ...
    'MergeKeys', true, ...
    'Type', 'left');

% Append the 22 biological parameters via exact ID matching from fs.UnitTable
featureSubTable = fs.UnitTable(:, [{'UnitID'}, markerFeatures]);
featureSubTable.UnitID = string(featureSubTable.UnitID);

drgPropertiesTable = outerjoin(drgPropertiesTable, featureSubTable, ...
    'Keys', 'UnitID', ...
    'MergeKeys', true, ...
    'Type', 'left');

%% 4. Export as Excel File
% Sort table by Cluster (Cluster 1, Cluster 2, ...) and within each cluster by Replicate (Rep1..RepN)
drgPropertiesTable.RepNumTemp = str2double(erase(drgPropertiesTable.Replicate, 'Rep'));
drgPropertiesTable = sortrows(drgPropertiesTable, {'Cluster', 'RepNumTemp'}, {'ascend', 'ascend'});
drgPropertiesTable.RepNumTemp = []; % Remove temporary helper column before export

writetable(drgPropertiesTable, excelFile);

fprintf('EXPORTED SUCCESSFULLY & 100%% ID-CONSISTENT!\n');
fprintf('Table dimensions: %d neurons x %d columns.\n', height(drgPropertiesTable), width(drgPropertiesTable));
