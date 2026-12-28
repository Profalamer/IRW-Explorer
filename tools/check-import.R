source("R/catalog.R")
source("R/summary.R")
raw <- data.frame(id=rep(as.character(1:12),4),item=rep(c("scale","score","label","slider"),each=12),
    resp=c(0:10,NA,1:12,rep(c("yes","no"),6),rep(c(.1,.2),6)))
prep <- function(x,layout="wide",coding="auto") prepare_irw_table(x,layout,"",coding,TRUE)
p <- prep(raw)
stopifnot(is.ordered(p$data$scale), is.numeric(p$data$score), is.numeric(p$data$slider),
    is.factor(p$data$label), !is.ordered(p$data$label), p$coding=="mixed",
    grepl("Mixed",irw_import_summary(p,"","auto")), is.na(p$data$scale[12]),
    is.numeric(prep(raw[1:12,],coding="continuous")$data$scale),
    is.factor(prep(raw,"long")$data$resp))
waves <- rbind(transform(raw,wave="1"),transform(raw[1:3,],wave="2"))
w <- prep(waves)$data
stopifnot(identical(levels(w$scale_wave1),levels(w$scale_wave2)),all(is.na(w$score_wave2)))
raw$item_text <- paste0("<",raw$item,">")
stopifnot(grepl("&lt;scale&gt;",irw_import_summary(prep(raw),"","auto"),fixed=TRUE))
d <- readRDS("inst/extdata/catalog.rds")
x <- jsonlite::fromJSON("jamovi/js/catalog-index.json")
release <- scan("inst/extdata/catalog-release.txt", quiet=TRUE)
words <- readRDS("inst/extdata/item-index.rds")
example <- d[d$table == "darkfactorfrench_pischel_2026_civic_behavior", ]
stopifnot(release == jsonlite::fromJSON("jamovi/js/catalog-release.json")$release,
          identical(x$hasText, tolower(d$table) %in% rownames(words$lookup)),
          nrow(example) == 1L)
stopifnot(identical(x$table,d$table),sum(grepl("mhscdc",x$table))==12,
    sum(x$table=="mhscdc_fried_2020_se")==1L,
    !grepl(">Citation<",irw_dataset_summary(example, release=release)))

refs <- irw_citation(example)
stopifnot(grepl("<details open", refs), !grepl("Citation|right-click|Ctrl",gsub("<[^>]*>", "", refs),ignore.case=TRUE), grepl("user-select:all", refs), grepl("Pischel", refs), grepl("Domingue", refs),
          !grepl("Civic Behavior|participants|provenance|right-click|v868",refs),
          !grepl("Domingue",irw_dataset_summary(example, release=release)))

stopifnot(lengths(regmatches(refs,gregexpr("<p style=",refs,fixed=TRUE)))==2L)
