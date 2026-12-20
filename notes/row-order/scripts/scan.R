# Step 6: find exported functions that seem to take a data frame or formula.
#
# Input: selected.tsv from select.R
# and the extracted sources under src/ from fetch.sh.
# Output: candidates.tsv, tab-separated with a header,
# with one row per candidate function and the columns
# pkg, fun, args (the first eight formals), arg (the matched data arguments),
# body and name (whether the body or the name matched), nlines and depth.
#
# Only top-level assignments `name <- function(...)` or `name = function(...)`
# are seen, and only for functions exported by name or by pattern,
# or registered as S3 methods under their default name `generic.class`.
# S3 methods registered under an explicit function name,
# and delayed registrations `S3method(pkg::gen, cls)`, are missed
# (see the comment at the S3 method test below).
# A function is a candidate when any of these holds:
# - it has a data-like argument, and its body mentions model frames,
#   data-frame coercion or formulas;
# - its name ends in a class suffix such as `.data.frame` or `.formula`;
# - it has a data-like argument and a `formula`, `fixed` or `model` argument.
# An `x`, `object` or `X` argument counts as data-like (recorded as `x*`)
# when the body tests for or coerces to a data frame.
# The result is meant to be triaged by hand, so false positives are expected.

sel <- read.delim("selected.tsv", quote = "")

dfargs <- c(
  "data",
  "newdata",
  "df",
  ".data",
  "dat",
  "DF",
  "frame",
  "dataset",
  "data.frame",
  "d.f",
  "tbl",
  ".df"
)
pat_body <- "model\\.frame|model\\.matrix|model\\.response|is\\.data\\.frame|as\\.data\\.frame|\"data\\.frame\"|get_all_vars|\\bterms\\(|\\bformula\\("

scan_pkg <- function(p) {
  dir <- file.path("src", p)
  ns <- tryCatch(parseNamespaceFile(p, "src"), error = function(e) NULL)
  if (is.null(ns)) {
    return(NULL)
  }

  # Collect top-level function definitions from all R files.
  files <- list.files(
    file.path(dir, "R"),
    pattern = "\\.[RrSsq]$",
    full.names = TRUE
  )
  env <- list()
  for (f in files) {
    ex <- tryCatch(parse(f, keep.source = FALSE), error = function(e) NULL)
    for (e in ex) {
      if (
        is.call(e) &&
          as.character(e[[1]])[1] %in% c("<-", "=") &&
          (is.name(e[[2]]) || is.character(e[[2]])) &&
          is.call(e[[3]]) &&
          identical(e[[3]][[1]], as.name("function"))
      ) {
        env[[as.character(e[[2]])]] <- e[[3]]
      }
    }
  }

  # Registered S3 methods: generic.class, or the explicit function name.
  # This test is kept as it was run, because the published numbers come from it,
  # but it reads the wrong column of the S3methods matrix of
  # parseNamespaceFile(): column 3 holds the explicit function name,
  # and column 4 the package of a delayed `S3method(pkg::gen, cls)`.
  # As a result, a method registered under an explicit name is looked up as
  # generic.class, and a delayed registration is looked up under its package
  # name, so neither is found unless it is also exported by name or pattern.
  s3 <- if (length(ns$S3methods)) {
    ifelse(
      is.na(ns$S3methods[, 4]),
      paste(ns$S3methods[, 1], ns$S3methods[, 2], sep = "."),
      ns$S3methods[, 4]
    )
  } else {
    character()
  }
  by_name <- names(env) %in% c(ns$exports, s3)
  by_pattern <- Reduce(
    `|`,
    lapply(ns$exportPatterns, function(pt) grepl(pt, names(env))),
    FALSE
  )
  exported <- by_name | by_pattern

  res <- NULL
  for (i in which(exported)) {
    fn <- names(env)[i]
    f <- env[[i]]
    a <- names(f[[2]])
    body <- paste(deparse(f[[3]], width.cutoff = 500L), collapse = "\n")
    hit_arg <- intersect(a, dfargs)
    hit_body <- grepl(pat_body, body)
    hit_name <- grepl("\\.(data\\.frame|formula|tbl_df|data\\.table|tbl)$", fn)
    hit_x <- any(c("x", "object", "X") %in% a) &&
      grepl("is\\.data\\.frame|as\\.data\\.frame|\"data\\.frame\"", body)
    if (hit_x) {
      hit_arg <- c(hit_arg, "x*")
    }
    if (
      (length(hit_arg) && hit_body) ||
        hit_name ||
        (length(hit_arg) && any(c("formula", "fixed", "model") %in% a))
    ) {
      res <- rbind(
        res,
        data.frame(
          pkg = p,
          fun = fn,
          args = paste(head(a, 8), collapse = ","),
          arg = paste(hit_arg, collapse = ","),
          body = hit_body,
          name = hit_name,
          nlines = length(strsplit(body, "\n")[[1]])
        )
      )
    }
  }
  res
}

out <- do.call(
  rbind,
  parallel::mclapply(
    sel$pkg,
    function(p) tryCatch(scan_pkg(p), error = function(e) NULL),
    mc.cores = 8
  )
)
out$depth <- sel$depth[match(out$pkg, sel$pkg)]

write.table(out, "candidates.tsv", sep = "\t", quote = FALSE, row.names = FALSE)
cat("functions:", nrow(out), " packages:", length(unique(out$pkg)), "\n")
print(table(out$depth))
