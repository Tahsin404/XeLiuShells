#!/usr/bin/env bash
# ~/dotfiles/quickshell/.config/quickshell/scripts/manage_keybinds.sh
# Compiles keybinds from ~/.config/xeliushells/config.json into
# both quickshell_binds.conf and quickshell_binds.lua without touching user files.

XDG_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
XDG_STATE="${XDG_STATE_HOME:-$HOME/.local/state}"

USER_CONFIG="$XDG_CONFIG/xeliushells/config.json"
HYPR_STATE_DIR="$XDG_STATE/xeliushells/hypr"
HYPR_BINDS_CONF="$HYPR_STATE_DIR/quickshell_binds.conf"
HYPR_BINDS_LUA="$HYPR_STATE_DIR/quickshell_binds.lua"
HYPR_USER_DIR="$XDG_CONFIG/hypr"
HYPR_HELPER="$HOME/.config/quickshell/scripts/hypr.sh"

INCLUDE_CLIPBOARD="true"
if [ "$1" = "--no-clipboard" ] || [ "$2" = "--no-clipboard" ]; then
  INCLUDE_CLIPBOARD="false"
fi

mkdir -p "$HYPR_STATE_DIR"

generate_hypr_binds() {
  local tmp_conf tmp_lua changed
  tmp_conf=$(mktemp)
  tmp_lua=$(mktemp)
  changed="false"

  python3 - "$USER_CONFIG" "$INCLUDE_CLIPBOARD" "$tmp_conf" "$tmp_lua" <<'PYEOF'
import json
import os
import sys

config_path  = sys.argv[1]
include_clip = (sys.argv[2] == "true")
conf_out     = sys.argv[3]
lua_out      = sys.argv[4]

# Missing file (fresh install) -> defaults. Unreadable or partial file -> abort,
# leaving the existing generated binds untouched.
cfg = {}
if os.path.exists(config_path):
    try:
        with open(config_path, "r", encoding="utf-8") as f:
            cfg = json.load(f).get("keybinds", {}) or {}
    except Exception:
        sys.exit(1)

# Data-driven action table (ready for a future shared registry)
actions = [
    {"id": "launcher", "mods": "SUPER", "key": "SUPER_L", "ipc": "dock toggleMenu", "mode": "release"},
    {"id": "media",    "mods": "",      "key": "F6",      "ipc": "media toggle",    "mode": "non_consuming"},
    {"id": "clock",    "mods": "",      "key": "F7",      "ipc": "clock toggle",    "mode": "non_consuming"},
    {"id": "utility",  "mods": "",      "key": "F8",      "ipc": "utility toggle",  "mode": "non_consuming"},
]
if include_clip:
    actions.append({"id": "clipboard", "mods": "SUPER", "key": "V", "ipc": "dock toggleClipboard", "mode": "consuming"})

def resolve_bind(spec):
    entry = cfg.get(spec["id"])
    if isinstance(entry, dict):
        mods = spec["mods"] if entry.get("mods") is None else str(entry.get("mods"))
        key = spec["key"] if entry.get("key") is None else str(entry.get("key"))
    else:
        mods, key = spec["mods"], spec["key"]
    return mods.strip(), key.strip()

def format_conf_bind(mods, key, spec):
    flag = {"release": "bindrd", "non_consuming": "bindnd", "consuming": "bindd"}[spec["mode"]]
    return f'{flag} = {mods}, {key}, XeLiuShells:{spec["id"]}, exec, qs ipc call {spec["ipc"]}'

def format_lua_bind(mods, key, spec):
    k = key
    if k.upper() in ("SUPER_L", "SUPER_R"):
        k = "Super_L" if k.lower() == "super_l" else "Super_R"
        combo = k
    else:
        parts = [p.strip() for p in mods.replace("+", " ").split() if p.strip()]
        combo = (" + ".join(parts) + " + " + k) if parts else k

    opts = []
    if spec["mode"] == "release":
        opts.append("release = true")
    elif spec["mode"] == "non_consuming":
        opts.append("non_consuming = true")
    opts.append(f'description = "XeLiuShells:{spec["id"]}"')
    return f'hl.bind("{combo}", hl.dsp.exec_cmd("qs ipc call {spec["ipc"]}"), {{ {", ".join(opts)} }})'

conf_lines = []
lua_lines = []
for spec in actions:
    mods, key = resolve_bind(spec)
    conf_lines.append(format_conf_bind(mods, key, spec))
    lua_lines.append(format_lua_bind(mods, key, spec))

conf_content = """# ==============================================================================
# XELIUSHELLS MANAGED KEYBINDS (Auto-generated in ~/.local/state/xeliushells/hypr)
# Add to hyprland.conf:
#   source = ~/.local/state/xeliushells/hypr/quickshell_binds.conf
# ==============================================================================
""" + "\n".join(conf_lines) + "\n"

lua_content = """-- ==============================================================================
-- XELIUSHELLS MANAGED KEYBINDS (Auto-generated in ~/.local/state/xeliushells/hypr)
-- Add to ~/.config/hypr/hyprland.lua:
--   dofile(os.getenv("HOME") .. "/.local/state/xeliushells/hypr/quickshell_binds.lua")
-- ==============================================================================
""" + "\n".join(lua_lines) + "\n"

with open(conf_out, "w", encoding="utf-8") as f:
    f.write(conf_content)
with open(lua_out, "w", encoding="utf-8") as f:
    f.write(lua_content)
PYEOF

  # Never replace real files with empty or failed output
  if [ $? -ne 0 ] || [ ! -s "$tmp_conf" ] || [ ! -s "$tmp_lua" ]; then
    rm -f "$tmp_conf" "$tmp_lua"
    return 1
  fi

  if [ ! -f "$HYPR_BINDS_CONF" ] || ! cmp -s "$tmp_conf" "$HYPR_BINDS_CONF"; then
    chmod 644 "$tmp_conf"
    mv -f "$tmp_conf" "$HYPR_BINDS_CONF"
    changed="true"
  else
    rm -f "$tmp_conf"
  fi

  if [ ! -f "$HYPR_BINDS_LUA" ] || ! cmp -s "$tmp_lua" "$HYPR_BINDS_LUA"; then
    chmod 644 "$tmp_lua"
    mv -f "$tmp_lua" "$HYPR_BINDS_LUA"
    changed="true"
  else
    rm -f "$tmp_lua"
  fi

  if [ "$changed" = "true" ]; then
    "$HYPR_HELPER" reload >/dev/null 2>&1
  fi
}

