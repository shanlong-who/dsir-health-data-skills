source("scripts/global_release_common.R")
suppressPackageStartupMessages(library(curl))
phase <- as.integer(commandArgs(TRUE)[1])
record <- read_json(global_record(phase))
base <- sub("catalog.json$","",record$catalog_url)
stopifnot(grepl(paste0("^",fixed_raw,"[a-f0-9]{40}/snapshots/phase",phase,"/$"),base),
          record$version==global_version(phase))
verify <- function(path,sha,bytes=NULL) {
  response <- NULL
  for(attempt in 1:3) {
    result <- tryCatch(curl_fetch_memory(paste0(base,path),handle=new_handle(failonerror=TRUE,timeout=25)),
                      error=function(e) NULL)
    if(!is.null(result)&&result$status_code==200L) {
      response <- result$content
      break
    }
  }
  if(is.null(response)) stop("Unable to read public file ",path)
  stopifnot(digest::digest(response,algo="sha256",serialize=FALSE)==sha,
            is.null(bytes)||length(response)==bytes)
  rawToChar(response)
}
linked <- function(f) verify(f$path,f$sha256,f$bytes)
catalog <- parse_json(verify("catalog.json",record$catalog_sha256))
stopifnot(catalog$release==record$version,catalog$workflow_run==record$run_id)
invisible(linked(catalog$geography))
invisible(linked(catalog$index$published))
for(id in names(catalog$datasets)) {
  manifest <- parse_json(linked(catalog$datasets[[id]]$manifest))
  invisible(linked(manifest$provenance))
  area <- if(id=="road") "NIU" else "VNM"
  result <- read_csv(I(linked(manifest$areas[[area]])),show_col_types=FALSE)
  stopifnot(nrow(result)==manifest$areas[[area]]$rows,all(result$area_code==area))
}
cat("PASS: public catalog, geography, index, and",length(catalog$datasets),"manifests, provenance files and sample CSVs.\n")
