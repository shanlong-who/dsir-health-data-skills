search_key <- function(x) tolower(trimws(x))
search_bucket <- function(key) ifelse(grepl("^[a-z0-9]", key), substr(key, 1L, 1L), "other")
search_words <- function(x) {
  x <- search_key(x)
  # Preserve scientific unit tokens on Windows and Linux.
  x <- chartr("\u2080\u2081\u2082\u2083\u2084\u2085\u2086\u2087\u2088\u2089",
              "0123456789", x)
  x <- gsub("\u00b5", "u", x, fixed = TRUE)
  x <- iconv(x, to = "ASCII//TRANSLIT", sub = " ")
  words <- strsplit(x, "[^a-z0-9]+")
  lapply(words, function(w) {
    unique(w[nchar(w) >= 2L & !w %in% c("of", "in", "the", "and", "to", "for", "by", "per", "or", "with", "at", "from")])
  })
}

phase12_entries <- function(directory, published, results) {
  attempt <- bind_rows(lapply(results, function(x) {
    data.frame(backend=x$backend, parent=x$indicator, code=unlist(x$series), status=x$status, attempt=x$dataset)
  }))
  results_for <- function(entries, pub, key) {
    i <- match(key(entries), key(pub))
    entries$dataset <- pub$dataset[i]
    j <- match(key(entries), key(attempt))
    entries$attempt <- attempt$attempt[j]
    entries$status <- ifelse(!is.na(entries$dataset), "published",
                             coalesce(attempt$status[j], "pending_verification"))
    entries
  }
  gho <- transmute(directory$gho, source="gho", kind="indicator", backend,
                   code, parent=code, name)
  gho <- results_for(gho, transmute(filter(published, grepl("^WHO Global Health Observatory", product)),
                           backend, code=series, dataset), function(x) paste(x$backend, x$code))

  sdg <- transmute(directory$sdg, source="sdg", kind="series", backend="unsdg",
                   code=series, parent=indicator, name)
  sdg <- results_for(sdg, transmute(filter(published, backend=="unsdg"), backend, parent=indicator,
                     code=series, dataset), function(x) paste(x$backend, x$parent, x$code))
  sdg.ind <- directory$sdg_indicators
  if (is.null(sdg.ind)) sdg.ind <- distinct(transmute(sdg, code=parent, name=parent))
  sdg.ind <- bind_rows(sdg.ind, anti_join(distinct(transmute(sdg, code=parent, name=parent)),
                                         sdg.ind, by="code"))
  sdg.ind <- transmute(sdg.ind, source="sdg", kind="indicator", backend="unsdg", code,
                       parent=code, name, status="pending_verification")

  ghe <- filter(published, product=="WHO Global Health Estimates")
  causes <- transmute(directory$ghe_causes, source="ghe", kind="cause", backend="xmart",
                      code=as.character(cause_code), parent=code, name=cause_name,
                      status="pending_verification")
  measures <- transmute(directory$ghe_measures, source="ghe", kind="measure", backend="xmart",
                        code, parent=code, name=label, status="pending_verification")
  selections <- transmute(ghe, source="ghe", kind="selection", backend, code=series,
                          parent=indicator, name, status="published", dataset)
  entries <- bind_rows(gho, sdg.ind, sdg, causes, measures, selections)
  entries$name <- trimws(gsub("[[:space:]]+", " ", coalesce(entries$name, entries$code)))
  stopifnot(!anyDuplicated(entries[c("source","kind","backend","code","parent","dataset")]))
  entries
}

build_phase12_search <- function(root, catalog, results) {
  directory <- readRDS(file.path(global.cache, "phase12-directory.rds"))
  published <- read_text(file.path(root, catalog$index$published$path))
  entries <- phase12_entries(directory, published, results)
  save_csv <- function(table, path) {
    write_csv(table, file.path(root,path), na="", eol="\n")
    descriptor(root,path)
  }
  save_metadata <- function(x, path) {
    save_json(x, file.path(root,path))
    descriptor(root,path)
  }
  dir.create(file.path(root, "search"))
  save_csv(entries, "search/entries.csv")
  terms <- search_words(entries$name)
  keys <- Map(function(words, code, parent) unique(c(search_key(c(code, parent)), words)),
              terms, entries$code, entries$parent)
  postings <- entries[rep(seq_len(nrow(entries)), lengths(keys)),]
  postings <- bind_cols(key=unlist(keys, use.names=FALSE), postings)
  postings <- postings[order(postings$key,postings$source,postings$code,method="radix"),]
  row.bytes <- rowSums(vapply(postings, function(x) nchar(coalesce(x, ""), type="bytes") +
                               nchar(gsub('[^"]', "", coalesce(x, "")), type="bytes") + 3L,
                             integer(nrow(postings)))) + 1L
  buckets <- split(seq_len(nrow(postings)), search_bucket(postings$key))
  routes <- lapply(names(buckets), function(bucket) {
    indices <- buckets[[bucket]]
    pages <- split(indices, floor(cumsum(row.bytes[indices])/12000L))
    route <- bind_rows(lapply(seq_along(pages), function(i) {
      x <- postings[pages[[i]],]
      file <- save_csv(x, sprintf("search/%s-%03d.csv", bucket, i))
      stopifnot(file$bytes <= 16000L)
      as.data.frame(c(list(first=x$key[1],last=tail(x$key,1),rows=nrow(x)), file))
    }))
    save_csv(route, paste0("search/", bucket, ".csv"))
  })
  names(routes) <- names(buckets)
  summary <- count(entries, source, kind, status)
  save_metadata(list(
    schema=1L, release=catalog$release,
    definitions=list(published="Validated observations and manifest for a selected scope.",
      pending_verification="Catalogue entry discovered; observations have not been validated for publication.",
      no_observations="A complete request verified zero rows for the exact recorded scope.",
      retrieval_failed="The recorded request failed to establish complete verified observations."),
    sources=directory$evidence, coverage=summary, routes=routes,
    entries=descriptor(root,"search/entries.csv"),
    attempts=save_metadata(results,"search/attempts.json")
  ),"search/index.json")
}

read_phase12_search <- function(root, search, key) {
  key <- search_key(key)
  ref <- search$routes[[search_bucket(key)]]
  if (is.null(ref)) return(data.frame())
  routes <- read_text(file.path(root,ref$path))
  contains <- Map(function(first,last) order(c(first,key,last),method="radix")[2L]==2L,
                  routes$first,routes$last)
  found <- bind_rows(lapply(routes$path[unlist(contains)],function(path) {
    filter(read_text(file.path(root,path)), .data$key == .env$key)
  }))
  found
}
