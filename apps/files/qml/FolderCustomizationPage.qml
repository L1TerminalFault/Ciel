import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Ciel.Ui

CielPopup {
    id: root

    property string selectedColor: "#64c5fa"
    property var selectedGradient: null
    property bool useShader: false
    property string shaderPresetId: "" 
    property string shaderType: "mesh"
    property var shaderPalette: ["#ffffff", "#ec1e29", "#e76330", "#8867db", "#ffffff"]

    property bool showTitle: true
    property string folderTitle: "MyFolder"
    property int titleFontSize: 15
    property string titleFontFamily: "Inter" 

    readonly property var shaderPresets: [
        {
            id: "ember",
            type: "mesh",
            colors: ["#ffffff", "#ec1e29", "#e76330", "#8867db", "#ffffff"],
            swatchTop: "#ec1e29",
            swatchBottom: "#8867db"
        },
        {
            id: "neural",
            type: "neuro",
            colors: ["#ffffff", "#6153d4", "#1a1233"],
            swatchTop: "#6153d4",
            swatchBottom: "#1a1233"
        },
        {
            id: "gem-green",
            type: "gem",
            colors: ["#2fb64c", "#cdff61", "#ffffff"],
            swatchTop: "#2fb64c",
            swatchBottom: "#cdff61"
        },
        {
            id: "silver",
            type: "liquid",
            colors: ["#ffffff"],
            swatchTop: "#ffffff",
            swatchBottom: "#8e8e93"
        },
        {
            id: "gold",
            type: "liquid",
            colors: ["#f5c35a"],
            swatchTop: "#f5c35a",
            swatchBottom: "#8a5a00"
        }
    ]

    contentWidth: 840
    contentHeight: content.implicitHeight + contentPadding * 2
    contentPadding: 25

    ColumnLayout {
        id: content
        width: root.contentWidth - root.contentPadding * 2
        spacing: 20

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Text {
                text: "Customize Folder"
                font.pixelSize: 15
                font.weight: Font.DemiBold
                color: Theme.textPrimary
            }
            Item {
                Layout.fillWidth: true
            }
            CielIconButton {
                icon: "x"
                iconSize: Theme.XSMALL
                onClicked: root.close()
            }
        }

        CielSquircle {
            Layout.fillWidth: true
            Layout.preferredHeight: 500
            color: Theme.background
            radius: 20

            RowLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 24

                // Folder Preview Area
                Item {
                    Layout.fillHeight: true
                    Layout.fillWidth: true
                    Layout.preferredWidth: 450

                    CielSquircle {
                        anchors.fill: parent
                        anchors.margins: 10
                        color: Theme.background
                        radius: 16

                        FolderIcon {
                            id: previewIcon
                            anchors.centerIn: parent
                            width: 190
                            height: 140
                            hasFiles: true
                            color: root.selectedColor
                            gradientTop: root.selectedGradient ? root.selectedGradient.top : "transparent"
                            gradientBottom: root.selectedGradient ? root.selectedGradient.bottom : "transparent"
                            useGradient: root.selectedGradient !== null && root.selectedGradient !== undefined

                            useShader: root.useShader
                            shaderType: root.shaderType
                            palette: root.shaderPalette
                            animated: true                 // the preview is one icon, so it can always animate
                            showTitle: root.showTitle
                            titleText: root.folderTitle
                            titleFontSize: root.titleFontSize
                            titleFontFamily: root.titleFontFamily

                            onColorChanged: doABop()
                            onGradientTopChanged: doABop()
                            onGradientBottomChanged: doABop()
                            onUseShaderChanged: doABop()
                            onShaderTypeChanged: doABop()
                            onPaletteChanged: doABop()
                        }
                    }
                }

                CielScrollView {
                    id: settingsScroll
                    Layout.fillHeight: true
                    Layout.fillWidth: true
                    Layout.preferredWidth: 320
                    Layout.topMargin: 0
                    Layout.bottomMargin: 0
                    Layout.rightMargin: -10
                    showScrollBar: true
                    contentHeight: settingsWrapper.height
                    contentWidth: width
                    Item {
                        id: settingsWrapper
                        width: settingsScroll.availableWidth
                        height: settingsLayout.implicitHeight + 60
                        ColumnLayout {
                            id: settingsLayout
                            width: parent.width
                            spacing: 14

                            CielSquircle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 180
                                color: Theme.surface
                                radius: 12

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 16
                                    spacing: 16

                                    Text {
                                        text: "Background Color"
                                        color: Theme.textPrimary
                                        font.pixelSize: 14
                                        font.weight: Font.Medium
                                    }

                                    Item {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 110

                                        SwipeView {
                                            id: colorSwipeView
                                            anchors.fill: parent
                                            anchors.bottomMargin: 20
                                            clip: true
                                            currentIndex: colorPageIndicator.currentIndex

                                            // --- PAGE 1: Solid Colors ---
                                            Item {
                                                GridLayout {
                                                    anchors.fill: parent
                                                    anchors.rightMargin: 10
                                                    columns: 4
                                                    columnSpacing: 8
                                                    rowSpacing: 8
                                                    Repeater {
                                                        model: ["#64c5fa", "#34c759", "#ff9500", "#ff3b30", "#af52de", "#ff2d55", "#5856d6", "#8e8e93"]
                                                        delegate: CielSquircle {
                                                            id: colorSwatch
                                                            Layout.fillWidth: true
                                                            Layout.preferredHeight: 30
                                                            implicitHeight: 30
                                                            color: modelData

                                                            property bool isPressed: false

                                                            transform: Scale {
                                                                origin.x: (colorSwatch.width || 30) / 2
                                                                origin.y: (colorSwatch.height || 30) / 2
                                                                xScale: colorSwatch.isPressed ? 1.02 : 1.0
                                                                yScale: colorSwatch.isPressed ? 0.92 : 1.0
                                                                Behavior on xScale {
                                                                    CielSpring {
                                                                        damping: 0.28
                                                                        spring: 5.4
                                                                        mass: 0.9
                                                                        epsilon: 0.001
                                                                    }
                                                                }
                                                                Behavior on yScale {
                                                                    CielSpring {
                                                                        damping: 0.28
                                                                        spring: 5.4
                                                                        mass: 0.9
                                                                        epsilon: 0.001
                                                                    }
                                                                }
                                                            }

                                                            MouseArea {
                                                                anchors.fill: parent
                                                                onPressed: colorSwatch.isPressed = true
                                                                onCanceled: colorSwatch.isPressed = false
                                                                onClicked: {
                                                                    colorSwatch.isPressed = false;
                                                                    root.selectedColor = modelData;
                                                                    root.selectedGradient = null;
                                                                    root.useShader = false; // Turn off shader
                                                                }
                                                            }

                                                            CielIcon {
                                                                anchors.centerIn: parent
                                                                icon: "check"
                                                                size: 18
                                                                color: "#ffffff"
                                                                visible: root.selectedColor === modelData && !root.selectedGradient && !root.useShader
                                                                scale: visible ? 1.0 : 0.0
                                                                Behavior on scale {
                                                                    CielSpring {
                                                                        damping: 0.28
                                                                        spring: 5.4
                                                                        mass: 0.9
                                                                        epsilon: 0.001
                                                                    }
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }

                                            // --- PAGE 2: Gradients ---
                                            Item {
                                                GridLayout {
                                                    anchors.fill: parent
                                                    anchors.leftMargin: 10
                                                    anchors.rightMargin: 10
                                                    columns: 4
                                                    columnSpacing: 8
                                                    rowSpacing: 8
                                                    Repeater {
                                                        model: [
                                                            {
                                                                id: "sunset",
                                                                top: "#ff9500",
                                                                bottom: "#ff2d55"
                                                            },
                                                            {
                                                                id: "ocean",
                                                                top: "#64c5fa",
                                                                bottom: "#5856d6"
                                                            },
                                                            {
                                                                id: "forest",
                                                                top: "#34c759",
                                                                bottom: "#1a5ca6"
                                                            },
                                                            {
                                                                id: "mono",
                                                                top: "#ffffff",
                                                                bottom: "#8e8e93"
                                                            },
                                                            {
                                                                id: "candy",
                                                                top: "#ff2d55",
                                                                bottom: "#af52de"
                                                            },
                                                            {
                                                                id: "fire",
                                                                top: "#ff3b30",
                                                                bottom: "#5856d6"
                                                            },
                                                            {
                                                                id: "mint",
                                                                top: "#34c759",
                                                                bottom: "#64c5fa"
                                                            },
                                                            {
                                                                id: "twilight",
                                                                top: "#5856d6",
                                                                bottom: "#ff9500"
                                                            }
                                                        ]
                                                        delegate: CielSquircle {
                                                            id: gradientSwatch
                                                            Layout.fillWidth: true
                                                            Layout.preferredHeight: 30
                                                            implicitHeight: 30
                                                            color: "transparent"
                                                            gradientTop: modelData.top
                                                            gradientBottom: modelData.bottom
                                                            useGradient: true

                                                            property bool isPressed: false

                                                            transform: Scale {
                                                                origin.x: (gradientSwatch.width || 30) / 2
                                                                origin.y: (gradientSwatch.height || 30) / 2
                                                                xScale: gradientSwatch.isPressed ? 1.02 : 1.0
                                                                yScale: gradientSwatch.isPressed ? 0.92 : 1.0
                                                                Behavior on xScale {
                                                                    CielSpring {
                                                                        damping: 0.28
                                                                        spring: 5.4
                                                                        mass: 0.9
                                                                        epsilon: 0.001
                                                                    }
                                                                }
                                                                Behavior on yScale {
                                                                    CielSpring {
                                                                        damping: 0.28
                                                                        spring: 5.4
                                                                        mass: 0.9
                                                                        epsilon: 0.001
                                                                    }
                                                                }
                                                            }

                                                            MouseArea {
                                                                anchors.fill: parent
                                                                onPressed: gradientSwatch.isPressed = true
                                                                onCanceled: gradientSwatch.isPressed = false
                                                                onClicked: {
                                                                    gradientSwatch.isPressed = false;
                                                                    root.selectedGradient = modelData;
                                                                    root.selectedColor = "";
                                                                    root.useShader = false; // Turn off shader
                                                                }
                                                            }

                                                            CielIcon {
                                                                anchors.centerIn: parent
                                                                icon: "check"
                                                                size: 18
                                                                color: "#ffffff"
                                                                visible: (root.selectedGradient?.id ?? "") === modelData.id && !root.useShader
                                                                scale: visible ? 1.0 : 0.0
                                                                Behavior on scale {
                                                                    CielSpring {
                                                                        damping: 0.28
                                                                        spring: 5.4
                                                                        mass: 0.9
                                                                        epsilon: 0.001
                                                                    }
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }

                                            // --- PAGE 3: Shader (Mesh Gradient) ---
                                            Item {
                                                GridLayout {
                                                    id: shaderGrid
                                                    anchors.fill: parent
                                                    anchors.leftMargin: 10
                                                    anchors.rightMargin: 10
                                                    columns: 4
                                                    columnSpacing: 8
                                                    rowSpacing: 8

                                                    Repeater {
                                                        model: root.shaderPresets
                                                        delegate: CielSquircle {
                                                            id: shaderSwatch

                                                            // fixed 4-column width, so 2 swatches match the other pages
                                                            // (empty grid columns collapse, which would stretch them)
                                                            Layout.preferredWidth: (shaderGrid.width - 3 * shaderGrid.columnSpacing) / 4
                                                            Layout.preferredHeight: 30
                                                            implicitHeight: 30

                                                            color: "transparent"
                                                            gradientTop: modelData.swatchTop
                                                            gradientBottom: modelData.swatchBottom
                                                            useGradient: true

                                                            property bool isPressed: false

                                                            transform: Scale {
                                                                origin.x: (shaderSwatch.width || 30) / 2
                                                                origin.y: (shaderSwatch.height || 30) / 2
                                                                xScale: shaderSwatch.isPressed ? 1.02 : 1.0
                                                                yScale: shaderSwatch.isPressed ? 0.92 : 1.0
                                                                Behavior on xScale {
                                                                    CielSpring {
                                                                        damping: 0.28
                                                                        spring: 5.4
                                                                        mass: 0.9
                                                                        epsilon: 0.001
                                                                    }
                                                                }
                                                                Behavior on yScale {
                                                                    CielSpring {
                                                                        damping: 0.28
                                                                        spring: 5.4
                                                                        mass: 0.9
                                                                        epsilon: 0.001
                                                                    }
                                                                }
                                                            }

                                                            MouseArea {
                                                                anchors.fill: parent
                                                                onPressed: shaderSwatch.isPressed = true
                                                                onCanceled: shaderSwatch.isPressed = false
                                                                onClicked: {
                                                                    shaderSwatch.isPressed = false;
                                                                    root.selectedGradient = null;
                                                                    root.shaderType = modelData.type;
                                                                    root.shaderPalette = modelData.colors;
                                                                    root.shaderPresetId = modelData.id;
                                                                    root.useShader = true;
                                                                }
                                                            }

                                                            CielIcon {
                                                                anchors.centerIn: parent
                                                                icon: "check"
                                                                size: 18
                                                                color: "#ffffff"
                                                                visible: root.useShader && root.shaderPresetId === modelData.id
                                                                scale: visible ? 1.0 : 0.0
                                                                Behavior on scale {
                                                                    CielSpring {
                                                                        damping: 0.28
                                                                        spring: 5.4
                                                                        mass: 0.9
                                                                        epsilon: 0.001
                                                                    }
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        PageIndicator {
                                            id: colorPageIndicator
                                            count: colorSwipeView.count
                                            currentIndex: colorSwipeView.currentIndex
                                            interactive: true
                                            anchors.bottom: parent.bottom
                                            anchors.horizontalCenter: parent.horizontalCenter
                                        }
                                    }
                                }
                            }

                            CielSquircle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 180
                                color: Theme.surface
                                radius: 12

                                CielFocusWrapper {
                                    anchors.fill: parent
                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 10
                                        spacing: 5

RowLayout {
    Layout.fillWidth: true
    Text { text: "Folder Title"; color: Theme.textPrimary; font.pixelSize: 14; font.weight: Font.Medium }
    Item { Layout.fillWidth: true }
    CielSwitch {
        checked: root.showTitle
        onToggled: root.showTitle = checked
    }
}

ColumnLayout {
    Layout.fillWidth: true
    spacing: 5
    CielInput {
        text: root.folderTitle
        Layout.fillWidth: true
        onTextChanged: root.folderTitle = text
    }
    RowLayout {
        Layout.fillWidth: true
        CielNumberInput {
            Layout.fillWidth: true
            value: root.titleFontSize
            minValue: 13
            maxValue: 30
            suffix: "px"
            onValueModified: root.titleFontSize = newValue
        }
        // Assuming FontPicker has a signal or property for the selected font
        FontPicker {
            onSelectedFontChanged: {
                                        root.titleFontFamily = selectedFont
                                    }        }
    }
}
                                    }
                                }
                            }

                            CielSquircle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 120
                                color: Theme.surface
                                radius: 12

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 16
                                    spacing: 12

                                    Text {
                                        text: "Icons"
                                        color: Theme.textPrimary
                                        font.pixelSize: 14
                                        font.weight: Font.Medium
                                    }

                                    CielButton {
                                        text: "Upload Custom Cover"
                                        Layout.fillWidth: true
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
