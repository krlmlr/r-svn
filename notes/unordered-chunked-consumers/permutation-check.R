# A metamorphic check: permute rows, re-run, compare.
# Run with: Rscript permutation-check.R

check_order_invariant <- function(f, df, reps = 5, seed = 42, ...) {
  ref <- f(df)
  set.seed(seed)
  ok <- vapply(seq_len(reps), function(r) {
    p <- df[sample(nrow(df)), , drop = FALSE]
    rownames(p) <- NULL
    isTRUE(all.equal(ref, f(p), check.attributes = FALSE, ...))
  }, logical(1))
  sum(ok)
}

# Seeds a call without disturbing the RNG stream of the permutation loop.
with_seed <- function(seed, expr) {
  old <- .Random.seed
  on.exit(assign(".Random.seed", old, envir = globalenv()))
  set.seed(seed)
  expr
}

set.seed(1)
d <- data.frame(x = rnorm(60), g = sample(letters[1:3], 60, TRUE))
d$y <- 1 + 2 * d$x + rnorm(60)

cases <- list(
  "coef(lm())" = function(d) coef(lm(y ~ x, d)),
  "table()" = function(d) table(d$g),
  "quantile()" = function(d) quantile(d$x),
  "aggregate(FUN = mean)" = function(d) aggregate(y ~ g, d, mean),
  "aggregate(FUN = v[1])" = function(d) aggregate(y ~ g, d, FUN = function(v) v[1]),
  "kmeans() centers, seeded" = function(d) with_seed(1, kmeans(d[c("x", "y")], 3)$centers),
  "kmeans() centers, sorted" = function(d) {
    cc <- with_seed(1, kmeans(d[c("x", "y")], 3)$centers)
    cc[order(cc[, "x"]), ]
  },
  "tail(cumsum(), 1)" = function(d) tail(cumsum(d$y), 1),
  "head()" = function(d) head(d$y, 3),
  "unique()" = function(d) unique(d$g),
  "levels(factor())" = function(d) levels(factor(d$g))
)
for (n in names(cases)) cat(sprintf("%-26s %d/5\n", n, check_order_invariant(cases[[n]], d)))
cat("coef(lm()) with tolerance = 0:", check_order_invariant(cases[["coef(lm())"]], d, tolerance = 0), "/5\n")

order_linter <- lintr::make_linter_from_xpath(
  "//SYMBOL_FUNCTION_CALL[text()='head' or text()='tail' or text()='cumsum' or text()='diff']",
  lint_message = "Row-order-dependent call; make the order explicit."
)
print(lintr::lint(text = "f <- function(d) { x <- head(d, 3); cumsum(d$y) + sum(d$y); diff(x$z) }\n", linters = order_linter()))
