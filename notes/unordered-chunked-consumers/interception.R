# Static analysis with codetools, interception with trace(), and metadata on closures.
# Run with: Rscript interception.R

f <- function(d) {
  d <- d[order(d$t), ]
  y <- cumsum(d$y)
  do.call("head", list(d))
  with(d, diff(z))
  mean(y)
}
cat("functions found:", codetools::findGlobals(f, merge = FALSE)$functions, "\n")
cat("variables found:", codetools::findGlobals(f, merge = FALSE)$variables, "\n")
# head (called via do.call) is missing; z (a column inside with()) is reported as a global variable.

trace("head", tracer = quote(cat("head() called on", class(x)[1], "with", NROW(x), "rows\n")), print = FALSE)
invisible(head(mtcars))
untrace("head")

trace("cumsum", tracer = quote(cat("cumsum() traced; x visible:", exists("x", inherits = FALSE), "\n")), print = FALSE)
invisible(cumsum(1:3))
untrace("cumsum")

g <- function(d) sum(d$y)
attr(g, "row_order") <- "invariant"
cat("attribute on a closure:", attr(g, "row_order"), "\n")
h <- function(...) g(...)
cat("attribute on a wrapper:", if (is.null(attr(h, "row_order"))) "lost" else attr(h, "row_order"), "\n")
