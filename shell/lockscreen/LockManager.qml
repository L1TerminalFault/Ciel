import QtQuick
import Quickshell
import Quickshell.Services.Pam

QtObject {
    id: root

    property var sessionLock

    property string statusMessage: ""
    property string pendingPassword: ""
    property bool unlocking: false

    readonly property bool authenticating: pam.active

    function authenticate(password) {
        if (pam.active || root.unlocking || !password || password.length === 0)
            return;
        pendingPassword = password;
        statusMessage = "Authenticating...";

        if (!pam.start()) {
            pendingPassword = "";
            statusMessage = "Unable to start authentication";
        }
    }

    function cancelAuthentication() {
        if (pam.active)
            pam.abort();

        pendingPassword = "";
        statusMessage = "";
        unlocking = false;
    }

    function beginUnlock() {
        pendingPassword = "";
        statusMessage = "";
        unlocking = true;
        unlockFallbackTimer.restart();
    }

    function finishUnlock() {
        unlockFallbackTimer.stop();
        if (!unlocking)
            return;

        if (sessionLock)
            sessionLock.locked = false;

        unlocking = false;
    }

    property Timer unlockFallbackTimer: Timer {
        interval: 800
        repeat: false
        onTriggered: root.finishUnlock()
    }

    function handleFailure(message) {
        pendingPassword = "";
        statusMessage = message;
    }

    property PamContext pam: PamContext {
        config: "system-auth"

        onPamMessage: {
            console.log("[PAM msg]", "responseRequired:", responseRequired, "msg:", message);
            if (responseRequired) {
                if (root.pendingPassword.length > 0) {
                    respond(root.pendingPassword);
                } else {
                    root.statusMessage = message;
                }
            } else if (message.length > 0) {
                root.statusMessage = message;
            }
        }

        onCompleted: function (result) {
            console.log("[PAM completed]", result);
            root.pendingPassword = "";

            if (result === PamResult.Success) {
                root.beginUnlock();
            } else if (result === PamResult.Failed) {
                root.handleFailure("Incorrect password");
            } else if (result === PamResult.MaxTries) {
                root.handleFailure("Authentication attempts exhausted");
            } else {
                root.handleFailure("Authentication error");
            }
        }

        onError: function (error) {
            console.error("[PAM error]", error);
            root.pendingPassword = "";
            root.handleFailure("Authentication error");
        }
    }
}
