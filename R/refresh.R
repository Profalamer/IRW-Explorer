irw_refresh <- function(release) {
    stopifnot(length(release)==1L, is.finite(release), release >= 868, release == floor(release))
    cache <- tools::R_user_dir("IRWExplorer","cache")
    target <- file.path(cache,sprintf("core-v%d.rds",release))
    if (file.exists(target)) {
        old <- tryCatch(readRDS(target), error=function(e) NULL)
        if (is.data.frame(old) && nrow(old)>0L) return(old)
    }
    path <- tempfile()
    on.exit(unlink(path))
    irw_fetch("https://raw.githubusercontent.com/ben-domingue/irw/main/metadata/version_manifest.tsv",path)
    m <- utils::read.delim(path,colClasses="character",quote="")
    pins <- m[m$irw_version == release,c("dataset","redivis_tag")]
    names(pins)[2] <- "version"
    meta <- pins$version[pins$dataset=="irw_meta"]
    stopifnot(length(meta)==1L,grepl("^v[0-9]+[.][0-9]+$",meta),!anyDuplicated(pins$dataset))
    inputs <- lapply(c("metadata","tags","biblio"),function(t) {
        irw_fetch(irw_csv_url(list(dataset="irw_meta",version=meta,table=t)),path)
        utils::read.csv(path,colClasses="character",na.strings="",check.names=FALSE,encoding="UTF-8")
    })
    inputs[[4]] <- pins
    catalog <- irw_assemble(inputs)
    if (dir.exists(cache) || dir.create(cache,recursive=TRUE,showWarnings=FALSE)) {
        tmp <- tempfile(tmpdir=cache)
        on.exit(unlink(tmp),add=TRUE)
        try({saveRDS(catalog,tmp); file.rename(tmp,target)},silent=TRUE)
    }
    catalog
}

irw_assemble <- function(inputs) {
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
    stopifnot(nrow(catalog)>0L,all(grepl("^item_response_warehouse(_[0-9]+)?$",catalog$dataset)),
              !anyDuplicated(tolower(catalog$table)))
    for (name in c("n_items","n_categories","n_responses","n_participants"))
        catalog[[name]] <- as.numeric(catalog[[name]])
    catalog$longitudinal <- as.logical(catalog$longitudinal)
    catalog$variables <- clean(catalog$variables)
    catalog$language <- normalize_irw_language(catalog$language)
    catalog
}

irw_latest <- function() {
    path <- tempfile()
    on.exit(unlink(path))
    irw_fetch("https://raw.githubusercontent.com/ben-domingue/irw/main/metadata/version_manifest.tsv",path)
    m <- utils::read.delim(path,colClasses="character",quote="")
    v <- as.integer(m$irw_version[m$dataset=="irw_meta"])
    stopifnot(868L %in% v, all(is.finite(v)))
    max(v)
}

irw_panel_index <- function(catalog, words) {
    with(catalog, data.frame(
        table, title, construct, topic, language, format, longitudinal, n_participants,
        authors = irw_reference_authors(reference),
        descriptionLabel = ifelse(title == table, substr(description, 1, 60), ""),
        response_layout_required = !is.na(longitudinal) & !longitudinal &
            !is.na(n_responses) & !is.na(n_participants) & !is.na(n_items) &
            n_responses > as.double(n_participants) * n_items,
        downloadable = irw_download_allowed(n_responses),
        hasText = tolower(table) %in% rownames(words$lookup)
    ))
}

irw_index_text <- function(catalog, words) {
    fields <- lapply(irw_panel_index(catalog, words), function(v)
        gsub("[\t\r\n]", " ", ifelse(is.na(v), "", as.character(v))))
    do.call(paste, c(fields, list(sep = "\t", collapse = "\n")))
}

# Keep each result message small enough for jamovi's engine transport.
irw_check <- function(o, load_catalog=irw_refresh, load_words=irw_word_index) {
    state <- o$catalogState
    if (!grepl("^(check|page):", state)) return(state)
    parts <- strsplit(state, ":", fixed=TRUE)[[1]]
    previous <- suppressWarnings(as.integer(parts[2]))
    bundled_release <- irw_bundled_release()
    if (is.na(previous) || previous < 868L) previous <- bundled_release
    answer <- tryCatch({
        release <- if (parts[1]=="check") irw_latest() else as.integer(parts[3])
        offset <- if (parts[1]=="check") 0L else as.integer(parts[4])
        if (release==bundled_release) {
            paste(release, sprintf("IRW v%d is current", release), sep="\n")
        } else {
            catalog <- load_catalog(release)
            words <- load_words(release)
            stopifnot(offset >= 0L, offset < nrow(catalog))
            end <- min(offset+750L,nrow(catalog))
            index <- irw_index_text(catalog[seq.int(offset+1L,end),,drop=FALSE],words)
            stopifnot(nchar(index,type="bytes") < 350000L)
            paste(release, sprintf("IRW v%d · %s tables",release,irw_number(nrow(catalog))),
                  paste("batch",offset,end,nrow(catalog),sep=":"),index,sep="\n")
        }
    }, error=function(e) {
        paste(previous, sprintf("Check failed. Still using IRW v%s. %s",previous,gsub("[\r\n]"," ",conditionMessage(e))), sep="\n")
    })
    answer
}

