import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick 6.11
import QtQuick.Controls
import qs.Commons
import qs.Ui
import "NoteGeometry.js" as Geo
import "components" as NoteUi

Item {
  id: root

  property string omarchyPath: Quickshell.env("OMARCHY_PATH")
  property var bar: null
  property var anchorItem: null
  property var hostWidget: null

  property bool opened: false
  property bool settingsOpen: false
  property bool popoutSwitchClosing: false

  readonly property string homeDir: Quickshell.env("HOME")
  readonly property string pluginDir: homeDir + "/.config/omarchy/plugins/omanotes"
  readonly property string stateDir: homeDir + "/.local/state/omarchy/omanotes"
  readonly property string notesPath: stateDir + "/notes.txt"
  readonly property string settingsPath: stateDir + "/settings.json"

  property int fontSize: 14
  property string keybind: "SUPER + R"
  property bool stayOnTop: false
  property bool settingsLoaded: false
  property bool settingsDirty: false
  property bool stateDirReady: false
  property bool _pendingNotesWrite: false
  property bool _pendingSettingsWrite: false
  property bool _savingNotes: false
  property bool _savingSettings: false
  property bool _loadingNotes: false
  property bool _notesDirty: false
  property bool _applyingSettings: false
  property string _lastWrittenNotes: ""
  property string _lastWrittenSettings: ""

  readonly property int defaultCardWidth: Style.space(340)
  readonly property int defaultCardHeight: Style.space(420)
  readonly property int minCardWidth: Style.space(240)
  readonly property int minCardHeight: Style.space(220)
  property int cardWidth: defaultCardWidth
  property int cardHeight: defaultCardHeight
  property real freeX: -1
  property real freeY: -1
  property bool docked: true

  property bool recording: false
  property string pendingCombo: ""
  property string applyingCombo: ""
  property string recordError: ""
  property string applyStatus: ""
  property string applyError: ""

  property color noteBackground: Color.menu.background
  readonly property bool lightBackground: Geo.isLightColor(root.noteBackground)
  readonly property color foreground: root.lightBackground ? "#20242c" : Color.menu.text
  readonly property color border: root.lightBackground ? Qt.rgba(0, 0, 0, 0.22) : Color.menu.border
  readonly property var borderSpec: Border.surfaceSpec("menu", "border", root.border, Math.max(1, Style.space(2)))
  readonly property int cornerRadius: Style.cornerRadius
  readonly property string fontFamily: Style.font.menuFamily
  readonly property int contentMargin: Style.spacing.panelPadding
  readonly property int gap: Style.gapsOut

  // Selection formatting state, mirrored from the TextArea so the toolbar
  // can show the same kind of active indicator as the Pin button.
  property bool selBold: false
  property bool selItalic: false
  property bool selUnderline: false

  property bool dragging: false
  property bool resizing: false
  property real _dragStartX: 0
  property real _dragStartY: 0
  property real _resizeStartX: 0
  property real _resizeStartY: 0
  property real _resizeStartW: 0
  property real _resizeStartH: 0
  property real _resizePressX: 0
  property real _resizePressY: 0
  property int _resizeEdgeX: 0
  property int _resizeEdgeY: 0

  readonly property var popoutOwner: root.hostWidget || root
  readonly property var anchorWindow: (root.anchorItem && root.anchorItem.QsWindow) ? root.anchorItem.QsWindow.window : null
  readonly property var panelScreen: (root.anchorWindow && root.anchorWindow.screen)
    ? root.anchorWindow.screen
    : (Quickshell.screens.length > 0 ? Quickshell.screens[0] : null)
  readonly property real screenW: root.panelScreen ? root.panelScreen.width : 0
  readonly property real screenH: root.panelScreen ? root.panelScreen.height : 0
  readonly property string barPos: (root.bar && root.bar.position) ? root.bar.position : "top"
  readonly property real barThickness: {
    if (!root.bar) return Style.bar.sizeHorizontal
    if (root.panelScreen && typeof root.bar.barSizeFor === "function") {
      var size = root.bar.barSizeFor(root.panelScreen.name)
      if (size > 0) return size
    }
    return Style.bar.sizeHorizontal
  }

  TransformWatcher {
    id: anchorWatcher
    a: root.anchorWindow ? root.anchorWindow.contentItem : null
    b: root.anchorItem
  }

  readonly property point anchorPoint: {
    anchorWatcher.transform
    if (!root.anchorItem || !root.anchorWindow) return Qt.point(0, 0)
    return root.anchorItem.mapToItem(root.anchorWindow.contentItem, 0, 0)
  }

  function overlayOffsetX() {
    return root.barPos === "left" ? root.barThickness : 0
  }

  function overlayOffsetY() {
    return root.barPos === "top" ? root.barThickness : 0
  }

  function maxCardWidth() {
    if (root.screenW <= 0) return 900
    var reserve = (root.barPos === "left" || root.barPos === "right") ? root.barThickness + root.gap * 2 : root.gap * 2
    return Math.max(root.minCardWidth, Math.round(root.screenW - reserve))
  }

  function maxCardHeight() {
    if (root.screenH <= 0) return 900
    var reserve = (root.barPos === "top" || root.barPos === "bottom") ? root.barThickness + root.gap * 2 : root.gap * 2
    return Math.max(root.minCardHeight, Math.round(root.screenH - reserve))
  }

  function clampFreeX(x, width) {
    if (root.screenW <= 0) return Math.round(x)
    var minX = root.barPos === "left" ? root.barThickness + root.gap : root.gap
    var maxX = root.screenW - width - (root.barPos === "right" ? root.barThickness + root.gap : root.gap)
    return Math.round(Geo.clamp(x, minX, maxX))
  }

  function clampFreeY(y, height) {
    if (root.screenH <= 0) return Math.round(y)
    var minY = root.barPos === "top" ? root.barThickness + root.gap : root.gap
    var maxY = root.screenH - height - (root.barPos === "bottom" ? root.barThickness + root.gap : root.gap)
    return Math.round(Geo.clamp(y, minY, maxY))
  }

  readonly property int effectiveWidth: Math.max(root.minCardWidth, Math.min(root.maxCardWidth(), root.cardWidth))
  readonly property int effectiveHeight: Math.max(root.minCardHeight, Math.min(root.maxCardHeight(), root.cardHeight))
  readonly property bool hasValidFreePos: isFinite(root.freeX) && isFinite(root.freeY) && root.freeX >= 0 && root.freeY >= 0
  readonly property real windowX: (!root.docked && root.hasValidFreePos)
    ? root.clampFreeX(root.freeX, root.effectiveWidth)
    : root.dockedPos.x
  readonly property real windowY: (!root.docked && root.hasValidFreePos)
    ? root.clampFreeY(root.freeY, root.effectiveHeight)
    : root.dockedPos.y

  readonly property point dockedPos: Geo.dockedPosition({
    barPosition: root.barPos,
    barThickness: root.barThickness,
    screenWidth: root.screenW,
    screenHeight: root.screenH,
    gap: root.gap,
    hasAnchor: root.anchorItem !== null && root.anchorItem !== undefined,
    anchorX: root.anchorPoint.x,
    anchorY: root.anchorPoint.y,
    anchorWidth: root.anchorItem ? root.anchorItem.width : 0,
    anchorHeight: root.anchorItem ? root.anchorItem.height : 0,
    cardWidth: root.effectiveWidth,
    cardHeight: root.effectiveHeight
  })

  function clampGeometry() {
    if (root.screenW <= 0 || root.screenH <= 0) return
    var prevApplying = root._applyingSettings
    root._applyingSettings = true
    var nw = root.effectiveWidth
    var nh = root.effectiveHeight
    if (nw !== root.cardWidth) root.cardWidth = nw
    if (nh !== root.cardHeight) root.cardHeight = nh
    if (!root.docked) {
      if (root.hasValidFreePos) {
        var nx = root.clampFreeX(root.freeX, root.cardWidth)
        var ny = root.clampFreeY(root.freeY, root.cardHeight)
        if (nx !== root.freeX) root.freeX = nx
        if (ny !== root.freeY) root.freeY = ny
      } else {
        root.docked = true
      }
    }
    root._applyingSettings = prevApplying
  }

  onPanelScreenChanged: clampGeometry()
  onScreenWChanged: clampGeometry()
  onScreenHChanged: clampGeometry()

  onStayOnTopChanged: {
    if (!root.bar) return
    if (root.stayOnTop) {
      if (root.bar.activePopout === root.popoutOwner && typeof root.bar.releasePopout === "function")
        root.bar.releasePopout(root.popoutOwner)
    } else if (root.opened && typeof root.bar.requestPopout === "function") {
      root.bar.requestPopout(root.popoutOwner)
    }
  }

  function open(payloadJson) {
    root.popoutSwitchClosing = false
    popoutSwitchResetTimer.stop()
    if (!root._notesDirty && !root._savingNotes) notesFile.reload()
    if (!root.settingsDirty && !root._savingSettings && !root.dragging && !root.resizing) settingsFile.reload()
    root.clampGeometry()
    root.opened = true
    root.settingsOpen = false
    if (root.bar && !root.stayOnTop && typeof root.bar.requestPopout === "function")
      root.bar.requestPopout(root.popoutOwner)
    Qt.callLater(function() {
      if (!root.opened || root.settingsOpen) return
      textArea.forceActiveFocus()
      root.syncSelectionFormat()
    })
  }

  function close() {
    root.flushNotes()
    root.opened = false
    root.recording = false
    root.dragging = false
    root.resizing = false
    if (root.settingsDirty) root.scheduleSettingsSave()
    if (root.bar && root.bar.activePopout === root.popoutOwner && typeof root.bar.releasePopout === "function")
      root.bar.releasePopout(root.popoutOwner)
  }

  function closeForPopoutSwitch() {
    if (root.stayOnTop) return
    root.popoutSwitchClosing = true
    popoutSwitchResetTimer.restart()
    root.close()
  }

  function dismiss() {
    root.popoutSwitchClosing = false
    popoutSwitchResetTimer.stop()
    root.close()
  }

  function toggle() {
    if (root.opened) root.dismiss()
    else root.open("{}")
  }

  Timer {
    id: popoutSwitchResetTimer
    interval: 1
    onTriggered: root.popoutSwitchClosing = false
  }

  function writeNotesNow() {
    if (!root.stateDirReady) {
      root._pendingNotesWrite = true
      return
    }
    var content = textArea.text
    root._notesDirty = false
    root._lastWrittenNotes = content
    root._savingNotes = true
    notesSaveCooldown.restart()
    notesFile.setText(content)
  }

  function flushNotes() {
    if (saveTimer.running) {
      saveTimer.stop()
      root.writeNotesNow()
    }
  }

  FileView {
    id: notesFile
    path: root.notesPath
    watchChanges: true
    atomicWrites: true
    printErrors: false
    onLoaded: {
      if (root._savingNotes || root._notesDirty) return
      var incoming = text()
      if (incoming === root._lastWrittenNotes || incoming === textArea.text) return
      root._loadingNotes = true
      textArea.text = incoming
      root._loadingNotes = false
    }
    onFileChanged: if (!root._savingNotes) reload()
    onSaved: notesSaveCooldown.restart()
    onSaveFailed: notesSaveCooldown.restart()
  }

  Timer {
    id: notesSaveCooldown
    interval: 250
    onTriggered: root._savingNotes = false
  }

  Timer {
    id: saveTimer
    interval: 400
    repeat: false
    onTriggered: root.writeNotesNow()
  }

  Process {
    id: ensureDirsProc
    command: ["mkdir", "-p", root.stateDir]
    onExited: function(exitCode) {
      if (exitCode !== 0) return
      root.stateDirReady = true
      if (root._pendingNotesWrite) {
        root._pendingNotesWrite = false
        root.writeNotesNow()
      }
      if (root._pendingSettingsWrite) {
        root._pendingSettingsWrite = false
        root.flushSettings()
      }
    }
  }

  FileView {
    id: settingsFile
    path: root.settingsPath
    watchChanges: true
    atomicWrites: true
    printErrors: false
    onLoaded: {
      if (root._savingSettings || root.settingsDirty || root.dragging || root.resizing) return
      var incoming = text()
      if (root.settingsLoaded && incoming === root._lastWrittenSettings) return
      root.loadSettings(incoming)
    }
    onLoadFailed: if (!root.settingsLoaded) root.loadSettings("")
    onFileChanged: if (!root._savingSettings) reload()
    onSaved: settingsSaveCooldown.restart()
    onSaveFailed: settingsSaveCooldown.restart()
  }

  Timer {
    id: settingsSaveCooldown
    interval: 250
    onTriggered: root._savingSettings = false
  }

  Timer {
    id: settingsSaveTimer
    interval: 200
    repeat: false
    onTriggered: root.flushSettings()
  }

  function loadSettings(json) {
    var parsed = {}
    try { parsed = JSON.parse(json || "{}") } catch (e) { parsed = {} }
    root._applyingSettings = true
    if (typeof parsed.fontSize === "number") root.fontSize = Math.max(10, Math.min(28, parsed.fontSize))
    if (typeof parsed.keybind === "string") root.keybind = parsed.keybind
    if (typeof parsed.cardWidth === "number") root.cardWidth = Math.max(root.minCardWidth, parsed.cardWidth)
    if (typeof parsed.cardHeight === "number") root.cardHeight = Math.max(root.minCardHeight, parsed.cardHeight)
    if (typeof parsed.noteBackground === "string") root.noteBackground = parsed.noteBackground
    if (typeof parsed.docked === "boolean") root.docked = parsed.docked
    if (typeof parsed.freeX === "number" && isFinite(parsed.freeX)) root.freeX = parsed.freeX
    if (typeof parsed.freeY === "number" && isFinite(parsed.freeY)) root.freeY = parsed.freeY
    root._applyingSettings = false
    root.settingsDirty = false
    root.settingsLoaded = true
    root.clampGeometry()
  }

  function markSettingsDirty() {
    if (!root.settingsLoaded || root._applyingSettings) return
    root.settingsDirty = true
    settingsSaveTimer.restart()
  }

  function scheduleSettingsSave() {
    if (root.settingsLoaded && !root._applyingSettings && root.settingsDirty)
      settingsSaveTimer.restart()
  }

  function flushSettings() {
    if (!root.stateDirReady) {
      root._pendingSettingsWrite = true
      return
    }
    var payload = JSON.stringify({
      fontSize: root.fontSize,
      keybind: root.keybind,
      cardWidth: root.cardWidth,
      cardHeight: root.cardHeight,
      noteBackground: root.noteBackground.toString(),
      docked: root.docked,
      freeX: root.freeX >= 0 ? Math.round(root.freeX) : -1,
      freeY: root.freeY >= 0 ? Math.round(root.freeY) : -1
    }, null, 2) + "\n"
    root.settingsDirty = false
    root._lastWrittenSettings = payload
    root._savingSettings = true
    settingsSaveCooldown.restart()
    settingsFile.setText(payload)
  }

  onFontSizeChanged: markSettingsDirty()
  onKeybindChanged: markSettingsDirty()
  onCardWidthChanged: if (!root.dragging && !root.resizing) markSettingsDirty()
  onCardHeightChanged: if (!root.dragging && !root.resizing) markSettingsDirty()
  onNoteBackgroundChanged: markSettingsDirty()
  onDockedChanged: if (!root.dragging && !root.resizing) markSettingsDirty()
  onFreeXChanged: if (!root.dragging && !root.resizing) markSettingsDirty()
  onFreeYChanged: if (!root.dragging && !root.resizing) markSettingsDirty()

  Component.onCompleted: {
    ensureDirsProc.running = true
    Qt.callLater(function() {
      settingsFile.reload()
      notesFile.reload()
    })
  }

  Component.onDestruction: {
    root.flushNotes()
    if (root.settingsDirty && settingsSaveTimer.running) {
      settingsSaveTimer.stop()
      root.flushSettings()
    }
    if (root.bar && root.bar.activePopout === root.popoutOwner && typeof root.bar.releasePopout === "function")
      root.bar.releasePopout(root.popoutOwner)
  }

  function setFontSize(size) {
    root.fontSize = Math.max(10, Math.min(28, size))
  }

  function setCardWidth(width) {
    root.cardWidth = Math.max(root.minCardWidth, Math.min(root.maxCardWidth(), width))
  }

  function setCardHeight(height) {
    root.cardHeight = Math.max(root.minCardHeight, Math.min(root.maxCardHeight(), height))
  }

  function setNoteBackground(color) {
    root.noteBackground = color
  }

  function restorePosition() {
    root.docked = true
    root.cardWidth = root.defaultCardWidth
    root.cardHeight = root.defaultCardHeight
    root.freeX = -1
    root.freeY = -1
  }

  function syncSelectionFormat() {
    if (!textArea || !textArea.cursorSelection) return
    var f = textArea.cursorSelection.font
    root.selBold = f.bold === true
    root.selItalic = f.italic === true
    root.selUnderline = f.underline === true
  }

  function toggleBold() {
    var f = textArea.cursorSelection.font
    f.bold = !root.selBold
    textArea.cursorSelection.font = f
    root.syncSelectionFormat()
  }

  function toggleItalic() {
    var f = textArea.cursorSelection.font
    f.italic = !root.selItalic
    textArea.cursorSelection.font = f
    root.syncSelectionFormat()
  }

  function toggleUnderline() {
    var f = textArea.cursorSelection.font
    f.underline = !root.selUnderline
    textArea.cursorSelection.font = f
    root.syncSelectionFormat()
  }

  function changeSelectionSize(delta) {
    var f = textArea.cursorSelection.font
    var current = f.pixelSize > 0 ? f.pixelSize : root.fontSize
    f.pixelSize = Math.max(8, Math.min(40, current + delta))
    textArea.cursorSelection.font = f
    root.syncSelectionFormat()
  }

  function isNoteBackground(value) {
    var a = root.noteBackground
    var b = (typeof value === "string") ? value : value.toString()
    var sa = a.toString().toLowerCase()
    var sb = b.toLowerCase()
    if (sa === sb) return true
    if (sa.length === 9 && sb.length === 7 && sa.substring(3) === sb.substring(1)) return true
    if (sb.length === 9 && sa.length === 7 && sb.substring(3) === sa.substring(1)) return true
    return false
  }

  function beginMove(sceneX, sceneY) {
    root.dragging = true
    root._dragStartX = root.windowX
    root._dragStartY = root.windowY
    root._resizePressX = sceneX
    root._resizePressY = sceneY
    root.docked = false
  }

  function updateMove(sceneX, sceneY) {
    if (!root.dragging) return
    root.freeX = root.clampFreeX(root._dragStartX + sceneX - root._resizePressX, root.effectiveWidth)
    root.freeY = root.clampFreeY(root._dragStartY + sceneY - root._resizePressY, root.effectiveHeight)
  }

  function endMove() {
    if (!root.dragging) return
    root.dragging = false
    root.markSettingsDirty()
  }

  function beginResize(edgeX, edgeY, sceneX, sceneY) {
    root.resizing = true
    root._resizeEdgeX = edgeX
    root._resizeEdgeY = edgeY
    root._resizeStartW = root.effectiveWidth
    root._resizeStartH = root.effectiveHeight
    root._resizeStartX = root.windowX
    root._resizeStartY = root.windowY
    root._resizePressX = sceneX
    root._resizePressY = sceneY
    if (root.docked || !root.hasValidFreePos) {
      root.freeX = root._resizeStartX
      root.freeY = root._resizeStartY
      root.docked = false
    }
  }

  function updateResize(sceneX, sceneY) {
    if (!root.resizing) return
    var dx = sceneX - root._resizePressX
    var dy = sceneY - root._resizePressY
    var w = root._resizeStartW
    var h = root._resizeStartH
    var x = root._resizeStartX
    var y = root._resizeStartY

    if (root._resizeEdgeX < 0) w = root._resizeStartW - dx
    else if (root._resizeEdgeX > 0) w = root._resizeStartW + dx

    if (root._resizeEdgeY < 0) h = root._resizeStartH - dy
    else if (root._resizeEdgeY > 0) h = root._resizeStartH + dy

    var minAnchorX = root.barPos === "left" ? root.barThickness + root.gap : root.gap
    var minAnchorY = root.barPos === "top" ? root.barThickness + root.gap : root.gap
    var maxW = root._resizeEdgeX < 0 && root.screenW > 0
      ? Math.min(root.maxCardWidth(), root._resizeStartX + root._resizeStartW - minAnchorX)
      : root.maxCardWidth()
    var maxH = root._resizeEdgeY < 0 && root.screenH > 0
      ? Math.min(root.maxCardHeight(), root._resizeStartY + root._resizeStartH - minAnchorY)
      : root.maxCardHeight()

    w = Math.max(root.minCardWidth, Math.min(Math.max(root.minCardWidth, maxW), w))
    h = Math.max(root.minCardHeight, Math.min(Math.max(root.minCardHeight, maxH), h))
    if (root._resizeEdgeX < 0) x = root._resizeStartX + root._resizeStartW - w
    if (root._resizeEdgeY < 0) y = root._resizeStartY + root._resizeStartH - h

    root.cardWidth = Math.round(w)
    root.cardHeight = Math.round(h)
    root.freeX = root.clampFreeX(x, root.cardWidth)
    root.freeY = root.clampFreeY(y, root.cardHeight)
  }

  function endResize() {
    if (!root.resizing) return
    root.resizing = false
    root.markSettingsDirty()
  }

  function beginRecording() {
    root.recording = true
    root.recordError = ""
    root.pendingCombo = ""
    root.applyStatus = ""
    Qt.callLater(function() { recorder.forceActiveFocus() })
  }

  function cancelRecording() {
    root.recording = false
    root.recordError = ""
    root.pendingCombo = ""
  }

  function isBareModifier(key) {
    return key === Qt.Key_Super_L || key === Qt.Key_Super_R || key === Qt.Key_Meta
      || key === Qt.Key_Control || key === Qt.Key_Shift || key === Qt.Key_Alt || key === Qt.Key_AltGr
  }

  function hyprKeyName(key) {
    if (key >= Qt.Key_A && key <= Qt.Key_Z) return String.fromCharCode(key)
    if (key >= Qt.Key_0 && key <= Qt.Key_9) return String.fromCharCode(key)
    if (key >= Qt.Key_F1 && key <= Qt.Key_F12) return "F" + (key - Qt.Key_F1 + 1)
    var names = {}
    names[Qt.Key_Space] = "SPACE"
    names[Qt.Key_Return] = "RETURN"
    names[Qt.Key_Enter] = "RETURN"
    names[Qt.Key_Escape] = "ESCAPE"
    names[Qt.Key_Tab] = "TAB"
    names[Qt.Key_Backspace] = "BACKSPACE"
    names[Qt.Key_Delete] = "Delete"
    names[Qt.Key_Home] = "Home"
    names[Qt.Key_End] = "End"
    names[Qt.Key_PageUp] = "PageUp"
    names[Qt.Key_PageDown] = "PageDown"
    names[Qt.Key_Left] = "left"
    names[Qt.Key_Right] = "right"
    names[Qt.Key_Up] = "up"
    names[Qt.Key_Down] = "down"
    names[Qt.Key_Comma] = "comma"
    names[Qt.Key_Period] = "period"
    names[Qt.Key_Minus] = "minus"
    names[Qt.Key_Equal] = "equal"
    names[Qt.Key_Slash] = "slash"
    names[Qt.Key_Backslash] = "backslash"
    names[Qt.Key_Semicolon] = "semicolon"
    names[Qt.Key_Apostrophe] = "apostrophe"
    names[Qt.Key_BracketLeft] = "bracketleft"
    names[Qt.Key_BracketRight] = "bracketright"
    names[Qt.Key_QuoteLeft] = "grave"
    return names[key] || ""
  }

  function handleRecordKey(event) {
    if (event.key === Qt.Key_Escape && event.modifiers === Qt.NoModifier) {
      root.cancelRecording()
      event.accepted = true
      return
    }
    if (root.isBareModifier(event.key)) {
      event.accepted = true
      return
    }

    var mods = []
    if (event.modifiers & Qt.MetaModifier) mods.push("SUPER")
    if (event.modifiers & Qt.ControlModifier) mods.push("CTRL")
    if (event.modifiers & Qt.AltModifier) mods.push("ALT")
    if (event.modifiers & Qt.ShiftModifier) mods.push("SHIFT")

    var keyStr = root.hyprKeyName(event.key)
    if (keyStr === "") {
      root.recordError = "Unsupported key — try a letter, digit, F-key, arrow, or punctuation key."
      event.accepted = true
      return
    }
    if (mods.length === 0) {
      root.recordError = "Add a modifier (Super/Ctrl/Alt/Shift) — a bare key would break typing everywhere."
      event.accepted = true
      return
    }

    root.recordError = ""
    root.pendingCombo = mods.join(" + ") + " + " + keyStr
    event.accepted = true
  }

  function confirmRecording() {
    if (keybindProc.running || root.pendingCombo === "") return
    root.applyingCombo = root.pendingCombo
    root.applyStatus = "applying"
    root.applyError = ""
    keybindProc.command = ["bash", root.pluginDir + "/set-keybind.sh", root.applyingCombo]
    keybindProc.running = true
  }

  Process {
    id: keybindProc
    stdout: StdioCollector { id: keybindStdout; waitForEnd: true }
    stderr: StdioCollector { id: keybindStderr; waitForEnd: true }
    onExited: function(exitCode) {
      if (exitCode === 0) {
        root.keybind = root.applyingCombo
        root.applyStatus = ""
        root.recording = false
        root.pendingCombo = ""
      } else {
        root.applyStatus = "error"
        root.applyError = (keybindStderr.text || "").trim() || "Failed to apply keybind"
      }
      root.applyingCombo = ""
    }
  }

  PanelWindow {
    id: panel
    visible: root.opened && !!root.panelScreen && !remapGuard.remapping
    screen: root.panelScreen
    anchors {
      top: true
      bottom: true
      left: true
      right: true
    }
    margins {
      top: root.barPos === "top" ? Math.round(root.barThickness) : 0
      bottom: root.barPos === "bottom" ? Math.round(root.barThickness) : 0
      left: root.barPos === "left" ? Math.round(root.barThickness) : 0
      right: root.barPos === "right" ? Math.round(root.barThickness) : 0
    }
    color: "transparent"
    WlrLayershell.namespace: "omanotes"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    exclusionMode: ExclusionMode.Ignore

    ScreenMoveRemap {
      id: remapGuard
      window: panel
    }

    mask: Region {
      item: (root.dragging || root.resizing) ? panelMaskFull : card
    }

    Item {
      id: panelMaskFull
      anchors.fill: parent
    }

    HyprlandFocusGrab {
      active: root.opened && !root.stayOnTop
      windows: root.anchorWindow ? [panel, root.anchorWindow] : [panel]
      onCleared: root.dismiss()
    }

    BorderSurface {
      id: card
      x: Math.round(root.windowX - root.overlayOffsetX())
      y: Math.round(root.windowY - root.overlayOffsetY())
      width: root.effectiveWidth
      height: root.effectiveHeight
      radius: root.cornerRadius
      color: root.noteBackground
      borderSpec: root.borderSpec
      padding: root.contentMargin

      Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape && event.modifiers === Qt.NoModifier) {
          if (root.recording) {
            root.cancelRecording()
          } else if (root.settingsOpen) {
            root.settingsOpen = false
            Qt.callLater(function() { if (root.opened && !root.settingsOpen) textArea.forceActiveFocus() })
          } else {
            root.dismiss()
          }
          event.accepted = true
        }
      }

      // Right-drag on the note body moves the card smoothly inside the overlay.
      // Right button only, gated behind a small drag threshold so clicks/selection stay intact.
      MouseArea {
        id: moveArea
        anchors.fill: parent
        z: 40
        acceptedButtons: Qt.RightButton
        property bool pressedRight: false
        property real pressSceneX: 0
        property real pressSceneY: 0
        readonly property real dragThreshold: Style.space(4)

        states: State {
          when: root.dragging
          PropertyChanges {
            moveArea.cursorShape: Qt.ClosedHandCursor
          }
        }

        onPressed: function(mouse) {
          if (mouse.button !== Qt.RightButton) return
          var p = moveArea.mapToItem(null, mouse.x, mouse.y)
          pressedRight = true
          pressSceneX = p.x
          pressSceneY = p.y
          mouse.accepted = true
        }
        onPositionChanged: function(mouse) {
          if (!pressedRight) return
          var p = moveArea.mapToItem(null, mouse.x, mouse.y)
          if (!root.dragging) {
            var dist = Math.abs(p.x - pressSceneX) + Math.abs(p.y - pressSceneY)
            if (dist < dragThreshold) return
            root.beginMove(pressSceneX, pressSceneY)
          }
          root.updateMove(p.x, p.y)
        }
        onReleased: function(mouse) {
          if (mouse.button !== Qt.RightButton) return
          pressedRight = false
          if (root.dragging) root.endMove()
        }
        onCanceled: {
          pressedRight = false
          if (root.dragging) root.endMove()
        }
      }

      NoteUi.ResizeHandles {
        anchors.fill: parent
        z: 50
        handlesEnabled: root.opened
        onResizeBegan: function(edgeX, edgeY, sceneX, sceneY) { root.beginResize(edgeX, edgeY, sceneX, sceneY) }
        onResizeMoved: function(sceneX, sceneY) { root.updateResize(sceneX, sceneY) }
        onResizeEnded: root.endResize()
      }

      Item {
        id: content
        anchors.fill: parent
        anchors.topMargin: card.contentTopInset
        anchors.rightMargin: card.contentRightInset
        anchors.bottomMargin: card.contentBottomInset
        anchors.leftMargin: card.contentLeftInset

        Item {
          id: topBar
          anchors.top: parent.top
          anchors.left: parent.left
          anchors.right: parent.right
          height: Math.max(toolbarRow.height, headerRow.height)

          Row {
            id: toolbarRow
            visible: !root.settingsOpen
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: headerRow.left
            anchors.rightMargin: Style.spacing.sm
            spacing: Style.spacing.xs
            z: 2

            PanelActionButton {
              iconText: "B"
              foreground: root.selBold ? Color.accent : root.foreground
              bordered: root.selBold
              tooltipText: "Bold (Ctrl+B)"
              onClicked: root.toggleBold()
            }
            PanelActionButton {
              iconText: "I"
              foreground: root.selItalic ? Color.accent : root.foreground
              bordered: root.selItalic
              tooltipText: "Italic (Ctrl+I)"
              onClicked: root.toggleItalic()
            }
            PanelActionButton {
              iconText: "U"
              foreground: root.selUnderline ? Color.accent : root.foreground
              bordered: root.selUnderline
              tooltipText: "Underline (Ctrl+U)"
              onClicked: root.toggleUnderline()
            }
            PanelActionButton {
              iconText: "A-"
              foreground: root.foreground
              tooltipText: "Decrease selection font size (Ctrl+-)"
              onClicked: root.changeSelectionSize(-1)
            }
            PanelActionButton {
              iconText: "A+"
              foreground: root.foreground
              tooltipText: "Increase selection font size (Ctrl+=)"
              onClicked: root.changeSelectionSize(1)
            }
          }

          Row {
            id: headerRow
            anchors.top: parent.top
            anchors.right: parent.right
            spacing: Style.spacing.xs

            Button {
              id: pinButton
              text: root.stayOnTop ? "Pinned" : "Pin"
              bordered: true
              selected: root.stayOnTop
              foreground: root.foreground
              fontFamily: root.fontFamily
              fontSize: Style.font.bodySmall
              verticalPadding: Style.spacing.xs
              tooltipText: root.stayOnTop
                ? "Pinned — clicking elsewhere won't close it"
                : "Pin to stay open while using other windows"
              onClicked: root.stayOnTop = !root.stayOnTop
            }

            PanelActionButton {
              id: gearButton
              iconText: root.settingsOpen ? "✕" : "󰒓"
              tooltipText: root.settingsOpen ? "Back to notes" : "Settings"
              foreground: root.foreground
              onClicked: {
                root.settingsOpen = !root.settingsOpen
                Qt.callLater(function() {
                  if (!root.opened) return
                  if (root.settingsOpen) {
                    if (!root.recording) card.forceActiveFocus()
                  } else {
                    textArea.forceActiveFocus()
                  }
                })
              }
            }
          }
        }

        ScrollView {
          visible: !root.settingsOpen
          anchors.fill: parent
          anchors.topMargin: topBar.height + Style.spacing.sm
          clip: true

          TextArea {
            id: textArea
            textFormat: TextEdit.RichText
            wrapMode: TextArea.Wrap
            font.family: root.fontFamily
            font.pixelSize: root.fontSize
            color: root.foreground
            selectionColor: Style.selectionFillFor(root.foreground, Color.accent)
            selectedTextColor: root.foreground
            placeholderText: "Scratchpad…"
            placeholderTextColor: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.45)
            background: Item {}

            Keys.onPressed: function(event) {
              if (event.modifiers & Qt.ControlModifier) {
                if (event.key === Qt.Key_B) {
                  root.toggleBold()
                  event.accepted = true
                  return
                }
                if (event.key === Qt.Key_I) {
                  root.toggleItalic()
                  event.accepted = true
                  return
                }
                if (event.key === Qt.Key_U) {
                  root.toggleUnderline()
                  event.accepted = true
                  return
                }
                if (event.key === Qt.Key_Equal || event.key === Qt.Key_Plus) {
                  root.changeSelectionSize(1)
                  event.accepted = true
                  return
                }
                if (event.key === Qt.Key_Minus || event.key === Qt.Key_Underscore) {
                  root.changeSelectionSize(-1)
                  event.accepted = true
                  return
                }
              }
              if (event.key === Qt.Key_Escape && event.modifiers === Qt.NoModifier) {
                root.dismiss()
                event.accepted = true
              }
            }

            onTextChanged: {
              if (!root._loadingNotes) {
                root._notesDirty = true
                saveTimer.restart()
              }
              root.syncSelectionFormat()
            }
            onCursorPositionChanged: root.syncSelectionFormat()
            onSelectionStartChanged: root.syncSelectionFormat()
            onSelectionEndChanged: root.syncSelectionFormat()
            onActiveFocusChanged: if (activeFocus) root.syncSelectionFormat()

            Connections {
              target: textArea.cursorSelection
              function onFontChanged() { root.syncSelectionFormat() }
            }
          }
        }

        Flickable {
          visible: root.settingsOpen
          anchors.fill: parent
          anchors.topMargin: topBar.height + Style.spacing.sm
          contentWidth: width
          contentHeight: settingsColumn.implicitHeight
          clip: true

          Column {
            id: settingsColumn
            width: parent.width
            spacing: Style.spacing.lg

            Column {
              width: parent.width
              spacing: Style.spacing.xs

              Text {
                textFormat: Text.PlainText
                text: "Font size"
                color: root.foreground
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
              }

              Row {
                spacing: Style.spacing.sm

                PanelActionButton {
                  iconText: "−"
                  foreground: root.foreground
                  onClicked: root.setFontSize(root.fontSize - 1)
                }

                Text {
                  textFormat: Text.PlainText
                  text: root.fontSize + "px"
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                  anchors.verticalCenter: parent.verticalCenter
                }

                PanelActionButton {
                  iconText: "+"
                  foreground: root.foreground
                  onClicked: root.setFontSize(root.fontSize + 1)
                }
              }
            }

            Column {
              width: parent.width
              spacing: Style.spacing.xs

              Text {
                textFormat: Text.PlainText
                text: "Size"
                color: root.foreground
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
              }

              Row {
                spacing: Style.spacing.sm

                PanelActionButton {
                  iconText: "−"
                  foreground: root.foreground
                  onClicked: root.setCardWidth(root.cardWidth - 20)
                }

                Text {
                  textFormat: Text.PlainText
                  text: "W " + root.cardWidth
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                  anchors.verticalCenter: parent.verticalCenter
                }

                PanelActionButton {
                  iconText: "+"
                  foreground: root.foreground
                  onClicked: root.setCardWidth(root.cardWidth + 20)
                }
              }

              Row {
                spacing: Style.spacing.sm

                PanelActionButton {
                  iconText: "−"
                  foreground: root.foreground
                  onClicked: root.setCardHeight(root.cardHeight - 20)
                }

                Text {
                  textFormat: Text.PlainText
                  text: "H " + root.cardHeight
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                  anchors.verticalCenter: parent.verticalCenter
                }

                PanelActionButton {
                  iconText: "+"
                  foreground: root.foreground
                  onClicked: root.setCardHeight(root.cardHeight + 20)
                }
              }

              Button {
                text: "Restore position"
                bordered: true
                foreground: root.foreground
                fontFamily: root.fontFamily
                fontSize: Style.font.bodySmall
                onClicked: root.restorePosition()
              }

              Text {
                textFormat: Text.PlainText
                text: "Docks under the bar icon and resets the default size."
                color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.6)
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
                wrapMode: Text.Wrap
                width: parent.width
              }
            }

            Column {
              width: parent.width
              spacing: Style.spacing.xs

              Text {
                textFormat: Text.PlainText
                text: "Note background"
                color: root.foreground
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
              }

              Row {
                spacing: Style.spacing.sm

                Repeater {
                  model: [Color.menu.background, "#f2e8d5", "#f0dada", "#dbe7f3", "#dcebdc", "#232833"]
                  delegate: Rectangle {
                    width: Style.space(22)
                    height: Style.space(22)
                    radius: Style.cornerRadius
                    color: modelData
                    border.width: 2
                    border.color: root.isNoteBackground(modelData) ? Color.accent : "transparent"
                    MouseArea {
                      anchors.fill: parent
                      onClicked: root.setNoteBackground(modelData)
                    }
                  }
                }
              }
            }

            Column {
              width: parent.width
              spacing: Style.spacing.xs

              Text {
                textFormat: Text.PlainText
                text: "Keybind"
                color: root.foreground
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
              }

              Button {
                text: root.recording ? (root.pendingCombo !== "" ? root.pendingCombo : "Press keys…") : root.keybind
                bordered: true
                foreground: root.foreground
                fontFamily: root.fontFamily
                onClicked: root.recording ? root.cancelRecording() : root.beginRecording()
              }

              Item {
                id: recorder
                width: 1
                height: 1
                focus: root.recording
                Keys.onPressed: function(event) { root.handleRecordKey(event) }
              }

              Text {
                textFormat: Text.PlainText
                visible: root.recording
                text: "Press a shortcut with at least one modifier (e.g. Super+Shift+R). Esc to cancel."
                color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.6)
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
                wrapMode: Text.Wrap
                width: parent.width
              }

              Text {
                textFormat: Text.PlainText
                visible: root.recordError !== ""
                text: root.recordError
                color: Color.urgent
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
                wrapMode: Text.Wrap
                width: parent.width
              }

              Row {
                visible: root.recording && root.pendingCombo !== ""
                spacing: Style.spacing.sm

                Button {
                  text: "Apply"
                  bordered: true
                  foreground: root.foreground
                  fontFamily: root.fontFamily
                  onClicked: root.confirmRecording()
                }
                Button {
                  text: "Cancel"
                  bordered: true
                  foreground: root.foreground
                  fontFamily: root.fontFamily
                  onClicked: root.cancelRecording()
                }
              }

              Text {
                textFormat: Text.PlainText
                visible: root.applyStatus === "applying"
                text: "Applying…"
                color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.6)
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
              }
              Text {
                textFormat: Text.PlainText
                visible: root.applyStatus === "error"
                text: "Failed: " + root.applyError
                color: Color.urgent
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
                wrapMode: Text.Wrap
                width: parent.width
              }
            }
          }
        }
      }
    }
  }
}
