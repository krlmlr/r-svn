# Selecting and scanning CRAN packages

These scripts chose the CRAN packages to examine for row-order dependence.
They also listed the exported functions of those packages that look like they take a data frame or a formula.
The candidates were then classified by hand.

## Pipeline

Each script reads the files of the earlier steps from the current directory and writes its output there.
Run all steps from one empty working directory.
The header comment of each script describes its output columns.

1. `depth.R` computes the dependency depth of every CRAN package from its hard dependencies (Depends, Imports, LinkingTo).
   Base and recommended packages have depth 0, and every other package is one deeper than its deepest hard dependency.
   - Reads: the CRAN package index, and the base and recommended packages of the local R installation.
   - Writes: `depth.rds`, and `depth1.txt` to `depth3.txt` with the package names at each depth.
2. `rank.R` ranks the packages at depth 1 to 3 by their number of reverse dependencies, including Suggests.
   - Reads: `depth.rds`.
   - Writes: `depth1_ranked.tsv` to `depth3_ranked.tsv`.
3. `cran-db.R` adds the title of each package and a keyword flag for modeling and statistics.
   - Reads: `depth1_ranked.tsv` to `depth3_ranked.tsv`, and the CRAN package database.
   - Writes: `cran_db.rds`, and `depth1_meta.tsv` to `depth3_meta.tsv`.
4. `select.R` widens the flag to mentions of data frames, tibbles and tables.
   It keeps packages with at least 10 reverse dependencies, and flagged packages with at least 5.
   - Reads: `cran_db.rds`, and `depth1_meta.tsv` to `depth3_meta.tsv`.
   - Writes: `selected.tsv`.
5. `fetch.sh` downloads the source of one package from CRAN and extracts only `R/`, `NAMESPACE`, `DESCRIPTION` and `man/`.
   - Reads: a package name and version, taken from `selected.tsv`.
   - Writes: `src/<package>/`, and removes the tarball in `tgz/` after extraction.
6. `scan.R` parses the R sources and lists the exported functions that match any of three rules:
   - a data-like argument, and a body that mentions model frames, data-frame coercion or formulas;
   - a data-like argument, and a `formula`, `fixed` or `model` argument;
   - a name that ends in a class suffix such as `.data.frame` or `.formula`.

   Data-like arguments are names such as `data`, `newdata` and `df`,
   and also `x`, `object` or `X` when the body tests for or coerces to a data frame.
   The script reads `selected.tsv` and `src/`, and writes `candidates.tsv`.

The steps need R, network access to CRAN, `curl`, GNU `tar` and GNU `parallel`.
`scan.R` forks 8 processes with `parallel::mclapply()`, which works only on Unix-like systems.

```sh
s=path/to/scripts
Rscript $s/depth.R
Rscript $s/rank.R
Rscript $s/cran-db.R
Rscript $s/select.R
mkdir -p src tgz
tail -n +2 selected.tsv | cut -f1,3 | parallel --colsep '\t' -j 16 $s/fetch.sh {1} {2}
Rscript $s/scan.R
```

## Results of the run on 2026-10-14

The run used R 4.5.3.

- Packages by depth: 4,637 at depth 1, 2,694 at depth 2, and 2,091 at depth 3.
- Selected: 1,038 packages, of which 500 at depth 1, 305 at depth 2, and 233 at depth 3.
- Fetched: `R/`, `NAMESPACE`, `DESCRIPTION` and `man/` of all 1,038 packages, 443 MB in total.
- Scanned: 2,977 candidate functions in 424 packages.
- The candidates were then split into six batches by depth and alphabet for manual classification.

A rerun today gives different numbers, because CRAN changes daily.

Download counts would measure use better than reverse dependencies.
The cranlogs download-statistics API was not reachable during the run, which is why the ranking uses reverse-dependency counts.

## Known limitations

- S4 methods defined with `setMethod()` are invisible to the scan, and so is compiled code.
- Functions assigned inside `local()` or with `assign()` are missed.
  The scan only sees function definitions assigned to a name at the top level of a file.
- False positives, such as print, format and coercion helpers, were expected and triaged by hand.
