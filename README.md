# Electrophysiological Analysis Pipeline for DRG Neurons (SpikeInterface / Kilosort 2.5 & DeePhys)

This repository contains the analysis scripts used in **Ostermann et al. 2027** to perform automated spike sorting of high-density microelectrode array (HD-MEA) recordings and downstream single-neuron phenotyping of Dorsal Root Ganglion (DRG) neurons.

## Repository Structure

```text
├── spike_sorting/
│   ├── run_kilosort25_batch.py    # Batch spike sorting via SpikeInterface & Kilosort 2.5
│   └── environment.yml            # Mamba environment specification
├── deephys_pipeline/
│   ├── 01_data_processing.m       # Data loading, DRG QC overrides & FeatureStore creation
│   ├── 02_feature_exploration.m   # Quality control plots (Waveforms, ACG, Firing Rates)
│   ├── 03_phenotype_analysis.m    # UMAP dimensionality reduction & Silhouette K-Means clustering
│   └── 04_feature_export.m        # ID-consistent export of 22 core biological features to Excel
├── LICENSE
└── README.md
```

---

## Prerequisites & Installation

### 1. Spike Sorting Environment (Python + MATLAB)
* **Python / Mamba:** Create the required environment using the provided YAML file:
* **Kilosort 2.5:** Clone or download [Kilosort 2.5] locally.
* **MATLAB:** A licensed MATLAB installation (tested with R2023b) is required to run Kilosort 2.5 via SpikeInterface.

### 2. Downstream Phenotyping (DeePhys)
* Download or clone the [DeePhys](https://github.com/hornauerp/DeePhys) repository locally.
* Ensure MATLAB has access to the **Statistics and Machine Learning Toolbox** (required for `evalclusters` and `kmeans`).

---

## Step-by-Step Usage

> **Note:** Raw electrophysiological recordings are not included in this repository due to file size constraints. Data are available at **[Insert Zenodo / DANDI / Repository Link & DOI]**. Before running the scripts, replace all placeholder paths (e.g., `/path/to/...`) with your local directories.

### Part 1: Spike Sorting (`spike_sorting/run_kilosort25_batch.py`)

This script processes Maxwell Biosystems HD-MEA recordings (`.raw.h5`) in batch mode using Kilosort 2.5 parameters adapted for DRG neurons and HD-MEA stability (`nblocks = 0`, `NT = 2112`, `nfilt_factor = 2`) with explicit RAM cleanup between recordings.

1. Open `spike_sorting/run_kilosort25_batch.py` and configure Section **1. USER CONFIGURATION**:
   * `KILOSORT_PATH`: Path to your local Kilosort 2.5 folder.
   * `MATLAB_BIN_DIR`: Path to your MATLAB `bin` directory.
   * `recording_files`: List of full paths to your `data.raw.h5` files.
   * `STREAM_ID` / `REC_NAME`: Adjust if your recording uses identifiers other than `"well000"` and `"rec0000"`.
2. Run the script in your terminal:
   ```bash
   mamba activate ephys_ks25
   python spike_sorting/run_kilosort25_batch.py
   ```
3. **Output:** For each recording, a `kilosort2_5_output/sorter_output/` directory is created next to the input `.raw.h5` file.

---

### Part 2: DeePhys Phenotyping Pipeline (`deephys_pipeline/`)

Run the four MATLAB scripts sequentially (`01` → `04`). All scripts use relaxed quality-control (QC) thresholds tailored for low-firing primary DRG neurons (`FiringRate >= 0.001 Hz`, `Amplitude = [5 1000] µV`, `KSLabel` disabled).

#### Step 1: Data Processing & Feature Extraction (`01_data_processing.m`)
* **Configure:**
  * Set `addpath('/path/to/DeePhys-main')`.
  * Set `basePath`, `repPaths` (pointing to each `sorter_output` folder), and matching `replicateNames` (`'Rep1'`, `'Rep2'`, ...).
  * Set `recDates` (`'YYYY-MM-DD'`), `metadata.PlatingDate`, `metadata.DIV`, `conditionName`, and `saveDir`.
* **Output:** Saves individual `RecordingProcessor_<Condition>_<Replicate>.mat` files and a merged `<Condition>_FeatureStore.mat` into `saveDir`.

#### Step 2: Feature Exploration & QC Plots (`02_feature_exploration.m`)
* **Configure:**
  * Set `addpath('/path/to/DeePhys-main')`.
  * Set `fsFile` (path to `<Condition>_FeatureStore.mat` from Step 1) and `saveDir`.
* **Output:** Generates reference waveform overlays, autocorrelogram (ACG) heatmaps, and per-replicate firing rate histograms (`.png` and `.pdf`) and checks for missing (`NaN`) values.

#### Step 3: UMAP & Unsupervised Clustering (`03_phenotype_analysis.m`)
* **Configure:**
  * Set `addpath('/path/to/DeePhys-main')`.
  * Set `saveDir` and list all generated `RecordingProcessor_*.mat` files in `proc_paths`.
* **Output:** Computes unit-level UMAP embeddings, automatically determines the optimal cluster count $k$ via Silhouette evaluation (`evalclusters`), generates UMAP and network PCA plots, and exports `DRG_Unit_Cluster_Mapping.mat` along with Silhouette score `.csv` tables.

#### Step 4: Single-Neuron Feature Export (`04_feature_export.m`)
* **Configure:**
  * Set `addpath('/path/to/DeePhys-main')`.
  * Set `saveDir` and `fsFile` (must match Step 1).
* **Output:** Performs an ID-consistent `outerjoin` of unit IDs, replicate labels, cluster assignments, and 22 core electrophysiological parameters, exporting the final dataset to `DRG_SingleNeuron_Properties.xlsx`.

---

## Citation

If you use these scripts in your research, please cite our paper as well as the underlying SpikeInterface, Kilosort 2.5, and DeePhys frameworks:

```bibtex
@article{Author2026_DRG,
  title   = {[Insert Paper Title Here]},
  author  = {[Insert Authors Here]},
  journal = {[Insert Journal Name]},
  year    = {2026},
  doi     = {[Insert DOI]}
}
```