check_status() {
  local is_lua="false"
  if "$HYPR_HELPER" is-lua >/dev/null 2>&1; then
    is_lua="true"
  fi

  local source_ok="false"
  local source_hint="Add to hyprland.conf: source = ~/.local/state/xeliushells/hypr/quickshell_binds.conf"

  if [ "$is_lua" = "true" ]; then
    source_hint="Add to hyprland.lua: dofile(os.getenv(\"HOME\") .. \"/.local/state/xeliushells/hypr/quickshell_binds.lua\")"
    if [ -d "$HYPR_USER_DIR" ]; then
      if grep -Rqs --include="*.lua" "xeliushells/hypr/quickshell_binds.lua" "$HYPR_USER_DIR" 2>/dev/null; then
        source_ok="true"
      fi
    fi
  else
    if [ -d "$HYPR_USER_DIR" ]; then
      if grep -Rqs "xeliushells/hypr/quickshell_binds.conf" "$HYPR_USER_DIR" 2>/dev/null; then
        source_ok="true"
      fi
    fi
  fi

  python3 - "$USER_CONFIG" "$source_ok" "$source_hint" "$HYPR_HELPER" "$INCLUDE_CLIPBOARD" <<'PYEOF'
import json
import subprocess
import sys

config_path = sys.argv[1]
source_ok   = (sys.argv[2] == "true")
source_hint = sys.argv[3]
hypr_helper = sys.argv[4]
include_clip = (sys.argv[5] == "true")

MOD_BITS = {
    "SHIFT": 1, "CAPS": 2, "CTRL": 4, "CONTROL": 4,
    "ALT": 8, "MOD2": 16, "MOD3": 32,
    "SUPER": 64, "WIN": 64, "LOGO": 64, "MOD4": 64, "MOD5": 128,
}

def mods_to_mask(mods_str):
    mask = 0
    for token in (mods_str or "").upper().replace("+", " ").split():
        mask = mask + MOD_BITS.get(token, 0)
    return mask

try:
    with open(config_path, "r", encoding="utf-8") as f:
        cfg = json.load(f).get("keybinds", {})
except Exception:
    cfg = {}

defaults = {
    "launcher": {"mods": "SUPER", "key": "SUPER_L", "display": "WIN"},
    "media":    {"mods": "",      "key": "F6",      "display": "F6"},
    "clock":    {"mods": "",      "key": "F7",      "display": "F7"},
    "utility":  {"mods": "",      "key": "F8",      "display": "F8"},
}
if include_clip:
    defaults["clipboard"] = {"mods": "SUPER", "key": "V", "display": "WIN + V"}

conflicts = []
try:
    raw = subprocess.check_output([hypr_helper, "binds-json"], stderr=subprocess.DEVNULL).decode("utf-8")
    active_binds = json.loads(raw)
except Exception:
    active_binds = []

for action, d in defaults.items():
    entry = cfg.get(action, d)
    mods_str = entry.get("mods", d["mods"])
    key_str = (entry.get("key", d["key"]) or "").upper()
    disp_str = entry.get("display", d["display"])
    target_mask = mods_to_mask(mods_str)

    for b in active_binds:
        if b.get("submap", "") != "":
            continue
        b_key = (b.get("key") or "").upper()
        b_mask = int(b.get("modmask") or 0)
        b_desc = b.get("description", "")
        b_arg = (b.get("arg") or "").strip()

        # Skip our own managed binds tagged with XeLiuShells:<action>
        if b_desc.startswith("XeLiuShells:"):
            continue

        key_match = (b_key == key_str)
        mask_match = (b_mask == target_mask) or (key_str in ("SUPER_L", "SUPER_R") and b_mask in (0, 64))

        if key_match and mask_match:
            if "qs ipc call" not in b_arg and "quickshell" not in b_arg:
                dispatcher = b.get("dispatcher", "")
                conflicts.append(f"{disp_str} conflicts with '{dispatcher} {b_arg}'".strip())

print(json.dumps({
    "sourceConfigured": source_ok,
    "sourceHint": source_hint,
    "conflicts": conflicts
}))
PYEOF
}

generate_hypr_binds
check_status
