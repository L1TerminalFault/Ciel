pragma Singleton

import QtQuick

QtObject {
    id: manager
    property url currentWallpaper: ""
    property url nextWallpaper: ""
    property real transitionProgress: 1.0
    property bool transitioning: false
    function setWallpaper(source) {
        if (currentWallpaper === source)
            return;
        nextWallpaper = source;
        transitioning = true;
        transitionProgress = 0.0;
    }

    function finishTransition() {
        currentWallpaper = nextWallpaper;
        nextWallpaper = "";
        transitionProgress = 1.0;
        transitioning = false;
    }
}
