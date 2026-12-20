# Reproducers for bugs found while checking which R functions ignore row order,
# and for one documented behavior whose result depends on row order.
#
# Run with `Rscript bugs.R`; the script installs nothing.
# It needs the CRAN packages biglm, speedglm and geosphere,
# and the recommended packages MASS, KernSmooth, class and survival.
# Each bug section states what is wrong and what the correct result is.
# The `#>` lines show the output of a run on 2026-12-20 with R 4.5.3,
# and the package versions of that run are printed at the end.

# 1. base::rowsum() ------------------------------------------------------------

# Documented behavior whose result depends on row order, not a bug.
# For integer arguments, src/library/base/man/rowsum.Rd documents that
# "over/underflow in forming the sum results in NA".
# Whether a partial sum overflows depends on the order of the rows:
# the original order overflows after the first two rows and gives NA,
# while the order with the last two rows swapped never overflows
# and gives 2147483647.
# `sum()` and `colSums()` avoid this.
# `sum()` accumulates integers in a 64-bit integer
# (`isum()` in src/main/summary.c)
# and returns a double only when the running total leaves the int range.
x <- c(.Machine$integer.max, 1L, -1L)
g <- c(1, 1, 1)
rowsum(x, g)
#>   [,1]
#> 1   NA
rowsum(x[c(1, 3, 2)], g)
#>         [,1]
#> 1 2147483647
sum(x)
#> [1] 2147483647
colSums(matrix(x))
#> [1] 2147483647

# 2. stats::quade.test() -------------------------------------------------------

# Blocks with missing values are dropped,
# but the statistic and the degrees of freedom use the number of blocks
# counted before dropping.
# Expected: the same result as for the five complete blocks alone,
# F = 0.568 on 3 and 12 degrees of freedom.
# Observed: F = 0.578 on 3 and 15 degrees of freedom.
set.seed(3)
y <- matrix(rnorm(24), 6, 4)
y2 <- y
y2[6, 2] <- NA
sapply(
  list(incomplete = quade.test(y2), complete = quade.test(y[1:5, ])),
  function(t) c(t$statistic, t$parameter, p = t$p.value)
)
#>          incomplete   complete
#> Quade F   0.5780933  0.5681063
#> num df    3.0000000  3.0000000
#> denom df 15.0000000 12.0000000
#> p         0.6382967  0.6465108

# 3. MASS::lqs(method = "S") ---------------------------------------------------

# The refinement step stores its coefficients as `coefficents` (misspelled),
# so `coef()` returns the unrefined coefficients,
# while the fitted values and residuals come from the refined fit.
# Expected: `coef(f)` gives the refined coefficients of the second row,
# which reproduce `fitted(f)`.
# Observed: `coef(f)` gives the first row, which does not.
set.seed(1)
x <- rnorm(100)
y <- 1 + 2 * x + rnorm(100)
f <- MASS::lqs(y ~ x, method = "S")
"coefficents" %in% names(f)
#> [1] TRUE
rbind(coef(f), f$coefficents)
#>      (Intercept)        x
#> [1,]   0.7225725 2.168542
#> [2,]   0.7415978 2.171420
max(abs(fitted(f) - cbind(1, x) %*% coef(f)))
#> [1] 0.0259374
max(abs(fitted(f) - cbind(1, x) %*% f$coefficents))
#> [1] 1.776357e-15

# 4. KernSmooth:::linbin() -----------------------------------------------------

# The internal linear binning drops a point that lies exactly on the upper end
# of the grid when `truncate = TRUE`, although that point is inside the range.
# Expected: a total weight of 3, with weight 1 on the last grid point.
# Observed: a total weight of 2, while a point just below the end is kept.
grid <- seq(0, 1, length.out = 11)
KernSmooth:::linbin(c(0, 0.5, 1), grid, truncate = TRUE)
#>  [1] 1 0 0 0 0 1 0 0 0 0 0
sum(KernSmooth:::linbin(c(0, 0.5, 1), grid, truncate = TRUE))
#> [1] 2
sum(KernSmooth:::linbin(c(0, 0.5, 1 - 1e-9), grid, truncate = TRUE))
#> [1] 3

# 5. class::SOM() --------------------------------------------------------------

