// hypr-glass — frosted-glass SDDM theme matching the local Hyprland /
// Tokyo Night rice (waybar + rofi palette, FiraCode Nerd Font).
//
// Pure QtQuick on purpose: qt6-quickcontrols2 and qt6-5compat are not
// installed on this system, so every control (password field, button,
// dropdown) is drawn here and no GraphicalEffects shaders are used — the
// background glow is approximated with stacked translucent circles.
//
// Multi-head: SDDM instantiates this document once per screen; each screen
// gets its own centered card, so any monitor can be used to log in.

// NOTE: the installed sddm-greeter binary is Qt5-linked (libQt5Quick), so
// imports must carry an explicit version — Qt5 rejects bare `import QtQuick`
// with "Library import requires a version" and falls back to the embedded
// theme. 2.15 = last Qt5 QtQuick revision.

import QtQuick 2.15

Rectangle {
    id: root
    color: config.bgMid || "#111219"

    // ---- palette (theme.conf; colors accept #RRGGBB / #AARRGGBB) --------
    readonly property color accent:     config.accent     || "#7aa2f7"
    readonly property color urgent:     config.urgent     || "#f7768e"
    readonly property color clockColor: config.clockColor || "#c0caf5"
    readonly property color textColor:  config.textColor  || "#dfe2ee"
    readonly property color dimColor:   config.dimColor   || "#9aa1b5"
    readonly property color cardColor:  config.cardColor  || "#b8161821"
    readonly property color fieldColor: config.fieldColor || "#0dffffff"
    readonly property color fieldFocus: config.fieldFocus || "#1f7aa2f7"
    readonly property color hairline:   config.hairline   || "#17ffffff"
    readonly property color highlight:  config.highlight  || "#387aa2f7"
    readonly property string fontFamily: config.font      || "FiraCode Nerd Font Propo"
    readonly property bool clockOn:      config.clockEnabled !== "false"

    // ---- state -----------------------------------------------------------
    property date now: new Date()
    property var userNames: []
    property var sessionNames: []
    property int userIndex: Math.max(0, Math.min(userModel.lastIndex || 0, (userModel.count || 1) - 1))
    property int sessionIndex: sessionModel.lastIndex || 0
    property bool sessionOpen: false
    property bool busy: false

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }

    function attemptLogin() {
        if (root.busy)
            return
        root.busy = true
        sddm.login(root.userNames[root.userIndex] || "", passwordInput.text, root.sessionIndex)
    }

    // ---- background ------------------------------------------------------
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0;  color: config.bgTop    || "#0e1016" }
            GradientStop { position: 0.55; color: config.bgMid    || "#111219" }
            GradientStop { position: 1.0;  color: config.bgBottom || "#0b0d12" }
        }
    }

    // Faint accent glows behind the card and the clock (stacked circles
    // approximate a radial gradient without GraphicalEffects).
    Rectangle {
        width: 1400; height: 1400; radius: 700
        anchors.centerIn: cardWrap
        color: root.accent; opacity: 0.028
    }
    Rectangle {
        width: 820; height: 820; radius: 410
        anchors.centerIn: cardWrap
        color: root.accent; opacity: 0.038
    }
    Rectangle {
        width: 560; height: 560; radius: 280
        anchors.centerIn: clockColumn
        color: root.accent; opacity: 0.03
    }

    // ---- clock (top-right) -----------------------------------------------
    Column {
        id: clockColumn
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 46
        spacing: 8
        opacity: 0

        Text {
            anchors.right: parent.right
            text: Qt.formatDateTime(root.now, "HH:mm")
            color: root.clockColor
            font.family: root.fontFamily
            font.weight: Font.DemiBold
            font.pixelSize: 78
        }
        Text {
            anchors.right: parent.right
            text: root.now.toLocaleString(Qt.locale(), "dddd, MMMM d")
            color: root.dimColor
            font.family: root.fontFamily
            font.pixelSize: 15
        }
    }

    // ---- login card ------------------------------------------------------
    Item {
        id: cardWrap
        anchors.centerIn: parent
        width: 400
        height: 404

        Rectangle {
            id: card
            anchors.fill: parent
            radius: 14
            color: root.cardColor
            border.color: root.hairline
            border.width: 1
            opacity: 0
            transform: [entryT, shakeT]

            Translate { id: entryT; y: 16 }
            Translate { id: shakeT; x: 0 }

            SequentialAnimation {
                id: shakeAnim
                PropertyAnimation { target: shakeT; property: "x"; to: -9; duration: 45 }
                PropertyAnimation { target: shakeT; property: "x"; to: 9;  duration: 70 }
                PropertyAnimation { target: shakeT; property: "x"; to: -5; duration: 55 }
                PropertyAnimation { target: shakeT; property: "x"; to: 3;  duration: 45 }
                PropertyAnimation { target: shakeT; property: "x"; to: 0;  duration: 40 }
            }

            // -- avatar ----------------------------------------------------
            Rectangle {
                id: avatar
                anchors.top: parent.top
                anchors.topMargin: 34
                anchors.horizontalCenter: parent.horizontalCenter
                width: 76; height: 76; radius: 38
                color: root.fieldColor
                border.color: root.hairline
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: "󰀄"
                    color: root.accent
                    font.family: root.fontFamily
                    font.pixelSize: 34
                }
            }

            // -- user name (Repeater picks the selected user's row) ---------
            Repeater {
                model: userModel

                Row {
                    anchors.top: avatar.bottom
                    anchors.topMargin: 16
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 12
                    visible: index === root.userIndex

                    Component.onCompleted: root.userNames[index] = model.name

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "󰅁"
                        color: root.dimColor
                        font.family: root.fontFamily
                        font.pixelSize: 16
                        visible: userModel.count > 1

                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.userIndex = (root.userIndex - 1 + userModel.count) % userModel.count
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: model.realName || model.name
                        color: root.textColor
                        font.family: root.fontFamily
                        font.weight: Font.DemiBold
                        font.pixelSize: 20
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "󰅂"
                        color: root.dimColor
                        font.family: root.fontFamily
                        font.pixelSize: 16
                        visible: userModel.count > 1

                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.userIndex = (root.userIndex + 1) % userModel.count
                        }
                    }
                }
            }

            // -- password field ---------------------------------------------
            Rectangle {
                id: passwordField
                anchors.top: avatar.bottom
                anchors.topMargin: 62
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 32
                anchors.rightMargin: 32
                height: 48
                radius: 10
                color: passwordInput.activeFocus ? root.fieldFocus : root.fieldColor
                border.color: passwordInput.activeFocus ? root.accent : root.hairline
                border.width: 1

                Behavior on color { ColorAnimation { duration: 130 } }
                Behavior on border.color { ColorAnimation { duration: 130 } }

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰌾"
                    color: passwordInput.activeFocus ? root.accent : root.dimColor
                    font.family: root.fontFamily
                    font.pixelSize: 16
                }

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 44
                    anchors.verticalCenter: parent.verticalCenter
                    text: "密码"
                    color: root.dimColor
                    opacity: 0.7
                    font.family: root.fontFamily
                    font.pixelSize: 15
                    visible: passwordInput.length === 0 && !passwordInput.activeFocus
                }

                TextInput {
                    id: passwordInput
                    anchors.left: parent.left
                    anchors.leftMargin: 44
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    echoMode: TextInput.Password
                    passwordCharacter: "•"
                    color: root.textColor
                    selectionColor: root.highlight
                    selectedTextColor: root.textColor
                    clip: true
                    font.family: root.fontFamily
                    font.pixelSize: 15
                    focus: true
                    onAccepted: root.attemptLogin()
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: passwordInput.forceActiveFocus()
                }
            }

            // -- login button ------------------------------------------------
            Rectangle {
                id: loginButton
                anchors.top: passwordField.bottom
                anchors.topMargin: 14
                anchors.left: passwordField.left
                anchors.right: passwordField.right
                height: 48
                radius: 10
                color: loginMouse.containsMouse ? "#89b0fa" : root.accent
                opacity: root.busy ? 0.65 : 1

                Behavior on color { ColorAnimation { duration: 130 } }

                Text {
                    anchors.centerIn: parent
                    text: root.busy ? "登录中 …" : "登录"
                    color: "#1a1b26"
                    font.family: root.fontFamily
                    font.weight: Font.DemiBold
                    font.pixelSize: 15
                }

                MouseArea {
                    id: loginMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.attemptLogin()
                }
            }

            // -- error message ------------------------------------------------
            Text {
                id: errorText
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: loginButton.bottom
                anchors.topMargin: 12
                text: "登录失败,请重试"
                color: root.urgent
                font.family: root.fontFamily
                font.pixelSize: 13
                opacity: 0
                visible: opacity > 0

                Behavior on opacity { NumberAnimation { duration: 180 } }
            }

            Timer {
                id: errorHide
                interval: 4000
                onTriggered: errorText.opacity = 0
            }

            // -- bottom row: session picker | power actions -------------------
            // Plain Item, not Row: children anchor to the edges directly, so
            // the picker hugs the left edge and the power buttons the right.
            Item {
                id: bottomRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 32
                anchors.rightMargin: 32
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 24
                height: 36

                // session picker (custom dropdown)
                Item {
                    id: sessionBox
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: 190
                    height: 36

                    Rectangle {
                        anchors.fill: parent
                        radius: 10
                        color: sessionToggle.containsMouse || root.sessionOpen ? root.fieldColor : "transparent"
                        border.color: root.hairline
                        border.width: 1

                        Behavior on color { ColorAnimation { duration: 130 } }
                    }

                    Repeater {
                        // collapsed label: the currently selected session
                        model: sessionModel

                        Row {
                            anchors.centerIn: parent
                            spacing: 8
                            visible: index === root.sessionIndex && !root.sessionOpen

                            Component.onCompleted: root.sessionNames[index] = model.name

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "󰆍"
                                color: root.dimColor
                                font.family: root.fontFamily
                                font.pixelSize: 15
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 110
                                text: model.name
                                elide: Text.ElideRight
                                color: "#b7bdd1"
                                font.family: root.fontFamily
                                font.pixelSize: 13
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.sessionOpen ? "󰅁" : "󰅂"
                                color: root.dimColor
                                font.family: root.fontFamily
                                font.pixelSize: 13
                            }
                        }
                    }

                    MouseArea {
                        id: sessionToggle
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.sessionOpen = !root.sessionOpen
                    }

                    // expanded list, drops up from the picker
                    Rectangle {
                        visible: root.sessionOpen
                        anchors.bottom: parent.top
                        anchors.bottomMargin: 10
                        anchors.left: parent.left
                        width: 240
                        height: sessionModel.count * 36 + 12
                        radius: 12
                        color: "#f013151c"
                        border.color: root.hairline
                        border.width: 1
                        z: 5

                        Column {
                            anchors.fill: parent
                            anchors.margins: 6
                            spacing: 2

                            Repeater {
                                model: sessionModel

                                Rectangle {
                                    width: parent.width
                                    height: 34
                                    radius: 8
                                    color: rowMouse.containsMouse ? root.highlight : "transparent"

                                    Text {
                                        anchors.left: parent.left
                                        anchors.leftMargin: 12
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width - 24
                                        text: model.name
                                        elide: Text.ElideRight
                                        color: index === root.sessionIndex ? root.accent : root.dimColor
                                        font.family: root.fontFamily
                                        font.pixelSize: 13
                                    }

                                    MouseArea {
                                        id: rowMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.sessionIndex = index
                                            root.sessionOpen = false
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: parent.right
                    spacing: 8

                    PowerButton { glyph: "󰈲"; onActivated: sddm.suspend() }
                    PowerButton { glyph: "󰜉"; onActivated: sddm.reboot() }
                    PowerButton { glyph: "󰐥"; onActivated: sddm.powerOff() }
                }
            }

            // hairline between the form and the bottom row
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 32
                anchors.rightMargin: 32
                anchors.bottom: bottomRow.top
                anchors.bottomMargin: 16
                height: 1
                color: root.hairline
            }
        }
    }

    // ---- hostname (bottom-center) ------------------------------------------
    Text {
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 26
        anchors.horizontalCenter: parent.horizontalCenter
        text: sddm.hostName || ""
        color: root.dimColor
        opacity: 0.6
        font.family: root.fontFamily
        font.pixelSize: 12
    }

    // ---- login feedback ------------------------------------------------
    Connections {
        target: sddm

        function onLoginFailed() {
            root.busy = false
            errorText.opacity = 1
            errorHide.restart()
            shakeAnim.restart()
            passwordInput.text = ""
            passwordInput.forceActiveFocus()
        }

        function onLoginSucceeded() {
            root.busy = false
        }
    }

    // ---- entry animations -------------------------------------------------
    ParallelAnimation {
        id: cardEntry
        NumberAnimation { target: card; property: "opacity"; from: 0; to: 1; duration: 450; easing.type: Easing.OutCubic }
        NumberAnimation { target: entryT; property: "y"; from: 16; to: 0; duration: 450; easing.type: Easing.OutCubic }
    }
    NumberAnimation {
        id: clockEntry
        target: clockColumn
        property: "opacity"
        from: 0; to: root.clockOn ? 1 : 0
        duration: 500
        easing.type: Easing.OutCubic
    }

    Component.onCompleted: {
        cardEntry.start()
        if (root.clockOn)
            clockEntry.start()
        else
            clockColumn.visible = false
        passwordInput.forceActiveFocus()
    }

    // ---- reusable round icon button ----------------------------------------
    component PowerButton: Rectangle {
        id: pb
        property string glyph: ""
        signal activated()

        width: 36; height: 36; radius: 18
        color: pbMouse.containsMouse ? root.fieldColor : "transparent"
        border.color: root.hairline
        border.width: 1

        Behavior on color { ColorAnimation { duration: 130 } }

        Text {
            anchors.centerIn: parent
            text: pb.glyph
            color: pbMouse.containsMouse ? root.textColor : root.dimColor
            font.family: root.fontFamily
            font.pixelSize: 15
        }

        MouseArea {
            id: pbMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: pb.activated()
        }
    }
}
