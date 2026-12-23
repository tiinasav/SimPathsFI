# euromod_donor_run_FI.R - run EUROMOD FI systems for the SimPaths donor set.
# Runs the EUROMOD systems FI_<year> of YEARS on one input dataset (DATASET) with
# the euromod connector, writes EUROMOD's standard output fi_<year>_std.txt to
# OUT_ROOT/output_<name>/ and checks that every file there has the same number
# of rows (SimPaths combines the yearly files by row position). The steps follow
# EUROMOD_FI.md sections 2-5; the set of 2026-09-14 (2011-2024) was made the same
# way. Run it on the Linux server in R or RStudio (Rscript also works).
# Nothing here touches SimPaths: copying the files and the setup are listed at the
# end of the run (and in EUROMOD_FI.md section 7).
# 2026-12-07 (tiinasav): INPUT_FILE - the systems can be run on a tab-delimited
# copy of the dataset instead of EUROMOD's own data (load_data), as the labour
# supply pipeline runs them (run_euromod_fi.py). The donor set is run on the copy
# labour_supply/do-files_FI/donors_fullyear_FI.do writes, in which the flexible
# persons are in work or out of work the whole year (user decisions 2026-12-07).
# The output folder is then named after the file: output_<file name without .txt>.

# ---- CONFIGURATION ------------------------------------------------------------
DATASET <- "FI_2022_b1_2015_03_e2"   # the donor set's input dataset (EU-SILC, collected 2022, incomes 2021)
YEARS   <- 2011:2025                 # EUROMOD systems FI_<year> to run
# Other years: list them here, e.g. YEARS <- 2025:2026 or YEARS <- c(2025, 2026).
#  - EUROMOD J2.54+ has the systems FI_2007-FI_2026. The pair (FI_<year>, DATASET)
#    need not be defined in the model's data configuration: the connector runs
#    an unpaired system on the dataset all the same (user's notes, September
#    2026: FI_2011-FI_2019 and FI_2023-FI_2024 were run so, with no change to
#    the model). The script only reports the years that have no pair.
#  - Keep the same DATASET and INPUT_FILE as the files already in the set (since
#    2026-12-07: FI_2022_b1_2015_03_e2, full-year copy). SimPaths combines the
#    yearly files by row position, so they must all hold the same persons.
#    Another dataset or input file means running every year again
#    (YEARS <- 2011:2025), into its own output folder.
#  - For each new year, after this script: copy fi_<year>_std.txt to
#    input/FI/EUROMODoutput/, add the row (fi_<year>_std.txt, start year, system
#    year) to input/FI/EUROMODpolicySchedule.xlsx in git, make sure
#    input/FI/time_series_factor.xlsx (sheet inflation) has the year
#    (00C_generate_time_series_factor_FI.do, cpi_<year> in 00A), and run the
#    SimPaths setup again. The end of the run lists these for the years run.
OVERWRITE  <- FALSE   # TRUE = run a year again although its file already exists in the output folder
# Paths come from environment variables (2026-12-23, tiinasav), so the repository
# holds no user's paths. Set them once in ~/.Renviron and restart R (EUROMOD_FI.md
# section 2).
env_path <- function(name) {
  v <- Sys.getenv(name)
  if (!nzchar(v)) stop(name, " is not set: add it to ~/.Renviron (EUROMOD_FI.md section 2) and restart R.", call. = FALSE)
  v
}
MODEL_PATH <- env_path("SIMPATHSFI_EUROMOD_MODEL")   # parent folder of XMLParam/
# INPUT_FILE: the tab-delimited input data the systems are run on, with the
# columns of DATASET. NA = EUROMOD's own dataset DATASET (load_data). The donor
# set: donors_fullyear_FI.do's copy, <MODEL_PATH>/Input/<DATASET>_fy.txt (00A's
# don_fy_suffix). DATASET stays the dataset's name: run() takes it as the label
# that selects the dataset's settings in the model.
INPUT_FILE <- file.path(MODEL_PATH, "Input", paste0(DATASET, "_fy.txt"))
OUT_ROOT   <- env_path("SIMPATHSFI_EUROMOD_OUT")      # output goes to OUT_ROOT/output_<DATASET>
PYTHON     <- env_path("SIMPATHSFI_PYTHON")           # Python with euromod 0.2.11
SIMPATHS_INPUT_FI <- if (nzchar(Sys.getenv("SIMPATHSFI_REPO"))) file.path(Sys.getenv("SIMPATHSFI_REPO"), "input", "FI") else NA  # for the checks at the end; NA (SIMPATHSFI_REPO not set) = skip them
# -------------------------------------------------------------------------------


