#!/bin/bash
# Step 5: download one source package from CRAN
# and keep only the parts that the scan needs.
#
# Usage: fetch.sh <package> <version>, run in a directory with src/ and tgz/.
# Output: src/<package>/ with R/, NAMESPACE, DESCRIPTION and man/;
# the tarball is removed after extraction.
# A failed download prints "FAIL <package>".
# The script always exits with status 0, so that a parallel run carries on.
# A package that already has src/<package>/ is skipped,
# so a rerun only fetches what is missing.
#
# Run for all selected packages, 16 at a time:
#   mkdir -p src tgz
#   tail -n +2 selected.tsv | cut -f1,3 |
#     parallel --colsep '\t' -j 16 ./fetch.sh {1} {2}

p=$1
v=$2
[ -d "src/$p" ] && exit 0
f="tgz/${p}_${v}.tar.gz"
curl -sS -f -m 120 -o "$f" "https://cloud.r-project.org/src/contrib/${p}_${v}.tar.gz" || { echo "FAIL $p"; exit 0; }
# Not used in the recorded run:
# a version that CRAN has replaced since selected.tsv was written
# is only available from the archive, at
# https://cloud.r-project.org/src/contrib/Archive/${p}/${p}_${v}.tar.gz
tar -xzf "$f" -C src --wildcards "$p/R/*" "$p/NAMESPACE" "$p/DESCRIPTION" "$p/man/*" 2>/dev/null
rm -f "$f"
