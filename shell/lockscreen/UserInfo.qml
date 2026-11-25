import QtQuick

Column {
    spacing: 8

    Text {
        anchors.horizontalCenter: parent.horizontalCenter

        text: "Welcome back"

        font.pixelSize: 25
        font.weight: Font.Medium

        color: "white"
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter

        text: "Your session is waiting."

        font.pixelSize: 14

        color: "#BBBBBB"
    }
}
