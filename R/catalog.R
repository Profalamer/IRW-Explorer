irw_bundled_release <- function() {
    path <- system.file("extdata", "catalog-release.txt", package = "IRWExplorer", mustWork = TRUE)
    scan(path, what = integer(), nmax = 1L, quiet = TRUE)
}

irw_catalog <- function() {
    catalog <- readRDS(system.file("extdata", "catalog.rds", package = "IRWExplorer", mustWork = TRUE))
    catalog$language <- normalize_irw_language(catalog$language)
    catalog
}

filter_irw <- function(catalog, topic, sample, design, language, format, initial, title_query = "", author_query = "", construct_query = "", table_query = "") {
    keep <- rep(TRUE, nrow(catalog))
    if (sample != "any") {
        minimum <- as.integer(substring(sample, 2L))
        keep <- keep & !is.na(catalog$n_participants) & catalog$n_participants >= minimum
    }
    if (design != "any")
        keep <- keep & !is.na(catalog$longitudinal) & catalog$longitudinal == (design == "longitudinal")
    if (nzchar(topic))
        keep <- keep & grepl(paste0(", ", topic, ", "), paste0(", ", catalog$topic, ", "), fixed = TRUE)
    if (nzchar(language)) {
        code <- normalize_irw_language(language)
        tagged <- paste0(", ", catalog$language, ", ")
        keep <- keep & grepl(paste0(", ", code, ", "), tagged, fixed = TRUE)
    }
    if (nzchar(format))
        keep <- keep & catalog$format == format
    if (nzchar(initial)) {
        first <- toupper(substr(catalog$table, 1L, 1L))
        keep <- keep & if (initial == "#") !grepl("^[A-Z]$", first) else first == initial
    }
    title_query <- tolower(trimws(title_query))
    if (nzchar(title_query))
        keep <- keep & grepl(title_query, tolower(catalog$title), fixed = TRUE)
    author_query <- tolower(trimws(author_query))
    if (nzchar(author_query))
        keep <- keep & grepl(author_query, tolower(irw_reference_authors(catalog$reference)), fixed = TRUE)
    construct_query <- tolower(trimws(construct_query))
    if (nzchar(construct_query))
        keep <- keep & grepl(construct_query, tolower(catalog$construct), fixed = TRUE)
    table_query <- tolower(trimws(table_query))
    if (nzchar(table_query))
        keep <- keep & grepl(table_query, tolower(catalog$table), fixed = TRUE)
    catalog[keep, , drop = FALSE]
}

irw_waves <- function(data) {
    if (!"wave" %in% names(data))
        return(character())
    waves <- unique(data$wave[!is.na(data$wave) & nzchar(trimws(data$wave))])
    numeric <- suppressWarnings(as.numeric(waves))
    waves[if (all(is.finite(numeric))) order(numeric, waves) else order(waves, method = "radix")]
}

irw_csv_url <- function(entry) {
    version <- gsub(".", "_", entry$version, fixed = TRUE)
    sprintf("https://redivis.com/api/v1/tables/datapages.%s%%3A%s.%s/rows?format=csv",
            entry$dataset, version, entry$table)
}

IRW_RESPONSE_LIMIT <- 1000000L
IRW_BYTE_LIMIT <- 80000000L
IRW_WIDE_CELL_LIMIT <- 2000000L

irw_download_allowed <- function(count) {
    is.na(count) | count <= IRW_RESPONSE_LIMIT
}

irw_limit_message <- function() {
    "This table exceeds the module’s 1 million response limit. Open the IRW table page for download options."
}

read_irw_table <- function(entry) {
    if (!irw_download_allowed(entry$n_responses))
        stop(irw_limit_message(), call. = FALSE)
    path <- tempfile(fileext = ".csv")
    on.exit(unlink(path), add = TRUE)
    url <- irw_csv_url(entry)
    irw_fetch(url,path)
    data <- utils::read.csv(path, colClasses = "character", check.names = FALSE,
                            encoding = "UTF-8", na.strings = "", nrows = IRW_RESPONSE_LIMIT + 1L)
    if (nrow(data) > IRW_RESPONSE_LIMIT)
        stop("The downloaded table exceeds 1 million rows, including rows with missing responses. IRW’s catalog counts non-missing responses. Open the IRW table page for download options.", call. = FALSE)
    if (!nrow(data))
        stop("The pinned download contains no response records.")
    data
}

