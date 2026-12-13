# DSIR Global Health Data

Search WHO and UN health indicator catalogs and download selected country series with source details, units and reporting years.

[Search index](https://raw.githubusercontent.com/shanlong-who/dsir-health-data-skills/d13110b597a6343614c61da83573e38ba1e60da9/snapshots/phase12/search/index.json) · [Data catalog](https://raw.githubusercontent.com/shanlong-who/dsir-health-data-skills/d13110b597a6343614c61da83573e38ba1e60da9/snapshots/phase12/catalog.json) · [Product page](https://shanlong-who.github.io/dsir-health-data-skills/global-health-data.html)

**Snapshot · 29 November 2026** — 20 datasets, 324,451 observations and 3,798 country or area CSV files. The plugin is a submission candidate. You can use the files directly without installing it.

## What was malaria incidence in Viet Nam in 2024?

The snapshot gives **0.00321 cases per 1,000 population at risk**. The denominator matters. Applying this rate to the entire national population could give a misleading case count.

![Malaria incidence in Viet Nam fell from 3.54218 per 1,000 at risk in 2000 to 0.00321 in 2024. The vertical axis is logarithmic.](assets/readme-malaria.png)

1. Open the [catalog](https://raw.githubusercontent.com/shanlong-who/dsir-health-data-skills/d13110b597a6343614c61da83573e38ba1e60da9/snapshots/phase12/catalog.json) and find `sdg_malaria` for UN SDG indicator **3.3.3**.
2. Check the [dataset manifest](https://raw.githubusercontent.com/shanlong-who/dsir-health-data-skills/d13110b597a6343614c61da83573e38ba1e60da9/snapshots/phase12/sdg_malaria/manifest.json) for the series, geography and file checksum.
3. Open the [Viet Nam CSV](https://raw.githubusercontent.com/shanlong-who/dsir-health-data-skills/d13110b597a6343614c61da83573e38ba1e60da9/snapshots/phase12/sdg_malaria/areas/VNM.csv). Find `VNM`, `SH_STA_MALR` and `2024`. Read `estimate` alongside `audit_unit`, `low` and `high`. The file has 25 annual observations from 2000 to 2024.

All three links use the same fixed revision. To verify the row in R, run this in a session with internet access.

```r
root <- paste0(
  "https://raw.githubusercontent.com/shanlong-who/dsir-health-data-skills/",
  "d13110b597a6343614c61da83573e38ba1e60da9/snapshots/phase12/"
)
malaria <- read.csv(paste0(root, "sdg_malaria/areas/VNM.csv"))
row.vnm <- subset(malaria, area_code == "VNM" & series_code == "SH_STA_MALR" & year == 2024)
stopifnot(nrow(malaria) == 25, nrow(row.vnm) == 1, row.vnm$estimate == 0.00321)
row.vnm[c("year", "estimate", "audit_unit", "low", "high")]
```

## What can I retrieve?

The search index covers the WHO Global Health Observatory (GHO xMart and legacy), UN SDG indicators and series, and WHO Global Health Estimates (GHE) causes and measures. It includes more series than the downloadable snapshot. Check the requested years and population groups in each file.

| Status | Meaning | Next step |
| --- | --- | --- |
| `published` | Data were validated for a specific selection. | Open the manifest and check the country CSV. |
| `pending_verification` | The directory lists the item. Observation availability still needs verification. | Check the original provider before quoting a value. |
| `no_observations` | The recorded query completed with zero rows. | Check filters and coverage. Leave the value missing. |
| `retrieval_failed` | Retrieval could not establish a complete result. | Retry or consult the source. Record the failure. |

Only an observation with a recorded value of zero supports reporting zero.

**Other questions to try**

- What official names and publication statuses do GHO xMart and legacy list for `PCV3`?
- Under SDG 3.7.2, what is the latest observed adolescent birth rate in Viet Nam for ages 10–14 and 15–19 separately?

## 0.12.2 public submission candidate

The [release notes](https://shanlong-who.github.io/dsir-health-data-skills/global-health-data-releases.html) record the candidate as prepared on 29 November 2026, awaiting maintainer confirmation before submission.

| Version | What it identifies |
| --- | --- |
| **0.12.2** | Submission package with the DSIR Global Health Data listing, original DSIR cat icon, and privacy, support and software terms links. |
| **0.12.1** | Phase 12 plugin in which the candidate’s retrieval skill was tested. |
| **0.12.0** | Fixed Phase 12 data snapshot dated 29 November 2026. |

[Product page](https://shanlong-who.github.io/dsir-health-data-skills/global-health-data.html) · [Privacy](https://shanlong-who.github.io/dsir-health-data-skills/privacy-global-health-data.html) · [Support](https://shanlong-who.github.io/dsir-health-data-skills/global-health-data.html#support) · [Software and data terms](https://shanlong-who.github.io/dsir-health-data-skills/terms-global-health-data.html)

<details>
<summary>Earlier standalone plugins and release history</summary>

The September and October releases used independent GHO and SDG plugins. October also introduced local GHO, SDG and GHE test candidates. The tagged ZIPs, runtime instructions and live API checks belong to those standalone versions.

- [October GHO pre-release and assets](https://github.com/shanlong-who/dsir-health-data-skills/releases/tag/v2026.10.07.1) · [September GHO and SDG release](https://github.com/shanlong-who/dsir-health-data-skills/releases/tag/v2026.09.16)
- [Archived standalone setup, examples and validation summary](https://github.com/shanlong-who/dsir-health-data-skills/blob/702ef1a96e05caf79ac3464eace3e559897baa76/README.md)
- [Release history](RELEASE_NOTES.md) · [Publishing and reproducibility](PUBLISHING.md)

</details>

## Maintainer and license

[Shanlong Ding](https://github.com/shanlong-who) maintains this independent project. The snapshots are built with the [DSIR R package](https://github.com/shanlong-who/DSIR). The [MIT license](LICENSE) applies to the software. WHO and UN data and metadata are subject to their respective source terms. See [attribution](AUTHORS.md).
