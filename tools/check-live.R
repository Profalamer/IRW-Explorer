source("R/catalog.R")
d <- readRDS("inst/extdata/catalog.rds")
for (id in c("zhou_2024_esspri","mhscdc_fried_2020_se","mhscdc_fried_2020_ps","tsang_2023_meldch","yamada_2021_covidistress_sps10","liu_2025_mlq")) {
    cat(id, "\n")
    raw <- tryCatch(read_irw_table(d[d$table==id,]), error=conditionMessage)
    if (is.character(raw)) {
        print(raw)
        stopifnot(grepl("HTTP 401",raw), grepl("^(tsang|yamada)",id))
        next
    }
    x <- prepare_irw_table(raw,"wide","","auto",FALSE)
    print(c(x$participants,x$items,x$coding))
    if (startsWith(id,"mhscdc")) stopifnot(x$participants==80,x$items==10)
    if (!startsWith(id,"liu")) stopifnot(x$coding=="ordinal")
}
