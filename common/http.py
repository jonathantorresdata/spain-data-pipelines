"""HTTP download with retries and exponential backoff, shared by every pipeline.

Public data portals fail now and then (timeouts, 5xx). A failed download is retried a few
times with growing waits before the pipeline gives up with a clear error.
"""

import logging
import time
import urllib.error
import urllib.request

logger = logging.getLogger(__name__)

USER_AGENT = "spain-data-pipelines/1.0 (+https://github.com/jonathantorresdata/spain-data-pipelines)"


class FetchError(RuntimeError):
    """Raised when a source cannot be downloaded after all retries."""


def fetch_bytes(url: str, retries: int = 4, timeout: int = 120, backoff: float = 2.0) -> bytes:
    request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    for attempt in range(1, retries + 1):
        try:
            with urllib.request.urlopen(request, timeout=timeout) as response:
                return response.read()
        except (urllib.error.URLError, TimeoutError) as error:
            if attempt == retries:
                raise FetchError(f"{url} failed after {attempt} attempts: {error}") from error
            wait = backoff ** attempt
            logger.warning("Attempt %s for %s failed (%s); retrying in %.0f s", attempt, url, error, wait)
            time.sleep(wait)
    raise FetchError(url)
