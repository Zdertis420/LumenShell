import QtQuick

Item {
    id: root
    required property var api
    required property var slot
    implicitWidth: 24
    implicitHeight: 24

    readonly property bool factsReady: api.shared?.probeValue === 14 && slot.anchorRect !== null && slot.anchorRect !== undefined && slot.backgroundColor !== undefined
    onFactsReadyChanged: {
        if (factsReady)
            api.log.info("probe shared and slot facts ready");
    }
}
