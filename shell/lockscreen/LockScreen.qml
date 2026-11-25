import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root

    property int pendingShots: 0

    function triggerLock() {
        if (sessionLock.locked || root.pendingShots > 0)
            return;

        const screens = Quickshell.screens;
        if (!screens || screens.length === 0) {
            console.log("[LockScreen] No screens enumerated, locking immediately");
            sessionLock.locked = true;
            return;
        }

        root.pendingShots = screens.length;
        grimSafetyTimer.restart();

        for (let i = 0; i < screens.length; i++) {
            const name = screens[i].name;
            console.log("[LockScreen] Capturing screen:", name);
            const proc = grimComponent.createObject(root, {
                outputName: name,
                outPath: "/tmp/ciel-desktop-" + name + ".png"
            });
            proc.running = true;
        }
    }

    Timer {
        id: grimSafetyTimer
        interval: 1000
        repeat: false
        onTriggered: {
            if (root.pendingShots > 0) {
                console.warn("[LockScreen] grim timed out, forcing lock");
                root.pendingShots = 0;
                sessionLock.locked = true;
            }
        }
    }

    IpcHandler {
        target: "lockscreen"
        function lock() {
            root.triggerLock();
        }
    }

    Component {
        id: grimComponent
        Process {
            property string outputName: ""
            property string outPath: ""
            command: ["grim", "-o", outputName, outPath]
            onExited: function (code, status) {
                console.log("[LockScreen] grim exited for", outputName, "code:", code);
                root.pendingShots--;
                if (root.pendingShots <= 0) {
                    grimSafetyTimer.stop();
                    root.pendingShots = 0;
                    sessionLock.locked = true;
                }
                destroy();
            }
        }
    }

    LockManager {
        id: lockManager
        sessionLock: sessionLock
    }

    WlSessionLock {
        id: sessionLock

        LockScreenSurface {
            lockManager: lockManager
        }
    }
}
