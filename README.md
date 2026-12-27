# ![IRW Explorer warehouse](irw-explorer.svg) IRW Explorer

Browse the [Item Response Warehouse (IRW)](https://itemresponsewarehouse.org/) and open item responses directly in a jamovi spreadsheet.

**[Download IRW Explorer 0.3.35 for Apple Silicon Macs (.jmo)](https://github.com/Profalamer/IRW-Explorer/raw/refs/heads/main/IRWExplorer_0.3.35.jmo)**

This preview is under development and is available by sideloading. It has been tested locally with jamovi 2.7.39 on macOS. Windows and Linux installers are still pending. The warehouse ribbon SVG is included in 0.3.35. Our macOS test showed the generic ribbon icon in jamovi 2.7.39, so the warehouse icon still needs a visual check on Ubuntu.

## Install the preview

1. [Download jamovi Desktop](https://www.jamovi.org/#download), a free, open-source statistics application, and install it. Download the module above and keep the file in `.jmo` format.
2. In jamovi Desktop, go to **Analyses → Modules → jamovi library**.

   ![The jamovi Modules menu with jamovi library selected](./modules-library.jpg)

3. In the library, select **Sideload** and upload the downloaded `.jmo` file.

   ![The Sideload tab in the jamovi library](./sideload.jpg)

4. Go to **Analyses → IRW Explorer → Browse and Import**. Select a dataset and click **Open in jamovi**.

   ![IRW Explorer showing the Browse and Import command](./browse-and-import.jpg)

## Try a dataset

In **Browse datasets**, enter `mhscdc` in **Search by table ID** to find 12 tables in the bundled catalog. Select `mhscdc_fried_2020_se` to explore the EMA Self-Efficacy Scale. You can also search by title, author or construct. Selecting a dataset narrows **Matching tables** to that dataset.

- **Show IRW item text** retrieves wording and item IDs separately from the responses. The wording lookup follows the active IRW release. The bundled v868 index links 2,953 tables. Verify reconstructed wording against the original instrument and check reuse rights.
- **Citation** displays the source reference when available and the IRW article as separate paragraphs. Right-click the references, then choose **Html → Copy** (the overlapping rectangles). The table link and release details appear separately. In our macOS Word test, both references pasted as separate paragraphs without asterisks. The pasted journal title and volume appeared in plain text.
- **Preview before opening** lets you inspect the import and available waves. **Open in jamovi** opens the spreadsheet in a new window.

## Catalog updates

Each new analysis starts with **IRW v868** (11,652 core tables). Browse the bundled catalog offline. Click **Check and update IRW catalog** to check IRW’s release manifest and load a newer core catalog for this analysis when available. Use **Use bundled v868** to return to the original catalog after updating.

The first update may take up to a minute. **Matching tables** keeps the current rows visible during the transfer and refreshes once the complete catalog is ready. We verified the v868 → v905 transition in jamovi 2.7.39 on macOS. Both panes showed 12,333 tables, and we found `barreraosorio_2022_pprs_language`, a table absent from v868. Catalog checks, wording and response downloads require internet access. The imported window title identifies the IRW release and Redivis version.

## Import behavior

- **One row per participant** gives each item its own column, with separate columns across waves. Repeated ratings that would share a cell use **One row per response**.
- **Automatic** evaluates each item across selected waves in participant layout. In response layout, the single response column shares one measurement level. Two to eleven distinct whole-number codes are ordinal, other varying numeric responses are continuous, and text or fewer than two values are nominal. You can override this choice.
- The preview supports CSV downloads up to 80 MB and 1 million rows, including missing responses. IRW counts non-missing responses, so a table may exceed the row limit after download. If Redivis requires sign-in (HTTP 401), follow the IRW table link for download options.

## Help test it

- Does the module fetch the selected IRW table? Please compare the table ID, row counts, and a few item values with the source.
- Do the filters, especially **Response format**, return the tables you expect? If a match seems wrong, please share the filter settings and the affected table ID.
- What feature would make IRW Explorer more useful for your research or teaching?

If something goes wrong, include your operating system, jamovi version, selected table ID, and any error message. [IRW discussion on GitHub](https://github.com/ben-domingue/irw/issues/3941)
