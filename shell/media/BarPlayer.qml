import QtQuick
import "." as Media
import ".." as Shell

// One-line player for the top and bottom sidebar.
Shell.Card {
  id: root
  property bool compact: false
  readonly property bool controlsShown: !compact || hover.hovered
  width: 48 + (compact ? 0 : 92) + (controlsShown ? 76 : 0)
  height: Shell.Placement.barHeight
  visible: Media.State.hasPlayer
  Behavior on width { Shell.Motion { duration: Shell.Theme.mediaRevealDuration } }
  HoverHandler { id: hover }

  Media.Player.AlbumCover { x: 8; y: 8; artSize: 32 }
  Column {
    x: 48; y: 5
    width: 84
    visible: !root.compact
    Media.MarqueeText {
      width: parent.width; height: 19
      text: Media.State.title || Media.State.identity || "Unknown track"
      textColor: Shell.Theme.sidebarForeground
      fontWeight: Font.Medium
      playing: Media.State.isPlaying
    }
    Media.MarqueeText {
      width: parent.width; height: 19
      text: Media.State.subtitle
      textColor: Qt.rgba(0.973, 0.976, 0.976, 0.5)
      fontWeight: Font.Normal
      playing: Media.State.isPlaying
    }
  }
  Row {
    x: root.compact ? 48 : 140
    anchors.verticalCenter: parent.verticalCenter
    spacing: 4
    enabled: root.controlsShown
    Media.Player.ControlButton {
      iconSource: Qt.resolvedUrl("../assets/media/previous.svg")
      hoverIconSource: Qt.resolvedUrl("../assets/media/previous-hover.svg")
      available: Media.State.canPrevious
      onClicked: Media.State.previous()
    }
    Media.Player.ControlButton {
      iconSource: Qt.resolvedUrl(Media.State.isPlaying ? "../assets/media/pause.svg" : "../assets/media/play.svg")
      hoverIconSource: Qt.resolvedUrl(Media.State.isPlaying ? "../assets/media/pause.svg" : "../assets/media/play-hover.svg")
      restingOpacity: Media.State.isPlaying ? 0.5 : 1
      available: Media.State.canPlayPause
      onClicked: Media.State.playPause()
    }
    Media.Player.ControlButton {
      iconSource: Qt.resolvedUrl("../assets/media/next.svg")
      hoverIconSource: Qt.resolvedUrl("../assets/media/next-hover.svg")
      available: Media.State.canNext
      onClicked: Media.State.next()
    }
  }
}
