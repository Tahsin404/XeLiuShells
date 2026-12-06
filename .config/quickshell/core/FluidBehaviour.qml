// ~/.config/quickshell/core/FluidBehavior.qml
import QtQuick

Behavior {
    id: root
    property int duration: 350
    property var easingType: Easing.OutBack

    NumberAnimation {
        duration: root.duration
        easing.type: root.easingType
    }
}
