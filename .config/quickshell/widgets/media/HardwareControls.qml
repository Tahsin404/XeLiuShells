// ~/.config/quickshell/widgets/media/HardwareControls.qml
import QtQuick
import QtQuick.Effects
import "../../core"

Item {
    id: root

    property bool isExpanded: false
    property bool isHovered: false
    property bool isPlaying: false
    property bool hasPlayers: false

    readonly property bool effectiveMuted: GlobalState.volumeMuted || (GlobalState.currentVolume >= 0.0 && Math.round(GlobalState.currentVolume * 100) === 0)
    readonly property real shownVol: hoverVolSlider.dragging ? hoverVolSlider.dragVal : Math.max(0.0, GlobalState.currentVolume)
    readonly property real visualVolRatio: effectiveMuted ? 0.0 : shownVol

    // Keeps parent hover open while interacting with hover controls
    readonly property bool isSliderActive: hoverVolSlider.dragging || hoverVolMouse.containsMouse || hoverMuteMouse.containsMouse || (GlobalState.hasBrightness && (hoverBrightSlider.dragging || hoverBrightMouse.containsMouse))

    // --- LAYER A: REST 3-ICON STACK (34x92 — unchanged 1.0x) ---
    Item {
        id: restLayer
        width: 34
        height: 92
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter

        opacity: (root.isHovered || root.isExpanded) ? 0.0 : 1.0
        visible: opacity > 0.0

        Behavior on opacity {
            SequentialAnimation {
                PauseAnimation {
                    duration: (root.isHovered || root.isExpanded) ? 0 : 90
                }
                NumberAnimation {
                    duration: (root.isHovered || root.isExpanded) ? 90 : 140
                }
            }
        }

        // Top: Music note (accent when playing)
        MediaIcon {
            anchors.top: parent.top
            anchors.topMargin: 13
            anchors.horizontalCenter: parent.horizontalCenter
            name: "note"
            size: 14
            color: (root.isPlaying && root.hasPlayers) ? Theme.accent : Theme.dim
        }

        // Middle: 3 alternating EQ bars matching board periods & phase offsets
        Item {
            id: eqBox
            anchors.centerIn: parent
            width: 11
            height: 12

            readonly property bool eqActive: root.isPlaying && root.hasPlayers && !root.effectiveMuted
            property real elapsed: 0.0

            function triPulse(t, period, offset, peakFrac, minH, maxH) {
                let u = ((t - offset) % period + period) % period / period;
                let norm = u < peakFrac ? (u / peakFrac) : ((1.0 - u) / (1.0 - peakFrac));
                let eased = 0.5 - 0.5 * Math.cos(norm * Math.PI);
                return minH + (maxH - minH) * eased;
            }

            FrameAnimation {
                running: eqBox.eqActive && !root.isHovered && !root.isExpanded
                onTriggered: eqBox.elapsed += Math.min(0.05, frameTime)
            }

            Rectangle {
                x: 0
                anchors.bottom: parent.bottom
                width: 2
                radius: 1
                color: eqBox.eqActive ? Theme.accent : Theme.dim
                height: eqBox.eqActive ? eqBox.triPulse(eqBox.elapsed, 0.92, 0.0, 0.50, 3.0, 10.0) : 3.0
                Behavior on height {
                    enabled: !eqBox.eqActive
                    NumberAnimation {
                        duration: 220
                    }
                }
            }

            Rectangle {
                x: 4.5
                anchors.bottom: parent.bottom
                width: 2
                radius: 1
                color: eqBox.eqActive ? Theme.accent : Theme.dim
                height: eqBox.eqActive ? eqBox.triPulse(eqBox.elapsed, 1.08, -0.36, 0.45, 4.0, 12.0) : 3.0
                Behavior on height {
                    enabled: !eqBox.eqActive
                    NumberAnimation {
                        duration: 220
                    }
                }
            }

            Rectangle {
                x: 9
                anchors.bottom: parent.bottom
                width: 2
                radius: 1
                color: eqBox.eqActive ? Theme.accent : Theme.dim
                height: eqBox.eqActive ? eqBox.triPulse(eqBox.elapsed, 0.86, -0.68, 0.55, 3.0, 8.0) : 3.0
                Behavior on height {
                    enabled: !eqBox.eqActive
                    NumberAnimation {
                        duration: 220
                    }
                }
            }
        }

        // Bottom: Speaker (danger + slashed when muted)
        MediaIcon {
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 13
            anchors.horizontalCenter: parent.horizontalCenter
            name: root.effectiveMuted ? "spkOff" : "spkOn"
            size: 14
            color: root.effectiveMuted ? Theme.danger : Theme.fg
            opacity: root.effectiveMuted ? 1.0 : 0.85
        }
    }

    // --- LAYER B: HOVER HORIZONTAL AUDIO PILL (254x52 desktop; 254x88 laptop UNVERIFIED — unchanged 1.0x) ---
    Item {
        id: hoverLayer
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: 254
        height: GlobalState.hasBrightness ? 88 : 52

        opacity: (root.isHovered && !root.isExpanded) ? 1.0 : 0.0
        visible: opacity > 0.0

        Behavior on opacity {
            SequentialAnimation {
                PauseAnimation {
                    duration: (root.isHovered && !root.isExpanded) ? 90 : 0
                }
                NumberAnimation {
                    duration: (root.isHovered && !root.isExpanded) ? 160 : 100
                }
            }
        }

        Column {
            anchors.left: parent.left
            anchors.leftMargin: 9
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            // Row 1: Volume (exact board geometry)
            Item {
                width: parent.width
                height: 34

                Rectangle {
                    id: hoverMuteBtn
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: 34
                    height: 34
                    radius: 17
                    color: root.effectiveMuted ? Theme.dangerSoft : (hoverMuteMouse.containsMouse ? Theme.raise2 : Theme.raise)

                    Behavior on color {
                        ColorAnimation {
                            duration: 150
                        }
                    }

                    MediaIcon {
                        anchors.centerIn: parent
                        name: root.effectiveMuted ? "spkOff" : "spkOn"
                        size: 15
                        color: root.effectiveMuted ? Theme.danger : Theme.fg
                    }

                    MouseArea {
                        id: hoverMuteMouse
                        anchors.fill: parent
                        enabled: root.isHovered && !root.isExpanded
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Backend.run("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle")
                    }
                }

                Item {
                    id: hoverVolSlider
                    anchors.left: hoverMuteBtn.right
                    anchors.leftMargin: 10
                    anchors.right: hoverVolPct.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    height: 26

                    property bool dragging: false
                    property real dragVal: Math.max(0.0, GlobalState.currentVolume)

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: 5
                        radius: 2.5
                        color: Theme.raise2

                        Rectangle {
                            width: Math.max(0, Math.min(parent.width, root.visualVolRatio * parent.width))
                            height: parent.height
                            radius: 2.5
                            color: root.effectiveMuted ? Theme.dangerTrack : Theme.accent
                        }

                        Item {
                            width: 12
                            height: 12
                            anchors.verticalCenter: parent.verticalCenter
                            x: Math.max(0, Math.min(parent.width, root.visualVolRatio * parent.width)) - 6

                            RectangularShadow {
                                anchors.fill: parent
                                offset: Qt.vector2d(0, 2)
                                radius: 6
                                blur: 6
                                spread: 0
                                color: Theme.thumbShadow
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: 6
                                color: Theme.fg
                            }
                        }
                    }

                    MouseArea {
                        id: hoverVolMouse
                        anchors.fill: parent
                        enabled: root.isHovered && !root.isExpanded
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor

                        function applyVol(mx) {
                            let r = Math.max(0.0, Math.min(1.0, mx / Math.max(1, width)));
                            hoverVolSlider.dragVal = r;
                            GlobalState.currentVolume = r;
                            Backend.setVolume(r);
                            if (r > 0.0 && GlobalState.volumeMuted) {
                                GlobalState.volumeMuted = false;
                                Backend.run("wpctl set-mute @DEFAULT_AUDIO_SINK@ 0");
                            }
                        }

                        onPressed: mouse => {
                            hoverVolSlider.dragging = true;
                            applyVol(mouse.x);
                        }
                        onPositionChanged: mouse => {
                            if (pressed)
                                applyVol(mouse.x);
                        }
                        onReleased: hoverVolSlider.dragging = false
                        onCanceled: hoverVolSlider.dragging = false
                    }
                }

                Text {
                    id: hoverVolPct
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 34
                    horizontalAlignment: Text.AlignRight
                    text: Math.round(root.shownVol * 100) + "%"
                    color: root.effectiveMuted ? Theme.danger : Theme.fg
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                    font.weight: Font.Normal
                }
            }

            // Row 2: Brightness (Laptops only — UNVERIFIED on desktop)
            Item {
                width: parent.width
                height: 30
                visible: GlobalState.hasBrightness

                Rectangle {
                    id: hoverBrightIcon
                    anchors.left: parent.left
                    anchors.leftMargin: 2
                    anchors.verticalCenter: parent.verticalCenter
                    width: 30
                    height: 30
                    radius: 15
                    color: Theme.raise

                    MediaIcon {
                        anchors.centerIn: parent
                        name: "sun"
                        size: 14
                        color: Theme.fg
                    }
                }

                Item {
                    id: hoverBrightSlider
                    anchors.left: hoverBrightIcon.right
                    anchors.leftMargin: 12
                    anchors.right: hoverBrightPct.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    height: 24

                    property bool dragging: false
                    property real dragVal: GlobalState.currentBrightness
                    readonly property real shownVal: dragging ? dragVal : GlobalState.currentBrightness

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: 5
                        radius: 2.5
                        color: Theme.raise2

                        Rectangle {
                            width: Math.max(0, Math.min(parent.width, hoverBrightSlider.shownVal * parent.width))
                            height: parent.height
                            radius: 2.5
                            color: Theme.accent
                        }

                        Item {
                            width: 12
                            height: 12
                            anchors.verticalCenter: parent.verticalCenter
                            x: Math.max(0, Math.min(parent.width, hoverBrightSlider.shownVal * parent.width)) - 6

                            RectangularShadow {
                                anchors.fill: parent
                                offset: Qt.vector2d(0, 2)
                                radius: 6
                                blur: 6
                                spread: 0
                                color: Theme.thumbShadow
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: 6
                                color: Theme.fg
                            }
                        }
                    }

                    MouseArea {
                        id: hoverBrightMouse
                        anchors.fill: parent
                        enabled: GlobalState.hasBrightness && root.isHovered && !root.isExpanded
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor

                        function applyBright(mx) {
                            let r = Math.max(0.0, Math.min(1.0, mx / Math.max(1, width)));
                            hoverBrightSlider.dragVal = r;
                            GlobalState.currentBrightness = r;
                            Backend.setBrightness(Math.round(r * 100) + "%");
                        }

                        onPressed: mouse => {
                            hoverBrightSlider.dragging = true;
                            applyBright(mouse.x);
                        }
                        onPositionChanged: mouse => {
                            if (pressed)
                                applyBright(mouse.x);
                        }
                        onReleased: hoverBrightSlider.dragging = false
                        onCanceled: hoverBrightSlider.dragging = false
                    }
                }

                Text {
                    id: hoverBrightPct
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 34
                    horizontalAlignment: Text.AlignRight
                    text: Math.round(hoverBrightSlider.shownVal * 100) + "%"
                    color: Theme.fg
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                    font.weight: Font.Normal
                }
            }
        }
    }
}
