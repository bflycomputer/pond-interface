import QtQuick

// Grid shared by the desktop and the editor, centered in the given area.
QtObject {
  id: root
  property real width: 0
  property real height: 0
  readonly property int cell: 104
  readonly property int gap: 12
  readonly property int columns: Math.max(1, Math.floor((width - 2 * gap) / cell))
  readonly property int rows: Math.max(1, Math.floor((height - 2 * gap) / cell))
  readonly property real left: Math.round((width - columns * cell) / 2)
  readonly property real top: Math.round((height - rows * cell) / 2)

  // Keep a widget saved on a larger display inside this one.
  function clamp(widget) {
    const w = Math.min(widget.cols, columns), h = Math.min(widget.rows, rows);
    return { col: Math.max(0, Math.min(widget.col, columns - w)),
      row: Math.max(0, Math.min(widget.row, rows - h)), cols: w, rows: h };
  }
  function frame(widget) {
    const at = clamp(widget);
    return Qt.rect(left + at.col * cell + gap / 2, top + at.row * cell + gap / 2,
        at.cols * cell - gap, at.rows * cell - gap);
  }
  function free(place, widgets, ignoredId) {
    return place.col >= 0 && place.row >= 0 && place.col + place.cols <= columns && place.row + place.rows <= rows
        && widgets.every(widget => {
          if (widget.id === ignoredId) return true;
          const other = clamp(widget);
          return place.col >= other.col + other.cols || other.col >= place.col + place.cols
              || place.row >= other.row + other.rows || other.row >= place.row + place.rows;
        });
  }
  function firstFree(cols, rowCount, widgets) {
    for (let row = 0; row + rowCount <= rows; ++row)
      for (let col = 0; col + cols <= columns; ++col)
        if (free({ col: col, row: row, cols: cols, rows: rowCount }, widgets, "")) return { col: col, row: row };
    return null;
  }
}
