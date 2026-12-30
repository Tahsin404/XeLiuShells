// ~/.config/quickshell/widgets/media/MediaIcon.qml
import QtQuick

Canvas {
    id: iconCanvas

    property string name: ""
    property color color: "#e8dece"
    property int size: 15
    property real strokeWidth: 2.0

    width: size
    height: size
    antialiasing: true

    onNameChanged: requestPaint()
    onColorChanged: requestPaint()
    onSizeChanged: requestPaint()
    onStrokeWidthChanged: requestPaint()

    onPaint: {
        let ctx = getContext("2d");
        ctx.reset();
        ctx.clearRect(0, 0, width, height);
        if (width <= 0 || height <= 0)
            return;

        ctx.scale(width / 24.0, height / 24.0);
        ctx.strokeStyle = iconCanvas.color;
        ctx.fillStyle = iconCanvas.color;
        ctx.lineWidth = iconCanvas.strokeWidth;
        ctx.lineCap = "round";
        ctx.lineJoin = "round";

        let n = iconCanvas.name;

        if (n === "note") {
            ctx.beginPath();
            ctx.moveTo(9, 18);
            ctx.lineTo(9, 5);
            ctx.lineTo(21, 3);
            ctx.lineTo(21, 16);
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(6, 18, 3, 0, Math.PI * 2);
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(18, 16, 3, 0, Math.PI * 2);
            ctx.stroke();
        } else if (n === "spkOn" || n === "spkOff") {
            ctx.beginPath();
            ctx.moveTo(11, 5);
            ctx.lineTo(6, 9);
            ctx.lineTo(2, 9);
            ctx.lineTo(2, 15);
            ctx.lineTo(6, 15);
            ctx.lineTo(11, 19);
            ctx.closePath();
            ctx.stroke();
            if (n === "spkOn") {
                ctx.beginPath();
                ctx.arc(12, 12, 5, -Math.PI / 4, Math.PI / 4);
                ctx.stroke();
            } else {
                ctx.beginPath();
                ctx.moveTo(23, 9);
                ctx.lineTo(17, 15);
                ctx.moveTo(17, 9);
                ctx.lineTo(23, 15);
                ctx.stroke();
            }
        } else if (n === "play") {
            ctx.beginPath();
            ctx.moveTo(6, 4);
            ctx.lineTo(20, 12);
            ctx.lineTo(6, 20);
            ctx.closePath();
            ctx.fill();
        } else if (n === "pause") {
            ctx.beginPath();
            ctx.roundedRect(6, 4, 4, 16, 1, 1);
            ctx.roundedRect(14, 4, 4, 16, 1, 1);
            ctx.fill();
        } else if (n === "prev") {
            ctx.beginPath();
            ctx.moveTo(19, 20);
            ctx.lineTo(9, 12);
            ctx.lineTo(19, 4);
            ctx.closePath();
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(5, 19);
            ctx.lineTo(5, 5);
            ctx.stroke();
        } else if (n === "next") {
            ctx.beginPath();
            ctx.moveTo(5, 4);
            ctx.lineTo(15, 12);
            ctx.lineTo(5, 20);
            ctx.closePath();
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(19, 5);
            ctx.lineTo(19, 19);
            ctx.stroke();
        } else if (n === "shuffle") {
            ctx.beginPath();
            ctx.moveTo(16, 3);
            ctx.lineTo(21, 3);
            ctx.lineTo(21, 8);
            ctx.moveTo(4, 20);
            ctx.lineTo(21, 3);
            ctx.moveTo(21, 16);
            ctx.lineTo(21, 21);
            ctx.lineTo(16, 21);
            ctx.moveTo(15, 15);
            ctx.lineTo(21, 21);
            ctx.moveTo(4, 4);
            ctx.lineTo(9, 9);
            ctx.stroke();
        } else if (n === "repeat") {
            ctx.beginPath();
            ctx.moveTo(17, 1);
            ctx.lineTo(21, 5);
            ctx.lineTo(17, 9);
            ctx.moveTo(3, 11);
            ctx.lineTo(3, 9);
            ctx.arcTo(3, 5, 7, 5, 4);
            ctx.lineTo(21, 5);
            ctx.moveTo(7, 23);
            ctx.lineTo(3, 19);
            ctx.lineTo(7, 15);
            ctx.moveTo(21, 13);
            ctx.lineTo(21, 15);
            ctx.arcTo(21, 19, 17, 19, 4);
            ctx.lineTo(3, 19);
            ctx.stroke();
        } else if (n === "sun") {
            ctx.beginPath();
            ctx.arc(12, 12, 4, 0, Math.PI * 2);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(12, 2);
            ctx.lineTo(12, 4);
            ctx.moveTo(12, 20);
            ctx.lineTo(12, 22);
            ctx.moveTo(4.93, 4.93);
            ctx.lineTo(6.34, 6.34);
            ctx.moveTo(17.66, 17.66);
            ctx.lineTo(19.07, 19.07);
            ctx.moveTo(2, 12);
            ctx.lineTo(4, 12);
            ctx.moveTo(20, 12);
            ctx.lineTo(22, 12);
            ctx.stroke();
        } else if (n === "chevDown") {
            ctx.beginPath();
            ctx.moveTo(6, 9);
            ctx.lineTo(12, 15);
            ctx.lineTo(18, 9);
            ctx.stroke();
        } else if (n === "chevRight") {
            ctx.beginPath();
            ctx.moveTo(9, 6);
            ctx.lineTo(15, 12);
            ctx.lineTo(9, 18);
            ctx.stroke();
        }
    }
}
