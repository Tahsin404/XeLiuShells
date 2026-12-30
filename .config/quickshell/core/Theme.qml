// ~/.config/quickshell/core/Theme.qml
pragma Singleton
import QtQuick

Item {
    id: theme

    property var cachedPalette: null
    property bool isDark: true
    property bool glassActive: false

    // --- BASE COLORS ---
    property color bgBase: "#413D38"
    property color bgDark: "#34302c"
    property color bgHover: "#4f4a44"
    property color bgButton: "#413D38"

    // --- ACCENT COLORS ---
    property color accent: "#C5BAA8"
    property color hardwareRam: "#a39a8c"
    property color hardwareGpu: "#797065"

    // --- TEXT & BORDERS ---
    property color textMain: "#dfdad2"
    property color textMuted: "#9c9893"
    property color border: "#dfdad2"

    // --- STATUS COLORS ---
    property color error: "#e06c75"
    property color warning: "#e5c07b"
    property color success: "#98c379"

    // --- GLOBAL SMOOTH COLOR TRANSITIONS ---
    Behavior on bgBase {
        ColorAnimation {
            duration: 650
            easing.type: Easing.OutCubic
        }
    }
    Behavior on bgDark {
        ColorAnimation {
            duration: 650
            easing.type: Easing.OutCubic
        }
    }
    Behavior on bgHover {
        ColorAnimation {
            duration: 650
            easing.type: Easing.OutCubic
        }
    }
    Behavior on bgButton {
        ColorAnimation {
            duration: 650
            easing.type: Easing.OutCubic
        }
    }
    Behavior on accent {
        ColorAnimation {
            duration: 650
            easing.type: Easing.OutCubic
        }
    }
    Behavior on hardwareRam {
        ColorAnimation {
            duration: 650
            easing.type: Easing.OutCubic
        }
    }
    Behavior on hardwareGpu {
        ColorAnimation {
            duration: 650
            easing.type: Easing.OutCubic
        }
    }
    Behavior on textMain {
        ColorAnimation {
            duration: 650
            easing.type: Easing.OutCubic
        }
    }
    Behavior on textMuted {
        ColorAnimation {
            duration: 650
            easing.type: Easing.OutCubic
        }
    }
    Behavior on border {
        ColorAnimation {
            duration: 650
            easing.type: Easing.OutCubic
        }
    }
    Behavior on error {
        ColorAnimation {
            duration: 650
            easing.type: Easing.OutCubic
        }
    }

    // --- LIQUID GLASS TOKENS (derived from animated bgBase / textMain / accent; fixed danger) ---
    readonly property real glassAlphaActive: 0.72
    readonly property real glassAlphaFallback: 0.92
    readonly property real glassAlpha: glassActive ? glassAlphaActive : glassAlphaFallback

    readonly property color surface: bgBase
    readonly property color fg: textMain
    readonly property color glass: Qt.rgba(surface.r, surface.g, surface.b, glassAlpha)
    readonly property color glassFrostTop: isDark ? Qt.rgba(fg.r, fg.g, fg.b, 0.08) : Qt.rgba(1.0, 1.0, 1.0, 0.38)
    readonly property color glassFrostBottom: Qt.rgba(surface.r, surface.g, surface.b, 0.16)
    readonly property color rimTop: isDark ? Qt.rgba(fg.r, fg.g, fg.b, 0.24) : Qt.rgba(1.0, 1.0, 1.0, 0.72)
    readonly property color rimMid: Qt.rgba(fg.r, fg.g, fg.b, 0.14)
    readonly property color rimBottom: Qt.rgba(fg.r, fg.g, fg.b, 0.10)
    readonly property color rimHover: isDark ? Qt.rgba(fg.r, fg.g, fg.b, 0.36) : Qt.rgba(1.0, 1.0, 1.0, 0.92)
    readonly property color glassInsetTop: Qt.rgba(fg.r, fg.g, fg.b, 0.22)
    readonly property color glassInsetBottom: Qt.rgba(0.0, 0.0, 0.0, 0.18)
    readonly property color shadowDeep: Qt.rgba(0.0, 0.0, 0.0, 0.56)
    readonly property color shadowSoft: Qt.rgba(0.0, 0.0, 0.0, 0.34)
    readonly property color thumbShadow: Qt.rgba(0.0, 0.0, 0.0, 0.45)
    readonly property color accentGlow: Qt.rgba(accent.r, accent.g, accent.b, 0.30)
    readonly property color raise: Qt.rgba(fg.r, fg.g, fg.b, 0.08)
    readonly property color raise2: Qt.rgba(fg.r, fg.g, fg.b, 0.14)
    readonly property color line: Qt.rgba(fg.r, fg.g, fg.b, 0.14)
    readonly property color dim: Qt.rgba(fg.r, fg.g, fg.b, 0.66)
    readonly property color ink: (0.299 * accent.r + 0.587 * accent.g + 0.114 * accent.b) > 0.55 ? "#1c1814" : "#f4efe6"
    readonly property color danger: "#e39a86"
    readonly property color dangerSoft: Qt.rgba(danger.r, danger.g, danger.b, 0.16)
    readonly property color dangerTrack: Qt.rgba(danger.r, danger.g, danger.b, 0.65)
    readonly property color seekTrack: Qt.rgba(fg.r, fg.g, fg.b, 0.22)
    readonly property color backdropScrim: Qt.rgba(0.0, 0.0, 0.0, 0.08)

    function updateFromData(data, useDark) {
        if (!data)
            return;
        cachedPalette = data;
        applyPolarity(useDark);
    }

    function applyPolarity(useDark) {
        isDark = !!useDark;
        if (!cachedPalette)
            return;
        let pal = useDark ? cachedPalette.dark : cachedPalette.light;
        if (!pal)
            return;

        if (pal.bgBase)
            bgBase = pal.bgBase;
        if (pal.bgDark)
            bgDark = pal.bgDark;
        if (pal.bgHover)
            bgHover = pal.bgHover;
        if (pal.bgButton)
            bgButton = pal.bgButton;
        if (pal.accent)
            accent = pal.accent;
        if (pal.hardwareRam)
            hardwareRam = pal.hardwareRam;
        if (pal.hardwareGpu)
            hardwareGpu = pal.hardwareGpu;
        if (pal.textMain)
            textMain = pal.textMain;
        if (pal.textMuted)
            textMuted = pal.textMuted;
        if (pal.border)
            border = pal.border;
        if (pal.error)
            error = pal.error;
    }

    // --- METRICS ---
    readonly property int radiusPill: 20
    readonly property int radiusBlock: 12
    readonly property int radiusPanel: 26
    readonly property int radiusPopover: 22
    readonly property int radiusCard: 18
    readonly property int radiusTile: 10
    readonly property int gap: 8

    // --- BUNDLED ROLE & UI FONTS ---
    FontLoader {
        id: fallbackUiFont
        source: "../assets/fonts/InterVariable.ttf"
    }

    FontLoader {
        id: mainFont
        source: (Config.ui && Config.ui.fontFile && Config.ui.fontFile.trim() !== "") ? ("../assets/fonts/" + Config.ui.fontFile.trim()) : "../assets/fonts/InterVariable.ttf"
    }

    // Static weight siblings for IBM Plex Sans so font.weight 500/600 resolves offline
    FontLoader {
        id: plexMediumFont
        source: "../assets/fonts/IBMPlexSans-Medium.ttf"
    }
    FontLoader {
        id: plexSemiBoldFont
        source: "../assets/fonts/IBMPlexSans-SemiBold.ttf"
    }

    // Fixed display role (Instrument Serif Regular + Italic)
    FontLoader {
        id: displayFontRegular
        source: "../assets/fonts/InstrumentSerif-Regular.ttf"
    }
    FontLoader {
        id: displayFontItalic
        source: "../assets/fonts/InstrumentSerif-Italic.ttf"
    }

    // Fixed mono role (single static file; always render mono text with font.weight: Font.Normal)
    readonly property string monoFontFile: "JetBrainsMono-Medium.ttf"
    FontLoader {
        id: monoFont
        source: "../assets/fonts/" + theme.monoFontFile
    }

    // Symbols-only Nerd Font (adopted per island in later phases)
    FontLoader {
        id: symbolsIconFont
        source: "../assets/fonts/SymbolsNerdFont-Regular.ttf"
    }

    // Legacy locked Nerd icon font (preserved untouched for existing widgets)
    FontLoader {
        id: nerdIconFont
        source: "../assets/fonts/BigBlueTermPlusNerdFont-Regular.ttf"
    }

    readonly property string resolvedBundledUiFont: (mainFont.status === FontLoader.Ready && mainFont.name !== "") ? mainFont.name : fallbackUiFont.name

    readonly property string fontName: (Config.ui && Config.ui.useSystemFont && Config.ui.systemFont && Config.ui.systemFont.trim() !== "") ? Config.ui.systemFont.trim() : resolvedBundledUiFont
    readonly property string fontUi: fontName
    readonly property string fontDisplay: (displayFontRegular.status === FontLoader.Ready && displayFontRegular.name !== "") ? displayFontRegular.name : fontUi
    readonly property string fontMono: (monoFont.status === FontLoader.Ready && monoFont.name !== "") ? monoFont.name : fontUi
    readonly property string iconFontName: nerdIconFont.name
    readonly property string iconFont: (symbolsIconFont.status === FontLoader.Ready && symbolsIconFont.name !== "") ? symbolsIconFont.name : nerdIconFont.name
}
