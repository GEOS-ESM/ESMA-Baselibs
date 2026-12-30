#!/usr/bin/env bash

# --------------
# MAIN VARIABLES
# --------------

package_name='fftw'
tarball='fftw-3.3.11.tar.gz'
upstream_urls=(
   "https://www.fftw.org/${tarball}"
)

# From http://stackoverflow.com/a/246128/1876449
# ----------------------------------------------
SOURCE="${BASH_SOURCE[0]}"
while [ -h "$SOURCE" ]; do # resolve $SOURCE until the file is no longer a symlink
  DIR="$( cd -P "$( dirname "$SOURCE" )" && pwd )"
  SOURCE="$(readlink "$SOURCE")"
  [[ $SOURCE != /* ]] && SOURCE="$DIR/$SOURCE" # if $SOURCE was a relative symlink, we need to resolve it relative to the path where the symlink file was located
done
SCRIPTDIR="$( cd -P "$( dirname "$SOURCE" )" && pwd )"

# shellcheck source=scripts/download_common.bash
source "${SCRIPTDIR}/download_common.bash"

download_and_extract "$package_name" "$tarball" "${upstream_urls[@]}"
exit 0
