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

mkdir -p "$HYPR_STATE_DIR"

get_bind_field() {
  local target="$1"
  local field="$2"
  local fallback="$3"
  if [ -f "$USER_CONFIG" ] && command -v jq >/dev/null 2>&1; then
    local has_key
    has_key=$(jq -r "(.keybinds.${target} != null) and (.keybinds.${target} != false)" "$USER_CONFIG" 2>/dev/null)
    if [ "$has_key" = "true" ]; then
      local val
      val=$(jq -r "if .keybinds.${target}.${field} != null then .keybinds.${target}.${field} else \"__MISSING__\" end" "$USER_CONFIG" 2>/dev/null)
      if [ "$val" != "__MISSING__" ]; then
        echo "$val"
        return
      fi
    fi
  fi
  echo "$fallback"
}

generate_hypr_binds() {
  local l_mods l_key m_mods m_key c_mods c_key u_mods u_key
  l_mods=$(get_bind_field "launcher" "mods" "SUPER")
  l_key=$(get_bind_field "launcher" "key" "SUPER_L")
  m_mods=$(get_bind_field "media" "mods" "")
  m_key=$(get_bind_field "media" "key" "F6")
  c_mods=$(get_bind_field "clock" "mods" "")
  c_key=$(get_bind_field "clock" "key" "F7")
  u_mods=$(get_bind_field "utility" "mods" "")
  u_key=$(get_bind_field "utility" "key" "F8")

  # 1. Generate legacy .conf binds (using bindrd / bindnd with descriptions)
  cat <<EOF >"$HYPR_BINDS_CONF"
# ==============================================================================
# XELIUSHELLS MANAGED KEYBINDS (Auto-generated in ~/.local/state/xeliushells/hypr)
# Add to hyprland.conf:
#   source = ~/.local/state/xeliushells/hypr/quickshell_binds.conf
# ==============================================================================
bindrd = $l_mods, $l_key, XeLiuShells:launcher, exec, qs ipc call dock toggleMenu
bindnd = $m_mods, $m_key, XeLiuShells:media, exec, qs ipc call media toggle
bindnd = $c_mods, $c_key, XeLiuShells:clock, exec, qs ipc call clock toggle
bindnd = $u_mods, $u_key, XeLiuShells:utility, exec, qs ipc call utility toggle
EOF

  # 2. Generate modern 0.57+ Lua binds
  python3 - "$l_mods" "$l_key" "$m_mods" "$m_key" "$c_mods" "$c_key" "$u_mods" "$u_key" "$HYPR_BINDS_LUA" <<'PYEOF'
import sys

l_mods, l_key = sys.argv[1].strip(), sys.argv[2].strip()
m_mods, m_key = sys.argv[3].strip(), sys.argv[4].strip()
c_mods, c_key = sys.argv[5].strip(), sys.argv[6].strip()
u_mods, u_key = sys.argv[7].strip(), sys.argv[8].strip()
out_path = sys.argv[9]

def format_lua_bind(mods, key, action, tag, is_release=False):
    k = key
    if k.upper() in ("SUPER_L", "SUPER_R"):
        k = "Super_L" if k.lower() == "super_l" else "Super_R"
        combo = k
    else:
        parts = [p.strip() for p in mods.replace("+", " ").split() if p.strip()]
        if parts:
            combo = " + ".join(parts) + " + " + k
        else:
            combo = k

    opts = []
    if is_release:
        opts.append("release = true")
    else:
        opts.append("non_consuming = true")
    opts.append(f'description = "XeLiuShells:{tag}"')
    opts_str = ", ".join(opts)

    return f'hl.bind("{combo}", hl.dsp.exec_cmd("qs ipc call {action}"), {{ {opts_str} }})'

l_line = format_lua_bind(l_mods, l_key, "dock toggleMenu", "launcher", is_release=True)
m_line = format_lua_bind(m_mods, m_key, "media toggle", "media")
c_line = format_lua_bind(c_mods, c_key, "clock toggle", "clock")
u_line = format_lua_bind(u_mods, u_key, "utility toggle", "utility")

lua_content = f"""-- ==============================================================================
-- XELIUSHELLS MANAGED KEYBINDS (Auto-generated in ~/.local/state/xeliushells/hypr)
-- Add to ~/.config/hypr/hyprland.lua:
--   dofile(os.getenv("HOME") .. "/.local/state/xeliushells/hypr/quickshell_binds.lua")
-- ==============================================================================
{l_line}
{m_line}
{c_line}
{u_line}
"""

with open(out_path, "w", encoding="utf-8") as f:
    f.write(lua_content)
PYEOF

  "$HYPR_HELPER" reload >/dev/null 2>&1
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

  python3 - "$USER_CONFIG" "$source_ok" "$source_hint" "$HYPR_HELPER" <<'PYEOF'
import json
import subprocess
import sys

config_path = sys.argv[1]
source_ok   = (sys.argv[2] == "true")
source_hint = sys.argv[3]
hypr_helper = sys.argv[4]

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

if [ "$1" = "--check" ]; then
  if [ ! -f "$HYPR_BINDS_CONF" ]; then
    generate_hypr_binds
  elif [ ! -f "$HYPR_BINDS_LUA" ]; then
    generate_hypr_binds
  fi
  check_status
else
  generate_hypr_binds
  check_status
fi
