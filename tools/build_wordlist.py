"""Build DailyTalk's offline seed list from published word lists.

Fetched 2026-12-19. Originals must stay outside the Git repository, by default at
D:/yangyj/yinyuxuexi/.cache/wordlist (override with --cache).

NGSL 1.2: https://www.newgeneralservicelist.com/s/NGSL_12_stats.csv
NGSL-Spoken 1.2: https://www.newgeneralservicelist.com/s/NGSL-Spoken_12_stats.csv
NGSL-GR 1.0: https://www.newgeneralservicelist.com/s/NGSL-GR_rank.csv
Copyright Browne & Culligan. CC BY-SA 4.0.
ECDICT: https://github.com/skywind3000/ECDICT/raw/refs/heads/master/ecdict.csv
Copyright Linwei. MIT.

Only selected ECDICT fields are emitted; the full CSV is never copied into the repo.
"""
import argparse
import csv
import json
import re
import subprocess
import urllib.request
from pathlib import Path

SOURCES = {
    "NGSL_12_stats.csv": ["https://www.newgeneralservicelist.com/s/NGSL_12_stats.csv"],
    "NGSL-Spoken_12_stats.csv": ["https://www.newgeneralservicelist.com/s/NGSL-Spoken_12_stats.csv"],
    "NGSL-GR_rank.csv": ["https://www.newgeneralservicelist.com/s/NGSL-GR_rank.csv",
                         "https://charliebrownecompany.squarespace.com/s/NGSL-GR_rank.csv"],
    "ecdict.csv": ["https://raw.githubusercontent.com/skywind3000/ECDICT/master/ecdict.csv",
                   "https://cdn.jsdelivr.net/gh/skywind3000/ECDICT@master/ecdict.csv",
                   "https://github.com/skywind3000/ECDICT/raw/refs/heads/master/ecdict.csv"],
}
WORD = re.compile(r"[a-z]+", re.ASCII)


def fetch(cache: Path, name: str) -> Path:
    target = cache / name
    if target.exists() and target.stat().st_size > 1000:
        return target
    errors = []
    for url in SOURCES[name]:
        try:
            request = urllib.request.Request(url, headers={"User-Agent": "DailyTalk-wordlist/1.0"})
            with urllib.request.urlopen(request, timeout=90) as source, target.open("wb") as output:
                while chunk := source.read(1024 * 1024):
                    output.write(chunk)
            print(f"downloaded {name}: {target.stat().st_size} bytes from {url}")
            return target
        except Exception as error:
            errors.append(f"{url}: {error}")
            target.unlink(missing_ok=True)
    if name == "ecdict.csv":
        checkout = cache / "ECDICT-source"
        try:
            if not checkout.exists():
                subprocess.run(["git", "clone", "--depth", "1", "--filter=blob:none",
                                "https://github.com/skywind3000/ECDICT.git", str(checkout)],
                               check=True)
            source = checkout / "ecdict.csv"
            if source.stat().st_size > 1_000_000:
                import shutil
                shutil.copyfile(source, target)
                print(f"copied {name}: {target.stat().st_size} bytes from ECDICT Git checkout")
                return target
        except Exception as error:
            errors.append(f"ECDICT Git checkout: {error}")
    raise RuntimeError(f"Cannot download {name}; no substitute data will be fabricated.\n" + "\n".join(errors))


def rows(path: Path):
    with path.open("r", encoding="utf-8-sig", newline="") as stream:
        yield from csv.DictReader(stream)


def clean_translation(value: str) -> str:
    parts = [part.strip() for part in re.split(r"\\n|\n|;|；", value or "")]
    parts = [part for part in parts if part and not part.startswith(("[网络]", "[網絡]"))]
    return "；".join(parts[:2])[:120]


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--cache", type=Path, default=Path(__file__).resolve().parents[2] / ".cache/wordlist")
    args = parser.parse_args()
    cache = args.cache.resolve()
    cache.mkdir(parents=True, exist_ok=True)
    paths = {name: fetch(cache, name) for name in SOURCES}
    core = [r["Lemma"].lower() for r in rows(paths["NGSL_12_stats.csv"])]
    spoken = {r["Lemma"].lower() for r in rows(paths["NGSL-Spoken_12_stats.csv"])}
    gr = [r["Word"].lower() for r in rows(paths["NGSL-GR_rank.csv"])]
    assert len(core) == 2809 and len(spoken) == 721 and len(gr) >= 5000, (
        len(core), len(spoken), len(gr))
    ordered = list(dict.fromkeys(word for word in core + gr if WORD.fullmatch(word)))
    wanted = set(ordered)
    dictionary = {}
    for record in rows(paths["ecdict.csv"]):
        word = (record.get("word") or "").lower()
        if word not in wanted or word in dictionary:
            continue
        translation = clean_translation(record.get("translation") or "")
        if not translation:
            continue
        dictionary[word] = {
            "phonetic": (record.get("phonetic") or "")[:80],
            "translation": translation,
            "pos": (record.get("pos") or "")[:40],
            "bnc": int(record.get("bnc") or 0),
            "frq": int(record.get("frq") or 0),
            "oxford": int(record.get("oxford") or 0),
            "collins": int(record.get("collins") or 0),
        }
    selected = [word for word in ordered if word in dictionary][:5000]
    if len(selected) < 4900:
        raise RuntimeError(f"Only {len(selected)} matched ECDICT entries; refusing an incomplete seed")
    output = []
    for index, word in enumerate(selected):
        output.append({"word": word, **dictionary[word], "rank": index + 1,
                       "band": index // 1000 + 1, "spoken": word in spoken})
    dest = Path(__file__).resolve().parents[1] / "entry/src/main/resources/rawfile/words.json"
    dest.write_text(json.dumps(output, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print(f"NGSL={len(core)} Spoken={len(spoken)} GR={len(gr)} ECDICT matched={len(dictionary)}")
    print(f"wrote {len(output)} words, {dest.stat().st_size} bytes, spoken flags={sum(w['spoken'] for w in output)}")
    if dest.stat().st_size > 2_000_000:
        raise RuntimeError("Generated words.json exceeds 2 MB")


if __name__ == "__main__":
    main()