# ---- Functions ----------------------------------------------------------------

# Number of lines of a text file (wc -l; readLines if wc is not available).
count_lines <- function(f) {
  out <- tryCatch(system2("wc", c("-l", shQuote(f)), stdout = TRUE), error = function(e) NULL)
  if (!is.null(out) && length(out) == 1) return(as.integer(strsplit(trimws(out), "[[:space:]]+")[[1]][1]))
  length(readLines(f, warn = FALSE))
}

# Column names of a tab-delimited file (its first line).
header_of <- function(f) strsplit(readLines(f, n = 1, warn = FALSE), "\t", fixed = TRUE)[[1]]

out_file <- function(year) file.path(OUT, sprintf("fi_%d_std.txt", year))


# ---- 1. Python and the euromod connector (EUROMOD_FI.md section 2) -------------
# use_python() before any other Python call: otherwise reticulate starts another
# Python and import("euromod") fails although the package is installed.
library(reticulate)
use_python(PYTHON, required = TRUE)
if (!py_module_available("euromod")) {
  stop("Pythonissa ", PYTHON, " ei ole euromod-pakettia. Asenna se kerran: ",
       "py_install(\"euromod==0.2.11\", pip = TRUE) (EUROMOD_FI.md kohta 2).", call. = FALSE)
}
# convert = FALSE is needed: load_data() keeps the dataset's path and name in the
# pandas attrs, which run() reads and an automatic conversion to R would drop.
em <- import("euromod", convert = FALSE)

YEARS <- sort(unique(as.integer(YEARS)))
if (length(YEARS) == 0 || any(is.na(YEARS))) stop("YEARS ei ole kelvollinen vuosiluettelo.", call. = FALSE)
if (!is.na(INPUT_FILE) && !file.exists(INPUT_FILE)) {
  stop("Syötetiedostoa ", INPUT_FILE, " ei ole. Aja ensin donors_fullyear_FI.do tai aseta INPUT_FILE <- NA ",
       "(EUROMODin oma aineisto).", call. = FALSE)
}
OUT_NAME <- if (is.na(INPUT_FILE)) DATASET else sub("\\.txt$", "", basename(INPUT_FILE))
OUT <- file.path(OUT_ROOT, paste0("output_", OUT_NAME))
cat("Aineisto: ", DATASET, "\nSyöte:    ", if (is.na(INPUT_FILE)) "EUROMODin oma aineisto (load_data)" else INPUT_FILE,
    "\nVuodet:   ", paste(YEARS, collapse = ", "), "\nTulokset: ", OUT, "\n", sep = "")


# ---- 2. The model and the system-dataset pairs (EUROMOD_FI.md section 4) -------
cat("\nLadataan malli (ensimmäinen kerta voi kestää minuutteja): ", MODEL_PATH, "\n", sep = "")
mod <- em$Model(MODEL_PATH)
fi  <- mod$countries["FI"]
systems <- unlist(iterate(fi$systems, function(s) py_to_r(s$name)))
missing_sys <- setdiff(paste0("FI_", YEARS), systems)
if (length(missing_sys) > 0) {
  stop("Mallissa ei ole järjestelmiä: ", paste(missing_sys, collapse = ", "),
       ". Mallin FI-järjestelmät: ", paste(systems, collapse = ", "), call. = FALSE)
}
# Systems are taken by name: an integer index needs 0L, and a plain 0 returns
# NULL without an error (EUROMOD_FI.md section 2).
no_pair <- character(0)
for (v in YEARS) {
  ds <- unlist(iterate(fi$systems[paste0("FI_", v)]$datasets, function(d) py_to_r(d$name)))
  if (!DATASET %in% ds) no_pair <- c(no_pair, sprintf("FI_%d (määritellyt: %s)", v, paste(ds, collapse = ", ")))
}
# An unpaired system is run all the same (as in September 2026); only noted.
if (length(no_pair) > 0) {
  cat("Huom: aineistoa ", DATASET, " ei ole määritelty pariksi järjestelmille:\n  ", paste(no_pair, collapse = "\n  "),
      "\nKonnektori ajaa ne silti, kuten vuodet 2011-2019 ja 2023-2024 syyskuussa 2026.\n", sep = "")
} else {
  cat("Järjestelmät ovat olemassa, ja aineisto on määritelty niille pariksi.\n")
}


