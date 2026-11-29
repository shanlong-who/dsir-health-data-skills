# DSIR global series release

The Phase 9 and 10 runner releases verified series on `pilot/global-phase9`. Phase 8 v0.8.0 remains the fixed regression baseline. The workflow carries prior observation files and their source provenance forward byte for byte.

| Phase | Additions |
| --- | --- |
| 9 | GHO MCV2, the two SDG 3.2.2 neonatal series, and all-age GHE ischaemic heart disease deaths and crude death rates by sex |
| 10 | GHO life expectancy at birth, SDG maternal mortality ratio, and all-age GHE stroke DALYs by sex |

The series registry records the exact backend, code, unit and selected GHE age and cause. For UN SDG, the official indicator geography endpoint supplies the batch roster. A failed group is retried in smaller requests. The workflow rejects incomplete pages, unclassified geography codes, duplicate observations, unexpected units and invalid bounds. It independently replays a Viet Nam query from each upstream source.

For a successful build, the workflow independently hashes every CSV, checks counts, carries forward the baseline descriptors, and checks the Niue zeros and Viet Nam missing year. The release record contains the immutable catalog URL, catalog SHA-256 and GitHub Actions run ID. The published-series index records actual area, year and row coverage. Discovery entries record source codes whose availability still requires verification.

R entry points are `scripts/fetch_global_release.R <dataset>`, `scripts/build_global_release.R <phase>` and `scripts/verify_global_release.R <phase>`. Set `DSIR_GLOBAL_CACHE` to the same directory across calls. `scripts/package_global_candidate.R <phase>` checks the public catalog and creates the portable skills-only package. Ordinary Chat can read the published catalog from GitHub and reports file access errors if the conversation cannot retrieve it.
