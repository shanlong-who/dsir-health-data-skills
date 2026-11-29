source("scripts/global_release_common.R")
suppressPackageStartupMessages({library(zip);library(yaml);library(curl)})
args <- commandArgs(TRUE)
phase <- as.integer(args[1])
stopifnot(phase %in% 9:12)
version <- global_version(phase)
package.version <- version
if (length(args)>1L) {
  stopifnot(length(args)==2L, phase==12L, identical(args[2],"0.12.1"))
  package.version <- args[2]
}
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
meta$version <- package.version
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
if(phase>=11L) rules <- c(rules,
  "- `hale` is WHO GHO xMart `WHOSIS_000002`, healthy life expectancy at birth in years, by sex. `life_expectancy` uses `WHOSIS_000001` for overall life expectancy. For these GHO files, `SEX_FMLE` is female, `SEX_MLE` male and `SEX_BTSX` both sexes.",
  "- Both `sdg_tb` (UN SDG 3.3.2, `SH_TBS_INCD`, reporting type G) and `tb` (WHO GHO `MDG_0000000020`) publish TB incidence per 100,000 population. Follow an explicit source request. For a comparison, read both country files, give each source's years, values, bounds and link, and use their observed-year intersection if asked. For a general query identify the selected source. Keep each published observation and its provenance separate.",
  "- The UN SDG roster preserves two historical entities as `SDG-530` (Netherlands Antilles) and `SDG-891` (Serbia and Montenegro). Match historical rows by that source key and describe them as historical entities.",
  "- `ghe_diabetes` is WHO GHE diabetes mellitus (cause `800`), all ages, by sex. Select the published count or crude death rate, and give the rate per 100,000 population. Preserve blank bounds and state when a requested age or rate definition is outside the manifest.")
if (phase==12L) {
  search.url <- paste0(sub("catalog.json$", "", record$catalog_url),catalog$search$path)
  discovery <- which(lines=="## Discovery and limits")
  stopifnot(length(discovery)==1L)
  lines[discovery+2L] <- paste(
    sprintf("Start discovery with the [fixed full-directory search index](%s).",search.url),
    "It covers both GHO backends, SDG indicators and series, and GHE causes, measures and published selections.",
    "For a code, lowercase it and keep punctuation and underscores. Use the first character of that key (or `other` if it is not a letter or digit) to select a file in `routes`.",
    "Read that route CSV and the shard or shards whose inclusive `first` to `last` ASCII key range contains the key. Match the exact `key` and check `source`, `kind`, `backend`, `code` and `parent`. Multiple shards can share a key.",
    "For a topic, translate to distinctive English words, lowercase and split on punctuation. Use the same routes for whole words. Start with the most distinctive word, then filter by additional words, source or requested code.",
    "For example, `pcv3` uses route `p`, `3.3.3` uses `3`, and `diabetes` uses `d`.",
    "Paths in the search index and route files resolve against the fixed catalog directory, not the route file directory.",
    sep=" ")
  lines <- append(lines,c("",
    "### Availability states",
    "",
    "- `published` means the exact listed selection has a validated snapshot. Follow its dataset link through the catalog, then check the manifest's scope and read the relevant CSV before returning values.",
    "- `pending_verification` means a catalogue entry was found, with no confirmed published observations for the exact query. SDG indicator rows group series; check their series rows. GHE cause and measure rows are dictionaries; look for `selection` rows with the matching cause (`parent`) and measure (`code`), then check age and sex in the manifest.",
    "- `no_observations` from `search/attempts.json` means the logged query completed with zero records for the exact stated source and scope. Within a published dataset, a missing area or no matching year/stratum can also establish no observations for that selection after reading the required files. State the narrower scope and distinguish it from an out-of-range year, an unsupported dimension, and a blank field on an existing record.",
    "- `retrieval_failed` means an upstream attempt failed or the current chat could not read a required file. Identify which occurred, link the attempt or unreadable file, and leave the affected result unavailable. An empty search result is a catalogue miss for the chosen terms, and a verified numeric zero is an observation.",
    "",
    "For a directory question report source, backend, official name, exact code and status, with a link to the search shard. For logged attempts, read the index's `attempts` file before describing the evidence. Never offer a CSV for an entry without verified observations."
  ),after=discovery+2L)
  if (package.version=="0.12.1") {
    lines <- append(lines,c(
      "",
      "### Verify each requested catalogue entry",
      "",
      "1. If the requested official code is known or identified during a topic search, run the exact-code lookup before answering. Compare the lowercase code with the inclusive `first` and `last` columns in the route CSV; open every matching `path`, including boundary matches. Search within those files for the exact key and retain all rows matching the requested source and code.",
      "2. For multiple backends, read the raw row for each requested backend. Use its `name` and `status` verbatim, and cite the shard that contains the row. A route file only locates a shard. A dataset manifest can confirm observations on its own backend; it cannot confirm another backend's directory entry.",
      "3. If a raw shard is unreadable or only a partial excerpt is available, try its GitHub file view at the same commit and relative path. Use that view only if it shows the relevant row. If the evidence is still unreadable, report a file retrieval failure for that part and link the attempted file. Use `pending_verification` only when that status was actually read on the matched catalogue row."
    ),after=discovery+2L)
  }
  rules <- c(rules,
    "- `pcv3` uses GHO xMart `PCV3`; use the xMart definition and manifest when returning observations. The legacy `PCV3` entry is a separate backend record.",
    "- UN SDG 3.3.3 `SH_STA_MALR` reports malaria cases per 1,000 population at risk. UN SDG 3.7.2 `SP_DYN_ADKL` reports births per 1,000 women in the stated adolescent age group; select the exact age and retain other published breakdowns.",
    "- `SDG-158` refers to the UN source label Other non-specified areas in Eastern Asia. Keep the source label and code without aliasing it to a country.")
}
header <- which(lines=="## Series and dimensions")
stopifnot(length(header)==1L)
lines <- append(lines,c("",rules),after=header)
lines <- c(lines,"","Use a standard Markdown table for numeric results. Leave a blank line before the table and include the header separator row. When the client displays tables as plain text, summarize the essential values in a short list. Link each source file with descriptive text.")
out <- file.path(normalizePath(dirname(global_record(phase)),winslash="/",mustWork=TRUE),
                 paste0(id,"-",package.version,".zip"))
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
if(phase>=11L) {
  legacy.path <- ".codex-plugin/plugin.json"
  legacy <- list(interface=meta$extensions$com.openai$interface,name=meta$name,version=package.version,
                 description=meta$description,author=meta$author,keywords=list(),skills="./skills")
  legacy$interface$longDescription <- meta$description
  dir.create(file.path(temp,dirname(legacy.path)))
  save_json(legacy,file.path(temp,legacy.path))
  files <- c(files,legacy.path)
}
zipr(out,files,root=temp,include_directories=FALSE,mode="mirror")
stopifnot(setequal(zip_list(out)$filename,files))
cat(normalizePath(out,winslash="/"),"\n")
