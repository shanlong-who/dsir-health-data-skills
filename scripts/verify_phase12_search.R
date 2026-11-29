source("scripts/phase12_search_index.R")

verify_phase12_search <- function(root, catalog, verify) {
  index <- parse_json(verify(catalog$search))
  entries <- read_csv(I(verify(index$entries)), col_types=cols(.default=col_character()), show_col_types=FALSE)
  attempts <- parse_json(verify(index$attempts))
  target <- filter(registry, phase=="12")
  stopifnot(index$release==catalog$release, index$schema==1L,
            setequal(names(attempts), target$dataset), any(entries$status=="published"),
            all(entries$status %in% names(index$definitions)),
            all(vapply(index$sources, function(s) s$status %in% c("refreshed","carried_forward"), logical(1))))
  identity <- c("source","kind","backend","code","parent","name","status","dataset","attempt")
  all.postings <- bind_rows(lapply(names(index$routes), function(bucket) {
    table <- read_csv(I(verify(index$routes[[bucket]])), show_col_types=FALSE,
      col_types=cols(first=col_character(), last=col_character(), .default=col_guess()))
    stopifnot(!anyDuplicated(table$path))
    bind_rows(lapply(seq_len(nrow(table)), function(i) {
      shard <- read_csv(I(verify(as.list(table[i,]))), col_types=cols(.default=col_character()),
                        show_col_types=FALSE)
      stopifnot(nrow(shard)==table$rows[i], shard$key[1]==table$first[i],
                tail(shard$key,1)==table$last[i], all(search_bucket(shard$key)==bucket),
                identical(order(shard$key,method="radix"), seq_len(nrow(shard))))
      shard
    }))
  }))
  keys <- Map(function(words, code, parent) unique(c(search_key(c(code, parent)), words)),
              search_words(entries$name), entries$code, entries$parent)
  expected <- bind_cols(key=unlist(keys, use.names=FALSE),
                       entries[rep(seq_len(nrow(entries)), lengths(keys)), identity])
  columns <- c("key", identity)
  stopifnot(nrow(expected)==nrow(all.postings), !anyDuplicated(all.postings[columns]),
            nrow(anti_join(expected, all.postings, by=columns))==0L)
  for (id in names(attempts)) {
    result <- attempts[[id]]
    entry <- filter(entries, attempt==id)
    stopifnot(nrow(entry)>0L, all(entry$status==result$status),
              setequal(entry$code, unlist(result$series)))
    if (result$status=="published") {
      stopifnot(all(entry$dataset==id), result$manifest==catalog$datasets[[id]]$manifest$path,
                result$rows>0L)
    } else {
      stopifnot(is.null(catalog$datasets[[id]]), all(is.na(entry$dataset)))
      if (result$status=="no_observations") {
        main <- result$sources$global[[1]]
        sample <- result$sources$independent_sample$sources[[1]]
        stopifnot(main$record_count==0L, isTRUE(main$complete), main$status=="empty",
                  main$retrieval_status=="live", sample$record_count==0L,
                  isTRUE(sample$complete), sample$status=="empty")
      } else {
        stopifnot(result$status=="retrieval_failed", result$exit_status!=0L, length(result$detail)>0L)
      }
    }
  }
  pcv <- read_phase12_search(root,index,"PCV3")
  sdg <- read_phase12_search(root,index,"3.3.3")
  diabetes <- read_phase12_search(root,index,"diabetes")
  niue <- read_phase12_search(root,index,"SH_STA_TRAFN")
  stopifnot(setequal(pcv$backend[pcv$source=="gho" & pcv$code=="PCV3"],c("xmart","legacy")),
            any(sdg$kind=="series" & sdg$code=="SH_STA_MALR"),
            any(diabetes$source=="ghe" & diabetes$kind=="cause" & diabetes$code=="800"),
            any(diabetes$source=="ghe" & diabetes$kind=="selection" & diabetes$parent=="800"),
            any(niue$status=="published" & niue$dataset=="road"),
            nrow(read_phase12_search(root,index,"dsir-not-a-catalogue-code"))==0L)
  # A test-only error must stay separate from a successful empty request.
  dir <- list(gho=data.frame(backend="xmart",code="TEST_FAILURE",name="Test"),
              sdg=data.frame(series="TEST",indicator="0",name="Test"),
              ghe_causes=data.frame(cause_code="1", cause_name="Test"),
              ghe_measures=data.frame(code="deaths",label="Deaths"))
  pub <- read_text(file.path(root,catalog$index$published$path))
  fake <- list(list(backend="xmart",indicator="TEST_FAILURE",series="TEST_FAILURE",
                    status="retrieval_failed",dataset="test_failure"))
  test <- filter(phase12_entries(dir,pub,fake), code=="TEST_FAILURE")
  stopifnot(nrow(test)==1L,test$status=="retrieval_failed",is.na(test$dataset))
  cat("PASS: full directory, all", nrow(expected), "search postings, links and four status rules.\n")
}