# ---- 3. Output folder and files already there ----------------------------------
dir.create(OUT, showWarnings = FALSE, recursive = TRUE)
exists_now <- YEARS[file.exists(out_file(YEARS))]
if (length(exists_now) > 0 && !OVERWRITE) {
  stop("Kansiossa ", OUT, " on jo tiedosto vuosille ", paste(exists_now, collapse = ", "),
       ". Aseta OVERWRITE <- TRUE, jos haluat ajaa ne uudelleen.", call. = FALSE)
}


# ---- 4. The dataset (once) and the runs (EUROMOD_FI.md section 5) --------------
if (is.na(INPUT_FILE)) {
  cat("\nLadataan aineisto ", DATASET, "\n", sep = "")
  data <- fi$load_data(DATASET)
} else {
  # A copy of the dataset, read as the labour supply pipeline reads its input
  # files (run_euromod_fi.py); run() is given DATASET as the dataset's name.
  cat("\nLuetaan syötetiedosto ", INPUT_FILE, "\n", sep = "")
  pd <- import("pandas", convert = FALSE)
  data <- pd$read_csv(INPUT_FILE, sep = "\t")
}
# run() keeps only the numeric columns, without a warning (EUROMOD_FI.md section 2).
n_all <- py_to_r(data$shape)[[2]]
n_num <- py_to_r(data$select_dtypes(include = "number")$shape)[[2]]
cat("Aineistossa ", py_to_r(data$shape)[[1]], " henkilöä ja ", n_all, " saraketta, joista numeerisia ", n_num, ".\n", sep = "")
if (n_num < n_all) {
  nonnum <- setdiff(unlist(py_to_r(data$columns$tolist())), unlist(py_to_r(data$select_dtypes(include = "number")$columns$tolist())))
  if (!is.na(INPUT_FILE)) {
    stop("Syötetiedostossa on ei-numeerisia sarakkeita, jotka EUROMOD jättäisi pois: ", paste(nonnum, collapse = ", "),
         ". Tarkista donors_fullyear_FI.do:n vienti.", call. = FALSE)
  }
  warning("EUROMOD jättää pois ei-numeeriset sarakkeet: ", paste(nonnum, collapse = ", "), call. = FALSE)
}

for (v in YEARS) {
  t0 <- Sys.time()
  cat("Ajetaan FI_", v, " ... ", sep = "")
  fi$systems[paste0("FI_", v)]$run(data, DATASET, outputpath = OUT, verbose = FALSE)
  if (!file.exists(out_file(v))) {
    stop("EUROMOD ei kirjoittanut tiedostoa ", out_file(v), ".", call. = FALSE)
  }
  cat("valmis (", format(round(difftime(Sys.time(), t0, units = "secs"))), ")\n", sep = "")
}


