# Run from the module root after promoting a catalog from the same release.
release <- 868L
args <- commandArgs(TRUE)
if (length(args)) {
    z <- readRDS(args[1])
    stopifnot(attr(z$p, "irw_version") == release)
} else {
    pins <- irw::irw_use_version(release, quiet=TRUE)
    sources <- getFromNamespace(".irw_itemtext_table_index","irw")()
    z <- list(p=pins,idx=vapply(sources,function(x)x$properties$name,""),
              l=getFromNamespace(".irw_itemtext_licences","irw")())
}
catalog <- readRDS("inst/extdata/catalog.rds")
index <- jsonlite::fromJSON("jamovi/js/catalog-index.json")
stopifnot(identical(index$table,catalog$table), !anyDuplicated(tolower(names(z$idx))), !is.null(z$l))
ids <- match(tolower(catalog$table),tolower(names(z$idx)))
index$hasText <- !is.na(ids)
ids <- ids[index$hasText]
dataset <- gsub(" ","_",tolower(unname(z$idx[ids])))
lookup <- data.frame(table=names(z$idx)[ids],dataset=dataset,
                     version=z$p$version[match(dataset,z$p$dataset)])
stopifnot(all(grepl("^irw_text(_[0-9]+)?$",dataset)),all(grepl("^[a-zA-Z0-9_-]+$",lookup$table)),
          all(grepl("^v[0-9]+[.][0-9]+$",lookup$version)))
rownames(lookup) <- tolower(lookup$table)
rownames(z$l) <- tolower(z$l$table)
saveRDS(list(lookup=lookup,licenses=z$l),"inst/extdata/item-index.rds",version=2)
writeLines(jsonlite::toJSON(index,na="null"),"jamovi/js/catalog-index.json",useBytes=TRUE)
print(table(lookup$dataset))
