# Phase 12 global directory and first health batch

Phase 12 carries forward Phase 11 observations without changing its fixed catalog,
CSV files or provenance. The GitHub Actions workflow uses R and DSIR to refresh
the source directories, retrieve the first health batch and verify the output.
It publishes a separate commit-addressed catalog when the checks pass.

## Directory search

The catalog links to `search/index.json`, with coverage counts, source refresh
results, availability definitions and route file descriptors. Exact codes retain
punctuation. Name search uses English title words. Route files locate small CSV
shards by inclusive key range. Each shard contains official names, source codes,
backends and availability. The full `search/entries.csv` is also downloadable.
In GHE, cause and measure dictionary entries describe possible selections.
Published selections identify the cause and measure and link to the manifest
that records the available age and sex strata.

The index distinguishes published data, pending verification, complete requests
with zero observations and failed retrievals. The attempt file records the
exact backend, selection and outcome for this batch. A missing value, a
published zero, and a file access failure keep their own meanings.

## First batch and regression

- GHO xMart PCV3 and hepatitis B third-dose coverage, each with its own code and
  validated country-scope retrieval.
- UN SDG malaria incidence and adolescent birth rate. The adolescent series
  keeps source population dimensions and the denominator of its selected age group.
  Its source-defined statistical area `SDG-158` retains the original UN label
  and code without assigning it an ISO country code.
- Global retrieval is checked against an independent country request. The
  verifier checks publication and search consistency, file hashes, unique keys,
  bounds and Phase 11 file carry-forward. It also retains the Niue zero-value and
  Viet Nam missing-year regression checks.

New batches use the same registry and fetch scripts and get their own
commit-addressed release after validation. A failed attempt cannot replace a
validated snapshot with an empty file.
