suppressPackageStartupMessages({
  library(dplyr)
  library(jsonlite)
  library(readr)
})
registry <- read_csv("config/global-release-series.csv",col_types=cols(.default=col_character()),
                     show_col_types=FALSE)
stopifnot(!anyDuplicated(registry[c("dataset","series")]),!anyNA(registry[c("phase","dataset","series","backend")]))
global.cache <- Sys.getenv("DSIR_GLOBAL_CACHE",unset=file.path(tempdir(),"dsir-global"))
dir.create(global.cache,recursive=TRUE,showWarnings=FALSE)
global_version <- function(phase) paste0("0.",phase,".0")
global_folder <- function(phase) paste0("snapshots/phase",phase)
global_record <- function(phase) paste0("releases/phase",phase,"/release.json")
global_file <- function(dataset) file.path(global.cache,paste0(dataset,".rds"))
read_text <- function(path) read_csv(path,col_types=cols(.default=col_character()),show_col_types=FALSE)
save_json <- function(x,path) {
  t <- toJSON(x,pretty=TRUE,auto_unbox=TRUE,null="null",na="null",digits=NA)
  writeBin(charToRaw(enc2utf8(paste0(t,"\n"))),path)
}
checksum <- function(path) {
  f <- file(path,"rb")
  on.exit(close(f))
  paste(as.character(openssl::sha256(f)),collapse="")
}
descriptor <- function(root,path) list(path=path,sha256=checksum(file.path(root,path)),bytes=unname(file.size(file.path(root,path))))
same_file <- function(root,ref) {
  actual <- descriptor(root,ref$path)
  stopifnot(actual$sha256==ref$sha256,actual$bytes==ref$bytes)
  invisible(TRUE)
}
fixed_raw <- "https://raw.githubusercontent.com/shanlong-who/dsir-health-data-skills/"
baseline.commit <- "b1c61e8901e9bb1d2bd4e20136b1804fc63b5ca0"
