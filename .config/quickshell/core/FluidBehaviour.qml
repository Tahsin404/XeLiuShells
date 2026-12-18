// ~/.config/quickshell/core/FluidBehavior.qml
import QtQuick

Behavior {
    id: root
    property int duration: 350
    property var easingType: Easing.OutBack
    property real overshoot: 1.70158

    NumberAnimation {
        duration: root.duration
        easing.type: root.easingType
        easing.overshoot: root.overshoot
    }
}
