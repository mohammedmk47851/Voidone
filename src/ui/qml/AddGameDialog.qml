import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs

/*
  Add a game in three explicit steps: where it lives, which executable, and how
  it is named. Adding an executable that already exists is an update, not a
  duplicate row, and the dialog says so before saving.
*/
VoDialog {
    id: dialog

    title: VoLocale.t("add.title")
    subtitle: VoLocale.t("add.stepOf", VoLocale.num(step + 1), VoLocale.num(3))
    iconName: "add"
    preferredWidth: 680
    maxBodyHeight: 560

    property int step: 0
    property string selectedFolder: ""
    property string selectedExecutable: ""
    property string duplicateName: ""
    property var candidates: []
    property bool scanning: false
    property bool nameAuto: true

    signal notify(string message, string kind)

    readonly property bool hasModel: typeof gameModel !== "undefined" && gameModel !== null
    readonly property bool canCommit: hasModel
                                     && selectedExecutable !== ""
                                     && nameField.text.trim() !== ""

    function reset() {
        step = 0
        selectedFolder = ""
        selectedExecutable = ""
        duplicateName = ""
        candidates = []
        scanning = false
        nameAuto = true
        nameField.text = ""
        scanTimer.stop()
    }

    function updateDuplicate() {
        duplicateName = ""
        if (!hasModel || selectedExecutable === "")
            return
        var found = gameModel.findGameByPath(selectedExecutable)
        if (found && found.id !== undefined)
            duplicateName = String(found.name)
    }

    function applyNameSuggestion() {
        if (nameAuto || nameField.text.trim() === "") {
            nameField.text = selectedExecutable !== ""
                    ? VoUtil.baseName(selectedExecutable).replace(/\.exe$/i, "")
                    : ""
            nameAuto = true
        }
    }

    function selectCandidate(path) {
        if (!path || path === "")
            return
        selectedExecutable = path
        applyNameSuggestion()
        updateDuplicate()
    }

    function goToDetails() {
        if (selectedExecutable === "")
            return
        applyNameSuggestion()
        updateDuplicate()
        step = 2
    }

    function chooseExecutable(path) {
        if (!path || path === "")
            return
        selectedExecutable = path
        selectedFolder = VoUtil.dirName(path)
        candidates = []
        applyNameSuggestion()
        updateDuplicate()
        step = 2
    }

    function startFolderScan(folder) {
        if (!folder || folder === "")
            return
        selectedFolder = folder
        selectedExecutable = ""
        candidates = []
        duplicateName = ""
        applyNameSuggestion()
        scanning = true
        step = 1
        scanTimer.restart()
    }

    function commit() {
        if (!hasModel)
            return
        if (selectedExecutable === "") {
            notify(VoLocale.t("add.invalidExe"), "error")
            return
        }
        var displayName = nameField.text.trim()
        if (displayName === "") {
            notify(VoLocale.t("add.nameRequired"), "error")
            return
        }
        if (gameModel.addNewGame(displayName, selectedExecutable, "")) {
            notify(dialog.duplicateName !== ""
                   ? VoLocale.t("add.updated", displayName)
                   : VoLocale.t("add.added", displayName),
                   "success")
            dialog.close()
        } else {
            notify(VoLocale.t("add.failed"), "error")
        }
    }

    onOpened: reset()
    onClosed: {
        scanTimer.stop()
        scanning = false
    }

    // ------------------------------------------------------------- step rail
    Row {
        width: parent.width
        height: 24
        spacing: Theme.space.sm

        Repeater {
            model: [
                VoLocale.t("add.step.source"),
                VoLocale.t("add.step.choose"),
                VoLocale.t("add.step.details")
            ]

            delegate: Row {
                spacing: Theme.space.xs

                Rectangle {
                    width: 20
                    height: 20
                    radius: 10
                    anchors.verticalCenter: parent.verticalCenter
                    color: index <= dialog.step ? Theme.color.accentSoft
                                                : Theme.color.inset
                    border.width: 1
                    border.color: index <= dialog.step ? Theme.color.accent
                                                       : Theme.color.borderSubtle

                    Text {
                        anchors.centerIn: parent
                        text: VoLocale.num(index + 1)
                        font.family: Theme.type.family
                        font.pixelSize: Theme.type.micro
                        font.weight: Theme.type.weightSemibold
                        color: index <= dialog.step ? Theme.color.accent
                                                    : Theme.color.textTertiary
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData
                    font.family: Theme.type.family
                    font.pixelSize: Theme.type.caption
                    font.weight: index === dialog.step ? Theme.type.weightSemibold
                                                       : Theme.type.weightRegular
                    color: index === dialog.step ? Theme.color.textPrimary
                                                 : Theme.color.textTertiary
                }

                Rectangle {
                    visible: index < 2
                    width: 16
                    height: 1
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.color.borderSubtle
                }
            }
        }
    }

    // ------------------------------------------------------------ step: source
    Column {
        width: parent.width
        spacing: Theme.space.md
        visible: dialog.step === 0

        DropArea {
            id: dropArea
            width: parent.width
            height: 124
            keys: ["text/uri-list"]

            onDropped: function (drop) {
                if (!drop.urls || drop.urls.length !== 1) {
                    dialog.notify(VoLocale.t("add.dropRejected"), "error")
                    return
                }
                var path = VoUtil.toLocalPath(drop.urls[0])
                if (/\.exe$/i.test(path))
                    dialog.chooseExecutable(path)
                else
                    dialog.startFolderScan(path)
            }

            Rectangle {
                anchors.fill: parent
                radius: Theme.radius.md
                color: dropArea.containsDrag ? Theme.color.accentSoft : Theme.color.inset
                border.width: 1
                border.color: dropArea.containsDrag ? Theme.color.accent
                                                    : Theme.color.borderStrong

                Column {
                    anchors.centerIn: parent
                    spacing: Theme.space.xs

                    VoIcon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        name: "download"
                        iconSize: Theme.size.iconLg
                        opacity: 0.75
                    }

                    Text {
                        text: VoLocale.t("add.dropTitle")
                        font.family: Theme.type.family
                        font.pixelSize: Theme.type.body
                        font.weight: Theme.type.weightSemibold
                        color: Theme.color.textPrimary
                        horizontalAlignment: Text.AlignHCenter
                    }

                    Text {
                        text: VoLocale.t("add.dropHint")
                        font.family: Theme.type.family
                        font.pixelSize: Theme.type.caption
                        color: Theme.color.textSecondary
                        horizontalAlignment: Text.AlignHCenter
                    }
                }
            }
        }

        // Equal-width columns with explicit widths. A RowLayout with two
        // fillWidth columns whose children bind width to parent collapsed the
        // first column to zero width under Qt 6.12 in LTR.
        Row {
            id: sourceActions
            width: parent.width
            spacing: Theme.space.md

            readonly property real columnWidth: (width - spacing) / 2

            Column {
                width: sourceActions.columnWidth
                spacing: Theme.space.xs

                VoButton {
                    width: parent.width
                    iconName: "file"
                    text: VoLocale.t("add.pickExe")
                    onClicked: exeDialog.open()
                }

                Text {
                    width: parent.width
                    text: VoLocale.t("add.pickExeHint")
                    wrapMode: Text.WordWrap
                    font.family: Theme.type.family
                    font.pixelSize: Theme.type.caption
                    color: Theme.color.textTertiary
                    horizontalAlignment: Text.AlignLeft
                }
            }

            Column {
                width: sourceActions.columnWidth
                spacing: Theme.space.xs

                VoButton {
                    width: parent.width
                    iconName: "folder"
                    text: VoLocale.t("add.pickFolder")
                    onClicked: folderDialog.open()
                }

                Text {
                    width: parent.width
                    text: VoLocale.t("add.pickFolderHint")
                    wrapMode: Text.WordWrap
                    font.family: Theme.type.family
                    font.pixelSize: Theme.type.caption
                    color: Theme.color.textTertiary
                    horizontalAlignment: Text.AlignLeft
                }
            }
        }

        RowLayout {
            width: parent.width
            spacing: Theme.space.sm

            Item { Layout.fillWidth: true }

            VoButton {
                text: VoLocale.t("action.cancel")
                onClicked: dialog.close()
            }
        }
    }

    // ------------------------------------------------------ step: executable
    Column {
        width: parent.width
        spacing: Theme.space.md
        visible: dialog.step === 1

        Text {
            width: parent.width
            text: VoLocale.t("add.executable")
            font.family: Theme.type.family
            font.pixelSize: Theme.type.caption
            font.weight: Theme.type.weightSemibold
            color: Theme.color.textSecondary
            horizontalAlignment: Text.AlignLeft
        }

        Text {
            width: parent.width
            text: dialog.selectedFolder
            elide: Text.ElideMiddle
            font.family: Theme.type.family
            font.pixelSize: Theme.type.caption
            color: Theme.color.textTertiary
            horizontalAlignment: Text.AlignLeft
        }

        Rectangle {
            width: parent.width
            height: 48
            visible: dialog.scanning
            radius: Theme.radius.sm
            color: Theme.color.accentSoft
            border.width: 1
            border.color: Theme.color.accent

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Theme.space.md
                anchors.rightMargin: Theme.space.md
                spacing: Theme.space.sm

                VoIcon {
                    id: scanIcon
                    name: "refresh"
                    iconSize: Theme.size.iconSm

                    RotationAnimation on rotation {
                        from: 0
                        to: 360
                        duration: 900
                        loops: Animation.Infinite
                        running: dialog.scanning
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: VoLocale.t("add.scanning")
                    font.family: Theme.type.family
                    font.pixelSize: Theme.type.caption
                    color: Theme.color.textPrimary
                    horizontalAlignment: Text.AlignLeft
                }
            }
        }

        Text {
            width: parent.width
            visible: !dialog.scanning && dialog.candidates.length === 0
            text: VoLocale.t("add.noCandidates")
            wrapMode: Text.WordWrap
            font.family: Theme.type.family
            font.pixelSize: Theme.type.body
            color: Theme.color.textSecondary
            horizontalAlignment: Text.AlignLeft
        }

        Text {
            width: parent.width
            visible: !dialog.scanning && dialog.candidates.length > 0
            text: VoLocale.t("add.candidates")
            font.family: Theme.type.family
            font.pixelSize: Theme.type.caption
            font.weight: Theme.type.weightSemibold
            color: Theme.color.textSecondary
            horizontalAlignment: Text.AlignLeft
        }

        Column {
            width: parent.width
            spacing: Theme.space.xs

            Repeater {
                model: dialog.scanning ? [] : dialog.candidates

                delegate: Rectangle {
                    id: candidate

                    width: parent.width
                    height: 44
                    radius: Theme.radius.sm
                    activeFocusOnTab: true
                    color: dialog.selectedExecutable === modelData
                           ? Theme.color.accentSoft
                           : (candidateHover.hovered ? Theme.color.surfaceHover
                                                     : Theme.color.inset)
                    border.width: candidate.activeFocus ? 2 : 1
                    border.color: dialog.selectedExecutable === modelData
                                  ? Theme.color.accent
                                  : (candidate.activeFocus ? Theme.color.focus
                                                           : Theme.color.borderSubtle)

                    HoverHandler { id: candidateHover }

                    Keys.onPressed: function (event) {
                        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter
                                || event.key === Qt.Key_Space) {
                            dialog.selectCandidate(modelData)
                            event.accepted = true
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Theme.space.md
                        anchors.rightMargin: Theme.space.md
                        spacing: Theme.space.sm

                        VoIcon {
                            name: "file"
                            iconSize: Theme.size.iconSm
                            opacity: 0.7
                        }

                        Text {
                            Layout.fillWidth: true
                            text: modelData
                            elide: Text.ElideMiddle
                            font.family: Theme.type.family
                            font.pixelSize: Theme.type.caption
                            color: Theme.color.textPrimary
                            horizontalAlignment: Text.AlignLeft
                        }

                        VoIcon {
                            name: "check"
                            iconSize: Theme.size.iconSm
                            visible: dialog.selectedExecutable === modelData
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            candidate.forceActiveFocus()
                            dialog.selectCandidate(modelData)
                        }
                    }

                    Accessible.role: Accessible.RadioButton
                    Accessible.name: modelData
                    Accessible.checked: dialog.selectedExecutable === modelData
                }
            }
        }

        RowLayout {
            width: parent.width
            spacing: Theme.space.sm

            VoButton {
                text: VoLocale.t("action.back")
                onClicked: dialog.step = 0
            }

            VoButton {
                text: VoLocale.t("add.pickExe")
                onClicked: exeDialog.open()
            }

            Item { Layout.fillWidth: true }

            VoButton {
                text: VoLocale.t("action.cancel")
                onClicked: dialog.close()
            }

            VoButton {
                variant: "primary"
                text: VoLocale.t("action.next")
                enabled: dialog.selectedExecutable !== ""
                onClicked: dialog.goToDetails()
            }
        }
    }

    // --------------------------------------------------------- step: details
    Column {
        width: parent.width
        spacing: Theme.space.md
        visible: dialog.step === 2

        VoTextField {
            id: nameField
            width: parent.width
            label: VoLocale.t("add.name")
            placeholder: VoLocale.t("add.namePlaceholder")
            onEdited: dialog.nameAuto = false
            onAccepted: {
                if (dialog.canCommit)
                    dialog.commit()
            }
        }

        VoInfoRow {
            width: parent.width
            label: VoLocale.t("add.executable")
            value: dialog.selectedExecutable
            labelWidth: 110
        }

        Rectangle {
            width: parent.width
            height: duplicateText.implicitHeight + 2 * Theme.space.md
            visible: dialog.duplicateName !== ""
            radius: Theme.radius.sm
            color: Theme.color.warningSoft
            border.width: 1
            border.color: Theme.color.warning

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Theme.space.md
                anchors.rightMargin: Theme.space.md
                spacing: Theme.space.sm

                VoIcon {
                    name: "info"
                    iconSize: Theme.size.iconSm
                }

                Text {
                    id: duplicateText
                    Layout.fillWidth: true
                    text: VoLocale.t("add.duplicate")
                    wrapMode: Text.WordWrap
                    font.family: Theme.type.family
                    font.pixelSize: Theme.type.caption
                    color: Theme.color.textPrimary
                    horizontalAlignment: Text.AlignLeft
                }
            }
        }

        RowLayout {
            width: parent.width
            spacing: Theme.space.sm

            VoButton {
                text: VoLocale.t("action.back")
                onClicked: dialog.step = dialog.candidates.length > 0 ? 1 : 0
            }

            Item { Layout.fillWidth: true }

            VoButton {
                text: VoLocale.t("action.cancel")
                onClicked: dialog.close()
            }

            VoButton {
                variant: "primary"
                text: dialog.duplicateName !== "" ? VoLocale.t("action.save")
                                                  : VoLocale.t("action.addGame")
                enabled: dialog.canCommit
                onClicked: dialog.commit()
            }
        }
    }

    Timer {
        id: scanTimer
        interval: 80
        repeat: false

        onTriggered: {
            if (!dialog.hasModel) {
                dialog.scanning = false
                return
            }
            dialog.candidates = gameModel.suggestExecutables(dialog.selectedFolder)
            dialog.scanning = false
            if (dialog.candidates.length === 0)
                dialog.notify(VoLocale.t("add.noCandidates"), "error")
        }
    }

    FileDialog {
        id: exeDialog
        title: VoLocale.t("add.pickExe")
        fileMode: FileDialog.OpenFile
        nameFilters: [VoLocale.t("add.filterExe"), VoLocale.t("add.filterAll")]
        onAccepted: dialog.chooseExecutable(VoUtil.toLocalPath(selectedFile))
    }

    FolderDialog {
        id: folderDialog
        title: VoLocale.t("add.pickFolder")
        onAccepted: dialog.startFolderScan(VoUtil.toLocalPath(selectedFolder))
    }
}
