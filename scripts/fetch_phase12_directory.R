source("scripts/global_release_common.R")
library(DSIR)

cache <- file.path(global.cache, "phase12-directory.rds")
parent <- global_folder(11L)
previous <- read_json(file.path(parent, "catalog.json"))$index
directory <- list()
evidence <- list()

capture_directory <- function(id, fetch, shape, keys, min.rows) {
  old <- read_text(file.path(parent, previous[[id]]$path))
  result <- NULL
  reason <- NULL
  time <- format(Sys.time(), "%FT%TZ", tz = "UTC")
  for (attempt in seq_len(2L)) {
    result <- tryCatch(shape(fetch()), error = identity)
    if (is.data.frame(result) && nrow(result) >= min.rows &&
        !anyNA(result[keys]) && !anyDuplicated(result[keys])) break
    reason <- if (inherits(result, "error")) conditionMessage(result) else "Unexpected catalogue shape, count or keys."
    result <- NULL
  }
  if (is.null(result)) {
    status <- "carried_forward"
    result <- old
  } else {
    status <- "refreshed"
  }
  # Retain older published codes even if a newer directory drops them.
  if ("dataset" %in% names(old)) {
    missing <- anti_join(filter(old, !is.na(dataset)), result, by = keys)
    result <- bind_rows(result, missing)
  }
  directory[[id]] <<- result
  evidence[[id]] <<- list(status = status, attempted_at = time, rows = nrow(result),
                          failure = if (status == "carried_forward") reason else NULL)
}

for (backend in c("xmart", "legacy")) {
  id <- paste0("gho_", backend)
  prior.gho <- filter(read_text(file.path(parent, previous$gho$path)), .data$backend == .env$backend)
  previous[[id]] <- previous$gho
  capture_directory(id, function() gho_indicators(backend = backend),
    function(x) transmute(x, code = IndicatorCode, name = IndicatorName, backend = .env$backend),
    c("backend", "code"), ceiling(0.9 * nrow(prior.gho)))
  if (evidence[[id]]$status == "carried_forward") {
    directory[[id]] <- prior.gho
    evidence[[id]]$rows <- nrow(prior.gho)
  } else {
    directory[[id]] <- filter(directory[[id]], .data$backend == .env$backend)
    evidence[[id]]$rows <- nrow(directory[[id]])
  }
}

sdg.indicators <- NULL
sdg_rows <- function(x) {
  stopifnot(is.data.frame(x), all(c("code", "description", "series") %in% names(x)),
            length(unique(x$code)) >= 240L, !anyNA(x$code), !anyDuplicated(x$code))
  series <- bind_rows(lapply(seq_len(nrow(x)), function(i) {
    y <- x$series[[i]]
    if (is.data.frame(y) && nrow(y)) {
      transmute(y, indicator = x$code[i], series = code, name = description, source_release = release)
    }
  }))
  sdg.indicators <<- transmute(x, code, name = description)
  series
}
capture_directory("sdg", sdg_indicators, sdg_rows, c("indicator", "series"), 650L)
if (evidence$sdg$status == "carried_forward") sdg.indicators <- NULL
capture_directory("ghe_causes", ghe_causes, identity, "cause_code", 200L)
capture_directory("ghe_measures", ghe_dimensions, identity, "code", 10L)

saveRDS(list(gho = bind_rows(directory$gho_xmart, directory$gho_legacy),
             sdg = directory$sdg, sdg_indicators = sdg.indicators,
             ghe_causes = directory$ghe_causes, ghe_measures = directory$ghe_measures,
             evidence = evidence), cache)
for (id in names(evidence)) {
  entry <- evidence[[id]]
  cat(id, entry$status, entry$rows, entry$failure, "\n")
}
