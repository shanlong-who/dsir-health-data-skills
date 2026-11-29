source("scripts/global_release_common.R")
suppressPackageStartupMessages({library(zip);library(yaml);library(curl)})
phase <- as.integer(commandArgs(TRUE)[1])
stopifnot(phase %in% 9:11)
version <- global_version(phase)
record <- read_json(global_record(phase))
root <- global_folder(phase)
catalog <- read_json(file.path(root,"catalog.json"))
stopifnot(record$version==version,catalog$release==version,checksum(file.path(root,"catalog.json"))==record$catalog_sha256)
remote <- curl_fetch_memory(record$catalog_url,handle=new_handle(failonerror=TRUE,timeout=45))
stopifnot(remote$status_code==200,digest::digest(remote$content,algo="sha256",serialize=FALSE)==record$catalog_sha256)
id <- "dsir-global-series-release-pilot"
source.root <- "plugins/dsir-global-health-series-pilot"
meta <- read_json(file.path(source.root,"plugin.json"))
meta$name <- id
meta$version <- version
meta$extensions$com.openai$interface$displayName <- paste("DSIR Global Snapshot Pilot Phase",phase)
meta$extensions$com.openai$interface$developerName <- meta$author$name
meta$extensions$com.openai$interface$defaultPrompt <- "For Viet Nam, compare the latest neonatal and under-five mortality rates. Include units, years, bounds and the source CSV links."
lines <- readLines(file.path(source.root,"skills/dsir-global-health-series-pilot/SKILL.md"),encoding="UTF-8")
lines[lines=="name: dsir-global-health-series-pilot"] <- paste0("name: ",id)
catalog.line <- startsWith(lines,"Open the [fixed Phase 8 catalog]")
stopifnot(sum(catalog.line)==1L)
lines[catalog.line] <- sprintf(paste0(
  "Open the [fixed Phase %d catalog](%s) and confirm release %s and scope `global_country_area`. ",
  "Use the conversation's web search or file reader for this step, including when no plugin-specific query tool is listed. ",
  "Resolve all `path` fields against the directory of that exact catalog. ",
  "If reading fails, identify the file and give its fixed link. Treat this as a retrieval error and leave unverified values blank."),
  phase,record$catalog_url,version)
rules <- c(
  "- `mcv2` is GHO xMart `MCV2`, coverage of the second measles-containing vaccine dose at the nationally recommended age. Use the observed year and published country unit.",
  "- `neonatal` is UN SDG 3.2.2. `SH_DYN_NMRT` is deaths per 1,000 live births, and `SH_DYN_NMRTN` is the published count. The source uses `<1M` for the neonatal stratum. Consult the manifest for available sex codes and use published `BOTHSEX` for unstratified requests.",
  "- `ghe_ihd` is GHE ischaemic heart disease (cause `1130`), all ages (`TOTAL`), by sex. Select `deaths` or the crude `death_rate` as requested. Keep each measure's reported bounds.")
if(phase>=10L) rules <- c(rules,
  "- `life_expectancy` is GHO xMart `WHOSIS_000001`, life expectancy at birth in years. Consult and label the published sex stratum.",
  "- `maternal` is SDG 3.1.1, `SH_STA_MORT`, maternal deaths per 100,000 live births. `sba` is skilled birth attendance, as a percentage of live births. Use each separate unit and intersect observed years only if asked.",
  "- `ghe_daly` is GHE stroke (cause `1140`), all ages, `daly` by sex. Its unit is years of healthy life lost. Retrieve stroke deaths or death rates separately from `ghe_extended`.")
if(phase==11L) rules <- c(rules,
  "- `hale` is WHO GHO xMart `WHOSIS_000002`, healthy life expectancy at birth in years, by sex. `life_expectancy` uses `WHOSIS_000001` for overall life expectancy. For these GHO files, `SEX_FMLE` is female, `SEX_MLE` male and `SEX_BTSX` both sexes.",
  "- Both `sdg_tb` (UN SDG 3.3.2, `SH_TBS_INCD`, reporting type G) and `tb` (WHO GHO `MDG_0000000020`) publish TB incidence per 100,000 population. Follow an explicit source request. For a comparison, read both country files, give each source's years, values, bounds and link, and use their observed-year intersection if asked. For a general query identify the selected source. Keep each published observation and its provenance separate.",
  "- The UN SDG roster preserves two historical entities as `SDG-530` (Netherlands Antilles) and `SDG-891` (Serbia and Montenegro). Match historical rows by that source key and describe them as historical entities.",
  "- `ghe_diabetes` is WHO GHE diabetes mellitus (cause `800`), all ages, by sex. Select the published count or crude death rate, and give the rate per 100,000 population. Preserve blank bounds and state when a requested age or rate definition is outside the manifest.")
header <- which(lines=="## Series and dimensions")
stopifnot(length(header)==1L)
lines <- append(lines,c("",rules),after=header)
lines <- c(lines,"","Use a standard Markdown table for numeric results. Leave a blank line before the table and include the header separator row. When the client displays tables as plain text, summarize the essential values in a short list. Link each source file with descriptive text.")
out <- file.path(normalizePath(dirname(global_record(phase)),winslash="/",mustWork=TRUE),
                 paste0(id,"-",version,".zip"))
temp <- tempfile("global-plugin-")
dir.create(temp)
skill <- paste0("skills/",id,"/SKILL.md")
dir.create(file.path(temp,dirname(skill)),recursive=TRUE)
save_json(meta,file.path(temp,"plugin.json"))
writeBin(charToRaw(enc2utf8(paste0(paste(lines,collapse="\n"),"\n"))),file.path(temp,skill))
front <- yaml.load(paste(lines[2:3],collapse="\n"))
stopifnot(front$name==meta$name,nchar(meta$extensions$com.openai$interface$shortDescription)<=30L,
          sum(grepl(record$catalog_url,lines,fixed=TRUE))==1L)
files <- c("plugin.json",skill)
if(phase==11L) {
  legacy.path <- ".codex-plugin/plugin.json"
  legacy <- list(interface=meta$extensions$com.openai$interface,name=meta$name,version=version,
                 description=meta$description,author=meta$author,keywords=list(),skills="./skills")
  legacy$interface$longDescription <- meta$description
  dir.create(file.path(temp,dirname(legacy.path)))
  save_json(legacy,file.path(temp,legacy.path))
  files <- c(files,legacy.path)
}
zipr(out,files,root=temp,include_directories=FALSE,mode="mirror")
stopifnot(setequal(zip_list(out)$filename,files))
cat(normalizePath(out,winslash="/"),"\n")
