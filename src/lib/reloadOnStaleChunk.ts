/**
 * After a new deployment the old page files are gone. A tab opened before the
 * deployment still asks for them when the user clicks a menu link, the import
 * fails and the page stays blank until a manual reload. Vite reports that
 * failure as `vite:preloadError`; reload once so the tab picks up the new
 * files. The timestamp guard stops a reload loop if the files are really
 * unreachable (for example, the device is offline).
 */
const KEY = 'kiisc:stale-chunk-reload';
const MIN_GAP_MS = 10_000;

export function reloadOnStaleChunk(): void {
  window.addEventListener('vite:preloadError', (event) => {
    let last = 0;
    try {
      last = Number(sessionStorage.getItem(KEY) ?? 0);
    } catch {
      // Storage blocked: still reload once per page view.
    }
    if (Date.now() - last < MIN_GAP_MS) return; // let the page's error screen show
    try {
      sessionStorage.setItem(KEY, String(Date.now()));
    } catch {
      /* ignore */
    }
    event.preventDefault();
    window.location.reload();
  });
}
