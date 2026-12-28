exploreClass <- R6::R6Class(
    "exploreClass",
    inherit = exploreBase,
    private = list(
        .run = function() {
            o <- self$options
            state <- irw_check(o, private$.getCatalog, private$.getWords)
            handoff <- irw_catalog_message(o$catalogState,state)
            # A catalog batch only delivers index data to the options panel.
            # Keep the displayed results until the panel commits the new release.
            if (nzchar(handoff)) {
                previous <- self$results$selection$content
                previous <- sub("^<script>.*?</script>", "", previous, perl=TRUE)
                self$results$selection$setContent(paste0(handoff, previous))
                return()
            }
            header <- strsplit(substr(state,1,150),"\n",fixed=TRUE)[[1]]
            bundled_release <- irw_bundled_release()
            release <- if (identical(header[1], "bundled")) bundled_release else as.integer(header[1])
            notice <- if (length(header)>1) paste0("<div><strong>",irw_html(header[2]),"</strong></div>") else ""
            if (is.null(private$.catalog) || !identical(private$.release, release)) {
                private$.catalog <- if (release == bundled_release) irw_catalog() else tryCatch(
                    irw_refresh(release), error=function(e) stop(
                        "Could not load IRW v", release, ". Check your connection or choose Use bundled catalog. ",
                        conditionMessage(e), call.=FALSE))
                private$.release <- release
                private$.table <- NULL
                private$.raw <- NULL
            }
            catalog <- private$.catalog
            matches <- filter_irw(catalog, o$topic, o$sample, o$design, o$language, o$format, o$initial, o$titleQuery, o$authorQuery, o$constructQuery, o$tableQuery)
            page_size <- 50L
            page <- suppressWarnings(as.integer(o$page))
            if (is.na(page))
                page <- 1L
            page <- min(max(1L, page), max(1L, ceiling(nrow(matches) / page_size)))
            start <- (page - 1L) * page_size + 1L
            end <- min(page * page_size, nrow(matches))
            shown <- if (nrow(matches)) matches[seq.int(start, end), , drop = FALSE] else matches
            overview <- if (nrow(matches))
                sprintf("Showing %s–%s of %s matching datasets", irw_number(start), irw_number(end), irw_number(nrow(matches)))
            else "Adjust the filters to see datasets"
            table <- tolower(trimws(o$tableId))
            entry <- catalog[tolower(catalog$table) == table, , drop = FALSE]
            if (nzchar(table)) shown <- entry
            self$results$matches$setContent(irw_matching_tables(shown))

            self$results$wording$setVisible(FALSE)
            self$results$import$setVisible(FALSE)
            self$results$waves$setVisible(FALSE)
            self$results$waves$deleteRows()
            self$results$references$setVisible(nrow(entry) == 1L)
            if (nrow(entry) != 1L) {
                message <- if (nzchar(table)) sprintf("Table ID was not found in IRW v%s.",release) else
                    "Select a dataset to see its source and available columns."
                self$results$selection$setContent(paste0(notice,"<div>", overview, " · IRW v",release,"</div><div style='margin-top:.4em'>", irw_html(message), "</div>"))
                if (o$open)
                    o$option("open")$perform(function(action) stop(message, call. = FALSE))
                return()
            }
            self$results$selection$setContent(paste0(notice,irw_dataset_summary(entry,release)))
            self$results$references$setContent(irw_citation(entry))
            if (o$showText) {
                html <- tryCatch({
                    if (!identical(private$.wordingTable,paste(release,table))) {
                        private$.wording <- irw_wording(table, release, private$.getWords(release))
                        private$.wordingTable <- paste(release,table)
                    }
                    private$.wording
                }, error=function(e) paste0("<div>Item text unavailable. Response import is independent. ",
                                             irw_html(conditionMessage(e)), "</div>"))
                if (nzchar(html)) {
                    self$results$wording$setContent(html)
                    self$results$wording$setVisible(TRUE)
                }
            }
            if (!irw_download_allowed(entry$n_responses))
                return()
            if (!o$validate && !o$open && o$waveRow < 0L)
                return()

            prepared <- tryCatch({
                if (!identical(private$.table, table)) {
                    private$.raw <- read_irw_table(entry)
                    private$.table <- table
                }
                waves <- irw_waves(private$.raw)
                wave <- trimws(o$wave)
                if (length(waves)) {
                    wave_counts <- tabulate(match(private$.raw$wave, waves), length(waves))
                    self$results$waves$setVisible(TRUE)
                    self$results$waves$addRow(rowKey = 0L,
                        values = list(wave = "All waves", records = nrow(private$.raw)))
                    for (i in seq_along(waves))
                        self$results$waves$addRow(rowKey = i,
                            values = list(wave = waves[i], records = wave_counts[i]))
                    if (o$waveRow >= 0L && o$waveRow <= length(waves))
                        wave <- c("", waves)[o$waveRow + 1L]
                }
                tryCatch(
                    prepare_irw_table(private$.raw, o$layout, wave, o$coding, o$covariates),
                    irw_layout_error = function(error) {
                        result <- prepare_irw_table(private$.raw, "long", wave, o$coding, o$covariates)
                        result$layout_message <- "Used One row per response because multiple responses would occupy the same cell."
                        result
                    })
            }, error = identity)
            self$results$import$setVisible(TRUE)
            if (inherits(prepared, "error")) {
                message <- conditionMessage(prepared)
                self$results$import$setContent(paste0(
                    '<div role="alert" style="padding:.7em 1em;border-left:4px solid #b42318;background:#fff1f0;color:#8f1b13">',
                    "<strong>Dataset not loaded</strong><br>", irw_html(message), "</div>"))
                if (o$open)
                    o$option("open")$perform(function(action) stop(message, call. = FALSE))
                return()
            }
            if (o$layoutAutoSelected && prepared$layout == "long" && is.null(prepared$layout_message))
                prepared$layout_message <- "Selected One row per response because the catalog shows repeated responses."
            self$results$import$setContent(irw_import_summary(prepared, wave, o$coding))
            if (o$open)
                o$option("open")$perform(function(action) list(
                    data = prepared$data, title = sprintf("%s — IRW v%s (%s)", entry$table, release, entry$version)))
        },
        .getCatalog = function(release) {
            if (identical(private$.release,release) && !is.null(private$.catalog))
                return(private$.catalog)
            irw_refresh(release)
        },
        .getWords = function(release) {
            if (!identical(private$.wordsRelease,release)) {
                private$.words <- irw_word_index(release)
                private$.wordsRelease <- release
            }
            private$.words
        },
        .wordsRelease = NULL,
        .words = NULL,
        .wordingTable = NULL,
        .wording = NULL,
        .release = NULL,
        .catalog = NULL,
        .table = NULL,
        .raw = NULL
    )
)
