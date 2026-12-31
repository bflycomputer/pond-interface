import QtQuick
import "." as Installs
import ".." as Shell
import "../updates" as Updates

Shell.Card {
  id: root
  property real collapseProgress: 0
  property bool horizontal: false
  readonly property int columns: horizontal ? Math.max(1, count) : 1
  readonly property real widthProgress: Shell.Theme.collapseWidth(collapseProgress)
  readonly property int contentPadding: 4
  readonly property int rowHeight: Shell.Theme.sidebarCardCollapsedWidth - 2 * contentPadding
  readonly property int count: Installs.State.jobs.count
  implicitWidth: columns * Shell.Theme.lerp(Shell.Theme.sidebarCardExpandedWidth,
      Shell.Theme.sidebarCardCollapsedWidth, widthProgress)
  implicitHeight: count === 0 ? 0
      : 2 * contentPadding + rows.implicitHeight
  visible: count > 0
  radius: Shell.Theme.lerp(12, Shell.Theme.sidebarCardRadius, widthProgress)

  Grid {
    id: rows
    columns: root.columns
    y: root.contentPadding
    width: root.width
    Repeater {
      model: Installs.State.jobs
      delegate: Item {
        id: row
        required property int index
        required property string jobId
        required property string name
        required property string status
        required property real progress
        required property string icon
        required property bool removal
        readonly property bool canLaunch: status === "installed" && jobId !== "system-update"
            && Installs.State.findApp(name) !== null
        readonly property bool showDismiss: dismiss.visible && (rowHover.hovered || dismiss.hovered)
        readonly property bool uninstall: status === "uninstalling" || status === "uninstalled"
        readonly property bool installFailed: status === "failed" && !removal
            && jobId !== "system-update"
        readonly property string summary: status === "installed" ? "Installed"
            : status === "uninstalling" ? "Uninstalling" : status === "uninstalled" ? "Uninstalled"
            : installFailed ? "Failed to install." : status === "failed" ? "Failed"
            : progress < 0 ? "Installing"
            : "Installing " + Math.round(progress * 100) + "%"
        width: root.width / root.columns
        height: root.horizontal ? root.rowHeight : Shell.Theme.lerp(installFailed ? 59 : uninstall ? 52 : root.rowHeight,
            root.rowHeight, root.widthProgress)
        Accessible.role: Accessible.ListItem
        Accessible.name: jobId === "system-update" ? name : name + ": " + summary
        Accessible.onPressAction: Installs.State.dismiss(jobId)

        HoverHandler { id: rowHover }
        Item {
          id: line
          z: 1
          x: root.contentPadding
          width: Math.max(0, parent.width - root.rowHeight - 2 * root.contentPadding)
          height: row.installFailed ? root.rowHeight : parent.height
          opacity: 1 - Shell.Theme.ramp(root.collapseProgress, 0, 0.3)
          HoverFill {
            anchors.fill: parent
            active: row.canLaunch && nameHover.hovered
          }
          Image {
            id: appIcon
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            width: 16
            height: 16
            visible: status === Image.Ready
            source: row.icon
            sourceSize: Qt.size(32, 32)
            fillMode: Image.PreserveAspectFit
          }
          Text {
            id: label
            x: appIcon.visible ? 36 : 12
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: 1
            width: Math.max(0, parent.width - 12 - x)
            text: row.uninstall ? row.summary + "\n" + row.name : row.name
            textFormat: Text.PlainText
            elide: Text.ElideRight
            wrapMode: row.uninstall ? Text.WordWrap : Text.NoWrap
            maximumLineCount: row.uninstall ? 2 : 1
            lineHeightMode: row.uninstall ? Text.FixedHeight : Text.ProportionalHeight
            lineHeight: row.uninstall ? 19 : 1
            color: Shell.Theme.colors.text
            font.family: Shell.Theme.fontFamily
            font.pixelSize: 13
            font.weight: Font.Medium
          }
          Text {
            visible: row.installFailed && !root.horizontal
            x: label.x
            anchors.baseline: parent.top
            anchors.baselineOffset: 47
            text: row.summary
            color: Shell.Theme.colors.text
            opacity: 0.7
            font: label.font
          }
          HoverHandler {
            id: nameHover
            cursorShape: row.canLaunch ? Qt.PointingHandCursor : Qt.ArrowCursor
          }
          TapHandler {
            enabled: row.canLaunch
            onTapped: Installs.State.launch(row.jobId)
          }
        }
        Installs.Indicator {
          id: indicator
          visible: (row.jobId !== "system-update" || row.status !== "installing") && !row.showDismiss
          x: dismiss.x + (dismiss.width - width) / 2
          y: (line.height - height) / 2
          progress: row.progress
          status: row.status
        }
        Updates.Indicator {
          id: updateIndicator
          visible: row.jobId === "system-update" && row.status === "installing"
          x: indicator.x
          y: indicator.y
        }
        Shell.IconButton {
          id: dismiss
          visible: !Installs.State.active(row.status)
          opacity: row.showDismiss ? 1 : 0
          x: parent.width - width - root.contentPadding
          width: root.rowHeight
          height: line.height
          iconSource: Qt.resolvedUrl("../assets/installs/cross.svg")
          iconWidth: 16
          iconHeight: 16
          onClicked: Installs.State.dismiss(row.jobId)
          HoverFill {
            anchors.fill: parent
            z: -1
            active: dismiss.hovered
          }
        }
      }
    }
  }

  component HoverFill: Rectangle {
    property bool active
    radius: root.radius - root.contentPadding
    color: Shell.Theme.colors.installHover
    opacity: active ? 1 : 0
    Behavior on opacity { Shell.HoverAnimation {} }
  }
}
