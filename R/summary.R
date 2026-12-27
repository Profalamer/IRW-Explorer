irw_html <- function(text) {
    text <- gsub("&", "&amp;", text, fixed = TRUE)
    text <- gsub("<", "&lt;", text, fixed = TRUE)
    text <- gsub(">", "&gt;", text, fixed = TRUE)
    gsub('"', "&quot;", text, fixed = TRUE)
}

irw_number <- function(value) {
    if (is.na(value)) "Unknown" else base::format(value, big.mark = ",", scientific = FALSE, trim = TRUE)
}

irw_source_apa <- function(reference) {
    x <- irw_html(trimws(reference))
    x <- sub("(?i)(?:doi:\\s*|https?://(?:dx\\.)?doi\\.org/)(10\\.[0-9]{4,9}/\\S+)$", "https://doi.org/\\1", x, perl = TRUE)
    if (startsWith(x, "Pischel, M., &amp; Hilbig, B. E. (2026). Measuring the dark factor of personality in French") &&
        !grepl("10.1027/", x, fixed = TRUE))
        x <- paste(x, "https://doi.org/10.1027/1015-5759/a000956")
    # Preserve unfamiliar formats rather than guessing publication fields.
    x <- sub("\\. ([^.]+)\\. Advance online publication\\.", ". <i>\\1</i>. Advance online publication.", x)
    x <- sub("\\. ([^.]+), ([0-9]+)(\\([^)]+\\))?, ", ". <i>\\1, \\2</i>\\3, ", x)
    sub("(\\([12][0-9]{3}[a-z]?[^)]*\\)\\. )(.+) (\\[Data set\\])", "\\1<i>\\2</i> \\3", x)
}

irw_citation <- function(entry) {
    refs <- c(if (nzchar(trimws(entry$reference))) irw_source_apa(entry$reference),
        paste0("Domingue, B. W., Braginsky, M., Caffrey-Maffei, L., Gilbert, J. B., Kanopka, K., Kapoor, R., Lee, H., Liu, Y., Nadela, S., Pan, G., Zhang, L., Zhang, S., &amp; Frank, M. C. (2025). ",
        "An introduction to the Item Response Warehouse (IRW): A resource for enhancing data usage in psychometrics. ",
        "<i>Behavior Research Methods, 57</i>(10), Article 276. https://doi.org/10.3758/s13428-025-02796-y"))
    # jamovi copies every text node in this result, even non-selectable labels.
    paste0('<details open class="irw-refs" style="margin:0;line-height:1.35">',
           '<summary aria-label="Citation" style="user-select:none"><span></span></summary>',
           '<div style="user-select:all;white-space:normal;overflow-wrap:anywhere">',
           paste0('<p style="margin:0 0 8pt 0">', gsub("</i>", "</span>", gsub("<i>", '<span style="font-style:italic">', refs, fixed=TRUE), fixed=TRUE), '</p>', collapse = "\n\n"), '</div></details>')
}

irw_dataset_summary <- function(entry, release=868L) {
    description <- if (nzchar(entry$description) && entry$description != entry$title)
        paste0("<div style='margin:.4em 0'>", irw_html(entry$description), "</div>")
    design <- if (is.na(entry$longitudinal)) "Design unspecified" else
        if (entry$longitudinal) "Longitudinal" else "Cross-sectional"
    details <- c(
        paste("Table ID:", entry$table),
        sprintf("Release: IRW v%s · Redivis %s %s", release, entry$dataset, entry$version),
        if (nzchar(entry$variables)) paste("Columns:", gsub("\\s*\\|\\s*", ", ", entry$variables)),
        if (nzchar(entry$format)) paste("Response format:", entry$format),
        if (nzchar(entry$license)) paste("License:", entry$license),
        if (!nzchar(trimws(entry$reference))) "IRW provides no source reference for this table.",
        if (nzchar(entry$license_terms)) entry$license_terms)
    paste0(
        '<style>',
        '.irw-refs>summary::before{content:"Citation";font-weight:bold}',
        '.irw-refs>summary>span::after{content:" (Right-click the reference and choose Copy.)";font-weight:normal}',
        '.irw-refs[open]>summary{margin-bottom:.25em}',
        '.jmv-results-html .content:has(>.irw-source),.jmv-results-html .content:has(>.irw-refs){padding-bottom:0}',
        '.jmv-results-html:has(.irw-source),.jmv-results-html:has(.irw-refs){margin-block:0;padding-block:0}',
        '</style>',
        '<h3 style="margin:0 0 .4em">', irw_html(entry$title), "</h3>",
        "<div style='margin:.4em 0'>", irw_number(entry$n_participants), " participants · ",
        irw_number(entry$n_items), " items · ",
        irw_number(entry$n_responses), " responses · ", design, " · IRW v", release, "</div>",
        description,
        if (!irw_download_allowed(entry$n_responses))
            paste0("<div style='margin:.4em 0'><strong>", irw_html(irw_limit_message()), "</strong></div>"),
        '<div style="margin:.4em 0"><a href="https://itemresponsewarehouse.org/tables/', entry$table,
        '/">View on Item Response Warehouse</a></div>',
        '<details class="irw-source" style="margin:0;white-space:normal;overflow-wrap:anywhere"><summary>Source and provenance</summary>',
        paste0("<div style='margin:.4em 0'>", irw_html(details), "</div>", collapse = ""), "</details>")
}

