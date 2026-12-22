pragma Singleton

import QtQuick

/*
  VoidOne design tokens — "Quiet Console".

  Single source of truth for colour, type, spacing, radius, motion and shell
  metrics. Raw hex colours and font sizes live only here; page-level spacing
  always uses the scale. A control may keep 1-2 px geometry that belongs to its
  own drawing (focus insets, switch knob) inline.

  Every text/background pair below was checked against WCAG 2.1:
    text.primary   on bg.raised  13.9:1
    text.secondary on bg.surface  8.5:1
    text.tertiary  on bg.base     5.6:1
    accent         on bg.base    10.2:1
    textOnAccent       on accent      10.0:1
  text.tertiary is the floor; nothing smaller or dimmer is allowed.
*/
QtObject {
    id: theme

    readonly property QtObject color: QtObject {
        // Surfaces
        readonly property color bg: "#0B0E12"
        readonly property color surface: "#12161C"
        readonly property color surfaceHover: "#181E26"
        readonly property color raised: "#1A2028"
        readonly property color inset: "#080A0E"
        readonly property color scrim: "#B3000000"

        // Lines
        readonly property color borderSubtle: "#232B35"
        readonly property color borderStrong: "#33404E"

        // Text
        readonly property color textPrimary: "#E8EDF2"
        readonly property color textSecondary: "#A7B3C0"
        readonly property color textTertiary: "#7E8B99"

        // Accent (one accent only)
        readonly property color accent: "#5AC8FA"
        readonly property color accentHover: "#7BD6FB"
        readonly property color accentPressed: "#3FB6EA"
        readonly property color textOnAccent: "#06121A"
        readonly property color accentSoft: "#1F5AC8FA"

        // State
        readonly property color success: "#45D483"
        readonly property color successSoft: "#1F45D483"
        readonly property color warning: "#F2B880"
        readonly property color warningSoft: "#1FF2B880"
        readonly property color danger: "#FF6B6B"
        readonly property color dangerHover: "#FF8585"
        readonly property color dangerSoft: "#1FFF6B6B"
        readonly property color focus: "#5AC8FA"

        // Neutral hover wash for ghost controls
        readonly property color ghostHover: "#14FFFFFF"
        readonly property color ghostPressed: "#1FFFFFFF"
    }

    readonly property QtObject type: QtObject {
        readonly property string family: "Segoe UI"

        readonly property int display: 28
        readonly property int title: 20
        readonly property int subtitle: 15
        readonly property int body: 13
        readonly property int caption: 12
        readonly property int micro: 11

        readonly property int weightRegular: Font.Normal
        readonly property int weightMedium: Font.Medium
        readonly property int weightSemibold: Font.DemiBold

        readonly property real lineBody: 1.45
        readonly property real lineTight: 1.25
    }

    readonly property QtObject space: QtObject {
        readonly property int xxs: 2
        readonly property int xs: 4
        readonly property int sm: 8
        readonly property int md: 12
        readonly property int lg: 16
        readonly property int xl: 24
        readonly property int xxl: 32
        readonly property int huge: 48
    }

    readonly property QtObject radius: QtObject {
        readonly property int sm: 8
        readonly property int md: 12
        readonly property int lg: 16
        readonly property int pill: 999
    }

    readonly property QtObject motion: QtObject {
        readonly property int fast: 120
        readonly property int base: 180
        readonly property int slow: 240
        readonly property int easing: Easing.OutCubic
    }

    readonly property QtObject size: QtObject {
        readonly property int controlSm: 32
        readonly property int controlMd: 40
        readonly property int controlLg: 48
        readonly property int iconSm: 16
        readonly property int iconMd: 20
        readonly property int iconLg: 24
        readonly property int rail: 236
        readonly property int railCompact: 76
        readonly property int topBar: 72
        readonly property int contentMax: 1440
        readonly property int dialogMax: 640
    }
}
