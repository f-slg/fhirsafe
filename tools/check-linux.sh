#!/usr/bin/env bash
# R CMD check on Linux, on your own computer, with current R and R 4.1.
# GitHub Actions checks Windows and macOS only. Needs podman and git.
# Usage: tools/check-linux.sh [R version...]      (default: release 4.1.3)
# It checks the last commit, not uncommitted changes. Installed packages are
# kept in the podman volumes fhirsafe-check-<version>; everything else is removed.
set -euo pipefail
root=$(git -C "$(dirname "$0")" rev-parse --show-toplevel)
[ $# -gt 0 ] || set -- release 4.1.3
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
git -C "$root" archive --prefix=fhirsafe/ HEAD | tar x -C "$work"

cat > "$work/check.sh" <<'IN'
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive MAKEFLAGS=-j4
apt-get update -qq
apt-get install -y -qq --no-install-recommends libssl-dev >/dev/null
mkdir -p /tmp/w && cp -r /src/. /tmp/w && cd /tmp/w
Rscript - <<'R'
# Images of old R versions point to a frozen CRAN with an old testthat.
repo <- getOption("repos")[["CRAN"]]
if (getRversion() < "4.2")
  options(repos = c(CRAN = sub("/[^/]+$", "/latest", repo)))
needed <- c("testthat", "jsonlite", "openssl")
missing <- setdiff(needed, rownames(installed.packages()))
if (!"testthat" %in% missing && packageVersion("testthat") < "3.1.5") missing <- c(missing, "testthat")
if (length(missing)) install.packages(missing, quiet = TRUE, Ncpus = 4L)
stopifnot(all(vapply(needed, requireNamespace, NA, quietly = TRUE)))
R
R CMD build fhirsafe
NOT_CRAN=true R CMD check --no-manual fhirsafe_*.tar.gz
grep -h '^\[ FAIL' fhirsafe.Rcheck/tests/testthat.Rout* | tail -1
# The same rule as GitHub: a warning is a failure.
! grep -qE '^Status:.*(ERROR|WARNING)' fhirsafe.Rcheck/00check.log
IN

pids=()
for v in "$@"; do
  tag=$v; [ "$v" = release ] && tag=latest
  podman run --rm --cpus 4 --memory 4g -v "$work:/src:ro,z" \
    -v "fhirsafe-check-$v:/lib-r" -e R_LIBS=/lib-r \
    "docker.io/rocker/r-ver:$tag" bash /src/check.sh > "$work/$v.log" 2>&1 &
  pids+=($!)
done
failed=0
i=0
for v in "$@"; do
  if wait "${pids[$i]}"; then result=OK; else result=FAILED; failed=1; fi
  echo "== R $v: $result"
  if [ $result = OK ]; then grep -E '^(Status|\[ FAIL|\* using R version)' "$work/$v.log"
  else tail -60 "$work/$v.log"; fi
  i=$((i + 1))
done
exit $failed
