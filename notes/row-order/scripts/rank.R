# Step 2: rank the packages at depth 1 to 3 by their reverse dependencies.
#
# Input: depth.rds from depth.R.
# Output: depth1_ranked.tsv, depth2_ranked.tsv, depth3_ranked.tsv,
# tab-separated without a header,
# with columns package, reverse-dependency count and version,
# sorted by decreasing count.
#
# Reverse dependencies include Suggests.
# Download statistics would be a better measure of use,
# but the download-statistics API was not reachable when this was run.

x <- readRDS("depth.rds")
ap <- x$ap
d <- x$depth

rd <- tools::package_dependencies(
  names(d),
  db = ap,
  which = c("Depends", "Imports", "LinkingTo", "Suggests"),
  reverse = TRUE
)
n <- lengths(rd)

for (k in 1:3) {
  p <- names(d)[d == k]
  o <- sort(n[p], decreasing = TRUE)
  writeLines(
    sprintf(
      "%s\t%d\t%s",
      names(o),
      o,
      gsub("\n", " ", ap[names(o), "Version"])
    ),
    sprintf("depth%d_ranked.tsv", k)
  )
}
