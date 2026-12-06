// ~/.config/quickshell/widgets/utility/SystemTrayStrip.qml
import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Services.Mpris
import "../../core"

Item {
    id: root
    property string hoveredLabel: ""

    // Exposed so RightUtilityPill can lock hover open while interacting with icons or context menus
    readonly property int itemCount: SystemTray.items.values.length
    readonly property bool hasItems: itemCount > 0
    property int openMenuCount: 0
    property int hoveredCount: 0
    readonly property bool isInteracting: openMenuCount > 0 || hoveredCount > 0

    implicitHeight: hasItems ? (divider.height + trayLabel.height + trayFlow.implicitHeight + 14) : 0
    visible: hasItems

    Rectangle {
        id: divider
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 1
        color: Theme.bgHover
    }
    Text {
        id: trayLabel
        anchors.top: divider.bottom
        anchors.topMargin: 5
        anchors.left: parent.left
        anchors.right: parent.right
        height: 14
        text: root.hoveredLabel !== "" ? root.hoveredLabel : "Tray"
        color: root.hoveredLabel !== "" ? Theme.textMain : Theme.textMuted
        font.family: Theme.fontName
        font.pixelSize: 11
        elide: Text.ElideRight
    }

    Flow {
        id: trayFlow
        anchors.top: trayLabel.bottom
        anchors.topMargin: 6
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 6

        Repeater {
            model: SystemTray.items

            Rectangle {
                id: trayBtn
                required property SystemTrayItem modelData

                width: 28
                height: 28
                radius: 8
                color: trayMouse.pressed ? Theme.accent : (trayMouse.containsMouse ? Theme.bgHover : Theme.bgDark)
                border.width: trayMenu.visible ? 1 : 0
                border.color: Theme.accent

                Behavior on color {
                    ColorAnimation {
                        duration: 120
                    }
                }

                Image {
                    anchors.centerIn: parent
                    width: 18
                    height: 18
                    source: trayBtn.modelData ? trayBtn.modelData.icon : ""
                    sourceSize.width: 18
                    sourceSize.height: 18
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    asynchronous: true
                }

                QsMenuAnchor {
                    id: trayMenu
                    menu: trayBtn.modelData ? trayBtn.modelData.menu : null
                    anchor.item: trayBtn
                    anchor.edges: Edges.Left
                    anchor.gravity: Edges.Left

                    onVisibleChanged: {
                        root.openMenuCount += visible ? 1 : -1;
                        if (root.openMenuCount < 0)
                            root.openMenuCount = 0;
                    }
                }

                MouseArea {
                    id: trayMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

                    onContainsMouseChanged: {
                        root.hoveredCount += containsMouse ? 1 : -1;
                        if (root.hoveredCount < 0)
                            root.hoveredCount = 0;
                        if (containsMouse && trayBtn.modelData) {
                            root.hoveredLabel = trayBtn.modelData.tooltipTitle || trayBtn.modelData.title || trayBtn.modelData.id || "";
                        } else if (root.hoveredCount === 0) {
                            root.hoveredLabel = "";
                        }
                    }

                    onClicked: mouse => {
                        if (!trayBtn.modelData)
                            return;
                        let item = trayBtn.modelData;

                        if (mouse.button === Qt.RightButton) {
                            if (item.hasMenu && item.menu) {
                                if (trayMenu.visible)
                                    trayMenu.close();
                                else
                                    trayMenu.open();
                            }
                        } else if (mouse.button === Qt.MiddleButton) {
                            item.secondaryActivate();
                        } else {
                            if (item.onlyMenu && item.hasMenu && item.menu) {
                                if (trayMenu.visible)
                                    trayMenu.close();
                                else
                                    trayMenu.open();
                            } else {
                                item.activate();
                                // Generic fallback for media apps (e.g. Spotify) that ignore StatusNotifier Activate()
                                let idLower = (item.id || "").toLowerCase();
                                let titleLower = (item.title || "").toLowerCase();
                                for (let i = 0; i < Mpris.players.values.length; i++) {
                                    let p = Mpris.players.values[i];
                                    let pName = ((p.identity || "") + " " + (p.desktopEntry || "") + " " + (p.dbusName || "")).toLowerCase();
                                    let matched = (titleLower !== "" && pName.includes(titleLower)) || (idLower !== "" && pName.includes(idLower.split("-")[0]));
                                    if (matched) {
                                        if (p.canRaise)
                                            p.raise();
                                        break;
                                    }
                                }
                            }
                        }
                    }
                }

                Component.onDestruction: {
                    if (trayMenu.visible && root.openMenuCount > 0)
                        root.openMenuCount -= 1;
                    if (trayMouse.containsMouse && root.hoveredCount > 0)
                        root.hoveredCount -= 1;
                }
            }
        }
    }
}
