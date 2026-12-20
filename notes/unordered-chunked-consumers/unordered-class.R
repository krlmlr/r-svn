# A tripwire class for unordered frames: which calls it catches, blocks, and misses.
# Run with: Rscript unordered-class.R

unordered <- function(df) structure(df, class = c("unordered_df", class(df)))
`[.unordered_df` <- function(x, i, j, ..., drop = TRUE) {
  if (!missing(i) && is.numeric(i)) stop("positional row index on an unordered frame")
  NextMethod()
}
head.unordered_df <- function(x, ...) stop("head() on an unordered frame")
tail.unordered_df <- function(x, ...) stop("tail() on an unordered frame")
Math.unordered_df <- function(x, ...) {
  if (.Generic %in% c("cumsum", "cumprod", "cummax", "cummin")) stop(.Generic, "() on an unordered frame")
  NextMethod()
}

set.seed(1)
u <- unordered(data.frame(x = rnorm(20), g = rep(c("a", "b"), 10)))
u$y <- 2 * u$x + rnorm(20)
u$x[3] <- NA

try_it <- function(label, expr) {
  res <- tryCatch({
    force(expr)
    "ok"
  }, error = function(e) paste("error:", conditionMessage(e)))
  cat(sprintf("%-32s %s\n", label, res))
}

cat("Order-free consumers (should work):\n")
try_it("lm(y ~ x)", lm(y ~ x, u))
try_it("lm(subset = 1:10)", lm(y ~ x, u, subset = 1:10))
try_it("table(u$g)", table(u$g))
try_it("quantile(u$x)", quantile(u$x, na.rm = TRUE))
try_it("aggregate(y ~ g, mean)", aggregate(y ~ g, u, mean))
try_it("u[u$g == 'a', ]", u[u$g == "a", ])
cat("True positives (should fail):\n")
try_it("head(u)", head(u))
try_it("u[1:3, ]", u[1:3, ])
try_it("cumsum(u['y'])", cumsum(u["y"]))
cat("False positives (legitimate code that fails):\n")
try_it("u[order(u$x), ]", u[order(u$x), ])
try_it("sort_by(u, ~x)", sort_by(u, ~x))
try_it("split(u, u$g)", split(u, u$g))
cat("Leaks (order-dependent code that passes):\n")
try_it("cumsum(u$y)", cumsum(u$y))
try_it("u$y[1]", u$y[1])
try_it("diff(u[['x']])", diff(u[["x"]]))
cat("class of model.frame(lm(...)):", class(model.frame(lm(y ~ x, u))), "\n")
