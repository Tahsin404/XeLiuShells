// ~/.config/quickshell/widgets/media/MprisPlayer.qml
import QtQuick
import QtQuick.Effects
import Quickshell.Services.Mpris
import "../../core"

Item {
    id: mprisContainer

    property bool isExpanded: false
    property int panelWidth: 348
    property real scaleFactor: 1.0
    function sc(v) {
        return Math.round(v * scaleFactor);
    }

    // Locked target width inside clip: true parent so content never reflows mid-morph
    anchors.top: parent.top
    anchors.left: parent.left
    width: panelWidth
    height: contentCol.implicitHeight + sc(34)

    opacity: isExpanded ? 1.0 : 0.0
    visible: opacity > 0.0

    Behavior on opacity {
        SequentialAnimation {
            PauseAnimation {
                duration: mprisContainer.isExpanded ? 190 : 0
            }
            NumberAnimation {
                duration: mprisContainer.isExpanded ? 150 : 90
            }
        }
    }

    // --- BOUNDED PER-PLAYER+TITLE DURATION CACHE (for players like Zen omitting mpris:length) ---
    readonly property int maxLengthCacheSize: 32
    property var lengthCache: ({})
    property var lengthCacheOrder: []
    property int lengthCacheRev: 0

    function cacheLength(playerObj, titleStr, lenSec) {
        if (!playerObj)
            return;
        let t = (titleStr || "").trim();
        if (t === "" || isNaN(lenSec) || lenSec <= 1.0)
            return;
        let key = (playerObj.identity || "") + "\x1f" + t;
        if (lengthCache[key] !== undefined && Math.abs(lengthCache[key] - lenSec) < 0.25)
            return;
        let next = Object.assign({}, lengthCache);
        let order = lengthCacheOrder.slice();
        if (next[key] === undefined) {
            order.push(key);
            while (order.length > maxLengthCacheSize) {
                let oldest = order.shift();
                delete next[oldest];
            }
        }
        next[key] = lenSec;
        lengthCache = next;
        lengthCacheOrder = order;
        lengthCacheRev += 1;
    }

    // --- PLAYER STATE MACHINE (Locked Player Rules) ---
    readonly property var playerList: (Mpris.players && Mpris.players.values) ? Mpris.players.values : []
    readonly property bool hasPlayers: playerList.length > 0

    property var selectedPlayer: null
    property bool manualHoldWhileOver: false
    readonly property var activePlayer: selectedPlayer
    readonly property bool isPlaying: activePlayer !== null && activePlayer.playbackState === MprisPlaybackState.Playing

    property real currentPos: 0.0
    property double seekLockoutUntil: 0
    property double trackChangeGraceUntil: 0
    property real staleTrackLength: -1.0

    readonly property real effectiveLength: {
        void (lengthCacheRev);
        let p = activePlayer;
        if (!p)
            return 0.0;
        let liveSupported = !!p.lengthSupported;
        let liveLen = p.length;
        let title = (p.trackTitle || "").trim();
        let guarded = (Date.now() < trackChangeGraceUntil) && staleTrackLength > 1.0 && !isNaN(liveLen) && Math.abs(liveLen - staleTrackLength) < 0.5;
        if (liveSupported && !isNaN(liveLen) && liveLen > 1.0 && !guarded) {
            return liveLen;
        }
        if (title !== "") {
            let cached = lengthCache[(p.identity || "") + "\x1f" + title];
            if (cached !== undefined && cached > 1.0)
                return cached;
        }
        return 0.0;
    }
    readonly property bool hasKnownLength: effectiveLength > 1.0
    readonly property real displayedPos: hasKnownLength ? Math.max(0.0, Math.min(effectiveLength, currentPos)) : Math.max(0.0, currentPos)

    Timer {
        id: trackGraceTimer
        interval: 1550
        repeat: false
        onTriggered: {
            mprisContainer.staleTrackLength = -1.0;
            mprisContainer.lengthCacheRev += 1;
            if (mprisContainer.activePlayer && mprisContainer.activePlayer.lengthSupported && mprisContainer.activePlayer.length > 1.0) {
                mprisContainer.cacheLength(mprisContainer.activePlayer, mprisContainer.activePlayer.trackTitle, mprisContainer.activePlayer.length);
            }
        }
    }

    function isPlayerOver(p) {
        if (!p)
            return true;
        if (p.playbackState === MprisPlaybackState.Stopped)
            return true;
        if (p.playbackState === MprisPlaybackState.Paused && !!p.lengthSupported && p.length > 1.0) {
            if (p === selectedPlayer && Date.now() < trackChangeGraceUntil)
                return false;
            return p.position >= (p.length - 1.0);
        }
        return false;
    }

    function findNextPlaying(list, startIdx) {
        let len = list.length;
        for (let step = 0; step < len; step++) {
            let idx = (startIdx + step) % len;
            let cand = list[idx];
            if (cand && cand.playbackState === MprisPlaybackState.Playing)
                return cand;
        }
        return null;
    }

    function evaluatePlayerSelection() {
        let list = playerList;
        if (list.length === 0) {
            selectedPlayer = null;
            manualHoldWhileOver = false;
            currentPos = 0.0;
            return;
        }

        let curIdx = selectedPlayer ? list.indexOf(selectedPlayer) : -1;

        if (curIdx === -1) {
            manualHoldWhileOver = false;
            let playing = findNextPlaying(list, 0);
            selectedPlayer = playing ? playing : list[0];
            return;
        }

        let over = isPlayerOver(selectedPlayer);
        if (!over) {
            manualHoldWhileOver = false;
            return;
        }

        if (manualHoldWhileOver)
            return;

        let nextPlaying = findNextPlaying(list, (curIdx + 1) % list.length);
        if (nextPlaying && nextPlaying !== selectedPlayer) {
            selectedPlayer = nextPlaying;
            manualHoldWhileOver = false;
        }
    }

    function cyclePlayer() {
        let list = playerList;
        if (list.length <= 1)
            return;
        let curIdx = selectedPlayer ? list.indexOf(selectedPlayer) : -1;
        let nextIdx = (curIdx + 1) % list.length;
        selectedPlayer = list[nextIdx];
        manualHoldWhileOver = isPlayerOver(selectedPlayer);
        syncPositionFromPlayer();
    }

    function syncPositionFromPlayer() {
        if (!activePlayer) {
            currentPos = 0.0;
            return;
        }
        let pos = activePlayer.position;
        if (pos !== undefined && !isNaN(pos) && pos >= 0.0) {
            currentPos = hasKnownLength ? Math.min(effectiveLength, pos) : pos;
        } else {
            currentPos = 0.0;
        }
    }

    Component.onCompleted: {
        evaluatePlayerSelection();
        syncPositionFromPlayer();
    }

    onSelectedPlayerChanged: {
        seekLockoutUntil = 0;
        trackChangeGraceUntil = 0;
        staleTrackLength = -1.0;
        trackGraceTimer.stop();
        syncPositionFromPlayer();
        titleClip.resetMarquee();
    }

    onIsExpandedChanged: {
        if (isExpanded) {
            syncPositionFromPlayer();
        }
        titleClip.resetMarquee();
    }

    Connections {
        target: Mpris.players
        function onValuesChanged() {
            mprisContainer.evaluatePlayerSelection();
        }
    }

    // Always-on watcher across all players (caches lengths even while closed; drives auto-switch)
    Repeater {
        model: mprisContainer.playerList
        Item {
            id: playerWatcher
            required property var modelData
            property real prevValidLen: -1.0
            property double titleGuardUntil: 0

            function tryCacheLength(fromLengthSignal) {
                if (!modelData || !modelData.lengthSupported)
                    return;
                let len = modelData.length;
                if (isNaN(len) || len <= 1.0)
                    return;
                let title = (modelData.trackTitle || "").trim();
                if (title === "")
                    return;
                let inGuard = Date.now() < titleGuardUntil;
                if (inGuard && prevValidLen > 1.0 && Math.abs(len - prevValidLen) < 0.5)
                    return;
                mprisContainer.cacheLength(modelData, title, len);
                prevValidLen = len;
            }

            Component.onCompleted: tryCacheLength(false)

            Connections {
                target: modelData
                function onTrackTitleChanged() {
                    playerWatcher.titleGuardUntil = Date.now() + 1500;
                    if (modelData === mprisContainer.activePlayer) {
                        mprisContainer.staleTrackLength = playerWatcher.prevValidLen;
                        mprisContainer.currentPos = 0.0;
                        mprisContainer.seekLockoutUntil = 0;
                        mprisContainer.trackChangeGraceUntil = Date.now() + 1500;
                        trackGraceTimer.restart();
                        titleClip.resetMarquee();
                    }
                    playerWatcher.tryCacheLength(false);
                }
                function onLengthChanged() {
                    playerWatcher.tryCacheLength(true);
                    if (modelData === mprisContainer.activePlayer && mprisContainer.hasKnownLength && mprisContainer.currentPos > mprisContainer.effectiveLength) {
                        mprisContainer.currentPos = mprisContainer.effectiveLength;
                    }
                }
                function onLengthSupportedChanged() {
                    playerWatcher.tryCacheLength(false);
                    mprisContainer.evaluatePlayerSelection();
                }
                function onPlaybackStateChanged() {
                    playerWatcher.tryCacheLength(false);
                    mprisContainer.evaluatePlayerSelection();
                }
                function onPositionChanged() {
                    if (modelData && modelData.playbackState === MprisPlaybackState.Paused) {
                        mprisContainer.evaluatePlayerSelection();
                    }
                }
            }
        }
    }

    Connections {
        target: mprisContainer.activePlayer
        function onPositionChanged() {
            if (!mprisContainer.activePlayer)
                return;
            let now = Date.now();
            if (now < mprisContainer.seekLockoutUntil)
                return;
            let pos = mprisContainer.activePlayer.position;
            if (now < mprisContainer.trackChangeGraceUntil && pos > 5.0)
                return;
            if (pos !== undefined && !isNaN(pos) && pos >= 0.0) {
                mprisContainer.currentPos = mprisContainer.hasKnownLength ? Math.min(mprisContainer.effectiveLength, pos) : pos;
            }
        }
    }

    // Smooth seekbar clock tick (runs ONLY while expanded AND playing; still counts when length unknown)
    Timer {
        id: posTicker
        interval: 250
        running: mprisContainer.isExpanded && mprisContainer.isPlaying
        repeat: true
        onTriggered: {
            if (!mprisContainer.activePlayer)
                return;
            let effLen = mprisContainer.effectiveLength;
            let known = effLen > 1.0;
            let now = Date.now();

            if (now < mprisContainer.seekLockoutUntil) {
                mprisContainer.currentPos = known ? Math.min(mprisContainer.currentPos + 0.25, effLen) : (mprisContainer.currentPos + 0.25);
                return;
            }

            let pos = mprisContainer.activePlayer.position;
            if (now < mprisContainer.trackChangeGraceUntil && pos > 5.0) {
                mprisContainer.currentPos = known ? Math.min(mprisContainer.currentPos + 0.25, effLen) : (mprisContainer.currentPos + 0.25);
                return;
            }

            if (pos !== undefined && !isNaN(pos) && pos >= 0.0 && (!known || pos <= effLen) && Math.abs(pos - mprisContainer.currentPos) > 1.2) {
                mprisContainer.currentPos = pos;
            } else {
                mprisContainer.currentPos = known ? Math.min(mprisContainer.currentPos + 0.25, effLen) : (mprisContainer.currentPos + 0.25);
            }
        }
    }

    function fmtSec(secVal) {
        let s = Math.floor(secVal);
        if (isNaN(s) || s < 0)
            return "0:00";
        let m = Math.floor(s / 60);
        let r = s % 60;
        return m + ":" + (r < 10 ? "0" : "") + r;
    }

    readonly property bool effectiveMuted: GlobalState.volumeMuted || (GlobalState.currentVolume >= 0.0 && Math.round(GlobalState.currentVolume * 100) === 0)
    readonly property real shownVol: expVolSlider.dragging ? expVolSlider.dragVal : Math.max(0.0, GlobalState.currentVolume)
    readonly property real visualVolRatio: effectiveMuted ? 0.0 : shownVol

    Column {
        id: contentCol
        anchors.top: parent.top
        anchors.topMargin: mprisContainer.sc(17)
        anchors.left: parent.left
        anchors.leftMargin: mprisContainer.sc(18)
        anchors.right: parent.right
        anchors.rightMargin: mprisContainer.sc(18)
        spacing: 0

        // --- 1. ACTIVE MEDIA BLOCK ---
        Column {
            id: mediaActiveBlock
            width: parent.width
            visible: mprisContainer.hasPlayers
            spacing: 0

            // Header: NOW PLAYING | Player switcher pill
            Item {
                width: parent.width
                height: mprisContainer.sc(24)

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: "NOW PLAYING"
                    color: Theme.dim
                    font.family: Theme.fontMono
                    font.pixelSize: mprisContainer.sc(10)
                    font.weight: Font.Normal
                    font.letterSpacing: 0.76
                }

                Rectangle {
                    id: playerPill
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: mprisContainer.sc(22)
                    width: playerPillRow.implicitWidth + mprisContainer.sc(20)
                    radius: Math.round(height / 2)
                    color: playerPillMouse.containsMouse ? Theme.raise2 : Theme.raise
                    border.width: 1
                    border.color: Theme.line

                    Row {
                        id: playerPillRow
                        anchors.centerIn: parent
                        spacing: mprisContainer.sc(4)

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: mprisContainer.activePlayer ? (mprisContainer.activePlayer.identity || "Player") : ""
                            color: Theme.fg
                            font.family: Theme.fontUi
                            font.pixelSize: mprisContainer.sc(11)
                            font.weight: Font.Medium
                        }

                        MediaIcon {
                            visible: mprisContainer.playerList.length > 1
                            anchors.verticalCenter: parent.verticalCenter
                            name: "chevDown"
                            size: mprisContainer.sc(10)
                            strokeWidth: 2.0
                            color: Theme.dim
                        }
                    }

                    MouseArea {
                        id: playerPillMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: mprisContainer.playerList.length > 1 ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: mprisContainer.cyclePlayer()
                    }
                }
            }

            // Hero: Scaled Album Art (dynamic 4-corner mask) + Marquee Title / Artist
            Item {
                width: parent.width
                height: mprisContainer.sc(68) + mprisContainer.sc(21)

                Item {
                    id: albumArtBox
                    readonly property int artRadius: mprisContainer.sc(14)
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.topMargin: mprisContainer.sc(10)
                    width: mprisContainer.sc(68)
                    height: mprisContainer.sc(68)

                    Rectangle {
                        anchors.fill: parent
                        radius: albumArtBox.artRadius
                        color: Theme.raise
                    }

                    Image {
                        id: albumArtImage
                        anchors.fill: parent
                        source: mprisContainer.activePlayer ? (mprisContainer.activePlayer.trackArtUrl || "") : ""
                        fillMode: Image.PreserveAspectCrop
                        visible: false
                    }

                    ShaderEffectSource {
                        id: artMask
                        sourceItem: Rectangle {
                            width: albumArtBox.width
                            height: albumArtBox.height
                            radius: albumArtBox.artRadius
                            color: "black"
                        }
                    }

                    MultiEffect {
                        anchors.fill: parent
                        source: albumArtImage
                        visible: albumArtImage.status === Image.Ready
                        maskEnabled: true
                        maskSource: artMask
                        autoPaddingEnabled: false
                    }

                    MediaIcon {
                        anchors.centerIn: parent
                        visible: albumArtImage.status !== Image.Ready
                        name: "note"
                        size: mprisContainer.sc(24)
                        color: Theme.dim
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: albumArtBox.artRadius
                        color: "transparent"
                        border.width: 1
                        border.color: Theme.line
                    }
                }

                Column {
                    anchors.left: albumArtBox.right
                    anchors.leftMargin: mprisContainer.sc(13)
                    anchors.right: parent.right
                    anchors.verticalCenter: albumArtBox.verticalCenter
                    spacing: mprisContainer.sc(3)

                    // Marquee title (scrolls only when overflowing AND panel is expanded)
                    Item {
                        id: titleClip
                        width: parent.width
                        height: titleText.implicitHeight
                        clip: true

                        readonly property real overflow: Math.max(0.0, titleText.implicitWidth - width)
                        readonly property bool shouldMarquee: mprisContainer.isExpanded && mprisContainer.hasPlayers && overflow > 2.0

                        function resetMarquee() {
                            marqueeAnim.stop();
                            titleText.x = 0;
                            titleText.opacity = 1.0;
                            if (shouldMarquee) {
                                marqueeAnim.restart();
                            }
                        }

                        onWidthChanged: resetMarquee()
                        onShouldMarqueeChanged: resetMarquee()

                        Text {
                            id: titleText
                            x: 0
                            opacity: 1.0
                            text: mprisContainer.activePlayer ? (mprisContainer.activePlayer.trackTitle || "Unknown Title") : ""
                            color: Theme.fg
                            font.family: Theme.fontDisplay
                            font.pixelSize: mprisContainer.sc(24)
                            font.weight: Font.Normal
                            onTextChanged: titleClip.resetMarquee()
                        }

                        SequentialAnimation {
                            id: marqueeAnim
                            running: titleClip.shouldMarquee
                            loops: Animation.Infinite

                            PauseAnimation {
                                duration: 1600
                            }
                            NumberAnimation {
                                target: titleText
                                property: "x"
                                from: 0
                                to: -titleClip.overflow
                                duration: Math.max(1200, Math.round((titleClip.overflow / 28.0) * 1000))
                                easing.type: Easing.Linear
                            }
                            PauseAnimation {
                                duration: 1400
                            }
                            NumberAnimation {
                                target: titleText
                                property: "opacity"
                                to: 0.0
                                duration: 220
                                easing.type: Easing.OutCubic
                            }
                            PropertyAction {
                                target: titleText
                                property: "x"
                                value: 0
                            }
                            NumberAnimation {
                                target: titleText
                                property: "opacity"
                                to: 1.0
                                duration: 220
                                easing.type: Easing.OutCubic
                            }
                        }
                    }

                    Text {
                        width: parent.width
                        text: {
                            let p = mprisContainer.activePlayer;
                            if (!p)
                                return "";
                            let a = (p.trackArtist || "").trim();
                            let alb = (p.trackAlbum || "").trim();
                            if (a !== "" && alb !== "")
                                return a + " · " + alb;
                            return a !== "" ? a : (alb !== "" ? alb : "Unknown Artist");
                        }
                        color: Theme.dim
                        font.family: Theme.fontUi
                        font.pixelSize: mprisContainer.sc(12)
                        font.weight: Font.Normal
                        elide: Text.ElideRight
                    }
                }
            }

            // OneUI 9 Flat-Bottom Wavy Seekbar
            WavySeekbar {
                id: wavySeek
                width: parent.width
                scaleFactor: mprisContainer.scaleFactor
                hasLength: mprisContainer.hasKnownLength
                progress: mprisContainer.hasKnownLength ? (mprisContainer.displayedPos / mprisContainer.effectiveLength) : 0.0
                isPlaying: mprisContainer.isPlaying
                isActive: mprisContainer.isExpanded && mprisContainer.hasPlayers
                canSeek: mprisContainer.activePlayer !== null && mprisContainer.activePlayer.canSeek && mprisContainer.hasKnownLength
                onSeekRequested: ratio => {
                    if (!mprisContainer.activePlayer || !mprisContainer.hasKnownLength || !mprisContainer.activePlayer.canSeek)
                        return;
                    let targetSec = ratio * mprisContainer.effectiveLength;
                    mprisContainer.activePlayer.position = targetSec;
                    mprisContainer.currentPos = targetSec;
                    mprisContainer.seekLockoutUntil = Date.now() + 1500;
                }
            }

            // Elapsed & Total Duration ("--:--" when unknown)
            Item {
                width: parent.width
                height: mprisContainer.sc(26)

                Text {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.topMargin: mprisContainer.sc(2)
                    text: mprisContainer.fmtSec(mprisContainer.displayedPos)
                    color: Theme.dim
                    font.family: Theme.fontMono
                    font.pixelSize: mprisContainer.sc(10)
                    font.weight: Font.Normal
                }

                Text {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.topMargin: mprisContainer.sc(2)
                    text: mprisContainer.hasKnownLength ? mprisContainer.fmtSec(mprisContainer.effectiveLength) : "--:--"
                    color: Theme.dim
                    font.family: Theme.fontMono
                    font.pixelSize: mprisContainer.sc(10)
                    font.weight: Font.Normal
                }
            }

            // 5-Button Transport Row
            Item {
                id: transportRow
                readonly property int btnSize: mprisContainer.sc(32)
                readonly property int playSize: mprisContainer.sc(42)
                readonly property int btnY: Math.round((playSize - btnSize) / 2)
                readonly property real innerLeft: mprisContainer.sc(8)
                readonly property real innerWidth: width - innerLeft * 2
                readonly property real gapStep: (innerWidth - (btnSize * 4 + playSize)) / 4.0

                width: parent.width
                height: playSize + mprisContainer.sc(14)

                // 1. Shuffle
                Rectangle {
                    id: btnShuffle
                    readonly property bool supported: mprisContainer.activePlayer !== null && !!mprisContainer.activePlayer.shuffleSupported
                    readonly property bool activeOn: supported && !!mprisContainer.activePlayer.shuffle
                    x: transportRow.innerLeft
                    y: transportRow.btnY
                    width: transportRow.btnSize
                    height: transportRow.btnSize
                    radius: Math.round(width / 2)
                    opacity: supported ? 1.0 : 0.35
                    color: (supported && shufMouse.containsMouse) ? Theme.raise : "transparent"

                    MediaIcon {
                        anchors.centerIn: parent
                        name: "shuffle"
                        size: mprisContainer.sc(14)
                        color: btnShuffle.activeOn ? Theme.accent : (shufMouse.containsMouse && btnShuffle.supported ? Theme.fg : Theme.dim)
                    }

                    MouseArea {
                        id: shufMouse
                        anchors.fill: parent
                        enabled: btnShuffle.supported
                        hoverEnabled: true
                        cursorShape: btnShuffle.supported ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            if (mprisContainer.activePlayer && mprisContainer.activePlayer.shuffleSupported) {
                                mprisContainer.activePlayer.shuffle = !mprisContainer.activePlayer.shuffle;
                            }
                        }
                    }
                }

                // 2. Previous
                Rectangle {
                    id: btnPrev
                    readonly property bool canPrev: mprisContainer.activePlayer !== null && !!mprisContainer.activePlayer.canGoPrevious
                    x: btnShuffle.x + transportRow.btnSize + transportRow.gapStep
                    y: transportRow.btnY
                    width: transportRow.btnSize
                    height: transportRow.btnSize
                    radius: Math.round(width / 2)
                    opacity: canPrev ? 1.0 : 0.35
                    color: (canPrev && prevMouse.containsMouse) ? Theme.raise : "transparent"

                    MediaIcon {
                        anchors.centerIn: parent
                        name: "prev"
                        size: mprisContainer.sc(16)
                        color: (prevMouse.containsMouse && btnPrev.canPrev) ? Theme.fg : Theme.dim
                    }

                    MouseArea {
                        id: prevMouse
                        anchors.fill: parent
                        enabled: btnPrev.canPrev
                        hoverEnabled: true
                        cursorShape: btnPrev.canPrev ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: if (mprisContainer.activePlayer)
                            mprisContainer.activePlayer.previous()
                    }
                }

                // 3. Play / Pause Circle (soft RectangularShadow glow + subtle bounce)
                Item {
                    id: btnPlayWrap
                    x: btnPrev.x + transportRow.btnSize + transportRow.gapStep
                    y: 0
                    width: transportRow.playSize
                    height: transportRow.playSize

                    RectangularShadow {
                        anchors.fill: parent
                        offset: Qt.vector2d(0, mprisContainer.sc(6))
                        radius: Math.round(parent.width / 2)
                        blur: mprisContainer.sc(16)
                        spread: 0
                        color: Theme.accentGlow
                        scale: btnPlay.scale
                    }

                    Rectangle {
                        id: btnPlay
                        anchors.fill: parent
                        radius: Math.round(width / 2)
                        color: Theme.accent
                        scale: playMouse.pressed ? 0.94 : (playMouse.containsMouse ? 1.05 : 1.0)

                        Behavior on scale {
                            NumberAnimation {
                                duration: 140
                                easing.type: Easing.BezierSpline
                                easing.bezierCurve: [0.34, 1.35, 0.64, 1.0, 1.0, 1.0]
                            }
                        }

                        MediaIcon {
                            anchors.centerIn: parent
                            name: mprisContainer.isPlaying ? "pause" : "play"
                            size: mprisContainer.sc(17)
                            color: Theme.ink
                        }

                        MouseArea {
                            id: playMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (mprisContainer.activePlayer)
                                mprisContainer.activePlayer.togglePlaying()
                        }
                    }
                }

                // 4. Next
                Rectangle {
                    id: btnNext
                    readonly property bool canNext: mprisContainer.activePlayer !== null && !!mprisContainer.activePlayer.canGoNext
                    x: btnPlayWrap.x + transportRow.playSize + transportRow.gapStep
                    y: transportRow.btnY
                    width: transportRow.btnSize
                    height: transportRow.btnSize
                    radius: Math.round(width / 2)
                    opacity: canNext ? 1.0 : 0.35
                    color: (canNext && nextMouse.containsMouse) ? Theme.raise : "transparent"

                    MediaIcon {
                        anchors.centerIn: parent
                        name: "next"
                        size: mprisContainer.sc(16)
                        color: (nextMouse.containsMouse && btnNext.canNext) ? Theme.fg : Theme.dim
                    }

                    MouseArea {
                        id: nextMouse
                        anchors.fill: parent
                        enabled: btnNext.canNext
                        hoverEnabled: true
                        cursorShape: btnNext.canNext ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: if (mprisContainer.activePlayer)
                            mprisContainer.activePlayer.next()
                    }
                }

                // 5. Repeat (cycles None -> Playlist -> Track -> None; small "1" badge for Track)
                Rectangle {
                    id: btnRepeat
                    readonly property bool supported: mprisContainer.activePlayer !== null && !!mprisContainer.activePlayer.loopSupported
                    readonly property bool activeOn: supported && mprisContainer.activePlayer.loopState !== MprisLoopState.None
                    readonly property bool isTrackOne: supported && mprisContainer.activePlayer.loopState === MprisLoopState.Track
                    x: btnNext.x + transportRow.btnSize + transportRow.gapStep
                    y: transportRow.btnY
                    width: transportRow.btnSize
                    height: transportRow.btnSize
                    radius: Math.round(width / 2)
                    opacity: supported ? 1.0 : 0.35
                    color: (supported && repMouse.containsMouse) ? Theme.raise : "transparent"

                    MediaIcon {
                        anchors.centerIn: parent
                        name: "repeat"
                        size: mprisContainer.sc(14)
                        color: btnRepeat.activeOn ? Theme.accent : (repMouse.containsMouse && btnRepeat.supported ? Theme.fg : Theme.dim)
                    }

                    Rectangle {
                        visible: btnRepeat.isTrackOne
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.rightMargin: mprisContainer.sc(2)
                        anchors.bottomMargin: mprisContainer.sc(2)
                        width: mprisContainer.sc(12)
                        height: mprisContainer.sc(12)
                        radius: Math.round(width / 2)
                        color: Theme.accent

                        Text {
                            anchors.centerIn: parent
                            text: "1"
                            color: Theme.ink
                            font.family: Theme.fontMono
                            font.pixelSize: Math.max(8, mprisContainer.sc(8))
                            font.weight: Font.Normal
                        }
                    }

                    MouseArea {
                        id: repMouse
                        anchors.fill: parent
                        enabled: btnRepeat.supported
                        hoverEnabled: true
                        cursorShape: btnRepeat.supported ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            if (mprisContainer.activePlayer && mprisContainer.activePlayer.loopSupported) {
                                let cur = mprisContainer.activePlayer.loopState;
                                mprisContainer.activePlayer.loopState = (cur === MprisLoopState.None) ? MprisLoopState.Playlist : (cur === MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None);
                            }
                        }
                    }
                }
            }
        }

        // --- 2. IDLE SINGLE-ROW CARD (0 players only) ---
        Item {
            id: mediaIdleWrap
            width: parent.width
            height: mprisContainer.sc(62) + mprisContainer.sc(12)
            visible: !mprisContainer.hasPlayers

            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: mprisContainer.sc(62)
                radius: mprisContainer.sc(14)
                color: Theme.raise
                border.width: 1
                border.color: Theme.line

                Rectangle {
                    id: idleIconCircle
                    anchors.left: parent.left
                    anchors.leftMargin: mprisContainer.sc(13)
                    anchors.verticalCenter: parent.verticalCenter
                    width: mprisContainer.sc(34)
                    height: mprisContainer.sc(34)
                    radius: Math.round(width / 2)
                    color: Theme.raise2

                    MediaIcon {
                        anchors.centerIn: parent
                        name: "note"
                        size: mprisContainer.sc(15)
                        color: Theme.dim
                    }
                }

                Column {
                    anchors.left: idleIconCircle.right
                    anchors.leftMargin: mprisContainer.sc(11)
                    anchors.right: parent.right
                    anchors.rightMargin: mprisContainer.sc(13)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: mprisContainer.sc(2)

                    Text {
                        width: parent.width
                        text: "No media playing"
                        color: Theme.dim
                        font.family: Theme.fontDisplay
                        font.italic: true
                        font.pixelSize: mprisContainer.sc(19)
                        font.weight: Font.Normal
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width
                        text: "Master volume & mixer ready"
                        color: Theme.dim
                        opacity: 0.8
                        font.family: Theme.fontUi
                        font.pixelSize: mprisContainer.sc(11)
                        font.weight: Font.Normal
                        elide: Text.ElideRight
                    }
                }
            }
        }

        // --- 3. MASTER VOLUME ROW ---
        Item {
            id: masterVolSection
            width: parent.width
            height: mprisContainer.sc(56) + mprisContainer.sc(11)

            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                color: Theme.line
            }

            Item {
                anchors.top: parent.top
                anchors.topMargin: mprisContainer.sc(11)
                anchors.left: parent.left
                anchors.right: parent.right
                height: mprisContainer.sc(34)

                Rectangle {
                    id: expMuteBtn
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: mprisContainer.sc(34)
                    height: mprisContainer.sc(34)
                    radius: Math.round(width / 2)
                    color: mprisContainer.effectiveMuted ? Theme.dangerSoft : (expMuteMouse.containsMouse ? Theme.raise2 : Theme.raise)

                    Behavior on color {
                        ColorAnimation {
                            duration: 150
                        }
                    }

                    MediaIcon {
                        anchors.centerIn: parent
                        name: mprisContainer.effectiveMuted ? "spkOff" : "spkOn"
                        size: mprisContainer.sc(15)
                        color: mprisContainer.effectiveMuted ? Theme.danger : Theme.fg
                    }

                    MouseArea {
                        id: expMuteMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Backend.run("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle")
                    }
                }

                Item {
                    id: expVolSlider
                    anchors.left: expMuteBtn.right
                    anchors.leftMargin: mprisContainer.sc(10)
                    anchors.right: expVolPct.left
                    anchors.rightMargin: mprisContainer.sc(10)
                    anchors.verticalCenter: parent.verticalCenter
                    height: mprisContainer.sc(26)

                    property bool dragging: false
                    property real dragVal: Math.max(0.0, GlobalState.currentVolume)
                    readonly property int knobSize: mprisContainer.sc(12)

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: Math.max(4, mprisContainer.sc(5))
                        radius: height / 2.0
                        color: Theme.raise2

                        Rectangle {
                            width: Math.max(0, Math.min(parent.width, mprisContainer.visualVolRatio * parent.width))
                            height: parent.height
                            radius: parent.radius
                            color: mprisContainer.effectiveMuted ? Theme.dangerTrack : Theme.accent
                        }

                        Item {
                            width: expVolSlider.knobSize
                            height: expVolSlider.knobSize
                            anchors.verticalCenter: parent.verticalCenter
                            x: Math.max(0, Math.min(parent.width, mprisContainer.visualVolRatio * parent.width)) - width / 2.0

                            RectangularShadow {
                                anchors.fill: parent
                                offset: Qt.vector2d(0, 2)
                                radius: parent.width / 2.0
                                blur: 6
                                spread: 0
                                color: Theme.thumbShadow
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: parent.width / 2.0
                                color: Theme.fg
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor

                        function applyMasterVol(mx) {
                            let r = Math.max(0.0, Math.min(1.0, mx / Math.max(1, width)));
                            expVolSlider.dragVal = r;
                            GlobalState.currentVolume = r;
                            Backend.setVolume(r);
                            if (r > 0.0 && GlobalState.volumeMuted) {
                                GlobalState.volumeMuted = false;
                                Backend.run("wpctl set-mute @DEFAULT_AUDIO_SINK@ 0");
                            }
                        }

                        onPressed: mouse => {
                            expVolSlider.dragging = true;
                            applyMasterVol(mouse.x);
                        }
                        onPositionChanged: mouse => {
                            if (pressed)
                                applyMasterVol(mouse.x);
                        }
                        onReleased: expVolSlider.dragging = false
                        onCanceled: expVolSlider.dragging = false
                    }
                }

                Text {
                    id: expVolPct
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: mprisContainer.sc(38)
                    horizontalAlignment: Text.AlignRight
                    text: Math.round(mprisContainer.shownVol * 100) + "%"
                    color: mprisContainer.effectiveMuted ? Theme.danger : Theme.fg
                    font.family: Theme.fontMono
                    font.pixelSize: mprisContainer.sc(12)
                    font.weight: Font.Normal
                }
            }

            Rectangle {
                anchors.top: parent.top
                anchors.topMargin: mprisContainer.sc(55)
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                color: Theme.line
            }
        }

        // --- 4. SCROLLABLE PER-APP PIPEWIRE MIXER (scaled 140px cap) ---
        AppAudioMixer {
            id: appMixer
            width: parent.width
            scaleFactor: mprisContainer.scaleFactor
        }
    }
}
