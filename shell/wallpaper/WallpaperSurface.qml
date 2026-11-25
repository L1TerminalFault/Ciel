import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root

    required property var modelData

    screen: modelData

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "ciel-wallpaper"

    color: "black"

    Image {
        id: wallpaper

        anchors.fill: parent

        source: Qt.resolvedUrl("wallpapers/nature1.jpg")

        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        smooth: true

        onStatusChanged: {
            console.log("[Wallpaper] Image status:", status, "Source:", source, "Size:", sourceSize);

            if (status === Image.Error) {
                console.error("[Wallpaper] Failed to load:", source);
            }
        }
    }

    Component.onCompleted: {
        console.log("[Wallpaper] Surface created:", modelData.name, width, height);
    }
}
