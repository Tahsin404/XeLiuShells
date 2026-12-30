// ~/.config/quickshell/widgets/media/AppAudioMixer.qml
import QtQuick
import QtQuick.Effects
import Quickshell.Services.Pipewire
import "../../core"

Item {
    id: mixerRoot

    property real scaleFactor: 1.0
    function sc(v) {
        return Math.round(v * scaleFactor);
    }

    readonly property int maxListHeight: sc(140)
    property int structureRev: 0
    property int volRev: 0
    property var expandedGroups: ({})
    property var scrollTargetItem: null

    Timer {
        id: scrollTrackResetTimer
        interval: 260
        repeat: false
        onTriggered: mixerRoot.scrollTargetItem = null
    }

    function ensureItemVisible(delegateItem) {
        if (!delegateItem || !mixerFlick)
            return;
        let itemBottom = delegateItem.y + delegateItem.height;
        let viewBottom = mixerFlick.contentY + mixerFlick.height;
        let maxY = Math.max(0, mixerFlick.contentHeight - mixerFlick.height);
        if (itemBottom > viewBottom) {
            mixerFlick.contentY = Math.min(maxY, itemBottom - mixerFlick.height);
        } else if (delegateItem.y < mixerFlick.contentY) {
            mixerFlick.contentY = Math.max(0, delegateItem.y);
        }
    }

    PwObjectTracker {
        objects: (Pipewire.nodes && Pipewire.nodes.values) ? Pipewire.nodes.values : []
    }

    Connections {
        target: Pipewire.nodes
        function onValuesChanged() {
            mixerRoot.structureRev += 1;
        }
    }

    // Track per-node ready & audio volume/mute reactively without polling
    Repeater {
        model: (Pipewire.nodes && Pipewire.nodes.values) ? Pipewire.nodes.values : []
        Item {
            required property var modelData
            Connections {
                target: modelData
                function onReadyChanged() {
                    mixerRoot.structureRev += 1;
                }
            }
            Connections {
                target: (modelData && modelData.audio) ? modelData.audio : null
                function onVolumeChanged() {
                    mixerRoot.volRev += 1;
                }
                function onMutedChanged() {
                    mixerRoot.volRev += 1;
                }
            }
        }
    }

    readonly property var playbackStreams: {
        void (structureRev);
        let out = [];
        if (!Pipewire.nodes || !Pipewire.nodes.values)
            return out;
        let all = Pipewire.nodes.values;
        for (let i = 0; i < all.length; i++) {
            let n = all[i];
            if (!n || !n.isStream || !n.audio || !n.ready || !n.properties)
                continue;
            if (n.properties["media.class"] === "Stream/Output/Audio") {
                out.push(n);
            }
        }
        return out;
    }

    readonly property var appGroups: {
        let streams = playbackStreams;
        let byKey = ({});
        let order = [];
        for (let i = 0; i < streams.length; i++) {
            let n = streams[i];
            let p = n.properties || ({});
            let appName = (p["application.name"] || "").trim();
            let binName = (p["application.process.binary"] || "").trim();
            let key = appName !== "" ? appName : (binName !== "" ? binName : ("Stream " + n.id));
            if (!byKey[key]) {
                byKey[key] = {
                    key: key,
                    label: key,
                    nodes: []
                };
                order.push(key);
            }
            byKey[key].nodes.push(n);
        }
        let result = [];
        for (let j = 0; j < order.length; j++) {
            result.push(byKey[order[j]]);
        }
        return result;
    }

    function toggleGroupExpanded(groupKey, delegateItem) {
        let next = Object.assign({}, expandedGroups);
        let willExpand = !next[groupKey];
        next[groupKey] = willExpand;
        expandedGroups = next;
        if (willExpand && delegateItem) {
            scrollTargetItem = delegateItem;
            scrollTrackResetTimer.restart();
            Qt.callLater(() => mixerRoot.ensureItemVisible(delegateItem));
        } else if (scrollTargetItem === delegateItem) {
            scrollTargetItem = null;
            scrollTrackResetTimer.stop();
        }
    }

    implicitHeight: headerRow.height + sc(7) + maxListHeight
    height: implicitHeight

    // Header row: MIXER | N STREAMS
    Item {
        id: headerRow
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: mixerRoot.sc(14)

        Text {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: "MIXER"
            color: Theme.dim
            font.family: Theme.fontMono
            font.pixelSize: mixerRoot.sc(10)
            font.weight: Font.Normal
            font.letterSpacing: 0.76
        }

        Text {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: mixerRoot.playbackStreams.length + (mixerRoot.playbackStreams.length === 1 ? " STREAM" : " STREAMS")
            color: Theme.dim
            opacity: 0.6
            font.family: Theme.fontMono
            font.pixelSize: mixerRoot.sc(10)
            font.weight: Font.Normal
            font.letterSpacing: 0.76
        }
    }

    // Height-capped scrollable mixer list (strict scaled 140px cap)
    Item {
        id: listViewport
        anchors.top: headerRow.bottom
        anchors.topMargin: mixerRoot.sc(7)
        anchors.left: parent.left
        anchors.right: parent.right
        height: mixerRoot.maxListHeight
        clip: true

        Text {
            anchors.centerIn: parent
            visible: mixerRoot.appGroups.length === 0
            text: "No active streams"
            color: Theme.dim
            font.family: Theme.fontUi
            font.pixelSize: mixerRoot.sc(11)
            font.weight: Font.Normal
        }

        Flickable {
            id: mixerFlick
            anchors.fill: parent
            anchors.rightMargin: mixerRoot.sc(6)
            visible: mixerRoot.appGroups.length > 0
            contentWidth: width
            contentHeight: mixerCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick

            onContentHeightChanged: {
                if (mixerRoot.scrollTargetItem) {
                    mixerRoot.ensureItemVisible(mixerRoot.scrollTargetItem);
                }
            }

            Behavior on contentY {
                NumberAnimation {
                    duration: 180
                    easing.type: Easing.OutCubic
                }
            }

            Column {
                id: mixerCol
                width: mixerFlick.width
                spacing: mixerRoot.sc(8)

                Repeater {
                    model: mixerRoot.appGroups

                    Item {
                        id: groupWrap
                        required property var modelData
                        width: mixerCol.width
                        height: groupCol.implicitHeight

                        readonly property bool hasMultiple: modelData.nodes.length >= 2
                        readonly property bool isGroupExpanded: hasMultiple && !!mixerRoot.expandedGroups[modelData.key]

                        readonly property bool allMuted: {
                            void (mixerRoot.volRev);
                            if (modelData.nodes.length === 0)
                                return false;
                            for (let i = 0; i < modelData.nodes.length; i++) {
                                let nd = modelData.nodes[i];
                                if (!nd || !nd.audio || !nd.audio.muted)
                                    return false;
                            }
                            return true;
                        }

                        readonly property real groupMaxVolume: {
                            void (mixerRoot.volRev);
                            let mx = 0.0;
                            for (let i = 0; i < modelData.nodes.length; i++) {
                                let nd = modelData.nodes[i];
                                if (nd && nd.audio) {
                                    let v = nd.audio.volume;
                                    if (!isNaN(v) && v > mx)
                                        mx = v;
                                }
                            }
                            return Math.max(0.0, Math.min(1.0, mx));
                        }

                        Column {
                            id: groupCol
                            width: parent.width
                            spacing: 0

                            // Main app row
                            Item {
                                id: mainAppRow
                                width: parent.width
                                height: mixerRoot.sc(22)

                                // Drawn MediaIcon speaker — click mutes all (or unmutes all if allMuted)
                                Rectangle {
                                    id: appMuteBox
                                    width: mixerRoot.sc(22)
                                    height: mixerRoot.sc(22)
                                    radius: mixerRoot.sc(6)
                                    color: groupWrap.allMuted ? Theme.dangerSoft : (appMuteMouse.containsMouse ? Theme.raise2 : Theme.raise)
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter

                                    Behavior on color {
                                        ColorAnimation {
                                            duration: 150
                                        }
                                    }

                                    MediaIcon {
                                        anchors.centerIn: parent
                                        name: groupWrap.allMuted ? "spkOff" : "spkOn"
                                        size: mixerRoot.sc(12)
                                        color: groupWrap.allMuted ? Theme.danger : Theme.fg
                                    }

                                    MouseArea {
                                        id: appMuteMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            let targetMuted = !groupWrap.allMuted;
                                            let nodes = groupWrap.modelData.nodes;
                                            for (let i = 0; i < nodes.length; i++) {
                                                if (nodes[i] && nodes[i].audio) {
                                                    nodes[i].audio.muted = targetMuted;
                                                }
                                            }
                                        }
                                    }
                                }

                                // App label (+ rotating dropdown arrow when 2+ streams)
                                Item {
                                    id: appNameWrap
                                    anchors.left: appMuteBox.right
                                    anchors.leftMargin: mixerRoot.sc(8)
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: mixerRoot.sc(72)
                                    height: mixerRoot.sc(22)

                                    Text {
                                        anchors.left: parent.left
                                        anchors.right: groupWrap.hasMultiple ? arrowIcon.left : parent.right
                                        anchors.rightMargin: groupWrap.hasMultiple ? 2 : 0
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: groupWrap.modelData.label
                                        color: Theme.fg
                                        font.family: Theme.fontUi
                                        font.pixelSize: mixerRoot.sc(11)
                                        font.weight: Font.Medium
                                        elide: Text.ElideRight
                                    }

                                    MediaIcon {
                                        id: arrowIcon
                                        visible: groupWrap.hasMultiple
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        name: "chevRight"
                                        size: mixerRoot.sc(10)
                                        strokeWidth: 2.2
                                        color: Theme.dim
                                        rotation: groupWrap.isGroupExpanded ? 90 : 0

                                        Behavior on rotation {
                                            NumberAnimation {
                                                duration: 220
                                                easing.type: Easing.OutCubic
                                            }
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        enabled: groupWrap.hasMultiple
                                        cursorShape: groupWrap.hasMultiple ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: mixerRoot.toggleGroupExpanded(groupWrap.modelData.key, groupWrap)
                                    }
                                }

                                // Group MAX slider (dragging sets all streams in group)
                                Item {
                                    id: groupSliderWrap
                                    anchors.left: appNameWrap.right
                                    anchors.leftMargin: mixerRoot.sc(8)
                                    anchors.right: groupPctText.left
                                    anchors.rightMargin: mixerRoot.sc(8)
                                    anchors.verticalCenter: parent.verticalCenter
                                    height: mixerRoot.sc(20)

                                    property bool dragging: false
                                    property real dragVal: groupWrap.groupMaxVolume
                                    readonly property real shownVal: dragging ? dragVal : groupWrap.groupMaxVolume
                                    readonly property real visualVal: groupWrap.allMuted ? 0.0 : shownVal
                                    readonly property int knobSize: mixerRoot.sc(10)

                                    Rectangle {
                                        id: groupTrack
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        height: Math.max(4, mixerRoot.sc(5))
                                        radius: height / 2.0
                                        color: Theme.raise2

                                        Rectangle {
                                            width: Math.max(0, Math.min(parent.width, groupSliderWrap.visualVal * parent.width))
                                            height: parent.height
                                            radius: parent.radius
                                            color: groupWrap.allMuted ? Theme.dangerTrack : Theme.accent
                                        }

                                        Item {
                                            width: groupSliderWrap.knobSize
                                            height: groupSliderWrap.knobSize
                                            anchors.verticalCenter: parent.verticalCenter
                                            x: Math.max(0, Math.min(parent.width, groupSliderWrap.visualVal * parent.width)) - width / 2.0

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
                                        function applyGroupVol(mx) {
                                            let r = Math.max(0.0, Math.min(1.0, mx / Math.max(1, width)));
                                            groupSliderWrap.dragVal = r;
                                            let nodes = groupWrap.modelData.nodes;
                                            for (let i = 0; i < nodes.length; i++) {
                                                if (nodes[i] && nodes[i].audio) {
                                                    nodes[i].audio.volume = r;
                                                    if (r > 0.0 && groupWrap.allMuted) {
                                                        nodes[i].audio.muted = false;
                                                    }
                                                }
                                            }
                                        }
                                        onPressed: mouse => {
                                            groupSliderWrap.dragging = true;
                                            applyGroupVol(mouse.x);
                                        }
                                        onPositionChanged: mouse => {
                                            if (pressed)
                                                applyGroupVol(mouse.x);
                                        }
                                        onReleased: groupSliderWrap.dragging = false
                                        onCanceled: groupSliderWrap.dragging = false
                                    }
                                }

                                Text {
                                    id: groupPctText
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: mixerRoot.sc(32)
                                    horizontalAlignment: Text.AlignRight
                                    text: Math.round(groupSliderWrap.shownVal * 100) + "%"
                                    color: groupWrap.allMuted ? Theme.danger : Theme.dim
                                    font.family: Theme.fontMono
                                    font.pixelSize: mixerRoot.sc(10)
                                    font.weight: Font.Normal
                                }
                            }

                            // Animated expandable per-stream sliders (2+ streams only)
                            Item {
                                id: subContainer
                                width: parent.width
                                clip: true
                                height: groupWrap.isGroupExpanded ? (subCol.implicitHeight + mixerRoot.sc(6)) : 0
                                opacity: groupWrap.isGroupExpanded ? 1.0 : 0.0
                                visible: height > 0

                                Behavior on height {
                                    NumberAnimation {
                                        duration: 220
                                        easing.type: Easing.OutCubic
                                    }
                                }
                                Behavior on opacity {
                                    NumberAnimation {
                                        duration: 180
                                        easing.type: Easing.OutCubic
                                    }
                                }

                                Column {
                                    id: subCol
                                    anchors.top: parent.top
                                    anchors.topMargin: mixerRoot.sc(6)
                                    width: parent.width
                                    spacing: mixerRoot.sc(5)

                                    Repeater {
                                        model: groupWrap.hasMultiple ? groupWrap.modelData.nodes : []

                                        Item {
                                            id: subRow
                                            required property var modelData
                                            width: parent.width
                                            height: mixerRoot.sc(20)

                                            readonly property string streamLabel: {
                                                let p = (modelData && modelData.properties) ? modelData.properties : ({});
                                                let mn = (p["media.name"] || "").trim();
                                                return mn !== "" ? mn : ("Stream " + modelData.id);
                                            }

                                            readonly property bool isMuted: {
                                                void (mixerRoot.volRev);
                                                return !!(modelData && modelData.audio && modelData.audio.muted);
                                            }

                                            readonly property real streamVol: {
                                                void (mixerRoot.volRev);
                                                if (modelData && modelData.audio && !isNaN(modelData.audio.volume)) {
                                                    return Math.max(0.0, Math.min(1.0, modelData.audio.volume));
                                                }
                                                return 0.0;
                                            }

                                            Rectangle {
                                                id: subMuteBox
                                                anchors.left: parent.left
                                                anchors.leftMargin: mixerRoot.sc(10)
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: mixerRoot.sc(18)
                                                height: mixerRoot.sc(18)
                                                radius: mixerRoot.sc(5)
                                                color: subRow.isMuted ? Theme.dangerSoft : (subMuteMouse.containsMouse ? Theme.raise2 : Theme.raise)

                                                Behavior on color {
                                                    ColorAnimation {
                                                        duration: 150
                                                    }
                                                }

                                                MediaIcon {
                                                    anchors.centerIn: parent
                                                    name: subRow.isMuted ? "spkOff" : "spkOn"
                                                    size: mixerRoot.sc(10)
                                                    color: subRow.isMuted ? Theme.danger : Theme.dim
                                                }

                                                MouseArea {
                                                    id: subMuteMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        if (subRow.modelData && subRow.modelData.audio) {
                                                            subRow.modelData.audio.muted = !subRow.isMuted;
                                                        }
                                                    }
                                                }
                                            }

                                            Text {
                                                id: subNameText
                                                anchors.left: subMuteBox.right
                                                anchors.leftMargin: mixerRoot.sc(6)
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: mixerRoot.sc(68)
                                                text: subRow.streamLabel
                                                color: Theme.dim
                                                font.family: Theme.fontUi
                                                font.pixelSize: mixerRoot.sc(10)
                                                font.weight: Font.Normal
                                                elide: Text.ElideRight
                                            }

                                            Item {
                                                id: subSliderWrap
                                                anchors.left: subNameText.right
                                                anchors.leftMargin: mixerRoot.sc(8)
                                                anchors.right: subPctText.left
                                                anchors.rightMargin: mixerRoot.sc(8)
                                                anchors.verticalCenter: parent.verticalCenter
                                                height: mixerRoot.sc(18)

                                                property bool dragging: false
                                                property real dragVal: subRow.streamVol
                                                readonly property real shownVal: dragging ? dragVal : subRow.streamVol
                                                readonly property real visualVal: subRow.isMuted ? 0.0 : shownVal
                                                readonly property int knobSize: mixerRoot.sc(8)

                                                Rectangle {
                                                    anchors.left: parent.left
                                                    anchors.right: parent.right
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    height: Math.max(3, mixerRoot.sc(4))
                                                    radius: height / 2.0
                                                    color: Theme.raise2

                                                    Rectangle {
                                                        width: Math.max(0, Math.min(parent.width, subSliderWrap.visualVal * parent.width))
                                                        height: parent.height
                                                        radius: parent.radius
                                                        color: subRow.isMuted ? Theme.dangerTrack : Theme.accent
                                                    }

                                                    Item {
                                                        width: subSliderWrap.knobSize
                                                        height: subSliderWrap.knobSize
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        x: Math.max(0, Math.min(parent.width, subSliderWrap.visualVal * parent.width)) - width / 2.0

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
                                                    function applyStreamVol(mx) {
                                                        let r = Math.max(0.0, Math.min(1.0, mx / Math.max(1, width)));
                                                        subSliderWrap.dragVal = r;
                                                        if (subRow.modelData && subRow.modelData.audio) {
                                                            subRow.modelData.audio.volume = r;
                                                            if (r > 0.0 && subRow.isMuted) {
                                                                subRow.modelData.audio.muted = false;
                                                            }
                                                        }
                                                    }
                                                    onPressed: mouse => {
                                                        subSliderWrap.dragging = true;
                                                        applyStreamVol(mouse.x);
                                                    }
                                                    onPositionChanged: mouse => {
                                                        if (pressed)
                                                            applyStreamVol(mouse.x);
                                                    }
                                                    onReleased: subSliderWrap.dragging = false
                                                    onCanceled: subSliderWrap.dragging = false
                                                }
                                            }

                                            Text {
                                                id: subPctText
                                                anchors.right: parent.right
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: mixerRoot.sc(32)
                                                horizontalAlignment: Text.AlignRight
                                                text: Math.round(subSliderWrap.shownVal * 100) + "%"
                                                color: subRow.isMuted ? Theme.danger : Theme.dim
                                                font.family: Theme.fontMono
                                                font.pixelSize: mixerRoot.sc(10)
                                                font.weight: Font.Normal
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Slim 4px scrollbar thumb matching board CSS
        Rectangle {
            visible: mixerFlick.contentHeight > mixerFlick.height
            anchors.right: parent.right
            width: 4
            radius: 2
            color: Theme.raise2
            height: Math.max(20, (mixerFlick.height / Math.max(1, mixerFlick.contentHeight)) * mixerFlick.height)
            y: (mixerFlick.contentY / Math.max(1, mixerFlick.contentHeight - mixerFlick.height)) * (mixerFlick.height - height)
        }
    }
}
