# DSIR global series release

The Phase 9 and 10 runner releases verified series on `pilot/global-phase9`. Phase 8 v0.8.0 remains the fixed regression baseline. The workflow carries prior observation files and their source provenance forward byte for byte.

Phase 11 runs on `pilot/global-phase11`. It validates the Phase 10 catalog digest and records both the Phase 8 baseline and the pinned Phase 10 parent. It adds healthy life expectancy at birth, UN SDG 3.3.2 tuberculosis incidence and all-age GHE diabetes mellitus deaths and crude rates by sex.

| Phase | Additions |
| --- | --- |
| 9 | GHO MCV2, the two SDG 3.2.2 neonatal series, and all-age GHE ischaemic heart disease deaths and crude death rates by sex |
| 10 | GHO life expectancy at birth, SDG maternal mortality ratio, and all-age GHE stroke DALYs by sex |

The series registry records the exact backend, code, unit and selected GHE age and cause. For UN SDG, the official indicator geography endpoint supplies the batch roster. A failed group is retried in smaller requests. The workflow rejects incomplete pages, unclassified geography codes, duplicate observations, unexpected units and invalid bounds. It independently replays a Viet Nam query from each upstream source.

For a successful build, the workflow independently hashes every CSV, checks counts, carries forward the baseline descriptors, and checks the Niue zeros and Viet Nam missing year. The release record contains the immutable catalog URL, catalog SHA-256 and GitHub Actions run ID. The published-series index records actual area, year and row coverage. Discovery entries record source codes whose availability still requires verification.

R entry points are `scripts/fetch_global_release.R <dataset>`, `scripts/build_global_release.R <phase>` and `scripts/verify_global_release.R <phase>`. Set `DSIR_GLOBAL_CACHE` to the same directory across calls. `scripts/package_global_candidate.R <phase>` checks the public catalog and creates the portable skills-only package. Ordinary Chat can read the published catalog from GitHub and reports file access errors if the conversation cannot retrieve it.

## Combined ordinary Chat test

Use a fresh conversation and the cumulative candidate, with no expected answers supplied. First check the Niue road traffic zero values and bounds as a retrieval smoke test.

- Compare MCV2 and DTP3 for one country at the latest common year. Check the vaccination denominators and file links.
- Request neonatal, infant and under-five deaths and rates for one country. Ask whether a female neonatal estimate is present and keep the published strata.
- Compare the maternal mortality ratio and skilled birth attendance at their latest common year. Check that the display preserves both denominators and units.
- Compare ischaemic heart disease deaths and crude death rates by sex. Request an age-standardized rate as a coverage-boundary case.
- Compare stroke DALYs and deaths for the same place, sex and year. Check units, bounds and exact dataset links.
- Request life expectancy by sex and follow the CSV link. Check that tables display correctly and that every cited file belongs to the fixed candidate commit.
- Compare the WHO GHO and UN SDG tuberculosis incidence estimates for the same country and year. Keep each source's published value, bounds, provenance and file link.
- Ask how the SDG series identifies Netherlands Antilles and Serbia and Montenegro. Preserve the historical geography codes with the names and years returned by the data.
- Compare overall and healthy life expectancy by sex. Request all-age diabetes deaths and the crude rate by sex and check that rate bounds remain blank.
