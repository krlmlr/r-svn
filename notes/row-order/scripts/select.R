# Step 4: select the packages to scan.
#
# Input: cran_db.rds from cran-db.R and depth1_meta.tsv to depth3_meta.tsv.
# Output: selected.tsv, tab-separated with a header,
# with columns pkg, nrev, ver, depth and title.
#
# The keyword flag is widened to mentions of data frames, tibbles and tables.
# A package is selected when it has at least 10 reverse dependencies,
# or when it is flagged and has at least 5.

db <- readRDS("cran_db.rds")

sel <- NULL
for (k in 1:3) {
  p <- read.delim(sprintf("depth%d_meta.tsv", k), quote = "")
  m <- db[match(p$pkg, db$Package), ]
  txt <- tolower(paste(m$Title, m$Description))
  p$stat <- p$stat | grepl("data[ .]?frame|tibble|table", txt)
  s <- p[(p$stat & p$nrev >= 5) | p$nrev >= 10, ]
  s$depth <- k
  sel <- rbind(sel, s[, c("pkg", "nrev", "ver", "depth", "title")])
}

write.table(sel, "selected.tsv", sep = "\t", quote = FALSE, row.names = FALSE)
