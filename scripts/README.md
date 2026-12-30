# Non-Git Tarball Download Scripts

These scripts download, verify, extract, and symlink the ESMA-Baselibs dependencies that are not tracked as Git submodules. All shared download, retry, failover, and SHA-512 verification logic lives in `download_common.bash`.

## Mirror Order

When a tarball is not already present and verified in `scripts/`, each wrapper tries sources in this order:

1. Local cache directory (if `BASELIBS_CACHE_DIR` is set)
2. Custom mirror URL (if `BASELIBS_MIRROR_URL` is set)
3. Upstream URL(s) defined in `download_<pkg>.bash`
4. GitHub Releases mirror: `https://github.com/GEOS-ESM/ESMA-Baselibs-tarballs/releases/download/tarballs/`
5. GMAO FTP mirror: `https://gmao.gsfc.nasa.gov/media/gmaoftp/gmao_SIteam/`

Every candidate download is written to a temporary file and verified against `<pkg>.sha512` before replacing any file in `scripts/`. Corrupted local tarballs are removed and re-downloaded automatically.

## Environment Variables

| Variable | Description |
|---|---|
| `BASELIBS_CACHE_DIR` | Optional local directory to check for pre-downloaded tarballs before using the network. |
| `BASELIBS_MIRROR_URL` | Optional base URL prepended ahead of upstream URLs (e.g., an internal mirror or S3 bucket). |
| `BASELIBS_CONNECT_TIMEOUT` | Connection timeout in seconds (default: `15`). |
| `BASELIBS_DOWNLOAD_TIMEOUT` | Maximum transfer time per URL in seconds for `curl` (default: `300`). |

## Updating a Library Version

When bumping any of these packages (`cdo`, `fftw`, `gsl`, `hdfeos`, `hdfeos5`, `SDPToolkit`):

1. Update `tarball` and `upstream_urls` in `download_<pkg>.bash`.
   - **CDO note:** `code.mpimet.mpg.de/attachments/download/<ID>/` includes a numeric `<ID>` that changes with every release, so be sure to update that ID along with the filename.
2. Regenerate `<pkg>.sha512` (run from `scripts/`):
   ```bash
   shasum -a 512 <tarball> > <pkg>.sha512   # macOS (or sha512sum <tarball> > <pkg>.sha512 on Linux)
   ```
3. Upload the new tarball to the GitHub Releases mirror (keep old tarballs attached so older tags keep working):
   ```bash
   gh release upload tarballs <tarball> -R GEOS-ESM/ESMA-Baselibs-tarballs
   ```
4. Upload the new tarball to GMAO FTP (`gmao_SIteam`).
