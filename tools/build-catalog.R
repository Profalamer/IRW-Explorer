# Run from the project root. Optional arguments give local RDS snapshots in the
# order metadata, tags, bibliography, and version manifest.
source("R/catalog.R")
args <- commandArgs(trailingOnly = TRUE)
release <- as.integer(Sys.getenv("IRW_RELEASE", "868"))
stopifnot(is.finite(release), release > 0)
out <- file.path("catalog-review", paste0("v", release))
dir.create(out, recursive = TRUE, showWarnings = FALSE)
if (length(args)) {
    stopifnot(length(args) == 4L)
    inputs <- lapply(args, readRDS)
} else {
    pins <- irw::irw_use_version(release, quiet = TRUE)
    inputs <- list(irw::irw_metadata(), irw::irw_tags(),
                   getFromNamespace(".fetch_biblio_table", "irw")(), pins)
}
catalog <- as.data.frame(inputs[[1]])[c("table", "n_responses", "n_categories",
    "n_participants", "n_items", "variables", "dataset", "longitudinal")]
tags <- inputs[[2]]
bibliography <- inputs[[3]]
pins <- inputs[[4]]
stopifnot(!anyDuplicated(catalog$table), !anyDuplicated(tags$table),
          !anyDuplicated(bibliography$table))
tag_rows <- match(catalog$table, tags$table)
bib_rows <- match(catalog$table, bibliography$table)
clean <- function(x) {
    x <- trimws(as.character(x))
    x[is.na(x) | x == "NA"] <- ""
    x
}
catalog$version <- pins$version[match(catalog$dataset, pins$dataset)]
stopifnot(!anyNA(catalog$version),
          all(grepl("^v[0-9]+[.][0-9]+$", catalog$version)),
          all(grepl("^[-a-zA-Z0-9_]+$", catalog$table)))
catalog$topic <- clean(tags$construct_type[tag_rows])
catalog$construct <- clean(tags$construct_name[tag_rows])
catalog$topic <- clean(tags$construct_type[tag_rows])
catalog$language <- clean(tags$primary_language_s_[tag_rows])
catalog$format <- clean(tags$item_format[tag_rows])
catalog$description <- clean(bibliography$Description[bib_rows])
catalog$reference <- clean(bibliography$Reference_x[bib_rows])
catalog$source_url <- clean(bibliography$URL__for_data_[bib_rows])
catalog$license <- clean(bibliography$Derived_License[bib_rows])
catalog$license_terms <- clean(bibliography$Custom_License_Terms[bib_rows])
catalog$title <- ifelse(nzchar(catalog$construct), catalog$construct, catalog$table)
catalog <- catalog[order(tolower(catalog$title), catalog$table, method = "radix"), ]
rownames(catalog) <- NULL
previous <- readRDS("inst/extdata/catalog.rds")
ids <- union(previous$table, catalog$table)
status <- ifelse(!ids %in% previous$table, "added",
                 ifelse(!ids %in% catalog$table, "removed", "retained"))
changes <- data.frame(table = ids, status,
    old_version = previous$version[match(ids, previous$table)],
    new_version = catalog$version[match(ids, catalog$table)])
print(table(status))
write.csv(changes, file.path(out, "changes.csv"), row.names = FALSE)
saveRDS(catalog, file.path(out, "catalog.rds"), version = 2)
# The desktop options view uses the same order and facet values as the R analysis.
index <- catalog[c("table", "title", "construct", "topic", "language",
                   "format", "longitudinal", "n_participants")]
index$descriptionLabel <- ifelse(index$title == index$table, substr(catalog$description, 1, 60), "")
index$language <- normalize_irw_language(index$language)
index$response_layout_required <- with(catalog,
    !is.na(longitudinal) & !longitudinal &
    !is.na(n_responses) & !is.na(n_participants) & !is.na(n_items) &
    n_responses > as.double(n_participants) * n_items)
index$authors <- irw_reference_authors(catalog$reference)
index$downloadable <- irw_download_allowed(catalog$n_responses)
writeLines(jsonlite::toJSON(index, na = "null", pretty = TRUE),
           file.path(out, "catalog-index.json"), useBytes = TRUE)
