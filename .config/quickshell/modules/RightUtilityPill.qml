// ~/.config/quickshell/modules/RightUtilityPill.qml
import QtQuick
import "../core"
import "../components"
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick.Effects
import "../widgets/utility"

Scope {
    id: utilityScope
    property bool isExpanded: GlobalState.utilityExpanded
    onIsExpandedChanged: {
        if (GlobalState.utilityExpanded !== isExpanded) {
            GlobalState.utilityExpanded = isExpanded;
        }
        if (isExpanded) {
            Backend.refreshUtilityStates();
        }
    }

    Connections {
        target: GlobalState
        function onUtilityExpandedChanged() {
            if (utilityScope.isExpanded !== GlobalState.utilityExpanded) {
                utilityScope.isExpanded = GlobalState.utilityExpanded;
            }
        }
    }

    // Passively listens to the continuous bash stream
    Process {
        id: hwMonitor
        command: ["bash", "-c", "$HOME/.config/quickshell/scripts/hardware.sh"]

        // Automatically kills the bash script when you close the widget
        running: utilityScope.isExpanded

        // Quickshell’s native way to read a continuous terminal stream
        stdout: SplitParser {
            onRead: data => {
                let parts = data.trim().split(" ");
                if (parts.length === 3) {
                    GlobalState.cpuLevel = parseFloat(parts[0]);
                    GlobalState.ramLevel = parseFloat(parts[1]);
                    GlobalState.gpuLevel = parseFloat(parts[2]);
                }
            }
        }
    }

    IpcHandler {
        target: "utility"
        function toggle(): void {
            if (GlobalState.isRecordingKeybind)
                return;
            GlobalState.utilityExpanded = !GlobalState.utilityExpanded;
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: pWin
            required property var modelData
            screen: modelData

            anchors {
                right: true
            }
            margins.right: 10

            color: "transparent"

            implicitWidth: modelData.width
            implicitHeight: modelData.height

            exclusionMode: ExclusionMode.Normal
            exclusiveZone: 40

            focusable: utilityScope.isExpanded

            HyprlandFocusGrab {
                windows: [pWin]
                active: utilityScope.isExpanded
            }

            mask: Region {
                item: visiblePill
            }

            Rectangle {
                id: visiblePill
                property bool isHovered: mouseArea.containsMouse || trayStrip.isInteracting
                onIsHoveredChanged: {
                    if (isHovered) {
                        Backend.refreshUtilityStates();
                    }
                }

                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter

                width: utilityScope.isExpanded ? 360 : (isHovered ? 160 : 40)
                height: utilityScope.isExpanded ? 750 : (isHovered ? (280 + (trayStrip.hasItems ? (trayStrip.implicitHeight + 12) : 0)) : 90)

                color: Theme.bgBase
                border.width: 2
                border.color: Theme.border
                radius: Theme.radiusPill
                clip: true
                focus: true

                Connections {
                    target: GlobalState
                    function onUtilityExpandedChanged() {
                        if (GlobalState.utilityExpanded) {
                            visiblePill.forceActiveFocus();
                        }
                    }
                }

                Behavior on width {
                    NumberAnimation {
                        duration: 350
                        easing.type: Easing.OutBack
                    }
                }
                Behavior on height {
                    NumberAnimation {
                        duration: 350
                        easing.type: Easing.OutBack
                    }
                }

                MouseArea {
                    id: mouseArea
                    anchors.fill: parent
                    hoverEnabled: true

                    cursorShape: utilityScope.isExpanded ? Qt.ArrowCursor : Qt.PointingHandCursor

                    onClicked: {
                        if (!utilityScope.isExpanded) {
                            GlobalState.utilityExpanded = true;
                            visiblePill.forceActiveFocus();
                        }
                    }
                }

                Keys.onEscapePressed: event => {
                    GlobalState.closeAllPills();
                    event.accepted = true;
                }

                // ---------------------------------------------------------
                // STATE 1 & 2: COLLAPSED AND HOVERED (With Handle)
                // ---------------------------------------------------------
                Item {
                    anchors.fill: parent

                    opacity: utilityScope.isExpanded ? 0 : 1
                    Behavior on opacity {
                        NumberAnimation {
                            duration: 200
                        }
                    }

                    // Static Inner Pill Indicator (Handle)
                    Item {
                        id: rightHandle
                        width: 40
                        height: 90
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter

                        Rectangle {
                            anchors.centerIn: parent
                            width: 12
                            height: 56
                            radius: 5
                            color: (visiblePill.isHovered ? "transparent" : Theme.accent)
                        }
                    }

                    Item {
                        anchors.right: rightHandle.right
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.leftMargin: 15
                        anchors.rightMargin: 15
                        anchors.topMargin: 20
                        anchors.bottomMargin: 20

                        opacity: (visiblePill.isHovered && !utilityScope.isExpanded) ? 1 : 0
                        Behavior on opacity {
                            NumberAnimation {
                                duration: 250
                            }
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            spacing: 12

                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                QuickSettingsGrid {}
                            }

                            SystemTrayStrip {
                                id: trayStrip
                                Layout.fillWidth: true
                                Layout.preferredHeight: implicitHeight
                            }
                        }
                    }
                }

                // ---------------------------------------------------------
                // STATE 3: EXPANDED CONTROLS
                // ---------------------------------------------------------
                Item {
                    anchors.fill: parent
                    opacity: utilityScope.isExpanded ? 1 : 0
                    visible: opacity > 0

                    Column {
                        anchors.fill: parent
                        anchors.margins: 25
                        spacing: 20

                        PowerAndBattery {}
                        NotificationCenter {}
                        HardwareMonitors {}
                    }

                    Behavior on opacity {
                        SequentialAnimation {
                            PauseAnimation {
                                duration: utilityScope.isExpanded ? 150 : 0
                            }
                            NumberAnimation {
                                duration: 250
                            }
                        }
                    }
                }
            }
        }
    }
}
