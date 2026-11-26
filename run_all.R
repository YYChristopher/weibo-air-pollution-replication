# Rscript --vanilla run_all.R [directory containing the three experiment workbooks]
run_release <- function() {
  from_source <- unlist(lapply(sys.frames(), function(f) f$ofile), use.names = FALSE)
  from_cli <- sub("^--file=", "", grep("^--file=", commandArgs(), value = TRUE))
  scripts <- c(rev(from_source), from_cli)
  match <- scripts[basename(scripts) == "run_all.R" & file.exists(scripts)]
  if (!length(match)) stop("Run this file with Rscript, or source it by its full path.")
  root <- dirname(normalizePath(match[1], winslash = "/"))
  if (.Platform$OS.type == "windows") {
    if (!l10n_info()[["UTF-8"]]) invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
    version <- paste(R.version$major, sub("\\..*", "", R.version$minor), sep = ".")
    local_lib <- file.path(c(Sys.getenv("LOCALAPPDATA"),
                             file.path(Sys.getenv("USERPROFILE"), "AppData", "Local")),
                           "R", "win-library", version)
    .libPaths(c(.libPaths(), local_lib[dir.exists(local_lib)]))
  }
  # Child R sessions also need libraries selected by the invoking RStudio session.
  original_libs <- Sys.getenv("R_LIBS", unset = NA_character_)
  on.exit(if (is.na(original_libs)) Sys.unsetenv("R_LIBS") else Sys.setenv(R_LIBS = original_libs))
  Sys.setenv(R_LIBS = paste(.libPaths(), collapse = .Platform$path.sep))
  pkgs <- c("readxl", "fixest", "ggplot2")
  missing <- pkgs[!vapply(pkgs, requireNamespace, logical(1), quietly = TRUE)]
  if (length(missing)) stop("Missing R packages: ", paste(missing, collapse = ", "))
  r <- file.path(R.home("bin"), if (.Platform$OS.type == "windows") "Rscript.exe" else "Rscript")
  run <- function(executable, args) {
    status <- system2(executable, args)
    if (status != 0) stop("Build failed: ", basename(executable), " ", paste(args, collapse = " "), call. = FALSE)
  }
  workbook_dir <- commandArgs(trailingOnly = TRUE)
  if (length(workbook_dir) > 1L) stop("Supply only the directory containing the three experiment workbooks.")
  if (length(workbook_dir)) {
    message("\nReconciling the three experiment workbooks")
    run(r, c("--vanilla", shQuote(file.path(root, "experiment", "extract_workbook.R")),
             shQuote(normalizePath(workbook_dir, winslash = "/", mustWork = TRUE))))
  }
  for (module in c("validation/describe_inputs.R", "panel/run_panel.R", "figures/figures.R", "experiment/run_experiment.R")) {
    message("\n", module)
    run(r, c("--vanilla", shQuote(file.path(root, module))))
  }
  versions <- c(capture.output(sessionInfo()), "", vapply(pkgs, function(p)
    paste(p, as.character(utils::packageVersion(p))), character(1)))
  writeLines(versions, file.path(root, "output", "sessionInfo.txt"), useBytes = TRUE)
  # The public repository contains the analyses. The authors' checkout also has the manuscript sources.
  manuscript_dirs <- c("paper", "paper_original", "paper_corrected")
  available <- dir.exists(file.path(root, manuscript_dirs))
  if (!any(available)) {
    message("\nAnalysis results: ", file.path(root, "output"))
    return(invisible(NULL))
  }
  if (!all(available)) stop("Incomplete manuscript sources: missing ", paste(manuscript_dirs[!available], collapse = ", "))
  python <- Sys.which(c("python", "python3"))
  python <- unname(python[nzchar(python)])
  if (!length(python) || !nzchar(Sys.which("xelatex"))) stop("The manuscript build requires Python 3 and xelatex on PATH.")
  run(python[1], shQuote(file.path(root, "paper", "build_paper.py")))
  run(python[1], shQuote(file.path(root, "validation", "check_release.py")))
  run(r, c("--vanilla", shQuote(file.path(root, "paper_original", "plot_model_e.R"))))
  run(python[1], shQuote(file.path(root, "paper_original", "build_original.py")))
  corrected_plots <- file.path(root, "output", "original_layout_results", "corrected_plots")
  run(r, c("--vanilla", shQuote(file.path(root, "paper_corrected", "render_corrected_observational.R")),
           shQuote(file.path(root, "output")), shQuote(corrected_plots)))
  run(r, c("--vanilla", shQuote(file.path(root, "paper_corrected", "render_experiment_violins.R")),
           shQuote(root), shQuote(corrected_plots)))
  run(python[1], shQuote(file.path(root, "paper_corrected", "build_corrected.py")))
  message("\nCurrent corrected manuscript and appendix: ", file.path(root, "output", "paper_corrected"))
  message("\nSubmitted-layout PDF and LaTeX: ", file.path(root, "output", "paper_original"))
  message("Earlier revised layout: ", file.path(root, "output", "paper"))
}
run_release()