# ---- 5. Checks: rows and columns of every file in the folder -------------------
files <- list.files(OUT, pattern = "^fi_[0-9]{4}_std\\.txt$", full.names = TRUE)
rows <- vapply(files, count_lines, integer(1))
tab <- data.frame(tiedosto = basename(files), riveja = rows, row.names = NULL)
cat("\nKansion ", OUT, " tiedostot:\n", sep = "")
print(tab, row.names = FALSE)
if (length(unique(rows)) > 1) {
  warning("Rivimäärät eroavat! SimPaths yhdistää vuositiedostot rivin paikan mukaan, joten ",
          "setissä saa olla vain saman aineiston tiedostoja.", call. = FALSE)
} else {
  cat("Kaikissa tiedostoissa on ", rows[1], " riviä (otsikko ja ", rows[1] - 1, " henkilöä).\n", sep = "")
}
ref <- setdiff(files, out_file(YEARS))
ref_cols <- if (length(ref) > 0) header_of(tail(sort(ref), 1)) else NULL
for (v in YEARS) {
  cols <- header_of(out_file(v))
  miss_key <- setdiff(c("idperson", "idhh", "dwt", "dct", "drgn2"), cols)
  if (length(miss_key) > 0) warning(sprintf("fi_%d_std.txt: puuttuu sarakkeita, joita SimPaths tarvitsee: %s", v, paste(miss_key, collapse = ", ")), call. = FALSE)
  if (!is.null(ref_cols) && !setequal(cols, ref_cols)) {
    only_new <- head(setdiff(cols, ref_cols), 10)
    only_old <- head(setdiff(ref_cols, cols), 10)
    cat(sprintf("Huom: fi_%d_std.txt:n sarakkeet eroavat tiedostosta %s: vain uudessa %s; vain vanhassa %s.\n",
                v, basename(tail(sort(ref), 1)),
                if (length(only_new) > 0) paste(only_new, collapse = " ") else "-",
                if (length(only_old) > 0) paste(only_old, collapse = " ") else "-"))
  }
}


# ---- 6. Next steps in SimPaths ---------------------------------------------------
cat("\nSeuraavaksi SimPathsissa (EUROMOD_FI.md kohta 7):\n")
cat("1. Kopioi tiedostot donorikansioon:\n")
for (v in YEARS) cat("   cp -p ", out_file(v), " ", file.path(if (is.na(SIMPATHS_INPUT_FI)) "<input/FI>" else SIMPATHS_INPUT_FI, "EUROMODoutput"), "/\n", sep = "")
cat("   Siirrä pois saman vuoden vanhat, muulla aineistolla tai syötteellä ajetut tiedostot (esim. FI_2025_std.txt).\n")
cat("   Kaikkien setin tiedostojen on oltava samasta ajosta (sama aineisto ja syöte), koska SimPaths yhdistää ne rivin paikan mukaan.\n")
cat("2. Lisää input/FI/EUROMODpolicySchedule.xlsx:ään (gitissä) rivit: ",
    paste(sprintf("fi_%d_std.txt | %d | %d", YEARS, YEARS, YEARS), collapse = "; "), "\n", sep = "")
cat("3. input/FI/time_series_factor.xlsx:n inflaatiosarjassa on oltava nämä vuodet (00A:n cpi_<vuosi>, 00C).\n")
cat("4. Kun setti vaihtuu, laske avainfunktion tulorajat uudelleen (01_key_function_income_thresholds_from_EUROMOD_2018.do)\n",
    "   ja vie ne input/FI/parameters.xlsx:n soluihin B37-B38.\n", sep = "")
cat("5. Synkronoi (git pull, sync_to_linux.bat, sync_fi_build.sh) ja aja SimPathsin Setup uudelleen.\n")
if (!is.na(SIMPATHS_INPUT_FI) && dir.exists(SIMPATHS_INPUT_FI) && requireNamespace("readxl", quietly = TRUE)) {
  tsf <- file.path(SIMPATHS_INPUT_FI, "time_series_factor.xlsx")
  if (file.exists(tsf)) {
    infl <- as.data.frame(readxl::read_excel(tsf, sheet = "inflation"))
    lacking <- setdiff(YEARS, suppressWarnings(as.integer(infl[[1]])))
    if (length(lacking) > 0) cat("   Nyt inflaatiosarjasta puuttuvat vuodet: ", paste(lacking, collapse = ", "), "\n", sep = "")
    else cat("   Inflaatiosarja kattaa jo nämä vuodet.\n")
  }
  sch <- file.path(SIMPATHS_INPUT_FI, "EUROMODpolicySchedule.xlsx")
  if (file.exists(sch)) {
    listed <- as.data.frame(readxl::read_excel(sch))[[1]]
    todo <- setdiff(sprintf("fi_%d_std.txt", YEARS), listed)
    if (length(todo) > 0) cat("   Aikataulusta puuttuvat vielä: ", paste(todo, collapse = ", "), "\n", sep = "")
    else cat("   Aikataulu listaa jo nämä tiedostot.\n")
  }
}
