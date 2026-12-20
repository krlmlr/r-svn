# Can a consumer mark a lazy duckplyr frame before it is materialised?
# Uses prudence = "stingy", so any materialisation raises an error.
# Run with: Rscript duckplyr-mark.R
suppressMessages(library(duckplyr))
Sys.setenv(DUCKPLYR_FALLBACK_INFO = "FALSE")

d <- suppressMessages(duckdb_tibble(x = 1:10, g = rep(c("a", "b"), 5), .prudence = "stingy"))
q <- d |> filter(x > 2) |> mutate(y = x * 2)

q2 <- q
attr(q2, "row_order") <- "free"
class(q2) <- c("unordered_df", class(q2))
cat("attribute and class set without materialising; names():", names(q2), "\n")

q4 <- q2 |> mutate(z = 1)
cat("class after a later verb:", class(q4), "\n")
cat("attribute kept after a later verb:", !is.null(attr(q4, "row_order")), "\n")

# A touch on a stingy frame is a catchable event.
print(tryCatch(sum(q$x), error = function(e) paste("caught:", conditionMessage(e))))

# A holistic summary is computed by DuckDB without materialising in R.
print(d |> summarise(m = median(x), .by = g) |> arrange(g) |> collect())
