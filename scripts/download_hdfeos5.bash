#!/usr/bin/env bash

# --------------
# MAIN VARIABLES
# --------------

package_name='hdfeos5'
tarball='hdf-eos5-2.0-src.tar.gz'
upstream_urls=(
   "https://git.earthdata.nasa.gov/projects/DAS/repos/hdfeos5/raw/hdf-eos5-2.0-src.tar.gz?at=refs%2Fheads%2FHDFEOS5_2.0"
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
