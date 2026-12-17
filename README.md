# IRW Explorer

IRW Explorer is a preview module for browsing and importing [Item Response Warehouse](https://itemresponsewarehouse.org/) datasets directly in jamovi. Search by dataset title, author, or construct, or narrow the catalog using filters such as language, study design, and response format. Select a dataset to review its citation and available variables, then open it as a jamovi spreadsheet.

## Get jamovi

jamovi is free, open-source statistical software with a spreadsheet interface. You can explore data and run analyses using menus and dialog boxes. Choose **Download Desktop** and install the version for your operating system. [Official jamovi download](https://www.jamovi.org/#download)

## Install the preview

This module is nearly ready for broader testing and is still under development. It is distributed here as a sideload package ahead of publication in the jamovi library. The build provided here targets **Apple Silicon Macs** and was tested with **jamovi 2.7.39**. Dataset retrieval requires an internet connection.

1. [Download IRW Explorer 0.3.18 (.jmo)](./IRWExplorer_0.3.18.jmo?raw=true).
2. In jamovi Desktop, go to **Analyses → Modules → jamovi library**.

   ![The jamovi Modules menu with jamovi library selected](./modules-library.jpg)

3. In the library, select **Sideload** and upload the downloaded `.jmo` file.

   ![The Sideload tab in the jamovi library](./sideload.jpg)

4. Go to **Analyses → IRW Explorer → Browse and Import**. Select a dataset and click **Open in jamovi**.

   ![IRW Explorer showing the Browse and Import command](./browse-and-import.jpg)

## Help test it

- Does the module fetch the selected IRW table? Please compare the table ID, row counts, and a few item values with the source.
- Do the filters, especially **Response format**, return the tables you expect? If a match seems wrong, please share the filter settings and the affected table ID.
- What feature would make IRW Explorer more useful for your research or teaching?

If something goes wrong, include your operating system, jamovi version, selected table ID, and any error message. [IRW discussion on GitHub](https://github.com/ben-domingue/irw/issues/3941)