# In the C code, the loop that updates the neighbors of the winning code
# is nested inside the search for the winner and reuses its counter.
# The search therefore never looks past the first code, which always wins.
# Here each code starts next to its own cluster of data points,
# and radii of 0 let only the winner move.
# Expected: every code moves toward the center of its own cluster.
# Observed: only code 1 moves, toward all data points, and the others stay
# at their initial positions.
centers <- rbind(c(0, 0), c(10, 0), c(0, 10), c(10, 10))
pts <- centers[rep(1:4, each = 5), ]
init <- centers + 1
rlen <- 200
set.seed(1)
fit <- class::SOM(
  pts,
  class::somgrid(2, 2, "rect"),
  alpha = rep(0.1, rlen),
  radii = rep(0, rlen),
  init = init
)
round(fit$codes, 3)
#>        [,1]   [,2]
#> [1,]  6.038  5.962
#> [2,] 11.000  1.000
#> [3,]  1.000 11.000
#> [4,] 11.000 11.000
moved <- rowSums(abs(fit$codes - init)) > 0
moved
#> [1]  TRUE FALSE FALSE FALSE

# 6. survival::survcondense() --------------------------------------------------

# When the rows are not sorted by id and time,
# the condensed interval keeps the start time of the wrong row.
# Expected: id 2 becomes (0, 20] for both row orders.
# Observed: (0, 20] for sorted rows, (10, 20] for reversed rows.
library(survival)
d <- data.frame(
  id = c(1, 2, 2, 3),
  tstart = c(0, 0, 10, 0),
  tstop = c(5, 10, 20, 7),
  status = c(1, 0, 1, 0),
  x = c(1, 2, 2, 3)
)
survcondense(Surv(tstart, tstop, status) ~ x, d, id = id)
#>   x id tstart tstop status
#> 1 1  1      0     5      1
#> 2 2  2      0    20      1
#> 3 3  3      0     7      0
survcondense(Surv(tstart, tstop, status) ~ x, d[c(4, 3, 2, 1), ], id = id)
#>   x id tstart tstop status
#> 1 3  3      0     7      0
#> 2 2  2     10    20      1
#> 3 1  1      0     5      1

# 7. biglm::biglm() with update() ----------------------------------------------

# (a) Data-dependent terms such as `poly()` are recomputed for each chunk,
# so the chunks use different bases.
# Expected: the coefficients of `lm()` on all rows.
# Observed: the linear term is 5.52 instead of 7.81.
set.seed(1)
d <- data.frame(x = runif(200), g = sample(c("a", "b", "c"), 200, TRUE))
d$y <- 1 + 2 * d$x + (d$g == "b") + rnorm(200)
rbind(
  lm = coef(lm(y ~ poly(x, 2), d)),
  biglm = coef(update(biglm::biglm(y ~ poly(x, 2), d[1:100, ]), d[101:200, ]))
)
#>       (Intercept) poly(x, 2)1 poly(x, 2)2
#> lm       2.390595    7.806304  -1.0364955
#> biglm    2.390595    5.519954  -0.7044738

# (b) A character column is converted to a factor per chunk,
# and the model matrices are only checked for the same number of columns.
# With values "a" and "b" in the first chunk and "a" and "c" in the second,
# the "c" rows land in the `gb` column.
# Expected: the coefficients of `lm()` on all rows,
# with gb near 1 and gc near 3.
# Observed: no `gc` coefficient and a `gb` coefficient of 1.90.
d$g[1:100][d$g[1:100] == "c"] <- "b"
d$g[101:200][d$g[101:200] == "b"] <- "c"
d$y <- 1 + 2 * d$x + c(a = 0, b = 1, c = 3)[d$g] + rnorm(200)
table(chunk = rep(1:2, each = 100), g = d$g)
#>      g
#> chunk  a  b  c
#>     1 40 60  0
#>     2 40  0 60
coef(lm(y ~ x + g, d))
#> (Intercept)           x          gb          gc
#>   0.7335729   2.5535083   0.8824339   2.9132403
coef(update(biglm::biglm(y ~ x + g, d[1:100, ]), d[101:200, ]))
#> (Intercept)           x          gb
#>   0.7618374   2.4954549   1.9008161

# 8. biglm::bigglm(sandwich = TRUE) --------------------------------------------

