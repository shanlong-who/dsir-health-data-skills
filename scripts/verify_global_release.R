source("scripts/global_release_common.R")
phase <- as.integer(commandArgs(TRUE)[1])
root <- global_folder(phase)
version <- global_version(phase)
catalog <- read_json(file.path(root,"catalog.json"))
parent <- read_json(file.path(global_folder(phase-1L),"catalog.json"))
baseline <- read_json("snapshots/phase8/catalog.json")
if(phase %in% c(11L,12L)) {
  preceding <- read_json(global_record(phase-1L))
  stopifnot(identical(catalog$baseline$parent_catalog_url,preceding$catalog_url),
            identical(catalog$baseline$parent_catalog_sha256,preceding$catalog_sha256),
            checksum(file.path(global_folder(phase-1L),"catalog.json"))==preceding$catalog_sha256)
}
stopifnot(catalog$release==version,catalog$baseline$data_commit==baseline.commit,
          all(names(parent$datasets) %in% names(catalog$datasets)))
verify <- function(f) {
  path <- file.path(root,f$path)
  con <- file(path,"rb")
  on.exit(close(con))
  b <- readBin(con,"raw",n=file.size(path))
  stopifnot(length(b)==f$bytes,digest::digest(b,algo="sha256",serialize=FALSE)==f$sha256)
  invisible(rawToChar(b))
}
verify(catalog$geography)
for(id in setdiff(names(catalog$index),"discovery")) verify(catalog$index[[id]])
if (phase==12L) {
  source("scripts/verify_phase12_search.R")
  verify_phase12_search(root,catalog,verify)
}
published <- read_text(file.path(root,catalog$index$published$path))
stopifnot(nrow(published)==sum(vapply(catalog$datasets,function(x) length(x$series),integer(1))),
          all(published$status=="snapshot_available"))
agendas <- list()
for(id in names(catalog$datasets)) {
  d <- catalog$datasets[[id]]
  m <- parse_json(verify(d$manifest))
  p <- parse_json(verify(m$provenance))
  stopifnot(m$release==version,m$dataset==id,
            sum(vapply(m$areas,`[[`,integer(1),"rows"))==m$row_count,
            length(m$areas)==m$area_count,identical(m$series,d$series))
  if(id %in% names(parent$datasets)) {
    older <- read_json(file.path(global_folder(phase-1L),parent$datasets[[id]]$manifest$path))
    stopifnot(identical(m$areas,older$areas),identical(m$provenance,older$provenance),identical(m$series,older$series))
  } else {
    stopifnot(all(vapply(p$sources,function(s) isTRUE(s$complete)&&identical(s$retrieval_status,"live"),logical(1))),
              p$independent_sample$rows>0L,p$source_rows-p$excluded_rows==m$row_count)
  }
  for(area in names(m$areas)) {
    rows <- read_csv(I(verify(m$areas[[area]])),col_types=cols(.default=col_character()),show_col_types=FALSE)
    keys <- c("area_code","year","series_code",intersect(c("age","sex","cause_code","dim_reporting_type"),names(rows)))
    if(!is.null(m$key_dimensions)) keys <- unique(c(keys,unlist(m$key_dimensions)))
    stopifnot(nrow(rows)==m$areas[[area]]$rows,all(rows$area_code==area),!anyDuplicated(rows[keys]),
              all(as.numeric(rows$low)<=as.numeric(rows$high),na.rm=TRUE),
              all(as.numeric(rows$low)<=as.numeric(rows$estimate),na.rm=TRUE),
              all(as.numeric(rows$estimate)<=as.numeric(rows$high),na.rm=TRUE))
    if(id %in% c("ghe_ihd","ghe_diabetes")) stopifnot(all(rows$cause_code==d$indicator),all(rows$age=="TOTAL"),
      setequal(rows$sex,c("FEMALE","MALE","TOTAL")),all(is.na(rows$low[rows$series_code=="death_rate"])),
      all(is.na(rows$high[rows$series_code=="death_rate"])))
  }
  agendas[[id]] <- data.frame(dataset=id,areas=m$area_count,rows=m$row_count,first_year=min(vapply(m$series,`[[`,integer(1),"first_year")),
     last_year=max(vapply(m$series,`[[`,integer(1),"last_year")),files=length(m$areas))
}
niu <- read_text(file.path(root,"road/areas/NIU.csv"))
stopifnot(all(niu$estimate=="0"),all(is.na(niu$low[niu$series_code=="SH_STA_TRAFN"])),
          all(is.na(niu$high[niu$series_code=="SH_STA_TRAFN"])),all(niu$low[niu$series_code=="SH_STA_TRAF"]=="0"),
          all(niu$high[niu$series_code=="SH_STA_TRAF"]=="0"),
          !("2020" %in% read_text(file.path(root,"sba/areas/VNM.csv"))$year))
phase8 <- names(baseline$datasets)
for(id in phase8) {
  old <- read_json(file.path("snapshots/phase8",baseline$datasets[[id]]$manifest$path))
  new <- read_json(file.path(root,catalog$datasets[[id]]$manifest$path))
  stopifnot(identical(old$areas,new$areas),identical(old$provenance,new$provenance))
}
out <- dirname(global_record(phase))
dir.create(out,recursive=TRUE,showWarnings=FALSE)
report <- bind_rows(agendas)
write_csv(report,file.path(out,"validation-summary.csv"),eol="\n")
if(phase==11L) {
  source("scripts/compare_phase11_tb.R")
  compare_tb(root,out)
}
print(report)
cat("PASS:",version,sum(report$rows),"rows,",sum(report$files),"independently hashed CSV files, Phase 8 regression.\n")
