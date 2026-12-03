import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtWebEngine
import QtQuick.Dialogs
import QtWebChannel
import QtCore
import QtQuick.Effects
import Ciel.Ui
import Ciel.Browser 1.0

import "../tabs"
import "../startpage"
import "../history"
import "../bookmark"

ApplicationWindow {
    id: window
    width: 1040
    height: 680
    minimumWidth: 640
    minimumHeight: 460
    visible: true

    property var windowManager: null
    property bool isPrivate: false
    property bool isPrimary: false
    property string initialUrl: ""
    property bool allowClose: false
    property bool profileReady: false
    property alias appSettings: browserSettings

    function openNewTab(url) {
        var model = workspaceModel.tabModel(workspaceModel.currentWorkspaceId);
        if (!model)
            return;
        if (!url) {
            var home = (browserSettings.homepage || "").trim();
            if (home === "")
                model.addTab();
            else
                model.addTab(browserSettings.resolveInput(home, function (text) {
                    return browserConfig.resolveQueryOrUrl(text);
                }));
        } else {
            model.addTab(browserConfig.resolveQueryOrUrl(url));
        }
    }

    function openSettings() {
        var model = workspaceModel.tabModel(workspaceModel.currentWorkspaceId);
        if (model)
            model.addTab("ciel://settings");
    }

    function applyProfileSettings() {
        var p = currentWebProfile;
        if (!p)
            return;
        if (!browserSettings.stockUserAgent && p.httpUserAgent)
            browserSettings.stockUserAgent = p.httpUserAgent;
        var ua = browserSettings.uaFor(browserSettings.userAgentPreset);
        if (ua)
            p.httpUserAgent = ua;
        p.spellCheckEnabled = browserSettings.spellCheckEnabled;
    }

    title: isPrivate ? "Browser — Private" : "Browser"

    color: Theme.background
    property int railOrientation: Qt.Vertical

    readonly property var currentWebProfile: !windowManager ? null : (isPrivate ? windowManager.privateProfile() : windowManager.profileFor(ProfileManager.activeProfileId))

    property var pendingDownload: null

    function startDownload(downloadUrl, fileName, mimeType) {
        if (browserConfig.folderForUrl(downloadUrl) === "") {
            if (browserSettings.askDownloadFolder) {
                pendingDownload = { url: downloadUrl, name: fileName, mime: mimeType };
                downloadFolderDialog.title = "Save downloads from " + browserConfig.hostOf(downloadUrl) + " to…";
                downloadFolderDialog.currentFolder = StandardPaths.writableLocation(StandardPaths.DownloadLocation);
                downloadFolderDialog.open();
                return;
            }
            var def = browserSettings.defaultDownloadFolder;
            if (def !== "") {
                browserConfig.startDownloadToFolder(downloadUrl, fileName, def, false);
                tabRail.downloadsPopup.open();
                return;
            }
        }
        browserConfig.startDownload(downloadUrl, fileName, mimeType);
        tabRail.downloadsPopup.open();
    }

    readonly property var pageScripts: [{
        name: "ciel-passwords",
        sourceCode: PasswordManager.injectedScript(),
        injectionPoint: WebEngineScript.DocumentReady,
        worldId: WebEngineScript.ApplicationWorld,
        runsOnSubFrames: false
    }]

    property string dismissedStoreId: ""
    property string storeStatus: ""        // "", "Installed", or an error

    onStoreExtensionIdChanged: storeStatus = ""

    readonly property string storeExtensionId: {
        var v = webContainer.currentActiveView
        var u = (v && v.url) ? v.url.toString() : ""
        if (!/^https:\/\/(chromewebstore\.google\.com|chrome\.google\.com\/webstore)\//.test(u))
            return ""
        return ExtensionManager.storeIdFromUrl(u)
    }

    property int extRevision: 0

    Connections {
        target: ExtensionManager
        function onExtensionsChanged() { window.extRevision++ }
        function onInstallSucceeded() { window.storeStatus = "Installed" }
        function onInstallFailed(message) { window.storeStatus = message }
    }

    readonly property bool storeAlreadyInstalled: {
        window.extRevision
        return ExtensionManager.isStoreInstalled(storeExtensionId)
    }

    // Stays up while installing and while the "Installed" / error message is showing.
    readonly property bool storeBannerVisible:
        !isPrivate && storeExtensionId !== "" && storeExtensionId !== dismissedStoreId
        && (!storeAlreadyInstalled || ExtensionManager.busy || storeStatus !== "")

    function openFind() {
        var v = webContainer.currentActiveView;
        if (!v || !v.visible)
            return;
        locationPopup.dismiss();
        findBar.open(v);
    }

    function openLocation(mode) {
        if (!mode) {
            var v = webContainer.currentActiveView;
            if (!v)
                return;
            if (findBar.isOpen)
                findBar.close();
            locationPopup.open(v);
        } else {
            locationPopup.newTab = true;
            locationPopup.open();
        }
    }

    function restoreClosedTab() {
        var model = workspaceModel.tabModel(workspaceModel.currentWorkspaceId);
        if (model)
            model.restoreClosedTab();
    }
    function permissionInfo(feature) {
        switch (feature) {
        case WebEngineView.MediaAudioCapture:
            return {
                keys: ["microphone"],
                name: "Microphone",
                icon: "microphone",
                persist: true
            };
        case WebEngineView.MediaVideoCapture:
            return {
                keys: ["camera"],
                name: "Camera",
                icon: "camera",
                persist: true
            };
        case WebEngineView.MediaAudioVideoCapture:
            return {
                keys: ["microphone", "camera"],
                name: "Camera and Microphone",
                icon: "camera",
                persist: true
            };
        case WebEngineView.DesktopVideoCapture:
        case WebEngineView.DesktopAudioVideoCapture:
            return {
                keys: [],
                name: "Screen Sharing",
                icon: "monitor",
                persist: false
            };
        case WebEngineView.Geolocation:
            return {
                keys: ["location"],
                name: "Location",
                icon: "map-pin",
                persist: true
            };
        case WebEngineView.Notifications:
            return {
                keys: ["notifications"],
                name: "Notifications",
                icon: "bell",
                persist: true
            };
        }
        return null;
    }

    property var sessionDecisions: ({})

    function storedDecision(origin, keys) {
        if (origin === "" || keys.length === 0)
            return "";
        var allGranted = true;
        for (var i = 0; i < keys.length; ++i) {
            var s = isPrivate ? (sessionDecisions[origin + "|" + keys[i]] || "") : SitePermissionManager.permissionState(origin, keys[i]);
            if (s === "denied")
                return "denied";
            if (s !== "granted")
                allGranted = false;
        }
        return allGranted ? "granted" : "";
    }

    function rememberDecision(origin, keys, granted) {
        var s = granted ? "granted" : "denied";
        for (var i = 0; i < keys.length; ++i) {
            if (isPrivate)
                sessionDecisions[origin + "|" + keys[i]] = s;
            else
                SitePermissionManager.setPermission(origin, keys[i], s);
        }
    }

    function localPathFromUrl(u) {
        var s = u.toString();
        s = s.replace(/^file:\/\/\/([A-Za-z]:)/, "$1");
        s = s.replace(/^file:\/\//, "");
        return decodeURIComponent(s);
    }

    function printCurrentPage() {
        var v = webContainer.currentActiveView;
        if (!v || !v.visible)
            return;
        var name = (v.title || "page").replace(/[\\\/:*?"<>|]+/g, "_").trim();
        if (name === "")
            name = "page";

        printDialog.printView = v;

        printDialog.currentFile = StandardPaths.writableLocation(StandardPaths.DocumentsLocation) + "/" + name + ".pdf";
        printDialog.open();
    }

    function savePageCurrent() {
        var v = webContainer.currentActiveView;
        if (!v || !v.visible)
            return;
        var name = (v.title || "page").replace(/[\\\/:*?"<>|]+/g, "_").trim();
        if (name === "")
            name = "page";

        saveDialog.saveView = v;
        saveDialog.currentFile = StandardPaths.writableLocation(StandardPaths.DocumentsLocation) + "/" + name + ".html";
        saveDialog.open();
    }

    readonly property var translateLanguages: [
        {
            name: "English",
            code: "en"
        },
        {
            name: "Spanish",
            code: "es"
        },
        {
            name: "French",
            code: "fr"
        },
        {
            name: "German",
            code: "de"
        },
        {
            name: "Italian",
            code: "it"
        },
        {
            name: "Portuguese",
            code: "pt"
        },
        {
            name: "Russian",
            code: "ru"
        },
        {
            name: "Arabic",
            code: "ar"
        },
        {
            name: "Chinese (Simplified)",
            code: "zh-CN"
        },
        {
            name: "Japanese",
            code: "ja"
        },
        {
            name: "Korean",
            code: "ko"
        },
        {
            name: "Hindi",
            code: "hi"
        },
        {
            name: "Turkish",
            code: "tr"
        }
    ]

    function translateUrl(urlStr, lang) {
        var m = urlStr.match(/^https?:\/\/([^\/?#:]+)(\/[^?#]*)?(\?[^#]*)?(#.*)?$/);
        if (!m) {
            return "https://translate.google.com/translate?sl=auto&tl=" + lang + "&u=" + encodeURIComponent(urlStr);
        }
        var host = m[1].replace(/-/g, "--").replace(/\./g, "-");
        var path = m[2] || "/";
        var query = m[3] ? m[3] + "&" : "?";
        return "https://" + host + ".translate.goog" + path + query + "_x_tr_sl=auto&_x_tr_tl=" + lang + "&_x_tr_hl=" + lang + "&_x_tr_pto=wapp" + (m[4] || "");
    }

    function originalUrl(urlStr) {
        var m = urlStr.match(/^https?:\/\/([^\/?#]+)\.translate\.goog(\/[^?#]*)?(\?[^#]*)?(#.*)?$/);
        if (!m)
            return urlStr;
        var host = m[1].replace(/--/g, "\u0000").replace(/-/g, ".").replace(/\u0000/g, "-");
        var params = m[3] ? m[3].slice(1).split("&").filter(function (p) {
            return p !== "" && p.indexOf("_x_tr_") !== 0;
        }) : [];
        return "https://" + host + (m[2] || "/") + (params.length ? "?" + params.join("&") : "") + (m[4] || "");
    }

    function openTranslate() {
        var v = webContainer.currentActiveView;
        if (!v || !v.visible)
            return;
        var u = v.url.toString();
        if (!/^https?:/.test(u))
            return;
        var sys = Qt.locale().name.split("_")[0];
        var idx = 0;
        for (var i = 0; i < translateLanguages.length; ++i) {
            if (translateLanguages[i].code.split("-")[0] === sys) {
                idx = i;
                break;
            }
        }
        translateSelect.currentIndex = idx;
        translatePopup.targetView = v;
        translatePopup.targetUrl = originalUrl(u);
        translatePopup.open();
    }

    Behavior on color {
        enabled: Theme.transitionMs > 0
        ColorAnimation {
            duration: Theme.transitionMs
            easing.type: Easing.OutCubic
        }
    }

    BrowserConfig {
        id: browserConfig
    }

    BrowserSettings {
        id: browserSettings
    }

    WorkspaceModel {
        id: workspaceModel
        ephemeral: !window.isPrimary
        incognito: window.isPrivate
        startUrl: window.initialUrl
    }

    function openHistoryTab() {
        var model = workspaceModel.tabModel(workspaceModel.currentWorkspaceId);
        if (model)
            model.addTab("ciel://history");
    }

    function openBookmarksTab() {
        var model = workspaceModel.tabModel(workspaceModel.currentWorkspaceId);
        if (model)
            model.addTab("ciel://bookmarks");
    }

    TabBar {
        id: tabRail
        workspaceModel: workspaceModel
        getWorkspaceViews: idx => webContainer.getWorkspaceViews(idx)
        config: browserConfig
        browserSettings: browserSettings
        activeView: webContainer.currentActiveView
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.right: window.railOrientation === Qt.Horizontal ? parent.right : undefined
        anchors.bottom: window.railOrientation === Qt.Vertical ? parent.bottom : undefined
        z: 10
        isPrivate: window.isPrivate
	webProfile: window.currentWebProfile
        onHistoryRequested: openHistoryTab()
        onProfilesRequested: {
            var model = workspaceModel.tabModel(workspaceModel.currentWorkspaceId);
            if (model)
                model.addTab("ciel://profiles");
        }
        onNewTabRequested: window.openLocation("new")
        onBookmarksRequested: openBookmarksTab()
        onPasswordsRequested: {
            var model = workspaceModel.tabModel(workspaceModel.currentWorkspaceId);
            if (model)
                model.addTab("ciel://passwords");
        }
        onRestoreTabRequested: window.restoreClosedTab()
        onPrintRequested: window.printCurrentPage()
        onSavePageRequested: window.savePageCurrent()
        onTranslateRequested: window.openTranslate()
        onFindInPageRequested: window.openFind()
        onSettingsRequested: window.openSettings()
        onNewWindowRequested: window.windowManager.openWindow({})
        onNewPrivateWindowRequested: window.windowManager.openWindow({
            privateMode: true
        })
        onExtensionsRequested: {
            var model = workspaceModel.tabModel(workspaceModel.currentWorkspaceId);
            if (model)
                model.addTab("ciel://extensions");
        }
        onSitePermissionsRequested: {
            var model = workspaceModel.tabModel(workspaceModel.currentWorkspaceId);
            if (model)
                model.addTab("ciel://permissions");
        }
    }

    Rectangle {
        id: railDivider
        color: Theme.border
        z: 9
        anchors.left: window.railOrientation === Qt.Vertical ? tabRail.right : parent.left
        anchors.right: window.railOrientation === Qt.Vertical ? undefined : parent.right
        anchors.top: window.railOrientation === Qt.Vertical ? parent.top : tabRail.bottom
        anchors.bottom: window.railOrientation === Qt.Vertical ? parent.bottom : undefined
        width: window.railOrientation === Qt.Vertical ? 1 : parent.width
        height: window.railOrientation === Qt.Vertical ? parent.height : 1
    }

    Item {
        id: webContainer
        anchors.left: window.railOrientation === Qt.Vertical ? railDivider.right : parent.left
        anchors.right: parent.right
        anchors.top: window.railOrientation === Qt.Vertical ? parent.top : railDivider.bottom
        anchors.bottom: parent.bottom
        clip: true

        property real animatedWorkspaceIndex: workspaceModel.currentIndex
        Behavior on animatedWorkspaceIndex {
            CielSpring {
                damping: 0.44
                spring: 3.8
                mass: 1.0
                epsilon: 0.001
            }
        }

        function getWorkspaceViews(idx) {
            var item = workspaceRepeater.itemAt(idx);
            return item ? item.viewRepeater : null;
        }

        property var currentActiveView: null
        readonly property var activeTabModel: workspaceModel.tabModel(workspaceModel.currentWorkspaceId)

        property real animatedBackProgress: navFilter.backProgress
        property real animatedForwardProgress: navFilter.forwardProgress

        Behavior on animatedBackProgress {
            enabled: !navFilter.active
            CielSpring {
                damping: 0.32
                spring: 5.2
                mass: 1.0
                epsilon: 0.001
            }
        }
        Behavior on animatedForwardProgress {
            enabled: !navFilter.active
            CielSpring {
                damping: 0.32
                spring: 5.2
                mass: 1.0
                epsilon: 0.001
            }
        }

        SwipeGestureFilter {
            id: navFilter
            anchors.fill: parent
            canGoBack: webContainer.currentActiveView ? webContainer.currentActiveView.canGoBack : false
            canGoForward: webContainer.currentActiveView ? webContainer.currentActiveView.canGoForward : false
            threshold: 90.0
            onBackTriggered: {
                if (webContainer.currentActiveView && webContainer.currentActiveView.canGoBack)
                    webContainer.currentActiveView.goBack();
            }
            onForwardTriggered: {
                if (webContainer.currentActiveView && webContainer.currentActiveView.canGoForward)
                    webContainer.currentActiveView.goForward();
            }
        }

	CielToast { id: toast }

        Repeater {
            id: workspaceRepeater
            model: workspaceModel
            Item {
                id: workspaceContainer
                width: parent.width
                height: parent.height
                readonly property int wsIndex: index
                readonly property var wsTabModel: workspaceModel.tabModel(model.id)
                readonly property real diff: wsIndex - webContainer.animatedWorkspaceIndex
                visible: Math.abs(diff) < 1.05
                enabled: Math.abs(diff) < 0.1
                z: (workspaceModel.currentIndex === wsIndex) ? 10 : 1

                transform: [
                    Translate {
                        x: Math.round(workspaceContainer.diff * workspaceContainer.width)
                    },
                    Scale {
                        origin.x: workspaceContainer.width / 2
                        origin.y: workspaceContainer.height / 2
                        xScale: 1.0 - (Math.min(1.0, Math.abs(workspaceContainer.diff)) * 0.08)
                        yScale: 1.0 - (Math.min(1.0, Math.abs(workspaceContainer.diff)) * 0.08)
                    }
                ]
                opacity: Math.max(0.0, 1.0 - (Math.abs(diff) * 1.25))

                property alias tabModel: workspaceContainer.wsTabModel
                property alias viewRepeater: tabViewRepeater

                Repeater {
                    id: tabViewRepeater
                    model: workspaceContainer.wsTabModel

                    Item {
                        id: pageContainer
                        anchors.fill: parent

                        readonly property bool isCurrentPage: (workspaceModel.currentIndex === wsIndex) && (workspaceContainer.wsTabModel && workspaceContainer.wsTabModel.currentIndex === index)

                        visible: isCurrentPage

                        property alias engine: webEngineLoader.item

                        readonly property string urlStr: model.url ? model.url.toString() : ""

                        readonly property bool isBlank: urlStr === "about:blank" || urlStr === ""

                        readonly property bool isHistory: urlStr === "ciel://history" || urlStr === "about:history"
                        readonly property bool isPasswordsPage: urlStr === "ciel://passwords"

                        readonly property bool isProfilePage: urlStr === "ciel://profiles"
                        readonly property bool isBookmarksPage: urlStr === "ciel://bookmarks"
                        readonly property bool isSettingsPage: urlStr === "ciel://settings"
                        readonly property bool isExtensionsPage: urlStr === "ciel://extensions"
                        readonly property bool isPermissionsPage: urlStr === "ciel://permissions"

                        readonly property bool isInternalPage: isHistory || isProfilePage || isBookmarksPage || isPasswordsPage || isExtensionsPage || isPermissionsPage

                        onUrlStrChanged: {
                            if (isSettingsPage && workspaceContainer.wsTabModel)
                                workspaceContainer.wsTabModel.updateTitle(index, "Settings");
                        }

			onIsCurrentPageChanged: {
			    if (isCurrentPage) {
				everActivated = true;
				if (webEngineLoader.item)
				    webContainer.currentActiveView = webEngineLoader.item;
			    }
			}

			Component.onCompleted: {
			    if (isCurrentPage)
			        everActivated = true;
			}

			// Becomes true the first time this tab is shown, and stays true so the engine isn't destroyed
			// (and the page reload) when switchec away.
			property bool everActivated: isCurrentPage

                        Loader {
                            id: webEngineLoader

                            anchors.fill: parent
                            active: pageContainer.everActivated
                            asynchronous: true
                            sourceComponent: webEngineComponent

                            onLoaded: {
                                if (!item)
                                    return;

				ExtensionManager.loadEnabled()

                                if (!pageContainer.isInternalPage) {
                                    item.url = pageContainer.urlStr;
                                }

                                if (pageContainer.isCurrentPage) {
                                    webContainer.currentActiveView = item;
                                }
                            }
                        }

                        Component {
                            id: webEngineComponent

                            WebEngineView {
                                id: engineView

                                anchors.fill: parent

                                backgroundColor: Theme.background

                                layer.enabled: true
                                layer.live: true

                                visible: !pageContainer.isBlank && !pageContainer.isInternalPage

                                profile: window.currentWebProfile

                                settings.javascriptEnabled: browserSettings.javascriptEnabled
                                settings.autoLoadImages: browserSettings.autoLoadImages
                                settings.localStorageEnabled: browserSettings.localStorageEnabled
                                settings.javascriptCanOpenWindows: browserSettings.javascriptCanOpenWindows
                                settings.hyperlinkAuditingEnabled: browserSettings.hyperlinkAuditingEnabled
                                settings.pdfViewerEnabled: browserSettings.pdfViewerEnabled
                                settings.scrollAnimatorEnabled: browserSettings.smoothScrolling
                                settings.javascriptCanAccessClipboard: true
                                settings.javascriptCanPaste: false

                                Component.onCompleted: zoomFactor = browserSettings.zoomFactor
                                Connections {
                                    target: browserSettings
                                    function onZoomFactorChanged() {
                                        engineView.zoomFactor = browserSettings.zoomFactor;
                                    }
                                }

                                onFeaturePermissionRequested: (securityOrigin, feature) => {
                                    var info = window.permissionInfo(feature);
                                    if (!info) {
                                        engineView.grantFeaturePermission(securityOrigin, feature, false);
                                        return;
                                    }

                                    var origin = SitePermissionManager.originOf(securityOrigin);
                                    var saved = info.persist ? window.storedDecision(origin, info.keys) : "";
                                    if (saved !== "") {
                                        engineView.grantFeaturePermission(securityOrigin, feature, saved === "granted");
                                        return;
                                    }

                                    permissionDropdown.show(engineView, securityOrigin, feature, info.name, info.icon, origin, info.keys, info.persist);
                                }

                                onTooltipRequested: request => {
                                    request.accepted = true;

                                    if (request.text === "" || request.type === TooltipRequest.Hide) {
                                        customToolTip.close();
                                    } else {
                                        customToolTip.text = request.text;

                                        var mappedPos = engineView.mapToItem(customToolTip.parent, request.x, request.y);
                                        customToolTip.openAt(mappedPos.x, mappedPos.y);
                                    }
                                }

                                CielToolTip {
                                    id: customToolTip
                                }

				onContextMenuRequested: request => {
				    request.accepted = true;
				    webContextMenu.tabModel = workspaceContainer.wsTabModel;
				    webContextMenu.prepareContextMenu(engineView, request);
				    webContextMenu.popup(
					request.position.x,
					request.position.y,
					engineView
				    );
				}

                                onJavaScriptDialogRequested: request => {
                                    request.accepted = true;

                                    jsDialogPopup.dialogRequest = request;
                                    jsDialogPopup.dialogMessage = request.message;
                                    jsDialogPopup.dialogTitle = request.title || "Message";
                                    jsDialogPopup.dialogType = request.type;
                                    jsDialogPopup.dialogDefaultText = request.defaultText;
                                    jsDialogPopup.open();
                                }

                                onNewWindowRequested: request => {
                                    var d = request.destination;
                                    if (d === WebEngineNewWindowRequest.InNewTab || d === WebEngineNewWindowRequest.InNewBackgroundTab) {
                                        if (workspaceContainer.wsTabModel) {
                                            workspaceContainer.wsTabModel.addTab(request.requestedUrl);
                                            request.accepted = true;
                                        }
                                    } else if (d === WebEngineNewWindowRequest.InNewWindow) {
                                        window.windowManager.openWindow({
                                            url: request.requestedUrl,
                                            privateMode: window.isPrivate
                                        });
                                        request.accepted = true;
                                    } else {
                                        var spawnedWindow = browserWindowComponent.createObject(window);

                                        if (spawnedWindow) {
				            let rect = request.requestedGeometry;
					    if (rect) {
					        if (rect.width > 0 && rect.height > 0) {
					            spawnedWindow.width = rect.width;
					            spawnedWindow.height = rect.height;
					        }
					        if (rect.x >= 0 && rect.y >= 0) {
					            spawnedWindow.x = rect.x;
					            spawnedWindow.y = rect.y;
					        }
					    }
                                            spawnedWindow.view.acceptAsNewWindow(request);
                                        }
                                    }
                                }

                                onTitleChanged: {
                                    if (workspaceContainer.wsTabModel && !pageContainer.isInternalPage) {
                                        workspaceContainer.wsTabModel.updateTitle(index, title);
                                    }
                                }

                                onUrlChanged: {
                                    if (workspaceContainer.wsTabModel) {
                                        workspaceContainer.wsTabModel.updateUrl(index, url);
                                    }
                                }

                                onLoadingChanged: loadRequest => {
                                    if (workspaceContainer.wsTabModel) {
                                        workspaceContainer.wsTabModel.updateLoading(index, loading);
                                        workspaceContainer.wsTabModel.updateNavigation(index, canGoBack, canGoForward);
                                    }
                                }

                                onLoadProgressChanged: {
                                    if (workspaceContainer.wsTabModel) {
                                        workspaceContainer.wsTabModel.updateProgress(index, loadProgress);
                                    }
                                }

                                webChannel: WebChannel {
                                    registeredObjects: [passwordBridge]
                                }
                                webChannelWorld: WebEngineScript.ApplicationWorld

                                userScripts.collection: window.pageScripts

                                PasswordBridge {
                                    id: passwordBridge
                                    WebChannel.id: "cielPasswords"
                                    onSaveOffered: (host, username, isUpdate) => {
                                        if (!window.isPrivate)
                                            passwordBar.show(passwordBridge, host, username, isUpdate);
                                    }
                                }
                            }
                        }

                        StartPage {
                            anchors.fill: parent
                            visible: pageContainer.isBlank
                            config: browserConfig
                            activeView: webEngineLoader.item
                        }

                        ProfilePage {
                            anchors.fill: parent
                            visible: pageContainer.isProfilePage
                            config: browserConfig
                            activeView: webEngineLoader.item
                        }

                        HistoryPage {
                            anchors.fill: parent
                            visible: pageContainer.isHistory

                            onOpenTabRequested: targetUrl => {
                                if (workspaceContainer.wsTabModel)
                                    workspaceContainer.wsTabModel.addTab(targetUrl);
                            }
                        }

                        BookmarkPage {
                            anchors.fill: parent
                            visible: pageContainer.isBookmarksPage

                            onOpenTabRequested: targetUrl => {
                                if (workspaceContainer.wsTabModel)
                                    workspaceContainer.wsTabModel.addTab(targetUrl);
                            }
                        }

                        PasswordPage {
                            anchors.fill: parent
                            visible: pageContainer.isPasswordsPage
                        }

                        ExtensionsPage {
                            anchors.fill: parent
                            visible: pageContainer.isExtensionsPage
                            onOpenTabRequested: targetUrl => {
                                if (workspaceContainer.wsTabModel)
                                    workspaceContainer.wsTabModel.addTab(targetUrl)
                            }
                        }

                        SitePermissionsPage {
                            anchors.fill: parent
                            visible: pageContainer.isPermissionsPage
                        }

                        SettingsPage {
                            anchors.fill: parent
                            visible: pageContainer.isSettingsPage
                            settings: browserSettings
                        }

                        Item {
                            id: permissionDropdown
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: visible ? menuCard.implicitHeight : 0
                            visible: isOpen || openProgress > 0.0
                            z: 100

                            property bool isOpen: false

                            property var targetView: null
                            property url currentSecurityOrigin: ""
                            property int currentFeature: -1
                            property string permissionName: ""
                            property string permissionIcon: "info"

                            property real openProgress: isOpen ? 1.0 : 0.0
                            Behavior on openProgress {
                                CielSpring {
                                    damping: 0.32
                                    spring: 5.2
                                    mass: 1.0
                                    epsilon: 0.001
                                }
                            }

                            property string currentOrigin: ""
                            property string currentHost: ""
                            property var currentKeys: []
                            property bool currentPersist: false

                            function show(view, origin, feature, name, icon, normOrigin, keys, persist) {
                                targetView = view;
                                currentSecurityOrigin = origin;
                                currentFeature = feature;
                                permissionName = name;
                                permissionIcon = icon;
                                currentOrigin = normOrigin;
                                currentHost = normOrigin.replace(/^[a-z]+:\/\//, "");
                                currentKeys = keys;
                                currentPersist = persist;
                                isOpen = true;
                            }

                            function decide(granted) {
                                if (targetView && currentFeature !== -1) {
                                    targetView.grantFeaturePermission(currentSecurityOrigin, currentFeature, granted);
                                    if (currentPersist && currentOrigin !== "")
                                        window.rememberDecision(currentOrigin, currentKeys, granted);
                                }
                                hide();
                            }

                            function hide() {
                                isOpen = false;
                                targetView = null;
                                currentSecurityOrigin = "";
                                currentFeature = 0;
                            }

                            Item {
                                id: menuCard
                                anchors.top: parent.top
                                anchors.topMargin: 16
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: Math.min(parent.width - 32, 800)

                                height: menuColumn.implicitHeight + 32

                                scale: 0.94 + (permissionDropdown.openProgress * 0.06)
                                opacity: Math.min(1.0, permissionDropdown.openProgress * 1.8)

                                CielSquircle {
                                    anchors.fill: parent
                                    color: Theme.surface
                                    borderWidth: 1
                                    borderColor: Theme.border
                                }

                                RowLayout {
                                    id: menuColumn
                                    anchors.fill: parent
                                    anchors.margins: 16
                                    spacing: 12

                                    CielIcon {
                                        icon: permissionDropdown.permissionIcon
                                        size: Theme.MEDIUM
                                        Layout.alignment: Qt.AlignVCenter
                                    }

                                    Text {
                                        text: `Allow ${permissionDropdown.currentHost} to use your ${permissionDropdown.permissionName}?`
                                        font.pixelSize: 15
                                        font.weight: Font.Medium
                                        color: Theme.textPrimary
                                        Layout.fillWidth: true
                                        Layout.alignment: Qt.AlignVCenter
                                        wrapMode: Text.Wrap
                                    }

                                    CielButton {
                                        text: "Block"
                                        primary: false
                                        Layout.alignment: Qt.AlignVCenter
                                        onClicked: permissionDropdown.decide(false)
                                    }

                                    CielButton {
                                        text: "Allow"
                                        primary: true
                                        Layout.alignment: Qt.AlignVCenter
                                        onClicked: permissionDropdown.decide(true)
                                    }

                                    CielIconButton {
                                        icon: "x"
                                        size: Theme.MEDIUM
                                        Layout.alignment: Qt.AlignVCenter

                                        onClicked: {
                                            permissionDropdown.hide();
                                        }
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                enabled: permissionDropdown.isOpen
                                onClicked: permissionDropdown.hide()
                            }
                        }

                        Item {
                            id: passwordBar
                            anchors.top: parent.top
                            anchors.topMargin: 16 + (permissionDropdown.isOpen ? 72 : 0)
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: Math.min(parent.width - 32, 800)
                            height: barRow.implicitHeight + 32
                            z: 101
                            visible: openProgress > 0.0

                            property bool isOpen: false
                            property var targetBridge: null
                            property string host: ""
                            property string username: ""
                            property bool isUpdate: false

                            property real openProgress: isOpen ? 1.0 : 0.0
                            Behavior on openProgress {
                                CielSpring {
                                    damping: 0.32
                                    spring: 5.2
                                    mass: 1.0
                                    epsilon: 0.001
                                }
                            }
                            scale: 0.94 + (openProgress * 0.06)
                            opacity: Math.min(1.0, openProgress * 1.8)

                            function show(bridge, h, u, update) {
                                targetBridge = bridge;
                                host = h;
                                username = u;
                                isUpdate = update;
                                isOpen = true;
                            }

                            function finish(accept) {
                                if (targetBridge) {
                                    if (accept)
                                        targetBridge.acceptPending();
                                    else
                                        targetBridge.discardPending();
                                }
                                isOpen = false;
                                targetBridge = null;
                            }

                            CielSquircle {
                                anchors.fill: parent
                                color: Theme.surface
                                borderWidth: 1
                                borderColor: Theme.border
                            }

                            RowLayout {
                                id: barRow
                                anchors.fill: parent
                                anchors.margins: 16
                                spacing: 12

                                CielIcon {
                                    icon: "key"
                                    size: Theme.MEDIUM
                                    Layout.alignment: Qt.AlignVCenter
                                }

                                Text {
                                    text: (passwordBar.isUpdate ? "Update" : "Save") + " password for " + (passwordBar.username !== "" ? passwordBar.username : "this account") + " on " + passwordBar.host + "?"
                                    font.pixelSize: 15
                                    font.weight: Font.Medium
                                    color: Theme.textPrimary
                                    wrapMode: Text.Wrap
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignVCenter
                                }

                                CielButton {
                                    text: "Not now"
                                    primary: false
                                    Layout.alignment: Qt.AlignVCenter
                                    onClicked: passwordBar.finish(false)
                                }

                                CielButton {
                                    text: passwordBar.isUpdate ? "Update" : "Save"
                                    primary: true
                                    Layout.alignment: Qt.AlignVCenter
                                    onClicked: passwordBar.finish(true)
                                }
                            }
                        }
                    }
                }
            }
        }

        Item {
            id: backIndicator
            anchors.verticalCenter: parent.verticalCenter
            width: 44
            height: 44
            z: 99
            readonly property real prog: webContainer.animatedBackProgress
            readonly property bool triggered: prog >= 1.0
            property real currentRadius: triggered ? 22 : 12
            Behavior on currentRadius {
                CielSpring {
                    damping: 0.28
                    spring: 5.4
                    mass: 0.9
                    epsilon: 0.001
                }
            }
            visible: prog > 0.001
            opacity: Math.min(1.0, prog * 3.5)
            scale: triggered ? 1.06 : (0.84 + (0.16 * Math.min(1.0, prog)))
            x: -width + (prog * (width + 24))
            Behavior on scale {
                CielSpring {
                    damping: 0.28
                    spring: 5.4
                    mass: 0.9
                    epsilon: 0.001
                }
            }
            CielSquircle {
                id: backCardBg
                anchors.fill: parent
                radius: backIndicator.currentRadius
                color: backIndicator.triggered ? Theme.accent : Theme.surface
                borderWidth: backIndicator.triggered ? 0 : 1
                borderColor: Theme.border
                visible: false
                Behavior on color {
                    ColorAnimation {
                        duration: 120
                    }
                }
            }
            MultiEffect {
                anchors.fill: backCardBg
                source: backCardBg
                shadowEnabled: true
                shadowColor: Qt.rgba(0, 0, 0, 0.12)
                shadowBlur: 0.7
                shadowVerticalOffset: 3
                shadowHorizontalOffset: 0
            }
            CielIcon {
                anchors.centerIn: parent
                icon: "arrow-left"
                size: Theme.MEDIUM
                color: backIndicator.triggered ? "#FFFFFF" : Theme.textPrimary
                Behavior on color {
                    ColorAnimation {
                        duration: 120
                    }
                }
            }
        }

        Item {
            id: forwardIndicator
            anchors.verticalCenter: parent.verticalCenter
            width: 44
            height: 44
            z: 99
            readonly property real prog: webContainer.animatedForwardProgress
            readonly property bool triggered: prog >= 1.0
            property real currentRadius: triggered ? 22 : 12
            Behavior on currentRadius {
                CielSpring {
                    damping: 0.28
                    spring: 5.4
                    mass: 0.9
                    epsilon: 0.001
                }
            }
            visible: prog > 0.001
            opacity: Math.min(1.0, prog * 3.5)
            scale: triggered ? 1.06 : (0.84 + (0.16 * Math.min(1.0, prog)))
            x: parent.width - (prog * (width + 24))
            Behavior on scale {
                CielSpring {
                    damping: 0.28
                    spring: 5.4
                    mass: 0.9
                    epsilon: 0.001
                }
            }
            CielSquircle {
                id: forwardCardBg
                anchors.fill: parent
                radius: forwardIndicator.currentRadius
                color: forwardIndicator.triggered ? Theme.accent : Theme.surface
                borderWidth: forwardIndicator.triggered ? 0 : 1
                borderColor: Theme.border
                visible: false
                Behavior on color {
                    ColorAnimation {
                        duration: 120
                    }
                }
            }
            MultiEffect {
                anchors.fill: forwardCardBg
                source: forwardCardBg
                shadowEnabled: true
                shadowColor: Qt.rgba(0, 0, 0, 0.12)
                shadowBlur: 0.7
                shadowVerticalOffset: 3
                shadowHorizontalOffset: 0
            }
            CielIcon {
                anchors.centerIn: parent
                icon: "arrow-right"
                size: Theme.MEDIUM
                color: forwardIndicator.triggered ? "#FFFFFF" : Theme.textPrimary
                Behavior on color {
                    ColorAnimation {
                        duration: 120
                    }
                }
            }
        }
    }

    Item {
        id: storeBanner
        anchors.top: webContainer.top
        anchors.horizontalCenter: webContainer.horizontalCenter
        anchors.topMargin: 12
        width: Math.min(webContainer.width - 32, 560)
        height: storeRow.implicitHeight + 24
        z: 70

        property real shownP: window.storeBannerVisible ? 1.0 : 0.0
        Behavior on shownP {
            CielSpring { damping: 0.32; spring: 5.2; mass: 1.0; epsilon: 0.001 }
        }
        visible: shownP > 0.01
        opacity: Math.max(0.0, Math.min(1.0, shownP * 1.8))
        scale: 0.94 + shownP * 0.06

        CielSquircle {
            anchors.fill: parent
            color: Theme.surface
            borderWidth: 1
            borderColor: Theme.border
        }

        RowLayout {
            id: storeRow
            anchors.fill: parent
            anchors.margins: 12
            spacing: 12

            CielIcon {
                icon: "puzzle-piece"
                size: Theme.MEDIUM
                Layout.alignment: Qt.AlignVCenter
            }

            Text {
                text: window.storeStatus !== "" ? window.storeStatus
                    : (ExtensionManager.busy ? "Downloading extension…" : "Add this extension to Ciel?")
                font.pixelSize: 14
                font.weight: Font.Medium
                color: Theme.textPrimary
                wrapMode: Text.Wrap
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
            }

            CielButton {
                text: "Add to Ciel"
                primary: !ExtensionManager.busy
                enabled: !ExtensionManager.busy
		opacity: !ExtensionManager.busy && window.storeStatus !== "Installed"
                Layout.alignment: Qt.AlignVCenter
                onClicked: {
                    window.storeStatus = ""
                    ExtensionManager.installFromStore(window.storeExtensionId)
                }
            }

            CielIconButton {
                icon: "x"
                size: Theme.XSMALL
                Layout.alignment: Qt.AlignVCenter
                onClicked: {
                    window.dismissedStoreId = window.storeExtensionId
                    window.storeStatus = ""
                }
            }
        }
    }

    Item {
        id: findBar
        anchors.top: webContainer.top
        anchors.right: webContainer.right
        anchors.topMargin: 12
        anchors.rightMargin: 16
        width: 380
        height: 48
        z: 60
        visible: openProgress > 0.0

        property bool isOpen: false
        property var view: null
        property int matches: 0
        property int active: 0
        property bool searched: false

        property real openProgress: isOpen ? 1.0 : 0.0
        Behavior on openProgress {
            CielSpring {
                damping: 0.32
                spring: 5.2
                mass: 1.0
                epsilon: 0.001
            }
        }
        opacity: Math.min(1.0, openProgress * 1.8)
        scale: 0.94 + (openProgress * 0.06)

        function open(v) {
            if (view && view !== v)
                view.findText("");
            view = v;
            isOpen = true;
            Qt.callLater(function () {
                findInput.inputField.forceActiveFocus();
                findInput.inputField.selectAll();
            });
            if (findInput.text !== "")
                run(false);
        }

        function close() {
            if (view)
                view.findText("");
            isOpen = false;
            view = null;
            matches = 0;
            active = 0;
            searched = false;
        }

        function run(backward) {
            if (!view)
                return;
            if (findInput.text === "") {
                view.findText("");
                matches = 0;
                active = 0;
                searched = false;
                return;
            }
            view.findText(findInput.text, backward ? WebEngineView.FindBackward : 0);
        }

        Connections {
            target: findBar.view
            ignoreUnknownSignals: true
            function onFindTextFinished(result) {
                findBar.matches = result.numberOfMatches;
                findBar.active = result.activeMatchOrdinal ?? 0;
                findBar.searched = true;
            }
        }

        CielSquircle {
            anchors.fill: parent
            color: Theme.surface
            borderWidth: 1
            borderColor: Theme.border
        }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 8
            spacing: 6

            CielInput {
                id: findInput
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                placeholder: "Find in page"
                showBorder: false
                onTextChanged: findBar.run(false)
                onAccepted: query => findBar.run(false)
            }

            Text {
                text: (findBar.searched && findInput.text !== "") ? (findBar.matches > 0 ? findBar.active + "/" + findBar.matches : "No results") : ""
                font.pixelSize: 12
                color: Theme.textSecondary
                Layout.alignment: Qt.AlignVCenter
            }

            CielIconButton {
                icon: "arrow-up"
                size: Theme.XSMALL
                onClicked: findBar.run(true)
            }
            CielIconButton {
                icon: "arrow-down"
                size: Theme.XSMALL
                onClicked: findBar.run(false)
            }
            CielIconButton {
                icon: "x"
                size: Theme.XSMALL
                onClicked: findBar.close()
            }
        }
    }

    Item {
        id: locationPopup
        anchors.fill: parent
        z: 900
        visible: openProgress > 0.0

        property bool isOpen: false
        property string originUrl: ""
        property bool suppressQuery: false
        property real openProgress: isOpen ? 1.0 : 0.0
        property bool newTab: false

        Behavior on openProgress {
            CielSpring {
                damping: 0.32
                spring: 5.2
                mass: 1.0
                epsilon: 0.001
            }
        }

        MouseArea {
            anchors.fill: parent
            z: -2

            onPressed: mouse => mouse.accepted = true
            onClicked: mouse => mouse.accepted = true
            onDoubleClicked: mouse => mouse.accepted = true

            onWheel: wheel => wheel.accepted = true

            hoverEnabled: true
            onPositionChanged: mouse => mouse.accepted = true
        }

        function open(v) {
            var u = (v && v.url) ? v.url.toString() : "";
            if (u === "about:blank")
                u = "";
            originUrl = u;
            suppressQuery = true;
            locationSuggestions.selectedIndex = -1;
            if (locationSuggestions.query !== "")
                locationSuggestions.query = "";
            else
                locationSuggestions.reload();
            isOpen = true;
            Qt.callLater(function () {
                locationInput.text = u;
                Qt.callLater(function () {
                    if (locationInput.inputField) {
                        locationInput.inputField.forceActiveFocus();
                        locationInput.inputField.selectAll();
                    }
                    suppressQuery = false;
                });
            });
        }

        function dismiss() {
            isOpen = false;
        }

        function close() {
            if (!isOpen)
                return;
            newTab = false;
            dismiss();
            var v = webContainer.currentActiveView;
            if (v)
                v.forceActiveFocus();
        }

        function syncQuery() {
            if (suppressQuery || !isOpen)
                return;
            var field = locationInput.inputField;
            var t = locationInput.text;
            var untouched = t === originUrl && field && t !== "" && field.selectedText === t;
            locationSuggestions.selectedIndex = -1;
            var next = untouched ? "" : t.trim();
            if (locationSuggestions.query !== next)
                locationSuggestions.query = next;
        }

        function commit(query) {
            if (newTab) {
                openNewTab(query);
            } else {
                var v = webContainer.currentActiveView;
                if (!v || !browserConfig)
                    return;
                var q = (query !== undefined && query !== null) ? ("" + query) : locationInput.text;
                q = q.trim();
                if (q === "")
                    return;
                v.url = browserConfig.resolveQueryOrUrl(q);
            }
            close();
        }

        function goTo(url) {
            if (newTab) {
                openNewTab(url);
            } else {
                var v = webContainer.currentActiveView;
                if (!v || !url)
                    return;
                v.url = url;
            }
            close();
        }

        function acceptInput(query) {
            if (locationSuggestions.selectedIndex >= 0) {
                locationSuggestions.activateCurrent();
            } else {
                var q = (query !== undefined && query !== null) ? ("" + query) : locationInput.text;
                commit(urlGhost.completed(q));
            }
        }

        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, 0.28)
            opacity: locationPopup.openProgress

            MouseArea {
                anchors.fill: parent
                enabled: locationPopup.isOpen
                onClicked: locationPopup.close()
            }
        }

        Item {
            id: locationCard
            width: Math.min(Math.max(320, webContainer.width - 48), 680)
            height: locationCol.implicitHeight + 20
            x: webContainer.x + Math.round((webContainer.width - width) / 2)
            y: {
                var proposed = webContainer.y + Math.round(webContainer.height * 0.28);
                var limit = webContainer.y + webContainer.height - height - 12;
                return Math.max(webContainer.y + 12, Math.min(proposed, limit));
            }
            scale: 0.94 + (locationPopup.openProgress * 0.06)
            opacity: Math.min(1.0, locationPopup.openProgress * 1.8)

            CielSquircle {
                id: locationCardBg
                anchors.fill: parent
                color: Theme.surface
                borderWidth: 1
                borderColor: Theme.border
                radius: 16
                visible: false
            }

            MultiEffect {
                anchors.fill: locationCardBg
                source: locationCardBg
                shadowEnabled: true
                shadowColor: Qt.rgba(0, 0, 0, 0.18)
                shadowBlur: 0.85
                shadowVerticalOffset: 8
                shadowHorizontalOffset: 0
            }

            MouseArea {
                anchors.fill: parent
                z: -1
                onPressed: mouse => mouse.accepted = true
            }

            ColumnLayout {
                id: locationCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                anchors.topMargin: 10
                spacing: 6

                CielSearch {
                    id: locationInput
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    placeholder: "Search or enter URL"
                    showBorder: false
                    Keys.onPressed: event => urlGhost.handleKey(event)

                    postContent: CielIconButton {
                        icon: "arrow-right"
                        size: Theme.XSMALL
                        onClicked: locationPopup.acceptInput(locationInput.text)
                    }

                    onTextChanged: locationPopup.syncQuery()
                    onAccepted: query => locationPopup.acceptInput(query)
                }

                Item {
                    id: suggestionsWrap
                    Layout.fillWidth: true
                    Layout.preferredHeight: locationSuggestions.implicitHeight + 8 * reveal
                    clip: true

                    readonly property real reveal: Math.max(0, Math.min(1, locationSuggestions.implicitHeight / 40))

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        y: 5 * suggestionsWrap.reveal
                        height: 1
                        color: Theme.border
                        opacity: suggestionsWrap.reveal
                    }

                    UrlCompletionList {
                        id: locationSuggestions
                        anchors.left: parent.left
                        anchors.right: parent.right
                        y: 8 * suggestionsWrap.reveal
                        height: implicitHeight
                        onActivated: url => locationPopup.goTo(url)
                    }
                }
            }

            UrlGhostText {
                id: urlGhost
                target: locationInput
                active: locationPopup.isOpen
                blocked: locationSuggestions.selectedIndex >= 0
            }
        }
    }

    Connections {
        target: webContainer
        function onCurrentActiveViewChanged() {
            if (findBar.isOpen)
                findBar.close();
            if (locationPopup.isOpen)
                locationPopup.dismiss();
        }
    }

    TextEdit {
        id: clipboardHelper
        visible: false
    }

    function copyCurrentUrl() {
        let v = webContainer.currentActiveView;
        let u = (v && v.url) ? v.url.toString() : "";
        if (!u || u === "about:blank")
            return;
    
        clipboardHelper.text = u;
        clipboardHelper.selectAll();
        clipboardHelper.copy();

        toast.show("Successfully Copied:", u);
    }

    Shortcut {
        sequence: "Ctrl+F"
        onActivated: window.openFind()
    }
    Shortcut {
        sequence: "Ctrl+L"
        context: Qt.ApplicationShortcut
        onActivated: window.openLocation()
    }
    Shortcut {
	sequence: "Ctrl+Shift+C"
	context: Qt.ApplicationShortcut
	onActivated: window.copyCurrentUrl()
    }
    Shortcut {
        sequence: "Escape"
        context: Qt.ApplicationShortcut
        onActivated: {
            locationPopup.close();
            findBar.close();
        }
    }
    Shortcut {
        sequence: "Down"
        enabled: locationPopup.isOpen && locationSuggestions.count > 0
        context: Qt.ApplicationShortcut
        onActivated: locationSuggestions.move(1)
    }
    Shortcut {
        sequence: "Up"
        enabled: locationPopup.isOpen && locationSuggestions.count > 0
        context: Qt.ApplicationShortcut
        onActivated: locationSuggestions.move(-1)
    }
    Shortcut {
        sequence: "Shift+Return"
        enabled: findBar.isOpen
        onActivated: findBar.run(true)
    }

    Component {
        id: browserWindowComponent

        Window {
            id: newWindow
            width: 1024
            height: 768
            visible: true

            onClosing: newWindow.destroy()

            property alias view: newEngineView

            WebEngineView {
                id: newEngineView
                anchors.fill: parent
                profile: window.currentWebProfile
                backgroundColor: Theme.background

		onWindowCloseRequested: {
	            newWindow.close();
		}
            }
        }
    }

    CielContextMenu {
        id: webContextMenu

        property var contextRequest: null
        property var contextView: null
        property var tabModel: null

        property var navigationActions: []
        property var linkActions: []
        property var imageActions: []
        property var mediaActions: []
        property var editActions: []
        property var richTextActions: []
        property var directionActions: []
        property var pageActions: []
        property var spellSuggestions: []

        // ── helpers ──────────────────────────────────────────────────────────

        // Qt action texts carry mnemonics ("&Bold", "Align &Left", "Cu&t") and
        // sometimes a "\tShortcut" suffix. Strip both; "&&" is a literal "&".
        function cleanText(text) {
            return String(text || "")
                .split("\t")[0]
                .replace(/&&/g, "\u0001")
                .replace(/&/g, "")
                .replace(/\u0001/g, "&");
        }

        function hasUrl(value) {
            return value !== undefined
                && value !== null
                && String(value).length > 0;
        }

        function hasEditFlag(flag) {
            return !!contextRequest
                && (Number(contextRequest.editFlags) & Number(flag)) !== 0;
        }

        function hasMediaFlag(flag) {
            return !!contextRequest
                && (Number(contextRequest.mediaFlags) & Number(flag)) !== 0;
        }

        function hasSelectedText() {
            return !!contextRequest
                && String(contextRequest.selectedText || "").trim().length > 0;
        }

        function isImageContext() {
            return !!contextRequest
                && contextRequest.mediaType === ContextMenuRequest.MediaTypeImage;
        }

        function isVideoOrAudioContext() {
            if (!contextRequest)
                return false;

            return contextRequest.mediaType === ContextMenuRequest.MediaTypeVideo
                || contextRequest.mediaType === ContextMenuRequest.MediaTypeAudio;
        }

        function isEditableContext() {
            if (!contextRequest)
                return false;

            return !!contextRequest.isContentEditable
                || hasEditFlag(ContextMenuRequest.CanUndo)
                || hasEditFlag(ContextMenuRequest.CanRedo)
                || hasEditFlag(ContextMenuRequest.CanCut)
                || hasEditFlag(ContextMenuRequest.CanPaste)
                || hasEditFlag(ContextMenuRequest.CanDelete);
        }

        function canDelete() {
            return hasEditFlag(ContextMenuRequest.CanDelete);
        }

        // Canvas / File / Plugin (e.g. the built-in PDF viewer) have a mediaType
        // other than None but no menu of their own, so they count as "page"
        // context. Before, they produced an empty menu.
        function isPageContext() {
            if (!contextRequest)
                return false;

            return !hasUrl(contextRequest.linkUrl)
                && !isImageContext()
                && !isVideoOrAudioContext()
                && !hasSelectedText()
                && !isEditableContext()
                && !String(contextRequest.misspelledWord || "").length;
        }

        function availableContextActions(actionIds, contextMatches) {
            if (!contextView || !contextMatches)
                return [];

            return actionIds.filter(function (actionId) {
                return contextView.action(actionId).enabled;
            });
        }

        // True when the formatting toolbar should offer this action.
        function hasAction(actionId) {
            return richTextActions.indexOf(actionId) !== -1
                || directionActions.indexOf(actionId) !== -1;
        }

        // ── build the menu model ─────────────────────────────────────────────

        function prepareContextMenu(view, request) {
            contextView = view;
            contextRequest = request;

            const link = hasUrl(request.linkUrl);
            const image = request.mediaType === ContextMenuRequest.MediaTypeImage;
            const video = request.mediaType === ContextMenuRequest.MediaTypeVideo;
            const audio = request.mediaType === ContextMenuRequest.MediaTypeAudio;
            const media = video || audio;
            const editable = isEditableContext();
            const page = isPageContext();
            const selected = hasSelectedText();

            navigationActions = availableContextActions([
                WebEngineView.Back,
                WebEngineView.Forward,
                WebEngineView.Stop,
                WebEngineView.Reload,
                WebEngineView.ReloadAndBypassCache
            ], page);

            linkActions = availableContextActions([
                WebEngineView.OpenLinkInThisWindow,
                WebEngineView.OpenLinkInNewTab,
                WebEngineView.OpenLinkInNewWindow,
                WebEngineView.CopyLinkToClipboard,
                WebEngineView.DownloadLinkToDisk
            ], link);

            imageActions = availableContextActions([
                WebEngineView.CopyImageToClipboard,
                WebEngineView.CopyImageUrlToClipboard,
                WebEngineView.DownloadImageToDisk
            ], image);

            var mediaIds = [];

            if (media && !hasMediaFlag(ContextMenuRequest.MediaInError))
                mediaIds.push(WebEngineView.ToggleMediaPlayPause);

            if (media && hasMediaFlag(ContextMenuRequest.MediaHasAudio))
                mediaIds.push(WebEngineView.ToggleMediaMute);

            if (media)
                mediaIds.push(WebEngineView.ToggleMediaLoop);

            if (media && hasMediaFlag(ContextMenuRequest.MediaCanToggleControls))
                mediaIds.push(WebEngineView.ToggleMediaControls);

            if (media && hasUrl(request.mediaUrl))
                mediaIds.push(WebEngineView.CopyMediaUrlToClipboard);

            if (media && hasMediaFlag(ContextMenuRequest.MediaCanSave))
                mediaIds.push(WebEngineView.DownloadMediaToDisk);

            mediaActions = availableContextActions(mediaIds, media);

            var editIds = [];

            if (editable && hasEditFlag(ContextMenuRequest.CanUndo))
                editIds.push(WebEngineView.Undo);

            if (editable && hasEditFlag(ContextMenuRequest.CanRedo))
                editIds.push(WebEngineView.Redo);

            if (editable && hasEditFlag(ContextMenuRequest.CanCut))
                editIds.push(WebEngineView.Cut);

            if (hasEditFlag(ContextMenuRequest.CanCopy) && (selected || editable))
                editIds.push(WebEngineView.Copy);

            if (editable && hasEditFlag(ContextMenuRequest.CanPaste)) {
                editIds.push(WebEngineView.Paste);
                editIds.push(WebEngineView.PasteAndMatchStyle);
            }

            if (editable && hasEditFlag(ContextMenuRequest.CanSelectAll))
                editIds.push(WebEngineView.SelectAll);

            editActions = availableContextActions(editIds, true);

            richTextActions = availableContextActions([
                WebEngineView.ToggleBold,
                WebEngineView.ToggleItalic,
                WebEngineView.ToggleUnderline,
                WebEngineView.ToggleStrikethrough,
                WebEngineView.AlignLeft,
                WebEngineView.AlignCenter,
                WebEngineView.AlignRight,
                WebEngineView.AlignJustified,
                WebEngineView.Indent,
                WebEngineView.Outdent,
                WebEngineView.InsertOrderedList,
                WebEngineView.InsertUnorderedList
            ], hasEditFlag(ContextMenuRequest.CanEditRichly));

            directionActions = availableContextActions([
                WebEngineView.ChangeTextDirectionLTR,
                WebEngineView.ChangeTextDirectionRTL
            ], !!request.isContentEditable);

            spellSuggestions = String(request.misspelledWord || "").length
                ? (request.spellCheckerSuggestions || [])
                : [];

            var pageIds = [];

            if (page) {
                pageIds.push(WebEngineView.SavePage);
                pageIds.push(WebEngineView.ViewSource);
            }

            if (view.devToolsView)
                pageIds.push(WebEngineView.InspectElement);

            if (view.isFullScreen)
                pageIds.push(WebEngineView.ExitFullScreen);

            pageActions = availableContextActions(pageIds, true);
        }

        function triggerContextAction(actionId) {
            if (!contextView)
                return;

            contextView.action(actionId).trigger();
            close();
        }

        function groupHasItems(groupIndex) {
            switch (groupIndex) {
            case 0:
                return navigationActions.length > 0;
            case 1:
                return hasSelectedText();
            case 2:
                return spellSuggestions.length > 0;
            case 3:
                return linkActions.length > 0;
            case 4:
                return isImageContext();
            case 5:
                return isVideoOrAudioContext();
            case 6:
                return editActions.length > 0 || canDelete();
            case 7:
                return richTextActions.length > 0;
            case 8:
                return directionActions.length > 0;
            case 9:
                return pageActions.length > 0;
            default:
                return false;
            }
        }

        // Call after prepareContextMenu(): skip popup() when there is nothing to show.
        function hasAnyItems() {
            for (var i = 0; i <= 9; ++i) {
                if (groupHasItems(i))
                    return true;
            }
            return false;
        }

        function separatorBefore(groupIndex) {
            if (!groupHasItems(groupIndex))
                return false;

            // The direction row is drawn directly under the formatting rows,
            // so it never needs its own separator in that case.
            if (groupIndex === 8 && groupHasItems(7))
                return false;

            for (var i = 0; i < groupIndex; ++i) {
                if (groupHasItems(i))
                    return true;
            }

            return false;
        }

        // ── icons (all names verified against @tabler/icons 3.55.0 outline) ──

        // property var actionIconOverrides: ({
        //     // navigation
        //     [WebEngineView.Back]: "arrow-left",
        //     [WebEngineView.Forward]: "arrow-right",
        //     [WebEngineView.Stop]: "x",
        //     [WebEngineView.Reload]: "rotate-clockwise",
        //     [WebEngineView.ReloadAndBypassCache]: "rotate-clockwise-2",
        //     // links
        //     [WebEngineView.OpenLinkInThisWindow]: "browser",
        //     [WebEngineView.OpenLinkInNewTab]: "browser-plus",
        //     [WebEngineView.OpenLinkInNewWindow]: "app-window",
        //     [WebEngineView.CopyLinkToClipboard]: "link",
        //     [WebEngineView.DownloadLinkToDisk]: "download",
        //     // images
        //     [WebEngineView.CopyImageToClipboard]: "photo",
        //     [WebEngineView.CopyImageUrlToClipboard]: "link",
        //     [WebEngineView.DownloadImageToDisk]: "download",
        //     // media
        //     [WebEngineView.ToggleMediaPlayPause]: "player-play",
        //     [WebEngineView.ToggleMediaMute]: "volume-off",
        //     [WebEngineView.ToggleMediaLoop]: "repeat",
        //     [WebEngineView.ToggleMediaControls]: "adjustments-horizontal",
        //     [WebEngineView.CopyMediaUrlToClipboard]: "link",
        //     [WebEngineView.DownloadMediaToDisk]: "download",
        //     // editing
        //     [WebEngineView.Undo]: "arrow-back-up",
        //     [WebEngineView.Redo]: "arrow-forward-up",
        //     [WebEngineView.Cut]: "scissors",
        //     [WebEngineView.Copy]: "copy",
        //     [WebEngineView.Paste]: "clipboard",
        //     [WebEngineView.PasteAndMatchStyle]: "clipboard-text",
        //     [WebEngineView.SelectAll]: "select-all",
        //     // page
        //     [WebEngineView.SavePage]: "device-floppy",
        //     [WebEngineView.ViewSource]: "code",
        //     [WebEngineView.InspectElement]: "zoom-code",
        //     [WebEngineView.ExitFullScreen]: "arrows-minimize"
        //     // The 12 rich-text actions and 2 direction actions are drawn by the
        //     // formatting toolbar below, not as list items.
        // })

	property var actionIconOverrides: ({
            // navigation
            [WebEngineView.Back]: "arrow-left",
            [WebEngineView.Forward]: "arrow-right",
            [WebEngineView.Stop]: "x",
            [WebEngineView.Reload]: "arrow-clockwise",
            [WebEngineView.ReloadAndBypassCache]: "arrows-clockwise",
            // links
            [WebEngineView.OpenLinkInThisWindow]: "browser",
            [WebEngineView.OpenLinkInNewTab]: "browsers",
            [WebEngineView.OpenLinkInNewWindow]: "app-window",
            [WebEngineView.CopyLinkToClipboard]: "link",
            [WebEngineView.DownloadLinkToDisk]: "download-simple",
            // images
            [WebEngineView.CopyImageToClipboard]: "image",
            [WebEngineView.CopyImageUrlToClipboard]: "link",
            [WebEngineView.DownloadImageToDisk]: "download-simple",
            // media
            [WebEngineView.ToggleMediaPlayPause]: "play",
            [WebEngineView.ToggleMediaMute]: "speaker-slash",
            [WebEngineView.ToggleMediaLoop]: "repeat",
            [WebEngineView.ToggleMediaControls]: "sliders-horizontal",
            [WebEngineView.CopyMediaUrlToClipboard]: "link",
            [WebEngineView.DownloadMediaToDisk]: "download-simple",
            // editing
            [WebEngineView.Undo]: "arrow-u-up-left",
            [WebEngineView.Redo]: "arrow-u-up-right",
            [WebEngineView.Cut]: "scissors",
            [WebEngineView.Copy]: "copy",
            [WebEngineView.Paste]: "clipboard",
            [WebEngineView.PasteAndMatchStyle]: "clipboard-text",
            [WebEngineView.SelectAll]: "selection-all",
            // page
            [WebEngineView.SavePage]: "floppy-disk",
            [WebEngineView.ViewSource]: "code",
            [WebEngineView.InspectElement]: "magnifying-glass",
            [WebEngineView.ExitFullScreen]: "arrows-in-simple"
            // The 12 rich-text actions and 2 direction actions are drawn by the
            // formatting toolbar below, not as list items.
        })

        function actionIcon(actionId) {
            // No fallback to action().iconName: those are freedesktop theme
            // names ("go-previous", ...) that the icon set does not contain.
            const icon = actionIconOverrides[actionId];
            return icon !== undefined ? icon : "";
        }

        // ── list item for any WebEngine action ───────────────────────────────

        component EngineActionItem: CielMenuItem {
            required property int actionId

            text: webContextMenu.contextView
                  ? webContextMenu.cleanText(webContextMenu.contextView.action(actionId).text)
                  : ""

            icon: webContextMenu.actionIcon(actionId)

            enabled: webContextMenu.contextView
                     ? webContextMenu.contextView.action(actionId).enabled
                     : false

            onTriggered: webContextMenu.triggerContextAction(actionId)
        }

        // ── formatting toolbar ───────────────────────────────────────────────

        component FormatButton: Item {
            id: btn

            required property int actionId
            property string glyph: ""        // styled letter, e.g. "B"
            property string iconName: ""     // Tabler icon when there is no glyph
            property bool glyphBold: false
            property bool glyphItalic: false
            property bool glyphUnderline: false
            property bool glyphStrike: false

            readonly property bool actionEnabled: webContextMenu.contextView
                ? webContextMenu.contextView.action(actionId).enabled
                : false
            readonly property string label: webContextMenu.contextView
                ? webContextMenu.cleanText(webContextMenu.contextView.action(actionId).text)
                : ""

            width: 30
            height: 30
            opacity: actionEnabled ? 1.0 : 0.35

            Rectangle {
                anchors.fill: parent
                radius: 8
                border.width: 1
                border.color: Theme.border
                color: !btn.actionEnabled ? "transparent"
                       : btnMouse.pressed ? Qt.alpha(Theme.textPrimary, 0.14)
                       : btnMouse.containsMouse ? Qt.alpha(Theme.textPrimary, 0.08)
                       : "transparent"
            }

            Text {
                visible: btn.glyph !== ""
                anchors.centerIn: parent
                text: btn.glyph
                font.pixelSize: 14
                font.weight: btn.glyphBold ? Font.Black : Font.Medium
                font.italic: btn.glyphItalic
                font.underline: btn.glyphUnderline
                font.strikeout: btn.glyphStrike
                color: Theme.textPrimary
            }

            CielIcon {
                visible: btn.glyph === "" && btn.iconName !== ""
                anchors.centerIn: parent
                icon: btn.iconName
                size: Theme.XSMALL
                color: Theme.textPrimary
            }

            MouseArea {
                id: btnMouse
                anchors.fill: parent
                enabled: btn.actionEnabled
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: webContextMenu.triggerContextAction(btn.actionId)
            }

            ToolTip.visible: btnMouse.containsMouse && btn.label !== ""
            ToolTip.delay: 500
            ToolTip.text: btn.label
        }

        // One row of square buttons. Buttons whose action is unavailable are
        // dropped; the row collapses when none are left.
        component FormatRow: Item {
            id: fr

            // [{ act, glyph?, icon?, bold?, italic?, underline?, strike? }]
            property var buttons: []
            readonly property var shownButtons: buttons.filter(function (b) {
                return webContextMenu.hasAction(b.act);
            })

            visible: shownButtons.length > 0
            width: parent ? parent.width : 0
            implicitHeight: visible ? 40 : 0
            height: implicitHeight

            Row {
                anchors.left: parent.left
                anchors.leftMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                Repeater {
                    model: fr.shownButtons

                    delegate: FormatButton {
                        required property var modelData
                        actionId: modelData.act
                        glyph: modelData.glyph || ""
                        iconName: modelData.icon || ""
                        glyphBold: !!modelData.bold
                        glyphItalic: !!modelData.italic
                        glyphUnderline: !!modelData.underline
                        glyphStrike: !!modelData.strike
                    }
                }
            }
        }

        // ── menu content, in display order ───────────────────────────────────

        // 0 · navigation
        Repeater {
            model: webContextMenu.navigationActions

            delegate: EngineActionItem {
                required property int modelData
                actionId: modelData
            }
        }

        // 1 · search the selection
        CielMenuSeparator {
            visible: webContextMenu.separatorBefore(1)
        }

        CielMenuItem {
            text: {
                const selected = String(
                    webContextMenu.contextRequest?.selectedText || ""
                ).trim();

                const snippet = selected.substring(0, 24);

                return "Search " + browserSettings.engineLabel()
                    + " for \"" + snippet
                    + (selected.length > 24 ? "..." : "") + "\"";
            }

            icon: "search"
            visible: webContextMenu.hasSelectedText()

            onTriggered: {
                const selected = String(
                    webContextMenu.contextRequest?.selectedText || ""
                ).trim();

                if (selected && webContextMenu.tabModel)
                    webContextMenu.tabModel.addTab(browserSettings.searchUrl(selected));

                webContextMenu.close();
            }
        }

        // 2 · spelling suggestions
        CielMenuSeparator {
            visible: webContextMenu.separatorBefore(2)
        }

        Repeater {
            model: webContextMenu.spellSuggestions

            delegate: CielMenuItem {
                required property string modelData

                text: modelData

                onTriggered: {
                    if (webContextMenu.contextView)
                        webContextMenu.contextView.replaceMisspelledWord(modelData);

                    webContextMenu.close();
                }
            }
        }

        // 3 · links
        CielMenuSeparator {
            visible: webContextMenu.separatorBefore(3)
        }

        Repeater {
            model: webContextMenu.linkActions

            delegate: EngineActionItem {
                required property int modelData
                actionId: modelData
            }
        }

        // 4 · images
        CielMenuSeparator {
            visible: webContextMenu.separatorBefore(4)
        }

        CielMenuItem {
            text: "Open image in new tab"
            icon: "photo"
            visible: webContextMenu.isImageContext()

            onTriggered: {
                const request = webContextMenu.contextRequest;

                if (request && request.mediaUrl && webContextMenu.tabModel)
                    webContextMenu.tabModel.addTab(request.mediaUrl);

                webContextMenu.close();
            }
        }

        Repeater {
            model: webContextMenu.imageActions

            delegate: EngineActionItem {
                required property int modelData
                actionId: modelData
            }
        }

        // 5 · video / audio
        CielMenuSeparator {
            visible: webContextMenu.separatorBefore(5)
        }

        CielMenuItem {
            text: webContextMenu.contextRequest?.mediaType
                  === ContextMenuRequest.MediaTypeVideo
                  ? "Open video in new tab"
                  : "Open audio in new tab"

            icon: "player-play"
            visible: webContextMenu.isVideoOrAudioContext()

            onTriggered: {
                const request = webContextMenu.contextRequest;

                // Was `workspaceContainer.wsTabModel`, which does not exist in
                // this scope (it lives inside the workspace Repeater delegate)
                // and threw a ReferenceError on click.
                if (request && request.mediaUrl && webContextMenu.tabModel)
                    webContextMenu.tabModel.addTab(request.mediaUrl);

                webContextMenu.close();
            }
        }

        Repeater {
            model: webContextMenu.mediaActions

            delegate: EngineActionItem {
                required property int modelData
                actionId: modelData
            }
        }

        // 6 · editing
        CielMenuSeparator {
            visible: webContextMenu.separatorBefore(6)
        }

        CielMenuItem {
            text: "Delete"
            icon: "trash"
            visible: webContextMenu.canDelete()

            onTriggered: {
                if (webContextMenu.contextView)
                    webContextMenu.contextView.runJavaScript("document.execCommand('delete')");

                webContextMenu.close();
            }
        }

        Repeater {
            model: webContextMenu.editActions

            delegate: EngineActionItem {
                required property int modelData
                actionId: modelData
            }
        }

        // 7 · rich text toolbar (replaces "&Bold", "Align &Left", ... list items)
        CielMenuSeparator {
            visible: webContextMenu.separatorBefore(7)
        }

        FormatRow {
            buttons: [
                { act: WebEngineView.ToggleBold, glyph: "B", bold: true },
                { act: WebEngineView.ToggleItalic, glyph: "I", italic: true },
                { act: WebEngineView.ToggleUnderline, glyph: "U", underline: true },
                { act: WebEngineView.ToggleStrikethrough, glyph: "S", strike: true },
                { act: WebEngineView.InsertOrderedList, icon: "list-numbers" },
                { act: WebEngineView.InsertUnorderedList, icon: "list" }
            ]
        }

        FormatRow {
            buttons: [
                { act: WebEngineView.AlignLeft, icon: "align-left" },
                { act: WebEngineView.AlignCenter, icon: "align-center" },
                { act: WebEngineView.AlignRight, icon: "align-right" },
                // Tabler has no plain "align-justified"; menu-2 is four
                // full-width bars, which reads as justified.
                { act: WebEngineView.AlignJustified, icon: "menu-2" },
                { act: WebEngineView.Outdent, icon: "indent-decrease" },
                { act: WebEngineView.Indent, icon: "indent-increase" }
            ]
        }

        // 8 · text direction (also available in plain <input>/<textarea>)
        CielMenuSeparator {
            visible: webContextMenu.separatorBefore(8)
        }

        FormatRow {
            buttons: [
                { act: WebEngineView.ChangeTextDirectionLTR, icon: "text-direction-ltr" },
                { act: WebEngineView.ChangeTextDirectionRTL, icon: "text-direction-rtl" }
            ]
        }

        // 9 · page
        CielMenuSeparator {
            visible: webContextMenu.separatorBefore(9)
        }

        Repeater {
            model: webContextMenu.pageActions

            delegate: EngineActionItem {
                required property int modelData
                actionId: modelData
            }
        }
    }

// CielContextMenu {
//     id: webContextMenu
// 
//     property var contextRequest: null
//     property var contextView: null
//     property var tabModel: null
// 
//     property var navigationActions: []
//     property var linkActions: []
//     property var imageActions: []
//     property var mediaActions: []
//     property var editActions: []
//     property var richTextActions: []
//     property var directionActions: []
//     property var pageActions: []
//     property var spellSuggestions: []
// 
// function hasUrl(value) {
//     return value !== undefined
//         && value !== null
//         && String(value).length > 0;
// }
// 
// function hasEditFlag(flag) {
//     return contextRequest
//         && (Number(contextRequest.editFlags) & Number(flag)) !== 0;
// }
// 
// function hasMediaFlag(flag) {
//     return contextRequest
//         && (Number(contextRequest.mediaFlags) & Number(flag)) !== 0;
// }
// 
// function hasSelectedText() {
//     return contextRequest
//         && String(contextRequest.selectedText || "").trim().length > 0;
// }
// 
// function isImageContext() {
//     return contextRequest
//         && contextRequest.mediaType === ContextMenuRequest.MediaTypeImage;
// }
// 
// function isVideoOrAudioContext() {
//     if (!contextRequest)
//         return false;
// 
//     return contextRequest.mediaType === ContextMenuRequest.MediaTypeVideo
//         || contextRequest.mediaType === ContextMenuRequest.MediaTypeAudio;
// }
// 
// function isEditableContext() {
//     if (!contextRequest)
//         return false;
// 
//     return contextRequest.isContentEditable
//         || hasEditFlag(ContextMenuRequest.CanUndo)
//         || hasEditFlag(ContextMenuRequest.CanRedo)
//         || hasEditFlag(ContextMenuRequest.CanCut)
//         || hasEditFlag(ContextMenuRequest.CanPaste)
//         || hasEditFlag(ContextMenuRequest.CanDelete);
// }
// 
// function canDelete() {
//     return hasEditFlag(ContextMenuRequest.CanDelete);
// }
// 
// function isPageContext() {
//     if (!contextRequest)
//         return false;
// 
//     return !hasUrl(contextRequest.linkUrl)
//         && contextRequest.mediaType === ContextMenuRequest.MediaTypeNone
//         && !hasSelectedText()
//         && !isEditableContext()
//         && !String(contextRequest.misspelledWord || "").length;
// }
// 
// function availableContextActions(actionIds, contextMatches) {
//     if (!contextView || !contextMatches)
//         return [];
// 
//     return actionIds.filter(function(actionId) {
//         return contextView.action(actionId).enabled;
//     });
// }
// 
// function prepareContextMenu(view, request) {
//     contextView = view;
//     contextRequest = request;
// 
//     const link = hasUrl(request.linkUrl);
//     const image =
//         request.mediaType === ContextMenuRequest.MediaTypeImage;
//     const video =
//         request.mediaType === ContextMenuRequest.MediaTypeVideo;
//     const audio =
//         request.mediaType === ContextMenuRequest.MediaTypeAudio;
//     const media = video || audio;
//     const editable = isEditableContext();
//     const page = isPageContext();
//     const selected = hasSelectedText();
// 
//     navigationActions = availableContextActions([
//         WebEngineView.Back,
//         WebEngineView.Forward,
//         WebEngineView.Stop,
//         WebEngineView.Reload,
//         WebEngineView.ReloadAndBypassCache
//     ], page);
// 
//     linkActions = availableContextActions([
//         WebEngineView.OpenLinkInThisWindow,
//         WebEngineView.OpenLinkInNewTab,
//         WebEngineView.OpenLinkInNewWindow,
//         WebEngineView.CopyLinkToClipboard,
//         WebEngineView.DownloadLinkToDisk
//     ], link);
// 
//     imageActions = availableContextActions([
//         WebEngineView.CopyImageToClipboard,
//         WebEngineView.CopyImageUrlToClipboard,
//         WebEngineView.DownloadImageToDisk
//     ], image);
// 
//     var mediaIds = [];
// 
//     if (media && !hasMediaFlag(ContextMenuRequest.MediaInError))
//         mediaIds.push(WebEngineView.ToggleMediaPlayPause);
// 
//     if (media && hasMediaFlag(ContextMenuRequest.MediaHasAudio))
//         mediaIds.push(WebEngineView.ToggleMediaMute);
// 
//     if (media)
//         mediaIds.push(WebEngineView.ToggleMediaLoop);
// 
//     if (media && hasMediaFlag(ContextMenuRequest.MediaCanToggleControls))
//         mediaIds.push(WebEngineView.ToggleMediaControls);
// 
//     if (media && hasUrl(request.mediaUrl))
//         mediaIds.push(WebEngineView.CopyMediaUrlToClipboard);
// 
//     if (media && hasMediaFlag(ContextMenuRequest.MediaCanSave))
//         mediaIds.push(WebEngineView.DownloadMediaToDisk);
// 
//     mediaActions = availableContextActions(mediaIds, media);
// 
//     var editIds = [];
// 
//     if (editable && hasEditFlag(ContextMenuRequest.CanUndo))
//         editIds.push(WebEngineView.Undo);
// 
//     if (editable && hasEditFlag(ContextMenuRequest.CanRedo))
//         editIds.push(WebEngineView.Redo);
// 
//     if (editable && hasEditFlag(ContextMenuRequest.CanCut))
//         editIds.push(WebEngineView.Cut);
// 
//     if (hasEditFlag(ContextMenuRequest.CanCopy)
//             && (selected || editable)) {
//         editIds.push(WebEngineView.Copy);
//     }
// 
//     if (editable && hasEditFlag(ContextMenuRequest.CanPaste)) {
//         editIds.push(WebEngineView.Paste);
//         editIds.push(WebEngineView.PasteAndMatchStyle);
//     }
// 
//     if (editable && hasEditFlag(ContextMenuRequest.CanSelectAll))
//         editIds.push(WebEngineView.SelectAll);
// 
//     editActions = availableContextActions(editIds, true);
// 
//     richTextActions = availableContextActions([
//         WebEngineView.ToggleBold,
//         WebEngineView.ToggleItalic,
//         WebEngineView.ToggleUnderline,
//         WebEngineView.ToggleStrikethrough,
//         WebEngineView.AlignLeft,
//         WebEngineView.AlignCenter,
//         WebEngineView.AlignRight,
//         WebEngineView.AlignJustified,
//         WebEngineView.Indent,
//         WebEngineView.Outdent,
//         WebEngineView.InsertOrderedList,
//         WebEngineView.InsertUnorderedList
//     ], hasEditFlag(ContextMenuRequest.CanEditRichly));
// 
//     directionActions = availableContextActions([
//         WebEngineView.ChangeTextDirectionLTR,
//         WebEngineView.ChangeTextDirectionRTL
//     ], !!request.isContentEditable);
// 
//     spellSuggestions = String(request.misspelledWord || "").length
//         ? (request.spellCheckerSuggestions || [])
//         : [];
// 
//     var pageIds = [];
// 
//     if (page) {
//         pageIds.push(WebEngineView.SavePage);
//         pageIds.push(WebEngineView.ViewSource);
//     }
// 
//     if (view.devToolsView)
//         pageIds.push(WebEngineView.InspectElement);
// 
//     if (view.isFullScreen)
//         pageIds.push(WebEngineView.ExitFullScreen);
// 
//     pageActions = availableContextActions(pageIds, true);
// }
// 
//     function triggerContextAction(actionId) {
//         if (!contextView)
//             return;
// 
//         contextView.action(actionId).trigger();
//         close();
//     }
// 
// function groupHasItems(groupIndex) {
//     switch (groupIndex) {
//     case 0:
//         return navigationActions.length > 0;
//     case 1:
//         return hasSelectedText();
//     case 2:
//         return spellSuggestions.length > 0;
//     case 3:
//         return linkActions.length > 0;
//     case 4:
//         return isImageContext();
//     case 5:
//         return isVideoOrAudioContext();
//     case 6:
//         return editActions.length > 0 || canDelete();
//     case 7:
//         return richTextActions.length > 0;
//     case 8:
//         return directionActions.length > 0;
//     case 9:
//         return pageActions.length > 0;
//     default:
//         return false;
//     }
// }
// 
// property var actionIconOverrides: ({
//     [WebEngineView.Back]: "arrow-left",
//     [WebEngineView.Forward]: "arrow-right",
//     [WebEngineView.Reload]: "arrow-clockwise",
//     [WebEngineView.Stop]: "x",
//     [WebEngineView.Copy]: "copy",
//     [WebEngineView.Cut]: "scissors",
//     [WebEngineView.Paste]: "clipboard",
//     [WebEngineView.SelectAll]: "select-all",
//     [WebEngineView.Undo]: "arrow-undo",
//     [WebEngineView.Redo]: "arrow-redo",
//     [WebEngineView.OpenLinkInNewTab]: "plus-square",
//     [WebEngineView.CopyLinkToClipboard]: "link",
//     [WebEngineView.DownloadLinkToDisk]: "download",
//     [WebEngineView.CopyImageToClipboard]: "image",
//     [WebEngineView.CopyImageUrlToClipboard]: "link",
//     [WebEngineView.DownloadImageToDisk]: "download",
//     [WebEngineView.SavePage]: "save",
//     [WebEngineView.ViewSource]: "code"
// })
// 
// function actionIcon(actionId) {
//     const customIcon = actionIconOverrides[actionId];
// 
//     return customIcon !== undefined
//         ? customIcon
//         : contextView.action(actionId).iconName;
// }
// 
// function separatorBefore(groupIndex) {
//     if (!groupHasItems(groupIndex))
//         return false;
// 
//     for (var i = 0; i < groupIndex; ++i) {
//         if (groupHasItems(i))
//             return true;
//     }
// 
//     return false;
// }
// 
//     component EngineActionItem: CielMenuItem {
//         required property int actionId
// 
//         text: webContextMenu.contextView
//               ? webContextMenu.contextView.action(actionId).text
//               : ""
// 
//         icon: webContextMenu.actionIcon(actionId) // the built in icon name => webContextMenu.contextView.action(actionId).iconName
//               ?? ""
// 
//         enabled: webContextMenu.contextView
//                  ? webContextMenu.contextView.action(actionId).enabled
//                  : false
// 
//         onTriggered: webContextMenu.triggerContextAction(actionId)
//     }
// 
//     Repeater {
//         model: webContextMenu.navigationActions
// 
//         delegate: EngineActionItem {
//             required property int modelData
//             actionId: modelData
//         }
//     }
// 
//     CielMenuSeparator {
//         visible: webContextMenu.separatorBefore(1)
//     }
// 
//     CielMenuItem {
//         text: {
//             const selected = String(
//                 webContextMenu.contextRequest?.selectedText || ""
//             ).trim();
// 
//             const snippet = selected.substring(0, 24);
// 
//             return "Search " + browserSettings.engineLabel()
//                 + " for \"" + snippet
//                 + (selected.length > 24 ? "..." : "") + "\"";
//         }
// 
//         icon: "magnifying-glass"
//         visible: webContextMenu.hasSelectedText()
// 
// onTriggered: {
//     const selected = String(
//         webContextMenu.contextRequest?.selectedText || ""
//     ).trim();
// 
//     if (selected && webContextMenu.tabModel) {
//         webContextMenu.tabModel.addTab(
//             browserSettings.searchUrl(selected)
//         );
//     }
// 
//     webContextMenu.close();
// }
//     }
// 
//     CielMenuSeparator {
//         visible: webContextMenu.separatorBefore(2)
//     }
// 
//     Repeater {
//         model: webContextMenu.spellSuggestions
// 
//         delegate: CielMenuItem {
//             required property string modelData
// 
//             text: modelData
// 
//             onTriggered: {
//                 if (webContextMenu.contextView) {
//                     webContextMenu.contextView.replaceMisspelledWord(
//                         modelData
//                     );
//                 }
// 
//                 webContextMenu.close();
//             }
//         }
//     }
// 
//     CielMenuSeparator {
//         visible: webContextMenu.separatorBefore(3)
//     }
// 
//     Repeater {
//         model: webContextMenu.linkActions
// 
//         delegate: EngineActionItem {
//             required property int modelData
//             actionId: modelData
//         }
//     }
// 
//     CielMenuSeparator {
//         visible: webContextMenu.separatorBefore(4)
//     }
// 
//     CielMenuItem {
//         text: "Open image in new tab"
//         icon: "image"
//         visible: webContextMenu.isImageContext()
// 
//         onTriggered: {
//             const request = webContextMenu.contextRequest;
// 
//             if (request && request.mediaUrl && webContextMenu.tabModel) {
//                 webContextMenu.tabModel.addTab(request.mediaUrl);
//             }
// 
//             webContextMenu.close();
//         }
//     }
// 
//     Repeater {
//         model: webContextMenu.imageActions
// 
//         delegate: EngineActionItem {
//             required property int modelData
//             actionId: modelData
//         }
//     }
// 
//     CielMenuSeparator {
//         visible: webContextMenu.separatorBefore(5)
//     }
// 
//     CielMenuItem {
//         text: webContextMenu.contextRequest?.mediaType
//               === ContextMenuRequest.MediaTypeVideo
//               ? "Open video in new tab"
//               : "Open audio in new tab"
// 
//         icon: "play"
//         visible: webContextMenu.isVideoOrAudioContext()
// 
//         onTriggered: {
//             const request = webContextMenu.contextRequest;
// 
//             if (request && request.mediaUrl
//                     && workspaceContainer.wsTabModel) {
//                 workspaceContainer.wsTabModel.addTab(request.mediaUrl);
//             }
// 
//             webContextMenu.close();
//         }
//     }
// 
//     Repeater {
//         model: webContextMenu.mediaActions
// 
//         delegate: EngineActionItem {
//             required property int modelData
//             actionId: modelData
//         }
//     }
// 
//     CielMenuSeparator {
//         visible: webContextMenu.separatorBefore(6)
//     }
// 
//     CielMenuItem {
//         text: "Delete"
//         icon: "trash"
//         visible: webContextMenu.canDelete()
// 
//         onTriggered: {
//             if (webContextMenu.contextView) {
//                 webContextMenu.contextView.runJavaScript(
//                     "document.execCommand('delete')"
//                 );
//             }
// 
//             webContextMenu.close();
//         }
//     }
// 
//     Repeater {
//         model: webContextMenu.editActions
// 
//         delegate: EngineActionItem {
//             required property int modelData
//             actionId: modelData
//         }
//     }
// 
//     CielMenuSeparator {
//         visible: webContextMenu.separatorBefore(7)
//     }
// 
//     Repeater {
//         model: webContextMenu.richTextActions
// 
//         delegate: EngineActionItem {
//             required property int modelData
//             actionId: modelData
//         }
//     }
// 
//     CielMenuSeparator {
//         visible: webContextMenu.separatorBefore(8)
//     }
// 
//     Repeater {
//         model: webContextMenu.directionActions
// 
//         delegate: EngineActionItem {
//             required property int modelData
//             actionId: modelData
//         }
//     }
// 
//     CielMenuSeparator {
//         visible: webContextMenu.separatorBefore(9)
//     }
// 
//     Repeater {
//         model: webContextMenu.pageActions
// 
//         delegate: EngineActionItem {
//             required property int modelData
//             actionId: modelData
//         }
//     }
// }

    CielPopup {
        id: jsDialogPopup

        contentWidth: 380

        contentHeight: dialogColumn.implicitHeight + 40

        property var dialogRequest: null
        property string dialogMessage: ""
        property string dialogTitle: "Message"
        property int dialogType: 0
        property string dialogDefaultText: ""

        property bool _requestResolved: false

        onClosed: {
            if (dialogRequest && !_requestResolved) {
                dialogRequest.dialogReject();
            }
            dialogRequest = null;
            _requestResolved = false;
            promptInput.text = "";
        }

        ColumnLayout {
            id: dialogColumn
            anchors.fill: parent
            anchors.margins: 20
            spacing: 12

            Text {
                text: jsDialogPopup.dialogTitle
                font.pixelSize: 15
                font.weight: Font.DemiBold
                color: Theme.textPrimary
            }

            Text {
                text: jsDialogPopup.dialogMessage
                font.pixelSize: 13
                color: Theme.textPrimary
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                Layout.maximumHeight: 200
            }

            CielInput {
                id: promptInput
                visible: jsDialogPopup.dialogType === 2
                text: jsDialogPopup.dialogDefaultText
                Layout.fillWidth: true
                Layout.preferredHeight: 36
                placeholder: "Enter text..."

                onVisibleChanged: {
                    if (visible) {
                        Qt.callLater(function () {
                            if (promptInput.inputField) {
                                promptInput.inputField.forceActiveFocus();
                                promptInput.inputField.selectAll();
                            }
                        });
                    }
                }

                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        event.accepted = true;
                        okButton.onClicked();
                    }
                }
            }

            Item {
                Layout.fillHeight: true
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Layout.alignment: Qt.AlignRight

                CielButton {
                    id: cancelButton
                    text: "Cancel"
                    visible: jsDialogPopup.dialogType !== 0
                    primary: false

                    onClicked: {
                        if (jsDialogPopup.dialogRequest) {
                            jsDialogPopup._requestResolved = true;
                            jsDialogPopup.dialogRequest.dialogReject();
                        }
                        jsDialogPopup.close();
                    }
                }

                CielButton {
                    id: okButton
                    text: "OK"
                    primary: true

                    onClicked: {
                        if (jsDialogPopup.dialogRequest) {
                            jsDialogPopup._requestResolved = true;
                            if (jsDialogPopup.dialogType === 2) {
                                jsDialogPopup.dialogRequest.dialogAccept(promptInput.text);
                            } else {
                                jsDialogPopup.dialogRequest.dialogAccept();
                            }
                        }
                        jsDialogPopup.close();
                    }
                }
            }
        }
    }

    FileDialog {
        id: printDialog
        title: "Save page as PDF"
        fileMode: FileDialog.SaveFile
        nameFilters: ["PDF documents (*.pdf)"]

        property var printView: null

        onAccepted: {
            if (printView) {
                printView.printToPdf(window.localPathFromUrl(selectedFile));
            }
            printView = null;
        }
        onRejected: printView = null
    }

    FolderDialog {
        id: downloadFolderDialog
    
        onAccepted: {
            var p = window.pendingDownload;
            window.pendingDownload = null;
            if (!p)
                return;
            browserConfig.startDownloadToFolder(p.url, p.name,
                window.localPathFromUrl(selectedFolder), !window.isPrivate);
            tabRail.downloadsPopup.open();
        }
        onRejected: window.pendingDownload = null
    }

    Connections {
        target: webContainer.currentActiveView
        ignoreUnknownSignals: true
        function onPdfPrintingFinished(filePath, success) {
            if (!success)
                console.warn("[print] failed to write PDF:", filePath);
        }
    }

    FileDialog {
        id: saveDialog
        title: "Save page as"
        fileMode: FileDialog.SaveFile
        nameFilters: ["Web page, complete (*.html)", "Web page, HTML only (*.html)", "Web page, single file (*.mhtml)"]

        property var saveView: null

        onAccepted: {
            if (!saveView)
                return;
            var formats = [WebEngineDownloadRequest.CompleteHtmlSaveFormat, WebEngineDownloadRequest.SingleHtmlSaveFormat, WebEngineDownloadRequest.MimeHtmlSaveFormat];
            var idx = selectedNameFilter.index;
            var path = window.localPathFromUrl(selectedFile);

            var wantExt = idx === 2 ? ".mhtml" : ".html";
            if (!/\.(html?|mhtml)$/i.test(path))
                path += wantExt;

            var slash = path.lastIndexOf("/");
            windowManager.pendingSave = {
                dir: path.substring(0, slash),
                name: path.substring(slash + 1),
                format: formats[idx]
            };
            saveView.triggerWebAction(WebEngineView.SavePage);
            saveView = null;
        }
        onRejected: saveView = null
    }

    Shortcut {
        sequence: "Ctrl+S"
        onActivated: window.savePageCurrent()
    }

    CielPopup {
        id: translatePopup
        contentWidth: 360
        contentHeight: 190

        property string targetUrl: ""
        property var targetView: null

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 24
            spacing: 16

            Text {
                text: "Translate Page"
                font.pixelSize: 17
                font.weight: Font.DemiBold
                color: Theme.textPrimary
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Text {
                    text: "Translate to:"
                    font.pixelSize: 13
                    font.weight: Font.Medium
                    color: Theme.textPrimary
                    Layout.alignment: Qt.AlignVCenter
                }

                CielSelect {
                    id: translateSelect
                    Layout.fillWidth: true
                    model: window.translateLanguages.map(function (l) {
                        return l.name;
                    })
                    currentIndex: 0
                }
            }

            Item {
                Layout.fillHeight: true
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Item {
                    Layout.fillWidth: true
                }

                CielButton {
                    text: "Cancel"
                    onClicked: translatePopup.close()
                }

                CielButton {
                    text: "Translate"
                    primary: true
                    onClicked: {
                        var lang = window.translateLanguages[translateSelect.currentIndex].code;
                        if (translatePopup.targetView)
                            translatePopup.targetView.url = window.translateUrl(translatePopup.targetUrl, lang);
                        translatePopup.targetView = null;
                        translatePopup.close();
                    }
                }
            }
        }
    }

    Shortcut {
        sequence: "Ctrl+P"
        onActivated: window.printCurrentPage()
    }

    onClosing: function (close) {
        if (!allowClose && browserSettings.confirmClose) {
            var model = workspaceModel.tabModel(workspaceModel.currentWorkspaceId);
            if (model && model.count > 1) {
                close.accepted = false;
                closeConfirmPopup.open();
                return;
            }
        }
        if (windowManager)
            windowManager.windowClosed(window);
    }
    onActiveChanged: if (active && windowManager)
        windowManager.currentWindow = window

    CielPopup {
        id: closeConfirmPopup
        contentWidth: 360
        contentHeight: 168

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 20
            spacing: 14

            Text {
                text: "Close this window?"
                font.pixelSize: 16
                font.weight: Font.DemiBold
                color: Theme.textPrimary
            }

            Text {
                text: "More than one tab is still open."
                font.pixelSize: 13
                color: Theme.textSecondary
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
            }

            Item {
                Layout.fillHeight: true
            }

            RowLayout {
                Layout.alignment: Qt.AlignRight
                spacing: 8

                CielButton {
                    text: "Cancel"
                    onClicked: closeConfirmPopup.close()
                }

                CielButton {
                    text: "Close"
                    primary: true
                    onClicked: {
                        window.allowClose = true;
                        closeConfirmPopup.close();
                        window.close();
                    }
                }
            }
        }
    }

    Connections {
        target: tabRail
        function onCollapsedChanged() {
            if (browserSettings.sidebarCollapsed !== tabRail.collapsed)
                browserSettings.sidebarCollapsed = tabRail.collapsed;
        }
    }

    Connections {
        target: browserSettings
        function onSidebarCollapsedChanged() {
            if (tabRail.collapsed !== browserSettings.sidebarCollapsed)
                tabRail.collapsed = browserSettings.sidebarCollapsed;
        }
        function onSpellCheckEnabledChanged() {
            window.applyProfileSettings();
        }
        function onUserAgentPresetChanged() {
            window.applyProfileSettings();
            if (!window.profileReady)
                return;
            var v = webContainer.currentActiveView;
            if (v && v.visible && v.reload)
                v.reload();
        }
    }

    Component.onCompleted: {
        tabRail.collapsed = browserSettings.sidebarCollapsed;
        Qt.callLater(function () {
            window.applyProfileSettings();
            window.profileReady = true;
        });
    }

    Shortcut {
        sequence: "Ctrl+T"
        onActivated: window.openLocation("new")
    }
    Shortcut {
        sequence: "Ctrl+,"
        onActivated: window.openSettings()
    }
    Shortcut {
        sequence: "Ctrl+N"
        onActivated: window.windowManager.openWindow({
            privateMode: window.isPrivate
        })
    }
    Shortcut {
        sequence: "Ctrl+Shift+N"
        onActivated: window.windowManager.openWindow({
            privateMode: true
        })
    }
    Shortcut {
        sequence: "Ctrl+Shift+O"
        onActivated: openBookmarksTab()
    }
    Shortcut {
        sequence: "Ctrl+Shift+T"
        onActivated: window.restoreClosedTab()
    }
    Shortcut {
        sequence: "Ctrl+H"
        onActivated: window.openHistoryTab()
    }
    Shortcut {
        sequence: "Ctrl+J"
        onActivated: tabRail.downloadsPopup.open()
    }
    Shortcut {
        sequence: "Ctrl+Q"
        onActivated: Qt.quit()
    }
    Shortcut {
        sequence: "Ctrl+R"
        onActivated: webContainer.currentActiveView.reload()
    }
    Shortcut {
        sequence: "Ctrl+B"
        onActivated: tabRail.collapsed = !tabRail.collapsed
    }
}
