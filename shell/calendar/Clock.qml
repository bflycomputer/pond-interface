import QtQuick
import Quickshell
import ".." as Shell
import "../battery" as Battery
import "../modules/clocks" as Clocks
import "../settings/system" as System

Shell.Card {
  id: root

  property var options: ({date: true, battery: true, format: ""})
  property real collapseProgress: 0
  property date previewTime: systemClock.date
  property Component face: null
  property real faceHeight: 156
  property Component badge: null
  property color compactInk: Shell.Theme.sidebarForeground
  property color batteryInk: Shell.Theme.colors.text
  property bool showsSeconds: false
  signal popupRequested(string name)
  readonly property bool battery: Battery.State.present && !!options.battery
  readonly property bool showsDate: options.date ?? true
  readonly property bool hour24: options.format ? options.format === "24" : System.DateTime.hour24
  // An unpadded hour leaves room for AM/PM beside every possible time.
  readonly property string time: Qt.formatTime(previewTime, hour24 ? "HH:mm" : "h:mm AP").split(" ")[0]
  readonly property string period: hour24 ? "" : Qt.formatTime(previewTime, "AP")
  readonly property int periodInset: hour24 ? 13 : 0
  readonly property int badgeInset: badge ? 4 - badgeSlot.height : 0
  readonly property int dateInset: periodInset + badgeInset + (showsDate ? 0 : 46)
  readonly property bool low: Battery.State.low
  Accessible.role: Accessible.Button
  Accessible.name: "Open calendar"
  Accessible.onPressAction: popupRequested("calendar")

  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onClicked: root.popupRequested("calendar")
  }

  implicitWidth: Shell.Theme.lerp(Shell.Theme.sidebarCardExpandedWidth,
      Shell.Theme.sidebarCardCollapsedWidth, Shell.Theme.collapseWidth(collapseProgress))
  implicitHeight: Shell.Theme.lerp(face ? faceHeight + (options.attachment === "date" ? 24 : 0) : battery ? (low ? 115 : 75) : Shell.Theme.sidebarTimeExpandedHeight,
      (battery ? 155 : 113) - dateInset, Shell.Theme.collapseHeight(collapseProgress))
  radius: Shell.Theme.lerp(12, Shell.Theme.sidebarCardRadius, Shell.Theme.collapseWidth(collapseProgress))
  color: Shell.Theme.translucent
      ? (cardHovered && !battery ? Shell.Theme.sidebarCardHoverFill : Shell.Theme.sidebarCardFill)
      : classicColor

  readonly property real expandedOpacity:
      collapseProgress < 0.56 ? 1 : 0
  readonly property real collapsedProgress:
      collapseProgress >= 0.56 ? 1 : 0

  SystemClock {
    id: systemClock
    precision: root.showsSeconds && root.collapseProgress < 0.56 ? SystemClock.Seconds : SystemClock.Minutes
  }

  Loader {
    active: root.expandedOpacity > 0
    sourceComponent: root.face
  }
  Clocks.Attachment {
    y: root.faceHeight - 8
    opacity: root.expandedOpacity
    value: root.options.attachment ?? "none"
    now: root.previewTime
  }

  Item {
    id: expandedContent
    width: Shell.Theme.sidebarCardExpandedWidth
    height: root.height
    opacity: root.expandedOpacity
    visible: opacity > 0.001 && !root.face

    Rectangle {
      x: 4
      y: 4
      width: 148
      height: 50
      topLeftRadius: 8
      topRightRadius: 8
      bottomLeftRadius: 2
      bottomRightRadius: 2
      color: Qt.rgba(1, 1, 1, 0.08)
      visible: root.battery
      opacity: timeHover.hovered ? 1 : 0
      HoverHandler { id: timeHover }
    }

    Text {
      id: timeText

      x: 12
      y: 8
      height: 42
      text: root.time
      color: Shell.Theme.sidebarForeground
      font.family: "Advent Pro"
      font.weight: Font.Normal
      font.variableAxes: ({ "wdth": 100 })
      font.pixelSize: 39
      font.letterSpacing: -1.17
      verticalAlignment: Text.AlignVCenter
    }

    FontMetrics { id: periodMetrics; font: periodText.font }

    Text {
      id: periodText

      x: timeText.x + Math.ceil(timeText.implicitWidth - timeText.font.letterSpacing) + 4
      y: 35 + periodMetrics.capitalHeight - baselineOffset
      visible: !root.hour24
      text: root.period
      color: Shell.Theme.sidebarForeground
      opacity: 0.7
      font.family: Shell.Theme.fontFamily
      font.weight: Font.Medium
      font.pixelSize: 11
      font.letterSpacing: 0.11
    }

    Rectangle {
      id: dateBox
      visible: root.showsDate

      x: 104
      y: 9
      width: 40
      height: 40
      radius: 6
      color: "transparent"
      border.width: 1
      border.color: Shell.Theme.colors.clockChipBorder
      antialiasing: true

      FontMetrics { id: dateMetrics; font: weekdayText.font }

      Text {
        id: weekdayText

        x: 1
        y: 9 + dateMetrics.capitalHeight - baselineOffset
        width: parent.width - 2
        text: Qt.formatDateTime(root.previewTime, "ddd")
        color: Shell.Theme.sidebarForeground
        font.family: Shell.Theme.fontFamily
        font.weight: Font.Normal
        font.pixelSize: 13
        horizontalAlignment: Text.AlignHCenter
      }

      Text {
        x: 1
        y: 22 + dateMetrics.capitalHeight - baselineOffset
        width: parent.width - 2
        text: String(root.previewTime.getDate())
        color: Shell.Theme.sidebarForeground
        font.family: Shell.Theme.fontFamily
        font.weight: Font.Normal
        font.pixelSize: 13
        horizontalAlignment: Text.AlignHCenter
      }
    }

    Battery.Bar {
      y: 54
      height: root.low ? 57 : 17
      visible: root.battery
      onClicked: root.popupRequested("battery")
    }

    Rectangle {
      x: 12
      y: 71
      width: 132
      height: 32
      radius: 4
      visible: root.low
      color: Qt.alpha(Battery.State.lowColor, 0.1)

      FontMetrics { id: bannerMetrics; font: bannerText.font }

      Text {
        id: bannerText
        anchors.horizontalCenter: parent.horizontalCenter
        y: (parent.height - bannerMetrics.capitalHeight) / 2 + bannerMetrics.capitalHeight - baselineOffset
        text: "Battery at " + Battery.State.level + "%"
        color: Battery.State.lowColor
        font.family: Shell.Theme.fontFamily
        font.weight: Font.Medium
        font.pixelSize: 13
      }
    }
  }

  Item {
    id: collapsedContent
    width: Shell.Theme.sidebarCardCollapsedWidth
    height: parent.height
    visible: root.collapsedProgress > 0.001

    readonly property real topPadding: 16
    readonly property real lineStep: 13
    readonly property real dateTop: 75 - root.periodInset - root.badgeInset
    readonly property color dividerColor: Shell.Theme.sidebarDivider
    FontMetrics {
      id: compactMetrics
      font.family: Shell.Theme.plexFontFamily
      font.pixelSize: 13
    }

    Text {
      x: 0
      y: collapsedContent.topPadding + compactMetrics.capitalHeight - baselineOffset
      width: parent.width
      text: Qt.formatTime(root.previewTime, root.hour24 ? "HH" : "hh AP").split(" ")[0]
      color: root.compactInk
      opacity: Shell.Theme.ramp(root.collapsedProgress, 0.00, 0.32)
      font.family: Shell.Theme.plexFontFamily
      font.weight: Font.Normal
      font.pixelSize: 13
      horizontalAlignment: Text.AlignHCenter
    }

    Text {
      x: 0
      y: collapsedContent.topPadding + collapsedContent.lineStep + compactMetrics.capitalHeight - baselineOffset
      width: parent.width
      text: Qt.formatTime(root.previewTime, "mm")
      color: root.compactInk
      opacity: Shell.Theme.ramp(root.collapsedProgress, 0.12, 0.44)
      font.family: Shell.Theme.plexFontFamily
      font.weight: Font.Normal
      font.pixelSize: 13
      horizontalAlignment: Text.AlignHCenter
    }

    Text {
      x: 0
      y: collapsedContent.topPadding + 2 * collapsedContent.lineStep + compactMetrics.capitalHeight - baselineOffset
      width: parent.width
      visible: !root.hour24
      text: root.period
      color: root.compactInk
      opacity: 0.3 * Shell.Theme.ramp(root.collapsedProgress, 0.24, 0.56)
      font.family: Shell.Theme.plexFontFamily
      font.weight: Font.Normal
      font.pixelSize: 13
      horizontalAlignment: Text.AlignHCenter
    }

    Rectangle {
      id: compactDivider
      visible: root.showsDate && !root.badge
      anchors.horizontalCenter: parent.horizontalCenter
      y: 63 - root.periodInset - height / 2
      width: 16
      height: 1
      color: collapsedContent.dividerColor
      opacity: Shell.Theme.ramp(root.collapsedProgress, 0.36, 0.68)
    }
    Loader {
      id: badgeSlot
      x: 14; y: 61 - root.periodInset
      sourceComponent: root.badge
    }

    Text {
      x: 0
      visible: root.showsDate
      y: collapsedContent.dateTop + compactMetrics.capitalHeight - baselineOffset
      width: parent.width
      text: Qt.formatDateTime(root.previewTime, "ddd").slice(0, 2).toUpperCase()
      color: root.compactInk
      opacity: 0.5 * Shell.Theme.ramp(root.collapsedProgress, 0.48, 0.80)
      font.family: Shell.Theme.plexFontFamily
      font.weight: Font.Normal
      font.pixelSize: 13
      horizontalAlignment: Text.AlignHCenter
    }

    Text {
      x: 0
      visible: root.showsDate
      y: collapsedContent.dateTop + collapsedContent.lineStep + compactMetrics.capitalHeight - baselineOffset
      width: parent.width
      text: Qt.formatDate(root.previewTime, "dd")
      color: root.compactInk
      opacity: Shell.Theme.ramp(root.collapsedProgress, 0.60, 0.92)
      font.family: Shell.Theme.plexFontFamily
      font.weight: Font.Normal
      font.pixelSize: 13
      horizontalAlignment: Text.AlignHCenter
    }

    Rectangle {
      anchors.horizontalCenter: parent.horizontalCenter
      y: 110 - root.dateInset - height / 2
      width: 16
      height: 1
      visible: root.battery
      color: collapsedContent.dividerColor
    }

    Battery.Compact {
      x: 8
      y: 115 - root.dateInset
      visible: root.battery
      ink: root.batteryInk
      onClicked: root.popupRequested("battery")
    }
  }
}
