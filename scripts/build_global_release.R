source("scripts/global_release_common.R")
phase <- as.integer(commandArgs(TRUE)[1])
stopifnot(phase %in% 9:12)
parent <- global_folder(phase-1L)
out <- global_folder(phase)
if(dir.exists(out)) stop("Snapshot already exists.")
stage <- tempfile(".global-",tmpdir="snapshots")
dir.create(stage)
catalog <- read_json(file.path(parent,"catalog.json"))
original <- catalog
version <- global_version(phase)
catalog$release <- version
catalog$snapshot_date <- format(Sys.time(),"%Y-%m-%d",tz="UTC")
catalog$baseline <- list(release="0.8.0",data_commit=baseline.commit,parent_release=original$release,
                         carried_datasets=as.list(names(original$datasets)))
if (phase>9L) {
  preceding <- read_json(global_record(phase-1L))
  stopifnot(preceding$catalog_sha256==checksum(file.path(parent,"catalog.json")))
  catalog$baseline$parent_catalog_url <- preceding$catalog_url
  catalog$baseline$parent_catalog_sha256 <- preceding$catalog_sha256
}
catalog$workflow_run <- Sys.getenv("GITHUB_RUN_ID",unset=NA_character_)
copy <- function(path) {
  target <- file.path(stage,path)
  dir.create(dirname(target),recursive=TRUE,showWarnings=FALSE)
  stopifnot(file.copy(file.path(parent,path),target))
}
copy(catalog$geography$path)
roster <- read_text(file.path(stage,catalog$geography$path))
if (phase==11L) {
  tb.geography <- readRDS(global_file("sdg_tb"))$geography
  historical <- data.frame(source_geo_code=c("530","891"),
    name=c("Netherlands Antilles", "Serbia and Montenegro"))
  labels <- tb.geography$geoAreaName[match(as.integer(historical$source_geo_code),tb.geography$geoAreaCode)]
  stopifnot(identical(trimws(sub(" *\\[former\\]$","",labels)),historical$name))
  historical$area_code <- paste0("SDG-",historical$source_geo_code)
  historical$roster_source <- "UN SDG 3.3.2 GeoAreas (historical entity)"
  roster <- bind_rows(roster,historical)
  write_csv(roster,file.path(stage,catalog$geography$path),na="",eol="\n")
  catalog$geography <- descriptor(stage,catalog$geography$path)
}
if (phase==12L && file.exists(global_file("sdg_adolescent_births"))) {
  geo <- readRDS(global_file("sdg_adolescent_births"))$geography
  extra <- geo[geo$geoAreaCode==158L,]
  if (nrow(extra)>0L) {
    stopifnot(nrow(extra)==1L,extra$geoAreaName=="Other non-specified areas in Eastern Asia")
    roster <- bind_rows(roster,data.frame(area_code="SDG-158",name=extra$geoAreaName,
      source_geo_code="158",roster_source="UN SDG 3.7.2 GeoAreas (source-defined statistical area)"))
    write_csv(roster,file.path(stage,catalog$geography$path),na="",eol="\n")
    catalog$geography <- descriptor(stage,catalog$geography$path)
  }
}
stopifnot(!anyDuplicated(roster$area_code))
for(id in names(original$datasets)) {
  d <- original$datasets[[id]]
  m <- read_json(file.path(parent,d$manifest$path))
  for(f in c(m$areas,list(m$provenance))) {
    copy(f$path)
    same_file(stage,f)
  }
  if(is.null(m$origin_release)) m$origin_release <- m$release
  m$release <- version
  save_json(m,file.path(stage,d$manifest$path))
  catalog$datasets[[id]]$manifest <- descriptor(stage,d$manifest$path)
}
normalize <- function(input,r) {
  x <- input$rows
  x$low <- as.numeric(x$low)
  x$high <- as.numeric(x$high)
  if(r$backend[1]=="unsdg") {
    x$area_code <- roster$area_code[match(as.integer(x$location),as.integer(roster$source_geo_code))]
    aggregates <- c(1,2,5,9,11,13,14,15,17,18,19,21,29,30,34,35,39,53,54,57,61,62,142,143,145,
                    150,151,154,155,199,202,419,432,513,514,515,543,722,747,753)
    unassigned <- unique(as.integer(x$location[is.na(x$area_code)]))
    if(!all(unassigned %in% aggregates)) stop("Unclassified SDG geographies: ",paste(setdiff(unassigned,aggregates),collapse=", "))
    stopifnot(all(x$id==r$indicator[1]),all(x$series %in% r$series))
    dims <- grep("^dim_",names(x),value=TRUE)
    names(x)[match(intersect(c("dim_age","dim_sex"),dims),names(x))] <- sub("^dim_","",intersect(c("dim_age","dim_sex"),dims))
    dims <- ifelse(dims %in% c("dim_age","dim_sex"),sub("^dim_","",dims),dims)
    take <- transmute(x,area_code,year,series_code=series,source_unit=attr_units,estimate=value_num,low,high,across(all_of(dims)))
    if(!"dim_reporting_type" %in% dims) stop("SDG reporting type is unavailable.")
    take <- filter(take,dim_reporting_type=="G")
    if(r$dataset[1]=="neonatal") stopifnot(all(take$age=="<1M"))
  } else if(r$product[1]=="WHO Global Health Estimates") {
    x$area_code <- roster$area_code[match(x$iso3,roster$iso3)]
    stopifnot(!anyNA(x$area_code),all(x$age==r$age[1]),all(x$cause_code==r$cause[1]),
              setequal(x$sex,c("FEMALE","MALE","TOTAL")),
              all(is.na(x$low[x$measure=="death_rate"])),all(is.na(x$high[x$measure=="death_rate"])))
    take <- transmute(x,area_code,year,series_code=measure,source_unit=unit,estimate=value,low,high,age,sex,cause_code)
  } else {
    match.area <- coalesce(match(x$location,roster$iso3),match(x$location,roster$m49))
    x$area_code <- roster$area_code[match.area]
    stopifnot(all(x$spatial_type[is.na(match.area)] %in% c("GLOBAL","REGION","WORLDBANKINCOMEGROUP")),
              !anyDuplicated(x$observation_id),all(x$id==r$indicator[1]),all(x$time_type=="YEAR"))
    dims <- grep("^dim[123]$",names(x),value=TRUE)
    dims <- dims[vapply(x[dims],function(v) any(!is.na(v)&nzchar(v)),logical(1))]
    take <- transmute(x,area_code,year,series_code=id,source_unit=measure_field,estimate=value_num,low,high,across(all_of(dims)))
    for(d in dims) {
      type <- paste0(d,"_type")
      observed <- unique(x[[type]][!is.na(x[[d]])])
      if(length(observed)==1L&&identical(observed,"SEX")) names(take)[names(take)==d] <- "sex"
    }
  }
  out <- filter(take,!is.na(area_code))
  list(rows=out,excluded_rows=nrow(x)-nrow(out))
}
coverage <- function(x) list(first_year=min(x$year),last_year=max(x$year),areas=n_distinct(x$area_code),rows=nrow(x),
  value_missing=sum(is.na(x$estimate)),lower_missing=sum(is.na(x$low)),upper_missing=sum(is.na(x$high)))
