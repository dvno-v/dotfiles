import QtQuick
import QtQuick.Layouts
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.private.mpris as Mpris

PlasmoidItem {
    id: root

    // Gruvbox Material, same values as the other local.gruvbox widgets.
    readonly property color bg: "#282828"
    readonly property color bg1: "#32302f"
    readonly property color bg2: "#45403d"
    readonly property color fg: "#d4be98"
    readonly property color muted: "#a89984"
    readonly property color dim: "#7c6f64"
    readonly property color accent: "#7daea3"
    readonly property color accentHover: "#89b482"
    readonly property string monoFont: "JetBrainsMono Nerd Font"

    // Nerd Font (Material Design) glyphs.
    readonly property string iconMusic: String.fromCodePoint(0xF075A)
    readonly property string iconPlay: String.fromCodePoint(0xF040A)
    readonly property string iconPause: String.fromCodePoint(0xF03E4)
    readonly property string iconNext: String.fromCodePoint(0xF04AD)
    readonly property string iconPrev: String.fromCodePoint(0xF04AE)
    readonly property string iconShuffle: String.fromCodePoint(0xF049D)
    readonly property string iconShuffleOff: String.fromCodePoint(0xF049E)
    readonly property string iconRepeat: String.fromCodePoint(0xF0456)
    readonly property string iconRepeatOff: String.fromCodePoint(0xF0457)
    readonly property string iconRepeatOnce: String.fromCodePoint(0xF0458)

    // Picks the playing player on its own when several are open.
    Mpris.Mpris2Model { id: mpris }

    readonly property var player: mpris.currentPlayer
    readonly property string track: player ? player.track : ""
    readonly property string artist: player ? player.artist : ""
    readonly property string album: player ? player.album : ""
    readonly property string artUrl: player ? player.artUrl : ""
    readonly property string identity: player ? player.identity : ""
    readonly property int status: player ? player.playbackStatus : Mpris.PlaybackStatus.Unknown
    readonly property bool playing: status === Mpris.PlaybackStatus.Playing
    readonly property real length: player ? player.length : 0      // microseconds
    readonly property real position: player ? player.position : 0  // microseconds
    readonly property real progress: length > 0 ? Math.max(0, Math.min(1, position / length)) : 0
    readonly property bool active: track.length > 0
        && (playing || status === Mpris.PlaybackStatus.Paused)

    Plasmoid.status: active ? PlasmaCore.Types.ActiveStatus : PlasmaCore.Types.HiddenStatus
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: compactRepresentation
    toolTipMainText: track
    toolTipSubText: [artist, album].filter(s => s.length > 0).join("  ·  ")

    onActiveChanged: if (!active) expanded = false

    function formatTime(us) {
        const total = Math.max(0, Math.floor(us / 1000000));
        const h = Math.floor(total / 3600);
        const m = Math.floor(total % 3600 / 60);
        const s = total % 60;
        const ss = (s < 10 ? "0" : "") + s;
        return h > 0 ? h + ":" + (m < 10 ? "0" : "") + m + ":" + ss : m + ":" + ss;
    }

    // Players only report position when asked, so poll it while playing.
    Timer {
        interval: 1000
        repeat: true
        triggeredOnStart: true
        running: root.playing
        onTriggered: if (root.player) root.player.updatePosition()
    }

    // ---- Panel: glyph, title, progress underline ------------------
    compactRepresentation: MouseArea {
        id: compact

        property bool wasExpanded: false
        property int wheelAccum: 0

        Layout.minimumWidth: root.active ? row.implicitWidth + 20 : 0
        Layout.preferredWidth: Layout.minimumWidth
        Layout.maximumWidth: Layout.minimumWidth
        Layout.fillHeight: true
        visible: root.active
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.BackButton | Qt.ForwardButton

        onPressed: wasExpanded = root.expanded
        onClicked: mouse => {
            if (!root.player) return;
            if (mouse.button === Qt.MiddleButton) root.player.PlayPause();
            else if (mouse.button === Qt.BackButton) root.player.Previous();
            else if (mouse.button === Qt.ForwardButton) root.player.Next();
            else root.expanded = !wasExpanded;
        }
        // Scroll changes the player's own volume, like the stock media widget.
        onWheel: wheel => {
            if (!root.player) return;
            wheelAccum += wheel.angleDelta.y;
            while (Math.abs(wheelAccum) >= 120) {
                const step = wheelAccum > 0 ? 1 : -1;
                root.player.changeVolume(0.05 * step, true);
                wheelAccum -= 120 * step;
            }
        }

        RowLayout {
            id: row
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            Text {
                text: root.playing ? root.iconMusic : root.iconPause
                color: root.playing ? root.accent : root.dim
                font.family: root.monoFont
                font.pointSize: 10
            }
            Text {
                Layout.maximumWidth: 240
                text: root.track
                elide: Text.ElideRight
                color: root.playing || compact.containsMouse ? root.fg : root.muted
                font.family: root.monoFont
                font.pointSize: 10
                font.weight: Font.Bold
            }
        }

        // Same spot and feel as the workspace underline, but as a progress bar.
        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: 2
            visible: root.length > 0
            color: root.bg2
            Rectangle {
                height: parent.height
                width: parent.width * root.progress
                color: root.playing ? root.accent : root.dim
                Behavior on width { NumberAnimation { duration: 1000; easing.type: Easing.Linear } }
            }
        }
    }

    // ---- Popup player ------------------------------------------------------
    fullRepresentation: Item {
        id: full

        // Fraction being dragged on the seek bar, or -1.
        property real scrub: -1
        readonly property real shownProgress: scrub >= 0 ? scrub : root.progress

        Layout.minimumWidth: 400
        Layout.preferredWidth: 400
        Layout.maximumWidth: 400
        Layout.minimumHeight: content.implicitHeight + 36
        Layout.preferredHeight: Layout.minimumHeight
        Layout.maximumHeight: Layout.minimumHeight

        ColumnLayout {
            id: content
            anchors { fill: parent; margins: 18 }
            spacing: 16

            RowLayout {
                Layout.fillWidth: true
                spacing: 16

                Rectangle {
                    Layout.preferredWidth: 96
                    Layout.preferredHeight: 96
                    Layout.alignment: Qt.AlignTop
                    color: root.bg1

                    Text {
                        anchors.centerIn: parent
                        visible: art.status !== Image.Ready
                        text: root.iconMusic
                        color: root.dim
                        font.family: root.monoFont
                        font.pointSize: 26
                    }
                    Image {
                        id: art
                        anchors.fill: parent
                        source: root.artUrl
                        sourceSize: Qt.size(192, 192)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        smooth: true
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 96
                    spacing: 4

                    Text {
                        Layout.fillWidth: true
                        text: root.track
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        color: root.fg
                        font.family: root.monoFont
                        font.pointSize: 11
                        font.weight: Font.Bold
                    }
                    Text {
                        Layout.fillWidth: true
                        visible: root.artist.length > 0
                        text: root.artist
                        elide: Text.ElideRight
                        color: root.muted
                        font.family: root.monoFont
                        font.pointSize: 10
                    }
                    Text {
                        Layout.fillWidth: true
                        visible: root.album.length > 0
                        text: root.album
                        elide: Text.ElideRight
                        color: root.muted
                        font.family: root.monoFont
                        font.pointSize: 9
                        font.italic: true
                    }
                    Item { Layout.fillHeight: true }

                    // Source app; click to bring its window forward.
                    MouseArea {
                        id: source
                        readonly property bool canRaise: !!root.player && root.player.canRaise
                        Layout.preferredWidth: sourceLabel.implicitWidth
                        Layout.preferredHeight: sourceLabel.implicitHeight
                        visible: root.identity.length > 0
                        enabled: canRaise
                        hoverEnabled: true
                        cursorShape: canRaise ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            root.player.Raise();
                            root.expanded = false;
                        }
                        Text {
                            id: sourceLabel
                            text: root.identity.toLowerCase()
                            color: source.containsMouse ? root.accent : root.muted
                            font.family: root.monoFont
                            font.pointSize: 8
                            font.weight: Font.Bold
                            font.letterSpacing: 1
                        }
                    }
                }
            }

            // Seek bar with times.
            ColumnLayout {
                Layout.fillWidth: true
                visible: root.length > 0
                spacing: 6

                MouseArea {
                    id: seek
                    readonly property bool canSeek: !!root.player && root.player.canSeek

                    function fraction(x) { return Math.max(0, Math.min(1, x / width)); }

                    Layout.fillWidth: true
                    Layout.preferredHeight: 14
                    enabled: canSeek
                    hoverEnabled: true
                    preventStealing: true
                    cursorShape: canSeek ? Qt.PointingHandCursor : Qt.ArrowCursor

                    onPressed: mouse => full.scrub = fraction(mouse.x)
                    onPositionChanged: mouse => { if (pressed) full.scrub = fraction(mouse.x); }
                    onReleased: mouse => {
                        root.player.position = fraction(mouse.x) * root.length;
                        full.scrub = -1;
                    }
                    onCanceled: full.scrub = -1

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: seek.containsMouse || seek.pressed ? 6 : 4
                        color: root.bg2
                        Behavior on height { NumberAnimation { duration: 100 } }

                        Rectangle {
                            height: parent.height
                            width: parent.width * full.shownProgress
                            color: root.playing ? root.accent : root.muted
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: root.formatTime(full.shownProgress * root.length)
                        color: root.muted
                        font.family: root.monoFont
                        font.pointSize: 8
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: root.formatTime(root.length)
                        color: root.muted
                        font.family: root.monoFont
                        font.pointSize: 8
                    }
                }
            }

            // Transport controls.
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 14

                GlyphButton {
                    theme: root
                    readonly property int state_: root.player ? root.player.shuffle : Mpris.ShuffleStatus.Unknown
                    opacity: state_ === Mpris.ShuffleStatus.Unknown ? 0 : 1
                    enabled: state_ !== Mpris.ShuffleStatus.Unknown
                    glyph: state_ === Mpris.ShuffleStatus.On ? root.iconShuffle : root.iconShuffleOff
                    checked: state_ === Mpris.ShuffleStatus.On
                    onClicked: root.player.shuffle = checked ? Mpris.ShuffleStatus.Off : Mpris.ShuffleStatus.On
                }
                GlyphButton {
                    theme: root
                    glyph: root.iconPrev
                    glyphSize: 15
                    enabled: !!root.player && root.player.canGoPrevious
                    onClicked: root.player.Previous()
                }
                GlyphButton {
                    theme: root
                    filled: true
                    box: 46
                    glyphSize: 17
                    glyph: root.playing ? root.iconPause : root.iconPlay
                    enabled: !!root.player && root.player.canControl
                    onClicked: root.player.PlayPause()
                }
                GlyphButton {
                    theme: root
                    glyph: root.iconNext
                    glyphSize: 15
                    enabled: !!root.player && root.player.canGoNext
                    onClicked: root.player.Next()
                }
                GlyphButton {
                    theme: root
                    readonly property int state_: root.player ? root.player.loopStatus : Mpris.LoopStatus.Unknown
                    opacity: state_ === Mpris.LoopStatus.Unknown ? 0 : 1
                    enabled: state_ !== Mpris.LoopStatus.Unknown
                    glyph: state_ === Mpris.LoopStatus.Track ? root.iconRepeatOnce
                         : state_ === Mpris.LoopStatus.Playlist ? root.iconRepeat : root.iconRepeatOff
                    checked: state_ === Mpris.LoopStatus.Track || state_ === Mpris.LoopStatus.Playlist
                    onClicked: root.player.loopStatus = state_ === Mpris.LoopStatus.None ? Mpris.LoopStatus.Playlist
                                                     : state_ === Mpris.LoopStatus.Playlist ? Mpris.LoopStatus.Track
                                                     : Mpris.LoopStatus.None
                }
            }
        }
    }
}
