import QtQuick
import QtQuick.Layouts
import Ciel.Ui

ColumnLayout {
    id: root
    spacing: 16

    property alias selectedFont: fontCombo.currentText
    property var fontList: Qt.fontFamilies()

    CielComboBox {
        id: fontCombo
        Layout.fillWidth: true
        placeholder: "Search fonts..."
        model: root.fontList
        currentIndex: {
            var idx = root.fontList.indexOf(root.selectedFont);
            return idx !== -1 ? idx : 0;
        }
    }
}
