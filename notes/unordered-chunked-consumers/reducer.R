# Prototype of a reducer protocol: init, update, merge, finalize.
# A chunked lm() via X'X and X'y with a level pre-pass, and a label-aligned table merge.
# Run with: Rscript reducer.R

reducer <- function(init, update, merge, finalize = identity) {
  structure(list(init = init, update = update, merge = merge, finalize = finalize), class = "reducer")
}

# A chunk source in the style of biglm::bigglm(data = function(reset)).
chunk_source <- function(df, n_chunks = 4, shuffle = TRUE) {
  idx <- if (shuffle) sample(nrow(df)) else seq_len(nrow(df))
  parts <- split(idx, cut(seq_along(idx), n_chunks, labels = FALSE))
  i <- 0
  function(reset = FALSE) {
    if (reset) {
      i <<- 0
      return(invisible(NULL))
    }
    i <<- i + 1
    if (i > length(parts)) NULL else df[parts[[i]], , drop = FALSE]
  }
}

# Sequential driver; a parallel engine may fold chunks independently and merge in any tree.
fold_chunks <- function(src, r) {
  src(reset = TRUE)
  s <- r$init()
  while (!is.null(ch <- src())) {
    s <- r$merge(s, r$update(r$init(), ch))
  }
  r$finalize(s)
}

# Contingency table: the merge aligns by label, never by position.
r_table <- function(col) {
  reducer(
    init = function() integer(),
    update = function(s, ch) {
      t <- table(ch[[col]])
      s[names(t)] <- c(t)
      s
    },
    merge = function(a, b) {
      k <- union(names(a), names(b))
      v <- setNames(integer(length(k)), k)
      v[names(a)] <- v[names(a)] + a
      v[names(b)] <- v[names(b)] + b
      v
    },
    finalize = function(s) as.table(s[sort(names(s))])
  )
}

# Least squares from X'X and X'y, given a frozen model specification.
r_lm <- function(spec) {
  reducer(
    init = function() NULL,
    update = function(s, ch) {
      mf <- model.frame(spec$terms, ch, xlev = spec$xlev)
      X <- model.matrix(spec$terms, mf)
      y <- model.response(mf)
      list(XtX = crossprod(X), Xty = crossprod(X, y), n = nrow(X))
    },
    merge = function(a, b) {
      if (is.null(a)) return(b)
      if (is.null(b)) return(a)
      list(XtX = a$XtX + b$XtX, Xty = a$Xty + b$Xty, n = a$n + b$n)
    },
    finalize = function(s) drop(solve(s$XtX, s$Xty))
  )
}

# Pre-pass: factor levels are a keyed union, sorted so that first appearance does not matter.
model_spec <- function(formula, src) {
  is_discrete <- function(v) is.character(v) || is.factor(v)
  lev <- fold_chunks(src, reducer(
    init = function() list(),
    update = function(s, ch) lapply(Filter(is_discrete, ch), function(v) unique(as.character(v))),
    merge = function(a, b) {
      for (n in union(names(a), names(b))) a[[n]] <- union(a[[n]], b[[n]])
      a
    },
    finalize = function(s) lapply(s, sort)
  ))
  list(terms = terms(formula), xlev = lev)
}

set.seed(1)
d <- data.frame(y = rnorm(1000), x = rnorm(1000), g = sample(letters[1:4], 1000, TRUE))
d$y <- d$y + 2 * d$x + match(d$g, letters)
src <- chunk_source(d, n_chunks = 7)
spec <- model_spec(y ~ x + g, src)
b <- fold_chunks(src, r_lm(spec))
cat("chunked lm equals lm():", isTRUE(all.equal(unname(b), unname(coef(lm(y ~ x + g, d))))), "\n")
cat("chunked table equals table():", all(fold_chunks(src, r_table("g")) == table(d$g)), "\n")

# A chunk that lacks a level still gets every column once levels are frozen.
c1 <- d[d$g != "c", ]
cat("columns without xlev:", colnames(model.matrix(y ~ g, c1)), "\n")
cat("columns with xlev:   ", colnames(model.matrix(y ~ g, model.frame(y ~ g, c1, xlev = spec$xlev))), "\n")

# predvars freeze a data-dependent basis such as poly() once computed on all rows.
print(attr(terms(model.frame(y ~ poly(x, 2), d)), "predvars"))
