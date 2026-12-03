import QtQuick

ShaderEffect {
    id: fx
    property var palette: []
    property real time: 0

    function _c(i) {
        if (!palette || palette.length === 0) return "#000000"
        return palette[Math.min(i, palette.length - 1)]
    }

    property color colorFront: _c(0)
    property color colorMid:   _c(1)
    property color colorBack:  _c(2)

    property real brightness: 0.0
    property real contrast: 0.3
    property real zoom: 8.0

    fragmentShader: "qrc:/ciel/files/shaders/neuro_noise.frag.qsb"
}
