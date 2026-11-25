import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Layouts
import Ciel.Ui

ApplicationWindow {
    id: window
    visible: true

    width: 2040
    height: 820

    title: "JIREN"
    color: Theme.background

    ColumnLayout {
        anchors.fill: parent
        spacing: -2
        Text {
            text: "hi"
        }
    }
}
