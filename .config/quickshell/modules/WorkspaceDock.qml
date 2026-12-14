import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import "../core"
import "../components" as Components

Scope {
    id: dockScope

    property int closingMenuId: -1
    property int activeMenuId: -1
    property bool isDmenuOpen: activeMenuId !== -1
    property int lastRegularWorkspaceId: 1

    readonly property int activeWorkspaceId: {
        let fw = Hyprland.focusedWorkspace;
        return isRegularWorkspace(fw) ? fw.id : lastRegularWorkspaceId;
    }

    // Shared launcher models live with the dock (never destroyed when workspaces change)
    ListModel {
        id: sharedAllApps
    }
    ListModel {
        id: sharedFilteredApps
    }
    ListModel {
        id: sharedWallpapers
    }

    // In-place updated workspace list: baseline 1-5 + live regular workspaces > 5
    ListModel {
        id: workspaceModel
    }

    function isRegularWorkspace(ws) {
        if (!ws || ws.id === undefined || ws.id <= 0)
            return false;
        if (ws.name && ws.name.startsWith("special:"))
            return false;
        return true;
    }
    // [OPTIONAL: Occupancy Dots] Set to false to disable window occupancy indicators
    readonly property bool enableOccupancyDots: true

    function isWorkspaceOccupied(wsId) {
        let wsList = (Hyprland.workspaces && Hyprland.workspaces.values) ? Hyprland.workspaces.values : [];
        for (let i = 0; i < wsList.length; i++) {
            let w = wsList[i];
            if (isRegularWorkspace(w) && w.id === wsId) {
                return !!(w.toplevels && w.toplevels.values && w.toplevels.values.length > 0);
            }
        }
        return false;
    }

    function syncWorkspaces() {
        let seen = {};
        let targetIds = [];

        for (let b = 1; b <= 5; b++) {
            seen[b] = true;
            targetIds.push(b);
        }

        let wsList = (Hyprland.workspaces && Hyprland.workspaces.values) ? Hyprland.workspaces.values : [];
        for (let i = 0; i < wsList.length; i++) {
            let w = wsList[i];
            if (isRegularWorkspace(w) && !seen[w.id]) {
                seen[w.id] = true;
                targetIds.push(w.id);
            }
        }

        let fw = Hyprland.focusedWorkspace;
        if (isRegularWorkspace(fw) && !seen[fw.id]) {
            seen[fw.id] = true;
            targetIds.push(fw.id);
        }

        // Keep the workspace hosting an open or closing launcher alive until fly-back finishes
        if (dockScope.activeMenuId > 0 && !seen[dockScope.activeMenuId]) {
            seen[dockScope.activeMenuId] = true;
            targetIds.push(dockScope.activeMenuId);
        }
        if (dockScope.closingMenuId > 0 && !seen[dockScope.closingMenuId]) {
            seen[dockScope.closingMenuId] = true;
            targetIds.push(dockScope.closingMenuId);
        }

        targetIds.sort((a, b) => a - b);

        // In-place diff: remove vanished >5 workspaces without touching surviving delegates
        for (let i = workspaceModel.count - 1; i >= 0; i--) {
            if (!seen[workspaceModel.get(i).wsId]) {
                workspaceModel.remove(i);
            }
        }

        // In-place diff: insert newly created workspaces at their sorted position
        for (let i = 0; i < targetIds.length; i++) {
            let id = targetIds[i];
            if (i >= workspaceModel.count) {
                workspaceModel.append({
                    wsId: id
                });
            } else if (workspaceModel.get(i).wsId !== id) {
                workspaceModel.insert(i, {
                    wsId: id
                });
            }
        }
    }

    Component.onCompleted: {
        Backend.initDmenu(sharedAllApps, sharedFilteredApps, sharedWallpapers);
        let fw = Hyprland.focusedWorkspace;
        if (isRegularWorkspace(fw)) {
            lastRegularWorkspaceId = fw.id;
        }
        syncWorkspaces();
    }

    // One-shot startup resync in case Hyprland IPC finished connecting after initial read
    Timer {
        id: startupSyncTimer
        interval: 500
        running: true
        repeat: false
        onTriggered: {
            if (typeof Hyprland.refreshWorkspaces === "function") {
                Hyprland.refreshWorkspaces();
            }
            dockScope.syncWorkspaces();
        }
    }

    Connections {
        target: Hyprland
        function onFocusedWorkspaceChanged() {
            let fw = Hyprland.focusedWorkspace;
            if (dockScope.isRegularWorkspace(fw)) {
                dockScope.lastRegularWorkspaceId = fw.id;
            }
            dockScope.syncWorkspaces();
        }
    }

    Connections {
        target: Hyprland.workspaces
        function onValuesChanged() {
            dockScope.syncWorkspaces();
        }
    }

    onActiveMenuIdChanged: {
        if (activeMenuId !== -1) {
            closingMenuId = activeMenuId;
            syncWorkspaces();
        }
    }
    IpcHandler {
        target: "dock"
        function toggleMenu(): void {
            if (GlobalState.isRecordingKeybind)
                return;
            if (dockScope.activeMenuId !== -1) {
                dockScope.activeMenuId = -1;
            } else {
                GlobalState.isClipboardMode = false;
                dockScope.activeMenuId = dockScope.activeWorkspaceId;
            }
        }
        function toggleClipboard(): void {
            if (!GlobalState.enableClipboardMode || GlobalState.isRecordingKeybind)
                return;
            if (dockScope.activeMenuId !== -1 && GlobalState.isClipboardMode) {
                dockScope.activeMenuId = -1;
            } else {
                GlobalState.isWallpaperMode = false;
                GlobalState.isKeybindsMode = false;
                GlobalState.isSyncMode = false;
                GlobalState.isClipboardMode = true;
                if (dockScope.activeMenuId === -1) {
                    dockScope.activeMenuId = dockScope.activeWorkspaceId;
                }
            }
        }
    }

    onActiveWorkspaceIdChanged: {
        if (activeMenuId !== -1 && activeMenuId !== activeWorkspaceId) {
            activeMenuId = -1;
        }
    }

    // Holds the Wayland click-mask open for 350ms while the pill flies back to the dock
    property bool isMaskFullScreen: false
    onIsDmenuOpenChanged: {
        if (isDmenuOpen) {
            maskCloseDelay.stop();
            isMaskFullScreen = true;
        } else {
            maskCloseDelay.restart();
        }
    }

    Timer {
        id: maskCloseDelay
        interval: 350
        onTriggered: {
            dockScope.isMaskFullScreen = false;
            dockScope.closingMenuId = -1;
            dockScope.syncWorkspaces();
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: pWin
            required property var modelData
            screen: modelData

            anchors.bottom: true
            margins.bottom: 10

            color: "transparent"
            implicitWidth: modelData.width
            implicitHeight: modelData.height

            exclusionMode: ExclusionMode.Normal
            exclusiveZone: 40
            focusable: dockScope.isDmenuOpen

            HyprlandFocusGrab {
                windows: [pWin]
                active: dockScope.isDmenuOpen
            }

            Region {
                id: maskClosed
                item: visibleDock
            }
            Region {
                id: maskOpen
                item: fullScreenCatcher
            }
            mask: dockScope.isMaskFullScreen ? maskOpen : maskClosed

            Row {
                id: visibleDock
                anchors.bottom: parent.bottom
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 15

                Repeater {
                    model: workspaceModel

                    Components.WorkspaceNode {
                        required property int wsId
                        workspaceId: wsId
                        isActive: dockScope.activeWorkspaceId === workspaceId
                        isMenuOpen: dockScope.activeMenuId === workspaceId
                        isOccupied: dockScope.enableOccupancyDots && dockScope.isWorkspaceOccupied(wsId)

                        screenWidth: pWin.modelData.width
                        screenHeight: pWin.modelData.height

                        // Passes the canvas down so the pill can hop into it
                        overlayParent: fullScreenCatcher

                        onMorphRequested: dockScope.activeMenuId = workspaceId
                        onRequestClose: dockScope.activeMenuId = -1
                        onNodeClicked: function (wsId) {
                            Backend.run("$HOME/.config/quickshell/scripts/hypr.sh workspace " + wsId);
                        }
                    }
                }
            }

            // Placed after the Row so the flying menu floats over the dock items
            Item {
                id: fullScreenCatcher
                anchors.fill: parent
                visible: dockScope.isMaskFullScreen
                z: 100

                MouseArea {
                    anchors.fill: parent
                    enabled: dockScope.isDmenuOpen
                    onClicked: dockScope.activeMenuId = -1
                }
            }
        }
    }
}
