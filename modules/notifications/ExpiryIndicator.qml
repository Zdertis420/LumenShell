import QtQuick
import QtQuick.Shapes

Item {
    id: indicator

    required property string mode
    required property int timeoutMs
    required property int remainingMs
    required property var settings
    required property var style
    required property var fontLook
    required property color foreground
    required property color trackColor
    readonly property real fraction: timeoutMs > 0 ? Math.max(0, Math.min(1, remainingMs / timeoutMs)) : 0
    readonly property string countdown: qsTr("%1s").arg(Math.ceil(remainingMs / 1000)) // documented constant: milliseconds per second.
    readonly property int thickness: settings.timerThickness ?? style.border.thin * 2 // documented constant: two hairlines for a legible countdown stroke.
    readonly property int diameter: settings.timerSize ?? style.spacing.xl
    readonly property int twice: 2 // documented constant: two halves of a dimension.
    readonly property real fullTurn: 360 // documented constant: degrees in a circle.
    readonly property real startAngle: -90 // documented constant: start the circular countdown at the top.

    implicitWidth: mode === "circle" ? diameter : mode === "text" ? label.implicitWidth : 0
    implicitHeight: mode === "circle" ? diameter : mode === "text" ? label.implicitHeight : thickness
    Accessible.name: qsTr("Time remaining")
    Accessible.description: countdown

    Rectangle {
        anchors.fill: parent
        visible: indicator.mode === "line"
        color: indicator.trackColor
        radius: Math.min(indicator.settings.timerRadius ?? indicator.style.radius.sm, height / indicator.twice)
        clip: true

        Rectangle {
            width: parent.width * indicator.fraction
            height: parent.height
            color: indicator.foreground
            radius: parent.radius
        }
    }

    Shape {
        id: circle

        anchors.centerIn: parent
        width: Math.min(parent.width, parent.height)
        height: width
        visible: indicator.mode === "circle" && width > 0
        preferredRendererType: Shape.CurveRenderer
        readonly property real stroke: Math.min(indicator.thickness, width / indicator.twice)
        readonly property real arcRadius: Math.max(0, (width - stroke) / indicator.twice)

        ShapePath {
            strokeColor: indicator.trackColor
            strokeWidth: circle.stroke
            fillColor: "transparent"

            PathAngleArc {
                centerX: circle.width / indicator.twice
                centerY: centerX
                radiusX: circle.arcRadius
                radiusY: radiusX
                startAngle: indicator.startAngle
                sweepAngle: indicator.fullTurn
            }
        }

        ShapePath {
            strokeColor: indicator.foreground
            strokeWidth: circle.stroke
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap

            PathAngleArc {
                centerX: circle.width / indicator.twice
                centerY: centerX
                radiusX: circle.arcRadius
                radiusY: radiusX
                startAngle: indicator.startAngle
                sweepAngle: indicator.fullTurn * indicator.fraction
            }
        }
    }

    Text {
        id: label

        anchors.centerIn: parent
        visible: indicator.mode === "text"
        width: Math.min(implicitWidth, parent.width)
        elide: Text.ElideRight
        text: indicator.countdown
        color: indicator.foreground
        font.family: indicator.fontLook.family
        font.weight: indicator.fontLook.weight
        font.italic: indicator.fontLook.italic
        font.pointSize: indicator.settings.timerTextSize ?? indicator.style.font.caption
    }
}
