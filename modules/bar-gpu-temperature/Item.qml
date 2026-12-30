import QtQuick

// Each contribution owns a subscription, even if its unavailable state is hidden.
Item {
    id: root
    required property var api
    property var slot
    readonly property var own: api.settings.values
    readonly property string metric: ({"bar-cpu-load":"cpu-load","bar-cpu-temperature":"cpu-temperature","bar-cpu-fan":"cpu-fan","bar-gpu-load":"gpu-load","bar-gpu-temperature":"gpu-temperature","bar-gpu-fan":"gpu-fan","bar-ram":"ram","bar-swap":"swap","bar-disk":"disk"})[api.id]
    readonly property int refreshInterval: own.refreshInterval ?? 2 // documented constant: default interval
    readonly property var selection: {
        const s = {};
        if (metric.startsWith("gpu-"))
            s.device = own.device ?? "auto";
        if (metric.endsWith("-temperature") || metric.endsWith("-fan"))
            s.sensor = own.sensor ?? "auto";
        if (metric === "disk")
            s.mount = own.mount ?? "/";
        return s;
    }
    property var subscription: null
    property string selectionWarning: ""
    readonly property var reading: subscription?.reading
    readonly property string stateName: reading?.state ?? "pending"
    readonly property int precision: own.precision ?? 0
    readonly property bool present: stateName !== "unavailable" || own.unavailableBehavior !== "hide"
    readonly property int twice: 2 // documented constant: two sides
    readonly property int binaryScale: 1024 // documented constant: bytes per binary unit
    readonly property int percentScale: 100 // documented constant: percent
    readonly property var units: ["B", "KiB", "MiB", "GiB", "TiB", "PiB", "EiB"]
    readonly property string separator: look.vertical ? "\n" : " "
    readonly property string valueText: formatted()
    readonly property string metricLabel: own.label || metric
    readonly property string sourceText: own.showSource && reading?.sourceLabel ? separator + reading.sourceLabel : ""
    readonly property string presentation: metricLabel + separator + valueText + sourceText
    readonly property real naturalLength: (look.vertical ? content.implicitHeight : label.implicitWidth + (icon.visible ? icon.implicitWidth + look.gap : 0)) + twice * (look.padding + look.margin)
    readonly property real length: Math.min(look.maxLength, Math.max(look.minLength, naturalLength))
    visible: present
    implicitWidth: !present ? 0 : look.vertical ? look.thickness : length
    implicitHeight: !present ? 0 : look.vertical ? length : look.thickness
    Accessible.role: Accessible.StaticText
    Accessible.name: metricLabel + " " + valueText + " " + (reading?.sourceLabel ?? "") + " " + (reading?.detail ?? "")

    function safeSelection() {
        const s = Object.assign({}, selection);
        const invalid = [];
        const devicePattern = /^gpu:(pci:[0-9a-f]{4}:[0-9a-f]{2}:[0-9a-f]{2}[.][0-7]|device:[0-9a-f]+|nvidia:GPU-[a-zA-Z0-9-]+)$/; // documented constant: source ID and PCI address grammar
        if (s.device !== undefined && s.device !== "auto" && !devicePattern.test(s.device)) {
            s.device = "auto";
            invalid.push("device");
        }
        const sensorPattern = /^sensor:(thermal:[0-9a-f]+:temp|[0-9a-f]+:[0-9a-f]+:(temp|fan)[0-9]+)$/; // documented constant: source ID grammar
        if (s.sensor !== undefined && s.sensor !== "auto" && !sensorPattern.test(s.sensor)) {
            s.sensor = "auto";
            invalid.push("sensor");
        }
        if (s.mount !== undefined && (!s.mount.startsWith("/") || s.mount.includes("\0") || (s.mount !== "/" && (s.mount.endsWith("/") || s.mount.split("/").slice(1).some(part => part === "" || part === "." || part === ".."))))) {
            s.mount = "/";
            invalid.push("mount");
        }
        const warning = invalid.join(", ");
        if (warning && selectionWarning !== warning)
            api.log.warn(warning + ": invalid source selector; using default");
        selectionWarning = warning;
        return s;
    }

    function refresh() {
        if (!metric)
            return;
        const s = safeSelection();
        if (subscription)
            subscription.update(s, refreshInterval);
        else
            subscription = api.monitoring.subscribe(metric, s, refreshInterval);
    }

    function scaleIndex(value) {
        let scale = 0;
        while (value >= binaryScale && scale < units.length - 1) {
            value /= binaryScale;
            scale++;
        }
        return scale;
    }

    function scaled(value, scale) {
        return (value / Math.pow(binaryScale, scale)).toFixed(precision);
    }

    function formatted() {
        if (stateName === "pending")
            return own.pendingLabel ?? "…";
        if (stateName === "disabled")
            return own.disabledLabel ?? "Off";
        if (stateName !== "available" || reading.value === null)
            return own.unavailableLabel ?? "N/A";
        const value = reading.value;
        switch (reading.unit) {
        case "percent":
            return value.toFixed(precision) + "%";
        case "fan-percent":
            return value.toFixed(precision) + "%" + separator + "target";
        case "rpm":
            return value.toFixed(precision) + separator + "RPM";
        case "celsius": {
            const fahrenheit = own.temperatureUnit === "fahrenheit";
            const converted = fahrenheit ? value * 9 / 5 + 32 : value; // documented constant: temperature conversion
            return converted.toFixed(precision) + (fahrenheit ? "°F" : "°C");
        }
        case "bytes": {
            const total = reading.total;
            if (own.capacityFormat === "percent")
                return total > 0 ? (value / total * percentScale).toFixed(precision) + "%" : (own.unavailableLabel ?? "N/A");
            const scale = scaleIndex(own.capacityFormat === "available-total" && total !== null ? total : value);
            const amount = scaled(value, scale);
            if (own.capacityFormat === "available-total")
                return amount + separator + "/" + separator + (total === null ? (own.unavailableLabel ?? "N/A") : scaled(total, scale)) + separator + units[scale];
            return amount + separator + units[scale];
        }
        default:
            return own.unavailableLabel ?? "N/A";
        }
    }

    onSelectionChanged: if (subscription) refresh()
    onRefreshIntervalChanged: if (subscription) refresh()
    Component.onCompleted: refresh()
    Component.onDestruction: if (subscription) subscription.release()

    ItemLook {
        id: look
        api: root.api
        slot: root.slot
    }

    Rectangle {
        anchors.fill: parent
        anchors.leftMargin: look.vertical ? 0 : look.margin
        anchors.rightMargin: anchors.leftMargin
        anchors.topMargin: look.vertical ? look.margin : 0
        anchors.bottomMargin: anchors.topMargin
        visible: look.hasBackground || look.borderWidth > 0
        color: look.hasBackground ? look.background : "transparent"
        radius: look.radius
        border.width: look.borderWidth
        border.color: look.borderColor
    }

    Grid {
        id: content
        columns: look.vertical ? 1 : 2 // documented constant: vertical or horizontal parts
        spacing: look.gap
        x: look.vertical ? (root.width - width) / root.twice : look.alignment === "start" ? look.padding + look.margin : look.alignment === "end" ? root.width - width - look.padding - look.margin : (root.width - width) / root.twice
        y: look.vertical ? look.alignment === "start" ? look.padding + look.margin : look.alignment === "end" ? root.height - height - look.padding - look.margin : (root.height - height) / root.twice : (root.height - height) / root.twice

        Text {
            id: icon
            visible: root.own.showIcon === true && !!root.own.icon
            text: root.own.icon ?? ""
            textFormat: Text.PlainText
            color: look.iconColor
            font.family: look.iconFamily
            font.pixelSize: look.iconSize
            horizontalAlignment: Text.AlignHCenter
            width: look.vertical ? Math.max(0, root.width - root.twice * look.crossPadding) : implicitWidth
            elide: Text.ElideRight
        }

        Text {
            id: label
            text: root.presentation
            textFormat: Text.PlainText
            color: look.foreground
            font.family: look.family
            font.pixelSize: look.pixelSize
            font.weight: look.weight
            font.italic: look.italic
            width: look.vertical ? Math.max(0, root.width - root.twice * look.crossPadding) : Math.max(0, Math.min(implicitWidth, root.width - root.twice * (look.padding + look.margin) - (icon.visible ? icon.width + look.gap : 0)))
            horizontalAlignment: look.alignment === "start" ? Text.AlignLeft : look.alignment === "end" ? Text.AlignRight : Text.AlignHCenter
            wrapMode: look.vertical ? Text.WrapAnywhere : Text.NoWrap
            elide: look.vertical ? Text.ElideNone : Text.ElideRight
        }
    }
}
