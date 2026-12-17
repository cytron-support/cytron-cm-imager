// SPDX-License-Identifier: Apache-2.0
// Asks the user to put a Compute Module carrier board into USB boot mode
// (boot switch at 1 / nRPIBOOT) before the usbboot mass-storage gadget is
// sideloaded.

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import RpiImager
import "../../qmlcomponents"

BaseDialog {
    id: root
    objectName: "bootSwitchConfirmDialog"

    closePolicy: Popup.CloseOnEscape
    required property Item overlayParent
    parent: overlayParent
    anchors.centerIn: parent

    // "cm4" or "cm5"
    property string board: "cm4"
    readonly property string boardName: board === "cm5" ? qsTr("Compute Module 5") : qsTr("Compute Module 4")

    signal confirmed(string board)
    signal cancelled()

    function openFor(b) {
        root.board = b
        switchConfirmed.checked = false
        root.open()
    }

    function escapePressed() {
        root.close()
        root.cancelled()
    }

    Component.onCompleted: {
        registerFocusGroup("content", function() {
            return (ImageWriterSingleton && ImageWriterSingleton.screenReaderActive)
                    ? [headingText, stepsText, switchConfirmed] : [switchConfirmed]
        }, 0)
        registerFocusGroup("buttons", function() {
            return [cancelButton, continueButton]
        }, 1)
    }

    FocusableText {
        id: headingText
        text: qsTr("Put the %1 into USB boot mode").arg(root.boardName)
        font.pointSize: Style.fontSizeHeading
        font.family: Style.fontFamilyBold
        font.bold: true
        color: Style.formLabelColor
        wrapMode: Text.WordWrap
        Layout.fillWidth: true
        Accessible.role: Accessible.Heading
        Accessible.name: text
        Accessible.ignored: false
    }

    FocusableText {
        id: stepsText
        textFormat: Text.StyledText
        text: qsTr("1. Disconnect the power from the carrier board.") + "<br>"
              + qsTr("2. Flip the boot switch (labelled <b>BOOT</b>, <b>nRPIBOOT</b> or <b>EMMC-DISABLE</b>) from 0 to <b>1</b>.") + "<br>"
              + qsTr("3. Connect the board's USB port to this computer with a data-capable USB cable.") + "<br>"
              + qsTr("4. Reconnect the power.") + "<br><br>"
              + qsTr("Once the board is detected, its storage (eMMC) will appear as a USB drive you can write to. "
                     + "When writing has finished, flip the switch back to <b>0</b> so the board boots from its storage.")
        font.pointSize: Style.fontSizeDescription
        font.family: Style.fontFamily
        color: Style.textDescriptionColor
        wrapMode: Text.WordWrap
        lineHeight: 1.3
        Layout.fillWidth: true
        Layout.topMargin: Style.spacingSmall
        Accessible.name: text.replace(/<br\s*\/?>/g, ' ').replace(/<[^>]+>/g, '')
        Accessible.ignored: false
    }

    ImCheckBox {
        id: switchConfirmed
        objectName: "bootSwitchConfirmedCheckBox"
        text: qsTr("I have flipped the boot switch from 0 to 1 (BOOT)")
        Layout.fillWidth: true
        Layout.topMargin: Style.spacingSmall
        Accessible.name: text
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: Style.spacingMedium
        spacing: Style.spacingMedium
        Item { Layout.fillWidth: true }

        ImButton {
            id: cancelButton
            text: CommonStrings.cancel
            accessibleDescription: qsTr("Go back to board selection")
            activeFocusOnTab: true
            onClicked: {
                root.close()
                root.cancelled()
            }
        }

        ImButtonRed {
            id: continueButton
            objectName: "bootSwitchContinueButton"
            text: CommonStrings.continueText
            enabled: switchConfirmed.checked
            accessibleDescription: qsTr("Confirm the boot switch is set and continue to operating system selection")
            activeFocusOnTab: true
            onClicked: {
                root.close()
                root.confirmed(root.board)
            }
        }
    }
}
