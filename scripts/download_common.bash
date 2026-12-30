#!/usr/bin/env bash
# Shared helper for ESMA-Baselibs non-Git tarball download scripts.
# Compatible with Bash 3.2+ (macOS default /bin/bash) and Bash 4/5 (Linux).

export LMOD_SH_DBG_ON=0

DEFAULT_MIRROR_BASE_URLS=(
   "https://github.com/GEOS-ESM/ESMA-Baselibs-tarballs/releases/download/tarballs"
   "https://gmao.gsfc.nasa.gov/media/gmaoftp/gmao_SIteam"
)

_CURRENT_TMPFILE=""

_cleanup_tmpfile() {
   if [[ -n "${_CURRENT_TMPFILE}" && -f "${_CURRENT_TMPFILE}" ]]; then
      rm -f "${_CURRENT_TMPFILE}"
   fi
}
trap '_cleanup_tmpfile' EXIT INT TERM

_compute_sha512() {
   local file="$1"
   if command -v sha512sum >/dev/null 2>&1; then
      sha512sum "$file" | awk '{print tolower($1)}'
   elif command -v shasum >/dev/null 2>&1; then
      shasum -a 512 "$file" | awk '{print tolower($1)}'
   else
      echo "ERROR: Neither sha512sum nor shasum found in PATH." >&2
      return 1
   fi
}

_verify_sha512() {
   local file="$1"
   local sumfile="$2"
   local expected actual

   expected=$(awk '{print tolower($1); exit}' "$sumfile")
   if [[ -z "$expected" ]]; then
      echo "ERROR: Could not read expected SHA-512 checksum from ${sumfile}." >&2
      return 1
   fi

   actual=$(_compute_sha512 "$file") || return 1
   [[ -n "$actual" && "$actual" == "$expected" ]]
}

_fetch_url() {
   local url="$1"
   local dest="$2"
   local connect_timeout="${BASELIBS_CONNECT_TIMEOUT:-15}"
   local max_time="${BASELIBS_DOWNLOAD_TIMEOUT:-300}"

   if command -v curl >/dev/null 2>&1; then
      curl --fail --silent --show-error --location \
           --retry 1 --retry-delay 2 \
           --connect-timeout "${connect_timeout}" \
           --max-time "${max_time}" \
           --output "$dest" "$url"
   elif command -v wget >/dev/null 2>&1; then
      wget --no-verbose --tries=2 --waitretry=2 \
           --dns-timeout="${connect_timeout}" \
           --connect-timeout="${connect_timeout}" \
           --read-timeout=60 \
           -O "$dest" "$url"
   else
      echo "ERROR: Neither curl nor wget found in PATH." >&2
      return 1
   fi
}

download_and_extract() {
   set -euo pipefail

   local package_name="$1"
   local tarball="$2"
   shift 2

   local maindir sumfile dest downloaded url mirror_base tmpfile tar_dir_name
   local candidate_urls=()

   maindir=$(dirname "$SCRIPTDIR")
   cd "$SCRIPTDIR"

   sumfile="${SCRIPTDIR}/${package_name}.sha512"
   if [[ ! -f "$sumfile" ]]; then
      echo "ERROR: Checksum file not found: ${sumfile}" >&2
      exit 1
   fi

   dest="${SCRIPTDIR}/${tarball}"
   downloaded=0

   # 1. Reuse existing local tarball only if checksum passes; delete if corrupted.
   if [[ -f "$dest" ]]; then
      if _verify_sha512 "$dest" "$sumfile"; then
         echo "Using existing verified ${tarball}"
         downloaded=1
      else
         echo "WARNING: Existing ${tarball} failed SHA-512 verification; removing and re-downloading." >&2
         rm -f "$dest"
      fi
   fi

   # 2. Check optional local cache directory.
   if [[ $downloaded -eq 0 && -n "${BASELIBS_CACHE_DIR:-}" && -f "${BASELIBS_CACHE_DIR}/${tarball}" ]]; then
      if _verify_sha512 "${BASELIBS_CACHE_DIR}/${tarball}" "$sumfile"; then
         echo "Using cached verified ${tarball} from ${BASELIBS_CACHE_DIR}"
         tmpfile=$(mktemp "${SCRIPTDIR}/.${tarball}.XXXXXX")
         _CURRENT_TMPFILE="$tmpfile"
         cp "${BASELIBS_CACHE_DIR}/${tarball}" "$tmpfile"
         mv -f "$tmpfile" "$dest"
         _CURRENT_TMPFILE=""
         downloaded=1
      else
         echo "WARNING: Cached ${BASELIBS_CACHE_DIR}/${tarball} failed SHA-512 verification; ignoring." >&2
      fi
   fi

   # 3. Build candidate URL list: custom mirror -> upstream URLs -> default mirrors.
   if [[ $downloaded -eq 0 ]]; then
      if [[ -n "${BASELIBS_MIRROR_URL:-}" ]]; then
         candidate_urls+=("${BASELIBS_MIRROR_URL%/}/${tarball}")
      fi

      for url in "$@"; do
         candidate_urls+=("$url")
      done

      for mirror_base in "${DEFAULT_MIRROR_BASE_URLS[@]}"; do
         candidate_urls+=("${mirror_base%/}/${tarball}")
      done

      for url in "${candidate_urls[@]}"; do
         tmpfile=$(mktemp "${SCRIPTDIR}/.${tarball}.XXXXXX")
         _CURRENT_TMPFILE="$tmpfile"
         echo "Fetching ${tarball} from ${url} ..."
         if _fetch_url "$url" "$tmpfile"; then
            if _verify_sha512 "$tmpfile" "$sumfile"; then
               mv -f "$tmpfile" "$dest"
               _CURRENT_TMPFILE=""
               downloaded=1
               break
            else
               echo "WARNING: Checksum mismatch for ${tarball} downloaded from ${url}" >&2
               rm -f "$tmpfile"
               _CURRENT_TMPFILE=""
            fi
         else
            echo "WARNING: Failed to download ${tarball} from ${url}" >&2
            rm -f "$tmpfile"
            _CURRENT_TMPFILE=""
         fi
      done
   fi

   if [[ $downloaded -eq 0 ]]; then
      echo "ERROR: Failed to obtain a verified copy of ${tarball} from all sources." >&2
      exit 1
   fi

   # Final integrity check before extraction.
   if ! _verify_sha512 "$dest" "$sumfile"; then
      echo "ERROR: Checksum for ${tarball} bad!" >&2
      exit 1
   fi

   # Get the name of the directory the tar command will make.
   # Disable pipefail briefly because head -n 1 closes the pipe early (SIGPIPE).
   tar_dir_name=$(set +o pipefail; tar -tzf "$dest" | head -n 1 | cut -f1 -d"/")
   if [[ -z "$tar_dir_name" ]]; then
      echo "ERROR: Could not determine top-level directory in ${tarball}" >&2
      exit 1
   fi

   # Untar to maindir.
   if [[ ! -d "${maindir}/${tar_dir_name}" ]]; then
      tar -xf "$dest" -C "$maindir"
   fi

   # Link untarred source to the name Baselibs expects.
   if [[ ! -L "${maindir}/${package_name}" ]]; then
      if [[ ! -e "${maindir}/${package_name}" ]]; then
         (cd "$maindir" && ln -s "$tar_dir_name" "$package_name")
      else
         echo "ERROR: ${maindir}/${package_name} exists and is not a symlink." >&2
         exit 1
      fi
   fi
}
