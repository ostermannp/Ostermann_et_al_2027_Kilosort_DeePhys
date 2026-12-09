%% DeePhys - Script 1: Data Processing

clear; clc;

% Activate DeePhys and paths
addpath('/path/to/DeePhys-main');
startup; 

%% 1. Define Paths & Setup
basePath = '/path/to/your/data/';

repPaths = { ...
    [basePath, 'Condition_A\SpikeInterface_Data\Replicate_01\kilosort2_5_output\sorter_output'], ...
    [basePath, 'Condition_A\SpikeInterface_Data\Replicate_02\kilosort2_5_output\sorter_output'], ...
    [basePath, 'Condition_B\SpikeInterface_Data\Replicate_01\kilosort2_5_output\sorter_output'] ...
};

replicateNames = { ...
    'Rep1', 'Rep2', 'Rep3' ...
};

% Extract date mapping for metadata (e.g., YYYY-MM-DD per replicate)
recDates = { ...
    '2025-01-01', '2025-01-01', ... % Condition_A replicates
    '2025-01-02' ...                % Condition_B replicate
};

conditionName  = 'Condition_Name';

saveDir = '/path/to/your/output/DeePhys_Output/';
if ~exist(saveDir, 'dir')
    mkdir(saveDir);
end

procPaths = cell(1, length(repPaths));

%% 2. DEFINE PARAMETER OVERRIDES FOR DRG NEURONS
overrides = struct();
overrides.QC = struct();
overrides.QC.N_Units      = 1;            % Accept recordings starting from 1 valid unit
overrides.QC.PowerCutoff  = 100;          % Set high to effectively disable power filter
overrides.QC.Amplitude    = [5 1000];     % Widely expand amplitude window
overrides.QC.Noise        = 25;           % Increase noise tolerance
overrides.QC.FiringRate   = [0.001 100];  % Lower firing rate threshold (0.001 Hz allows low DRG activity)

% Ignore Kilosort labels
overrides.QC.KSLabel = struct();
overrides.QC.KSLabel.Enable = false;

%% 3. Loop Over All Replicates
for i = 1:length(repPaths)
    fprintf('\n==================================================\n');
    fprintf('PROCESSING REPLICATE: %s (%s)\n', replicateNames{i}, conditionName);
    fprintf('==================================================\n');
    
    %% Metadata
    metadata = struct();
    metadata.ChipID        = ['MaxOne_Chip_', replicateNames{i}]; 
    metadata.PlatingDate   = '2025-01-01'; % Placeholder plating date (YYYY-MM-DD)
    metadata.RecordingDate = recDates{i};
    metadata.DIV           = 3;            % Set DIV
    metadata.Condition     = conditionName;
    metadata.Concentration = 0;
    
    %% Load Data
    fprintf('-> Loading Kilosort 2.5 data via SpikeData...\n');
    sd = SpikeData.fromKilosort(repPaths{i}, metadata);
    
    %% Initialize Processor WITH DRG Overrides
    fprintf('-> Initializing RecordingProcessor with relaxed QC filters...\n');
    proc = RecordingProcessor(sd, overrides); 
    
    fprintf('-> Starting automatic DeePhys pipeline (.runAll())...\n');
    proc.runAll(); 
    
    %% Save Results
    procFile = fullfile(saveDir, sprintf('RecordingProcessor_%s_%s.mat', conditionName, replicateNames{i}));
    fprintf('-> Saving processor file: %s\n', procFile);
    proc.save(procFile);
    
    procPaths{i} = procFile;
end

%% 4. Batch-Loading & FeatureStore Merging
fprintf('\n==================================================\n');
fprintf('BATCH-LOADING & MERGING\n');
fprintf('==================================================\n');

procs = RecordingProcessor.loadMany(procPaths);
fprintf('Successfully loaded %d processors.\n', numel(procs));

fprintf('\n-> Assembling combined FeatureStore...\n');
fs = FeatureStore.fromProcessors(procs);

% Verify new structure
fprintf('\n--- FeatureStore Overview (DRG Optimized) ---\n');
fprintf('UnitTable (Single-Neurons)  : %d rows × %d columns\n', height(fs.UnitTable), width(fs.UnitTable));
fprintf('RecordingTable (Network)    : %d rows × %d columns\n', height(fs.RecordingTable), width(fs.RecordingTable));
fprintf('MetadataTable (Metadata)    : %d rows × %d columns\n', height(fs.MetadataTable), width(fs.MetadataTable));

%% 5. Permanently Save FeatureStore to Disk
fsFile = fullfile(saveDir, [conditionName, '_FeatureStore.mat']);
fprintf('\n-> Saving final FeatureStore to: %s\n', fsFile);
fs.save(fsFile);

fprintf('\n==================================================\n');
fprintf('SCRIPT COMPLETED SUCCESSFULLY!\n');
fprintf('Your DRG neurons should now be visible in the UnitTable.\n');
fprintf('==================================================\n');

