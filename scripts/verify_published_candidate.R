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
if (phase==12L) {
  search <- parse_json(linked(catalog$search))
  invisible(linked(search$attempts))
  stopifnot(search$release==record$version)
  for (query in c("pcv3","whs4_117","3.3.3","3.7.2","diabetes")) {
    route <- read_csv(I(linked(search$routes[[substr(query,1,1)]])), show_col_types=FALSE,
                      col_types=cols(first=col_character(),last=col_character(),.default=col_guess()))
    target <- vapply(seq_len(nrow(route)),function(i) {
      order(c(route$first[i],query,route$last[i]),method="radix")[2L]==2L
    },logical(1))
    matches <- bind_rows(lapply(which(target),function(i) {
      read_csv(I(linked(as.list(route[i,]))), show_col_types=FALSE, col_types=cols(.default=col_character()))
    }))
    stopifnot(any(matches$key==query))
  }
}
for(id in names(catalog$datasets)) {
  manifest <- parse_json(linked(catalog$datasets[[id]]$manifest))
  invisible(linked(manifest$provenance))
  area <- if(id=="road") "NIU" else if("VNM" %in% names(manifest$areas)) "VNM" else names(manifest$areas)[1]
  result <- read_csv(I(linked(manifest$areas[[area]])),show_col_types=FALSE)
  stopifnot(nrow(result)==manifest$areas[[area]]$rows,all(result$area_code==area))
}
cat("PASS: public catalog, geography, index, and",length(catalog$datasets),"manifests, provenance files and sample CSVs.\n")
