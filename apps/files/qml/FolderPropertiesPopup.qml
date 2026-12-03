import QtQuick
import QtQuick.Window
import QtQuick.Controls as T
import QtQuick.Layouts
import Ciel.Ui
import Ciel.Files
import QtQuick.Controls

CielPopup {
    id: root
    property string folderPath: ""
    readonly property string displayName: folderPath.length > 0 ? folderPath.replace(/\/+$/, "").split("/").pop() : ""
    property string sizeText: "—"
    property string contentsText: "—"
    property string createdText: "—"
    property string modifiedText: "—"
    property string accessedText: "—"
    function formatBytes(bytes) {
        if (bytes < 0) return "—";
        if (bytes < 1024) return bytes + " B";
        var units = ["KB", "MB", "GB", "TB"];
        var v = bytes / 1024;
        var i = 0;
        while (v >= 1024 && i < units.length - 1) { v /= 1024; i++; }
        return v.toFixed(v < 10 ? 1 : 0) + " " + units[i];
    }
    contentWidth: 420
    contentHeight: content.implicitHeight + contentPadding * 2
    contentPadding: 20
    onOpened: {
        if (root.folderPath !== "") {
          // (ketse): we can get timestamps synchronosly since its instantanios
            var times = propsHelper.getFileTimestamps(root.folderPath);
            root.createdText = times.created || "Unknown";
            root.modifiedText = times.modified || "Unknown";
            root.accessedText = times.accessed || "Unknown";

            propsHelper.computeFolderProperties(root.folderPath);
        }
    }

    onClosed: {
        propsHelper.cancel();
    }
    PropoertieHelper {
        id: propsHelper

        onRunningChanged: {
            if (running) {
                root.sizeText = "Calculating...";
                root.contentsText = "Calculating...";
            }
        }

        onFinished: (totalBytes, fileCount, subFolderCount) => {
            root.sizeText = formatBytes(totalBytes);
            root.contentsText = fileCount + " files, " + subFolderCount + " sub-folders";
        }

        onError: msg => {
            console.warn("Failed to compute folder size:", msg);
            root.sizeText = "Error";
            root.contentsText = "Error";
        }
    }
    ColumnLayout {
        id: content
        width: root.contentWidth - root.contentPadding * 2
        spacing: 16

        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            Text {
                text: "Folder Properties"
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
        RowLayout {
          Layout.fillWidth: true
          spacing: 20
          FolderIcon {
              Layout.preferredWidth: 78
              Layout.preferredHeight: 64
              hasFiles: false
              Layout.alignment: Qt.AlignTop 
          }
          CielInput {
              text: root.displayName
              Layout.fillWidth: true 
              Layout.preferredWidth: 0 
    }
}
        CielSeparator {}
        RowLayout {
            Layout.fillWidth: true
            spacing: 32
            Text {
                text: "Type"
                color: Theme.textSecondary
                Layout.preferredWidth: 80
                horizontalAlignment: Text.AlignRight
            }
            Text {
                text: "Folder"
                color: Theme.textPrimary
                Layout.fillWidth: true
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 32
            Text {
                text: "Open with"
                color: Theme.textSecondary
                Layout.preferredWidth: 80
                horizontalAlignment: Text.AlignRight
            }
            Text {
                text: "Files"
                color: Theme.textPrimary
                Layout.fillWidth: true
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 32
            Text {
                text: "Location"
                color: Theme.textSecondary
                Layout.preferredWidth: 80
                horizontalAlignment: Text.AlignRight
            }
            Text {
                text: root.folderPath
                color: Theme.textPrimary
                Layout.fillWidth: true
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 32
            Text {
                text: "Size"
                color: Theme.textSecondary
                Layout.preferredWidth: 80
                horizontalAlignment: Text.AlignRight
            }
            Text {
                text: root.sizeText
                color: Theme.textPrimary
                Layout.fillWidth: true
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 32
            Text {
                text: "Contents"
                color: Theme.textSecondary
                Layout.preferredWidth: 80
                horizontalAlignment: Text.AlignRight
            }
            Text {
                text: root.contentsText
                color: Theme.textPrimary
                Layout.fillWidth: true
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 32
            Text {
                text: "Created"
                color: Theme.textSecondary
                Layout.preferredWidth: 80
                horizontalAlignment: Text.AlignRight
            }
            Text {
                text: root.createdText
                color: Theme.textPrimary
                Layout.fillWidth: true
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 32
            Text {
                text: "Modified"
                color: Theme.textSecondary
                Layout.preferredWidth: 80
                horizontalAlignment: Text.AlignRight
            }
            Text {
                text: root.modifiedText
                color: Theme.textPrimary
                Layout.fillWidth: true
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 32
            Text {
                text: "Accessed"
                color: Theme.textSecondary
                Layout.preferredWidth: 80
                horizontalAlignment: Text.AlignRight
            }
            Text {
                text: root.accessedText
                color: Theme.textPrimary
                Layout.fillWidth: true
            }
          }
    }
}
