source("scripts/global_release_common.R")

dataset <- commandArgs(TRUE)[1]
spec <- filter(registry, phase == "12", .data$dataset == .env$dataset)
stopifnot(nrow(spec)>0L)
log <- file.path(global.cache, paste0(dataset, ".log"))
started <- format(Sys.time(), "%FT%TZ", tz = "UTC")
status <- system2(file.path(R.home("bin"), "Rscript"),
                  c("--vanilla", "scripts/fetch_global_release.R", dataset),
                  stdout = log, stderr = log)
details <- readLines(log, warn = FALSE, encoding = "UTF-8")
cat(paste(tail(details, 25L), collapse = "\n"), "\n")
if (status == 0L) stopifnot(file.exists(global_file(dataset)))
save_json(list(dataset = dataset, backend = spec$backend[1], indicator = spec$indicator[1],
               series = as.list(spec$series), scope = "global_country_area",
               started_at = started, finished_at = format(Sys.time(), "%FT%TZ", tz = "UTC"),
               status = if (status == 0L) "fetched" else "retrieval_failed",
               exit_status = status,
               detail = if (status != 0L) as.list(tail(details[nzchar(details)], 12L)) else NULL),
          file.path(global.cache, paste0(dataset, "-attempt.json")))
