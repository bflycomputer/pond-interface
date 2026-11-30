pragma ComponentBehavior: Bound
import QtQuick
import "." as Display
import ".." as Settings
import "../.." as Shell
import "Geometry.js" as Geometry

Settings.Modal {
  id: root
  objectName: "displayPanel"
  title: "Display"; closeLabel: "Back to Appearance"; bodyTop: 77
  contentHeight: fields.y + fields.height + 30
  titleOpacity: dropdownField ? 0.3 : 1
  property string dropdownField: ""
  property real dropdownCenter: 0
  readonly property var monitor: Display.State.selected
  readonly property bool multiple: Display.State.monitors.length > 1
  readonly property var rows: {
    const m = monitor;
    if (!m) return [];
    const result = [];
    if (m.scales.length > 1) result.push({key:"scale",title:"Scale",value:m.scale + "x",current:String(m.scale),options:m.scales.map(s=>({label:s+"x",value:String(s)}))});
    if (m.resolutions.some(r=>r.value!==m.width+"x"+m.height)) result.push({key:"resolution",title:"Resolution",value:m.width+" x "+m.height,current:m.width+"x"+m.height,options:m.resolutions});
    if (m.rates.some(r=>r.value!==String(m.refresh))) result.push({key:"refresh",title:"Refresh rate",value:(m.refresh/1000).toFixed(3).replace(/\.?0+$/, "")+" Hz",current:String(m.refresh),options:m.rates});
    if (m.vrrSupported) result.push({key:"vrr",title:"Adaptive sync",value:m.vrrEnabled?"On":"Off",current:"",options:[],toggle:true,checked:m.vrrEnabled});
    if (multiple) result.push({key:"sidebar",title:"Sidebar",value:"",current:"",options:[],toggle:true,checked:Shell.Displays.hasSidebar(m.name)});
    return result;
  }
  readonly property var dropdownRow: rows.find(r=>r.key===dropdownField) || null
  onBackRequested: { if (dropdownField) closeDropdown(); else Settings.State.back(); }
  Keys.onEscapePressed: { if (dropdownField) closeDropdown(); else Settings.State.back(); }
  Connections {
    target: Display.State
    function onMonitorsChanged() { root.closeDropdown(); }
    function onSelectedNameChanged() { root.closeDropdown(); }
  }
  function closeDropdown() { dropdownField = ""; forceActiveFocus(); }
  function openDropdown(row, field) {
    const p = field.mapToItem(root,0,field.height/2);
    dropdownCenter = p.y;
    dropdownField = row.key;
    Qt.callLater(() => { const menu = dropdownLoader.item as Settings.Dropdown; if (menu) menu.forceActiveFocus(); });
  }
  Rectangle {
    id: preview
    objectName: "displayPreview"
    x: 30; width: root.width - 60; height: 281; radius: 16
    color: "transparent"; border.width: 1; border.color: Shell.PanelStyle.outline
    opacity: root.dropdownField ? 0.3 : 1
    enabled: !root.dropdownField && !Display.State.busy
    Item {
      id: previewArea
      width: parent.width; height: parent.height - 48
      readonly property var layout: Geometry.fit(Display.State.geometry,width,height,48,286)
      readonly property real inset: Display.State.monitors.length > 1 ? 4 : 0
      Repeater {
        model: Display.State.monitors
        delegate: Display.Monitor {
          id: monitorTile
          required property var modelData
          objectName: "displayMonitor" + modelData.name
          x: previewArea.layout.x + modelData.logical.x * previewArea.layout.scale + previewArea.inset
          y: previewArea.layout.y + modelData.logical.y * previewArea.layout.scale + previewArea.inset
          width: Math.max(20,modelData.logical.width * previewArea.layout.scale - 2 * previewArea.inset)
          height: Math.max(20,modelData.logical.height * previewArea.layout.scale - 2 * previewArea.inset)
          title: root.multiple ? "Display " + Shell.Displays.number(modelData.name) : ""
          label: modelData.label
          selected: root.multiple && modelData.name === Display.State.selectedName
          hovered: tileHover.hovered
          activeFocusOnTab: true
          Accessible.role: Accessible.RadioButton; Accessible.name: (title ? title + ", " : "") + label + ", " + modelData.name
          Accessible.checked: selected
          Accessible.onPressAction: Display.State.select(modelData.name)
          Keys.onSpacePressed: Display.State.select(modelData.name)
          Keys.onReturnPressed: Display.State.select(modelData.name)
          HoverHandler { id: tileHover; cursorShape: Qt.PointingHandCursor }
          TapHandler { onTapped: Display.State.select(monitorTile.modelData.name) }
        }
      }
      Text {
        anchors.centerIn: parent; visible: !Display.State.monitors.length
        text: Display.State.loaded ? "No connected displays" : "Loading displays…"
        font.family: Shell.Theme.fontFamily; font.pixelSize: 15; color: Qt.alpha(Shell.Theme.colors.text, 0.7)
      }
    }
    Rectangle {
      objectName: "arrangeDisplays"
      x: 8; y: 233; width: 97; height: 40; radius: 12
      visible: root.multiple
      color: arrangeHover.hovered || activeFocus ? Shell.PanelStyle.rowHover : "transparent"
      activeFocusOnTab: visible && enabled
      Accessible.role: Accessible.Button; Accessible.name: "Arrange displays"
      Accessible.onPressAction: Settings.State.openPage("arrange")
      Keys.onReturnPressed: Settings.State.openPage("arrange")
      Keys.onSpacePressed: Settings.State.openPage("arrange")
      Text { anchors.centerIn: parent; text: "Arrange"; color: Shell.Theme.colors.text; opacity: 0.7; font.family: Shell.Theme.fontFamily; font.pixelSize: 15 }
      HoverHandler { id: arrangeHover; cursorShape: Qt.PointingHandCursor }
      TapHandler { onTapped: Settings.State.openPage("arrange") }
    }
    Rectangle {
      id: makePrimary
      objectName: "makePrimaryDisplay"
      anchors.horizontalCenter: parent.horizontalCenter
      y: 233; width: makePrimaryText.implicitWidth + 40; height: 40; radius: 12
      visible: root.multiple && !!root.monitor && root.monitor.name !== Shell.Displays.primary
      color: makePrimaryHover.hovered || activeFocus ? Shell.PanelStyle.rowHover : "transparent"
      activeFocusOnTab: visible && enabled
      function apply() { Display.State.change("primary", ""); }
      Accessible.role: Accessible.Button; Accessible.name: "Make primary display"
      Accessible.onPressAction: apply()
      Keys.onReturnPressed: apply()
      Keys.onSpacePressed: apply()
      Text { id: makePrimaryText; anchors.centerIn: parent; text: "Make primary"; color: Shell.Theme.colors.text; opacity: 0.7; font.family: Shell.Theme.fontFamily; font.pixelSize: 15 }
      HoverHandler { id: makePrimaryHover; cursorShape: Qt.PointingHandCursor }
      TapHandler { onTapped: makePrimary.apply() }
    }
    Row {
      anchors.right: parent.right; anchors.rightMargin: 8
      y: 233
      visible: !!root.monitor
      Repeater {
        model: ["counterclockwise", "clockwise"]
        delegate: Shell.IconButton {
          id: rotationButton
          required property string modelData
          readonly property bool highlighted: enabled && (hovered || activeFocus)
          objectName: "rotateDisplay" + modelData
          width: 40; height: 40
          iconWidth: 16; iconHeight: 16
          iconSource: Qt.resolvedUrl("../../assets/rotate.svg")
          mirrorIcon: modelData === "counterclockwise"
          animateGlyphOpacity: false
          glyphOpacity: highlighted ? 1 : 0.7
          activeFocusOnTab: enabled
          accessibleName: "Rotate display 90° " + modelData
          Accessible.role: Accessible.Button
          Accessible.name: accessibleName
          Accessible.onPressAction: rotateDisplay()
          Keys.onReturnPressed: rotateDisplay()
          Keys.onSpacePressed: rotateDisplay()
          onClicked: rotateDisplay()
          function rotateDisplay() {
            if (enabled) Display.State.change("rotate", modelData);
          }
          Rectangle {
            anchors.fill: parent; z: -1; radius: 12
            color: rotationButton.highlighted ? Shell.PanelStyle.rowHover : "transparent"
          }
        }
      }
    }
  }
  Column {
    id: fields
    x: 30; y: 292; width: root.width - 60; spacing: 8
    Repeater {
      model: root.rows.length
      delegate: Settings.Field {
        id: field
        required property int index
        readonly property var modelData: root.rows[index] || {key: "", title: "", value: ""}
        objectName: "displayField" + modelData.key
        width: fields.width
        title: modelData.title; value: modelData.value
        toggle: !!modelData.toggle; checked: !!modelData.checked
        highlighted: root.dropdownField === modelData.key
        opacity: root.dropdownField && !highlighted ? 0.3 : 1
        enabled: !Display.State.busy && !root.dropdownField
        onClicked: root.openDropdown(modelData, field)
        onToggled: checked => {
          if (modelData.key === "sidebar") Shell.Displays.setSidebar(root.monitor.name, checked);
          else Display.State.change("vrr",checked ? "on" : "off");
        }
      }
    }
    Text {
      width: parent.width; visible: !!Display.State.error
      text: Display.State.error; color: "#ffb4ab"; wrapMode: Text.Wrap
      font.family: Shell.Theme.fontFamily; font.pixelSize: 13
    }
  }
  overlay: [
    MouseArea {
      anchors.fill: parent; visible: !!root.dropdownField
      onClicked: root.closeDropdown()
      onWheel: event => { event.accepted = true; }
    },
    Loader {
      id: dropdownLoader
      objectName: "displayDropdownLoader"
      active: !!root.dropdownRow
      x: root.width - width - 38
      y: Math.max(60,Math.min(root.dropdownCenter - height/2,root.height-height-24))
      sourceComponent: Component {
        Settings.Dropdown {
          objectName: "displayDropdown"
          maximumHeight: Math.max(56,root.height-84)
          width: root.dropdownField === "scale" ? 226 : 276
          options: root.dropdownRow ? root.dropdownRow.options : []
          currentValue: root.dropdownRow ? root.dropdownRow.current : ""
          onDismissed: root.closeDropdown()
          onSelected: value => { const field = root.dropdownField; root.closeDropdown(); Display.State.change(field,value); }
        }
      }
    }
  ]
}
