import QtQuick

Text {
    id: root

    property string currentTime: Qt.formatDateTime(new Date(), "hh:mm")

    FontLoader {
        id: clockFont
        source: Qt.resolvedUrl("font/Panchang-Extrabold.otf")
    }

    text: root.currentTime
    font.family: clockFont.name
    font.pixelSize: 200
    color: "#E6FFFFFF"

    Timer {
        interval: 1000
        running: true
        repeat: true

        onTriggered: {
            root.currentTime = Qt.formatDateTime(new Date(), "hh:mm");
        }
    }
}