phase12.evidence <- list()
for(id in unique(registry$dataset[registry$phase==as.character(phase)])) {
  r <- filter(registry,dataset==id)
  if (phase==12L) {
    result.path <- file.path(global.cache,paste0(id,"-attempt.json"))
    result <- read_json(result.path)
    stopifnot(identical(result$dataset,id))
    if (identical(result$status,"retrieval_failed")) {
      phase12.evidence[[id]] <- result
      next
    }
    stopifnot(identical(result$status,"fetched"))
  }
  input <- readRDS(global_file(id))
  if (phase==12L && identical(input$status,"no_observations")) {
    stopifnot(nrow(input$rows)==0L,input$verification$rows==0L,
              isTRUE(input$sources$complete),input$sources$status=="empty")
    result$status <- "no_observations"
    result$sources <- list(global=input$sources,independent_sample=input$verification)
    phase12.evidence[[id]] <- result
    next
  }
  p <- normalize(input,r)
  x <- p$rows
  dimensions <- setdiff(names(x),c("area_code","year","series_code","source_unit","estimate","low","high"))
  dimensions <- dimensions[vapply(x[dimensions],function(col) any(!is.na(col)&nzchar(col)),logical(1))]
  keys <- c("area_code","year","series_code",dimensions)
  idx <- match(x$series_code,r$series)
  stopifnot(setequal(x$series_code,r$series),all(x$source_unit==r$source_unit[idx]),!anyDuplicated(x[keys]),
            !anyNA(x[c("area_code","year","series_code")]),all(x$estimate>=0,na.rm=TRUE),
            all(x$low<=x$high,na.rm=TRUE),all(x$low<=x$estimate,na.rm=TRUE),all(x$estimate<=x$high,na.rm=TRUE))
  if(all(r$unit=="Percent")) stopifnot(all(x$estimate<=100,na.rm=TRUE))
  x$audit_unit <- r$unit[idx]
  x <- x[do.call(order,x[keys]),c("area_code","year","series_code","audit_unit","estimate","low","high",dimensions)]
  places <- split(x,x$area_code)
  dir.create(file.path(stage,id,"areas"),recursive=TRUE)
  files <- lapply(names(places),function(area) {
    file <- paste0(id,"/areas/",area,".csv")
    write_csv(places[[area]],file.path(stage,file),na="",eol="\n")
    c(descriptor(stage,file),list(rows=nrow(places[[area]])))
  })
  names(files) <- names(places)
  series <- lapply(seq_len(nrow(r)),function(i) {
    z <- filter(x,series_code==r$series[i])
    strata <- setNames(lapply(dimensions,function(d) as.list(sort(unique(z[[d]])))),dimensions)
    c(list(code=r$series[i],name=r$name[i],unit=r$unit[i],source_unit=r$source_unit[i],
           denominator=r$denominator[i],dimensions=strata),coverage(z))
  })
  strata <- summarize(x,areas=n_distinct(area_code),first_year=min(year),last_year=max(year),rows=n(),
                      valid_estimates=sum(!is.na(estimate)),.by=all_of(c("series_code",dimensions)))
  prov <- paste0(id,"/provenance.json")
  save_json(list(dsir_version=as.character(packageVersion("DSIR")),workflow_run=catalog$workflow_run,
                 source_rows=nrow(input$rows),excluded_rows=p$excluded_rows,export_rows=nrow(x),
                 sources=input$sources,independent_sample=input$verification,geo_url=input$geography_url),file.path(stage,prov))
  time <- sort(unique(input$sources$retrieved_at))
  manifest <- paste0(id,"/manifest.json")
  save_json(list(release=version,dataset=id,product=r$product[1],indicator=r$indicator[1],
                 backend=r$backend[1],scope="global_country_area",geography=catalog$geography$path,
                 retrieved_from=time[1],retrieved_through=tail(time,1),
                 area_count=length(places),row_count=nrow(x),key_dimensions=as.list(dimensions),
                 coverage_by_stratum=strata,series=series,areas=files,provenance=descriptor(stage,prov)),file.path(stage,manifest))
  catalog$datasets[[id]] <- list(indicator=r$indicator[1],product=r$product[1],series=series,manifest=descriptor(stage,manifest))
  if (phase==12L) {
    result$status <- "published"
    result$manifest <- manifest
    result$rows <- nrow(x)
    phase12.evidence[[id]] <- result
  }
  cat(id,length(places),"areas and",nrow(x),"rows\n")
}
source("scripts/global_release_index.R")
catalog$index <- rebuild_index(original$index,parent,stage,catalog)
if (phase==12L) {
  source("scripts/phase12_search_index.R")
  catalog$search <- build_phase12_search(stage,catalog,phase12.evidence)
}
save_json(catalog,file.path(stage,"catalog.json"))
stopifnot(file.rename(stage,out))
