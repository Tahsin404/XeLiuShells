// ~/.config/quickshell/widgets/dmenu/DmenuLayout.qml
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell.Io
import "../../core"

RowLayout {
    id: root
    anchors.fill: parent
    anchors.margins: 15
    spacing: 15

    signal requestClose

    property bool isCommandMode: false
    property bool keyboardNavActive: false
    property real lastMouseX: -1
    property real lastMouseY: -1
    property var clipboardEntries: []
    property string clipboardStatus: "loading"

    function enterClipboardView() {
        root.keyboardNavActive = false;
        root.lastMouseX = -1;
        root.lastMouseY = -1;
        root.isCommandMode = false;
        root.clipboardStatus = "loading";
        searchInput.text = "";
        root.updateSearch("");
        searchInput.forceActiveFocus();
        Backend.fetchClipboardHistory();
    }

    Connections {
        target: GlobalState
        function onIsClipboardModeChanged() {
            if (!root.visible)
                return;
            if (GlobalState.enableClipboardMode && GlobalState.isClipboardMode) {
                root.enterClipboardView();
            } else if (!GlobalState.isWallpaperMode && !GlobalState.isKeybindsMode && !GlobalState.isSyncMode) {
                root.isCommandMode = false;
                searchInput.text = "";
                root.updateSearch("");
                searchInput.forceActiveFocus();
            }
        }
    }

    // Populates live file suggestions when the user is typing "> install wallpaper ..."
    Connections {
        target: Backend
        function onAppsReloaded() {
            if (!root.isCommandMode && !GlobalState.isClipboardMode) {
                root.updateSearch(searchInput.text);
            }
        }
        function onClipboardHistoryLoaded(entries, status) {
            root.clipboardEntries = entries || [];
            root.clipboardStatus = status || "empty";
            if (GlobalState.enableClipboardMode && GlobalState.isClipboardMode) {
                root.updateSearch(searchInput.text);
            }
        }
        function onCandidateWallpapersFound(files) {
            if (!root.isCommandMode || !GlobalState.filteredAppsModel)
                return;

            let cmdBody = searchInput.text.replace(/^>+\s*/, "").trim();
            if (!cmdBody.toLowerCase().startsWith("install wallpaper"))
                return;

            GlobalState.filteredAppsModel.clear();
            let typedArg = cmdBody.substring("install wallpaper".length).trim();

            if (typedArg !== "") {
                GlobalState.filteredAppsModel.append({
                    name: "install wallpaper",
                    description: "Install from path: " + typedArg,
                    icon: "",
                    execCmd: "__CMD_INSTALL_FILE__:" + typedArg,
                    searchTags: "",
                    isCommand: true,
                    score: 1000000
                });
            }

            for (let i = 0; i < files.length; i++) {
                let f = files[i].trim();
                if (f !== "" && f !== typedArg) {
                    let fname = f.split("/").pop();
                    GlobalState.filteredAppsModel.append({
                        name: fname,
                        description: f,
                        icon: "",
                        execCmd: "__CMD_INSTALL_FILE__:" + f,
                        searchTags: "",
                        isCommand: true,
                        score: 999999 - i
                    });
                }
            }

            resultsList.currentIndex = GlobalState.filteredAppsModel.count > 0 ? 0 : -1;
        }

        function onCandidateFontsFound(fonts, mode) {
            if (!root.isCommandMode || !GlobalState.filteredAppsModel)
                return;

            let cmdBody = searchInput.text.replace(/^>+\s*/, "").trim();
            if (!cmdBody.toLowerCase().startsWith("ui font"))
                return;

            GlobalState.filteredAppsModel.clear();

            // Always show the two mode switch flags at the top when no flag is locked yet
            let arg = cmdBody.substring("ui font".length).trim();
            let argLower = arg.toLowerCase();
            let hasExplicitFlag = argLower.startsWith("--asset") || argLower.startsWith("-a") || argLower.startsWith("--system") || argLower.startsWith("-s");

            if (!hasExplicitFlag) {
                GlobalState.filteredAppsModel.append({
                    name: "--asset",
                    description: "Browse packaged fonts in ~/.config/quickshell/assets/fonts",
                    icon: "\uf031",
                    execCmd: "__CMD_FONT_FLAG__:--asset ",
                    searchTags: "",
                    isCommand: true,
                    score: 1000002
                });
                GlobalState.filteredAppsModel.append({
                    name: "--system",
                    description: "Browse installed Linux system fonts",
                    icon: "\uf031",
                    execCmd: "__CMD_FONT_FLAG__:--system ",
                    searchTags: "",
                    isCommand: true,
                    score: 1000001
                });
            }

            for (let i = 0; i < fonts.length; i++) {
                let f = fonts[i].trim();
                if (f === "")
                    continue;

                if (mode === "system") {
                    let isCurrentSys = (Config.ui && Config.ui.systemFont === f);
                    GlobalState.filteredAppsModel.append({
                        name: f + (isCurrentSys ? " [Active]" : ""),
                        description: "System font family — Press Enter to apply",
                        icon: "\uf031",
                        execCmd: "__CMD_SET_SYSTEM_FONT__:" + f,
                        searchTags: "",
                        isCommand: true,
                        score: 999999 - i
                    });
                } else {
                    let cleanName = f.replace(/\.(ttf|otf)$/i, "");
                    let isCurrentAsset = (Config.ui && (!Config.ui.systemFont || Config.ui.systemFont === "") && Config.ui.fontFile === f);
                    GlobalState.filteredAppsModel.append({
                        name: cleanName + (isCurrentAsset ? " [Active]" : ""),
                        description: "Packaged asset font (" + f + ") — Press Enter to apply",
                        icon: "\uf031",
                        execCmd: "__CMD_SET_ASSET_FONT__:" + f,
                        searchTags: "",
                        isCommand: true,
                        score: 999999 - i
                    });
                }
            }

            resultsList.currentIndex = GlobalState.filteredAppsModel.count > 0 ? 0 : -1;
        }
    }

    function updateSearch(rawText) {
        if (!GlobalState.filteredAppsModel || !GlobalState.allAppsModel)
            return;
        GlobalState.filteredAppsModel.clear();

        let trimmed = rawText.trim();
        if (GlobalState.enableClipboardMode && GlobalState.isClipboardMode) {
            if (root.clipboardStatus === "loading") {
                GlobalState.filteredAppsModel.append({
                    name: "Loading clipboard history...",
                    description: "Reading entries from cliphist",
                    icon: "\uf0ea",
                    execCmd: "__CLIP_NOOP__",
                    searchTags: "",
                    isCommand: true,
                    score: 1000000
                });
                resultsList.currentIndex = 0;
                return;
            }
            if (root.clipboardStatus === "missing") {
                GlobalState.filteredAppsModel.append({
                    name: "cliphist not found",
                    description: "Install cliphist and start wl-paste --watch cliphist store",
                    icon: "\uf071",
                    execCmd: "__CLIP_NOOP__",
                    searchTags: "",
                    isCommand: true,
                    score: 1000000
                });
                resultsList.currentIndex = 0;
                return;
            }

            let showOptInRow = GlobalState.enableClipboardProvisioning && !GlobalState.clipboardWatcherActive;
            if (showOptInRow) {
                GlobalState.filteredAppsModel.append({
                    name: "Enable clipboard recording",
                    description: "No cliphist watcher running (stores copies in plain text) — Press Enter to enable",
                    icon: "\uf0ea",
                    execCmd: "__CLIP_ENABLE_RECORDING__",
                    searchTags: "",
                    isCommand: true,
                    score: 1000001
                });
            }

            if (root.clipboardEntries.length === 0) {
                if (!showOptInRow) {
                    GlobalState.filteredAppsModel.append({
                        name: "Clipboard history is empty",
                        description: "Copy something — ensure wl-paste --watch cliphist store is running",
                        icon: "\uf0ea",
                        execCmd: "__CLIP_NOOP__",
                        searchTags: "",
                        isCommand: true,
                        score: 1000000
                    });
                }
                resultsList.currentIndex = 0;
                return;
            }

            let clipQuery = trimmed.toLowerCase();
            for (let i = 0; i < root.clipboardEntries.length; i++) {
                let entry = root.clipboardEntries[i];
                if (clipQuery === "" || entry.preview.toLowerCase().includes(clipQuery)) {
                    GlobalState.filteredAppsModel.append({
                        name: entry.preview,
                        description: "",
                        icon: entry.isBinary ? "\uf03e" : "\uf0ea",
                        execCmd: "__CLIP_COPY__:" + entry.id,
                        searchTags: "",
                        isCommand: false,
                        score: 999999 - i
                    });
                }
            }
            resultsList.currentIndex = GlobalState.filteredAppsModel.count > 0 ? 0 : -1;
            if (resultsList.currentIndex === 0) {
                resultsList.positionViewAtBeginning();
            }
            return;
        }

        // --- 1. COMMAND MODE (Triggered by '>') ---
        if (root.isCommandMode) {
            let cmdQuery = trimmed.replace(/^>+\s*/, "").trim();
            let cmdLower = cmdQuery.toLowerCase();

            let currentUiFont = Theme.fontName || "Default";
            let currentIconFont = Theme.iconFontName || Theme.fontName || "Default";

            // A. Live file scanner when typing "> install wallpaper ..."
            if (cmdLower.startsWith("install wallpaper")) {
                let arg = cmdQuery.substring("install wallpaper".length).trim();
                if (arg !== "") {
                    GlobalState.filteredAppsModel.append({
                        name: "install wallpaper",
                        description: "Install from path: " + arg,
                        icon: "\uf019",
                        execCmd: "__CMD_INSTALL_FILE__:" + arg,
                        searchTags: "",
                        isCommand: true,
                        score: 1000000
                    });
                } else {
                    GlobalState.filteredAppsModel.append({
                        name: "install wallpaper",
                        description: "Scanning ~/Downloads for images... (or type a file path)",
                        icon: "\uf019",
                        execCmd: "__CMD_INSTALL_PROMPT__",
                        searchTags: "",
                        isCommand: true,
                        score: 1000000
                    });
                }
                resultsList.currentIndex = 0;
                Backend.scanCandidateWallpapers(arg);
                return;
            }

            // B. Live UI Font browser with --asset (-a) and --system (-s) flags: "> ui font ..."
            if (cmdLower === "ui font" || cmdLower.startsWith("ui font ")) {
                let arg = cmdQuery.substring("ui font".length).trim();
                let argLower = arg.toLowerCase();
                let mode = "asset";
                let filterQuery = arg;

                if (argLower === "--system" || argLower === "-s") {
                    mode = "system";
                    filterQuery = "";
                } else if (argLower.startsWith("--system ")) {
                    mode = "system";
                    filterQuery = arg.substring("--system".length).trim();
                } else if (argLower.startsWith("-s ")) {
                    mode = "system";
                    filterQuery = arg.substring("-s".length).trim();
                } else if (argLower === "--asset" || argLower === "-a") {
                    mode = "asset";
                    filterQuery = "";
                } else if (argLower.startsWith("--asset ")) {
                    mode = "asset";
                    filterQuery = arg.substring("--asset".length).trim();
                } else if (argLower.startsWith("-a ")) {
                    mode = "asset";
                    filterQuery = arg.substring("-a".length).trim();
                }

                Backend.scanCandidateFonts(mode, filterQuery);
                return;
            }

            let is24h = (Config.ui && Config.ui.clockFormat && !Config.ui.clockFormat.includes("AP") && !Config.ui.clockFormat.includes("ap"));
            let clkFmt = is24h ? "24h" : "12h";

            let systemCommands = [
                {
                    name: "Clipboard",
                    description: "Search and copy from clipboard history",
                    icon: "\uf0ea",
                    execCmd: "__CLIPBOARD_MODE__",
                    matchKey: "clipboard clip history copy paste"
                },
                {
                    name: "Wallpaper",
                    description: "Open wallpaper & theme switcher",
                    icon: "\uf03e",
                    execCmd: "__WALLPAPER_MODE__",
                    matchKey: "wallpaper theme background carousel"
                },
                {
                    name: "Keybinds",
                    description: "Edit or reset shell shortcuts",
                    icon: "\uf11c",
                    execCmd: "__KEYBINDS_MODE__",
                    matchKey: "keybinds shortcuts hotkeys binds f6 f7 f8 super win"
                },
                {
                    name: "Install wallpaper",
                    description: "Add new image to wallpapers",
                    icon: "\uf019",
                    execCmd: "__CMD_INSTALL_PROMPT__",
                    matchKey: "install wallpaper add copy download image"
                },
                {
                    name: "Toggle theme",
                    description: "Switch between Dark & Light mode",
                    icon: "\uf042",
                    execCmd: "__CMD_TOGGLE_THEME__",
                    matchKey: "toggle theme dark light mode polarity"
                },
                {
                    name: "Sync theme",
                    description: "Configure external app & glass theme syncing",
                    icon: "\uf1fc",
                    execCmd: "__SYNC_MODE__",
                    matchKey: "sync theme kitty ranger hyprland glass neovim nvim gtk colors freeze"
                },
                {
                    name: "Clock format [" + clkFmt + "]",
                    description: "Switch topbar clock between 12h and 24h format",
                    icon: "\uf017",
                    execCmd: "__CMD_TOGGLE_CLOCK__",
                    matchKey: "clock format time 12h 24h am pm"
                },
                {
                    name: "UI font (" + currentUiFont + ")",
                    description: "Browse packaged (--asset) or installed (--system) UI fonts",
                    icon: "\uf031",
                    execCmd: "__CMD_FONT_PROMPT__",
                    matchKey: "ui font text family typography asset system"
                },
                {
                    name: "Edit config",
                    description: "Open ~/.config/xeliushells/config.json in editor",
                    icon: "\uf013",
                    execCmd: "__CMD_EDIT_CONFIG__",
                    matchKey: "edit config json settings preferences file"
                },
                {
                    name: "Reload wallpapers",
                    description: "Refresh wallpapers & thumbnails",
                    icon: "\uf021",
                    execCmd: "__CMD_RELOAD_WALLPAPERS__",
                    matchKey: "reload refresh wallpapers thumbnails"
                }
            ];

            for (let i = 0; i < systemCommands.length; i++) {
                let c = systemCommands[i];
                if (c.execCmd === "__CLIPBOARD_MODE__" && !GlobalState.enableClipboardMode)
                    continue;
                if (cmdLower === "" || c.matchKey.includes(cmdLower) || c.name.toLowerCase().includes(cmdLower) || c.description.toLowerCase().includes(cmdLower)) {
                    GlobalState.filteredAppsModel.append({
                        name: c.name,
                        description: c.description,
                        icon: c.icon,
                        execCmd: c.execCmd,
                        searchTags: c.matchKey,
                        isCommand: true,
                        score: 999999 - i
                    });
                }
            }
            resultsList.currentIndex = GlobalState.filteredAppsModel.count > 0 ? 0 : -1;
            return;
        }

        // --- 2. NORMAL APP SEARCH MODE ---
        let query = trimmed.toLowerCase();
        let tempArr = [];
        for (let i = 0; i < GlobalState.allAppsModel.count; i++) {
            let app = GlobalState.allAppsModel.get(i);
            let tags = app.searchTags ? app.searchTags.toLowerCase() : "";
            let execStr = app.execCmd ? app.execCmd.toLowerCase() : "";

            if (query === "" || app.name.toLowerCase().includes(query) || tags.includes(query) || execStr.includes(query)) {
                tempArr.push({
                    name: app.name,
                    description: "",
                    icon: app.icon,
                    execCmd: app.execCmd,
                    searchTags: app.searchTags,
                    isCommand: false,
                    score: GlobalState.historyCounts[app.name] || 0
                });
            }
        }

        tempArr.sort((a, b) => b.score - a.score);

        for (let i = 0; i < tempArr.length; i++) {
            GlobalState.filteredAppsModel.append(tempArr[i]);
        }

        resultsList.currentIndex = GlobalState.filteredAppsModel.count > 0 ? 0 : -1;
        if (resultsList.currentIndex === 0) {
            resultsList.positionViewAtBeginning();
        }
    }

    function refreshCommandListInPlace() {
        let savedIdx = resultsList.currentIndex;
        root.updateSearch(searchInput.text);
        if (savedIdx >= 0 && savedIdx < resultsList.count) {
            resultsList.currentIndex = savedIdx;
        }
    }

    function executeEntry(name, execCmd) {
        if (execCmd === "__CLIP_NOOP__") {
            return;
        }
        if (execCmd === "__CLIP_ENABLE_RECORDING__") {
            root.clipboardStatus = "loading";
            root.updateSearch("");
            Backend.enableClipboardRecording();
            return;
        }
        if (execCmd === "__CLIPBOARD_MODE__") {
            if (GlobalState.enableClipboardMode) {
                root.isCommandMode = false;
                GlobalState.isClipboardMode = true;
            }
            return;
        }
        if (execCmd.startsWith("__CLIP_COPY__:")) {
            let clipId = execCmd.substring("__CLIP_COPY__:".length);
            Backend.copyClipboardEntry(clipId);
            root.requestClose();
            return;
        }
        if (execCmd === "__WALLPAPER_MODE__") {
            GlobalState.isWallpaperMode = true;
            return;
        }
        if (execCmd === "__KEYBINDS_MODE__") {
            GlobalState.isKeybindsMode = true;
            return;
        }
        if (execCmd === "__CMD_INSTALL_PROMPT__") {
            searchInput.text = "install wallpaper ~/Downloads/";
            searchInput.cursorPosition = searchInput.text.length;
            searchInput.forceActiveFocus();
            return;
        }
        if (execCmd.startsWith("__CMD_INSTALL_FILE__:")) {
            let targetPath = execCmd.substring("__CMD_INSTALL_FILE__:".length);
            Backend.installWallpaper(targetPath);
            return;
        }
        if (execCmd === "__CMD_FONT_PROMPT__") {
            searchInput.text = "ui font ";
            searchInput.cursorPosition = searchInput.text.length;
            searchInput.forceActiveFocus();
            return;
        }
        if (execCmd.startsWith("__CMD_FONT_FLAG__:")) {
            let flagStr = execCmd.substring("__CMD_FONT_FLAG__:".length);
            searchInput.text = "ui font " + flagStr;
            searchInput.cursorPosition = searchInput.text.length;
            searchInput.forceActiveFocus();
            return;
        }
        if (execCmd.startsWith("__CMD_SET_ASSET_FONT__:")) {
            let fFile = execCmd.substring("__CMD_SET_ASSET_FONT__:".length);
            Backend.applyAssetFont(fFile);
            root.requestClose();
            return;
        }
        if (execCmd.startsWith("__CMD_SET_SYSTEM_FONT__:")) {
            let fFam = execCmd.substring("__CMD_SET_SYSTEM_FONT__:".length);
            Backend.applySystemFont(fFam);
            root.requestClose();
            return;
        }
        if (execCmd.startsWith("__CMD_SET_ICON_FONT__:")) {
            let fName = execCmd.substring("__CMD_SET_ICON_FONT__:".length);
            Backend.setIconFont(fName);
            searchInput.text = "> ";
            searchInput.cursorPosition = searchInput.text.length;
            return;
        }
        if (execCmd === "__SYNC_MODE__") {
            GlobalState.isSyncMode = true;
            return;
        }
        if (execCmd === "__CMD_TOGGLE_CLOCK__") {
            let isCurrently24h = (Config.ui.clockFormat && !Config.ui.clockFormat.includes("AP") && !Config.ui.clockFormat.includes("ap"));
            Config.ui.clockFormat = isCurrently24h ? "h:mm AP" : "HH:mm";
            Config.save();
            refreshCommandListInPlace();
            return;
        }
        if (execCmd === "__CMD_EDIT_CONFIG__") {
            Backend.openConfigInEditor();
            root.requestClose();
            return;
        }
        if (execCmd === "__CMD_TOGGLE_THEME__") {
            Backend.toggleThemePolarity();
            root.requestClose();
            return;
        }
        if (execCmd === "__CMD_RELOAD_WALLPAPERS__") {
            Backend.reloadWallpapers();
            root.requestClose();
            return;
        }

        Backend.smartLaunch(name, execCmd);
        root.requestClose();
    }

    onVisibleChanged: {
        if (visible && !GlobalState.isWallpaperMode && !GlobalState.isKeybindsMode && !GlobalState.isSyncMode) {
            if (GlobalState.enableClipboardMode && GlobalState.isClipboardMode) {
                root.enterClipboardView();
                loadGifsProc.running = true;
                return;
            }
            root.keyboardNavActive = false;
            root.lastMouseX = -1;
            root.lastMouseY = -1;
            root.isCommandMode = false;
            searchInput.text = "";
            updateSearch("");
            searchInput.forceActiveFocus();
            Backend.refreshApps();
            loadGifsProc.running = true;
        }
    }

    Component.onCompleted: {
        if (visible && GlobalState.enableClipboardMode && GlobalState.isClipboardMode) {
            root.enterClipboardView();
        }
    }
    // LEFT COLUMN: Interactive Sliding GIF Showcase
    Rectangle {
        id: gifFrame
        Layout.fillHeight: true
        Layout.preferredWidth: 300
        radius: 12
        color: Theme.bgDark
        border.color: Theme.border
        border.width: 2

        property var gifList: ["../../assets/gifs/art.gif", "../../assets/gifs/art2.gif", "../../assets/gifs/art3.gif", "../../assets/gifs/art4.gif", "../../assets/gifs/art5.gif"]
        property int currentGifIndex: 4
        property int maxVisibleDots: 5
        property int dotWindowStart: 0
        property bool isSliding: false
        property bool isHovered: gifHoverHandler.hovered

        function updateDotWindow() {
            let total = gifList.length;
            if (total <= maxVisibleDots) {
                dotWindowStart = 0;
                return;
            }
            if (currentGifIndex < dotWindowStart) {
                dotWindowStart = currentGifIndex;
            } else if (currentGifIndex >= dotWindowStart + maxVisibleDots) {
                dotWindowStart = currentGifIndex - maxVisibleDots + 1;
            }
            let maxStart = Math.max(0, total - maxVisibleDots);
            if (dotWindowStart > maxStart) {
                dotWindowStart = maxStart;
            }
        }

        onCurrentGifIndexChanged: updateDotWindow()
        onGifListChanged: updateDotWindow()

        Process {
            id: loadGifsProc
            running: true
            command: ["bash", "-c", "idx=$(cat \"$HOME/.local/state/xeliushells/gif_index\" 2>/dev/null || echo 4); " + "echo \"IDX:$idx\"; " + "find \"$HOME/.config/quickshell/assets/gifs\" -maxdepth 1 -type f -iname '*.gif' 2>/dev/null | sort -V"]
            stdout: StdioCollector {
                onStreamFinished: {
                    let lines = text.trim().split("\n");
                    let found = [];
                    let savedIdx = 4;
                    for (let i = 0; i < lines.length; i++) {
                        let line = lines[i].trim();
                        if (line.startsWith("IDX:")) {
                            let parsed = parseInt(line.substring(4));
                            if (!isNaN(parsed))
                                savedIdx = parsed;
                        } else if (line !== "") {
                            found.push("file://" + line);
                        }
                    }
                    if (found.length > 0) {
                        gifFrame.gifList = found;
                        gifFrame.currentGifIndex = ((savedIdx % found.length) + found.length) % found.length;
                        gifFrame.updateDotWindow();
                    }
                }
            }
        }

        function triggerGifSlide(direction) {
            if (isSliding || gifList.length <= 1)
                return;

            let count = gifList.length;
            let nextIdx = (currentGifIndex + direction + count) % count;
            slideToGifIndex(nextIdx, direction);
        }

        function slideToGifIndex(targetIdx, forcedDir) {
            if (isSliding || gifList.length <= 1 || targetIdx === currentGifIndex)
                return;

            isSliding = true;
            let dir = forcedDir !== undefined ? forcedDir : (targetIdx > currentGifIndex ? 1 : -1);

            gifSlideAnim.direction = dir;
            gifSlideAnim.nextIndex = targetIdx;
            gifSlideAnim.start();

            Backend.run("mkdir -p \"$HOME/.local/state/xeliushells\" && echo " + targetIdx + " > \"$HOME/.local/state/xeliushells/gif_index\"");
        }

        SequentialAnimation {
            id: gifSlideAnim
            property int direction: 1
            property int nextIndex: 0

            ParallelAnimation {
                NumberAnimation {
                    target: gifImage
                    property: "opacity"
                    to: 0
                    duration: 150
                }
                NumberAnimation {
                    target: gifTranslate
                    property: "x"
                    to: gifSlideAnim.direction * -65
                    duration: 150
                    easing.type: Easing.InCubic
                }
            }
            ScriptAction {
                script: {
                    gifFrame.currentGifIndex = gifSlideAnim.nextIndex;
                    gifTranslate.x = gifSlideAnim.direction * 65;
                }
            }
            ParallelAnimation {
                NumberAnimation {
                    target: gifImage
                    property: "opacity"
                    to: 1
                    duration: 180
                }
                NumberAnimation {
                    target: gifTranslate
                    property: "x"
                    to: 0
                    duration: 180
                    easing.type: Easing.OutCubic
                }
            }
            ScriptAction {
                script: {
                    gifFrame.isSliding = false;
                }
            }
        }

        HoverHandler {
            id: gifHoverHandler
        }

        Item {
            anchors.fill: parent
            anchors.margins: 2

            Item {
                id: gifContainer
                anchors.fill: parent
                visible: false
                layer.enabled: true
                clip: true

                AnimatedImage {
                    id: gifImage
                    anchors.fill: parent
                    source: gifFrame.gifList.length > 0 ? gifFrame.gifList[gifFrame.currentGifIndex] : ""
                    fillMode: Image.PreserveAspectCrop
                    transform: Translate {
                        id: gifTranslate
                        x: 0
                    }
                }
            }

            ShaderEffectSource {
                id: gifMask
                sourceItem: Rectangle {
                    width: gifContainer.width
                    height: gifContainer.height
                    radius: 10
                    color: "black"
                }
            }

            MultiEffect {
                anchors.fill: gifContainer
                source: gifContainer
                maskEnabled: true
                maskSource: gifMask
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.NoButton
                onWheel: wheel => {
                    gifFrame.triggerGifSlide(wheel.angleDelta.y < 0 ? 1 : -1);
                }
            }

            Rectangle {
                id: leftArrowBtn
                width: 36
                height: 36
                radius: 18
                anchors.left: parent.left
                anchors.leftMargin: 10
                anchors.verticalCenter: parent.verticalCenter

                color: leftArrowMouse.pressed ? Theme.accent : (leftArrowMouse.containsMouse ? Theme.bgHover : Qt.rgba(0, 0, 0, 0.55))
                border.width: 1
                border.color: leftArrowMouse.containsMouse ? Theme.accent : Theme.border

                opacity: gifFrame.isHovered ? 1.0 : 0.0
                Behavior on opacity {
                    NumberAnimation {
                        duration: 180
                    }
                }
                Behavior on color {
                    ColorAnimation {
                        duration: 150
                    }
                }

                Text {
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: -1
                    text: ""
                    color: leftArrowMouse.pressed ? Theme.bgDark : Theme.textMain
                    font.family: Theme.iconFontName
                    font.pixelSize: 14
                    font.bold: true
                }

                MouseArea {
                    id: leftArrowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: gifFrame.triggerGifSlide(-1)
                }
            }

            Rectangle {
                id: rightArrowBtn
                width: 36
                height: 36
                radius: 18
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter

                color: rightArrowMouse.pressed ? Theme.accent : (rightArrowMouse.containsMouse ? Theme.bgHover : Qt.rgba(0, 0, 0, 0.55))
                border.width: 1
                border.color: rightArrowMouse.containsMouse ? Theme.accent : Theme.border

                opacity: gifFrame.isHovered ? 1.0 : 0.0
                Behavior on opacity {
                    NumberAnimation {
                        duration: 180
                    }
                }
                Behavior on color {
                    ColorAnimation {
                        duration: 150
                    }
                }

                Text {
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: 1
                    text: ""
                    color: rightArrowMouse.pressed ? Theme.bgDark : Theme.textMain
                    font.family: Theme.iconFontName
                    font.pixelSize: 14
                    font.bold: true
                }

                MouseArea {
                    id: rightArrowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: gifFrame.triggerGifSlide(1)
                }
            }

            Rectangle {
                id: dotsBackdrop
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 10
                anchors.horizontalCenter: parent.horizontalCenter

                readonly property int visibleCount: Math.min(gifFrame.maxVisibleDots, gifFrame.gifList.length)
                readonly property int viewportWidth: visibleCount > 0 ? ((visibleCount - 1) * 12 + 16) : 0

                width: viewportWidth + 16
                height: 16
                radius: 8
                color: Qt.rgba(0, 0, 0, 0.45)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.15)
                visible: gifFrame.gifList.length > 1

                opacity: gifFrame.isHovered ? 1.0 : 0.75
                Behavior on opacity {
                    NumberAnimation {
                        duration: 180
                    }
                }

                Item {
                    id: dotsViewport
                    anchors.centerIn: parent
                    width: dotsBackdrop.viewportWidth
                    height: 10
                    clip: true

                    Row {
                        id: dotsTrack
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6
                        x: -gifFrame.dotWindowStart * 12

                        Behavior on x {
                            NumberAnimation {
                                duration: 260
                                easing.type: Easing.OutCubic
                            }
                        }

                        Repeater {
                            model: gifFrame.gifList.length

                            Rectangle {
                                required property int index
                                readonly property bool isCurrent: index === gifFrame.currentGifIndex
                                readonly property bool inWindow: index >= gifFrame.dotWindowStart && index < (gifFrame.dotWindowStart + gifFrame.maxVisibleDots)

                                width: isCurrent ? 16 : 6
                                height: 6
                                radius: 3
                                color: isCurrent ? "#ffffff" : Qt.rgba(1, 1, 1, 0.4)
                                opacity: inWindow ? 1.0 : 0.0
                                scale: inWindow ? 1.0 : 0.0

                                Behavior on width {
                                    NumberAnimation {
                                        duration: 260
                                        easing.type: Easing.OutBack
                                    }
                                }
                                Behavior on color {
                                    ColorAnimation {
                                        duration: 200
                                    }
                                }
                                Behavior on opacity {
                                    NumberAnimation {
                                        duration: 220
                                        easing.type: Easing.OutCubic
                                    }
                                }
                                Behavior on scale {
                                    NumberAnimation {
                                        duration: 220
                                        easing.type: Easing.OutBack
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -3
                                    enabled: inWindow
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: gifFrame.slideToGifIndex(index)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // RIGHT COLUMN: Search Bar & Smart Results List
    ColumnLayout {
        Layout.fillHeight: true
        Layout.fillWidth: true
        spacing: 15

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 50
            radius: Theme.radiusBlock
            color: Theme.bgDark
            border.color: (root.isCommandMode || GlobalState.isClipboardMode) ? Theme.accent : (searchInput.activeFocus ? Theme.border : "transparent")
            border.width: (root.isCommandMode || GlobalState.isClipboardMode) ? 2 : 1

            RowLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                Text {
                    text: GlobalState.isClipboardMode ? "\uf0ea" : (root.isCommandMode ? "\uf054" : "\uf002")
                    color: Theme.accent
                    font.family: Theme.iconFontName
                    font.pixelSize: 18
                }

                TextInput {
                    id: searchInput
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    color: Theme.textMain
                    font.family: Theme.fontName
                    font.pixelSize: 16
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true

                    Text {
                        text: GlobalState.isClipboardMode ? "Filter clipboard (Backspace to exit)..." : (root.isCommandMode ? "Type a command (Backspace to exit)..." : "Search apps or type '>' for commands...")
                        color: Theme.textMuted
                        font.family: Theme.fontName
                        font.pixelSize: 13
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !searchInput.text
                    }

                    onTextChanged: {
                        // Consume leading '>' and activate Command Mode cleanly
                        if (!GlobalState.isClipboardMode && text.startsWith(">")) {
                            root.isCommandMode = true;
                            text = text.replace(/^>+\s*/, "");
                            return;
                        }
                        root.updateSearch(text);
                    }

                    Keys.onPressed: event => {
                        // Press Backspace in an empty bar to exit Clipboard or Command Mode back to App Search
                        if (event.key === Qt.Key_Backspace && searchInput.text === "") {
                            if (GlobalState.isClipboardMode) {
                                GlobalState.isClipboardMode = false;
                                event.accepted = true;
                            } else if (root.isCommandMode) {
                                root.isCommandMode = false;
                                root.updateSearch("");
                                event.accepted = true;
                            }
                        }
                    }

                    Keys.onDownPressed: event => {
                        let count = resultsList.count;
                        if (count > 0) {
                            root.keyboardNavActive = true;
                            resultsList.currentIndex = (resultsList.currentIndex + 1) % count;
                            resultsList.positionViewAtIndex(resultsList.currentIndex, ListView.Contain);
                        }
                        event.accepted = true;
                    }

                    Keys.onUpPressed: event => {
                        let count = resultsList.count;
                        if (count > 0) {
                            root.keyboardNavActive = true;
                            resultsList.currentIndex = (resultsList.currentIndex - 1 + count) % count;
                            resultsList.positionViewAtIndex(resultsList.currentIndex, ListView.Contain);
                        }
                        event.accepted = true;
                    }

                    Keys.onTabPressed: event => {
                        if (GlobalState.filteredAppsModel && resultsList.currentIndex >= 0 && resultsList.currentIndex < resultsList.count) {
                            let item = GlobalState.filteredAppsModel.get(resultsList.currentIndex);
                            if (item.execCmd === "__CMD_INSTALL_PROMPT__") {
                                root.isCommandMode = true;
                                searchInput.text = "install wallpaper ~/Downloads/";
                                searchInput.cursorPosition = searchInput.text.length;
                            } else if (item.execCmd.startsWith("__CMD_INSTALL_FILE__:")) {
                                root.isCommandMode = true;
                                let targetPath = item.execCmd.substring("__CMD_INSTALL_FILE__:".length);
                                searchInput.text = "install wallpaper " + targetPath;
                                searchInput.cursorPosition = searchInput.text.length;
                            } else if (item.execCmd === "__CMD_FONT_PROMPT__") {
                                root.isCommandMode = true;
                                searchInput.text = "ui font ";
                                searchInput.cursorPosition = searchInput.text.length;
                            } else if (item.execCmd.startsWith("__CMD_FONT_FLAG__:")) {
                                root.isCommandMode = true;
                                let flagStr = item.execCmd.substring("__CMD_FONT_FLAG__:".length);
                                searchInput.text = "ui font " + flagStr;
                                searchInput.cursorPosition = searchInput.text.length;
                            } else if (item.execCmd.startsWith("__CMD_SET_ASSET_FONT__:")) {
                                root.isCommandMode = true;
                                let fFile = item.execCmd.substring("__CMD_SET_ASSET_FONT__:".length);
                                searchInput.text = "ui font --asset " + fFile;
                                searchInput.cursorPosition = searchInput.text.length;
                            } else if (item.execCmd.startsWith("__CMD_SET_SYSTEM_FONT__:")) {
                                root.isCommandMode = true;
                                let fFam = item.execCmd.substring("__CMD_SET_SYSTEM_FONT__:".length);
                                searchInput.text = "ui font --system " + fFam;
                                searchInput.cursorPosition = searchInput.text.length;
                            } else if (item.isCommand) {
                                root.isCommandMode = true;
                                searchInput.text = item.name;
                                searchInput.cursorPosition = searchInput.text.length;
                            }
                        }
                        event.accepted = true;
                    }

                    Keys.onEscapePressed: event => {
                        root.requestClose();
                        event.accepted = true;
                    }

                    Keys.onReturnPressed: event => launchSelectedItem(event)
                    Keys.onEnterPressed: event => launchSelectedItem(event)

                    function launchSelectedItem(event) {
                        if (GlobalState.filteredAppsModel && GlobalState.filteredAppsModel.count > 0) {
                            let idx = resultsList.currentIndex >= 0 ? resultsList.currentIndex : 0;
                            let selectedItem = GlobalState.filteredAppsModel.get(idx);
                            root.executeEntry(selectedItem.name, selectedItem.execCmd);
                            event.accepted = true;
                            return;
                        }

                        let raw = searchInput.text.trim();
                        if (root.isCommandMode) {
                            let cmdBody = searchInput.text.trim();
                            let cmdLower = cmdBody.toLowerCase();

                            if (GlobalState.enableClipboardMode && (cmdLower === "clip" || cmdLower === "clipboard")) {
                                root.isCommandMode = false;
                                GlobalState.isClipboardMode = true;
                            } else if (cmdLower === "wallpaper" || cmdLower === "wallpapers") {
                                GlobalState.isWallpaperMode = true;
                            } else if (cmdLower === "keybinds" || cmdLower === "keybind") {
                                GlobalState.isKeybindsMode = true;
                            } else if (cmdLower === "sync" || cmdLower === "sync theme") {
                                GlobalState.isSyncMode = true;
                            } else if (cmdLower.startsWith("install wallpaper ")) {
                                let explicitPath = cmdBody.substring("install wallpaper ".length).trim();
                                if (explicitPath !== "" && !explicitPath.endsWith("/")) {
                                    Backend.installWallpaper(explicitPath);
                                }
                            }
                        }
                        event.accepted = true;
                    }
                }
            }
        }

        ListView {
            id: resultsList
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 8
            model: GlobalState.filteredAppsModel
            currentIndex: 0
            highlightFollowsCurrentItem: false

            delegate: Rectangle {
                id: rowRect
                width: ListView.view ? ListView.view.width : 0
                height: model.isCommand ? 68 : 50
                radius: 10

                readonly property bool isSelected: ListView.isCurrentItem

                color: model.isCommand ? (isSelected ? Theme.bgHover : Theme.bgBase) : (isSelected ? Theme.bgHover : "transparent")
                border.width: isSelected ? 1 : 0
                border.color: isSelected ? Theme.accent : "transparent"

                Behavior on color {
                    ColorAnimation {
                        duration: 120
                    }
                }

                // --- A. NORMAL APPLICATION ROW ---
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 15
                    visible: !model.isCommand

                    Text {
                        text: model.icon
                        color: rowRect.isSelected ? Theme.accent : Theme.textMuted
                        font.family: Theme.fontName
                        font.pixelSize: 20
                    }
                    Text {
                        text: model.name
                        color: Theme.textMain
                        font.family: Theme.fontName
                        font.pixelSize: 14
                        font.bold: rowRect.isSelected
                        elide: Text.ElideMiddle
                        Layout.fillWidth: true
                    }
                }

                // --- B. COMMAND CARD ROW (Pill Title + Description Below) ---
                ColumnLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    anchors.topMargin: 8
                    anchors.bottomMargin: 8
                    spacing: 5
                    visible: model.isCommand

                    // Command Name Pill (Strictly no '>' sign inside!)
                    Rectangle {
                        id: cmdNamePill
                        Layout.preferredWidth: Math.min(cmdNameText.implicitWidth + 22, rowRect.width - 28)
                        Layout.preferredHeight: 24
                        radius: 12
                        color: rowRect.isSelected ? Theme.accent : Theme.bgDark
                        border.width: 1
                        border.color: rowRect.isSelected ? Theme.accent : Theme.border

                        Behavior on color {
                            ColorAnimation {
                                duration: 120
                            }
                        }

                        Text {
                            id: cmdNameText
                            anchors.centerIn: parent
                            width: parent.width - 16
                            horizontalAlignment: Text.AlignHCenter
                            text: model.name
                            color: rowRect.isSelected ? Theme.bgDark : Theme.textMain
                            font.family: Theme.fontName
                            font.pixelSize: 12
                            font.bold: true
                            elide: Text.ElideRight
                        }
                    }

                    // Command Description Below
                    Text {
                        Layout.fillWidth: true
                        Layout.leftMargin: 4
                        text: model.description || ""
                        color: rowRect.isSelected ? Theme.textMain : Theme.textMuted
                        font.family: Theme.fontName
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                }

                MouseArea {
                    id: itemMouseArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: root.keyboardNavActive ? Qt.BlankCursor : Qt.PointingHandCursor

                    onEntered: {
                        if (!root.keyboardNavActive) {
                            resultsList.currentIndex = index;
                        }
                    }

                    onPositionChanged: mouse => {
                        let pt = mapToItem(root, mouse.x, mouse.y);
                        if (root.lastMouseX < 0 && root.lastMouseY < 0) {
                            root.lastMouseX = pt.x;
                            root.lastMouseY = pt.y;
                            if (!root.keyboardNavActive && resultsList.currentIndex !== index) {
                                resultsList.currentIndex = index;
                            }
                            return;
                        }

                        if (Math.abs(pt.x - root.lastMouseX) > 4 || Math.abs(pt.y - root.lastMouseY) > 4) {
                            root.lastMouseX = pt.x;
                            root.lastMouseY = pt.y;
                            root.keyboardNavActive = false;
                            if (resultsList.currentIndex !== index) {
                                resultsList.currentIndex = index;
                            }
                        }
                    }

                    onClicked: {
                        root.keyboardNavActive = false;
                        resultsList.currentIndex = index;
                        root.executeEntry(model.name, model.execCmd);
                    }
                }
            }
        }
    }
}
