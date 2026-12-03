import QtQuick
import QtQuick.Window
import QtQuick.Controls as T
import QtQuick.Layouts
import Ciel.Ui
import Ciel.Files
import QtQuick.Controls

CielPopup {
    id: root
    contentWidth: 320
    contentHeight: content.implicitHeight + contentPadding * 2
    contentPadding: 20


    property string bookmarkName:"-"
    property string bookmarkPath: "-"

    ColumnLayout {
        id: content
        width: root.contentWidth - root.contentPadding * 2
        spacing: 24

        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            Text {
                text: "Add Bookmark"
                font.pixelSize: 15
                font.weight: Font.DemiBold
                color: Theme.textPrimary
            }
            Item {
                Layout.fillWidth: true
            }
            CielIconButton {
                icon: "x"
                onClicked: {
                    root.close();
                }
            }
        }
    ColumnLayout {
    Layout.alignment: Qt.AlignHCenter 
    
    width: 300 
    spacing: 20

    FolderIcon {
        Layout.preferredWidth: 78
        Layout.preferredHeight: 64
        hasFiles: false
        Layout.alignment: Qt.AlignHCenter | Qt.AlignTop 
    }

    CielInput {
        id: nameInput
        text: root.bookmarkName
        Layout.fillWidth: true 
        Layout.preferredWidth: 0 
    }
} 
      RowLayout {
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignRight
        spacing: 8
        CielButton {
          text: "Cancel"
          onClicked: {
            root.close();
          }
        }
        CielButton{
          text: "Add"
          primary: true
          onClicked: {
             var finalName = nameInput.text.trim();
            if (finalName === "") finalName = root.bookmarkName; 
            BookmarkManager.addBookmark(finalName, root.bookmarkPath);
            root.close();          }
        }
      }
  }
}
