# Run from the module root before making a release.
source("R/catalog.R")
source("R/refresh.R")

rebuild_catalog <- function() {
    cache <- tempfile("irw-release-")
    dir.create(cache)
    on.exit(unlink(cache, recursive = TRUE))
    Sys.setenv(R_USER_CACHE_DIR = cache)

    previous <- readRDS("inst/extdata/catalog.rds")
    previous_words <- readRDS("inst/extdata/item-index.rds")
    marker <- "inst/extdata/catalog-release.txt"
    previous_release <- if (file.exists(marker)) scan(marker, quiet = TRUE) else 868
    release <- irw_latest()
    stopifnot(release >= previous_release)
    catalog <- irw_refresh(release)
    words <- irw_word_index(release, bundled = previous_words, bundled_release = NA_integer_)
    index <- irw_panel_index(catalog, words)
    stopifnot(identical(catalog$table, index$table), any(index$hasText))

    removed <- setdiff(previous$table, catalog$table)
    added <- setdiff(catalog$table, previous$table)
    stopifnot(!any(removed %in% index$table))
    saveRDS(catalog, "inst/extdata/catalog.rds", version = 2)
    saveRDS(words, "inst/extdata/item-index.rds", version = 2)
    writeLines(jsonlite::toJSON(index, na = "null"), "jamovi/js/catalog-index.json", useBytes = TRUE)
    writeLines(as.character(release), marker)
    writeLines(sprintf('{"release":%d}', release), "jamovi/js/catalog-release.json")
    cat(sprintf("Bundled IRW v%d: %d tables, %d linked to item wording, %d added, %d removed.\n",
                release, nrow(catalog), sum(index$hasText), length(added), length(removed)))
    if (length(removed)) cat("Removed from offline browsing:", paste(removed, collapse = ", "), "\n")
}

rebuild_catalog()
