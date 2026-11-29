rebuild_index <- function(previous,parent,stage,catalog) {
  write_index <- function(x,path) {
    dir.create(dirname(file.path(stage,path)),recursive=TRUE,showWarnings=FALSE)
    write_csv(x,file.path(stage,path),na="",eol="\n")
    descriptor(stage,path)
  }
  published <- bind_rows(lapply(names(catalog$datasets),function(id) {
    entry <- catalog$datasets[[id]]
    m <- read_json(file.path(stage,entry$manifest$path))
    bind_rows(lapply(entry$series,function(s) data.frame(dataset=id,product=entry$product,backend=m$backend,
        indicator=entry$indicator,series=s$code,name=s$name,unit=s$unit,first_year=s$first_year,last_year=s$last_year,
        areas=s$areas,rows=s$rows,status="snapshot_available",manifest=entry$manifest$path)))
  }))
  x <- previous
  x$published <- write_index(published,previous$published$path)
  gho <- read_text(file.path(parent,previous$gho$path))
  i <- match(paste(gho$backend,gho$code),paste(published$backend,published$series))
  gho$dataset <- coalesce(published$dataset[i],gho$dataset)
  gho$status[!is.na(gho$dataset)] <- "snapshot_available"
  x$gho <- write_index(gho,previous$gho$path)
  sdg <- read_text(file.path(parent,previous$sdg$path))
  i <- match(paste(sdg$indicator,sdg$series),paste(published$indicator,published$series))
  sdg$dataset <- coalesce(published$dataset[i],sdg$dataset)
  sdg$status[!is.na(sdg$dataset)] <- "snapshot_available"
  x$sdg <- write_index(sdg,previous$sdg$path)
  gh <- filter(published,product=="WHO Global Health Estimates")
  causes <- read_text(file.path(parent,previous$ghe_causes$path))
  causes$status[causes$cause_code %in% gh$indicator] <- "selected_strata_snapshotted"
  x$ghe_causes <- write_index(causes,previous$ghe_causes$path)
  measures <- read_text(file.path(parent,previous$ghe_measures$path))
  measures$status[measures$code %in% gh$series] <- "selected_strata_snapshotted"
  x$ghe_measures <- write_index(measures,previous$ghe_measures$path)
  x
}
