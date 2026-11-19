#!/usr/bin/env bash
# ~/.config/quickshell/scripts/get_holidays.sh
# Simple, Privacy-First Universal Holiday Fetcher for Quickshell

YEAR="${1:-$(date +%Y)}"

python3 - "$YEAR" <<'PYEOF'
import sys
import os
import re
import time
import json
import urllib.request
from datetime import date, datetime, timedelta

target_year = int(sys.argv[1]) if len(sys.argv) > 1 and sys.argv[1].strip() else date.today().year
current_year = date.today().year

# Only serve holidays for the near-term window (1 year back up to 2 years ahead).
# Scrolling further in the calendar returns an empty set immediately without network calls.
if target_year < (current_year - 1) or target_year > (current_year + 2):
    print('{"dates":[],"names":{}}')
    sys.exit(0)

xdg_config = os.environ.get("XDG_CONFIG_HOME") or os.path.expanduser("~/.config")
xdg_state = os.environ.get("XDG_STATE_HOME") or os.path.expanduser("~/.local/state")

cache_dir = os.path.join(xdg_state, "xeliushells", "holidays")
os.makedirs(cache_dir, exist_ok=True)

config_path = os.path.join(xdg_config, "xeliushells", "config.json")
if not os.path.exists(config_path):
    config_path = os.path.expanduser("~/.config/quickshell/config.json")

user_cfg = {}
if os.path.exists(config_path):
    try:
        with open(config_path, "r", encoding="utf-8") as cf:
            user_cfg = json.load(cf)
    except Exception as exc:
        sys.stderr.write(f"config load failed: {exc}\n")

# -------------------------------------------------------------------------
# 1. Privacy-First Country Detection (Config -> System Timezone -> Locale)
# -------------------------------------------------------------------------
def detect_country_code():
    # Tier 1: Explicit user preference in config.json
    cfg_country = (
        user_cfg.get("localization", {}).get("countryCode")
        or user_cfg.get("countryCode")
        or "AUTO"
    ).strip().upper()

    if cfg_country in {"OFF", "NONE", "FALSE"}:
        return "OFF"
    if len(cfg_country) == 2 and cfg_country.isalpha():
        return cfg_country

    # Tier 2: Offline Linux System Timezone (/etc/localtime -> /usr/share/zoneinfo/zone1970.tab)
    try:
        real_tz = os.path.realpath("/etc/localtime")
        if "zoneinfo/" in real_tz:
            tz_name = real_tz.split("zoneinfo/", 1)[1]
            for zone_tab in ["/usr/share/zoneinfo/zone1970.tab", "/usr/share/zoneinfo/zone.tab"]:
                if os.path.exists(zone_tab):
                    with open(zone_tab, "r", encoding="utf-8", errors="ignore") as zf:
                        for line in zf:
                            if line.startswith("#") or not line.strip():
                                continue
                            parts = line.strip().split("\t")
                            if len(parts) >= 3 and parts[2] == tz_name:
                                code = parts[0].split(",")[0].strip().upper()
                                if len(code) == 2 and code.isalpha():
                                    return code
    except Exception as exc:
        sys.stderr.write(f"timezone detect failed: {exc}\n")

    # Tier 3: System Locale ($LC_TIME / $LC_ALL / $LANG)
    for env_var in ["LC_TIME", "LC_ALL", "LANG"]:
        val = os.environ.get(env_var, "")
        m = re.search(r"_([A-Z]{2})", val)
        if m:
            return m.group(1)

    return "US"

country = detect_country_code()
if country == "OFF":
    print('{"dates":[],"names":{}}')
    sys.exit(0)

# -------------------------------------------------------------------------
# 2. Fast Per-Year Cache Check (7-day TTL, validates YYYY-MM-DD keys)
# -------------------------------------------------------------------------
year_cache_file = os.path.join(cache_dir, f"holidays_{country}_{target_year}.json")
if os.path.exists(year_cache_file):
    try:
        age_days = (time.time() - os.path.getmtime(year_cache_file)) / 86400.0
        if age_days < 7 and os.path.getsize(year_cache_file) > 50:
            with open(year_cache_file, "r", encoding="utf-8") as yf:
                cached_text = yf.read().strip()
            cached_obj = json.loads(cached_text)
            cached_dates = cached_obj.get("dates", [])
            if cached_dates and all(re.match(r"^\d{4}-\d{2}-\d{2}$", d) for d in cached_dates):
                print(cached_text)
                sys.exit(0)
    except Exception as exc:
        sys.stderr.write(f"cache read failed: {exc}\n")

# -------------------------------------------------------------------------
# 3. Nager.Date Public Holidays API
# -------------------------------------------------------------------------
def fetch_nager_holidays(year_val, country_code):
    fetched = {}
    try:
        req = urllib.request.Request(
            f"https://date.nager.at/api/v3/PublicHolidays/{year_val}/{country_code}",
            headers={"User-Agent": "Quickshell-Calendar/2.0"}
        )
        with urllib.request.urlopen(req, timeout=2.5) as resp:
            if resp.status == 200:
                nager_data = json.loads(resp.read().decode("utf-8"))
                for item in nager_data:
                    d = item.get("date")
                    name = item.get("name") or item.get("localName")
                    if d and name:
                        fetched[d] = name
    except Exception as exc:
        sys.stderr.write(f"nager fetch failed: {exc}\n")
    return fetched

