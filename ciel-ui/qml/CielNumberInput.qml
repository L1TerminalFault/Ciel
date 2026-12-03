import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as T
import Ciel.Ui

CielSquircle {
    id: root

    property int value: 0
    property int minValue: -999999
    property int maxValue: 999999
    property int stepSize: 1
    property string suffix: ""

    signal valueModified(int newValue)

    implicitWidth: 140
    implicitHeight: 36
    color: Theme.surface
    radius: 10
    borderColor: Theme.border
    borderWidth: 1

    onValueChanged: {
        if (inputField.text !== value.toString()) {
            inputField.text = value.toString();
        }
    }

    Component.onCompleted: {
        inputField.text = value.toString();
    }

    function increment() {
        var newVal = Math.min(maxValue, value + stepSize);
        if (newVal !== value) {
            value = newVal;
            valueModified(value);
        }
    }

    function decrement() {
        var newVal = Math.max(minValue, value - stepSize);
        if (newVal !== value) {
            value = newVal;
            valueModified(value);
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 4
        spacing: 0

        // --- MINUS BUTTON ---
        Item {
            Layout.preferredWidth: 28
            Layout.preferredHeight: 28

            // Change cursor based on whether we can go lower
            HoverHandler {
                cursorShape: root.value <= root.minValue ? Qt.ForbiddenCursor : Qt.PointingHandCursor
            }

            CielIconButton {
                anchors.fill: parent
                icon: "minus"
                iconSize: 16
                // Turns the icon gray when at the minimum
                iconColor: root.value <= root.minValue ? Theme.background : Theme.textPrimary
                onClicked: root.decrement()
            }
        }

        // --- CENTER TEXT AREA ---
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            RowLayout {
                anchors.centerIn: parent
                spacing: 2

                Text {
                    id: measureText
                    text: inputField.text
                    font: inputField.font
                    visible: false
                }

                T.TextField {
                    id: inputField
                    Layout.preferredWidth: measureText.implicitWidth + 4
                    Layout.preferredHeight: parent.height
                    horizontalAlignment: TextInput.AlignRight
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.textPrimary
                    font.pixelSize: 14
                    font.weight: Font.Medium
                    background: null
                    selectByMouse: true
                    padding: 0
                    leftPadding: 0
                    rightPadding: 0
                    topPadding: 0
                    bottomPadding: 0

                    validator: IntValidator {
                        bottom: root.minValue
                        top: root.maxValue
                    }

                    onEditingFinished: {
                        var parsed = parseInt(text);
                        if (isNaN(parsed))
                            parsed = root.value;
                        parsed = Math.max(root.minValue, Math.min(root.maxValue, parsed));
                        root.value = parsed;
                        text = parsed.toString();
                        root.valueModified(parsed);
                    }
                }

                Text {
                    id: suffixText
                    text: root.suffix
                    color: Theme.textSecondary
                    font.pixelSize: 14
                    font.weight: Font.Medium
                    visible: root.suffix !== ""
                }
            }
        }

        // --- PLUS BUTTON ---
        Item {
            Layout.preferredWidth: 28
            Layout.preferredHeight: 28

            // Change cursor based on whether we can go higher
            HoverHandler {
                cursorShape: root.value >= root.maxValue ? Qt.ForbiddenCursor : Qt.PointingHandCursor
            }

            CielIconButton {
                anchors.fill: parent
                icon: "plus"
                iconSize: 16
                // Turns the icon gray when at the maximum
                iconColor: root.value >= root.maxValue ? Theme.background : Theme.textPrimary
                onClicked: root.increment()
            }
        }
    }
}
