// ~/.config/quickshell/widgets/media/HardwareControls.qml
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../core"

Item {
    id: root
    property bool isExpanded: false
    property bool isHovered: false
    property bool compactMode: false

    readonly property bool enableMuteButton: true
    readonly property bool enableMutedHandleTint: true
    readonly property bool enableHandleWheelVolume: true

    // Allows the parent wrapper to know if a slider is actively being dragged
    property bool isSliderActive: root.compactMode ? (compactVolSlider.pressed || compactVolSlider.hovered || compactMuteMouse.containsMouse || (GlobalState.hasBrightness && (compactBrightSlider.pressed || compactBrightSlider.hovered))) : (volSlider.pressed || volSlider.hovered || volMuteMouse.containsMouse || (GlobalState.hasBrightness && (brightSlider.pressed || brightSlider.hovered)))

    opacity: isExpanded ? 0 : 1
    Behavior on opacity {
        NumberAnimation {
            duration: 200
        }
    }

    Item {
        id: leftHandle
        width: 40
        height: parent.height
        anchors.left: parent.left

        Rectangle {
            anchors.centerIn: parent
            width: 12
            height: 56
            radius: 5
            color: root.isHovered ? "transparent" : ((root.enableMutedHandleTint && GlobalState.volumeMuted) ? Theme.error : Theme.accent)
        }

        WheelHandler {
            enabled: root.enableHandleWheelVolume && !root.isExpanded
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                let delta = event.angleDelta.y > 0 ? 0.05 : -0.05;
                let base = GlobalState.currentVolume >= 0.0 ? GlobalState.currentVolume : 0.0;
                let next = Math.max(0.0, Math.min(1.0, base + delta));
                GlobalState.currentVolume = next;
                Backend.setVolume(next);
            }
        }
    }

    Item {
        anchors.left: leftHandle.right
        anchors.right: parent.right
        anchors.rightMargin: 25
        anchors.verticalCenter: parent.verticalCenter
        height: parent.height
        visible: !root.compactMode

        opacity: root.isHovered ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: 250
            }
        }

        RowLayout {
            anchors.centerIn: parent
            height: parent.height - 30
            spacing: 40

            // VOLUME SLIDER
            ColumnLayout {
                Layout.fillHeight: true
                spacing: 15

                Slider {
                    id: volSlider
                    Layout.fillHeight: true
                    Layout.alignment: Qt.AlignHCenter
                    orientation: Qt.Vertical
                    from: 0
                    to: 1
                    topPadding: 15
                    bottomPadding: 15

                    value: Math.max(0.0, GlobalState.currentVolume)

                    Connections {
                        target: GlobalState
                        function onCurrentVolumeChanged() {
                            if (!volSlider.pressed && GlobalState.currentVolume >= 0.0) {
                                volSlider.value = GlobalState.currentVolume;
                            }
                        }
                    }

                    //2. Write to the system only on user interaction
                    onMoved: {
                        GlobalState.currentVolume = value;
                        Backend.setVolume(value);
                    }

                    // RESTORED: Thick pill background with inner groove
                    background: Rectangle {
                        x: volSlider.leftPadding + (volSlider.availableWidth - width) / 2
                        y: 0
                        implicitWidth: 46
                        implicitHeight: 150
                        width: implicitWidth
                        height: volSlider.height
                        radius: width / 2
                        color: Theme.bgDark

                        Rectangle {
                            anchors.centerIn: parent
                            width: 16
                            height: volSlider.availableHeight
                            radius: width / 2
                            color: Theme.bgBase

                            Rectangle {
                                width: parent.width
                                height: volSlider.position * parent.height
                                color: Theme.textMain
                                radius: width / 2
                                anchors.bottom: parent.bottom
                            }
                        }
                    }

                    handle: Rectangle {
                        x: volSlider.leftPadding + (volSlider.availableWidth - width) / 2
                        y: volSlider.topPadding + volSlider.visualPosition * (volSlider.availableHeight - height)
                        implicitWidth: 24
                        implicitHeight: 24
                        radius: 12
                        color: volSlider.pressed ? Theme.accent : Theme.textMain
                        border.color: Theme.bgDark
                        border.width: 2
                    }
                }

                // RESTORED: Bottom Icon Container
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    width: 46
                    height: 46
                    radius: 23
                    color: Theme.bgDark
                    border.color: (root.enableMuteButton && GlobalState.volumeMuted) ? Theme.error : Theme.accent
                    border.width: 2

                    Text {
                        anchors.centerIn: parent
                        text: (root.enableMuteButton && GlobalState.volumeMuted) ? "" : ""
                        color: (root.enableMuteButton && GlobalState.volumeMuted) ? Theme.error : Theme.textMain
                        font.family: Theme.fontName
                        font.pixelSize: 18
                    }

                    MouseArea {
                        id: volMuteMouse
                        anchors.fill: parent
                        enabled: root.enableMuteButton && root.isHovered && !root.isExpanded
                        hoverEnabled: root.enableMuteButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Backend.run("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle")
                    }
                }
            }

            // BRIGHTNESS SLIDER
            ColumnLayout {
                Layout.fillHeight: true
                spacing: 15
                visible: GlobalState.hasBrightness

                Slider {
                    id: brightSlider
                    Layout.fillHeight: true
                    Layout.alignment: Qt.AlignHCenter
                    orientation: Qt.Vertical
                    from: 0
                    to: 1
                    value: GlobalState.currentBrightness
                    enabled: GlobalState.hasBrightness

                    topPadding: 15
                    bottomPadding: 15

                    onMoved: Backend.setBrightness(Math.round(value * 100) + "%")

                    // RESTORED: Thick pill background with inner groove
                    background: Rectangle {
                        x: brightSlider.leftPadding + (brightSlider.availableWidth - width) / 2
                        y: 0
                        implicitWidth: 46
                        implicitHeight: 150
                        width: implicitWidth
                        height: brightSlider.height
                        radius: width / 2
                        color: Theme.bgDark

                        Rectangle {
                            anchors.centerIn: parent
                            width: 16
                            height: brightSlider.availableHeight
                            radius: width / 2
                            color: Theme.bgBase

                            Rectangle {
                                width: parent.width
                                height: brightSlider.position * parent.height
                                color: Theme.textMain
                                radius: width / 2
                                anchors.bottom: parent.bottom
                            }
                        }
                    }

                    handle: Rectangle {
                        x: brightSlider.leftPadding + (brightSlider.availableWidth - width) / 2
                        y: brightSlider.topPadding + brightSlider.visualPosition * (brightSlider.availableHeight - height)
                        implicitWidth: 24
                        implicitHeight: 24
                        radius: 12
                        color: brightSlider.pressed ? Theme.accent : Theme.textMain
                        border.color: Theme.bgDark
                        border.width: 2
                    }
                }

                // RESTORED: Bottom Icon Container
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    width: 46
                    height: 46
                    radius: 23
                    color: Theme.bgDark
                    border.color: Theme.accent
                    border.width: 2

                    Text {
                        anchors.centerIn: parent
                        text: ""
                        color: Theme.textMain
                        font.family: Theme.fontName
                        font.pixelSize: 18
                    }
                }
            }
        }
    }

    // [OPTIONAL: Compact Horizontal Hover Layout]
    Item {
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        visible: root.compactMode

        opacity: root.isHovered ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: 250
            }
        }

        ColumnLayout {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            spacing: 12

            // COMPACT VOLUME ROW
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Rectangle {
                    Layout.preferredWidth: 36
                    Layout.preferredHeight: 36
                    radius: 18
                    color: Theme.bgDark
                    border.color: (root.enableMuteButton && GlobalState.volumeMuted) ? Theme.error : Theme.accent
                    border.width: 2

                    Text {
                        anchors.centerIn: parent
                        text: (root.enableMuteButton && GlobalState.volumeMuted) ? "" : ""
                        color: (root.enableMuteButton && GlobalState.volumeMuted) ? Theme.error : Theme.textMain
                        font.family: Theme.fontName
                        font.pixelSize: 15
                    }

                    // [OPTIONAL: Clickable Mute Button (Compact)]
                    MouseArea {
                        id: compactMuteMouse
                        anchors.fill: parent
                        enabled: root.enableMuteButton && root.isHovered && !root.isExpanded
                        hoverEnabled: root.enableMuteButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Backend.run("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle")
                    }
                }

                Slider {
                    id: compactVolSlider
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    orientation: Qt.Horizontal
                    from: 0
                    to: 1
                    leftPadding: 6
                    rightPadding: 6
                    value: Math.max(0.0, GlobalState.currentVolume)

                    Connections {
                        target: GlobalState
                        function onCurrentVolumeChanged() {
                            if (!compactVolSlider.pressed && GlobalState.currentVolume >= 0.0) {
                                compactVolSlider.value = GlobalState.currentVolume;
                            }
                        }
                    }

                    onMoved: {
                        GlobalState.currentVolume = value;
                        Backend.setVolume(value);
                    }

                    background: Rectangle {
                        x: compactVolSlider.leftPadding
                        y: compactVolSlider.topPadding + (compactVolSlider.availableHeight - height) / 2
                        width: compactVolSlider.availableWidth
                        height: 10
                        radius: 5
                        color: Theme.bgDark

                        Rectangle {
                            width: compactVolSlider.visualPosition * parent.width
                            height: parent.height
                            radius: 5
                            color: (root.enableMuteButton && GlobalState.volumeMuted) ? Theme.textMuted : Theme.textMain
                        }
                    }

                    handle: Rectangle {
                        x: compactVolSlider.leftPadding + compactVolSlider.visualPosition * (compactVolSlider.availableWidth - width)
                        y: compactVolSlider.topPadding + (compactVolSlider.availableHeight - height) / 2
                        implicitWidth: 18
                        implicitHeight: 18
                        radius: 9
                        color: compactVolSlider.pressed ? Theme.accent : Theme.textMain
                        border.color: Theme.bgDark
                        border.width: 2
                    }
                }

                Text {
                    Layout.preferredWidth: 38
                    horizontalAlignment: Text.AlignRight
                    text: Math.round(compactVolSlider.value * 100) + "%"
                    color: (root.enableMuteButton && GlobalState.volumeMuted) ? Theme.textMuted : Theme.textMain
                    font.family: Theme.fontName
                    font.pixelSize: 12
                    font.bold: true
                }
            }

            // COMPACT BRIGHTNESS ROW (Laptops only)
            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                visible: GlobalState.hasBrightness

                Rectangle {
                    Layout.preferredWidth: 36
                    Layout.preferredHeight: 36
                    radius: 18
                    color: Theme.bgDark
                    border.color: Theme.accent
                    border.width: 2

                    Text {
                        anchors.centerIn: parent
                        text: ""
                        color: Theme.textMain
                        font.family: Theme.fontName
                        font.pixelSize: 15
                    }
                }

                Slider {
                    id: compactBrightSlider
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    orientation: Qt.Horizontal
                    from: 0
                    to: 1
                    leftPadding: 6
                    rightPadding: 6
                    value: GlobalState.currentBrightness
                    enabled: GlobalState.hasBrightness

                    onMoved: Backend.setBrightness(Math.round(value * 100) + "%")

                    background: Rectangle {
                        x: compactBrightSlider.leftPadding
                        y: compactBrightSlider.topPadding + (compactBrightSlider.availableHeight - height) / 2
                        width: compactBrightSlider.availableWidth
                        height: 10
                        radius: 5
                        color: Theme.bgDark

                        Rectangle {
                            width: compactBrightSlider.visualPosition * parent.width
                            height: parent.height
                            radius: 5
                            color: Theme.textMain
                        }
                    }

                    handle: Rectangle {
                        x: compactBrightSlider.leftPadding + compactBrightSlider.visualPosition * (compactBrightSlider.availableWidth - width)
                        y: compactBrightSlider.topPadding + (compactBrightSlider.availableHeight - height) / 2
                        implicitWidth: 18
                        implicitHeight: 18
                        radius: 9
                        color: compactBrightSlider.pressed ? Theme.accent : Theme.textMain
                        border.color: Theme.bgDark
                        border.width: 2
                    }
                }

                Text {
                    Layout.preferredWidth: 38
                    horizontalAlignment: Text.AlignRight
                    text: Math.round(compactBrightSlider.value * 100) + "%"
                    color: Theme.textMain
                    font.family: Theme.fontName
                    font.pixelSize: 12
                    font.bold: true
                }
            }
        }
    }
}
