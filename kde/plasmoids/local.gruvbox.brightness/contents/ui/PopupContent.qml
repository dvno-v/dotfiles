import QtQuick
import QtQuick.Layouts

// The popup body. Kept free of Plasma imports so it can be tested on its own.
ColumnLayout {
    id: pop

    required property var theme
    required property var ctl

    spacing: 14

    // ---- Header: glyph, screen name, level pill ----------------------------
    RowLayout {
        Layout.fillWidth: true
        spacing: 14

        Rectangle {
            Layout.preferredWidth: 48
            Layout.preferredHeight: 48
            color: pop.theme.bg1
            Text {
                anchors.centerIn: parent
                text: pop.ctl.dim > 0 ? pop.theme.iconDeep
                    : pop.ctl.shownBacklight >= 67 ? pop.theme.iconHigh
                    : pop.ctl.shownBacklight >= 34 ? pop.theme.iconMid : pop.theme.iconLow
                color: pop.ctl.dim > 0 ? pop.theme.warn : pop.theme.yellow
                font.family: pop.theme.monoFont
                font.pointSize: 18
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Text {
                    Layout.fillWidth: true
                    text: pop.ctl.label
                    elide: Text.ElideRight
                    color: pop.theme.fg
                    font.family: pop.theme.monoFont
                    font.pointSize: 11
                    font.weight: Font.Bold
                }
                Rectangle {
                    implicitWidth: pill.implicitWidth + 12
                    implicitHeight: pill.implicitHeight + 4
                    radius: 3
                    color: pop.ctl.dim > 0 ? pop.theme.warn : pop.theme.bg2
                    Text {
                        id: pill
                        anchors.centerIn: parent
                        text: pop.ctl.levelText.toUpperCase()
                        color: pop.ctl.dim > 0 ? pop.theme.bg : pop.theme.yellow
                        font.family: pop.theme.monoFont
                        font.pointSize: 7
                        font.weight: Font.Bold
                        font.letterSpacing: 1
                    }
                }
            }
            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: !pop.ctl.available ? "no brightness control found"
                    : pop.ctl.dim > 0 ? "backlight at minimum + software dim"
                    : pop.ctl.shownBacklight === 0 ? "at the floor · drag left for darker"
                    : "backlight " + pop.ctl.shownBacklight + "%"
                color: pop.theme.muted
                font.family: pop.theme.monoFont
                font.pointSize: 9
            }
        }
    }

    LevelSlider {
        Layout.fillWidth: true
        theme: pop.theme
        level: pop.ctl.level
        onMoved: l => pop.ctl.setLevel(l)
        onStepped: dir => pop.ctl.step(dir)
        onDraggingChanged: pop.ctl.instant = dragging
    }

    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: pop.theme.bg2 }

    // ---- Night Light ------------------------------------------------------
    RowLayout {
        Layout.fillWidth: true
        spacing: 12
        visible: pop.ctl.nlAvailable

        Text {
            Layout.preferredWidth: 22
            horizontalAlignment: Text.AlignHCenter
            text: pop.theme.iconNight
            color: pop.ctl.nlActive ? pop.theme.warn : pop.theme.dim
            font.family: pop.theme.monoFont
            font.pointSize: 13
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1
            Text {
                text: "Night Light"
                color: pop.theme.fg
                font.family: pop.theme.monoFont
                font.pointSize: 10
                font.weight: Font.Bold
            }
            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: pop.ctl.nlStatus
                color: pop.theme.muted
                font.family: pop.theme.monoFont
                font.pointSize: 9
            }
        }
        // Pause / resume. Hidden when there is nothing this widget can do.
        MouseArea {
            id: nlBtn
            visible: pop.ctl.nlEnabled && (!pop.ctl.nlInhibited || pop.ctl.nlCookie !== null)
            implicitWidth: nlTxt.implicitWidth + 20
            implicitHeight: 24
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: pop.ctl.toggleNightLight()
            Rectangle {
                anchors.fill: parent
                radius: 3
                color: nlBtn.containsMouse ? pop.theme.bg2 : pop.theme.bg1
            }
            Text {
                id: nlTxt
                anchors.centerIn: parent
                text: pop.ctl.nlCookie !== null ? "RESUME" : "PAUSE"
                color: nlBtn.containsMouse ? pop.theme.fg : pop.theme.muted
                font.family: pop.theme.monoFont
                font.pointSize: 8
                font.weight: Font.Bold
                font.letterSpacing: 1
            }
        }
    }

    // ---- Keyboard backlight ------------------------------------------------
    RowLayout {
        Layout.fillWidth: true
        spacing: 12
        // One box per step; keyboards with finer control are left alone.
        visible: pop.ctl.kbdMax > 0 && pop.ctl.kbdMax <= 10

        Text {
            Layout.preferredWidth: 22
            horizontalAlignment: Text.AlignHCenter
            text: pop.theme.iconKeyboard
            color: pop.ctl.kbd > 0 ? pop.theme.fg : pop.theme.dim
            font.family: pop.theme.monoFont
            font.pointSize: 13
        }
        Text {
            Layout.fillWidth: true
            text: "Keyboard"
            color: pop.theme.fg
            font.family: pop.theme.monoFont
            font.pointSize: 10
            font.weight: Font.Bold
        }
        Row {
            spacing: 3
            Repeater {
                model: pop.ctl.kbdMax > 0 && pop.ctl.kbdMax <= 10 ? pop.ctl.kbdMax + 1 : 0
                delegate: MouseArea {
                    id: seg
                    required property int index
                    readonly property bool on: index === pop.ctl.kbd
                    width: index === 0 ? 34 : 24
                    height: 24
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: pop.ctl.setKeyboard(index)
                    Rectangle {
                        anchors.fill: parent
                        radius: 3
                        color: seg.on ? pop.theme.yellow : seg.containsMouse ? pop.theme.bg2 : pop.theme.bg1
                    }
                    Text {
                        anchors.centerIn: parent
                        text: seg.index === 0 ? "off" : seg.index
                        color: seg.on ? pop.theme.bg : seg.containsMouse ? pop.theme.fg : pop.theme.muted
                        font.family: pop.theme.monoFont
                        font.pointSize: 8
                        font.weight: Font.Bold
                    }
                }
            }
        }
    }

    Text {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: "bar icon: scroll to adjust, middle-click toggles extra dim · brightness-up key clears it"
        color: pop.theme.dim
        font.family: pop.theme.monoFont
        font.pointSize: 8
    }
}
