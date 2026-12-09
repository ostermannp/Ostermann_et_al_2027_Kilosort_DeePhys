import os
import gc
from pathlib import Path
import spikeinterface as si
import spikeinterface.extractors as se
import spikeinterface.sorters as ss

# ==========================================
# 1. USER CONFIGURATION (MODIFY THIS SECTION)
# ==========================================
# Path to your local Kilosort 2.5 repository
KILOSORT_PATH = os.path.expanduser("~/Kilosort2.5")

# Path to your MATLAB installation (required if multiple MATLAB versions exist)
MATLAB_BIN_DIR = "/usr/local/MATLAB/R2023b/bin"

# List of raw Maxwell Biosystems (.raw.h5) recording files to process
recording_files = [
    Path("/path/to/your/data/experiment_01/Network/000001/data.raw.h5"),
    Path("/path/to/your/data/experiment_02/Network/000002/data.raw.h5"),
    # Add additional recording paths here...
]

# Maxwell recording stream and recording identifiers
STREAM_ID = "well000"
REC_NAME = "rec0000"


# ==========================================
# 2. ENVIRONMENT SETUP
# ==========================================
# Register Kilosort 2.5 path in SpikeInterface
ss.Kilosort2_5Sorter.set_kilosort2_5_path(KILOSORT_PATH)

# Prepend the specified MATLAB version to the system PATH for this session
os.environ["PATH"] = MATLAB_BIN_DIR + os.path.pathsep + os.environ.get("PATH", "")
os.environ["MATLAB_PATH"] = os.path.join(MATLAB_BIN_DIR, "matlab")


# ==========================================
# 3. KILOSORT 2.5 PARAMETERS (DEEPHYS & HD-MEA)
# ==========================================
params = ss.get_default_sorter_params('kilosort2_5')

# Parameters adapted from the DeePhys pipeline
params['detect_threshold'] = 5.5
params['projection_threshold'] = [10, 4]
params['preclust_threshold'] = 8
params['car'] = True
params['minFR'] = 0.01
params['minfr_goodchannels'] = 0.01
params['sig'] = 20
params['freq_min'] = 150
params['sigmaMask'] = 30
params['nPCs'] = 3
params['ntbuff'] = 64
params['do_correction'] = False
params['wave_length'] = 61
params['keep_good_only'] = False
params['skip_kilosort_preprocessing'] = False
params['scaleproc'] = None
params['save_rez_to_mat'] = True
params['delete_tmp_files'] = True
params['delete_recording_dat'] = False
params['n_jobs'] = -1
params['chunk_duration'] = "1s"

# Hardware & HD-MEA stability optimizations
params['NT'] = 32 * 64 + 64   # 2112: Prevents CUDA out-of-memory errors
params['nblocks'] = 0         # Disables drift correction (prevents NaN crashes on HD-MEAs)
params['nfilt_factor'] = 2    # Limits template count to 2x channels to avoid kernel overload


# ==========================================
# 4. BATCH PROCESSING LOOP
# ==========================================
for idx, recording_file in enumerate(recording_files, start=1):
    print(f"\n==================================================")
    print(f"PROCESSING RECORDING {idx} OF {len(recording_files)}")
    print(f"File: {recording_file}")
    print(f"==================================================")
    
    if not recording_file.exists():
        print(f"WARNING: File not found! Skipping recording {idx}.")
        continue

    # Output folder is created inside the same directory as the input .h5 file
    output_dir = recording_file.parent / "kilosort2_5_output"
    
    # Load Maxwell HD-MEA recording
    rec = se.read_maxwell(recording_file, stream_id=STREAM_ID, rec_name=REC_NAME)

    print(f"Running Kilosort 2.5 via MATLAB -> Output: {output_dir.name}...")
    
    try:
        sorting_ks = ss.run_sorter(
            sorter_name='kilosort2_5', 
            recording=rec, 
            folder=str(output_dir), 
            remove_existing_folder=True,
            verbose=True,
            **params
        )
        print(f"Spike sorting for recording {idx} completed successfully!")
        print(sorting_ks)
        
    except Exception as e:
        print(f"ERROR while sorting recording {idx}: {e}")
        print("Proceeding to next recording...")
        
    finally:
        # Explicitly free RAM before loading the next large HD-MEA recording
        print("Cleaning up memory...")
        if 'rec' in locals() and rec is not None:
            del rec
        if 'sorting_ks' in locals() and sorting_ks is not None:
            del sorting_ks
        gc.collect()
        print(f"Recording {idx} finished and memory cleared.\n")

print("\nAll listed recordings have been processed!")