irw_encode <- function(response, coding) {
    numbers <- suppressWarnings(as.numeric(response))
    numeric_codes <- all(is.na(response) | is.finite(numbers))
    if (coding == "auto") {
        distinct <- length(unique(numbers[!is.na(numbers)]))
        coding <- if (!numeric_codes || distinct <= 1L) "nominal" else
            if (distinct <= 11L && all(is.na(numbers) | numbers == trunc(numbers))) "ordinal" else "continuous"
    }
    if (coding == "continuous" && !numeric_codes)
        stop("Continuous measurement requires numeric responses. Choose Nominal for text labels.")
    if (coding == "ordinal" && !numeric_codes)
        stop("Numeric ordinal order requires numeric response codes. Choose numeric codes or nominal labels for this table.")
    if (coding == "ordinal") {
        ordered_levels <- unique(response[order(numbers, response, na.last = NA)])
        if (anyDuplicated(as.numeric(ordered_levels)))
            stop("Response labels share a numeric value. Review the source coding before assigning numeric ordinal order.")
        values <- ordered(response, levels = ordered_levels)
    } else {
        values <- if (coding == "nominal" || !numeric_codes) factor(response) else numbers
    }
    list(values = values, coding = coding)
}

prepare_irw_table <- function(raw, layout, wave, coding, covariates) {
    required <- c("id", "item", "resp")
    if (anyDuplicated(names(raw)) || !all(required %in% names(raw)))
        stop("Expected unique column names and the IRW columns id, item, and resp.")
    if (anyNA(raw$id) || anyNA(raw$item) ||
        any(!nzchar(trimws(raw$id))) || any(!nzchar(trimws(raw$item))))
        stop("The table contains missing participant or item IDs.")
    total <- nrow(raw)
    waves <- irw_waves(raw)
    if (nzchar(wave)) {
        if (!wave %in% waves)
            stop("Wave not found. Available values: ", paste(utils::head(waves, 20L), collapse = ", "))
        raw <- raw[!is.na(raw$wave) & raw$wave == wave, , drop = FALSE]
    }
    id <- unique(raw$id)
    items <- sort(unique(raw$item), method = "radix")
    response <- trimws(raw$resp)
    response[!is.na(response) & response %in% c("", "NA")] <- NA_character_
    response_keys <- intersect(c("wave", "rater"), names(raw))
    text_fields <- intersect(c("item_text", "item_text_translated"), names(raw))
    item_text <- if (length(text_fields)) unique(raw[c("item", text_fields)])
    covariate_names <- if (covariates) setdiff(names(raw), c(required, "wave", text_fields)) else character()
    repeated <- sum(duplicated(raw[c("id", "item")]))
    across_waves <- !nzchar(wave) && length(waves) > 1L
    wide_cells <- as.double(length(id)) * length(items) *
        if (across_waves) length(waves) else 1L
    if (layout == "auto")
        layout <- if ((repeated && !across_waves) || wide_cells > IRW_WIDE_CELL_LIMIT) "long" else "wide"
    map <- character()
    if (layout == "long") {
        keep <- unique(c(required, response_keys, if (covariates) text_fields, covariate_names))
        output <- raw[keep]
        output$item <- factor(output$item)
        encoded <- irw_encode(response, coding)
        output$resp <- encoded$values
        coding <- encoded$coding
    } else {
        keys <- c("id", "item", if (across_waves) "wave")
        if (across_waves && any(!raw$wave %in% waves))
            stop("Some responses have no wave. Select a numbered wave or use one row per response.")
        if (anyDuplicated(raw[keys])) {
            message <- if ("rater" %in% names(raw))
                "This table contains repeated ratings. In Import options, set Output layout to \"One row per response\" to keep every rating and its rater ID."
            else
                "Responses repeat for the same participant and item. In Import options, set Output layout to \"One row per response\" to keep every record."
            stop(structure(list(message = message, call = NULL),
                           class = c("irw_layout_error", "error", "condition")))
        }
        if (wide_cells > IRW_WIDE_CELL_LIMIT)
            stop("The wide spreadsheet would exceed 2 million item cells. Choose the long layout.")
        output <- data.frame(id = id)
        columns <- items
        column_index <- match(raw$item, items)
        labels <- items
        if (across_waves) {
            columns <- as.vector(outer(items, waves, function(item, wave) paste0(item, "_wave", wave)))
            labels <- as.vector(outer(items, waves, function(item, wave) paste0(item, " (wave ", wave, ")")))
            column_index <- column_index + (match(raw$wave, waves) - 1L) * length(items)
        }
        names_out <- make.unique(c("id", covariate_names, columns))[-seq_len(1L + length(covariate_names))]
        map <- stats::setNames(labels, names_out)
        row <- match(raw$id, id)
        # Pool waves for the same item so its scale stays consistent over time.
        groups <- split(seq_len(nrow(raw)), match(raw$item, items))
        types <- character(length(items))
        for (j in seq_along(items)) {
            rows <- groups[[as.character(j)]]
            encoded <- irw_encode(response[rows], coding)
            types[j] <- encoded$coding
            indices <- seq.int(j, length(columns), by = length(items))
            by_wave <- split(seq_along(rows), factor(column_index[rows], levels = indices))
            for (k in seq_along(indices)) {
                positions <- by_wave[[k]]
                column <- encoded$values[rep(NA_integer_, length(id))]
                column[row[rows[positions]]] <- encoded$values[positions]
                output[[names_out[indices[k]]]] <- column
            }
        }
        coding <- if (length(unique(types)) == 1L) types[1L] else "mixed"
        for (name in covariate_names) {
            known <- unique(raw[!is.na(raw[[name]]), c("id", name), drop = FALSE])
            if (!anyDuplicated(known$id)) {
                output[[name]] <- known[[name]][match(id, known$id)]
                next
            }
            if (!across_waves)
                stop("Covariate ", name, " has conflicting values within a participant. Use one row per response to retain them.")
            for (occasion in waves) {
                cols <- c("id", name)
                rows <- which(raw$wave == occasion & !is.na(raw[[name]]))
                known_wave <- unique(raw[rows, cols, drop = FALSE])
                if (anyDuplicated(known_wave$id))
                    stop("Covariate ", name, " has conflicting values within a participant in wave ",
                         occasion, ". Use one row per response to retain them.")
                column <- make.unique(c(names(output), covariate_names,
                                        paste0(name, "_wave", occasion)))
                output[[tail(column, 1L)]] <- known_wave[[name]][match(id, known_wave$id)]
            }
        }
    }
    missing <- if (layout == "wide") sum(is.na(output[names(map)])) else sum(is.na(response))
    list(data = output, item_text = item_text, layout = layout, coding = coding, total = total, retained = nrow(raw),
         participants = length(id), items = length(items), repeated = repeated,
         missing = missing, across_waves = across_waves && layout == "wide", mapping = map, covariates = covariate_names)
}


