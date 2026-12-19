"""Probe resource entry URLs directly, without environment proxy settings.

HTTP reachability here is only a desktop network check. It cannot prove that a
page works in the phone's browser or that every lesson on the site loads.
"""

import json
import ssl
import urllib.error
import urllib.request
from datetime import date
from pathlib import Path


RESOURCE_FILE = Path(__file__).parents[1] / "entry/src/main/resources/rawfile/resources.json"


def probe(url: str) -> tuple[str, str]:
    opener = urllib.request.build_opener(
        urllib.request.ProxyHandler({}), urllib.request.HTTPSHandler(context=ssl.create_default_context())
    )
    request = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 DailyTalk-link-check/0.1"})
    try:
        with opener.open(request, timeout=15) as response:
            code = response.status
            final_url = response.geturl()
            if 200 <= code < 400:
                return "verified", f"本机直连 HTTP {code}；最终地址 {final_url}。未进行真机浏览器验证。"
            return "blocked", f"本机直连 HTTP {code}；未进行真机浏览器验证。"
    except urllib.error.HTTPError as error:
        status = "untested" if error.code in (403, 429, 503) else "blocked"
        return status, f"本机直连 HTTP {error.code}；可能有人机校验或访问限制。未进行真机浏览器验证。"
    except Exception as error:
        return "blocked", f"本机直连失败：{type(error).__name__}: {error}。未进行真机浏览器验证。"


def main() -> None:
    resources = json.loads(RESOURCE_FILE.read_text(encoding="utf-8"))
    results = {url: probe(url) for url in dict.fromkeys(item["url"] for item in resources)}
    for item in resources:
        status, detail = results[item["url"]]
        item["reachability"] = status
        item["verifiedAt"] = date.today().isoformat()
        item["note"] = item["note"].rstrip() + " " + detail
    RESOURCE_FILE.write_text(json.dumps(resources, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    for url, (status, detail) in results.items():
        print(f"{status}\t{url}\t{detail}")


if __name__ == "__main__":
    main()
