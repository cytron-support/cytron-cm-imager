// SPDX-License-Identifier: Apache-2.0
// Shown when, during the Compute Module flow, the user picks a drive that
// did not appear after the module booted into USB mass-storage mode -- that
// is, a drive that is very likely NOT the module's eMMC/NVMe.

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import RpiImager
import "../../qmlcomponents"

BaseDialog {
    id: root
    objectName: "nonComputeModuleDriveDialog"

    closePolicy: Popup.CloseOnEscape
    required property Item overlayParent
    parent: overlayParent
    anchors.centerIn: parent

    property string boardName: ""
    property string driveName: ""
    property string sizeStr: ""
    // True when no drive has been identified as the module yet.
    property bool moduleNotFound: false
    // The drive item to hand back on confirmation
    property var pendingItem: null

    signal confirmed(var item)
    signal cancelled()

    function openFor(item, board, size, noModuleDrive) {
        // A copy, not the delegate: the drive list can refresh while the
        // dialog is open, and a destroyed delegate would read as nothing.
        root.pendingItem = {
            device: item.device,
            description: item.description,
            size: item.size,
            mountpoints: item.mountpoints || [],
            isSystem: !!item.isSystem,
            isRpiboot: !!item.isRpiboot,
            isFastbootStorage: !!item.isFastbootStorage,
            fastbootBlockDevice: item.fastbootBlockDevice || "",
            isComputeModule: !!item.isComputeModule,
            unselectable: !!item.unselectable
        }
        root.boardName = board
        root.driveName = item.description || item.device
        root.sizeStr = size
        root.moduleNotFound = noModuleDrive
        understood.checked = false
        root.open()
    }

    function escapePressed() {
        root.close()
        root.cancelled()
    }

    Component.onCompleted: {
        registerFocusGroup("content", function() {
            return (ImageWriterSingleton && ImageWriterSingleton.screenReaderActive)
                    ? [headingText, bodyText, understood] : [understood]
        }, 0)
        registerFocusGroup("buttons", function() {
            return [cancelButton, continueButton]
        }, 1)
    }

    FocusableText {
        id: headingText
        text: qsTr("This may not be the %1").arg(root.boardName)
        font.pointSize: Style.fontSizeHeading
        font.family: Style.fontFamilyBold
        font.bold: true
        color: Style.formLabelErrorColor
        wrapMode: Text.WordWrap
        Layout.fillWidth: true
        Accessible.role: Accessible.Heading
        Accessible.name: text
        Accessible.ignored: false
    }

    FocusableText {
        id: bodyText
        textFormat: Text.StyledText
        text: qsTr("You selected <b>%1</b> (%2).").arg(root.driveName).arg(root.sizeStr) + "<br><br>"
              + (root.moduleNotFound
                 ? qsTr("The %1's storage has not been detected yet. Wait until the banner above says it is ready, then choose the drive marked <b>Compute Module</b>.").arg(root.boardName)
                 : qsTr("This drive was already connected before the %1 started, so it is probably another USB drive. The module's storage is the drive marked <b>Compute Module</b>.").arg(root.boardName))
              + "<br><br>" + CommonStrings.warningRiskText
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
        id: understood
        objectName: "nonComputeModuleDriveUnderstoodCheckBox"
        text: qsTr("I am sure: erase this drive")
        Layout.fillWidth: true
        Layout.topMargin: Style.spacingSmall
        Accessible.name: text
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: Style.spacingMedium
        spacing: Style.spacingMedium
        Item { Layout.fillWidth: true }

        ImButtonRed {
            id: cancelButton
            objectName: "nonComputeModuleDriveCancelButton"
            text: CommonStrings.cancel
            accessibleDescription: qsTr("Go back and choose the drive marked Compute Module")
            activeFocusOnTab: true
            onClicked: {
                root.close()
                root.cancelled()
            }
        }

        ImButton {
            id: continueButton
            objectName: "nonComputeModuleDriveContinueButton"
            text: CommonStrings.continueText
            enabled: understood.checked
            accessibleDescription: qsTr("Use this drive even though it is probably not the Compute Module")
            activeFocusOnTab: true
            onClicked: {
                if (!enabled) return
                root.close()
                root.confirmed(root.pendingItem)
            }
        }
    }
}
