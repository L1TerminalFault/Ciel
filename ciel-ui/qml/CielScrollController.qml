import QtQuick
import Ciel.Ui

Item {
    id: controller

    property var target: {
        if (parent && parent.contentY !== undefined)
            return parent;
        if (parent && parent.children) {
            for (var i = 0; i < parent.children.length; ++i) {
                if (parent.children[i].contentY !== undefined)
                    return parent.children[i];
            }
        }
        return null;
    }
    anchors.fill: parent

    property var orientation: undefined
    property real wheelStepSize: 90.0

    property real overscrollY: 0.0
    property real overscrollX: 0.0
    property bool isTrackingOverscroll: false

    property var touchSamples: []
    property real lastSampleTime: 0

    property real lastFlickVelocityY: 0
    property real lastFlickVelocityX: 0

    Translate {
        id: overscrollTranslate
        x: -controller.overscrollX
        y: -controller.overscrollY
    }

    Component.onCompleted: {
        if (target) {
            target.boundsBehavior = Flickable.StopAtBounds;
            target.flickDeceleration = 1400;
            target.maximumFlickVelocity = 6500;

            if (target.contentItem)
                target.contentItem.transform = [overscrollTranslate];
        }
    }

    Behavior on overscrollY {
        enabled: !controller.isTrackingOverscroll
        CielSpring {
            damping: 0.58
            spring: 5.0
            mass: 1.0
            epsilon: 0.05
        }
    }

    Behavior on overscrollX {
        enabled: !controller.isTrackingOverscroll
        CielSpring {
            damping: 0.58
            spring: 5.0
            mass: 1.0
            epsilon: 0.05
        }
    }

    Connections {
        target: controller.target

        function onDragStarted() {
            controller.isTrackingOverscroll = false;
            controller.overscrollY = 0.0;
            controller.overscrollX = 0.0;
        }

        function onFlickStarted() {
            controller.isTrackingOverscroll = false;
            controller.overscrollY = 0.0;
            controller.overscrollX = 0.0;
            controller.lastFlickVelocityY = controller.target.verticalVelocity;
            controller.lastFlickVelocityX = controller.target.horizontalVelocity;
        }

        function onContentYChanged() {
            if (!controller.target.flicking || controller.orientation === Qt.Horizontal)
                return;
            const maxScrollY = Math.max(0, controller.target.contentHeight - controller.target.height);

            if (controller.target.contentY <= 0 && controller.lastFlickVelocityY > 220) {
                const impact = Math.min(110.0, (controller.lastFlickVelocityY / 6500.0) * 110.0);
                controller.isTrackingOverscroll = false;
                controller.overscrollY = -impact;
                controller.lastFlickVelocityY = 0;
                Qt.callLater(() => controller.overscrollY = 0.0);
            } else if (controller.target.contentY >= maxScrollY && controller.lastFlickVelocityY < -220) {
                const impact = Math.min(110.0, (Math.abs(controller.lastFlickVelocityY) / 6500.0) * 110.0);
                controller.isTrackingOverscroll = false;
                controller.overscrollY = impact;
                controller.lastFlickVelocityY = 0;
                Qt.callLater(() => controller.overscrollY = 0.0);
            }
        }

        function onContentXChanged() {
            if (!controller.target.flicking || controller.orientation === Qt.Vertical)
                return;
            const maxScrollX = Math.max(0, controller.target.contentWidth - controller.target.width);

            if (maxScrollX <= 0)
                return;
            if (controller.target.contentX <= 0 && controller.lastFlickVelocityX > 220) {
                const impact = Math.min(110.0, (controller.lastFlickVelocityX / 6500.0) * 110.0);
                controller.isTrackingOverscroll = false;
                controller.overscrollX = -impact;
                controller.lastFlickVelocityX = 0;
                Qt.callLater(() => controller.overscrollX = 0.0);
            } else if (controller.target.contentX >= maxScrollX && controller.lastFlickVelocityX < -220) {
                const impact = Math.min(110.0, (Math.abs(controller.lastFlickVelocityX) / 6500.0) * 110.0);
                controller.isTrackingOverscroll = false;
                controller.overscrollX = impact;
                controller.lastFlickVelocityX = 0;
                Qt.callLater(() => controller.overscrollX = 0.0);
            }
        }
    }

    // --- NEW WHEEL SCROLLING LOGIC ---
    // Instead of SmoothedAnimation, we directly set contentY/contentX natively
    // This gives it the exact same native momentum feel as a trackpad flick.
    function applyWheelY(step) {
        if (!controller.target)
            return;
        const maxScrollY = Math.max(0, controller.target.contentHeight - controller.target.height);
        let nextY = controller.target.contentY - step;

        // Clamp bounds
        nextY = Math.max(0, Math.min(maxScrollY, nextY));

        // Cancel any active native flick when the wheel is used
        if (controller.target.flicking) {
            controller.target.cancelFlick();
        }

        controller.target.contentY = nextY;
        controller.isTrackingOverscroll = false;
        controller.overscrollY = 0.0;
    }

    function applyWheelX(step) {
        if (!controller.target)
            return;
        const maxScrollX = Math.max(0, controller.target.contentWidth - controller.target.width);
        if (maxScrollX <= 0 && controller.orientation !== Qt.Horizontal)
            return;

        let nextX = controller.target.contentX - step;
        nextX = Math.max(0, Math.min(maxScrollX, nextX));

        if (controller.target.flicking) {
            controller.target.cancelFlick();
        }

        controller.target.contentX = nextX;
        controller.isTrackingOverscroll = false;
        controller.overscrollX = 0.0;
    }

    WheelHandler {
        id: wheelHandler
        target: null
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        blocking: false

        onWheel: event => {
            if (!controller.target)
                return;
            const devType = event.device ? event.device.type : "unknown";

            const px = event.pixelDelta;
            const ang = event.angleDelta;

            const maxScrollY = Math.max(0, controller.target.contentHeight - controller.target.height);
            const maxScrollX = Math.max(0, controller.target.contentWidth - controller.target.width);

            const hasPixelDelta = px.x !== 0 || px.y !== 0;
            const isTouchpad = devType === PointerDevice.TouchPad || hasPixelDelta || (ang.x === 0 && ang.y === 0);

            if (isTouchpad) {
                // Touchpad logic remains the same (it already feels nice)
                const now = Date.now();

                if (px.x !== 0 || px.y !== 0) {
                    if (now - controller.lastSampleTime > 90) {
                        controller.touchSamples = [];
                    }
                    if (controller.target.flicking) {
                        controller.target.cancelFlick();
                    }
                }

                controller.lastSampleTime = now;

                if (px.x === 0 && px.y === 0) {
                    const cutoff = now - 75;
                    const recent = controller.touchSamples.filter(s => s.t >= cutoff);

                    controller.touchSamples = [];
                    controller.isTrackingOverscroll = false;
                    controller.overscrollY = 0.0;
                    controller.overscrollX = 0.0;

                    if (recent.length >= 1) {
                        const lastSample = recent[recent.length - 1];
                        const targetSignY = Math.sign(lastSample.dy);
                        const targetSignX = Math.sign(lastSample.dx);

                        let totalDx = 0;
                        let totalDy = 0;
                        let earliestTime = lastSample.t;

                        for (let i = recent.length - 1; i >= 0; --i) {
                            const s = recent[i];
                            if (targetSignY !== 0 && s.dy !== 0 && Math.sign(s.dy) !== targetSignY)
                                break;
                            totalDy += s.dy;
                            totalDx += s.dx;
                            earliestTime = s.t;
                        }

                        const dt = Math.max(0.016, (now - earliestTime) / 1000.0);
                        const gestureVx = controller.orientation !== Qt.Vertical && maxScrollX > 0 ? (totalDx / dt) * 0.85 : 0;
                        const gestureVy = controller.orientation !== Qt.Horizontal ? (totalDy / dt) * 0.85 : 0;
                        const vx = Math.max(-6500, Math.min(6500, controller.lastFlickVelocityX + gestureVx));
                        const vy = Math.max(-6500, Math.min(6500, controller.lastFlickVelocityY + gestureVy));

                        if (Math.abs(vy) > 40 || Math.abs(vx) > 40) {
                            controller.target.cancelFlick();
                            controller.target.flick(vx, vy);
                        }

                        controller.lastFlickVelocityX = 0;
                        controller.lastFlickVelocityY = 0;
                    }

                    event.accepted = false;
                    return;
                }

                controller.touchSamples.push({
                    dx: px.x,
                    dy: px.y,
                    t: now
                });
                if (controller.touchSamples.length > 14)
                    controller.touchSamples.shift();

                if (controller.orientation !== Qt.Horizontal && px.y !== 0) {
                    if (controller.target.contentY <= 0) {
                        if (px.y > 0 || controller.isTrackingOverscroll) {
                            controller.isTrackingOverscroll = true;
                            const resistance = Math.max(0.12, 1.0 - Math.abs(controller.overscrollY) / 160.0);
                            const nextOverscrollY = controller.overscrollY - px.y * resistance * 0.7;
                            if (nextOverscrollY > 0) {
                                controller.overscrollY = 0.0;
                                controller.isTrackingOverscroll = false;
                            } else {
                                controller.overscrollY = Math.max(-120.0, nextOverscrollY);
                            }
                        }
                    } else if (controller.target.contentY >= maxScrollY) {
                        if (px.y < 0 || controller.isTrackingOverscroll) {
                            controller.isTrackingOverscroll = true;
                            const resistance = Math.max(0.12, 1.0 - Math.abs(controller.overscrollY) / 160.0);
                            const nextOverscrollY = controller.overscrollY - px.y * resistance * 0.7;
                            if (nextOverscrollY < 0) {
                                controller.overscrollY = 0.0;
                                controller.isTrackingOverscroll = false;
                            } else {
                                controller.overscrollY = Math.min(120.0, nextOverscrollY);
                            }
                        }
                    } else if (controller.isTrackingOverscroll) {
                        controller.isTrackingOverscroll = false;
                        controller.overscrollY = 0.0;
                    }
                }

                if (controller.orientation !== Qt.Vertical && maxScrollX > 0 && px.x !== 0) {
                    if (controller.target.contentX <= 0) {
                        if (px.x > 0 || controller.isTrackingOverscroll) {
                            controller.isTrackingOverscroll = true;
                            const resistance = Math.max(0.12, 1.0 - Math.abs(controller.overscrollX) / 160.0);
                            const nextOverscrollX = controller.overscrollX - px.x * resistance * 0.7;
                            if (nextOverscrollX > 0) {
                                controller.overscrollX = 0.0;
                                controller.isTrackingOverscroll = false;
                            } else {
                                controller.overscrollX = Math.max(-120.0, nextOverscrollX);
                            }
                        }
                    } else if (controller.target.contentX >= maxScrollX) {
                        if (px.x < 0 || controller.isTrackingOverscroll) {
                            controller.isTrackingOverscroll = true;
                            const resistance = Math.max(0.12, 1.0 - Math.abs(controller.overscrollX) / 160.0);
                            const nextOverscrollX = controller.overscrollX - px.x * resistance * 0.7;
                            if (nextOverscrollX < 0) {
                                controller.overscrollX = 0.0;
                                controller.isTrackingOverscroll = false;
                            } else {
                                controller.overscrollX = Math.min(120.0, nextOverscrollX);
                            }
                        }
                    } else if (controller.isTrackingOverscroll && (controller.orientation === Qt.Horizontal || maxScrollY <= 0)) {
                        controller.isTrackingOverscroll = false;
                        controller.overscrollX = 0.0;
                    }
                } else if (controller.orientation === Qt.Vertical) {
                    controller.overscrollX = 0.0;
                }

                event.accepted = false;
                return;
            }

            // Mouse Wheel (Discrete Scroll)
            event.accepted = true;

            const isHorizontalOnly = controller.target.contentWidth > controller.target.width && controller.target.contentHeight <= controller.target.height;
            const isHorizontal = controller.orientation === Qt.Horizontal || (controller.orientation !== Qt.Vertical && isHorizontalOnly);
            const rawDelta = ang.y !== 0 ? ang.y : ang.x;
            const step = (rawDelta / 120.0) * controller.wheelStepSize;

            if (isHorizontal && (maxScrollX > 0 || controller.orientation === Qt.Horizontal)) {
                controller.applyWheelX(step);
            } else if (controller.orientation !== Qt.Horizontal) {
                controller.applyWheelY(step);
            }
        }
    }
}
