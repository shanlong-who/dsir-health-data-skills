source("scripts/global_release_common.R")
args <- commandArgs(TRUE)
phase <- as.integer(args[1])
revision <- args[2]
root <- global_folder(phase)
run <- Sys.getenv("GITHUB_RUN_ID")
stopifnot(grepl("^[a-f0-9]{40}$",revision),grepl("^[0-9]+$",run))
catalog <- read_json(file.path(root,"catalog.json"))
stopifnot(catalog$release==global_version(phase),catalog$workflow_run==run)
record <- list(version=catalog$release,run_id=run,baseline=catalog$baseline,
               catalog_url=paste0(fixed_raw,revision,"/",root,"/catalog.json"),
               catalog_sha256=checksum(file.path(root,"catalog.json")))
save_json(record,global_record(phase))
