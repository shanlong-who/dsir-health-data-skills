source("scripts/global_release_common.R")
suppressPackageStartupMessages({library(DSIR);library(curl)})
args <- commandArgs(TRUE)
dataset <- args[1]
r <- filter(registry,dataset==.env$dataset)
stopifnot(nrow(r)>0L, length(unique(r$indicator))==1L,length(unique(r$backend))==1L)
phase12 <- r$phase[1] == "12"
backend <- r$backend[1]
indicator <- r$indicator[1]
check <- function(x,multiplier=1L) {
  sources <- dsir_metadata(x)$sources
  stopifnot(nrow(sources)==1L,sources$backend==backend,sources$complete,sources$status=="success",
            sources$retrieval_status=="live",!sources$cache_hit,nrow(x)==sources$record_count*multiplier,nrow(x)>0)
  if(backend=="unsdg") {
    q <- sources$query[[1]]
    stopifnot(q$pages_received==q$expected_pages,q$expected_rows==nrow(x))
  }
  list(rows=as.data.frame(x),sources=sources)
}
combine <- function(parts) list(rows=bind_rows(lapply(parts,`[[`,"rows")),sources=bind_rows(lapply(parts,`[[`,"sources")))
retry <- function(operation, label) {
  for(attempt in seq_len(2L)) {
    result <- tryCatch(operation(),error=identity)
    if(!inherits(result,"error")) return(result)
    message(label," attempt ",attempt,": ",conditionMessage(result))
  }
  stop(label," did not return a validated response")
}
same <- function(main,sample,keys,fields) {
  stopifnot(length(keys)>0L,!anyDuplicated(main[keys]),!anyDuplicated(sample[keys]))
  joined <- merge(main,sample,by=keys,suffixes=c(".main",".sample"))
  stopifnot(nrow(joined)==nrow(sample))
  for(f in fields) stopifnot(isTRUE(all.equal(joined[[paste0(f,".main")]],joined[[paste0(f,".sample")]],tolerance=1e-12)))
}
if(backend=="unsdg") {
  url <- paste0("https://unstats.un.org/sdgs/UNSDGAPIV5/v1/sdg/Indicator/",indicator,"/GeoAreas")
  geo <- retry(function() {
    response <- curl_fetch_memory(url,handle=new_handle(timeout=60,failonerror=TRUE))
    g <- fromJSON(rawToChar(response$content))
    stopifnot(nrow(g)>0L,!anyDuplicated(g$geoAreaCode))
    g
  },"Geography")
  codes <- sort(unique(as.character(geo$geoAreaCode)))
  groups <- split(codes,ceiling(seq_along(codes)/8L))
  fetch <- function(codes,page=400L) {
    p <- check(sdg_data(indicator,area=codes,page_size=page,keep_dimensions=TRUE,keep_metadata=TRUE))
    stopifnot(setequal(p$rows$location,codes))
    p
  }
  fetch_group <- function(i) {
    p <- file.path(global.cache,paste0(dataset,"-batch-",i,".rds"))
    if(file.exists(p)) {
      cached <- readRDS(p)
      if(setequal(cached$rows$location,groups[[i]])) return(cached)
    }
    sub <- groups[[i]]
    result <- tryCatch(fetch(sub),error=function(e) {
      message("Retrying ",dataset," group ",i," in smaller requests: ",conditionMessage(e))
      subparts <- split(sub,ceiling(seq_along(sub)/3L))
      combine(lapply(subparts,function(s) retry(function() fetch(s,200L),paste(s,collapse=","))))
    })
    saveRDS(result,p)
    result
  }
  workers <- if(.Platform$OS.type=="unix") 4L else 1L
  parts <- parallel::mclapply(seq_along(groups),fetch_group,mc.cores=workers,mc.preschedule=FALSE)
  stopifnot(all(vapply(parts,is.list,logical(1))))
  out <- combine(parts)
  stopifnot(setequal(out$rows$location,codes),nrow(out$rows)==sum(out$sources$record_count))
  out$geography <- geo
  out$geography_url <- url
  ref <- retry(function() fetch("704",500L),"Viet Nam SDG")
  dimensions <- grep("^dim_",names(out$rows),value=TRUE)
  for(f in setdiff(dimensions,names(ref$rows))) ref$rows[[f]] <- NA_character_
  if(length(dimensions)) for(f in dimensions) ref$rows[[f]] <- as.character(ref$rows[[f]])
  same(out$rows,ref$rows,c("location","year","series",dimensions),c("value_num","low","high","attr_units"))
} else if(identical(r$product[1],"WHO Global Health Estimates")) {
  sexes <- c("FEMALE","MALE","TOTAL")
  options(DSIR.who_page_size=2500L)
  fetch <- function(sex,area=NULL,year=NULL) {
    p <- check(ghe_data(area=area,year=year,sex=sex,age=r$age[1],cause=as.integer(r$cause[1]),measure=r$series),nrow(r))
    x <- p$rows
    stopifnot(all(x$sex==sex),all(x$age==r$age[1]),all(x$cause_code==r$cause[1]),setequal(x$measure,r$series))
    p
  }
  out <- combine(lapply(sexes,function(sex) retry(function() fetch(sex),paste(dataset,sex))))
  ref <- retry(function() fetch("TOTAL","VNM",max(out$rows$year)),"Viet Nam GHE")
  same(out$rows,ref$rows,c("iso3","year","sex","age","cause_code","measure"),c("value","low","high","unit"))
} else {
  options(DSIR.who_page_size=800L)
  fetch <- function(area=NULL) {
    x <- gho_data(indicator,area=area,backend=backend,keep_dimensions=TRUE,keep_metadata=TRUE,
                  spatial_type=if (phase12) "country" else NULL)
    s <- dsir_metadata(x)$sources
    if (phase12 && nrow(x)==0L && nrow(s)==1L && isTRUE(s$complete) &&
        s$backend==backend && s$status=="empty" && s$retrieval_status=="live" &&
        !s$cache_hit && s$record_count==0L) {
      return(list(rows=as.data.frame(x),sources=s))
    }
    check(x)
  }
  out <- retry(fetch,dataset)
  sample.area <- "VNM"
  if (phase12 && nrow(out$rows)>0L) {
    common <- intersect(c("VNM","PHL",who_countries$iso3),out$rows$location)
    stopifnot(length(common)>0L)
    sample.area <- common[1]
  }
  ref <- retry(function() fetch(sample.area),paste(sample.area,"GHO"))
  if (phase12 && nrow(out$rows)==0L) {
    stopifnot(nrow(ref$rows)==0L)
    out$status <- "no_observations"
  } else {
    stopifnot(nrow(ref$rows)>0L)
    key <- c("location","year","dim1","dim2","dim3")
    same(out$rows,ref$rows,key,c("value_num","low","high","measure_field"))
  }
}
out$verification <- list(rows=nrow(ref$rows),sources=ref$sources)
if (phase12 && exists("sample.area",inherits=FALSE)) out$verification$area <- sample.area
partial <- tempfile(dataset,tmpdir=global.cache)
saveRDS(out,partial)
stopifnot(file.rename(partial,global_file(dataset)))
cat(dataset,nrow(out$rows),"source rows;",nrow(ref$rows),"independently rechecked in",
    if (phase12 && exists("sample.area",inherits=FALSE)) sample.area else "Viet Nam","\n")
