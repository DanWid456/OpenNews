#!/usr/bin/env python3
"""Aktualisiert assets/rules.json aus öffentlichen PUR-Abo-/Cookie-Paywall-Listen.

Bestehende manuelle Verlagsregeln (`domainRules`), `hardPaywallDomains` und
kuratierte Schweizer/DACH-Domains bleiben immer erhalten. Die `version` wird
nur erhöht, wenn sich der Regelbestand tatsächlich geändert hat.
"""

from __future__ import annotations

import csv
import datetime as dt
import io
import json
import pathlib
import re
import sys
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
RULES_PATH = ROOT / "assets" / "rules.json"

DOMAIN_RE = re.compile(
    r"^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?)+$"
)

CSV_SOURCES = [
    "https://raw.githubusercontent.com/Trooja/cookie-paywall-discrepancies/main/cookie-paywalls.csv",
    "https://raw.githubusercontent.com/Trooja/cookie-paywall-discrepancies/main/double-paywalls.csv",
]

HOSTS_SOURCES = [
    "https://raw.githubusercontent.com/alexpado/free-cookieless/main/cookie-fees.txt",
    "https://raw.githubusercontent.com/alexpado/free-cookieless/main/click-fatigue.txt",
]

# Kuratierte Kernliste (bleibt auch dann erhalten, wenn externe Listen wechseln).
CURATED_PUR_DOMAINS = {
    "20min.ch",
    "aargauerzeitung.ch",
    "aarauer-nachrichten.ch",
    "autobild.de",
    "bazonline.ch",
    "bernerzeitung.ch",
    "bild.de",
    "blick.ch",
    "chip.de",
    "computerbild.de",
    "corriere.it",
    "derbund.ch",
    "derstandard.at",
    "derstandard.de",
    "diepresse.com",
    "elmundo.es",
    "elpais.com",
    "faz.net",
    "focus.de",
    "gmx.at",
    "gmx.ch",
    "gmx.net",
    "golem.de",
    "heise.de",
    "independent.co.uk",
    "insideparadeplatz.ch",
    "kicker.de",
    "kleinezeitung.at",
    "krone.at",
    "kurier.at",
    "lefigaro.fr",
    "lemonde.fr",
    "liberation.fr",
    "luzernerzeitung.ch",
    "mirror.co.uk",
    "nzz.ch",
    "pcwelt.de",
    "repubblica.it",
    "spiegel.de",
    "sport1.de",
    "standard.co.uk",
    "stern.de",
    "sueddeutsche.de",
    "t-online.de",
    "tagblatt.ch",
    "tagesanzeiger.ch",
    "tagesspiegel.de",
    "transfermarkt.ch",
    "transfermarkt.de",
    "web.de",
    "welt.de",
    "wetter.com",
    "zeit.de",
}

USER_AGENT = "OpenNews-RulesSync/1.0 (+https://github.com/DanWid456/OpenNews)"


def normalize_domain(raw: str) -> str | None:
    s = raw.strip().lower()
    if not s:
        return None
    if "://" in s:
        s = s.split("://", 1)[1]
    s = s.split("/", 1)[0].split("?", 1)[0].split("#", 1)[0].split(":", 1)[0]
    if s.startswith("www."):
        s = s[4:]
    s = s.strip(".")
    if not s or len(s) > 253 or not DOMAIN_RE.match(s):
        return None
    return s


def fetch_text(url: str) -> str | None:
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    try:
        with urllib.request.urlopen(req, timeout=25) as resp:
            if resp.status != 200:
                print(f"WARN: {url} -> HTTP {resp.status}", file=sys.stderr)
                return None
            return resp.read().decode("utf-8", errors="replace")
    except Exception as exc:
        print(f"WARN: {url} nicht erreichbar: {exc}", file=sys.stderr)
        return None


def parse_csv_domains(text: str) -> set[str]:
    out: set[str] = set()
    reader = csv.reader(io.StringIO(text))
    for i, row in enumerate(reader):
        if not row:
            continue
        cell = row[0].strip()
        if i == 0 and cell.lower() in {"websites", "website", "domain", "domains", "url"}:
            continue
        d = normalize_domain(cell)
        if d:
            out.add(d)
    return out


def parse_hosts_domains(text: str) -> set[str]:
    out: set[str] = set()
    for line in text.splitlines():
        line = line.split("#", 1)[0].strip()
        if not line:
            continue
        parts = line.split()
        candidate = parts[1] if len(parts) >= 2 and parts[0] in {"0.0.0.0", "127.0.0.1", "::1"} else parts[0]
        d = normalize_domain(candidate)
        if d:
            out.add(d)
    return out


def main() -> int:
    if not RULES_PATH.exists():
        print(f"FEHLER: {RULES_PATH} fehlt", file=sys.stderr)
        return 1

    current = json.loads(RULES_PATH.read_text(encoding="utf-8"))
    existing_pur = {
        d for raw in current.get("purDomains", []) if (d := normalize_domain(str(raw)))
    }
    hard_paywall = sorted(
        {
            d
            for raw in current.get("hardPaywallDomains", [])
            if (d := normalize_domain(str(raw)))
        }
    )
    domain_rules = current.get("domainRules", {})
    if not isinstance(domain_rules, dict):
        domain_rules = {}

    fetched: set[str] = set()
    ok_sources = 0

    for url in CSV_SOURCES:
        txt = fetch_text(url)
        if txt:
            domains = parse_csv_domains(txt)
            print(f"OK CSV {url}: {len(domains)} Domains")
            fetched.update(domains)
            ok_sources += 1

    for url in HOSTS_SOURCES:
        txt = fetch_text(url)
        if txt:
            domains = parse_hosts_domains(txt)
            print(f"OK HOSTS {url}: {len(domains)} Domains")
            fetched.update(domains)
            ok_sources += 1

    if ok_sources == 0:
        print("WARN: Keine externe Quelle erreichbar – rules.json bleibt unverändert.")
        return 0

    merged_pur = sorted(existing_pur | CURATED_PUR_DOMAINS | fetched)
    if len(merged_pur) < 30:
        print("FEHLER: Plausibilitätsprüfung fehlgeschlagen (< 30 Domains).", file=sys.stderr)
        return 1

    changed = (
        merged_pur != current.get("purDomains")
        or hard_paywall != current.get("hardPaywallDomains")
    )

    if not changed:
        print(f"Keine Änderungen ({len(merged_pur)} PUR-Domains, Version {current.get('version', 1)}).")
        return 0

    new_version = int(current.get("version", 1)) + 1
    updated = {
        "schemaVersion": int(current.get("schemaVersion", 1)),
        "version": new_version,
        "updated": dt.date.today().isoformat(),
        "purDomains": merged_pur,
        "hardPaywallDomains": hard_paywall,
        "domainRules": domain_rules,
    }
    RULES_PATH.write_text(
        json.dumps(updated, indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8",
    )
    print(
        f"Aktualisiert: Version {new_version} mit {len(merged_pur)} PUR-Domains, "
        f"{len(hard_paywall)} harten Paywall-Domains und {len(domain_rules)} Verlagsregeln."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
