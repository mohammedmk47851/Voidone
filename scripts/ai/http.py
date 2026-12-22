from __future__ import annotations

import json
import time
from typing import Any
from urllib.error import HTTPError, URLError
from urllib.parse import urlsplit
from urllib.request import HTTPRedirectHandler, Request, build_opener


USER_AGENT = "VoidOne-AI-Repair/1.0"
MAX_RESPONSE = 200_000
RETRYABLE_STATUS = frozenset({429, 500, 502, 503, 504})


class _SameOriginRedirectHandler(HTTPRedirectHandler):
    """Refuse redirects that would forward API credentials to another origin."""

    def redirect_request(self, req, fp, code, msg, headers, newurl):  # type: ignore[no-untyped-def]
        current = urlsplit(req.full_url)
        target = urlsplit(newurl)
        if target.scheme != current.scheme or target.netloc.lower() != current.netloc.lower():
            return None
        return super().redirect_request(req, fp, code, msg, headers, newurl)


_OPENER = build_opener(_SameOriginRedirectHandler())


def request_json(
    method: str,
    url: str,
    *,
    headers: dict[str, str] | None = None,
    payload: dict[str, Any] | None = None,
    timeout: int = 60,
    retries: int = 3,
) -> dict[str, Any]:
    """Perform a JSON HTTP request without exposing credentials in errors."""

    body = json.dumps(payload, ensure_ascii=False).encode("utf-8") if payload is not None else None
    request_headers = {"Accept": "application/json", "User-Agent": USER_AGENT}
    if body is not None:
        request_headers["Content-Type"] = "application/json"
    if headers:
        request_headers.update(headers)

    last_error = "unknown error"
    for attempt in range(max(1, retries)):
        request = Request(url, data=body, headers=request_headers, method=method)
        try:
            with _OPENER.open(request, timeout=timeout) as response:
                raw = response.read(MAX_RESPONSE + 1)
            if len(raw) > MAX_RESPONSE:
                raise RuntimeError(f"Response from {url} exceeds {MAX_RESPONSE} bytes.")
            try:
                data = json.loads(raw.decode("utf-8"))
            except (UnicodeDecodeError, json.JSONDecodeError) as exc:
                raise RuntimeError(f"{method} {url} returned invalid JSON.") from exc
            if not isinstance(data, dict):
                raise RuntimeError(f"{method} {url} returned a non-object JSON document.")
            return data
        except HTTPError as exc:
            last_error = f"HTTP {exc.code}"
            if exc.code in RETRYABLE_STATUS and attempt + 1 < retries:
                time.sleep(2**attempt)
                continue
            detail = exc.read(MAX_RESPONSE).decode("utf-8", "replace")[:2000]
            raise RuntimeError(f"{method} {url} failed with HTTP {exc.code}: {detail}") from exc
        except URLError as exc:
            last_error = str(exc.reason)
            if attempt + 1 < retries:
                time.sleep(2**attempt)
                continue
            raise RuntimeError(f"{method} {url} failed: {exc.reason}") from exc

    raise RuntimeError(f"{method} {url} failed after {retries} attempts: {last_error}")
