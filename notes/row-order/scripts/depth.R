# Step 1: dependency depth of every CRAN package.
#
# Input: the current CRAN package index (network access to cloud.r-project.org)
# and the base and recommended packages of the local R installation.
# Output: depth.rds (a list of `depth`, `deps` and `ap`)
# and depth1.txt, depth2.txt, depth3.txt with the package names at each depth.
#
# Depth counts hard dependencies (Depends, Imports, LinkingTo) only.
# Base and recommended packages, and R itself, have depth 0.
# A package with no other hard dependencies has depth 1,
# and any other package is one deeper than its deepest hard dependency.
# Packages with a dependency outside CRAN get no depth and are left out.

ap <- available.packages(repos = "https://cloud.r-project.org")
ap <- ap[!duplicated(ap[, "Package"]), ]
base <- rownames(installed.packages(priority = c("base", "recommended")))

deps <- tools::package_dependencies(
  ap[, "Package"],
  db = ap,
  which = c("Depends", "Imports", "LinkingTo")
)
deps <- lapply(deps, setdiff, y = c(base, "R"))

# Peel off one layer per iteration:
# a package joins at depth k once all its dependencies are known.
known <- c(setNames(rep(0L, length(base)), base))
for (k in 1:20) {
  todo <- names(deps)[!names(deps) %in% names(known)]
  ok <- vapply(deps[todo], function(d) all(d %in% names(known)), NA)
  new <- todo[ok]
  if (!length(new)) {
    break
  }
  known <- c(known, setNames(rep(k, length(new)), new))
}

d <- known[!names(known) %in% base]
print(table(d))

saveRDS(list(depth = d, deps = deps, ap = ap), "depth.rds")
for (k in 1:3) {
  writeLines(sort(names(d)[d == k]), sprintf("depth%d.txt", k))
}
