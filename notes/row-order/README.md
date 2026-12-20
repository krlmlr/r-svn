# Row order and chunk-wise consumption of data frames in R

Research notes on data-frame consumers in base R, the recommended packages, and CRAN packages of dependency depth 1–3.
They record which of these functions ignore row order, which could consume their input in chunks, and which depend on row order and why.

- `chunkable-report.md`: synthesis of which functions are order-invariant and how a chunk-wise rewrite would work.
- `catalog.md`: 1,223 per-function findings with source citations, one line each, classified by `rubric.md`.
- `order-report.md`: synthesis of which functions depend on row order, grouped by six reasons.
- `order/by_mechanism.md`: the order-sensitive catalog entries sorted into 12 mechanisms.
- `order/by_design_base_rec.md` and `order/by_design_cran.md`: functions that treat rows as a sequence by design.
- `scripts/`: the pipeline that computed dependency depths, selected the CRAN packages and scanned them for candidate functions,
  with its own README.
- `bugs.R`: reproducers for nine bugs and one documented order dependence found along the way, with the observed output.

Depth 0 is base plus recommended; a depth-k CRAN package's hard dependencies all have depth below k.
CRAN coverage is 1,038 of the about 9,400 depth-1–3 packages:
those with at least 10 reverse dependencies (Depends, Imports, LinkingTo, Suggests),
plus those with at least 5 whose title or description matched statistics or data-frame keywords (`scripts/select.R`).
Claims marked "verified" were checked by running the function on a data frame and on a row-permuted copy with a fixed seed.
Those permutation scripts were written in a temporary directory during the research and were lost before they could be committed.
`bugs.R` was rebuilt afterwards and rerun on 2026-12-20.

Two follow-up notes build on these and live in open pull requests:
a literature survey on row-order invariance, `notes/row-order-literature.md` in [krlmlr/r-svn#221](https://github.com/krlmlr/r-svn/pull/221),
and a discussion of how consumer code could let a producer drop row order,
`notes/unordered-chunked-consumers.md` in [krlmlr/r-svn#222](https://github.com/krlmlr/r-svn/pull/222).
