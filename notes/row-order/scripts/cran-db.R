# Step 3: add titles and a keyword flag for statistical or data-frame work.
#
# Input: depth1_ranked.tsv to depth3_ranked.tsv from rank.R,
# and the CRAN package database (network access to CRAN).
# Output: cran_db.rds, a cached copy of the CRAN package database,
# and depth1_meta.tsv to depth3_meta.tsv, tab-separated with a header,
# with columns pkg, nrev, ver, title and stat.
#
# `stat` is TRUE when the title or description mentions a keyword
# from modeling or statistics.
# The flag is coarse: it only lowers the number of reverse dependencies
# that a package needs to be selected.

db <- tools::CRAN_package_db()
db <- db[!duplicated(db$Package), ]
saveRDS(db, "cran_db.rds")

for (k in 1:3) {
  p <- read.delim(
    sprintf("depth%d_ranked.tsv", k),
    header = FALSE,
    col.names = c("pkg", "nrev", "ver")
  )
  m <- db[match(p$pkg, db$Package), ]
  p$title <- gsub("\\s+", " ", m$Title)
  txt <- tolower(paste(m$Title, m$Description))
  p$stat <- grepl(
    "regress|model|data ?frame|statistic|estimat|fitting|cluster|surviv|tabul|contingen|aggregat|summar|test|anova|likelihood|classif|bayes|smooth|density|quantile|mixed|panel|survey|sampl|correlat|factor analy|principal|multivar|forest|boost|tree|glm|predict|inference|distribution|robust|outlier|imput|missing",
    txt
  )
  write.table(
    p,
    sprintf("depth%d_meta.tsv", k),
    sep = "\t",
    quote = FALSE,
    row.names = FALSE
  )
}
