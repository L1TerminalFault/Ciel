import QtQuick

ShaderEffect {
    id: fx
    property var palette: ["#333333", "#e7e6df"]
    property real time: 0
    property real speed: 1.0
    property string shape: "diamond"

    function _c(i) {
        if (!palette || palette.length === 0) return "#000000"
        return palette[Math.min(i, palette.length - 1)]
    }

    property color color0: _c(0)
    property color color1: _c(1)
    property color color2: _c(2)
    property color color3: _c(3)
    property color color4: _c(4)
    property color color5: _c(5)
    property real colorsCount: 2

    property color colorBack: "#f0efea"
    property color colorInner: "#fafaf5"

    property real innerDistortion: 0.80
    property real outerDistortion: 0.60
    property real outerGlow: 0.55
    property real innerGlow: 1.00
    property real offset: 0.00
    property real angle: 0.0
    property real size: 0.80
    property real zoom: 0.60          // the playground's "scale"

    // my additions, not in the playground
    property real drift: 0.35
    property real bend: 0.5
    property real bevel: 0.3

    property real boxW: Math.max(width, 1)
    property real boxH: Math.max(height, 1)

    fragmentShader: "qrc:/ciel/files/shaders/gem_smoke.frag.qsb"
}
