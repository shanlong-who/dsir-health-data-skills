# DSIR Global Health Data

Search the WHO Global Health Observatory (GHO), the UN SDG Global Database and WHO Global Health Estimates (GHE) for a health indicator. For published country and area series, follow the catalog to an original CSV with its source, year, population group, unit and uncertainty bounds where reported.

## 0.12.2 public submission candidate

The [release notes](https://shanlong-who.github.io/dsir-health-data-skills/global-health-data-releases.html) record the candidate as prepared on 29 November 2026, awaiting maintainer confirmation before submission.

| Version | What it identifies |
| --- | --- |
| **0.12.2** | Submission package with the DSIR Global Health Data listing, original DSIR cat icon, and privacy, support and software terms links. |
| **0.12.1** | Phase 12 plugin in which the candidate’s retrieval skill was tested. |
| **0.12.0** | Fixed Phase 12 data snapshot dated 29 November 2026. It contains 20 datasets, 324,451 observation rows and 3,798 country or area CSV files. |

[Product page](https://shanlong-who.github.io/dsir-health-data-skills/global-health-data.html) · [Privacy](https://shanlong-who.github.io/dsir-health-data-skills/privacy-global-health-data.html) · [Support](https://shanlong-who.github.io/dsir-health-data-skills/global-health-data.html#support) · [Software and data terms](https://shanlong-who.github.io/dsir-health-data-skills/terms-global-health-data.html)

## Find a series or download data

Use the [search index](https://raw.githubusercontent.com/shanlong-who/dsir-health-data-skills/d13110b597a6343614c61da83573e38ba1e60da9/snapshots/phase12/search/index.json) to look up exact codes or topics in GHO xMart and legacy, UN SDG indicators and series, and GHE causes and measures. Use the [fixed data catalog](https://raw.githubusercontent.com/shanlong-who/dsir-health-data-skills/d13110b597a6343614c61da83573e38ba1e60da9/snapshots/phase12/catalog.json) to open a published dataset’s manifest and select a country or area CSV. Resolve paths from the catalog directory at that same commit. Each series has its own years and population groups.

For example, ask:

- What official names and publication statuses do GHO xMart and legacy list for `PCV3`?
- What was malaria incidence in Viet Nam in 2024 under SDG 3.3.3? Give the denominator and link the country CSV.
- Under SDG 3.7.2, what is the latest observed adolescent birth rate in Viet Nam for ages 10–14 and 15–19 separately?

The directory covers more series than the snapshot. A `published` entry has validated data for the specified selection. A `pending_verification` entry has a catalog record awaiting observation verification. For a recorded query, `no_observations` means the request completed with zero rows, and `retrieval_failed` means retrieval could not establish a complete result.

## Earlier standalone plugins

The September and October releases used independent GHO and SDG plugins. October also introduced local GHO, SDG and GHE test candidates. The tagged ZIPs, Python runtime instructions and live API checks belong to those standalone versions.

- [October GHO pre-release and assets](https://github.com/shanlong-who/dsir-health-data-skills/releases/tag/v2026.10.07.1) · [September GHO and SDG release](https://github.com/shanlong-who/dsir-health-data-skills/releases/tag/v2026.09.16)
- [Archived standalone setup, examples and validation summary](https://github.com/shanlong-who/dsir-health-data-skills/blob/702ef1a96e05caf79ac3464eace3e559897baa76/README.md)
- [Release history](RELEASE_NOTES.md) · [Publishing and reproducibility](PUBLISHING.md)

## Maintainer and license

[Shanlong Ding](https://github.com/shanlong-who) maintains this independent project. The snapshots are built with the [DSIR R package](https://github.com/shanlong-who/DSIR). The [MIT license](LICENSE) applies to the software. WHO and UN data and metadata are subject to their respective source terms. See [attribution](AUTHORS.md).
