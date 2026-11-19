#!/usr/bin/env bash

# ~/dotfiles/quickshell/.config/quickshell/scripts/hypr.sh
# Centralized Hyprland wrapper for XeLiuShells.
# Automatically detects Hyprland 0.57+ (Lua) vs <0.57 (legacy hyprlang).

SUBCMD="$1"
if [ $# -gt 0 ]; then
  shift
fi

is_lua_hyprland() {
  local ver_json ver major rest minor
  ver_json=$(hyprctl version -j 2>/dev/null)
  if [ -z "$ver_json" ]; then
    return 1
  fi

  ver=$(jq -r '.version' <<<"$ver_json" 2>/dev/null)
  if [ "$ver" = "null" ]; then
    ver=""
  fi
  if [ -z "$ver" ]; then
    ver=$(jq -r '.tag' <<<"$ver_json" 2>/dev/null)
  fi

  ver="${ver#v}"
  major="${ver%%.*}"
  rest="${ver#*.}"
  minor="${rest%%.*}"

  if [[ "$major" =~ ^[0-9]+$ ]] && [[ "$minor" =~ ^[0-9]+$ ]]; then
    if [ "$major" -gt 0 ]; then
      return 0
    fi
    if [ "$major" -eq 0 ] && [ "$minor" -ge 57 ]; then
      return 0
    fi
  fi
  return 1
}

if [ "$SUBCMD" = "is-lua" ]; then
  if is_lua_hyprland; then
    echo "true"
    exit 0
  else
    echo "false"
    exit 1
  fi
fi

if [ "$SUBCMD" = "workspace" ]; then
  TARGET_WS="$1"
  if [ -z "$TARGET_WS" ]; then
    exit 1
  fi
  if is_lua_hyprland; then
    hyprctl dispatch "hl.dsp.focus({ workspace = \"${TARGET_WS}\" })"
  else
    hyprctl dispatch workspace "$TARGET_WS"
  fi
  exit $?
fi

if [ "$SUBCMD" = "exit" ]; then
  if is_lua_hyprland; then
    hyprctl dispatch "hl.dsp.exit()"
  else
    hyprctl dispatch exit
  fi
  exit $?
fi

if [ "$SUBCMD" = "dpms" ]; then
  ACTION="${1:-off}"
  if is_lua_hyprland; then
    hyprctl dispatch "hl.dsp.dpms({ action = \"${ACTION}\" })"
  else
    hyprctl dispatch dpms "$ACTION"
  fi
  exit $?
fi

if [ "$SUBCMD" = "exec" ]; then
  CMD_STR="$1"
  if [ -z "$CMD_STR" ]; then
    exit 1
  fi
  if is_lua_hyprland; then
    hyprctl dispatch "hl.dsp.exec_cmd([[${CMD_STR}]])"
  else
    hyprctl dispatch exec "$CMD_STR"
  fi
  exit $?
fi

if [ "$SUBCMD" = "set-colors" ]; then
  ACTIVE_HEX="${1#\#}"
  INACTIVE_HEX="${2#\#}"
  SHADOW_HEX="${3#\#}"
  SYNC_GLASS="${4:-false}"
  BLUR_SIZE="${5:-2}"
  BLUR_PASSES="${6:-5}"

  if [ -z "$ACTIVE_HEX" ]; then
    exit 1
  fi
  if [ -z "$INACTIVE_HEX" ]; then
    exit 1
  fi
  if [ -z "$SHADOW_HEX" ]; then
    SHADOW_HEX="$ACTIVE_HEX"
  fi

  if is_lua_hyprland; then
    if [ "$SYNC_GLASS" = "true" ]; then
      hyprctl eval "hl.config({ general = { col = { active_border = \"rgba(${ACTIVE_HEX}ee)\", inactive_border = \"rgba(${INACTIVE_HEX}ee)\" } }, decoration = { inactive_opacity = 0.4, shadow = { color = \"rgba(${SHADOW_HEX}ee)\" }, blur = { enabled = true, size = ${BLUR_SIZE}, passes = ${BLUR_PASSES} } } })"
    else
      hyprctl eval "hl.config({ general = { col = { active_border = \"rgba(${ACTIVE_HEX}ee)\", inactive_border = \"rgba(${INACTIVE_HEX}ee)\" } }, decoration = { shadow = { color = \"rgba(${SHADOW_HEX}ee)\" } } })"
    fi
  else
    if [ "$SYNC_GLASS" = "true" ]; then
      hyprctl --batch "keyword general:col.active_border rgba(${ACTIVE_HEX}ee); keyword general:col.inactive_border rgba(${INACTIVE_HEX}ee); keyword decoration:shadow:color rgba(${SHADOW_HEX}ee); keyword decoration:inactive_opacity 0.4; keyword decoration:blur:size ${BLUR_SIZE}; keyword decoration:blur:passes ${BLUR_PASSES}"
    else
      hyprctl --batch "keyword general:col.active_border rgba(${ACTIVE_HEX}ee); keyword general:col.inactive_border rgba(${INACTIVE_HEX}ee); keyword decoration:shadow:color rgba(${SHADOW_HEX}ee)"
    fi
  fi
  exit $?
fi

if [ "$SUBCMD" = "reload" ]; then
  hyprctl reload
  exit $?
fi

if [ "$SUBCMD" = "clients-json" ]; then
  hyprctl clients -j
  exit $?
fi

if [ "$SUBCMD" = "binds-json" ]; then
  hyprctl binds -j
  exit $?
fi

echo "Usage: hypr.sh {is-lua|workspace|exit|dpms|exec|set-colors|reload|clients-json|binds-json}" >&2
exit 1
