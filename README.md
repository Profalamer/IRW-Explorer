# IRW Explorer

IRW Explorer is a jamovi module for finding public item-response datasets in the [Item Response Warehouse (IRW)](https://itemresponsewarehouse.org/) and importing them into a jamovi spreadsheet.

## Browse and import a dataset

1. Open **Analyses → IRW Explorer → Browse and Import**.
2. Enter `mhscdc_fried_2020_se` in **Search by table ID** and select the EMA Self-Efficacy Scale from **Dataset**. This public table demonstrates the module without requiring a local dataset.
3. Use **Show IRW item text** to see available wording or **Preview before opening** to check the import layout. Click **Open in jamovi** to open the responses in a new spreadsheet.

You can also search by title, author or construct and filter by language, study design and response format. The results show dataset provenance and citations when available. To copy the references into a document, right-click them under **Citation** and choose **Html → Copy**.

## Catalog and data access

Each new analysis starts with the bundled IRW v868 catalog. **Check and update IRW catalog** loads a newer catalog for that analysis when one is available. The first update may take up to a minute. **Matching tables** keeps the current rows visible during the transfer. **Use bundled v868** returns to the offline catalog.

Catalog updates, item wording and response downloads require internet access. The imported window title identifies the IRW release and Redivis dataset version. The module supports public CSVs up to 80 MB and 1 million response rows. Follow the IRW table link for downloads that require sign-in or exceed those limits.

## Build from source

See the [jamovi module development guide](https://dev.jamovi.org/tutorial/tuts0101-getting-started/) for setting up jamovi and `jmvtools`. From the repository root, run `jmvtools::install()` in R to build and install the module locally. Run `Rscript tools/check-import.R` and `node tools/check-refresh.js` for the offline checks. `Rscript tools/check-live.R` exercises public downloads and requires internet access.

## Feedback and license

Report module bugs through [GitHub Issues](https://github.com/Profalamer/IRW-Explorer/issues). Include your operating system, jamovi version, the affected IRW table ID and any error text.

The module source is licensed under [GPL-3](LICENSE). Dataset and instrument terms are set by their respective sources. Consult the provenance and reuse notices before redistribution.
