import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import Ciel.Ui

TextField {
    id: root

    width: 290
    height: 33
    implicitHeight: 33

    property bool busy: false
    property bool invalidAttempt: false
    property Item micaSource: null
    property url wallpaperSource: ""
    property bool useDarkText: false

    signal authenticateRequested(string password)

    function validatePassword(pwd) {
        if (typeof pwd !== "string") {
            console.warn("[PasswordInput] Validation failed: password is not a string");
            return false;
        }
        if (pwd.length === 0) {
            console.warn("[PasswordInput] Validation failed: password is empty");
            return false;
        }
        if (pwd.length > 512) {
            console.warn("[PasswordInput] Validation failed: password exceeds 512 chars:", pwd.length);
            return false;
        }
        console.log("[PasswordInput] Validation passed, length:", pwd.length);
        return true;
    }

    function computeLuminance(data) {
        if (!data || data.length < 4) {
            console.warn("[PasswordInput] Luminance calc skipped: empty pixel buffer");
            return 0.0;
        }

        let sum = 0.0;
        let count = 0;

        for (let i = 0; i + 3 < data.length; i += 4) {
            const alpha = data[i + 3] / 255.0;
            if (alpha <= 0.01)
                continue;

            const r = Math.max(0.0, Math.min(1.0, data[i] / 255.0));
            const g = Math.max(0.0, Math.min(1.0, data[i + 1] / 255.0));
            const b = Math.max(0.0, Math.min(1.0, data[i + 2] / 255.0));

            const lum = 0.2126 * r + 0.7152 * g + 0.0722 * b;
            if (!Number.isNaN(lum) && Number.isFinite(lum)) {
                sum += lum;
                count++;
            }
        }

        if (count === 0) {
            console.warn("[PasswordInput] Luminance calc: no opaque pixels sampled");
            return 0.0;
        }

        const rawLuminance = sum / count;
        const micaLuminance = (rawLuminance + 0.3) * 0.67 + 0.1 * 0.33;
        const clamped = Math.max(0.0, Math.min(1.0, micaLuminance));
        console.log("[PasswordInput] Luminance computed -> raw:", rawLuminance.toFixed(4), "mica:", clamped.toFixed(4), "samples:", count);
        return clamped;
    }

    function updateTextContrast() {
        if (!root.wallpaperSource) {
            console.warn("[PasswordInput] Contrast update skipped: wallpaperSource is null/empty");
            return;
        }
        const src = root.wallpaperSource.toString();
        if (src.length === 0) {
            console.warn("[PasswordInput] Contrast update skipped: wallpaperSource string is empty");
            return;
        }

        console.log("[PasswordInput] Updating contrast for wallpaper:", src);
        if (sampleCanvas.isImageLoaded(root.wallpaperSource)) {
            console.log("[PasswordInput] Wallpaper already loaded in Canvas, requesting paint");
            sampleCanvas.requestPaint();
        } else {
            console.log("[PasswordInput] Loading wallpaper into Canvas");
            sampleCanvas.loadImage(root.wallpaperSource);
        }
    }

    function triggerInvalidFeedback() {
        console.warn("[PasswordInput] Triggering invalid attempt feedback");
        root.invalidAttempt = true;
        shakeAnim.restart();
    }

    onTextChanged: {
        if (root.invalidAttempt && text.length > 0)
            root.invalidAttempt = false;
    }

    onVisibleChanged: {
        console.log("[PasswordInput] visible changed:", visible, "activeFocus:", activeFocus);
        if (visible) {
            clear();
            root.invalidAttempt = false;
            forceActiveFocus();
            updateTextContrast();
        }
    }

    onBusyChanged: {
        console.log("[PasswordInput] busy changed:", busy, "visible:", visible, "activeFocus:", activeFocus);
        if (!busy && visible)
            forceActiveFocus();
    }

    onActiveFocusChanged: {
        console.log("[PasswordInput] activeFocus changed:", activeFocus);
    }

    onWallpaperSourceChanged: {
        console.log("[PasswordInput] wallpaperSource changed:", wallpaperSource);
        updateTextContrast();
    }

    Component.onCompleted: {
        console.log("[PasswordInput] Component completed, forcing focus");
        forceActiveFocus();
        updateTextContrast();
    }

    SequentialAnimation {
        id: shakeAnim
        NumberAnimation {
            target: root
            property: "anchors.horizontalCenterOffset"
            to: -8
            duration: 45
            easing.type: Easing.InOutQuad
        }
        NumberAnimation {
            target: root
            property: "anchors.horizontalCenterOffset"
            to: 8
            duration: 45
            easing.type: Easing.InOutQuad
        }
        NumberAnimation {
            target: root
            property: "anchors.horizontalCenterOffset"
            to: -5
            duration: 45
            easing.type: Easing.InOutQuad
        }
        NumberAnimation {
            target: root
            property: "anchors.horizontalCenterOffset"
            to: 5
            duration: 45
            easing.type: Easing.InOutQuad
        }
        NumberAnimation {
            target: root
            property: "anchors.horizontalCenterOffset"
            to: 0
            duration: 45
            easing.type: Easing.InOutQuad
        }
    }

    Canvas {
        id: sampleCanvas
        width: 64
        height: 64
        visible: false

        onImageLoaded: {
            console.log("[PasswordInput] Canvas image loaded:", root.wallpaperSource);
            requestPaint();
        }

        onPaint: {
            if (!isImageLoaded(root.wallpaperSource)) {
                console.warn("[PasswordInput] Canvas onPaint skipped: image not loaded yet");
                return;
            }

            const ctx = getContext("2d");
            if (!ctx) {
                console.warn("[PasswordInput] Canvas onPaint failed: 2D context is null");
                return;
            }

            ctx.clearRect(0, 0, width, height);
            ctx.drawImage(root.wallpaperSource, 0, 0, width, height);

            const sx = Math.max(0, Math.min(width - 1, 20));
            const sy = Math.max(0, Math.min(height - 1, 50));
            const sw = Math.max(1, Math.min(width - sx, 24));
            const sh = Math.max(1, Math.min(height - sy, 10));

            const imgData = ctx.getImageData(sx, sy, sw, sh);
            if (!imgData || !imgData.data) {
                console.warn("[PasswordInput] Canvas getImageData returned null");
                return;
            }

            const luminance = root.computeLuminance(imgData.data);
            root.useDarkText = luminance > 0.40;
            console.log("[PasswordInput] Contrast decision -> useDarkText:", root.useDarkText, "(threshold: 0.40)");
        }
    }

    placeholderText: "Enter Password"
    echoMode: TextInput.Password
    readOnly: root.busy
    focus: true

    horizontalAlignment: TextInput.AlignHCenter
    verticalAlignment: TextInput.AlignVCenter

    color: root.useDarkText ? "#2C2C2E" : "#FFFFFF"
    placeholderTextColor: root.useDarkText ? "#662C2C2E" : "#B3FFFFFF"
    font.pixelSize: 13

    background: Item {
        id: bg
        implicitWidth: 210
        implicitHeight: 34

        CielSquircle {
            id: squircleMask
            anchors.fill: parent
            radius: height / 2
            color: "white"
            visible: false
            layer.enabled: true
        }

        ShaderEffectSource {
            id: micaSample
            anchors.fill: parent
            visible: false
            sourceItem: root.micaSource
            sourceRect: root.micaSource ? bg.mapToItem(root.micaSource, 0, 0, bg.width, bg.height) : Qt.rect(0, 0, 0, 0)
        }

        MultiEffect {
            id: micaBlur
            anchors.fill: parent
            visible: root.micaSource !== null
            source: micaSample
            autoPaddingEnabled: false
            maskEnabled: true
            maskSource: squircleMask
            maskThresholdMin: 0.75
            maskSpreadAtMin: 0.0
        }

        CielSquircle {
            anchors.fill: parent
            radius: height / 2
            color: root.micaSource === null ? Theme.background : "transparent"
            borderColor: root.invalidAttempt ? "#FF5555" : (root.activeFocus ? (root.useDarkText ? "#88FFFFFF" : "#552C2C2E") : (root.useDarkText ? "#55FFFFFF" : "#332C2C2E"))
            borderWidth: root.invalidAttempt ? 1.5 : 1
        }
    }

    onAccepted: {
        console.log("[PasswordInput] Enter pressed -> busy:", root.busy, "text length:", text.length);
        if (root.busy) {
            console.warn("[PasswordInput] Ignored submit: currently busy");
            return;
        }

        if (!root.validatePassword(text)) {
            root.triggerInvalidFeedback();
            return;
        }

        const pwd = text;
        clear();
        console.log("[PasswordInput] Emitting authenticateRequested (length:", pwd.length + ")");
        root.authenticateRequested(pwd);
    }
}
