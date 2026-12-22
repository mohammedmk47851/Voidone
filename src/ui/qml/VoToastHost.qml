import QtQuick

/*
  Queue of at most three toasts, anchored to the bottom of the window.
  show(message, kind, actionLabel, actionCallback)
*/
Item {
    id: host

    property var items: []
    property int maxItems: 3

    function show(message, kind, actionLabel, actionCallback) {
        if (!message || String(message).length === 0)
            return
        var entry = {
            "message": String(message),
            "kind": kind || "info",
            "actionLabel": actionLabel || "",
            "action": actionCallback || null
        }
        var next = items.slice()
        next.push(entry)
        while (next.length > maxItems)
            next.shift()
        items = next
    }

    function removeAt(position) {
        var next = items.slice()
        if (position >= 0 && position < next.length)
            next.splice(position, 1)
        items = next
    }

    function clear() {
        items = []
    }

    Column {
        width: Math.min(480, host.width - 48)
        x: Math.round((host.width - width) / 2)
        anchors.bottom: parent.bottom
        spacing: Theme.space.sm

        Repeater {
            model: host.items

            delegate: VoToast {
                message: modelData.message
                kind: modelData.kind
                actionLabel: modelData.actionLabel

                onActionTriggered: {
                    if (modelData.action)
                        modelData.action()
                    host.removeAt(index)
                }

                onDismissed: host.removeAt(index)
            }
        }
    }
}
