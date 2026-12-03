import QtQuick

ShaderEffect {
    id: fx
    property var palette: ["#ffffff"]      
    property real time: 0

    property real tintAmount: 1.0
    property color _tint: Qt.color(palette && palette.length > 0 ? palette[0] : "#ffffff")
    property color colorTint: Qt.rgba(_tint.r, _tint.g, _tint.b, tintAmount)
    property color colorBack: "#000000"

    // starting values are my guesses (the file has no defaults)
    property real softness: 0.2
    property real repetition: 1.5
    property real shiftRed: 0.3
    property real shiftBlue: 0.4
    property real distortion: 0.1
    property real contour: 0.6
    property real angle: 70.0
    property real bevel: 0.2
    property real upward: 0.0

    property real boxW: Math.max(width, 1)
    property real boxH: Math.max(height, 1)

    fragmentShader: "qrc:/ciel/files/shaders/liquid_metal.frag.qsb"
}
