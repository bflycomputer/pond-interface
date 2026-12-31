pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Pond.Screenshot as Screenshot
import "desktop" as Desktop

Singleton {
  id: root

  property var workspaces: []
  property var keyboardLayouts: []
  property int keyboardLayoutIndex: 0
  signal keyboardLayoutSwitched
  property bool overviewOpen: false
  property var dragOrigin: null
  property bool _workspaceLauncherOpen: false
  property var _launchWorkspace: null
  // Window ids, most recently focused first.
  property var _focusOrder: []
  property var _windows: ({})
  property var _appInfoCache: ({})
  property ListModel workspaceRows: ListModel {}
  readonly property string focusedOutputName: {
    for (const workspace of workspaces) {
      if (workspace.isFocused)
        return String(workspace.output || "");
    }
    return "";
  }
  function focusWindow(id) {
    Quickshell.execDetached(["niri", "msg", "action", "focus-window", "--id", String(id)]);
  }

  function focusWorkspace(id) {
    _move([{ FocusWorkspace: { reference: { Id: id } } }], () => {});
  }

  function onFocusedOutput(workspaceId) {
    return workspaces.some(w => w.id === workspaceId && w.output === focusedOutputName);
  }

  function openLauncher(workspaceId) {
    const workspace = workspaces.find(workspace => workspace.id === workspaceId);
    if (!workspace) return;
    _move(workspace.isFocused ? [] : [{ FocusWorkspace: { reference: { Id: workspaceId } } }], success => {
      if (success) Quickshell.execDetached(["vicinae", "open"]);
    });
  }

  function appWindows(entry) {
    return Object.values(_windows).filter(w => w.appId
        && DesktopEntries.heuristicLookup(w.appId)?.id === entry.id);
  }

  // Switch to the app's last used window, or open the app if it has none.
  function openApp(entry) {
    if (!cycleWindows(appWindows(entry))) entry.execute();
  }

  // Focus the last used of these windows. When that one is already in use, move
  // on to the next. Returns false when there is none.
  function cycleWindows(windows) {
    if (!windows.length) return false;
    const age = id => { const index = _focusOrder.indexOf(id); return index < 0 ? Infinity : index; };
    const sorted = windows.slice().sort((a, b) => age(a.id) - age(b.id) || a.id - b.id);
    const inUse = sorted[0].id === _focusOrder[0]
        && workspaces.some(w => w.id === sorted[0].workspaceId && w.isFocused);
    focusWindow((inUse && sorted.length > 1 ? sorted[sorted.length - 1] : sorted[0]).id);
    return true;
  }

  // The windows on a workspace, in the order their columns appear.
  function workspaceWindows(workspaceId) {
    const position = w => w.layout?.pos_in_scrolling_layout ?? [Infinity, Infinity];
    return Object.values(_windows).filter(w => w.workspaceId === workspaceId && w.appId)
        .sort((a, b) => position(a)[0] - position(b)[0] || position(a)[1] - position(b)[1] || a.id - b.id);
  }

  // What to show for a window's app: its desktop entry when there is one, so it
  // matches a pinned app, and its icon.
  function windowApp(appId) {
    const entry = DesktopEntries.heuristicLookup(appId) || DesktopEntries.byId(appId)
        || DesktopEntries.byId(appId.toLowerCase()) || null;
    return { key: entry?.id || appId, entry: entry, name: entry?.name || appId,
             iconSource: _appInfo(appId).iconSource };
  }

  // Go to the workspace below the one shown on this output, then run launch().
  // The last workspace is always empty, so from there the app opens in place.
  function launchBelow(outputName, launch) {
    const onOutput = workspaces.filter(w => w.output === outputName).sort((a, b) => a.idx - b.idx);
    const current = onOutput.find(w => w.isActive);
    const target = onOutput.find(w => w.idx > current?.idx) ?? current;
    if (!target || target.isFocused) { launch(); return; }
    // An app is on its way, so do not open the launcher on an empty workspace.
    _launchWorkspace = target.id;
    const started = _move([{ FocusWorkspace: { reference: { Id: target.id } } }], success => {
      if (!success) _launchWorkspace = null;
      launch();
    });
    if (!started) { _launchWorkspace = null; launch(); }
  }

  function moveWindow(id, workspaceId, slot, done) {
    const actions = _windowMoveActions(id, workspaceId, slot);
    return actions !== null && _move(actions, done);
  }

  function _windowMoveActions(id, workspaceId, slot) {
    const window = _windows[id];
    const target = workspaces.find(w => w.id === workspaceId);
    if (!window || !target)
      return null;
    const actions = [];
    // niri only animates the move when the workspace is given by index, which is per output.
    const sameOutput = workspaces.some(w => w.id === window.workspaceId && w.output === target.output);
    if (window.workspaceId !== workspaceId)
      actions.push({ MoveWindowToWorkspace: { window_id: id,
        reference: sameOutput ? { Index: target.idx } : { Id: workspaceId },
        focus: onFocusedOutput(workspaceId) } });
    if (!onFocusedOutput(workspaceId))
      return actions;
    if (window.isFloating)
      actions.push({ MoveWindowToTiling: { id: id } });
    else if (window.workspaceId === workspaceId && Object.values(_windows).filter(w =>
        w.workspaceId === workspaceId && !w.isFloating
        && _layoutPos(w)[0] === _layoutPos(window)[0]).length > 1)
      actions.push({ ConsumeOrExpelWindowRight: { id: id } });
    actions.push({ FocusWindow: { id: id } }, { MoveColumnToIndex: { index: slot + 1 } });
    return actions;
  }

  function windowExists(id) { return _windows[id] !== undefined; }

  function showWindowOverview(id, done) {
    const window = _windows[id];
    const workspace = workspaces.find(w => w.id === window?.workspaceId);
    if (!workspace || dragOrigin) return false;
    dragOrigin = Object.assign({}, window, { workspaceName: workspace.name,
      overviewOpen: overviewOpen, stackSize: Object.values(_windows).filter(w =>
        w.workspaceId === window.workspaceId && !w.isFloating
        && _layoutPos(w)[0] === _layoutPos(window)[0]).length });
    const actions = onFocusedOutput(window.workspaceId) ? [{ FocusWindow: { id: id } }] : [];
    // Keep the source workspace available if its last window is previewed elsewhere.
    if (!workspace.name)
      actions.push({ SetWorkspaceName: { workspace: { Id: workspace.id },
        name: "pond-drag-" + Quickshell.processId + "-" + workspace.id } });
    actions.push({ OpenOverview: {} });
    return _move(actions, done);
  }

  function finishWindowDrag(restore, done) {
    const origin = dragOrigin;
    if (!origin) return false;
    const actions = restore && windowExists(origin.id)
        ? _windowMoveActions(origin.id, origin.workspaceId,
            Math.max(0, _layoutPos(origin)[0] - 1)) : [];
    if (!actions) return false;
    if (restore && windowExists(origin.id)) {
      if (origin.isFloating)
        actions.push({ MoveWindowToFloating: { id: origin.id } });
      else if (origin.stackSize > 1 && onFocusedOutput(origin.workspaceId)) {
        actions.push({ ConsumeOrExpelWindowRight: { id: origin.id } });
        for (let row = origin.stackSize; row > _layoutPos(origin)[1]; row--)
          actions.push({ MoveWindowUp: {} });
      }
    }
    if (!restore && onFocusedOutput(origin.workspaceId) && windowExists(origin.id)
        && !onFocusedOutput(_windows[origin.id].workspaceId))
      actions.push({ FocusWorkspace: { reference: { Id: origin.workspaceId } } });
    if (!origin.workspaceName)
      actions.push({ UnsetWorkspaceName: { reference: { Id: origin.workspaceId } } });
    actions.push(origin.overviewOpen ? { OpenOverview: {} } : { CloseOverview: {} });
    return _move(actions, success => {
      dragOrigin = null;
      _recompute();
      done(success);
    });
  }

  function moveWorkspace(id, targetId, done) {
    const target = workspaces.find(w => w.id === targetId);
    if (!target || !workspaces.some(w => w.id === id && w.output === target.output))
      return false;
    return _move([{ MoveWorkspaceToIndex: { reference: { Id: id }, index: target.idx } }], done);
  }

  property var _moveActions: []
  property var _moveDone: null

  function _move(actions, done) {
    if (_moveDone)
      return false;
    _moveActions = actions;
    _moveDone = done;
    moveTimeout.restart();
    moveSocket.connected = true;
    return true;
  }

  function _nextMoveAction() {
    if (_moveActions.length === 0) {
      _finishMove(true);
      return;
    }
    moveSocket.write(JSON.stringify({ Action: _moveActions.shift() }) + "\n");
    moveSocket.flush();
  }

  function _finishMove(success) {
    const done = _moveDone;
    _moveDone = null;
    _moveActions = [];
    moveTimeout.stop();
    moveSocket.connected = false;
    if (done)
      done(success);
  }

  Socket {
    id: moveSocket
    path: Quickshell.env("NIRI_SOCKET")
    onConnectedChanged: {
      if (connected) root._nextMoveAction();
      else if (root._moveDone) root._finishMove(false);
    }
    onError: root._finishMove(false)
    parser: SplitParser {
      onRead: line => {
        const reply = JSON.parse(line);
        if (reply.Err) root._finishMove(false);
        else root._nextMoveAction();
      }
    }
  }

  Timer {
    id: moveTimeout
    interval: 1500
    onTriggered: root._finishMove(false)
  }

  function appMatches(appId, appName, desktopEntry) {
    function normalize(value) {
      return String(value || "").toLowerCase().replace(/\.desktop$/, "").replace(/[^a-z0-9]+/g, "");
    }
    const wanted = desktopEntry || appName;
    if (!appId || !wanted) return false;
    const entry = DesktopEntries.heuristicLookup(appId);
    const target = DesktopEntries.heuristicLookup(wanted);
    if (entry && target) return entry.id === target.id;
    return [appId, entry?.id, entry?.name].some(value => normalize(value) === normalize(wanted));
  }

  function focusApp(appName, desktopEntry) {
    const window = Object.values(_windows).find(w => appMatches(w.appId, appName, desktopEntry));
    if (window) focusWindow(window.id);
    return !!window;
  }

  Process {
    id: stream
    command: ["niri", "msg", "-j", "event-stream"]
    running: true
    stdout: SplitParser {
      onRead: line => {
        try {
          root._handleEvent(JSON.parse(line));
        } catch (e) {
          console.log("pond: bad event line:", e);
        }
      }
    }
    onExited: restartTimer.start()
  }

  Timer {
    id: restartTimer
    interval: 1500
    onTriggered: stream.running = true
  }

  function _handleEvent(ev) {
    if (ev.KeyboardLayoutsChanged) {
      keyboardLayouts = ev.KeyboardLayoutsChanged.keyboard_layouts.names;
      keyboardLayoutIndex = ev.KeyboardLayoutsChanged.keyboard_layouts.current_idx;
      return;
    } else if (ev.KeyboardLayoutSwitched) {
      keyboardLayoutIndex = ev.KeyboardLayoutSwitched.idx;
      keyboardLayoutSwitched();
      return;
    } else if (ev.ScreenshotCaptured) {
      Screenshot.State.receive(ev.ScreenshotCaptured.path, Displays.sidebarFor(focusedOutputName));
      return;
    } else if (ev.OverviewOpenedOrClosed) {
      overviewOpen = ev.OverviewOpenedOrClosed.is_open;
    } else if (ev.WorkspacesChanged) {
      const list = ev.WorkspacesChanged.workspaces.map(w => ({
        id: w.id, idx: w.idx, name: w.name || "", output: w.output || "",
        activeWindowId: w.active_window_id,
        isActive: !!w.is_active, isFocused: !!w.is_focused, isUrgent: !!w.is_urgent
      }));
      list.sort((a, b) => {
        const outputOrder = a.output.localeCompare(b.output);
        return outputOrder !== 0 ? outputOrder : a.idx - b.idx;
      });
      workspaces = list;
    } else if (ev.WorkspaceActivated) {
      const a = ev.WorkspaceActivated;
      const target = workspaces.find(w => w.id === a.id);
      workspaces = workspaces.map(w => Object.assign({}, w, {
        isActive: target && w.output === target.output ? w.id === a.id : w.isActive,
        isFocused: a.focused ? w.id === a.id : w.isFocused
      }));
      const launching = a.id === _launchWorkspace;
      if (a.focused) _launchWorkspace = null;
      if (a.focused && !launching && target && !target.isFocused && !dragOrigin && !overviewOpen
          // The launcher would cover the desktop's widgets.
          && !Desktop.State.on(target.output).length
          && !Object.values(_windows).some(w => w.workspaceId === a.id)) {
        _workspaceLauncherOpen = true;
        Quickshell.execDetached(["vicinae", "open"]);
      }
    } else if (ev.WorkspaceActiveWindowChanged) {
      const a = ev.WorkspaceActiveWindowChanged;
      workspaces = workspaces.map(w => w.id === a.workspace_id
          ? Object.assign({}, w, { activeWindowId: a.active_window_id }) : w);
    } else if (ev.WindowsChanged) {
      const wins = {};
      for (const w of ev.WindowsChanged.windows)
        wins[w.id] = _mapWindow(w);
      const time = w => (w.focus_timestamp?.secs ?? 0) + (w.focus_timestamp?.nanos ?? 0) / 1e9;
      _focusOrder = ev.WindowsChanged.windows.slice().sort((a, b) => time(b) - time(a)).map(w => w.id);
      _windows = wins;
    } else if (ev.WindowOpenedOrChanged) {
      const w = _mapWindow(ev.WindowOpenedOrChanged.window);
      const wins = Object.assign({}, _windows);
      if (w.isFocused) _noteFocus(w.id);
      if (w.isFocused)
        for (const id in wins) wins[id] = Object.assign({}, wins[id], { isFocused: false });
      wins[w.id] = w;
      _windows = wins;
    } else if (ev.WindowClosed) {
      const wins = Object.assign({}, _windows);
      delete _agents[wins[ev.WindowClosed.id]?.pid];
      delete wins[ev.WindowClosed.id];
      _focusOrder = _focusOrder.filter(id => id !== ev.WindowClosed.id);
      _windows = wins;
    } else if (ev.WindowFocusChanged) {
      const focused = ev.WindowFocusChanged.id;
      if (focused !== null) _noteFocus(focused);
      const wins = {};
      for (const id in _windows)
        wins[id] = Object.assign({}, _windows[id], { isFocused: _windows[id].id === focused });
      _windows = wins;
    } else if (ev.WindowLayoutsChanged) {
      const wins = Object.assign({}, _windows);
      for (const ch of ev.WindowLayoutsChanged.changes) {
        const id = Array.isArray(ch) ? ch[0] : ch.id;
        const layout = Array.isArray(ch) ? ch[1] : ch.layout;
        if (wins[id]) wins[id].layout = layout;
      }
      _windows = wins;
    } else {
      return;
    }
    const focusedWorkspace = workspaces.find(w => w.isFocused);
    if (_workspaceLauncherOpen && (overviewOpen || (focusedWorkspace
        && Object.values(_windows).some(w => w.workspaceId === focusedWorkspace.id)))) {
      _workspaceLauncherOpen = false;
      Quickshell.execDetached(["vicinae", "close"]);
    }
    _recompute();
  }

  function _noteFocus(id) { _focusOrder = [id].concat(_focusOrder.filter(other => other !== id)); }

  function _mapWindow(w) {
    return {
      id: w.id, pid: w.pid, workspaceId: w.workspace_id, isFocused: !!w.is_focused,
      isFloating: w.is_floating, layout: w.layout, appId: w.app_id || ""
    };
  }

  property var _agents: ({})

  IpcHandler {
    target: "agents"
    function status(pid: int, state: string, time: real): void {
      const old = root._agents[pid] || {};
      if (old.time > time)
        return;
      root._agents[pid] = { state: state, time: time };
      root._recompute();
    }
  }

  function _appInfo(appId) {
    if (_appInfoCache[appId])
      return _appInfoCache[appId];
    const lower = appId.toLowerCase();
    const entry = appId && (DesktopEntries.heuristicLookup(appId)
           || DesktopEntries.byId(appId)
           || DesktopEntries.byId(lower)
           || DesktopEntries.heuristicLookup(lower));
    const iconName = entry?.icon || lower;
    const info = {
      iconName: iconName,
      iconSource: entry ? root.iconSource(iconName)
          : Quickshell.iconPath(iconName, "application-x-executable")
    };
    if (entry)
      _appInfoCache[appId] = info;
    return info;
  }

  function iconSource(name) {
    return !Quickshell.hasThemeIcon(name) && _hicolorIcon(name)
        || Quickshell.iconPath(name, "application-x-executable");
  }

  function _hicolorIcon(name) {
    const dataHome = Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share";
    const dataDirs = (Quickshell.env("XDG_DATA_DIRS") || "/usr/local/share:/usr/share").split(":");
    for (const dir of [dataHome, ...dataDirs]) {
      for (const size of ["scalable", "512x512", "256x256", "128x128", "64x64", "48x48"]) {
        const path = dir + "/icons/hicolor/" + size + "/apps/" + name
            + (size === "scalable" ? ".svg" : ".png");
        if (Quickshell.iconPath(path, true))
          return "file://" + path;
      }
    }
    return "";
  }

  function _wsIdxOf(wsId) {
    for (const ws of workspaces)
      if (ws.id === wsId) return ws.idx;
    return 999;
  }

  function _layoutPos(w) {
    return w.layout && w.layout.pos_in_scrolling_layout
      ? w.layout.pos_in_scrolling_layout : [999, 999];
  }

  function _compareWindows(a, b) {
    const ws = _wsIdxOf(a.workspaceId) - _wsIdxOf(b.workspaceId);
    if (ws !== 0) return ws;
    const ap = _layoutPos(a), bp = _layoutPos(b);
    if (ap[0] !== bp[0]) return ap[0] - bp[0];
    if (ap[1] !== bp[1]) return ap[1] - bp[1];
    return a.id - b.id;
  }

  function _recompute() {
    // The drag's source delegate and drop slots must survive live window moves.
    if (dragOrigin) return;
    // Annotate workspace occupancy for the sidebar.
    const occupied = {};
    for (const id in _windows) {
        occupied[_windows[id].workspaceId] = true;
    }
    let changed = false;
    const anno = workspaces.map(w => {
      const has = !!occupied[w.id];
      if (has !== w.hasWindows) changed = true;
      return Object.assign({}, w, { hasWindows: has });
    });
    if (changed) workspaces = anno;

    const list = [];
    for (const id in _windows) {
        list.push(_windows[id]);
    }
    list.sort(_compareWindows);

    const windowsByWorkspace = {};
    for (const w of list) {
      if (!windowsByWorkspace[w.workspaceId])
        windowsByWorkspace[w.workspaceId] = [];
      windowsByWorkspace[w.workspaceId].push(w);
    }

    // Include every occupied workspace and exactly one creation workspace per
    // output. An already-selected empty workspace is the creation row; only
    // append a trailing empty workspace when every selected row is occupied.
    const byOutput = {};
    for (const ws of anno) {
      const outputName = ws.output || "";
      if (!byOutput[outputName])
        byOutput[outputName] = [];
      byOutput[outputName].push(ws);
    }

    const included = {};
    const creationRows = {};
    for (const outputName in byOutput) {
      const outputWorkspaces = byOutput[outputName];
      let anchorIndex = 0;
      let selectedEmpty = null;
      for (const ws of outputWorkspaces) {
        if (ws.hasWindows || ws.isActive || ws.isFocused)
          anchorIndex = Math.max(anchorIndex, ws.idx);
        if (ws.hasWindows || ws.isActive || ws.isFocused)
          included[ws.id] = true;
        if (!ws.hasWindows && (ws.isActive || ws.isFocused)
            && (!selectedEmpty || ws.isFocused))
          selectedEmpty = ws;
      }

      let creationWorkspace = selectedEmpty;
      if (!creationWorkspace) {
        for (const ws of outputWorkspaces) {
          if (!ws.hasWindows && ws.idx > anchorIndex
              && (!creationWorkspace || ws.idx < creationWorkspace.idx))
            creationWorkspace = ws;
        }
      }
      if (!creationWorkspace) {
        for (const ws of outputWorkspaces) {
          if (!ws.hasWindows && !included[ws.id]) {
            creationWorkspace = ws;
            break;
          }
        }
      }
      if (creationWorkspace) {
        included[creationWorkspace.id] = true;
        creationRows[creationWorkspace.id] = true;
      }
    }

    const rows = [];
    const rowOrdinals = {};
    const workspaceNumbers = {};
    for (const ws of anno) {
      if (!included[ws.id])
        continue;

      const wsWindows = windowsByWorkspace[ws.id] || [];
      const windowRecords = [];

      for (const w of wsWindows) {
        const info = _appInfo(w.appId);
        const agent = _agents[w.pid];
        const dotState = !agent?.state ? "" : agent.state === "blocked" ? "attention"
            : agent.state === "working" || agent.state === "unread" ? agent.state : "read";
        windowRecords.push({
          winId: w.id,
          iconName: info.iconName,
          iconSource: dotState ? "" : info.iconSource,
          dotState: dotState,
          loaderVariant: w.id % 4 + 1
        });
      }

      const outputName = ws.output || "";
      const rowOrdinal = rowOrdinals[outputName] || 0;
      rowOrdinals[outputName] = rowOrdinal + 1;
      const creationRow = !!creationRows[ws.id];
      const numberedRow = !creationRow || ws.isActive || ws.isFocused;
      let workspaceNumber = 0;
      if (numberedRow) {
        workspaceNumber = (workspaceNumbers[outputName] || 0) + 1;
        workspaceNumbers[outputName] = workspaceNumber;
      }

      rows.push({
        workspaceId: ws.id,
        outputName: outputName,
        isActive: !!ws.isActive,
        isCreationRow: creationRow,
        outputHasWindows: byOutput[outputName].some(workspace => workspace.hasWindows),
        activeWindowId: ws.activeWindowId ?? -1,
        windowsJson: JSON.stringify(windowRecords),
        sidebarRowOrdinal: rowOrdinal,
        sidebarWorkspaceNumber: workspaceNumber
      });
    }

    _syncModel(workspaceRows, rows, "workspaceId");
  }

  function _syncModel(model, desired, identityKey) {
    for (let i = 0; i < desired.length; i++) {
      const d = desired[i];
      let j = -1;
      for (let s = i; s < model.count; s++) {
        if (model.get(s)[identityKey] === d[identityKey]) { j = s; break; }
      }
      if (j === -1) {
        model.insert(i, d);
        continue;
      }
      if (j !== i)
        model.move(j, i, 1);
      const cur = model.get(i);
      for (const key of Object.keys(d))
        if (cur[key] !== d[key])
          model.setProperty(i, key, d[key]);
    }
    while (model.count > desired.length)
      model.remove(model.count - 1);
  }
}
