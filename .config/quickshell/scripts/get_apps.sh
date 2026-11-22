#!/bin/bash
# Scrapes system desktop files and caches them as TSV: Name \t Icon \t ExecCommand \t SearchTags
CACHE_FILE="$HOME/.cache/quickshell_apps.tsv"

# Rebuild cache if it doesn't exist, OR if any application folder was modified more recently than the cache
if [ ! -f "$CACHE_FILE" ] ||
  [ /usr/share/applications -nt "$CACHE_FILE" ] 2>/dev/null ||
  [ /usr/local/share/applications -nt "$CACHE_FILE" ] 2>/dev/null ||
  [ "$HOME/.local/share/applications" -nt "$CACHE_FILE" ] 2>/dev/null; then

  TMP_FILE="${CACHE_FILE}.tmp"
  >"$TMP_FILE"

  for dir in /usr/share/applications /usr/local/share/applications "$HOME/.local/share/applications"; do
    [ -d "$dir" ] || continue
    find -L "$dir" -name "*.desktop" 2>/dev/null | while IFS= read -r file; do
      # Skip apps meant to be hidden
      if grep -qi "^NoDisplay=true" "$file"; then
        continue
      fi

      name=$(grep -m 1 "^Name=" "$file" | cut -d'=' -f2- | tr -d '\r')
      exec_raw=$(grep -m 1 "^Exec=" "$file" | cut -d'=' -f2- | tr -d '\r')
      exec_cmd=$(printf '%s' "$exec_raw" | sed 's/ %[a-zA-Z]//g')

      # Extract binary basename (e.g. "/usr/bin/rquickshare --flag" -> "rquickshare")
      exec_bin=$(printf '%s' "$exec_cmd" | awk '{print $1}' | tr -d '"'\''' | xargs basename 2>/dev/null | tr '[:upper:]' '[:lower:]')

      # Extract intelligent search tags (including Exec binary name so terminal commands match)
      keywords=$(grep -m 1 "^Keywords=" "$file" | cut -d'=' -f2- | tr ';' ' ' | tr '[:upper:]' '[:lower:]' | tr -d '\r')
      categories=$(grep -m 1 "^Categories=" "$file" | cut -d'=' -f2- | tr ';' ' ' | tr '[:upper:]' '[:lower:]' | tr -d '\r')
      generic=$(grep -m 1 "^GenericName=" "$file" | cut -d'=' -f2- | tr '[:upper:]' '[:lower:]' | tr -d '\r')

      search_tags="${exec_bin} ${keywords} ${categories} ${generic}"

      if [ -n "$name" ] && [ -n "$exec_cmd" ]; then
        icon=""
        match_str="${name,,} ${exec_bin}"
        if [[ $match_str == *"browser"* ]] || [[ $match_str == *"firefox"* ]] || [[ $match_str == *"chrome"* ]] || [[ $match_str == *"zen"* ]]; then
          icon=""
        elif [[ $match_str == *"spotify"* ]]; then
          icon=""
        elif [[ $match_str == *"discord"* ]] || [[ $match_str == *"telegram"* ]]; then
          icon=""
        elif [[ $match_str == *"steam"* ]] || [[ $match_str == *"game"* ]] || [[ $match_str == *"heroic"* ]]; then
          icon=""
        elif [[ $match_str == *"terminal"* ]] || [[ $match_str == *"kitty"* ]] || [[ $match_str == *"alacritty"* ]]; then
          icon=""
        elif [[ $match_str == *"mail"* ]]; then
          icon=""
        elif [[ $match_str == *"file"* ]] || [[ $match_str == *"dolphin"* ]] || [[ $match_str == *"thunar"* ]]; then
          icon=""
        elif [[ $match_str == *"code"* ]] || [[ $match_str == *"vim"* ]]; then
          icon=""
        fi

        printf '%s\t%s\t%s\t%s\n' "$name" "$icon" "$exec_cmd" "$search_tags" >>"$TMP_FILE"
      fi
    done
  done

  sort -u -t$'\t' -k1,1 "$TMP_FILE" -o "$CACHE_FILE"
  rm -f "$TMP_FILE"
fi

cat "$CACHE_FILE"
