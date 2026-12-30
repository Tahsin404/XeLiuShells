// ~/.config/quickshell/core/Backend.qml
pragma Singleton
import QtQuick
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import "../core"

Item {
    id: backendEngine
    signal candidateWallpapersFound(var files)
    signal candidateFontsFound(var fonts, string mode)
    signal appsReloaded
    signal clipboardHistoryLoaded(var entries, string status)
    // --- 1. CENTRALIZED COMMAND RUNNER ---
    Process {
        id: globalCmd
    }

    function run(commandStr) {
        globalCmd.command = ["bash", "-c", commandStr];
        globalCmd.running = true;
    }

    readonly property var defaultAudioSink: Pipewire.defaultAudioSink
    readonly property var defaultAudioSource: Pipewire.defaultAudioSource

    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource]
    }

    function syncSinkState() {
        let sink = backendEngine.defaultAudioSink;
        if (sink && sink.ready && sink.audio) {
            let vol = sink.audio.volume;
            if (vol !== undefined && !isNaN(vol)) {
                GlobalState.currentVolume = Math.max(0.0, Math.min(1.0, vol));
            }
            GlobalState.volumeMuted = !!sink.audio.muted;
        }
    }

    function syncSourceState() {
        let src = backendEngine.defaultAudioSource;
        if (src && src.ready && src.audio) {
            GlobalState.micMuted = !!src.audio.muted;
        }
    }

    Connections {
        target: Pipewire
        function onDefaultAudioSinkChanged() {
            backendEngine.syncSinkState();
        }

        function onDefaultAudioSourceChanged() {
            backendEngine.syncSourceState();
        }
    }

    Connections {
        target: backendEngine.defaultAudioSink
        function onReadyChanged() {
            backendEngine.syncSinkState();
        }
    }

    Connections {
        target: (backendEngine.defaultAudioSink && backendEngine.defaultAudioSink.audio) ? backendEngine.defaultAudioSink.audio : null
        function onVolumeChanged() {
            backendEngine.syncSinkState();
        }
        function onMutedChanged() {
            backendEngine.syncSinkState();
        }
    }

    Connections {
        target: backendEngine.defaultAudioSource
        function onReadyChanged() {
            backendEngine.syncSourceState();
        }
    }

    Connections {
        target: (backendEngine.defaultAudioSource && backendEngine.defaultAudioSource.audio) ? backendEngine.defaultAudioSource.audio : null
        function onMutedChanged() {
            backendEngine.syncSourceState();
        }
    }

    readonly property var laptopBattery: {
        if (UPower.devices && UPower.devices.values) {
            let devs = UPower.devices.values;
            for (let i = 0; i < devs.length; i++) {
                let d = devs[i];
                if (d && d !== UPower.displayDevice && d.isPresent && d.isLaptopBattery) {
                    return d;
                }
            }
        }

        if (UPower.displayDevice && UPower.displayDevice.isPresent && UPower.displayDevice.isLaptopBattery) {
            return UPower.displayDevice;
        }
        return null;
    }

    function syncBatteryState() {
        let bat = backendEngine.laptopBattery;
        if (!bat) {
            GlobalState.isLaptop = false;
            return;
        }
        GlobalState.isLaptop = true;
        let pct = bat.percentage;
        if (pct !== undefined && !isNaN(pct)) {
            GlobalState.batteryLevel = Math.max(0.0, Math.min(1.0, pct));
        }
    }

    onLaptopBatteryChanged: syncBatteryState()

    Connections {
        target: backendEngine.laptopBattery
        function onPercentageChanged() {
            backendEngine.syncBatteryState();
        }
    }

    Connections {
        target: UPower.displayDevice
        function onIsLaptopBatteryChanged() {
            backendEngine.syncBatteryState();
        }
    }

    // --- 3. CLOCK TICKER & CALENDAR HOLIDAY ENGINE ---
    Process {
        id: fetchHolidaysProcess
        stdout: StdioCollector {
            onStreamFinished: {
                let out = text.trim();
                if (out.length > 0) {
                    try {
                        let parsed = JSON.parse(out);
                        GlobalState.eventDates = parsed.dates || [];
                        GlobalState.eventNames = parsed.names || ({});
                        GlobalState.apiStatus = "Holidays: " + GlobalState.eventDates.length + " loaded";
                    } catch (e) {
                        GlobalState.apiStatus = "Holidays: Parse Error";
                    }
                }
            }
        }
    }

    function fetchEvents(year) {
        let cc = (Config.localization.countryCode || "AUTO").trim().toUpperCase();
        if (cc === "OFF" || cc === "NONE" || cc === "FALSE") {
            GlobalState.eventDates = [];
            GlobalState.eventNames = ({});
            GlobalState.apiStatus = "Holidays: Off";
            return;
        }

        GlobalState.apiStatus = "Holidays: Loading...";
        let allowIp = Config.localization.allowIpLookup ? "true" : "false";
        fetchHolidaysProcess.command = ["bash", "-c", "$HOME/.config/quickshell/scripts/get_holidays.sh \"$1\" \"$2\" \"$3\"", "--", String(year), cc, allowIp];
        fetchHolidaysProcess.running = true;
    }

    function updateClockStrings() {
        var d = new Date();
        var timeFmt = (Config.ui.clockFormat && Config.ui.clockFormat.trim() !== "") ? Config.ui.clockFormat : "h:mm AP";
        var dateFmt = (Config.ui.dateFormat && Config.ui.dateFormat.trim() !== "") ? Config.ui.dateFormat : "ddd, d MMM";

        GlobalState.timeString = Qt.formatTime(d, timeFmt);
        GlobalState.dayString = Qt.formatDate(d, dateFmt);
        GlobalState.upperDayString = GlobalState.dayString.toUpperCase();
        GlobalState.todayKey = Qt.formatDate(d, "yyyy-MM-dd");

        var m = d.getMonth();
        var y = d.getFullYear();
        if (m !== GlobalState.currentMonth || y !== GlobalState.currentYear) {
            GlobalState.currentMonth = m;
            GlobalState.currentYear = y;
            backendEngine.fetchEvents(y);
        }
    }

    // Instantly refresh clock or holidays when config.json is edited on disk
    Connections {
        target: Config.ui
        function onClockFormatChanged() {
            backendEngine.updateClockStrings();
        }
        function onDateFormatChanged() {
            backendEngine.updateClockStrings();
        }
    }

    Connections {
        target: Config.localization
        function onCountryCodeChanged() {
            if (GlobalState.currentYear > 0)
                backendEngine.fetchEvents(GlobalState.currentYear);
        }
        function onAllowIpLookupChanged() {
            if (GlobalState.currentYear > 0)
                backendEngine.fetchEvents(GlobalState.currentYear);
        }
    }
    Timer {
        id: syncThemeTogglesTimer
        interval: 150
        repeat: false
        onTriggered: {
            let polarityStr = GlobalState.darkTheme ? "true" : "false";
            backendEngine.run("$HOME/.config/quickshell/scripts/set_theme.sh --sync-only " + polarityStr);
        }
    }

    Connections {
        target: Config.sync
        function onSyncKittyChanged() {
            syncThemeTogglesTimer.restart();
        }
        function onSyncHyprlandChanged() {
            syncThemeTogglesTimer.restart();
        }
        function onSyncGlassEffectsChanged() {
            syncThemeTogglesTimer.restart();
        }
        function onSyncNeovimChanged() {
            syncThemeTogglesTimer.restart();
        }
        function onSyncGtkChanged() {
            syncThemeTogglesTimer.restart();
        }
    }
    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: backendEngine.updateClockStrings()
    }

    function refreshUtilityStates() {
        if (!btSync.running)
            btSync.running = true;
        if (!dndSync.running)
            dndSync.running = true;
    }

    function init() {
        refreshUtilityStates();
        syncSinkState();
        syncSourceState();
        syncBatteryState();
    }

    // Checks true Bluetooth state
    Process {
        id: btSync
        command: ["bash", "-c", "bluetoothctl show | grep -q 'Powered: yes' && echo 'true' || echo 'false'"]
        stdout: SplitParser {
            onRead: data => GlobalState.btOn = (data.trim() === 'true')
        }
    }

    // Checks true Dunst state
    Process {
        id: dndSync
        command: ["bash", "-c", "dunstctl is-paused"]
        stdout: SplitParser {
            onRead: data => GlobalState.dndOn = (data.trim() === 'true')
        }
    }

    // --- 4. DMENU / APP LAUNCHER & WALLPAPER ENGINE ---

    // Reads your click history to dynamically sort recommended apps
    Process {
        id: historyReader
        command: ["bash", "-c", "mkdir -p \"$HOME/.local/state/xeliushells\"; " + "if [ ! -f \"$HOME/.local/state/xeliushells/app_history.log\" ] && [ -f \"$HOME/.cache/quickshell_history.log\" ]; then " + "  mv \"$HOME/.cache/quickshell_history.log\" \"$HOME/.local/state/xeliushells/app_history.log\"; " + "fi; " + "if [ -f \"$HOME/.local/state/xeliushells/app_history.log\" ]; then " + "  sort \"$HOME/.local/state/xeliushells/app_history.log\" | uniq -c; " + "fi"]
        stdout: StdioCollector {
            onStreamFinished: {
                let counts = {};
                let lines = text.trim().split("\n");
                for (let i = 0; i < lines.length; i++) {
                    let match = lines[i].trim().match(/^(\d+)\s+(.+)$/);
                    if (match) {
                        counts[match[2]] = parseInt(match[1]);
                    }
                }
                GlobalState.historyCounts = counts;
            }
        }
    }

    // Replace fetchAppsProcess in Backend.qml with:
    Process {
        id: fetchAppsProcess
        command: ["bash", "-c", "$HOME/.config/quickshell/scripts/get_apps.sh"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!GlobalState.allAppsModel)
                    return;

                let out = text.trim();
                let lines = out === "" ? [] : out.split("\n");
                let newItems = [];

                for (let i = 0; i < lines.length; i++) {
                    let parts = lines[i].trim().split("\t");
                    if (parts.length >= 3) {
                        newItems.push({
                            "name": parts[0],
                            "icon": parts[1],
                            "execCmd": parts[2],
                            "searchTags": parts[3] || ""
                        });
                    }
                }

                let isSame = (GlobalState.allAppsModel.count === newItems.length);
                if (isSame) {
                    for (let i = 0; i < newItems.length; i++) {
                        let cur = GlobalState.allAppsModel.get(i);
                        if (cur.name !== newItems[i].name || cur.execCmd !== newItems[i].execCmd || cur.searchTags !== newItems[i].searchTags) {
                            isSame = false;
                            break;
                        }
                    }
                }

                if (!isSame) {
                    GlobalState.allAppsModel.clear();
                    for (let i = 0; i < newItems.length; i++) {
                        GlobalState.allAppsModel.append(newItems[i]);
                    }
                    backendEngine.appsReloaded();
                }
            }
        }
    }

    function refreshApps() {
        if (GlobalState.allAppsModel && !fetchAppsProcess.running) {
            fetchAppsProcess.running = true;
        }
    }

    // Scans wallpapers, caches 640x400 thumbnails, and only updates the model if files changed
    Process {
        id: fetchWallpapersProcess
        command: ["bash", "-c", "WALL_DIR=\"$1\"; " + "WALL_DIR=\"${WALL_DIR/#~/$HOME}\"; " + "if [ ! -d \"$WALL_DIR\" ]; then WALL_DIR=\"$HOME/.config/quickshell/assets/wallpapers\"; fi; " + "THUMB_DIR=\"$HOME/.cache/xeliushells/thumbs\"; " + "mkdir -p \"$WALL_DIR\" \"$THUMB_DIR\"; " + "find -L \"$WALL_DIR\" -maxdepth 1 -type f \\( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \\) 2>/dev/null | sort -V | while IFS= read -r img; do " + "  fname=$(basename \"$img\"); " + "  thumb=\"$THUMB_DIR/${fname}.jpg\"; " + "  if [ ! -f \"$thumb\" ] || [ \"$img\" -nt \"$thumb\" ]; then " + "    magick \"$img\" -thumbnail 640x400^ -gravity center -extent 640x400 -quality 90 \"$thumb\" 2>/dev/null || cp \"$img\" \"$thumb\"; " + "  fi; " + "  printf '%s\\t%s\\n' \"$img\" \"$thumb\"; " + "done", "--", (Config.paths && Config.paths.wallpaperDir) ? Config.paths.wallpaperDir : "~/.config/quickshell/assets/wallpapers"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!GlobalState.wallpapersModel)
                    return;

                let out = text.trim();
                let lines = out === "" ? [] : out.split("\n");
                let newItems = [];

                for (let i = 0; i < lines.length; i++) {
                    let line = lines[i].trim();
                    if (line === "")
                        continue;
                    let parts = line.split("\t");
                    let path = parts[0];
                    let thumb = parts[1] || path;
                    let filename = path.split("/").pop();
                    let baseName = filename.replace(/\.[^/.]+$/, "");
                    newItems.push({
                        "name": "Theme " + baseName,
                        "path": path,
                        "fileUrl": "file://" + thumb
                    });
                }

                let isSame = (GlobalState.wallpapersModel.count === newItems.length);
                if (isSame) {
                    for (let i = 0; i < newItems.length; i++) {
                        if (GlobalState.wallpapersModel.get(i).path !== newItems[i].path) {
                            isSame = false;
                            break;
                        }
                    }
                }

                if (!isSame) {
                    GlobalState.wallpapersModel.clear();
                    for (let i = 0; i < newItems.length; i++) {
                        GlobalState.wallpapersModel.append(newItems[i]);
                    }
                }
            }
        }
    }
    // Copies a user-specified image into assets/wallpapers/ and pre-builds its 640x400 thumbnail
    Process {
        id: installWallpaperProcess
        stdout: StdioCollector {
            onStreamFinished: {
                let out = text.trim();
                if (out.includes("INSTALLED_OK")) {
                    backendEngine.reloadWallpapers(false);
                    GlobalState.isWallpaperMode = true;
                }
            }
        }
    }

    // Live-scans a directory (defaults to ~/Downloads) for candidate wallpaper images during '> install wallpaper'
    Process {
        id: candidateWallpapersProcess
        stdout: StdioCollector {
            onStreamFinished: {
                let out = text.trim();
                let list = out === "" ? [] : out.split("\n");
                backendEngine.candidateWallpapersFound(list);
            }
        }
    }

    // Live-scans ~/.config/quickshell/assets/fonts for bundled .ttf/.otf files
    Process {
        id: candidateFontsProcess
        property string activeQuery: ""
        stdout: StdioCollector {
            onStreamFinished: {
                let out = text.trim();
                let allFiles = out === "" ? [] : out.split("\n");
                let q = candidateFontsProcess.activeQuery.toLowerCase();
                let matched = [];
                for (let i = 0; i < allFiles.length; i++) {
                    let f = allFiles[i].trim();
                    if (f !== "" && (q === "" || f.toLowerCase().includes(q))) {
                        matched.push(f);
                    }
                }
                backendEngine.candidateFontsFound(matched, "asset");
            }
        }
    }

    Process {
        id: clipboardListProc
        command: ["bash", "-c", "if [ -n \"$(pgrep -f '[w]l-paste.*cliphist' 2>/dev/null)\" ]; then echo '__WATCHER__:1'; else echo '__WATCHER__:0'; fi; if ! command -v cliphist >/dev/null 2>&1; then echo '__CLIPHIST_MISSING__'; exit 0; fi; out=$(cliphist list 2>/dev/null); if [ -z \"$out\" ]; then echo '__CLIPHIST_EMPTY__'; else printf '%s\\n' \"$out\" | head -n 100; fi"]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.split("\n");
                if (lines.length > 0 && lines[0].trim().startsWith("__WATCHER__:")) {
                    GlobalState.clipboardWatcherActive = (lines[0].trim() === "__WATCHER__:1") || clipWatchTextProc.running || clipWatchImageProc.running;
                    lines.shift();
                }
                let body = lines.join("\n").trim();
                if (body === "__CLIPHIST_MISSING__") {
                    backendEngine.clipboardHistoryLoaded([], "missing");
                    return;
                }
                if (body === "" || body === "__CLIPHIST_EMPTY__") {
                    backendEngine.clipboardHistoryLoaded([], "empty");
                    return;
                }

                let items = [];
                for (let i = 0; i < lines.length; i++) {
                    let line = lines[i];
                    let tabIdx = line.indexOf("\t");
                    if (tabIdx <= 0)
                        continue;
                    let idStr = line.substring(0, tabIdx).trim();
                    if (!/^\d+$/.test(idStr))
                        continue;
                    let preview = line.substring(tabIdx + 1).replace(/\r/g, "");
                    let trimmedPreview = preview.trim();
                    let isBinary = /^\[\[\s*binary data\b/i.test(trimmedPreview);
                    let display = "";
                    if (isBinary) {
                        let meta = trimmedPreview.replace(/^\[\[\s*binary data\s*/i, "").replace(/\s*\]\]$/, "").trim();
                        display = meta !== "" ? ("Image / Binary (" + meta + ")") : "Image / Binary";
                    } else {
                        display = trimmedPreview.replace(/\s+/g, " ");
                        if (display.length > 120) {
                            display = display.substring(0, 119) + "…";
                        }
                    }
                    items.push({
                        id: idStr,
                        preview: display,
                        isBinary: isBinary
                    });
                }

                backendEngine.clipboardHistoryLoaded(items, items.length > 0 ? "ok" : "empty");
            }
        }
    }

    Process {
        id: clipboardCopyProc
    }

    function fetchClipboardHistory() {
        if (!GlobalState.enableClipboardMode)
            return;
        if (!clipboardListProc.running) {
            clipboardListProc.running = true;
        }
    }

    function copyClipboardEntry(entryId) {
        if (!GlobalState.enableClipboardMode)
            return;
        let idStr = String(entryId || "").trim();
        if (!/^\d+$/.test(idStr))
            return;
        // SECURITY: pass only the validated numeric ID as positional $1, never clipboard text
        clipboardCopyProc.command = ["bash", "-c", "cliphist decode \"$1\" | wl-copy >/dev/null 2>&1", "--", idStr];
        clipboardCopyProc.running = true;
    }

    // [OPTIONAL: Clipboard Provisioning] Managed opt-in cliphist watchers
    property bool clipWatcherRecheckDone: false

    Process {
        id: clipWatchTextProc
        command: ["wl-paste", "--type", "text", "--watch", "cliphist", "store"]
    }

    Process {
        id: clipWatchImageProc
        command: ["wl-paste", "--type", "image", "--watch", "cliphist", "store"]
    }

    Timer {
        id: clipWatcherRecheckTimer
        interval: 1500
        repeat: false
        onTriggered: {
            backendEngine.clipWatcherRecheckDone = true;
            backendEngine.syncClipboardWatchers();
        }
    }

    Process {
        id: clipWatcherCheckProc
        command: ["bash", "-c", "if ! command -v cliphist >/dev/null 2>&1 || ! command -v wl-paste >/dev/null 2>&1; then echo 'MISSING'; exit 0; fi; procs=$(pgrep -ax wl-paste 2>/dev/null | grep cliphist); if [ -z \"$procs\" ]; then echo 'OK 0 0'; exit 0; fi; if printf '%s\\n' \"$procs\" | grep -qEv -- '(--type|[[:space:]]-t)([[:space:]]+|=)'; then echo 'OK 1 1'; exit 0; fi; t=$(printf '%s\\n' \"$procs\" | grep -Eq -- '(--type|[[:space:]]-t)([[:space:]]+|=)text(/|[[:space:]]|$)' && echo 1 || echo 0); i=$(printf '%s\\n' \"$procs\" | grep -Eq -- '(--type|[[:space:]]-t)([[:space:]]+|=)image(/|[[:space:]]|$)' && echo 1 || echo 0); echo \"OK $t $i\""]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!GlobalState.enableClipboardMode || !GlobalState.enableClipboardProvisioning || !Config.system || !Config.system.clipboardRecording)
                    return;
                let parts = text.trim().split(" ");
                if (parts.length !== 3 || parts[0] !== "OK") {
                    GlobalState.clipboardWatcherActive = false;
                    return;
                }
                let textRunning = (parts[1] === "1");
                let imageRunning = (parts[2] === "1");
                let sawExternal = false;

                if (!textRunning && !clipWatchTextProc.running) {
                    clipWatchTextProc.running = true;
                    textRunning = true;
                } else if (textRunning && !clipWatchTextProc.running) {
                    sawExternal = true;
                }

                if (!imageRunning && !clipWatchImageProc.running) {
                    clipWatchImageProc.running = true;
                    imageRunning = true;
                } else if (imageRunning && !clipWatchImageProc.running) {
                    sawExternal = true;
                }

                GlobalState.clipboardWatcherActive = (textRunning || imageRunning);

                // Guard against live-reload teardown race where old watchers are still exiting
                if (sawExternal && !backendEngine.clipWatcherRecheckDone) {
                    clipWatcherRecheckTimer.restart();
                }

                if (GlobalState.isClipboardMode) {
                    backendEngine.fetchClipboardHistory();
                }
            }
        }
    }

    function syncClipboardWatchers() {
        if (!GlobalState.enableClipboardMode || !GlobalState.enableClipboardProvisioning || !Config.ready || !Config.system)
            return;
        if (Config.system.clipboardRecording) {
            if (!clipWatcherCheckProc.running) {
                clipWatcherCheckProc.running = true;
            }
        } else {
            clipWatcherRecheckTimer.stop();
            clipWatchTextProc.running = false;
            clipWatchImageProc.running = false;
            GlobalState.clipboardWatcherActive = false;
        }
    }

    function enableClipboardRecording() {
        if (!GlobalState.enableClipboardMode || !GlobalState.enableClipboardProvisioning || !Config.system)
            return;
        clipWatcherRecheckDone = false;
        Config.system.clipboardRecording = true;
        Config.save();
        syncClipboardWatchers();
    }

    Connections {
        target: Config
        function onReadyChanged() {
            if (Config.ready) {
                backendEngine.syncClipboardWatchers();
            }
        }
    }

    Connections {
        target: Config.system
        function onClipboardRecordingChanged() {
            backendEngine.clipWatcherRecheckDone = false;
            backendEngine.syncClipboardWatchers();
        }
    }

    Process {
        id: appLauncherProcess
    }

    Process {
        id: themeRunnerProcess
        stdout: StdioCollector {
            onStreamFinished: {
                let out = text.trim();
                if (out.length > 0) {
                    try {
                        let data = JSON.parse(out);
                        if (data.isDark !== undefined) {
                            GlobalState.darkTheme = data.isDark;
                        }
                        Theme.updateFromData(data, GlobalState.darkTheme);
                    } catch (e) {
                        console.log("Theme JSON parse error:", e);
                    }
                }
            }
        }
    }

    Process {
        id: loadSavedThemeProcess
        command: ["bash", "-c", "if [ -f \"$1\" ]; then cat \"$1\"; elif [ -f \"$HOME/.cache/quickshell_theme.json\" ]; then cat \"$HOME/.cache/quickshell_theme.json\"; fi", "--", Config.themeStateDir + "/theme.json"]
        stdout: StdioCollector {
            onStreamFinished: {
                let out = text.trim();
                if (out.length > 0) {
                    try {
                        let data = JSON.parse(out);
                        if (data.isDark !== undefined) {
                            GlobalState.darkTheme = data.isDark;
                        }
                        Theme.updateFromData(data, GlobalState.darkTheme);
                        let polarityStr = GlobalState.darkTheme ? "true" : "false";
                        backendEngine.run("$HOME/.config/quickshell/scripts/set_theme.sh --sync-only " + polarityStr);
                    } catch (e) {}
                }
            }
        }
    }

    Process {
        id: clientCheckProcess
        property string targetName: ""
        property string targetExec: ""
        property string jsonBuffer: ""

        command: ["bash", "-c", "$HOME/.config/quickshell/scripts/hypr.sh clients-json"]
        stdout: SplitParser {
            onRead: data => {
                clientCheckProcess.jsonBuffer += data;
            }
        }

        onExited: {
            if (jsonBuffer.length > 0) {
                let foundWorkspace = -1;
                try {
                    let clients = JSON.parse(jsonBuffer);
                    let searchName = targetName.toLowerCase();
                    for (let i = 0; i < clients.length; i++) {
                        let c = clients[i];
                        let cClass = c.class.toLowerCase();
                        let cTitle = c.title.toLowerCase();
                        if (cClass.includes(searchName) || searchName.includes(cClass) || cTitle.includes(searchName)) {
                            foundWorkspace = c.workspace.id;
                            break;
                        }
                    }
                } catch (e) {}

                if (foundWorkspace !== -1) {
                    backendEngine.run("$HOME/.config/quickshell/scripts/hypr.sh workspace " + foundWorkspace);
                } else {
                    appLauncherProcess.command = ["bash", "-c", targetExec + " &"];
                    appLauncherProcess.running = true;
                }
                jsonBuffer = "";
                clientCheckProcess.running = false;
            }
        }
    }

    function initDmenu(allModel, filteredModel, wallModel) {
        GlobalState.allAppsModel = allModel;
        GlobalState.filteredAppsModel = filteredModel;
        GlobalState.wallpapersModel = wallModel;
        historyReader.running = true;
        fetchAppsProcess.running = true;
        fetchWallpapersProcess.running = true;
    }

    function getWallpaperDir() {
        return (Config.paths && Config.paths.wallpaperDir) ? Config.paths.wallpaperDir : "~/.config/quickshell/assets/wallpapers";
    }

    function reloadWallpapers(forcePaletteRebuild) {
        if (GlobalState.wallpapersModel && !fetchWallpapersProcess.running) {
            fetchWallpapersProcess.running = true;
        }
        if (forcePaletteRebuild !== false) {
            warmPaletteCache(true);
        }
        let polarityStr = GlobalState.darkTheme ? "true" : "false";
        backendEngine.run("$HOME/.config/quickshell/scripts/set_theme.sh --sync-only " + polarityStr);
    }
    function installWallpaper(rawPath) {
        let cleaned = rawPath.trim().replace(/^["']|["']$/g, "");
        if (cleaned === "")
            return;

        let wallDir = getWallpaperDir();

        installWallpaperProcess.command = ["bash", "-c", "SRC=\"$1\"; " + "WALL_DIR=\"$2\"; " + "SRC=\"${SRC/#~/$HOME}\"; " + "WALL_DIR=\"${WALL_DIR/#~/$HOME}\"; " + "THUMB_DIR=\"$HOME/.cache/xeliushells/thumbs\"; " + "mkdir -p \"$WALL_DIR\" \"$THUMB_DIR\"; " + "if [ -f \"$SRC\" ]; then " + "  fname=$(basename \"$SRC\"); " + "  dest=\"$WALL_DIR/$fname\"; " + "  cp -f \"$SRC\" \"$dest\" && " + "  thumb=\"$THUMB_DIR/${fname}.jpg\"; " + "  (magick \"$dest\" -thumbnail 640x400^ -gravity center -extent 640x400 -quality 90 \"$thumb\" 2>/dev/null || cp \"$dest\" \"$thumb\") && " + "  (\"$HOME/.config/quickshell/scripts/set_theme.sh\" --cache-one \"$dest\" >/dev/null 2>&1 || true) && " + "  (command -v notify-send >/dev/null 2>&1 && notify-send 'XeLiuShells' \"Installed wallpaper: $fname\" || true); " + "  echo 'INSTALLED_OK'; " + "else " + "  (command -v notify-send >/dev/null 2>&1 && notify-send -u critical 'XeLiuShells' \"File not found: $SRC\" || true); " + "  echo 'ERR_NOT_FOUND'; " + "fi", "--", cleaned, wallDir];
        installWallpaperProcess.running = true;
    }

    function scanCandidateWallpapers(rawArg) {
        let cleaned = rawArg.trim().replace(/^["']|["']$/g, "");
        candidateWallpapersProcess.command = ["bash", "-c", "ARG=\"$1\"; " + "ARG=\"${ARG/#\\~/$HOME}\"; " + "if [ -z \"$ARG\" ]; then " + "  SEARCH_DIR=\"$HOME/Downloads\"; PREFIX=\"\"; " + "elif [ -d \"$ARG\" ]; then " + "  SEARCH_DIR=\"${ARG%/}\"; PREFIX=\"\"; " + "else " + "  SEARCH_DIR=$(dirname \"$ARG\"); PREFIX=$(basename \"$ARG\"); " + "fi; " + "if [ -d \"$SEARCH_DIR\" ]; then " + "  find \"$SEARCH_DIR\" -maxdepth 1 -type f \\( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \\) -printf '%T@\\t%p\\n' 2>/dev/null | sort -rn | cut -f2- | while IFS= read -r f; do " + "    b=$(basename \"$f\"); " + "    if [ -z \"$PREFIX\" ] || [[ \"${b,,}\" == *\"${PREFIX,,}\"* ]]; then " + "      echo \"${f/#$HOME/~}\"; " + "    fi; " + "  done | head -n 15; " + "fi", "--", cleaned];
        candidateWallpapersProcess.running = true;
    }
    function applyTheme(wallpaperPath) {
        themeRunnerProcess.command = ["bash", "-c", "$HOME/.config/quickshell/scripts/set_theme.sh '" + wallpaperPath + "'"];
        themeRunnerProcess.running = true;
    }

    function toggleThemePolarity() {
        GlobalState.darkTheme = !GlobalState.darkTheme;
        Theme.applyPolarity(GlobalState.darkTheme);
        let polarityStr = GlobalState.darkTheme ? "true" : "false";
        backendEngine.run("$HOME/.config/quickshell/scripts/set_theme.sh --sync-only " + polarityStr);
    }

    function resetSyncedThemes() {
        Config.sync.syncKitty = false;
        Config.sync.syncHyprland = false;
        Config.sync.syncGlassEffects = false;
        Config.sync.syncNeovim = false;
        Config.sync.syncGtk = false;
        Config.save();
        backendEngine.run("$HOME/.config/quickshell/scripts/set_theme.sh --reset-sync");
        backendEngine.run("command -v notify-send >/dev/null 2>&1 && notify-send 'XeLiuShells' 'All external theme syncs disabled and reset to clean stubs.'");
    }

    function openConfigInEditor() {
        let term = (Config.system && Config.system.terminalEmulator) ? Config.system.terminalEmulator : "kitty";
        let cfgPath = Config.configPath;
        backendEngine.run(term + " -e bash -c '${EDITOR:-nvim} \"" + cfgPath + "\"'");
    }

    function scanCandidateFonts(mode, query) {
        let q = (query || "").trim();
        if (mode === "system") {
            let families = Qt.fontFamilies();
            let qLower = q.toLowerCase();
            let matched = [];
            for (let i = 0; i < families.length; i++) {
                let fam = families[i];
                if (qLower === "" || fam.toLowerCase().includes(qLower)) {
                    matched.push(fam);
                    if (matched.length >= 40)
                        break;
                }
            }
            backendEngine.candidateFontsFound(matched, "system");
        } else {
            candidateFontsProcess.activeQuery = q;
            candidateFontsProcess.command = ["bash", "-c", "find \"$HOME/.config/quickshell/assets/fonts\" -maxdepth 1 -type f \\( -iname '*.ttf' -o -iname '*.otf' \\) -printf '%f\\n' 2>/dev/null | sort -V"];
            candidateFontsProcess.running = true;
        }
    }

    function applyAssetFont(fileName) {
        let target = (fileName || "").trim();
        if (target === "")
            return;
        Config.ui.fontFile = target;
        Config.ui.useSystemFont = false;
        if (Config.ui.systemFont !== undefined)
            Config.ui.systemFont = "";
        Config.save();
        backendEngine.run("command -v notify-send >/dev/null 2>&1 && notify-send 'XeLiuShells Font' 'Applied packaged font: " + target + "'");
    }

    function applySystemFont(fontFamily) {
        let target = (fontFamily || "").trim();
        if (target === "")
            return;
        let families = Qt.fontFamilies();
        let matched = "";
        for (let i = 0; i < families.length; i++) {
            if (families[i].toLowerCase() === target.toLowerCase()) {
                matched = families[i];
                break;
            }
        }
        if (matched === "") {
            for (let i = 0; i < families.length; i++) {
                if (families[i].toLowerCase().includes(target.toLowerCase())) {
                    matched = families[i];
                    break;
                }
            }
        }
        if (matched === "") {
            backendEngine.run("command -v notify-send >/dev/null 2>&1 && notify-send -u critical 'XeLiuShells Font' 'System font not found: " + target + "'");
            return;
        }
        Config.ui.systemFont = matched;
        Config.ui.useSystemFont = true;
        Config.save();
        backendEngine.run("command -v notify-send >/dev/null 2>&1 && notify-send 'XeLiuShells Font' 'Applied system font: " + matched + "'");
    }

    function smartLaunch(appName, execCmd) {
        backendEngine.run("mkdir -p ~/.local/state/xeliushells && echo '" + appName + "' >> ~/.local/state/xeliushells/app_history.log");
        let temp = GlobalState.historyCounts;
        temp[appName] = (temp[appName] || 0) + 1;
        GlobalState.historyCounts = temp;

        clientCheckProcess.targetName = appName;
        clientCheckProcess.targetExec = execCmd;
        clientCheckProcess.running = true;
    }

    // --- 5. MEDIA & AUDIO HARDWARE ENGINE ---

    // Initial system volume fetch using wpctl (Now handles [MUTED] tags safely!)
    Process {
        id: fetchVolumeProcess
        command: ["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"]
        stdout: StdioCollector {
            onStreamFinished: {
                var output = text.trim();
                var parts = output.split(':');
                if (parts.length > 1) {
                    var valStr = parts[1].trim().split(" ")[0]; // Safely strip [MUTED]
                    var val = parseFloat(valStr);
                    if (!isNaN(val)) {
                        GlobalState.currentVolume = Math.max(0.0, Math.min(1.0, val));
                    }
                    GlobalState.volumeMuted = output.includes("[MUTED]");
                }
            }
        }
    }

    // Single-shot background check for display backlights
    Process {
        id: fetchBrightnessProcess
        command: ["brightnessctl", "-m"]
        stdout: StdioCollector {
            onStreamFinished: {
                var output = text.trim();
                if (output.length > 0) {
                    var parts = output.split(',');
                    if (parts.length >= 4) {
                        GlobalState.hasBrightness = true;
                        var pct = parseFloat(parts[3].replace('%', ''));
                        if (!isNaN(pct)) {
                            GlobalState.currentBrightness = Math.max(0.0, Math.min(1.0, pct / 100.0));
                        }
                    }
                }
            }
        }
    }

    property real pendingVolume: -1.0

    function flushPendingVolume() {
        if (volSetProc.running || backendEngine.pendingVolume < 0.0)
            return;
        let clamped = Math.max(0.0, Math.min(1.0, backendEngine.pendingVolume));
        backendEngine.pendingVolume = -1.0;
        volSetProc.command = ["wpctl", "set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SINK@", clamped.toFixed(2)];
        volSetProc.running = true;
    }

    Process {
        id: volSetProc
        onExited: {
            if (backendEngine.pendingVolume >= 0.0 && !volWriteThrottle.running) {
                backendEngine.flushPendingVolume();
            }
        }
    }

    Timer {
        id: volWriteThrottle
        interval: 35
        repeat: false
        onTriggered: backendEngine.flushPendingVolume()
    }

    Process {
        id: brightnessSetProc
    }

    // --- 6. LIQUID GLASS ENGINE (Config.ui.glassMode: "off" | "runtime" | "external") ---
    readonly property var glassBackoffMs: [0, 1000, 2000, 4000, 8000, 16000, 30000, 60000, 120000, 300000]
    property int glassRetryIndex: 0
    property bool glassRunActive: false
    property bool glassRerunPending: false
    property bool glassAppliedByRuntime: false

    function currentGlassMode() {
        if (!Config.ui || !Config.ui.glassMode)
            return "off";
        let m = String(Config.ui.glassMode).trim().toLowerCase();
        return (m === "runtime" || m === "external") ? m : "off";
    }

    Process {
        id: glassProbeProc
        command: ["hyprctl", "eval", 'if hl.plugin and hl.plugin.hyprglass then return "PRESENT" else error("NO_PLUGIN") end']
        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0 && backendEngine.currentGlassMode() === "runtime") {
                backendEngine.glassAppliedByRuntime = true;
                glassEnableProc.running = true;
            } else {
                backendEngine.finishGlassRun(false);
            }
        }
    }

    Process {
        id: glassEnableProc
        command: ["hyprctl", "eval", 'hl.plugin.hyprglass.config({ layers = { enabled = true } })']
        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0 && backendEngine.currentGlassMode() === "runtime") {
                glassThresholdProc.running = true;
            } else {
                backendEngine.finishGlassRun(false);
            }
        }
    }

    Process {
        id: glassThresholdProc
        command: ["hyprctl", "eval", 'hl.plugin.hyprglass.config({ layers = { mask_threshold = 0.45 } })']
        onExited: (exitCode, exitStatus) => {
            backendEngine.finishGlassRun(exitCode === 0);
        }
    }

    Process {
        id: glassRestoreProc
        command: ["hyprctl", "reload"]
    }

    Timer {
        id: glassRetryTimer
        repeat: false
        onTriggered: backendEngine.requestGlassRun(false)
    }

    Timer {
        id: glassReloadDebounceTimer
        interval: 500
        repeat: false
        onTriggered: backendEngine.requestGlassRun(true)
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event && event.name === "configreloaded" && Config.ready && backendEngine.currentGlassMode() === "runtime") {
                glassReloadDebounceTimer.restart();
            }
        }
    }

    Connections {
        target: Config
        function onReadyChanged() {
            if (Config.ready) {
                backendEngine.syncLiquidGlass();
            }
        }
    }

    Connections {
        target: Config.ui
        function onGlassModeChanged() {
            backendEngine.syncLiquidGlass();
        }
    }

    function syncLiquidGlass() {
        if (!Config.ready || !Config.ui)
            return;
        let mode = currentGlassMode();
        if (mode === "runtime") {
            requestGlassRun(true);
        } else {
            glassRetryTimer.stop();
            glassReloadDebounceTimer.stop();
            glassRetryIndex = 0;
            glassRerunPending = false;
            Theme.glassActive = (mode === "external");
            if (glassAppliedByRuntime && !glassRunActive) {
                glassAppliedByRuntime = false;
                if (!glassRestoreProc.running) {
                    glassRestoreProc.running = true;
                }
            }
        }
    }

    function requestGlassRun(resetBackoff) {
        if (!Config.ready || currentGlassMode() !== "runtime") {
            return;
        }
        if (glassRunActive) {
            if (resetBackoff) {
                glassRetryTimer.stop();
                glassRerunPending = true;
            }
            return;
        }
        if (resetBackoff) {
            glassRetryTimer.stop();
            glassRetryIndex = 0;
        }
        if (glassRetryIndex >= glassBackoffMs.length) {
            return;
        }
        glassRunActive = true;
        glassRerunPending = false;
        glassProbeProc.running = true;
    }

    function finishGlassRun(success) {
        let attemptNum = glassRetryIndex + 1;
        glassRunActive = false;

        let mode = currentGlassMode();
        if (mode !== "runtime") {
            glassRerunPending = false;
            glassRetryTimer.stop();
            glassRetryIndex = 0;
            Theme.glassActive = (mode === "external");
            if (glassAppliedByRuntime) {
                glassAppliedByRuntime = false;
                if (!glassRestoreProc.running) {
                    glassRestoreProc.running = true;
                }
            }
            return;
        }

        if (glassRerunPending) {
            glassRerunPending = false;
            requestGlassRun(true);
            return;
        }

        Theme.glassActive = !!success;

        if (success) {
            glassRetryTimer.stop();
            glassRetryIndex = 0;
        } else {
            glassRetryIndex = attemptNum;
            if (glassRetryIndex < glassBackoffMs.length) {
                glassRetryTimer.interval = glassBackoffMs[glassRetryIndex];
                glassRetryTimer.restart();
            }
        }
    }

    // --- 7. PER-WALLPAPER PALETTE CACHE WARM-UP ---
    property bool paletteForceRerunPending: false

    Process {
        id: paletteWarmupProc
        onExited: (exitCode, exitStatus) => {
            if (backendEngine.paletteForceRerunPending) {
                backendEngine.paletteForceRerunPending = false;
                backendEngine.warmPaletteCache(true);
            }
        }
    }

    Timer {
        id: paletteWarmupTimer
        interval: 2000
        repeat: false
        onTriggered: backendEngine.warmPaletteCache(false)
    }

    function warmPaletteCache(force) {
        paletteWarmupTimer.stop();
        if (paletteWarmupProc.running) {
            if (force) {
                paletteForceRerunPending = true;
            }
            return;
        }
        paletteForceRerunPending = false;
        let scriptPath = Config.homeDir + "/.config/quickshell/scripts/set_theme.sh";
        let wallDir = getWallpaperDir();
        paletteWarmupProc.command = force ? ["bash", scriptPath, "--warm-cache", "--force", wallDir] : ["bash", scriptPath, "--warm-cache", wallDir];
        paletteWarmupProc.running = true;
    }

    // Initialize media & theme states on startup
    Component.onCompleted: {
        void (Config.ready);
        init();
        fetchBrightnessProcess.running = true;
        loadSavedThemeProcess.running = true;
        loadKeybinds();
        if (Config.ready) {
            syncClipboardWatchers();
            syncLiquidGlass();
        }
        paletteWarmupTimer.start();
    }

    // Abstracted setter functions for the UI Sliders to call
    function setVolume(pct) {
        let num = parseFloat(pct);
        if (isNaN(num))
            return;
        pendingVolume = Math.max(0.0, Math.min(1.0, num));
        if (!volWriteThrottle.running) {
            volWriteThrottle.start();
        }
    }

    function setBrightness(pctString) {
        brightnessSetProc.command = ["brightnessctl", "set", pctString];
        brightnessSetProc.running = true;
    }
    function syncVolume() {
        let sink = backendEngine.defaultAudioSink;
        if (sink && sink.ready && sink.audio) {
            syncSinkState();
        } else if (!fetchVolumeProcess.running) {
            fetchVolumeProcess.running = true;
        }
    }
    // --- KEYBINDS ENGINE (Driven by Config.keybinds) ---
    Process {
        id: keybindsProc
        stdout: StdioCollector {
            onStreamFinished: {
                let raw = text.trim();
                if (raw.length > 0) {
                    try {
                        let status = JSON.parse(raw);
                        GlobalState.keybindsSourceConfigured = (status.sourceConfigured !== false);
                        if (status.sourceHint) {
                            GlobalState.keybindsSourceHint = status.sourceHint;
                        }
                        GlobalState.keybindConflicts = status.conflicts || [];
                    } catch (e) {
                        console.warn("Keybinds status JSON parse error:", e);
                    }
                }
            }
        }
    }

    // Keeps GlobalState.isRecordingKeybind true for 250ms after key release
    // so delayed 'qs ipc call' processes spawned by bindn/bindr are ignored.
    Timer {
        id: recordingCooldownTimer
        interval: 250
        repeat: false
        onTriggered: GlobalState.isRecordingKeybind = false
    }

    function setKeybindRecording(active) {
        if (active) {
            recordingCooldownTimer.stop();
            GlobalState.isRecordingKeybind = true;
        } else {
            recordingCooldownTimer.restart();
        }
    }

    function syncKeybindsToHyprland() {
        let clipFlag = (GlobalState.enableClipboardMode && GlobalState.enableClipboardProvisioning) ? "" : " --no-clipboard";
        keybindsProc.command = ["bash", "-c", "$HOME/.config/quickshell/scripts/manage_keybinds.sh --apply" + clipFlag];
        keybindsProc.running = true;
    }

    function loadKeybinds() {
        let clipFlag = (GlobalState.enableClipboardMode && GlobalState.enableClipboardProvisioning) ? "" : " --no-clipboard";
        keybindsProc.command = ["bash", "-c", "$HOME/.config/quickshell/scripts/manage_keybinds.sh --check" + clipFlag];
        keybindsProc.running = true;
    }

    Timer {
        id: applyKeybindsTimer
        interval: 220
        repeat: false
        onTriggered: backendEngine.syncKeybindsToHyprland()
    }

    function setKeybind(target, mods, key, displayStr) {
        let entry = Config.keybinds[target];
        if (entry) {
            entry.mods = mods;
            entry.key = key;
            entry.display = displayStr;
            Config.save();
            applyKeybindsTimer.restart();
        }
    }

    function resetKeybinds() {
        Config.keybinds.launcher.mods = "SUPER";
        Config.keybinds.launcher.key = "SUPER_L";
        Config.keybinds.launcher.display = "WIN";

        Config.keybinds.media.mods = "";
        Config.keybinds.media.key = "F6";
        Config.keybinds.media.display = "F6";

        Config.keybinds.clock.mods = "";
        Config.keybinds.clock.key = "F7";
        Config.keybinds.clock.display = "F7";

        Config.keybinds.utility.mods = "";
        Config.keybinds.utility.key = "F8";
        Config.keybinds.utility.display = "F8";
        if (Config.keybinds.clipboard) {
            Config.keybinds.clipboard.mods = "SUPER";
            Config.keybinds.clipboard.key = "V";
            Config.keybinds.clipboard.display = "WIN + V";
        }

        Config.save();
        applyKeybindsTimer.restart();
    }
}
