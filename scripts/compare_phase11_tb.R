compare_tb <- function(root,out) {
  read_tb <- function(id) {
    m <- read_json(file.path(root,id,"manifest.json"))
    rows <- bind_rows(lapply(m$areas,function(f) read_text(file.path(root,f$path))))
    stopifnot(length(m$series)==1L,unique(rows$audit_unit)=="Cases per 100000 population",
              !anyDuplicated(rows[c("area_code","year")]))
    select(rows,area_code,year,estimate,low,high)
  }
  who <- read_tb("tb")
  sdg <- read_tb("sdg_tb")
  z <- merge(who,sdg,by=c("area_code","year"),suffixes=c(".gho",".sdg"))
  stopifnot(nrow(z)>0L,"VNM" %in% z$area_code)
  equal_numeric <- function(a,b) !is.na(a)&!is.na(b)&abs(as.numeric(a)-as.numeric(b))<1e-9
  values <- !is.na(z$estimate.gho)&!is.na(z$estimate.sdg)
  compared <- data.frame(
    paired_area_years=nrow(z),paired_areas=n_distinct(z$area_code),paired_values=sum(values),
    equal_estimates=sum(equal_numeric(z$estimate.gho,z$estimate.sdg)),
    differing_estimates=sum(values&!equal_numeric(z$estimate.gho,z$estimate.sdg)),
    gho_only_area_years=nrow(who)-nrow(z),sdg_only_area_years=nrow(sdg)-nrow(z),
    equal_lower_bounds=sum(equal_numeric(z$low.gho,z$low.sdg)),
    equal_upper_bounds=sum(equal_numeric(z$high.gho,z$high.sdg)))
  write_csv(compared,file.path(out,"tb-source-overlap.csv"),eol="\n")
  print(compared)
}
