/*******************************************************************************
* PROJECT:              SimPathsFI
* DO-FILE NAME:         simpathsfi_paths_FI_TEMPLATE.do
* DESCRIPTION:          Template for the machine-specific paths of the FI
*                       Stata scripts. The repository holds no user's paths:
*                       the scripts read them from a filled-in copy of this
*                       file.
********************************************************************************
* COUNTRY:              FI
* AUTHORS:              Tiina Sävilammi
* LAST UPDATE:          December 2026 TS
********************************************************************************
* HOW TO USE
*
* 1. Copy this file to your Stata PERSONAL folder and name the copy
*    simpathsfi_paths_FI.do. Type -sysdir- in Stata to see the folder. On
*    Linux it is usually ~/ado/personal/ (create it if it does not exist),
*    on Windows c:\ado\personal\.
* 2. Fill in the paths of your machine between the quotes. Use forward
*    slashes and no slash at the end. A path left empty stops the script
*    that needs it, with an error naming the global.
* 3. Never commit the filled-in copy. .gitignore ignores the name
*    simpathsfi_paths_FI.do anywhere in the repository, in case a copy is
*    made there.
*
* Scripts that read the copy: 00A_master_conditions_FI.do (so every script
* run after 00A in the same session has these globals),
* data_preprocessing/eusilcpanel_loop.do and
* data_preprocessing/process_total_population_csv.do. They find it with
* -findfile-, which searches the ado-path, so they work from any working
* directory.
*
* R and Python scripts read their paths from environment variables
* (SIMPATHSFI_REPO, SIMPATHSFI_BUILD, SIMPATHSFI_EUROMOD_MODEL,
* SIMPATHSFI_EUROMOD_OUT, SIMPATHSFI_PYTHON); see EUROMOD_FI.md, section 2.
* README.md, "Your own paths", lists every setting and what reads it.
*******************************************************************************/

* This repository's folder, the one that holds input/ and input_processing/.
* 00A sets dir_work to <this folder>/input_processing and dir_input_cc to
* <this folder>/input/<country>; 00C and 00D set dir_input_cc the same way.
* Example: "/home/<user>/SimPathsFI".
global path_repo_FI ""

* Working folder outside the repository (dir_ind, as in PL's master files).
* The EU-SILC panel is built in its subfolder eusilc_panel:
* eusilcpanel_loop.do writes MasterD/H/R/P.dta there, and 00A sets
* dir_long_eusilc to it.
global dir_ind ""

* EU-SILC longitudinal release as delivered by Eurostat, with the CSV files
* in <country>/<year>/. Read only: no script writes there.
global path_eusilc_csv_FI ""

* Folder of Eurostat's population totals (demo_pjan).
* process_total_population_csv.do reads
* eurostat_totalpopulation_by_country.tsv there and saves
* totalpopulation_2006_2024.dta there; eusilcpanel_loop.do reads the .dta.
* A copy of the TSV is in the repository, in
* input_processing/source_data_external/eurostat_total_population/.
global path_totalpop_FI ""

* EUROMOD, for the labour supply pipeline (PL's global names). em_python: a
* Python with the euromod package. em_models: the EUROMOD model folder, the
* parent of XMLParam/. FI master-elast.do stops if either is empty. See
* EUROMOD_FI.md.
global em_python ""
global em_models ""
