pragma ComponentBehavior: Bound
import QtQuick 6.11

// Eight invisible grab strips around the card. Each reports its edge
// (-1 / 0 / 1 per axis) and the pointer position in overlay scene coordinates
// so resizing never oscillates when the card moves inside the overlay.
Item {
  id: root

  property int edgeSize: 8
  property bool handlesEnabled: true

  signal resizeBegan(int edgeX, int edgeY, real sceneX, real sceneY)
  signal resizeMoved(real sceneX, real sceneY)
  signal resizeEnded()

  readonly property int grab: Math.max(4, edgeSize)
  readonly property int corner: Math.round(grab * 1.5)

  component HandleStrip: Item {
    id: strip
    required property int edgeX
    required property int edgeY
    required property int cursor

    enabled: root.handlesEnabled

    HoverHandler { cursorShape: strip.cursor }
    DragHandler {
      target: null
      acceptedButtons: Qt.LeftButton
      onActiveChanged: {
        if (active) root.resizeBegan(strip.edgeX, strip.edgeY, centroid.scenePosition.x, centroid.scenePosition.y)
        else root.resizeEnded()
      }
      onCentroidChanged: if (active) root.resizeMoved(centroid.scenePosition.x, centroid.scenePosition.y)
    }
  }

  HandleStrip { x: 0; y: root.corner; width: root.grab; height: Math.max(0, root.height - root.corner * 2); edgeX: -1; edgeY: 0; cursor: Qt.SizeHorCursor }
  HandleStrip { x: root.width - root.grab; y: root.corner; width: root.grab; height: Math.max(0, root.height - root.corner * 2); edgeX: 1; edgeY: 0; cursor: Qt.SizeHorCursor }
  HandleStrip { x: root.corner; y: 0; width: Math.max(0, root.width - root.corner * 2); height: root.grab; edgeX: 0; edgeY: -1; cursor: Qt.SizeVerCursor }
  HandleStrip { x: root.corner; y: root.height - root.grab; width: Math.max(0, root.width - root.corner * 2); height: root.grab; edgeX: 0; edgeY: 1; cursor: Qt.SizeVerCursor }
  HandleStrip { x: 0; y: 0; width: root.corner; height: root.corner; z: 2; edgeX: -1; edgeY: -1; cursor: Qt.SizeFDiagCursor }
  HandleStrip { x: root.width - root.corner; y: 0; width: root.corner; height: root.corner; z: 2; edgeX: 1; edgeY: -1; cursor: Qt.SizeBDiagCursor }
  HandleStrip { x: 0; y: root.height - root.corner; width: root.corner; height: root.corner; z: 2; edgeX: -1; edgeY: 1; cursor: Qt.SizeBDiagCursor }
  HandleStrip { x: root.width - root.corner; y: root.height - root.corner; width: root.corner; height: root.corner; z: 2; edgeX: 1; edgeY: 1; cursor: Qt.SizeFDiagCursor }
}
