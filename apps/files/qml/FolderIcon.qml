import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import Ciel.Ui

Item {
    id: root

    property bool hasFiles: true
    property color color: "#64c5fa"
    property color gradientTop: "transparent"
    property color gradientBottom: "transparent"
    property bool useGradient: false
    property bool showTitle: false
    property string titleText: "Folder"
    property int titleFontSize: 15
    property string titleFontFamily: "sans-serif"
    function getContrastColor(bgColor) {
        var r = bgColor.r;
        var g = bgColor.g;
        var b = bgColor.b;
        
        var luminance = (0.299 * r + 0.587 * g + 0.114 * b);
        
        return luminance > 0.5 ? "#1a1a1a" : "#ffffff";
    }

    function getTitleColor() {
        if (useShader) {
            return "#ffffff";
        }
        if (useGradient) {
            return getContrastColor(gradientBottom);
        }
        return getContrastColor(color);
    }

    // --- shader fill: the folder only knows a type name and a palette ---
    property bool useShader: false
    property string shaderType: "mesh"           // "mesh" | "neuro" | ...
    property var palette: ["#ffffff", "#ec1e29", "#e76330", "#8867db", "#ffffff"]

    property bool hovered: false
    property bool animated: hovered              // override to always animate

    implicitWidth: 82
    implicitHeight: 64

    readonly property real r: Math.min(width, height) * 0.10

    property bool _isBouncing: false
    function doABop() { _isBouncing = true; bounceResetTimer.restart() }

    Timer {
        id: bounceResetTimer
        interval: 120
        onTriggered: root._isBouncing = false
    }

    property real _shaderTime: 0
    NumberAnimation on _shaderTime {
        from: 0; to: 100000; duration: 100000000
        loops: Animation.Infinite
        running: root.useShader && root.animated
    }

    transform: Scale {
        origin.x: root.width / 2
        origin.y: root.height / 2
        xScale: root._isBouncing ? 1.03 : 1.0
        yScale: root._isBouncing ? 0.97 : 1.0
        Behavior on xScale { CielSpring { damping: 0.28; spring: 5.4; mass: 0.9; epsilon: 0.001 } }
        Behavior on yScale { CielSpring { damping: 0.28; spring: 5.4; mass: 0.9; epsilon: 0.001 } }
    }

    // ---------- shader registry: one line per shader ----------
    Component { id: meshComp;  MeshFill  { palette: root.palette; time: root._shaderTime } }
    Component { id: neuroComp; NeuroFill { palette: root.palette; time: root._shaderTime } }
    Component { id: gemComp; GemFill { palette: root.palette; time: root._shaderTime } }
Component { id: liquidComp; LiquidFill { palette: root.palette; time: root._shaderTime } }

    readonly property var _fills: ({ "mesh": meshComp, "neuro": neuroComp, "gem": gemComp, "liquid": liquidComp })

    // ---------- silhouette mask (whole folder) ----------
    Shape {
        id: silhouette
        anchors.fill: parent
        visible: false
        layer.enabled: root.useShader

        ShapePath {
            strokeWidth: 0
            strokeColor: "transparent"
            fillColor: "#ffffff"

            startX: 0
            startY: root.height * 0.22 + root.r

            PathLine { x: 0; y: root.r }
            PathQuad { x: root.r; y: 0; controlX: 0; controlY: 0 }
            PathLine { x: root.width * 0.30; y: 0 }
            PathCubic {
                x: root.width * 0.43; y: root.height * 0.12
                control1X: root.width * 0.36; control1Y: 0
                control2X: root.width * 0.38; control2Y: root.height * 0.12
            }
            PathLine { x: root.width - root.r; y: root.height * 0.12 }
            PathQuad {
                x: root.width; y: root.height * 0.12 + root.r
                controlX: root.width; controlY: root.height * 0.12
            }
            PathLine { x: root.width; y: root.height - root.r }
            PathQuad {
                x: root.width - root.r; y: root.height
                controlX: root.width; controlY: root.height
            }
            PathLine { x: root.r; y: root.height }
            PathQuad {
                x: 0; y: root.height - root.r
                controlX: 0; controlY: root.height
            }
            PathLine { x: 0; y: root.height * 0.22 + root.r }
        }
    }

    // ---------- back flap (normal mode) ----------
    Shape {
        id: backFlap
        anchors.fill: parent
        visible: !root.useShader
        layer.enabled: !root.useShader
        layer.samples: 4

        ShapePath {
            strokeWidth: 0
            strokeColor: "transparent"

            fillGradient: LinearGradient {
                x1: 0; y1: 0; x2: 0; y2: root.height * 0.40
                GradientStop {
                    position: 0.0
                    color: root.useGradient ? Qt.lighter(root.gradientTop, 1.1) : Qt.lighter(root.color, 1.1)
                }
                GradientStop {
                    position: 0.8
                    color: root.useGradient ? root.gradientBottom : root.color
                }
                GradientStop {
                    position: 1.0
                    color: root.useGradient ? Qt.darker(root.gradientBottom, 1.2) : Qt.darker(root.color, 1.4)
                }
            }

            startX: 0
            startY: root.height * 0.40

            PathLine { x: 0; y: root.r }
            PathQuad { x: root.r; y: 0; controlX: 0; controlY: 0 }
            PathLine { x: root.width * 0.30; y: 0 }
            PathCubic {
                x: root.width * 0.43; y: root.height * 0.12
                control1X: root.width * 0.36; control1Y: 0
                control2X: root.width * 0.38; control2Y: root.height * 0.12
            }
            PathLine { x: root.width - root.r; y: root.height * 0.12 }
            PathQuad {
                x: root.width; y: root.height * 0.12 + root.r
                controlX: root.width; controlY: root.height * 0.12
            }
            PathLine { x: root.width; y: root.height * 0.40 }
            PathLine { x: 0; y: root.height * 0.40 }
        }
    }

    // ---------- the shader fill: loaded only when needed ----------
    Loader {
        id: fillLoader
        anchors.fill: parent
        active: root.useShader
        sourceComponent: root._fills[root.shaderType] || meshComp

        layer.enabled: active
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: silhouette
            maskThresholdMin: 0.5
        }
    }

    // ---------- paper: clipped at the front flap's top edge ----------
    Item {
        visible: root.hasFiles
        x: root.width * 0.05
        y: root.height * 0.18
        width: root.width * 0.90
        height: root.height * 0.04          // ends where the front flap starts
        clip: true

        Rectangle {
            width: parent.width
            height: root.height * 0.20
            radius: root.r * 0.5
            color: "#ffffff"
        }
    }

    // ---------- front flap (normal mode) ----------
    Rectangle {
        x: 0
        y: root.height * 0.22
        width: root.width
        height: root.height * 0.78
        radius: root.r
        color: root.color
        visible: !root.useShader && !root.useGradient
    }

    Rectangle {
        x: 0
        y: root.height * 0.22
        width: root.width
        height: root.height * 0.78
        radius: root.r
        visible: !root.useShader && root.useGradient
        gradient: Gradient {
            GradientStop { position: 0.0; color: root.gradientTop }
            GradientStop { position: 1.0; color: root.gradientBottom }
        }
    }
        // --- TEXT OVERLAY ---
    Text {
        id: titleLabel
        visible: root.showTitle && root.titleText !== ""
        anchors.centerIn: parent
        anchors.verticalCenterOffset: (root.height * 0.78) / 2 + (root.height * 0.22) - (root.height / 2) // Centers it on the front flap
        width: root.width - 8 // Prevent touching the edges
        
        text: root.titleText
        font.family: root.titleFontFamily
        font.pixelSize: root.titleFontSize
        font.weight: Font.Medium
        
        color: root.getTitleColor()
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        
        // Add a subtle drop shadow if the user uses a shader, so white text is readable on bright shader spots
        style: root.useShader ? Text.Outline : Text.Normal
        styleColor: root.useShader ? Qt.rgba(0, 0, 0, 0.3) : "transparent"
    }
}
