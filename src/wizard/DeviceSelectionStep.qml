/*
 * SPDX-License-Identifier: Apache-2.0
 * Copyright (C) 2020 Raspberry Pi Ltd
 *
 * Compute Module selection: the first step of the CM flashing flow.
 * The user picks CM4 or CM5, confirms the carrier board's boot switch is at
 * 1 (USB boot), and the app starts sideloading usbboot's mass-storage gadget
 * in the background while the user chooses an OS.
 */

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import "../qmlcomponents"

import RpiImager

WizardStepBase {
    id: root

    readonly property HWListModel hwModel: ImageWriterSingleton.getHWList()

    title: qsTr("Select your Compute Module")
    showNextButton: true
    nextButtonEnabled: hasDeviceSelected

    property bool modelLoaded: false
    property bool hasDeviceSelected: false
    // "", "cm4" or "cm5" — the board whose boot switch has been confirmed
    property string selectedBoard: ""

    readonly property var boards: [
        { key: "cm4", image: "../icons/cm4_board.png", name: qsTr("Raspberry Pi Compute Module 4"),
          description: qsTr("CM4 / CM4 Lite on a carrier board (BCM2711). Uses Raspberry Pi 4 OS images.") },
        { key: "cm5", image: "../icons/cm5_board.png", name: qsTr("Raspberry Pi Compute Module 5"),
          description: qsTr("CM5 / CM5 Lite on a carrier board (BCM2712). Uses Raspberry Pi 5 OS images.") }
    ]

    function boardDisplayName(key) {
        for (var i = 0; i < boards.length; i++)
            if (boards[i].key === key) return boards[i].name
        return ""
    }

    function next() {
        root.nextClicked()
    }

    Component.onCompleted: {
        if (!modelLoaded) onOsListPreparedHandler()

        // Coming back to this step: keep the earlier choice.
        var prev = ImageWriterSingleton.computeModuleBoard()
        if (prev === "cm4" || prev === "cm5") {
            root.selectedBoard = prev
            root.hasDeviceSelected = true
        }

        root.registerFocusGroup("board_cards", function() {
            return [cm4Card, cm5Card]
        }, 0)
    }

    Connections {
        target: ImageWriterSingleton
        function onOsListPrepared() {
            if (root.modelLoaded && root.hwModel && root.hwModel.rowCount() === 0)
                root.modelLoaded = false
            root.onOsListPreparedHandler()
        }
        function onOsListUnavailableChanged() {
            if (!ImageWriterSingleton.isOsListUnavailable && root.hwModel) {
                root.modelLoaded = false
                root.onOsListPreparedHandler()
            }
        }
    }

    function onOsListPreparedHandler() {
        if (!root || !root.hwModel)
            return
        if (!modelLoaded) {
            if (root.hwModel.reload())
                modelLoaded = true
        }
        // The board may have been confirmed before the OS list arrived;
        // apply its hardware filter now.
        if (root.selectedBoard !== "" && root.hwModel.currentIndex < 0)
            applyHardwareFilter(root.selectedBoard)
    }

    // Point the OS list at the images that run on this board.
    function applyHardwareFilter(board) {
        var idx = root.hwModel ? root.hwModel.indexForComputeModule(board) : -1
        if (idx >= 0) {
            root.hwModel.currentIndex = idx
        } else {
            console.warn("No OS-list hardware entry found for", board, "- OS list will not be filtered")
        }
        root.wizardContainer.selectedDeviceName = boardDisplayName(board)
    }

    function confirmBoard(board) {
        root.selectedBoard = board
        root.hasDeviceSelected = true
        applyHardwareFilter(board)
        // Start waiting for the board in USB boot mode and sideload the
        // mass-storage gadget while the user picks an OS.
        ImageWriterSingleton.startComputeModuleBoot(board)
        Qt.callLater(root.next)
    }

    function chooseBoard(board) {
        bootSwitchDialog.openFor(board)
    }

    content: [
    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        Text {
            text: qsTr("Choose the Compute Module you want to flash. You will then be asked to set its boot switch so that this computer can see the module's storage as a USB drive.")
            font.pointSize: Style.fontSizeDescription
            font.family: Style.fontFamily
            color: Style.textDescriptionColor
            wrapMode: Text.WordWrap
            lineHeight: 1.3
            Layout.fillWidth: true
            Layout.leftMargin: Style.listItemPadding
            Layout.rightMargin: Style.listItemPadding
            Layout.bottomMargin: Style.spacingMedium
            Accessible.role: Accessible.StaticText
            Accessible.name: text
        }

        Repeater {
            model: root.boards
            delegate: Rectangle {
                id: card
                required property var modelData
                required property int index
                readonly property bool isSelected: root.selectedBoard === modelData.key

                objectName: modelData.key + "Card"
                Layout.fillWidth: true
                Layout.preferredHeight: Math.max(60, cardRow.implicitHeight + Style.spacingSmall + Style.spacingMedium)
                // White by default; greys out on hover to show it is the one being chosen.
                // No selection/focus box around the card.
                color: cardMouse.containsMouse ? Style.cardHoverBackgroundColor
                                               : Style.listViewRowBackgroundColor
                border.width: 0
                activeFocusOnTab: true

                Accessible.role: Accessible.Button
                Accessible.name: modelData.name + ". " + modelData.description
                Accessible.focusable: true
                Accessible.onPressAction: root.chooseBoard(card.modelData.key)

                Keys.onReturnPressed: root.chooseBoard(card.modelData.key)
                Keys.onEnterPressed: root.chooseBoard(card.modelData.key)
                Keys.onSpacePressed: root.chooseBoard(card.modelData.key)

                Component.onCompleted: {
                    if (modelData.key === "cm4") cm4CardRef.item = card
                    else cm5CardRef.item = card
                }

                MouseArea {
                    id: cardMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.chooseBoard(card.modelData.key)
                }

                RowLayout {
                    id: cardRow
                    anchors.fill: parent
                    anchors.leftMargin: Style.listItemPadding
                    anchors.rightMargin: Style.listItemPadding
                    anchors.topMargin: Style.spacingSmall
                    anchors.bottomMargin: Style.spacingMedium
                    spacing: Style.spacingMedium

                    // Same icon size as the Raspberry Pi model list: 40 px tall
                    Image {
                        Layout.preferredWidth: 56
                        Layout.preferredHeight: 40
                        Layout.alignment: Qt.AlignVCenter
                        source: card.modelData.image
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        mipmap: true
                        sourceSize: Qt.size(Math.round(56 * Screen.devicePixelRatio), Math.round(40 * Screen.devicePixelRatio))
                        Accessible.ignored: true
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Style.spacingXXSmall

                        Text {
                            text: card.modelData.name
                            font.pointSize: Style.fontSizeFormLabel
                            font.family: Style.fontFamilyBold
                            font.bold: true
                            color: Style.formLabelColor
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            Accessible.ignored: true
                        }
                        Text {
                            text: card.modelData.description
                            font.pointSize: Style.fontSizeDescription
                            font.family: Style.fontFamily
                            color: Style.textDescriptionColor
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            Accessible.ignored: true
                        }
                        Text {
                            visible: card.isSelected
                            text: qsTr("Boot switch confirmed")
                            font.pointSize: Style.fontSizeDescription
                            font.family: Style.fontFamily
                            color: Style.formControlActiveColor
                            Layout.fillWidth: true
                            Accessible.ignored: true
                        }
                    }
                }
            }
        }

        Item { Layout.fillHeight: true }
    }
    ]

    // Stable handles for the focus ring (Repeater delegates are created late).
    QtObject { id: cm4CardRef; property Item item: null }
    QtObject { id: cm5CardRef; property Item item: null }
    readonly property Item cm4Card: cm4CardRef.item
    readonly property Item cm5Card: cm5CardRef.item
    onCm5CardChanged: root.rebuildFocusOrder()

    BootSwitchConfirmDialog {
        id: bootSwitchDialog
        overlayParent: root.wizardContainer && root.wizardContainer.overlayRootRef
                       ? root.wizardContainer.overlayRootRef
                       : (root.Window.window ? root.Window.window.overlayRootItem : null)
        onConfirmed: function(board) { root.confirmBoard(board) }
    }
}
