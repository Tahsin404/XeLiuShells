// ~/.config/quickshell/widgets/media/WavySeekbar.qml
import QtQuick
import "../../core"

Item {
    id: seekRoot

    property real progress: 0.0
    property bool hasLength: true
    property bool isPlaying: false
    property bool isActive: false
    property bool canSeek: false
    property real scaleFactor: 1.0
    signal seekRequested(real ratio)

    implicitHeight: Math.round(28 * scaleFactor)
    height: implicitHeight

    readonly property real maxAmp: 6.2 * scaleFactor
    property real wavePhase: 0.0
    property real waveAmp: (isPlaying && hasLength) ? maxAmp : 0.0

    onProgressChanged: waveCanvas.requestPaint()
    onHasLengthChanged: {
        if (!hasLength) {
            waveAmp = 0.0;
        } else if (!isActive) {
            waveAmp = isPlaying ? maxAmp : 0.0;
        }
        waveCanvas.requestPaint();
    }
    onScaleFactorChanged: waveCanvas.requestPaint()
    onIsPlayingChanged: {
        if (!isActive) {
            waveAmp = (isPlaying && hasLength) ? maxAmp : 0.0;
        }
        waveCanvas.requestPaint();
    }
    onIsActiveChanged: {
        if (isActive) {
            waveAmp = (isPlaying && hasLength) ? maxAmp : 0.0;
            waveCanvas.requestPaint();
        }
    }

    FrameAnimation {
        id: waveAnim
        running: seekRoot.isActive && seekRoot.hasLength && (seekRoot.isPlaying || seekRoot.waveAmp > 0.05)
        onTriggered: {
            let dt = Math.min(0.05, frameTime);
            let targetAmp = seekRoot.isPlaying ? seekRoot.maxAmp : 0.0;
            let k = Math.min(1.0, dt * 6.0);
            seekRoot.waveAmp += (targetAmp - seekRoot.waveAmp) * k;
            if (!seekRoot.isPlaying && seekRoot.waveAmp <= 0.05) {
                seekRoot.waveAmp = 0.0;
            }
            if (seekRoot.isPlaying) {
                seekRoot.wavePhase += dt * 3.3;
                if (seekRoot.wavePhase > Math.PI * 200) {
                    seekRoot.wavePhase -= Math.PI * 200;
                }
            }
            waveCanvas.requestPaint();
        }
    }

    Connections {
        target: Theme
        function onAccentChanged() {
            waveCanvas.requestPaint();
        }
        function onTextMainChanged() {
            waveCanvas.requestPaint();
        }
        function onBgBaseChanged() {
            waveCanvas.requestPaint();
        }
    }

    Canvas {
        id: waveCanvas
        anchors.fill: parent
        antialiasing: true
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width;
            let h = height;
            ctx.clearRect(0, 0, w, h);
            let s = seekRoot.scaleFactor;
            let padX = 7.0 * s;
            if (w <= padX * 2.0 + 2.0 || h <= 0)
                return;

            let baseY = 20.0 * s;
            let trackY = baseY - 2.0 * s;
            let lineW = 3.0 * s;

            // Unknown duration: empty straight track, no filled wave, no thumb
            if (!seekRoot.hasLength) {
                ctx.beginPath();
                ctx.moveTo(2.0 * s, trackY);
                ctx.lineTo(w - 2.0 * s, trackY);
                ctx.strokeStyle = Theme.seekTrack;
                ctx.lineWidth = lineW;
                ctx.lineCap = "round";
                ctx.stroke();
                return;
            }

            let p = Math.max(0.02, Math.min(0.98, seekRoot.progress));
            let thumbX = p * (w - padX * 2.0) + padX;

            // 1. Remaining straight track (right of thumb)
            ctx.beginPath();
            ctx.moveTo(thumbX, trackY);
            ctx.lineTo(w - 2.0 * s, trackY);
            ctx.strokeStyle = Theme.seekTrack;
            ctx.lineWidth = lineW;
            ctx.lineCap = "round";
            ctx.stroke();

            // 2. Filled flat-bottom wavy elapsed region (left of thumb)
            let startX = 2.0 * s;
            ctx.beginPath();
            ctx.moveTo(startX, baseY);
            let span = Math.max(1.0, thumbX - startX);
            let freqScale = 1.0 / Math.max(0.5, s);
            for (let x = startX; x <= thumbX; x += 2.0) {
                let t = (x - startX) / span;
                let env = Math.sin(t * Math.PI);
                let sx = x * freqScale;
                let wave = (Math.sin(sx * 0.095 - seekRoot.wavePhase) * 0.65 + Math.sin(sx * 0.17 - seekRoot.wavePhase * 1.4) * 0.35 + 1.0) * 0.5;
                let y = (baseY - 3.0 * s) - wave * seekRoot.waveAmp * (0.35 + 0.65 * env);
                ctx.lineTo(x, y);
            }
            ctx.lineTo(thumbX, baseY);
            ctx.closePath();

            let grad = ctx.createLinearGradient(0, baseY - 12.0 * s, thumbX, baseY);
            grad.addColorStop(0.0, Theme.accent);
            grad.addColorStop(1.0, Theme.fg);
            ctx.fillStyle = grad;
            ctx.fill();

            // 3. Circular thumb ring
            ctx.beginPath();
            ctx.arc(thumbX, trackY, 6.0 * s, 0, Math.PI * 2);
            ctx.fillStyle = Theme.surface;
            ctx.fill();
            ctx.lineWidth = 2.4 * s;
            ctx.strokeStyle = Theme.accent;
            ctx.stroke();
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: (seekRoot.canSeek && seekRoot.hasLength) ? Qt.PointingHandCursor : Qt.ArrowCursor

        function emitAt(mx) {
            let padX = 7.0 * seekRoot.scaleFactor;
            if (!seekRoot.canSeek || !seekRoot.hasLength || width <= padX * 2.0)
                return;
            let r = Math.max(0.0, Math.min(1.0, (mx - padX) / (width - padX * 2.0)));
            seekRoot.seekRequested(r);
        }

        onPressed: mouse => emitAt(mouse.x)
        onPositionChanged: mouse => {
            if (pressed)
                emitAt(mouse.x);
        }
    }
}
