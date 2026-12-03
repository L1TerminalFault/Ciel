import QtQuick
import QtQuick.Layouts
import Ciel.Ui 1.0

Item {
    id: root

    property var model: []
    property int currentIndex: 0
    property string placeholder: "Search..."

    readonly property string currentText: (model && model.length > currentIndex && currentIndex >= 0) ? model[currentIndex] : ""

    signal activated(int index, string text)

    implicitWidth: 180
    implicitHeight: 38 // Bumped by 2px

    readonly property bool hovered: mouseArea.containsMouse
    property bool isOpen: false

    readonly property real pressScaleTarget: mouseArea.pressed ? Math.max(0.984, 1.0 - (3.2 / Math.max(root.width, 1.0))) : 1.0
    property real currentScale: 1.0

    Behavior on currentScale {
        CielSpring {
            damping: 0.24
            spring: 7.4
            mass: 0.7
            epsilon: 0.001
        }
    }

    scale: currentScale

    function open() {
        if (!isOpen) {
            updateCoordinates();
            isOpen = true;
        }
    }

    function close() {
        if (isOpen) {
            isOpen = false;
        }
    }

    function toggle() {
        if (isOpen)
            close();
        else
            open();
    }

    function updateCoordinates() {
        if (!root.Window.window || !root.Window.window.contentItem)
            return;

        var win = root.Window.window;
        var triggerPos = root.mapToItem(win.contentItem, 0, 0);
        var margin = 8;
        var spacing = 4;

        var targetX = triggerPos.x + (root.width / 2) - (menuCard.width / 2);
        var targetY = triggerPos.y + root.height + spacing;

        if (targetY + menuCard.height > win.height - margin) {
            targetY = triggerPos.y - menuCard.height - spacing;
        }

        targetX = Math.max(margin, Math.min(win.width - menuCard.width - margin, targetX));
        targetY = Math.max(margin, Math.min(win.height - menuCard.height - margin, targetY));

        menuCard.x = targetX;
        menuCard.y = targetY;
        menuCard.opensUp = targetY < triggerPos.y;
    }

    CielSquircle {
        id: selectBg
        anchors.fill: parent
        color: "transparent"
        borderWidth: 1
        borderColor: Theme.border
    }

    RowLayout {
        id: selectLayout
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 6
        spacing: 8

        Text {
            text: root.currentText
            font.pixelSize: 12
            font.weight: Font.Medium
            color: Theme.textPrimary
            elide: Text.ElideRight
            Layout.fillWidth: true
        }

        CielIconButton {
            icon: "selector"
            iconSize: Theme.XSMALL
            Layout.preferredWidth: 24
            Layout.preferredHeight: 24
            Layout.alignment: Qt.AlignVCenter
            onClicked: root.toggle()
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        anchors.rightMargin: 34
        onPressed: {
            root.currentScale = Qt.binding(function () {
                return root.pressScaleTarget;
            });
        }
        onReleased: {
            root.currentScale = 1.0;
        }
        onCanceled: {
            root.currentScale = 1.0;
        }
        onClicked: root.toggle()
    }

    Item {
        id: overlayArea
        parent: root.Window.window ? root.Window.window.contentItem : root
        anchors.fill: parent
        visible: root.isOpen || menuCard.opacity > 0.0
        z: 99999

        property real openProgress: root.isOpen ? 1.0 : 0.0

        Behavior on openProgress {
            CielSpring {
                damping: 0.30
                spring: 5.6
                mass: 0.95
                epsilon: 0.001
            }
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: false
            onPressed: root.close()
        }

        Item {
            id: menuCard
            property bool opensUp: false

            width: Math.max(root.width, 240)
            height: menuColumn.implicitHeight + 12

            opacity: Math.min(1.0, overlayArea.openProgress * 1.8)

            transform: Scale {
                origin.x: menuCard.width / 2
                origin.y: menuCard.opensUp ? menuCard.height : 0
                xScale: 1.0
                yScale: 0.88 + (overlayArea.openProgress * 0.12)
            }

            CielSquircle {
                anchors.fill: parent
                color: Theme.surface
                borderWidth: 1
                borderColor: Theme.border
            }

            ColumnLayout {
                id: menuColumn
                anchors.fill: parent
                anchors.margins: 6
                spacing: 6

                CielInput {
                    id: searchField
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38
                    isPrimary: true
                    placeholder: "Search..."
                    preContent: Component {
                        Item {
                            readonly property real leftPad: 5
                            readonly property real rightPad: 15

                            implicitWidth: leftPad + searchIcon.implicitWidth + rightPad
                            implicitHeight: searchIcon.implicitHeight

                            CielIcon {
                                id: searchIcon
                                anchors.left: parent.left
                                anchors.leftMargin: parent.leftPad
                                anchors.verticalCenter: parent.verticalCenter
                                icon: "search"
                                color: Theme.textPrimary
                                size: Theme.SMALL
                            }
                        }
                    }

                    onTextChanged: {
                        // 3. Filter the Repeater directly
                        itemRepeater.model = root.model.filter(function (item) {
                            return item.toLowerCase().includes(text.toLowerCase());
                        });
                    }
                }

                // FIXED: Hard cap the ScrollView height to force scrolling
                // FIXED: Use a Column inside ScrollView instead of ListView
                CielScrollView {
                    Layout.fillWidth: true
                    // Cap the height so it scrolls if there are too many fonts
                    Layout.preferredHeight: Math.min(menuColumnItems.implicitHeight, 200)
                    showScrollBar: true

                    // 1. Explicitly define the content bounds
                    contentWidth: width
                    contentHeight: menuColumnItems.implicitHeight

                    Column {
                        id: menuColumnItems
                        width: parent.width
                        spacing: 2

                        Repeater {
                            id: itemRepeater
                            // 2. Initialize with full model
                            model: root.model

                            CielMenuItem {
                                width: menuColumnItems.width
                                text: modelData
                                forceIconSpace: false

                                onTriggered: {
                                    var originalIndex = root.model.indexOf(modelData);
                                    root.currentIndex = originalIndex;
                                    root.activated(originalIndex, modelData);
                                    root.close();
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