irw_import_summary <- function(prepared, wave, coding) {
    layout <- if (prepared$layout == "long") "One row per response" else "One row per participant"
    measurement <- switch(prepared$coding, mixed = "Mixed measurement levels by item", ordinal = "Ordinal", continuous = "Continuous",
                          nominal = "Nominal", original = "Numeric codes or nominal labels")
    if (coding == "auto")
        measurement <- paste(measurement, "(automatic)")
    wave_label <- if (nzchar(wave)) paste("Wave", irw_html(wave)) else "All records"
    covariates <- if (length(prepared$covariates)) irw_html(paste(prepared$covariates, collapse = ", ")) else "None"
    text <- prepared$item_text
    item_details <- if (nrow(as.data.frame(text)) > 0L) {
        rows <- apply(utils::head(text, 200L), 1, function(x)
            paste(irw_html(x[!is.na(x) & nzchar(x)]), collapse = " · "))
        paste0("<details><summary>Item text from the response file</summary>",
            "<p>Check wording and reuse rights against the original instrument.</p>",
            paste0("<p>", rows, "</p>", collapse = ""),
            if (nrow(text) > 200L) "<p>Showing the first 200 entries.</p>", "</details>")
    }
    changed <- names(prepared$mapping) != unname(prepared$mapping)
    mapping <- paste(names(prepared$mapping)[changed], prepared$mapping[changed], sep = " = ")
    paste0("<p><strong>", layout, "</strong> · ", wave_label, " · ", measurement, "</p>",
        if (length(prepared$layout_message)) paste0("<p>", irw_html(prepared$layout_message), "</p>"),
        "<p>", irw_number(nrow(prepared$data)), " output rows · ",
        irw_number(ncol(prepared$data)), " columns · ",
        irw_number(prepared$participants), " participants · ",
        irw_number(prepared$missing), " missing ", if (prepared$layout == "long") "responses" else "item cells", ".</p>",
        "<p>Response rows retained: ", irw_number(prepared$retained),
        ". Excluded by wave selection: ", irw_number(prepared$total - prepared$retained),
        ". Covariates: ", covariates, ".</p>",
        item_details,
        if (prepared$across_waves)
            "<p>Item responses are in separate columns for each wave.</p>"
        else if (prepared$repeated)
            paste0("<p>Kept ", irw_number(prepared$repeated), " repeated participant–item records.</p>"),
        if (length(mapping) && !prepared$across_waves)
            paste0("<p>Renamed columns (output = IRW): ", irw_html(paste(mapping, collapse = "; ")), ".</p>"))
}


irw_matching_tables <- function(rows) {
    headings <- c("Table ID", "Construct", "Participants", "Items", "Categories", "Design")
    widths <- c("left", "left", "right", "right", "right", "left")
    header <- paste0('<th scope="col" style="text-align:', widths,
                     ';padding:4px 8px;border-block:1px solid currentColor">',
                     headings, "</th>", collapse="")
    items <- vapply(seq_len(nrow(rows)), function(i) {
        row <- rows[i, ]
        construct <- row$construct
        if (!nzchar(construct) && nzchar(row$description))
            construct <- paste0(substr(row$description,1L,80L), " (description)")
        design <- if (is.na(row$longitudinal)) "Unspecified" else
            if (row$longitudinal) "Longitudinal" else "Cross-sectional"
        cells <- c(row$table, construct, irw_number(row$n_participants),
                   irw_number(row$n_items), irw_number(row$n_categories), design)
        paste0("<tr>", paste0('<td style="text-align:', widths,
                              ';padding:3px 8px">', irw_html(cells), "</td>", collapse=""), "</tr>")
    }, character(1))
    paste0('<table aria-label="Matching tables" style="border-collapse:collapse;',
           'border-bottom:2px solid currentColor;width:max-content">',
           '<caption style="text-align:left;padding-bottom:4px">Matching tables</caption>',
           '<thead><tr>', header, '</tr></thead><tbody>', paste0(items,collapse=""),
           '</tbody></table>')
}
