import QtQuick
import QtQuick.Effects
import Quickshell.Wayland
import Ciel.Ui

WlSessionLockSurface {
    id: root

    required property var lockManager
    property string screenName: ""
    property bool useDarkIcon: false

    color: "black"

    function initSurface() {
        if (root.lockManager)
            root.lockManager.unlocking = false;

        contentLayer.y = 0;

        const name = root.screenName.length > 0 ? root.screenName : (root.screen ? root.screen.name : "");

        desktopSnapshot.source = "";
        if (name.length > 0)
            desktopSnapshot.source = "file:///tmp/ciel-desktop-" + name + ".png";

        updateIconContrast();
        passwordInput.forceActiveFocus();
    }

    function updateIconContrast() {
        if (!wallpaper.source || wallpaper.source.toString().length === 0)
            return;

        if (iconSampleCanvas.isImageLoaded(wallpaper.source))
            iconSampleCanvas.requestPaint();
        else
            iconSampleCanvas.loadImage(wallpaper.source);
    }

    Component.onCompleted: initSurface()

    onVisibleChanged: {
        if (visible)
            initSurface();
    }

    Image {
        id: desktopSnapshot
        anchors.fill: parent
        cache: false
        asynchronous: false
        fillMode: Image.PreserveAspectCrop
    }

    Canvas {
        id: iconSampleCanvas
        width: 64
        height: 64
        visible: false

        onImageLoaded: requestPaint()

        onPaint: {
            if (!isImageLoaded(wallpaper.source))
                return;

            const ctx = getContext("2d");
            if (!ctx)
                return;

            ctx.clearRect(0, 0, width, height);
            ctx.drawImage(wallpaper.source, 0, 0, width, height);

            const imgData = ctx.getImageData(24, 42, 16, 8);
            if (!imgData || !imgData.data)
                return;

            const data = imgData.data;
            let sum = 0.0;
            let count = 0;

            for (let i = 0; i + 3 < data.length; i += 4) {
                if (data[i + 3] <= 2)
                    continue;
                const r = data[i] / 255.0;
                const g = data[i + 1] / 255.0;
                const b = data[i + 2] / 255.0;
                sum += 0.2126 * r + 0.7152 * g + 0.0722 * b;
                count++;
            }

            if (count === 0)
                return;

            const rawLuminance = sum / count;
            root.useDarkIcon = rawLuminance > 0.36;
        }
    }

    Item {
        id: contentLayer
        width: parent.width
        height: parent.height
        y: root.lockManager.unlocking ? -root.height : 0

        Behavior on y {
            enabled: root.lockManager.unlocking
            SpringAnimation {
                spring: 5.5
                damping: 0.45
                mass: 1.0
                epsilon: 1.0
            }
        }

        onYChanged: {
            if (root.lockManager.unlocking && root.height > 0 && y <= -root.height + 4) {
                root.lockManager.finishUnlock();
            }
        }

        Image {
            id: wallpaper
            anchors.fill: parent
            source: Qt.resolvedUrl("wallpapers/default4.jpg")
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            smooth: true
            onStatusChanged: {
                if (status === Image.Ready) {
                    passwordInput.updateTextContrast();
                    root.updateIconContrast();
                }
            }
        }

        Item {
            id: micaBackdrop
            anchors.fill: parent
            visible: false
            layer.enabled: true

            MultiEffect {
                anchors.fill: parent
                source: wallpaper
                autoPaddingEnabled: false
                blurEnabled: true
                blurMax: 30
                blur: 1.0
                brightness: 0.2
                saturation: 1.0
            }

            Rectangle {
                anchors.fill: parent
                color: "transparent"
            }

            Canvas {
                id: grainTile
                width: 128
                height: 128
                visible: false
                onPaint: {
                    var ctx = getContext("2d");
                    var img = ctx.createImageData(width, height);
                    var data = img.data;
                    for (var i = 0; i < data.length; i += 4) {
                        var v = Math.random() * 255;
                        data[i] = v;
                        data[i + 1] = v;
                        data[i + 2] = v;
                        data[i + 3] = 255;
                    }
                    ctx.putImageData(img, 0, 0);
                    grainOverlay.source = toDataURL();
                }
                Component.onCompleted: requestPaint()
            }

            Image {
                id: grainOverlay
                anchors.fill: parent
                fillMode: Image.Tile
                opacity: 0.12
                smooth: false
            }
        }

        Column {
            anchors.top: parent.top
            anchors.topMargin: parent.height * 0.10
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: -30

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDate(new Date(), "dddd, d MMMM")
                color: "#E6FFFFFF"
                font.pixelSize: 19
                font.weight: Font.Medium
            }

            Clock {
                anchors.horizontalCenter: parent.horizontalCenter
            }
        }

        Column {
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 48
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 12

            PasswordInput {
                id: passwordInput
                anchors.horizontalCenter: parent.horizontalCenter

                micaSource: micaBackdrop
                wallpaperSource: wallpaper.source
                busy: root.lockManager.authenticating

                onAuthenticateRequested: function (password) {
                    root.lockManager.authenticate(password);
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Fingerprint or Enter Password"
                color: "#CCFFFFFF"
                font.pixelSize: 12
                font.weight: Font.Medium
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: bypassLabel.implicitWidth + 24
                height: 26
                radius: 13
                color: bypassArea.containsMouse ? "#55FFFFFF" : "#33FFFFFF"
                border.color: "#66FFFFFF"
                border.width: 1

                Text {
                    id: bypassLabel
                    anchors.centerIn: parent
                    text: "Dev Bypass"
                    color: root.useDarkIcon ? "#111113" : "#FFFFFF"
                    font.pixelSize: 11
                    font.weight: Font.Medium
                }

                MouseArea {
                    id: bypassArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.lockManager.beginUnlock()
                }
            }
        }
    }

    Connections {
        target: root.lockManager
        ignoreUnknownSignals: true
        function onStatusMessageChanged() {
            const msg = root.lockManager.statusMessage;
            if (msg === "Incorrect password" || msg === "Authentication attempts exhausted" || msg === "Authentication error")
                passwordInput.triggerInvalidFeedback();
        }
    }
}
