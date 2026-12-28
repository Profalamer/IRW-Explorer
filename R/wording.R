irw_wording <- function(table, release=irw_bundled_release(), index=irw_word_index(release)) {
    key <- tolower(table)
    if (!key %in% rownames(index$lookup)) return("")
    source <- index$lookup[key,]
    source$n_responses <- NA_real_
    source$table <- paste0(source$table,"__items")
    raw <- read_irw_table(source)
    license <- if (key %in% rownames(index$licenses)) index$licenses[key,]
    irw_wording_html(raw, key, source, license, release)
}

irw_wording_html <- function(raw, key, source, license=NULL, release=irw_bundled_release()) {
    if (!all(c("item","item_text") %in% names(raw)) ||
        ("table" %in% names(raw) && !all(tolower(raw$table) == key)))
        stop("The wording file does not match the expected table.",call.=FALSE)
    fields <- intersect(c("section_id","instrument","section_prompt","item","item_text"),names(raw))
    x <- raw[fields]
    for (name in fields) {
        v <- trimws(x[[name]])
        v[is.na(v) | v=="NA"] <- ""
        x[[name]] <- v
    }
    x <- unique(x[nzchar(x$item_text),,drop=FALSE])
    if (!nrow(x)) return("<div>IRW lists this table but supplies no item wording.</div>")
    rights <- if (!is.null(license)) {
        values <- unlist(license[setdiff(names(license),"table")],use.names=FALSE)
        paste(values[!is.na(values) & nzchar(values)], collapse=" · ")
    } else "No item wording license supplied. Check reuse rights with the original source."
    groups <- if ("section_id" %in% fields) x$section_id else rep("",nrow(x))
    sections <- vapply(unique(groups), function(group) {
        y <- x[groups==group,,drop=FALSE]
        header <- unique(c(y$instrument,y$section_prompt))
        header <- header[nzchar(header)]
        if (!length(header)) header <- group
        paste0("<div><strong>",irw_html(paste(header,collapse=" · ")),"</strong></div>",
          paste0('<div style="margin:.35em 0"><strong>',irw_html(y$item),
                 '</strong> · ',irw_html(y$item_text),'</div>',collapse=""))
    }, "")
    paste0('<details open style="overflow-wrap:anywhere"><summary><strong>IRW item text</strong> (',
        nrow(x),')</summary><p>IRW v',release,' · ',source$dataset,' ',source$version,
        ' · Research use. IRW reconstructs wording from published sources. Verify wording and item IDs against the original instrument.</p>',
        paste(sections,collapse=""),'<details><summary>Wording rights and attribution</summary>',
        irw_html(rights),'</details></details>')
}