# -------------------------------------------------------------------------
# 4. Google Calendar Public Holiday Feed (.ics)
# -------------------------------------------------------------------------
GOOGLE_FEED_MAP = {
    "BD": "bd", "US": "usa", "GB": "uk", "CA": "canadian", "AU": "australian",
    "IN": "indian", "PK": "pk", "DE": "german", "FR": "french", "JP": "japanese",
    "CN": "china", "KR": "south_korea", "BR": "brazilian", "IT": "italian",
    "ES": "spain", "NL": "dutch", "SE": "swedish", "NO": "norwegian", "DK": "danish",
    "FI": "finnish", "PL": "polish", "RU": "russian", "TR": "turkish", "SA": "saudiarabian",
    "AE": "ae", "MY": "malaysia", "ID": "indonesian", "SG": "singapore", "PH": "philippines",
    "NZ": "new_zealand", "MX": "mexican", "AR": "argentina", "ZA": "sa", "NG": "ng", "EG": "eg"
}

def fetch_and_parse_google_ics(year_val, country_code):
    slug = GOOGLE_FEED_MAP.get(country_code, country_code.lower())
    ics_cache = os.path.join(cache_dir, f"google_ics_{country_code}.ics")
    urls = [
        f"https://calendar.google.com/calendar/ical/en.{slug}.official%23holiday%40group.v.calendar.google.com/public/basic.ics",
        f"https://calendar.google.com/calendar/ical/en.{slug}%23holiday%40group.v.calendar.google.com/public/basic.ics",
    ]

    need_download = True
    if os.path.exists(ics_cache):
        age_hours = (time.time() - os.path.getmtime(ics_cache)) / 3600.0
        if age_hours < 24 and os.path.getsize(ics_cache) > 200:
            need_download = False

    if need_download:
        downloaded_ics = ""
        for u in urls:
            try:
                req = urllib.request.Request(u, headers={"User-Agent": "Mozilla/5.0"})
                with urllib.request.urlopen(req, timeout=3.0) as resp:
                    if resp.status == 200:
                        body = resp.read().decode("utf-8", errors="ignore")
                        if "BEGIN:VEVENT" in body:
                            downloaded_ics = body
                            break
            except Exception as exc:
                sys.stderr.write(f"google ics fetch failed ({u}): {exc}\n")

        if downloaded_ics.strip():
            try:
                with open(ics_cache, "w", encoding="utf-8") as f:
                    f.write(downloaded_ics)
            except Exception as exc:
                sys.stderr.write(f"google ics cache write failed: {exc}\n")

    if not os.path.exists(ics_cache):
        return {}

    parsed = {}
    with open(ics_cache, "r", encoding="utf-8", errors="ignore") as f:
        raw_lines = f.read().splitlines()

    lines = []
    for line in raw_lines:
        if line.startswith((" ", "\t")) and lines:
            lines[-1] += line[1:]
        else:
            lines.append(line.strip())

    in_event = False
    dt_start = None
    dt_end = None
    summary = None

    for line in lines:
        if line == "BEGIN:VEVENT":
            in_event = True
            dt_start = None
            dt_end = None
            summary = None
        elif line == "END:VEVENT":
            if in_event and dt_start and summary:
                try:
                    s_date = datetime.strptime(dt_start[:8], "%Y%m%d").date()
                    e_date = datetime.strptime(dt_end[:8], "%Y%m%d").date() if dt_end else (s_date + timedelta(days=1))
                    cur = s_date
                    while cur < e_date:
                        if cur.year == year_val:
                            parsed[cur.isoformat()] = summary
                        cur += timedelta(days=1)
                except Exception as exc:
                    sys.stderr.write(f"google ics event parse failed: {exc}\n")
            in_event = False
        elif in_event:
            if line.startswith("DTSTART"):
                dt_start = line.split(":", 1)[-1].strip()
            elif line.startswith("DTEND"):
                dt_end = line.split(":", 1)[-1].strip()
            elif line.startswith("SUMMARY"):
                summary = line.split(":", 1)[-1].strip().replace("\\,", ",")

    return parsed

holidays = fetch_nager_holidays(target_year, country)
google_holidays = fetch_and_parse_google_ics(target_year, country)
for d_str, title in google_holidays.items():
    holidays.setdefault(d_str, title)

output_json = json.dumps({
    "country": country,
    "year": target_year,
    "dates": sorted(list(holidays.keys())),
    "names": holidays
})

# Only write to disk cache if holidays were actually fetched so offline failures are retried
if holidays:
    try:
        with open(year_cache_file, "w", encoding="utf-8") as yf:
            yf.write(output_json)
    except Exception as exc:
        sys.stderr.write(f"cache write failed: {exc}\n")

print(output_json)
PYEOF