normalize_irw_language <- function(tags) {
    aliases <- c(ar = "ara", deu = "ger", fra = "fre", zho = "chi", ff = "ful")
    vapply(strsplit(tolower(tags), "[,;]"), function(codes) {
        codes <- trimws(codes)
        codes <- codes[grepl("^[a-z]{2,3}$", codes) &
                       !codes %in% c("afg", "bgr", "bra", "ken")]
        replace <- codes %in% names(aliases)
        codes[replace] <- unname(aliases[codes[replace]])
        paste(unique(codes), collapse = ", ")
    }, character(1), USE.NAMES = FALSE)
}


irw_reference_authors <- function(reference) {
    date_pattern <- "[[:space:]]*\\((18|19|20)[0-9]{2}[a-z]?(\\)|,).*"
    ifelse(grepl(date_pattern, reference), sub(date_pattern, "", reference), "")
}

irw_fetch <- function(url, path) {
    # Bound the transfer even when the server does not provide Content-Length.
    handle <- curl::new_handle(
        followlocation = TRUE, noprogress = TRUE, connecttimeout = 10,
        timeout = 90, failonerror = FALSE)
    available <- names(curl::curl_options())
    if (all(c("protocols_str", "redir_protocols_str") %in% available)) {
        curl::handle_setopt(handle, protocols_str = "https", redir_protocols_str = "https")
    } else {
        curl::handle_setopt(handle, protocols = 2L, redir_protocols = 2L)
    }
    con <- file(path, "wb")
    on.exit(close(con), add = TRUE)
    bytes <- 0
    exceeded <- FALSE
    response <- tryCatch(curl::curl_fetch_stream(url, function(chunk) {
        bytes <<- bytes + length(chunk)
        if (bytes > IRW_BYTE_LIMIT) {
            exceeded <<- TRUE
            stop("Download size limit exceeded.", call. = FALSE)
        }
        writeBin(chunk, con)
    }, handle = handle), error = identity)
    if (exceeded)
        stop("The CSV exceeds the module’s 80 MB download limit. Open the IRW table page for download options.", call. = FALSE)
    if (inherits(response, "error")) {
        if (inherits(response, "curl_error_operation_timedout") ||
            grepl("timed out", conditionMessage(response), ignore.case = TRUE))
            stop("The download timed out. Try again or open the IRW table page.", call. = FALSE)
        stop("The pinned CSV could not be downloaded. Check your connection or open the IRW table page.", call. = FALSE)
    }
    status <- response$status_code
    if (status == 401L)
        stop("Redivis requires sign-in for this download (HTTP 401). This can happen for files over 100 MB. Open the IRW table page for download options.", call. = FALSE)
    if (status < 200L || status >= 300L)
        stop("Redivis declined the CSV request (HTTP ", status, "). Open the IRW table page for download options.", call. = FALSE)
}
