import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.SystemTray

ShellRoot {
    property var now: new Date()
    property var workspaces: []
    property var clients: []
    property string activeWindowAddress: ""
    property int activeWorkspace: 1
    property real mediaPosition: 0
    property real mediaLength: 0
    property string mediaPlayer: ""
    property string mediaTitle: ""
    property string mediaArtist: ""
    property string mediaAlbum: ""
    property string netSpeedText: "NET --"
    property string cpuText: "CPU --"
    property string fcitxText: "󰌌 --"
    property string mediaText: ""
    property string mediaTooltip: "No active player"
    property bool mediaPlaying: false
    property bool notificationActive: false
    property string notificationApp: ""
    property string notificationSummary: ""
    property string notificationBody: ""
    property var notificationStringValues: []
    property var spectrumValues: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    property string networkText: "Network: offline"
    property string bluetoothText: "󰂲 off"
    property string volumeText: "󰕾 --"
    property bool volumeMuted: false
    property string batteryText: "󰁹 --"
    property bool batteryPresent: true   // false on machines without a battery → module hidden
    property color batteryColor: "#b7bdd1"
    property var trayIconMapping: ({})
    property string desktopTheme: "dark"
    property bool barWorkspaceVisible: true
    property bool barClockVisible: true
    property bool barNetVisible: true
    property bool barCpuVisible: true
    property bool barFcitxVisible: true
    property bool barNetworkVisible: true
    property bool barBluetoothVisible: true
    property bool barVolumeVisible: true
    property bool barBatteryVisible: true
    property bool barTrayVisible: true

    readonly property string fontFamily: "FiraCode Nerd Font Propo"
    readonly property bool lightTheme: desktopTheme === "light"
    readonly property color foreground: lightTheme ? "#202432" : "#dfe2ee"
    readonly property color muted: lightTheme ? "#667085" : "#9aa1b5"
    readonly property color blue: lightTheme ? "#3569c8" : "#7aa2f7"
    readonly property color green: lightTheme ? "#3d7f3f" : "#9ece6a"
    readonly property color yellow: lightTheme ? "#a26210" : "#e0af68"
    readonly property color red: lightTheme ? "#ba3046" : "#f7768e"

    // Load SNI pixmap icon mapping once at startup
    Process {
        id: sniIconProcess
        command: ["cat", "/home/ppqwqqq/.config/quickshell/hyprbar/sni-icons.json"]
        running: true
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                try {
                    trayIconMapping = JSON.parse(text)
                    console.log("SNI icon mapping loaded:", Object.keys(trayIconMapping).length, "entries")
                } catch(e) {
                    console.warn("SNI icon mapping parse error:", e)
                }
                sniIconProcess.running = false
            }
        }
    }

    function formatTime(seconds) {
        seconds = Math.max(0, Math.floor(Number(seconds) || 0))
        const hours = Math.floor(seconds / 3600)
        const minutes = Math.floor((seconds % 3600) / 60)
        const secs = seconds % 60
        return hours > 0 ? hours + ":" + String(minutes).padStart(2, "0") + ":" + String(secs).padStart(2, "0") : minutes + ":" + String(secs).padStart(2, "0")
    }

    function calendarText(date) {
        const year = date.getFullYear()
        const month = date.getMonth()
        const firstDay = new Date(year, month, 1).getDay()
        const daysInMonth = new Date(year, month + 1, 0).getDate()
        const today = date.getDate()
        const headers = ["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"]
        let result = Qt.formatDateTime(date, "MMMM yyyy") + "\n"
        result += headers.join(" ") + "\n"
        for (let i = 0; i < firstDay; ++i)
            result += "   "
        for (let day = 1; day <= daysInMonth; ++day) {
            const label = String(day).padStart(2, " ")
            result += day === today ? "[" + label.trim() + "]" : " " + label + " "
            if ((firstDay + day) % 7 === 0)
                result += "\n"
            else
                result += " "
        }
        return result.trim()
    }

    function updateMediaText() {
        if (!mediaPlayer) {
            mediaText = ""
            mediaTooltip = "No active player"
            return
        }
        const rings = ["○", "◔", "◑", "◕", "●"]
        const fraction = mediaLength > 0 ? Math.max(0, Math.min(1, mediaPosition / mediaLength)) : 0
        const ring = mediaLength > 0 ? rings[Math.min(4, Math.floor(fraction * 5))] : "◷"
        mediaText = ring + "  " + formatTime(mediaPosition) + (mediaLength > 0 ? " / " + formatTime(mediaLength) : "")
        mediaTooltip = mediaTitle || "Unknown title"
        if (mediaArtist)
            mediaTooltip += "\n" + mediaArtist
        if (mediaAlbum)
            mediaTooltip += " · " + mediaAlbum
        mediaTooltip += "\n" + mediaPlayer + " · " + (mediaPlaying ? "▶ Playing" : "⏸ Paused")
        if (mediaLength > 0)
            mediaTooltip += "\n" + formatTime(mediaPosition) + " / " + formatTime(mediaLength)
    }

    function workspaceInfo(id) {
        for (let i = 0; i < workspaces.length; ++i) {
            if (Number(workspaces[i].id) === id)
                return workspaces[i]
        }
        return null
    }

    function workspaceClients(id) {
        const result = []
        for (let i = 0; i < clients.length; ++i) {
            if (Number(clients[i].workspaceId) === id)
                result.push(clients[i])
        }
        return result
    }

    function clientIcon(client) {
        const name = String(client.class || client.initialClass || "").trim().toLowerCase()
        if (name === "firefox" || name.indexOf("firefox") >= 0)
            return "󰈹"
        if (name === "thunar" || name.indexOf("thunar") >= 0)
            return "󰉋"
        if (name === "alacritty" || name.indexOf("alacritty") >= 0 || name === "kitty" || name.indexOf("kitty") >= 0)
            return "󰆍"
        if (name === "code" || name.indexOf("code") >= 0)
            return "󰨞"
        if (name === "microsoft-edge" || name.indexOf("edge") >= 0)
            return "󰇩"
        if (name === "org.gnome.nautilus" || name.indexOf("nautilus") >= 0)
            return "󰉋"
        if (name.indexOf("mihomo-party") >= 0)
            return "󰒒"
        if (name.indexOf("wechat") >= 0 || name.indexOf("weixin") >= 0)
            return "󰘅"
        return ""
    }

    function clientFallback(client) {
        const glyphs = ["󰆍", "󰖟", "󰊠"]
        const key = String(client.class || client.initialClass || client.address || "")
        let hash = 0
        for (let i = 0; i < key.length; ++i)
            hash = (hash * 31 + key.charCodeAt(i)) >>> 0
        return glyphs[hash % glyphs.length]
    }

    function focusClient(address) {
        run("/home/ppqwqqq/.config/waybar/hyipc.sh 'dispatch hl.dsp.focus({ window = \\\"address:" + address + "\\\" })'")
    }

    function trigger(process) {
        if (!process.running)
            process.running = true
    }

    function applyDesktopState(text) {
        const lines = String(text || "").split("\n")
        const values = {}
        for (let i = 0; i < lines.length; ++i) {
            const line = lines[i].trim()
            const separator = line.indexOf("=")
            if (separator > 0)
                values[line.slice(0, separator)] = line.slice(separator + 1)
        }
        desktopTheme = values.theme === "light" ? "light" : "dark"
        barWorkspaceVisible = values.bar_workspace !== "0"
        barClockVisible = values.bar_clock !== "0"
        barNetVisible = values.bar_net !== "0"
        barCpuVisible = values.bar_cpu !== "0"
        barFcitxVisible = values.bar_fcitx !== "0"
        barNetworkVisible = values.bar_network !== "0"
        barBluetoothVisible = values.bar_bluetooth !== "0"
        barVolumeVisible = values.bar_volume !== "0"
        barBatteryVisible = values.bar_battery !== "0"
        barTrayVisible = values.bar_tray !== "0"
    }

    function refreshDesktopState() {
        trigger(desktopStateProcess)
    }

    function clearSpectrum() {
        spectrumValues = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    }

    function updateSpectrum(frame) {
        const fields = String(frame || "").trim().split(";")
        if (fields.length < 20)
            return
        const values = []
        for (let i = 0; i < 20; ++i)
            values.push(Math.max(0, Math.min(1, (Number(fields[i]) || 0) / 100)))
        spectrumValues = values
    }

    function spectrumValueAt(index, count) {
        if (!spectrumValues || spectrumValues.length === 0)
            return 0
        const sourcePosition = count <= 1 ? 0 : index * (spectrumValues.length - 1) / (count - 1)
        const lower = Math.floor(sourcePosition)
        const upper = Math.min(spectrumValues.length - 1, lower + 1)
        const fraction = sourcePosition - lower
        const value = Number(spectrumValues[lower] || 0) * (1 - fraction) + Number(spectrumValues[upper] || 0) * fraction
        return Math.max(0, Math.min(1, Math.pow(Math.max(0, value), 0.65) * 1.35))
    }

    function setSpectrumProcessState() {
        const shouldRun = mediaPlayer.length > 0 && mediaPlaying
        if (shouldRun) {
            if (!spectrumProcess.running)
                spectrumProcess.running = true
        } else {
            if (spectrumProcess.running)
                spectrumProcess.running = false
            clearSpectrum()
        }
    }

    function run(command) {
        commandRunner.running = false
        commandRunner.command = ["sh", "-c", command + " >/dev/null 2>&1 &"]
        commandRunner.running = true
    }

    function shellQuote(value) {
        return "'" + String(value || "").replace(/'/g, "'\\''") + "'"
    }

    function mediaCommand(action, argument) {
        if (!mediaPlayer)
            return ""
        let command = "playerctl --player " + shellQuote(mediaPlayer) + " " + action
        if (argument !== undefined)
            command += " " + argument
        return command
    }

    Timer {
        id: notificationTimer
        interval: 5000
        repeat: false
        onTriggered: {
            notificationActive = false
            notificationApp = ""
            notificationSummary = ""
            notificationBody = ""
        }
    }

    Process {
        id: notificationProcess
        command: ["sh", "-c", "dbus-monitor --session \"interface='org.freedesktop.Notifications',member='Notify'\""]
        running: true
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: function(line) {
                const valueMatch = String(line).match(/^\s*string\s+"(.*)"$/)
                if (String(line).indexOf("method call") >= 0) {
                    notificationStringValues = []
                    return
                }
                if (!valueMatch)
                    return
                let value = valueMatch[1]
                notificationStringValues.push(value)
                if (notificationStringValues.length === 4) {
                    notificationApp = String(notificationStringValues[0] || "Notification")
                    notificationSummary = String(notificationStringValues[2] || "")
                    notificationBody = String(notificationStringValues[3] || "").replace(/[\r\n]+/g, " ").trim()
                    notificationActive = true
                    notificationTimer.restart()
                }
            }
        }
    }

    Timer {
        interval: 1500
        repeat: true
        running: true
        onTriggered: refreshDesktopState()
    }

    Process {
        id: desktopStateProcess
        command: ["sh", "-c", "cat /home/ppqwqqq/.config/hypr/desktop-state.conf 2>/dev/null"]
        running: true
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                applyDesktopState(text)
                desktopStateProcess.running = false
            }
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: true
        onTriggered: {
            now = new Date()
            if (mediaPlaying && mediaLength > 0)
                mediaPosition = Math.min(mediaLength, mediaPosition + 1)
            updateMediaText()
            setSpectrumProcessState()
            trigger(mediaProcess)
            trigger(workspaceProcess)
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: true
        onTriggered: {
            trigger(cpuProcess)
            trigger(netSpeedProcess)
        }
    }

    Timer {
        interval: 2000
        repeat: true
        running: true
        onTriggered: {
            trigger(fcitxProcess)
            trigger(networkProcess)
            trigger(bluetoothProcess)
            trigger(volumeProcess)
            trigger(batteryProcess)
        }
    }

    Process {
        id: commandRunner
        running: false
        stdout: StdioCollector { waitForEnd: true }
        stderr: StdioCollector { waitForEnd: true }
    }

    Process {
        id: cpuProcess
        command: ["/home/ppqwqqq/.config/waybar/cpu-cores.py"]
        running: true
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                cpuText = text.trim() || "CPU --"
                cpuProcess.running = false
            }
        }
    }

    Process {
        id: netSpeedProcess
        command: ["/home/ppqwqqq/.config/waybar/net-speed.py"]
        running: true
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                netSpeedText = text.trim() || "NET --"
                netSpeedProcess.running = false
            }
        }
    }

    Process {
        id: fcitxProcess
        command: ["fcitx5-remote", "-n"]
        running: true
        stdout: StdioCollector { waitForEnd: true; onStreamFinished: { fcitxText = "󰌌 " + (text.trim() || "--"); fcitxProcess.running = false } }
    }

    Process {
        id: workspaceProcess
        command: ["sh", "-c", "hyprctl -j workspaces; printf '\\n---CLIENTS---\\n'; hyprctl -j clients; printf '\\n---ACTIVE---\\n'; hyprctl -j activeworkspace; printf '\\n---WINDOW---\\n'; hyprctl -j activewindow"]
        running: true
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                try {
                    const parts = text.trim().split(/\n---(CLIENTS|ACTIVE|WINDOW)---\n/)
                    const parsed = JSON.parse(parts[0])
                    const clientData = parts.length > 1 ? JSON.parse(parts[2]) : []
                    const active = parts.length > 3 ? JSON.parse(parts[4]) : null
                    const activeWindow = parts.length > 5 ? JSON.parse(parts[6]) : null
                    const normalized = []
                    for (let i = 0; i < parsed.length; ++i) {
                        const id = Number(parsed[i].id)
                        if (id > 0)
                            normalized.push({ id: id, windows: Number(parsed[i].windows) || 0, name: String(parsed[i].name || id) })
                    }
                    const normalizedClients = []
                    for (let i = 0; i < clientData.length; ++i) {
                        const workspaceId = Number(clientData[i].workspace && clientData[i].workspace.id)
                        const address = String(clientData[i].address || "")
                        if (address)
                            normalizedClients.push({
                                workspaceId: workspaceId,
                                workspaceName: String(clientData[i].workspace && clientData[i].workspace.name || ""),
                                address: address,
                                class: String(clientData[i].class || ""),
                                initialClass: String(clientData[i].initialClass || ""),
                                title: String(clientData[i].title || ""),
                                active: Boolean(clientData[i].focusHistoryID === 0),
                            })
                    }
                    workspaces = normalized
                    clients = normalizedClients
                    if (active && Number(active.id) > 0)
                        activeWorkspace = Number(active.id)
                    if (activeWindow && activeWindow.address)
                        activeWindowAddress = String(activeWindow.address)
                } catch (_) { }
                workspaceProcess.running = false
            }
        }
    }

    Process {
        id: mediaProcess
        command: ["sh", "-c", "playerctl metadata --format '{{status}}|{{position}}|{{mpris:length}}|{{playerName}}|{{xesam:title}}|{{xesam:artist}}|{{xesam:album}}|{{mpris:artUrl}}' 2>/dev/null"]
        running: true
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const fields = text.trim().split("|")
                if (fields.length < 8 || !fields[0]) {
                    mediaPlayer = ""
                    mediaPlaying = false
                    mediaPosition = 0
                    mediaLength = 0
                    mediaTitle = ""
                    mediaArtist = ""
                    mediaAlbum = ""
                    mediaArtUrl = ""
                    updateMediaText()
                    setSpectrumProcessState()
                    mediaProcess.running = false
                    return
                }
                mediaPlaying = fields[0] === "Playing"
                mediaPosition = Math.max(0, (Number(fields[1]) || 0) / 1000000)
                mediaLength = Math.max(0, (Number(fields[2]) || 0) / 1000000)
                mediaPosition = mediaLength > 0 ? Math.min(mediaPosition, mediaLength) : mediaPosition
                mediaPlayer = fields[3] || "player"
                mediaTitle = fields[4] || "Unknown title"
                mediaArtist = fields[5] || ""
                mediaAlbum = fields[6] || ""
                mediaArtUrl = fields[7] || ""
                updateMediaText()
                setSpectrumProcessState()
                mediaProcess.running = false
            }
        }
    }

    Process {
        id: spectrumProcess
        command: ["sh", "-c", "cfg=$(mktemp); trap 'rm -f \"$cfg\"' EXIT; sink=$(pactl get-default-sink 2>/dev/null); [ -n \"$sink\" ] || exit 0; { printf '%s\\n' '[general]' 'bars = 20' 'framerate = 40' 'autosens = 1' '[input]' 'method = pulse' \"source = ${sink}.monitor\" '[output]' 'method = raw' 'raw_target = /dev/stdout' 'data_format = ascii' 'ascii_max_range = 100'; } > \"$cfg\"; exec cava -p \"$cfg\""]
        running: false
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: function(data) { updateSpectrum(data) }
        }
    }

    Process {
        id: networkProcess
        command: ["sh", "-c", "dev=$(ip -o -4 addr show scope global up 2>/dev/null | awk '{print $2; exit}'); if [ -n \"$dev\" ]; then ip=$(ip -o -4 addr show dev \"$dev\" scope global 2>/dev/null | awk '{print $4}' | cut -d/ -f1 | head -1); [ -n \"$ip\" ] && printf '%s: %s' \"$dev\" \"$ip\" || printf '%s: offline' \"$dev\"; else printf 'Network: offline'; fi"]
        running: true
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                networkText = text.trim() || "Network: offline"
                networkProcess.running = false
            }
        }
    }

    Process {
        id: bluetoothProcess
        command: ["sh", "-c", "bluetoothctl show 2>/dev/null | grep -q 'Powered: yes' || { printf '󰂲 off'; exit; }; device=$(bluetoothctl devices Connected 2>/dev/null | head -1 | cut -d' ' -f3-); [ -n \"$device\" ] && printf '󰂱 %s' \"$device\" || printf '󰂯 on'"]
        running: true
        stdout: StdioCollector { waitForEnd: true; onStreamFinished: { bluetoothText = text.trim() || "󰂲 off"; bluetoothProcess.running = false } }
    }

    Process {
        id: volumeProcess
        command: ["sh", "-c", "mute=$(pactl get-sink-mute @DEFAULT_SINK@ 2>/dev/null | awk '{print $2}'); vol=$(pactl get-sink-volume @DEFAULT_SINK@ 2>/dev/null | grep -o '[0-9]*%' | head -1); [ \"$mute\" = yes ] && printf '󰖁 muted' || printf '󰕾 %s' \"${vol:---}\""]
        running: true
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                volumeText = text.trim() || "󰕾 --"
                volumeMuted = volumeText.indexOf("muted") >= 0
                volumeProcess.running = false
            }
        }
    }

    Process {
        id: batteryProcess
        command: ["sh", "-c", "for b in /sys/class/power_supply/BAT*; do [ -e \"$b\" ] || exit 0; cap=$(cat \"$b/capacity\" 2>/dev/null) || exit 0; status=$(cat \"$b/status\" 2>/dev/null); [ \"$status\" = Charging ] && icon='󰂄' || icon='󰁹'; printf '%s %s%%' \"$icon\" \"$cap\"; exit 0; done"]
        running: true
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const t = text.trim()
                if (!t) {
                    // No battery on this machine (desktop / plugged adapter
                    // without power_supply BAT*): hide the module for good.
                    batteryPresent = false
                } else {
                    batteryText = t
                    const match = batteryText.match(/(\d+)%/)
                    const capacity = match ? Number(match[1]) : 100
                    batteryColor = capacity <= 15 ? red : capacity <= 30 ? yellow : "#b7bdd1"
                }
                batteryProcess.running = false
            }
        }
    }

    component Module: Rectangle {
        id: module
        property string label: ""
        property string tip: ""
        property color labelColor: foreground
        property bool hoverEnabled: true
        property bool calendarPopup: false
        property bool detailPopup: false
        property string popupText: ""
        readonly property bool hovered: pointer.hovered
        implicitWidth: moduleLabel.implicitWidth + 18
        implicitHeight: 28
        radius: 10
        color: pointer.hovered && hoverEnabled ? "#1affffff" : "#08161b2a"
        border.width: pointer.hovered && hoverEnabled ? 1 : 1
        border.color: pointer.hovered && hoverEnabled ? "#668be9fd" : "#334e5d78"

        Text {
            id: moduleLabel
            anchors.centerIn: parent
            text: module.label
            color: module.labelColor
            font.family: fontFamily
            font.pixelSize: 13
        }

        HoverHandler { id: pointer }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            required property var modelData
            id: barWindow
            screen: modelData
            color: "transparent"
            implicitHeight: 36
            anchors { top: true; left: true; right: true }
            margins { top: 6; left: 10; right: 10 }
            exclusiveZone: 0
            aboveWindows: true
            WlrLayershell.namespace: "quickshell-bar"
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

                    Row {
                        id: leftModules
                        visible: barWorkspaceVisible || barClockVisible
                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 3

                    Repeater {
                    model: [1, 2, 3, 4, 5, 6]
                    delegate: Rectangle {
                        visible: barWorkspaceVisible
                        required property int modelData
                        readonly property var state: workspaceInfo(modelData)
                        readonly property var apps: workspaceClients(modelData)
                        readonly property bool active: activeWorkspace === modelData
                        readonly property bool occupied: apps.length > 0 || (state && state.windows > 0)
                        readonly property int maxIcons: 4
                        width: 28 + Math.min(apps.length, maxIcons) * 22
                        height: 28
                        radius: 10
                        color: active ? blue : workspacePointer.hovered ? "#1affffff" : "#08161b2a"
                        border.width: 1
                        border.color: active ? "#b8d2ff" : workspacePointer.hovered ? "#668be9fd" : "#334e5d78"

                        Behavior on color {
                            ColorAnimation { duration: 360; easing.type: Easing.InOutCubic }
                        }
                        Behavior on border.color {
                            ColorAnimation { duration: 360; easing.type: Easing.InOutCubic }
                        }

                        Row {
                            id: workspaceContent
                            anchors.centerIn: parent
                            spacing: 4

                            Text {
                                text: modelData
                                color: active ? "#1a1b26" : occupied ? "#c0caf5" : muted
                                font.family: fontFamily
                                font.pixelSize: 13
                                anchors.verticalCenter: parent.verticalCenter
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter

                                Behavior on color {
                                    ColorAnimation { duration: 360; easing.type: Easing.InOutCubic }
                                }
                            }

                            Repeater {
                                model: apps.slice(0, maxIcons)
                                delegate: Rectangle {
                                    required property var modelData
                                    width: 20
                                    height: 28
                                    radius: 8
                                    color: "transparent"
                                    anchors.verticalCenter: parent.verticalCenter

                                    HoverHandler { id: appPointer }

                                    Rectangle {
                                        id: appHighlight
                                        anchors.fill: parent
                                        anchors.margins: 2
                                        radius: 6
                                        color: modelData.address === activeWindowAddress ? "#fff0b3" : appPointer.hovered ? "#26ffffff" : "transparent"
                                        border.width: modelData.address === activeWindowAddress || appPointer.hovered ? 1 : 0
                                        border.color: modelData.address === activeWindowAddress ? "#fff7d6" : "#55ffffff"

                                        Behavior on color {
                                            ColorAnimation { duration: 160; easing.type: Easing.OutCubic }
                                        }
                                        Behavior on border.color {
                                            ColorAnimation { duration: 160; easing.type: Easing.OutCubic }
                                        }
                                        Behavior on border.width {
                                            NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
                                        }
                                    }

                                    Text {
                                        id: appIcon
                                        anchors.centerIn: parent
                                        text: clientIcon(modelData) || clientFallback(modelData)
                                        color: modelData.address === activeWindowAddress ? "#1a1b26" : "#8be9fd"
                                        font.family: "FiraCode Nerd Font Mono"
                                        font.pixelSize: 16
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                        scale: modelData.address === activeWindowAddress ? 1.08 : 1.0

                                        Behavior on color {
                                            ColorAnimation { duration: 160; easing.type: Easing.OutCubic }
                                        }
                                        Behavior on scale {
                                            NumberAnimation { duration: 180; easing.type: Easing.OutBack }
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        acceptedButtons: Qt.LeftButton
                                        onClicked: focusClient(modelData.address)
                                    }
                                }
                            }
                        }

                        HoverHandler { id: workspacePointer }
                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton
                            onClicked: run("/home/ppqwqqq/.config/waybar/hyipc.sh 'dispatch hl.dsp.focus({ workspace = \"" + modelData + "\" })'")
                            onWheel: function(wheel) {
                                run("/home/ppqwqqq/.config/waybar/hyipc.sh 'dispatch hl.dsp.focus({ workspace = \"e" + (wheel.angleDelta.y > 0 ? "+1" : "-1") + "\" })'")
                                wheel.accepted = true
                            }
                        }
                    }
                }

                Module {
                    visible: barClockVisible
                    id: clockModule
                    label: "󰥔 " + Qt.formatDateTime(now, "dddd, yyyy-MM-dd HH:mm:ss")
                    labelColor: "#d8b4fe"
                }
            }

            // Tray icons: between left modules and right modules
            Row {
                id: trayContainer
                anchors.left: leftModules.right
                anchors.leftMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                visible: barTrayVisible

                Repeater {
                    model: SystemTray.items

                    delegate: Rectangle {
                        id: trayButton
                        required property var modelData
                        width: 26
                        height: 28
                        radius: 8
                        color: trayPointer.hovered ? "#1affffff" : "#08161b2a"
                        border.width: 1
                        border.color: trayPointer.hovered ? "#668be9fd" : "#334e5d78"

                        readonly property string trayIconSource: {
                            var src = modelData.icon || ""
                            // Pixmap-only items: use sni-proxy PNG mapping
                            if (src.indexOf("image://qspixmap/") === 0) {
                                var mapped = trayIconMapping[modelData.id]
                                if (mapped) return "file://" + mapped
                            }
                            // Also check mapping by item id (for IconName items)
                            var byId = trayIconMapping[modelData.id]
                            if (byId) return "file://" + byId
                            return src
                        }
                        // Fallback when primary icon fails to load
                        property string trayIconFallback: {
                            var src = modelData.icon || ""
                            if (src.indexOf("input-keyboard-symbolic") >= 0) return "image://icon/input-keyboard"
                            if (src.indexOf("input-keyboard") >= 0) return "image://icon/preferences-desktop-keyboard"
                            return ""
                        }

                        Image {
                            id: trayIcon
                            anchors.centerIn: parent
                            width: 18
                            height: 18
                            fillMode: Image.PreserveAspectFit
                            source: trayButton.trayIconSource
                            sourceSize.width: 18
                            sourceSize.height: 18
                            visible: status === Image.Ready
                            onStatusChanged: {
                                if (status === Image.Error && trayButton.trayIconFallback) {
                                    source = trayButton.trayIconFallback
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: trayIcon.status !== Image.Ready
                            text: "󰒓"
                            color: foreground
                            font.family: "FiraCode Nerd Font Mono"
                            font.pixelSize: 16
                        }

                        HoverHandler { id: trayPointer }

                        // Custom tooltip below the icon
                        Rectangle {
                            id: trayTooltip
                            property string tipText: modelData.title || modelData.tooltipTitle || modelData.id || ""
                            visible: trayPointer.hovered && tipText.length > 0
                            opacity: visible ? 1 : 0
                            x: (parent.width - width) / 2
                            y: parent.height + 6
                            width: tooltipLabel.implicitWidth + 16
                            height: tooltipLabel.implicitHeight + 10
                            radius: 6
                            color: "#e01a1b26"
                            border.width: 1
                            border.color: "#334d5878"
                            z: 100

                            Behavior on opacity {
                                NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                            }

                            Text {
                                id: tooltipLabel
                                anchors.centerIn: parent
                                text: trayTooltip.tipText
                                color: "#dfe2ee"
                                font.family: fontFamily
                                font.pixelSize: 12
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: function(mouse) {
                                if (mouse.button === Qt.RightButton)
                                    modelData.secondaryActivate()
                                else
                                    modelData.activate()
                            }
                        }
                    }
                }
            }

            Row {
                id: rightModules
                anchors.right: parent.right
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3

                Module { visible: barNetVisible; label: netSpeedText; tip: "Network transfer speed"; labelColor: green }
                Module { visible: barCpuVisible; label: cpuText; tip: "CPU core utilization"; labelColor: blue }
                Module {
                    visible: barFcitxVisible
                    label: fcitxText
                    tip: "Input method — click to open Fcitx configuration"
                    labelColor: "#bb9af7"
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton
                        onClicked: run("fcitx5-configtool")
                    }
                }
                Module {
                    visible: barNetworkVisible
                    label: networkText; tip: "Network interface and IP address"
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: function(mouse) { run(mouse.button === Qt.RightButton ? "nm-connection-editor" : "/home/ppqwqqq/.config/hypr/netpanel.py") }
                    }
                }
                Module {
                    visible: barBluetoothVisible
                    label: bluetoothText; tip: "Left click: Bluetooth panel\nRight click: Bluetooth manager"
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: function(mouse) { run(mouse.button === Qt.RightButton ? "blueman-manager" : "/home/ppqwqqq/.config/hypr/btpanel.py") }
                    }
                }
                Module {
                    visible: barVolumeVisible
                    label: volumeText; tip: "Left click: volume panel\nRight click: pavucontrol"; labelColor: volumeMuted ? muted : foreground
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: function(mouse) { run(mouse.button === Qt.RightButton ? "pavucontrol" : "/home/ppqwqqq/.config/hypr/volpanel.py") }
                    }
                }
                Module {
                    visible: barBatteryVisible && batteryPresent
                    label: batteryText; tip: "Battery"; labelColor: batteryColor
                }
            }
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
                required property var modelData
                id: mediaCapsuleWindow
                readonly property bool expanded: capsuleHover.hovered
                screen: modelData
                color: "transparent"
                implicitWidth: 460
                implicitHeight: 54
                anchors { top: true; left: true }
                margins {
                    top: 0
                    left: Math.max(0, (modelData.width - implicitWidth) / 2)
                }
                exclusiveZone: 0
                aboveWindows: true
                visible: mediaPlayer.length > 0 || notificationActive
                WlrLayershell.namespace: "quickshell-media-capsule"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

                Rectangle {
                    id: capsule
                    width: mediaCapsuleWindow.expanded ? 448 : 324
                    height: 40
                    anchors.centerIn: parent
                    radius: height / 2
                    clip: true
                    color: capsuleMouse.containsMouse ? "#e61b1e2b" : "#d9161824"
                    border.width: 1
                    border.color: "#334d5878"
                    opacity: mediaPlayer.length > 0 || notificationActive ? 1 : 0
                    scale: mediaPlayer.length > 0 || notificationActive ? 1 : 0.92
                    readonly property real progressRatio: mediaLength > 0
                        ? Math.max(0, Math.min(1, mediaPosition / mediaLength))
                        : 0
                    readonly property real audioLevel: mediaPlaying
                        ? Math.max(0.12, Math.min(1, spectrumValueAt(10, 20)))
                        : 0.12
                    readonly property int outlineSegmentCount: 144

                    function outlinePoint(index, count) {
                        const inset = 5
                        const w = width - inset * 2
                        const h = height - inset * 2
                        const r = Math.min(height / 2 - inset, 12)
                        const straightW = Math.max(1, w - 2 * r)
                        const straightH = Math.max(1, h - 2 * r)
                        const perimeter = 2 * straightW + 2 * straightH + 2 * Math.PI * r
                        let distance = (index / count) * perimeter
                        let x = 0
                        let y = 0

                        if (distance < straightW) {
                            x = inset + r + distance
                            y = inset
                        } else if ((distance -= straightW) < Math.PI * r / 2) {
                            const angle = -Math.PI / 2 + distance / r
                            x = inset + w - r + Math.cos(angle) * r
                            y = inset + r + Math.sin(angle) * r
                        } else if ((distance -= Math.PI * r / 2) < straightH) {
                            x = inset + w
                            y = inset + r + distance
                        } else if ((distance -= straightH) < Math.PI * r / 2) {
                            const angle = distance / r
                            x = inset + w - r + Math.cos(angle) * r
                            y = inset + h - r + Math.sin(angle) * r
                        } else if ((distance -= Math.PI * r / 2) < straightW) {
                            x = inset + w - r - distance
                            y = inset + h
                        } else if ((distance -= straightW) < Math.PI * r / 2) {
                            const angle = Math.PI / 2 + distance / r
                            x = inset + r + Math.cos(angle) * r
                            y = inset + h - r + Math.sin(angle) * r
                        } else if ((distance -= Math.PI * r / 2) < straightH) {
                            x = inset
                            y = inset + h - r - distance
                        } else {
                            const angle = Math.PI + distance / r
                            x = inset + r + Math.cos(angle) * r
                            y = inset + r + Math.sin(angle) * r
                        }
                        return Qt.point(x, y)
                    }

                    Behavior on width {
                        NumberAnimation { duration: 480; easing.type: Easing.InOutCubic }
                    }
                    Behavior on opacity {
                        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                    }
                    Behavior on scale {
                        NumberAnimation { duration: 200; easing.type: Easing.OutBack }
                    }
                    Behavior on border.color {
                        ColorAnimation { duration: 180; easing.type: Easing.OutCubic }
                    }

                    Repeater {
                        id: capsuleOutline
                        model: capsule.outlineSegmentCount
                        delegate: Rectangle {
                            required property int index
                            readonly property point startPoint: capsule.outlinePoint(index, capsule.outlineSegmentCount)
                            readonly property point endPoint: capsule.outlinePoint((index + 1) % capsule.outlineSegmentCount, capsule.outlineSegmentCount)
                            readonly property real deltaX: endPoint.x - startPoint.x
                            readonly property real deltaY: endPoint.y - startPoint.y
                            readonly property real segmentLength: Math.sqrt(deltaX * deltaX + deltaY * deltaY) + 0.8
                            readonly property real segmentProgress: (index + 1) / capsule.outlineSegmentCount
                            readonly property real segmentLevel: spectrumValueAt(index % 20, 20)
                            width: segmentLength
                            height: 1.6
                            x: startPoint.x
                            y: startPoint.y - height / 2
                            transformOrigin: Item.Left
                            rotation: Math.atan2(deltaY, deltaX) * 180 / Math.PI
                            radius: height / 2
                            z: 1
                            color: segmentProgress <= capsule.progressRatio
                                ? (segmentLevel > 0.42 ? "#bfefff" : "#82dfff")
                                : "#36415d"
                            opacity: capsule.progressRatio > 0 && segmentProgress <= capsule.progressRatio
                                ? (0.58 + 0.42 * capsule.audioLevel * (0.55 + 0.45 * segmentLevel))
                                : 0.5

                            Behavior on opacity {
                                NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                            }
                            Behavior on color {
                                ColorAnimation { duration: 120; easing.type: Easing.OutCubic }
                            }
                        }
                    }

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.verticalCenterOffset: 3
                        width: mediaCapsuleWindow.expanded ? 284 : 270
                        height: parent.height - 12
                        spacing: mediaCapsuleWindow.expanded ? 3 : 3
                        z: 0
                        opacity: mediaPlaying ? 0.42 : 0.16

                        Behavior on width {
                            NumberAnimation { duration: 480; easing.type: Easing.InOutCubic }
                        }

                        Repeater {
                            model: mediaCapsuleWindow.expanded ? 36 : 30
                            delegate: Item {
                                required property int index
                                readonly property int barCount: mediaCapsuleWindow.expanded ? 36 : 30
                                readonly property real horizontalProgress: barCount <= 1 ? 0 : index / (barCount - 1)
                                width: mediaCapsuleWindow.expanded ? 5 : 6
                                height: parent.height

                                Rectangle {
                                    width: parent.width
                                    height: Math.max(3, parent.height * (0.10 + 0.82 * spectrumValueAt(index, parent.barCount)))
                                    anchors.bottom: parent.bottom
                                    radius: width / 2
                                    gradient: Gradient {
                                        GradientStop {
                                            position: 0.0
                            color: Qt.rgba(0.86 - 0.30 * horizontalProgress, 0.98 - 0.10 * horizontalProgress, 1.0, 1)
                                        }
                                        GradientStop {
                                            position: 0.48
                            color: Qt.rgba(0.52 - 0.12 * horizontalProgress, 0.90 + 0.04 * horizontalProgress, 1.0, 1)
                                        }
                                        GradientStop {
                                            position: 1.0
                            color: Qt.rgba(0.22 + 0.28 * horizontalProgress, 0.64 + 0.14 * horizontalProgress, 0.94 + 0.04 * horizontalProgress, 1)
                                        }
                                    }
                                    opacity: 0.92
                                }
                            }
                        }
                    }

                Item {
                    id: capsuleContent
                    x: 14
                    y: 0
                    width: parent.width - 28
                    height: parent.height
                    z: 2

                    Text {
                        id: collapsedMediaMetadata
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: (parent.height - height) / 2
                        width: Math.min(parent.width - 16, 300)
                        height: 24
                        text: (mediaTitle || "Unknown title") + " - " + (mediaArtist || "Unknown artist")
                        color: foreground
                        font.family: fontFamily
                        font.pixelSize: 13
                        font.bold: true
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                        visible: !mediaCapsuleWindow.expanded && !notificationActive
                    }

                    Column {
                        id: capsuleMetadata
                        x: mediaCapsuleWindow.expanded ? 112 : 24
                        y: (parent.height - implicitHeight) / 2
                        width: mediaCapsuleWindow.expanded ? parent.width - 224 : parent.width - 48
                        spacing: 1
                        visible: mediaCapsuleWindow.expanded || notificationActive

                        Text {
                            width: parent.width
                            text: notificationActive ? (notificationApp + (notificationSummary ? " · " + notificationSummary : "")) : (mediaTitle || "Unknown title")
                            color: foreground
                            font.family: fontFamily
                        font.pixelSize: 14
                        font.bold: true
                        horizontalAlignment: Text.AlignHCenter
                            transform: Translate { y: 2 }
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            text: notificationActive ? notificationBody : mediaArtist
                            color: muted
                            font.family: fontFamily
                        font.pixelSize: 11
                        font.bold: true
                        horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            visible: notificationActive ? notificationBody.length > 0 : mediaArtist.length > 0
                        }
                    }

                    Text {
                        text: formatTime(mediaPosition) + (mediaLength > 0 ? " / " + formatTime(mediaLength) : "")
                        color: foreground
                        font.family: fontFamily
                        font.pixelSize: 13
                        font.bold: true
                        x: parent.width - implicitWidth - 4
                        y: (parent.height - implicitHeight) / 2
                        visible: mediaCapsuleWindow.expanded && !notificationActive
                        opacity: visible ? 1 : 0

                            Behavior on opacity {
                                NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                            }
                        }

                    Row {
                        id: capsuleControls
                        z: 3
                        spacing: 3
                        visible: mediaCapsuleWindow.expanded && !notificationActive
                        opacity: visible ? 1 : 0
                        scale: visible ? 1 : 0.8
                        x: 4
                        y: (parent.height - implicitHeight) / 2
                        Behavior on opacity {
                            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                        }
                        Behavior on scale {
                            NumberAnimation { duration: 220; easing.type: Easing.OutBack }
                        }

                        Repeater {
                            model: ["󰒮", mediaPlaying ? "󰏤" : "󰐊", "󰒭"]
                            delegate: Rectangle {
                                required property int index
                                required property string modelData
                                width: 24
                                height: 24
                                radius: 7
                                z: 1
                                color: controlPointer.hovered ? "#35ffffff" : "#18ffffff"

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData
                                    color: foreground
                                    font.family: "FiraCode Nerd Font Mono"
                                    font.pixelSize: 13
                                }

                                HoverHandler { id: controlPointer }
                                MouseArea {
                                    anchors.fill: parent
                                    z: 2
                                    acceptedButtons: Qt.LeftButton
                                    onClicked: {
                                        if (!mediaPlayer)
                                            return
                                        if (index === 0)
                                            run(mediaCommand("previous"))
                                        else if (index === 1)
                                            run(mediaCommand("play-pause"))
                                        else
                                            run(mediaCommand("next"))
                                    }
                                }
                            }
                        }
                    }

                    }
                    HoverHandler { id: capsuleHover }
                    MouseArea {
                        id: capsuleMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        onClicked: function(mouse) {
                            if (notificationActive)
                                return
                            if (mouse.button === Qt.RightButton)
                                run(mediaCommand("next"))
                            else if (mouse.button === Qt.MiddleButton)
                                run(mediaCommand("previous"))
                            else
                                run(mediaCommand("play-pause"))
                        }
                        onWheel: function(wheel) {
                            if (notificationActive) {
                                wheel.accepted = true
                                return
                            }
                            run(mediaCommand("position", wheel.angleDelta.y > 0 ? "10-" : "10+"))
                            wheel.accepted = true
                        }
                    }
                }
            }
        }
    }