# `bigglm.function()` counts its IRLS iterations in `for (i in 1:maxit)`,
# and with `sandwich = TRUE` an inner `for (i in 1:p)` loop overwrites `i`
# with the number of coefficients p from the second iteration on.
# With p >= maxit, the fit stops after two iterations and reports
# non-convergence; otherwise, it only misreports `iterations`.
# Here p = 8 and the default maxit = 8.
# Expected: the same converged fit as `glm()` and `sandwich = FALSE`.
# Observed: a warning, `converged = FALSE`, `iterations = 8`,
# and coefficients that differ from those of `glm()`.
set.seed(1)
n <- 1000
d <- as.data.frame(matrix(rnorm(n * 7), n, 7))
eta <- 0.5 + as.matrix(d) %*% seq(0.5, -0.5, length.out = 7)
d$y <- rbinom(n, 1, plogis(eta))
fml <- y ~ V1 + V2 + V3 + V4 + V5 + V6 + V7
f0 <- biglm::bigglm(fml, d, family = binomial(), sandwich = FALSE)
f1 <- biglm::bigglm(fml, d, family = binomial(), sandwich = TRUE)
#> Warning: ran out of iterations and failed to converge
rbind(
  sandwich_false = c(converged = f0$converged, iterations = f0$iterations),
  sandwich_true = c(converged = f1$converged, iterations = f1$iterations)
)
#>                converged iterations
#> sandwich_false         1          5
#> sandwich_true          0          8
round(
  rbind(
    glm = coef(glm(fml, binomial(), d)),
    sandwich_false = coef(f0),
    sandwich_true = coef(f1)
  ),
  3
)
#>                (Intercept)    V1    V2    V3     V4     V5     V6     V7
#> glm                  0.438 0.628 0.295 0.187 -0.001 -0.148 -0.374 -0.502
#> sandwich_false       0.438 0.628 0.295 0.187 -0.001 -0.148 -0.374 -0.502
#> sandwich_true        0.432 0.617 0.289 0.185 -0.001 -0.146 -0.368 -0.494
# With a larger maxit, the fit converges after five iterations,
# but `iterations` still reports p.
f2 <- biglm::bigglm(fml, d, family = binomial(), sandwich = TRUE, maxit = 20)
c(converged = f2$converged, iterations = f2$iterations)
#>  converged iterations
#>          1          8

# 9. speedglm::updateWithMoreData() --------------------------------------------

# The factor levels of a new chunk are merged with the old ones unsorted,
# with the levels that the new chunk lacks put first.
# A chunk that lacks a level coming after one it has thus reorders the levels,
# while the cross-products are still added by position.
# Here the second chunk lacks the middle level "b".
# Expected: the coefficients of `lm()` on all rows, fb = 0.995 and fc = 3.011.
# Observed: coefficients named `fa` and `fc`, with fa = 0.315.
set.seed(1)
n <- 3000
d <- data.frame(
  x = rnorm(n),
  f = sample(c("a", "b", "c"), n, TRUE),
  stringsAsFactors = TRUE
)
d$y <- 1 + 2 * d$x + c(a = 0, b = 1, c = 3)[as.character(d$f)] + rnorm(n)
c1 <- d[1:1000, ]
c2 <- droplevels(d[1001:n, ][d$f[1001:n] != "b", ])
coef(lm(y ~ x + f, rbind(c1, c2)))
#> (Intercept)           x          fb          fc
#>   1.0131497   1.9998722   0.9951731   3.0114419
coef(speedglm::updateWithMoreData(speedglm::speedlm(y ~ x + f, c1), c2))
#> (Intercept)           x          fa          fc
#>   1.0172457   2.0007851   0.3153511   3.0073512

# 10. geosphere::perimeter() ---------------------------------------------------

# The matrix method computes the geodesic distances between consecutive
# vertices, with no closing edge from the last vertex back to the first,
# but returns the sum of the absolute coordinates.
# Expected, for a 1-degree square at the equator:
# about 333197 m, the sum of the three legs that it computes,
# if a corrected function keeps the path open,
# or about 443771 m, the sum of all four edges, if it closes the ring.
# Observed: 4.
p <- rbind(c(0, 0), c(1, 0), c(1, 1), c(0, 1))
geosphere::perimeter(p)
#> [1] 4
sum(geosphere::distGeo(p[-4, ], p[-1, ]))
#> [1] 333196.5
sum(geosphere::distGeo(p, p[c(2:4, 1), ]))
#> [1] 443770.9

# Versions ---------------------------------------------------------------------

R.version.string
#> [1] "R version 4.5.3 (2026-03-11)"
pkgs <- c(
  "MASS",
  "KernSmooth",
  "class",
  "survival",
  "biglm",
  "speedglm",
  "geosphere"
)
vapply(pkgs, function(p) format(packageVersion(p)), "")
#>       MASS KernSmooth      class   survival      biglm   speedglm  geosphere
#>   "7.3.65"  "2.23.26"   "7.3.23"    "3.8.6"    "0.9.3"    "0.3.5"    "1.6.8"
