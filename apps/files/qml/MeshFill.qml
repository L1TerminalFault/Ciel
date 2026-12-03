import QtQuick

ShaderEffect {
    id: fx
    property var palette: []
    property real time: 0

    function _c(i) {
        if (!palette || palette.length === 0) return "#000000"
        return palette[Math.min(i, palette.length - 1)]
    }

    property color color0: _c(0)
    property color color1: _c(1)
    property color color2: _c(2)
    property color color3: _c(3)
    property color color4: _c(4)
    property real colorsCount: Math.min(palette ? palette.length : 0, 5)

    // private tuning for this shader
    property real positions: 0
    property real waveX: 0.6
    property real waveXShift: 0.0
    property real waveY: 0.6
    property real waveYShift: 0.0
    property real mixing: 0.5
    property real grainMixer: 0.0
    property real grainOverlay: 0.0

    fragmentShader: "qrc:/ciel/files/shaders/folder_fill.frag.qsb"
}