irw_catalog_message <- function(request, answer) {
    if (!grepl("^(check:[0-9]+:[0-9]+|page:[0-9]+:[0-9]+:[0-9]+:[0-9]+)$",request))
        return("")
    message <- jsonlite::toJSON(list(type="irw-catalog-result",request=request,answer=answer),auto_unbox=TRUE)
    message <- gsub("<","\\u003c",message,fixed=TRUE)
    paste0('<script>(function(){const panel=window.parent.frames["IRWExplorer-explore"];',
           'if(panel){panel.postMessage(',message,', "*");}})();</script>')
}
irw_word_index <- function(release,
                           bundled = readRDS(system.file("extdata", "item-index.rds",
                                                        package = "IRWExplorer", mustWork = TRUE)),
                           bundled_release = irw_bundled_release()) {
    if (isTRUE(release == bundled_release)) return(bundled)
    cache <- tools::R_user_dir("IRWExplorer","cache")
    target <- file.path(cache,sprintf("wording-v%d.rds",release))
    if (file.exists(target)) return(readRDS(target))
    path <- tempfile()
    on.exit(unlink(path))
    irw_fetch("https://raw.githubusercontent.com/ben-domingue/irw/main/metadata/version_manifest.tsv",path)
    m <- utils::read.delim(path,colClasses="character",quote="")
    pins <- m[m$irw_version==release,]
    tag <- pins$redivis_tag[pins$dataset=="irw_meta"]
    stopifnot(length(tag)==1L,grepl("^v[0-9]+[.][0-9]+$",tag))
    irw_fetch(irw_csv_url(list(dataset="irw_meta",version=tag,table="itemtext_metadata")),path)
    ids <- utils::read.csv(path,colClasses="character",encoding="UTF-8")$table
    stopifnot(length(ids)>0L)
    shards <- pins[grepl("^irw_text(_[0-9]+)?$",pins$dataset),]
    stopifnot(nrow(shards)>0L,all(grepl("^v[0-9]+[.][0-9]+$",shards$redivis_tag)))
    lookup <- do.call(rbind,lapply(rev(seq_len(nrow(shards))),function(i) {
        shard <- shards[i,]
        url <- paste0("https://redivis.com/api/v1/datasets/datapages.",shard$dataset,":",
                      sub("[.]","_",shard$redivis_tag),"/tables?maxResults=1000")
        token <- NULL
        seen <- character()
        tables <- character()
        repeat {
            irw_fetch(paste0(url,if (length(token)) paste0("&pageToken=",utils::URLencode(token,reserved=TRUE))),path)
            result <- jsonlite::fromJSON(path,simplifyVector=FALSE)
            stopifnot(identical(result$kind,"tableList"))
            tables <- c(tables,vapply(result$results,function(x)x$name,""))
            token <- result$nextPageToken
            if (!length(token) || !nzchar(token)) break
            stopifnot(!token %in% seen)
            seen <- c(seen,token)
        }
        tables <- sub("__items$","",tables[grepl("^[a-zA-Z0-9_-]+__items$",tables)])
        data.frame(table=tables,dataset=rep(shard$dataset,length(tables)),version=rep(shard$redivis_tag,length(tables)))
    }))
    lookup <- lookup[tolower(lookup$table) %in% tolower(ids) & !duplicated(tolower(lookup$table)),]
    stopifnot(nrow(lookup)>0L)
    rownames(lookup) <- tolower(lookup$table)
    index <- list(lookup=lookup,licenses=bundled$licenses)
    if (dir.exists(cache) || dir.create(cache,recursive=TRUE,showWarnings=FALSE)) {
        tmp <- tempfile(tmpdir=cache)
        on.exit(unlink(tmp),add=TRUE)
        try({saveRDS(index,tmp); file.rename(tmp,target)},silent=TRUE)
    }
    index
}
