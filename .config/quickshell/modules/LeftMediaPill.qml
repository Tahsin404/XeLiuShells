// ~/.config/quickshell/modules/LeftMediaPill.qml
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import "../core"
import "../widgets/media"

Scope {
    id: mediaScope
    readonly property bool isExpanded: GlobalState.mediaExpanded

    // Tunable expanded panel scale (Rest & Hover stay 1.0x unchanged)
    readonly property real expandedScale: 1.15
    // [OPTIONAL FLAG] Flip to false to disable outer drop shadow without touching core morph
    readonly property bool enableOuterShadow: true

    IpcHandler {
        target: "media"
        function toggle(): void {
            if (GlobalState.isRecordingKeybind)
                return;
            GlobalState.mediaExpanded = !GlobalState.mediaExpanded;
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: pWin
            required property var modelData
            screen: modelData

            readonly property int baseExpandedWidth: Math.round(Math.max(304, Math.min(348, modelData.width * 0.22)))
            readonly property int expandedWidth: Math.min(modelData.width - 28, Math.round(baseExpandedWidth * mediaScope.expandedScale))
            readonly property int playingExpandedHeight: Math.round(488 * mediaScope.expandedScale)
            readonly property int idleExpandedHeight: Math.round(342 * mediaScope.expandedScale)
            readonly property int expandedHeight: Math.min(modelData.height - 40, mprisPlayer.hasPlayers ? playingExpandedHeight : idleExpandedHeight)

            // Padding to contain dual RectangularShadow (pad 60 right, 40 top, 80 bottom)
            readonly property int shadowPadH: 60
            readonly property int shadowPadTop: 40
            readonly property int shadowPadBottom: 80

            anchors {
                left: true
            }
            margins.left: 14

            color: "transparent"
            implicitWidth: expandedWidth + shadowPadH
            implicitHeight: Math.min(modelData.height, playingExpandedHeight + shadowPadBottom * 2)

            exclusionMode: ExclusionMode.Normal
            exclusiveZone: 40

            focusable: mediaScope.isExpanded

            HyprlandFocusGrab {
                windows: [pWin]
                active: mediaScope.isExpanded
                onCleared: {
                    if (GlobalState.mediaExpanded) {
                        GlobalState.closeAllPills();
                    }
                }
            }

            // Decoupled 92px hit-box mask prevents hover edge twitching when glass shrinks to 52px
            mask: Region {
                item: hitBox
            }

            // --- DUAL BOARD SHADOWS WITH INVERTED MULTIEFFECT INTERIOR CUTOUT ---
            Item {
                id: shadowHost
                visible: false
                x: visiblePill.x - pWin.shadowPadH
                y: visiblePill.y - pWin.shadowPadTop
                width: visiblePill.width + pWin.shadowPadH * 2
                height: visiblePill.height + pWin.shadowPadTop + pWin.shadowPadBottom

                Item {
                    x: pWin.shadowPadH
                    y: pWin.shadowPadTop
                    width: visiblePill.width
                    height: visiblePill.height

                    RectangularShadow {
                        anchors.fill: parent
                        offset: Qt.vector2d(0, 20)
                        radius: visiblePill.radius
                        blur: 52
                        spread: -14
                        color: Theme.shadowDeep
                    }

                    RectangularShadow {
                        anchors.fill: parent
                        offset: Qt.vector2d(0, 6)
                        radius: visiblePill.radius
                        blur: 18
                        spread: -6
                        color: Theme.shadowSoft
                    }
                }
            }

            ShaderEffectSource {
                id: shadowHoleMask
                sourceItem: Item {
                    width: shadowHost.width
                    height: shadowHost.height

                    Rectangle {
                        x: pWin.shadowPadH
                        y: pWin.shadowPadTop
                        width: visiblePill.width
                        height: visiblePill.height
                        radius: visiblePill.radius
                        color: "black"
                    }
                }
            }

            MultiEffect {
                id: outerShadowEffect
                visible: mediaScope.enableOuterShadow
                z: 0
                x: shadowHost.x
                y: shadowHost.y
                width: shadowHost.width
                height: shadowHost.height
                source: shadowHost
                maskEnabled: true
                maskInverted: true
                maskSource: shadowHoleMask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 0.0
            }

            Item {
                id: hitBox
                z: 1
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: visiblePill.width
                height: Math.max(92, visiblePill.height)

                WheelHandler {
                    enabled: !mediaScope.isExpanded
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: event => {
                        let delta = event.angleDelta.y > 0 ? 0.05 : -0.05;
                        let base = GlobalState.currentVolume >= 0.0 ? GlobalState.currentVolume : 0.0;
                        let next = Math.max(0.0, Math.min(1.0, base + delta));
                        GlobalState.currentVolume = next;
                        Backend.setVolume(next);
                        if (delta > 0 && next > 0.0 && GlobalState.volumeMuted) {
                            GlobalState.volumeMuted = false;
                            Backend.run("wpctl set-mute @DEFAULT_AUDIO_SINK@ 0");
                        }
                    }
                }

                MouseArea {
                    id: hitMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: mediaScope.isExpanded ? Qt.ArrowCursor : Qt.PointingHandCursor
                    onClicked: {
                        if (!mediaScope.isExpanded) {
                            GlobalState.mediaExpanded = true;
                            visiblePill.forceActiveFocus();
                        }
                    }
                }
            }

            Rectangle {
                id: visiblePill
                z: 2

                readonly property bool isHovered: !mediaScope.isExpanded && (hitMouse.containsMouse || hardwareControls.isSliderActive)

                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter

                width: mediaScope.isExpanded ? pWin.expandedWidth : (isHovered ? 254 : 34)
                height: mediaScope.isExpanded ? pWin.expandedHeight : (isHovered ? (GlobalState.hasBrightness ? 88 : 52) : 92)
                radius: mediaScope.isExpanded ? Math.round(Theme.radiusPanel * mediaScope.expandedScale) : (isHovered ? (GlobalState.hasBrightness ? Theme.radiusPopover : 26) : 17)

                color: Theme.glass
                clip: true
                focus: true

                Connections {
                    target: GlobalState
                    function onMediaExpandedChanged() {
                        if (GlobalState.mediaExpanded) {
                            visiblePill.forceActiveFocus();
                        }
                    }
                }

                Behavior on width {
                    NumberAnimation {
                        duration: mediaScope.isExpanded ? 360 : 320
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: [0.22, 1.0, 0.36, 1.0, 1.0, 1.0]
                    }
                }
                Behavior on height {
                    NumberAnimation {
                        duration: mediaScope.isExpanded ? 360 : 320
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: [0.22, 1.0, 0.36, 1.0, 1.0, 1.0]
                    }
                }
                Behavior on radius {
                    NumberAnimation {
                        duration: mediaScope.isExpanded ? 340 : 320
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: [0.22, 1.0, 0.36, 1.0, 1.0, 1.0]
                    }
                }

                Keys.onEscapePressed: event => {
                    GlobalState.closeAllPills();
                    event.accepted = true;
                }

                // Vertical Liquid Glass frost sheen
                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    gradient: Gradient {
                        GradientStop {
                            position: 0.0
                            color: Theme.glassFrostTop
                        }
                        GradientStop {
                            position: 0.46
                            color: "transparent"
                        }
                        GradientStop {
                            position: 1.0
                            color: Theme.glassFrostBottom
                        }
                    }
                }

                // 1. COLLAPSED & HOVERED STATE (1.0x)
                HardwareControls {
                    id: hardwareControls
                    anchors.fill: parent
                    isExpanded: mediaScope.isExpanded
                    isHovered: visiblePill.isHovered
                    isPlaying: mprisPlayer.isPlaying
                    hasPlayers: mprisPlayer.hasPlayers
                }

                // 2. EXPANDED STATE (scaled by mediaScope.expandedScale)
                MprisPlayer {
                    id: mprisPlayer
                    isExpanded: mediaScope.isExpanded
                    panelWidth: pWin.expandedWidth
                    scaleFactor: mediaScope.expandedScale
                }

                // 135deg specular 1px directional rim + top/bottom inset highlights
                Canvas {
                    id: rimCanvas
                    z: 10
                    anchors.fill: parent
                    antialiasing: true

                    property real rw: width
                    property real rh: height
                    property real rr: visiblePill.radius
                    property bool hovered: visiblePill.isHovered

                    onRwChanged: requestPaint()
                    onRhChanged: requestPaint()
                    onRrChanged: requestPaint()
                    onHoveredChanged: requestPaint()

                    Connections {
                        target: Theme
                        function onTextMainChanged() {
                            rimCanvas.requestPaint();
                        }
                        function onBgBaseChanged() {
                            rimCanvas.requestPaint();
                        }
                        function onIsDarkChanged() {
                            rimCanvas.requestPaint();
                        }
                    }

                    onPaint: {
                        let ctx = getContext("2d");
                        ctx.reset();
                        ctx.clearRect(0, 0, width, height);
                        if (width <= 2 || height <= 2)
                            return;

                        let r = Math.min(rr, width / 2.0, height / 2.0);

                        // Top & bottom 1px inset highlights clipped to rounded interior
                        ctx.save();
                        ctx.beginPath();
                        ctx.roundedRect(0.5, 0.5, width - 1.0, height - 1.0, r, r);
                        ctx.clip();

                        ctx.beginPath();
                        ctx.moveTo(0, 1.0);
                        ctx.lineTo(width, 1.0);
                        ctx.strokeStyle = Theme.glassInsetTop;
                        ctx.lineWidth = 1.0;
                        ctx.stroke();

                        ctx.beginPath();
                        ctx.moveTo(0, height - 1.0);
                        ctx.lineTo(width, height - 1.0);
                        ctx.strokeStyle = Theme.glassInsetBottom;
                        ctx.lineWidth = 1.0;
                        ctx.stroke();
                        ctx.restore();

                        // 135deg specular directional rim (1px)
                        let grad = ctx.createLinearGradient(0, 0, width, height);
                        grad.addColorStop(0.0, hovered ? Theme.rimHover : Theme.rimTop);
                        grad.addColorStop(0.46, Theme.rimMid);
                        grad.addColorStop(1.0, Theme.rimBottom);

                        ctx.beginPath();
                        ctx.roundedRect(0.5, 0.5, width - 1.0, height - 1.0, Math.max(0, r - 0.5), Math.max(0, r - 0.5));
                        ctx.strokeStyle = grad;
                        ctx.lineWidth = 1.0;
                        ctx.stroke();
                    }
                }
            }
        }
    }
}
