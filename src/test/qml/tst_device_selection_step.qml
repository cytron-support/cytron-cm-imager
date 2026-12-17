/*
 * SPDX-License-Identifier: Apache-2.0
 * Copyright (C) 2026 Raspberry Pi Ltd
 *
 * DeviceSelectionStep (Cytron CM Imager): choosing the Compute Module.
 *
 * Two boards, CM4 and CM5. Picking one does not select it: it raises the
 * boot-switch dialog, and only that dialog's confirmation selects the board,
 * names it to the wizard and moves on. The board must be chosen whether or
 * not an OS list was fetched -- the USB boot needs it either way.
 *
 * Confirming starts the real USB wait in ImageWriter. That only scans the
 * bus; cleanup() cancels it and forgets the board, because the board lives
 * on the process-wide singleton and the storage step reads it.
 */

import QtQuick
import QtQuick.Controls
import QtTest
import RpiImager

TestCase {
    id: testCase
    name: "DeviceSelectionStep"
    when: windowShown
    width: 900
    height: 700
    visible: true

    Item {
        id: overlayRoot
        anchors.fill: parent
    }

    QtObject {
        id: fakeContainer
        // WizardStepBase reads this on every step.
        property string networkInfoText: ""
        property bool disableWarnings: false
        property var overlayRootRef: overlayRoot
        // The step names the chosen board here.
        property string selectedDeviceName: ""
    }

    Component {
        id: stepComponent
        DeviceSelectionStep {
            wizardContainer: fakeContainer
            width: 900
            height: 700
        }
    }

    SignalSpy {
        id: advanced
        signalName: "nextClicked"
    }

    property var step: null

    function makeStep() {
        step = createTemporaryObject(stepComponent, testCase)
        verify(step !== null, "the step has to instantiate")
        advanced.target = step
        advanced.clear()
        return step
    }

    function init() {
        ImageWriterSingleton.cancelComputeModuleBoot(true)
        fakeContainer.selectedDeviceName = ""
        makeStep()
    }

    function cleanup() {
        advanced.target = null
        step = null
        ImageWriterSingleton.cancelComputeModuleBoot(true)
    }

    function dialog() {
        const d = findChild(step, "bootSwitchConfirmDialog")
        verify(d, "found the boot switch dialog")
        return d
    }

    function dialogChild(name) {
        const c = findChild(dialog(), name)
        verify(c, "found " + name)
        return c
    }

    function card(key) {
        const c = key === "cm4" ? step.cm4Card : step.cm5Card
        verify(c, "the " + key + " card is on screen")
        return c
    }

    function ask(key) {
        mouseClick(card(key))
        tryVerify(function () { return dialog().opened }, 3000,
                  "clicking a board raises the boot switch dialog")
    }

    // -- What is offered ------------------------------------------------------

    function test_both_boards_are_offered() {
        tryVerify(function () { return step.cm4Card && step.cm5Card }, 3000)
        verify(card("cm4").visible)
        verify(card("cm5").visible)
        verify(String(card("cm4").Accessible.name).indexOf("Compute Module 4") >= 0)
        verify(String(card("cm5").Accessible.name).indexOf("Compute Module 5") >= 0)
    }

    function test_next_waits_for_a_board() {
        verify(!step.hasDeviceSelected)
        verify(!step.nextButtonEnabled, "nothing chosen, nothing to go on with")
    }

    // -- The boot switch dialog ------------------------------------------------

    function test_clicking_a_board_asks_before_choosing_it() {
        ask("cm5")
        compare(dialog().board, "cm5")
        verify(!step.hasDeviceSelected, "a click alone chooses nothing")
        compare(fakeContainer.selectedDeviceName, "")
        compare(ImageWriterSingleton.computeModuleBoard(), "",
                "and nothing is waiting for a board yet")
    }

    function test_continue_needs_the_switch_confirmed() {
        ask("cm4")
        const box = dialogChild("bootSwitchConfirmedCheckBox")
        const go = dialogChild("bootSwitchContinueButton")
        verify(!box.checked, "the box starts unticked")
        verify(!go.enabled, "so Continue is not available")
        box.checked = true
        verify(go.enabled)
    }

    function test_the_box_is_unticked_again_for_the_next_board() {
        ask("cm4")
        dialogChild("bootSwitchConfirmedCheckBox").checked = true
        dialog().escapePressed()
        tryVerify(function () { return !dialog().opened }, 3000)

        ask("cm5")
        verify(!dialogChild("bootSwitchConfirmedCheckBox").checked,
               "a tick for one board is not a tick for the other")
    }

    function test_cancelling_chooses_nothing() {
        ask("cm5")
        dialog().escapePressed()
        tryVerify(function () { return !dialog().opened }, 3000)
        verify(!step.hasDeviceSelected)
        compare(fakeContainer.selectedDeviceName, "")
        compare(advanced.count, 0)
        compare(ImageWriterSingleton.computeModuleBoard(), "")
    }

    function test_confirming_chooses_the_board_and_moves_on_data() {
        return [
            { tag: "cm4", key: "cm4", name: "Raspberry Pi Compute Module 4" },
            { tag: "cm5", key: "cm5", name: "Raspberry Pi Compute Module 5" }
        ]
    }

    function test_confirming_chooses_the_board_and_moves_on(data) {
        ask(data.key)
        dialogChild("bootSwitchConfirmedCheckBox").checked = true
        mouseClick(dialogChild("bootSwitchContinueButton"))

        tryVerify(function () { return advanced.count === 1 }, 3000,
                  "confirming moves the wizard on")
        verify(step.hasDeviceSelected)
        compare(step.selectedBoard, data.key)
        compare(fakeContainer.selectedDeviceName, data.name)
        compare(ImageWriterSingleton.computeModuleBoard(), data.key,
                "and the wait for that board has begun")
    }

    // -- Coming back ------------------------------------------------------------

    function test_coming_back_keeps_the_board_chosen_earlier() {
        ask("cm5")
        dialogChild("bootSwitchConfirmedCheckBox").checked = true
        mouseClick(dialogChild("bootSwitchContinueButton"))
        tryVerify(function () { return advanced.count === 1 }, 3000)

        makeStep()
        compare(step.selectedBoard, "cm5")
        verify(step.hasDeviceSelected)
        verify(step.nextButtonEnabled, "Next is available straight away")
    }

    // -- Keyboard ---------------------------------------------------------------

    function test_a_board_can_be_picked_from_the_keyboard_data() {
        return [
            { tag: "return", key: Qt.Key_Return },
            { tag: "enter",  key: Qt.Key_Enter },
            { tag: "space",  key: Qt.Key_Space }
        ]
    }

    function test_a_board_can_be_picked_from_the_keyboard(data) {
        card("cm4").forceActiveFocus()
        keyClick(data.key)
        tryVerify(function () { return dialog().opened }, 3000, data.tag)
        compare(dialog().board, "cm4")
    }

    // -- With no OS list --------------------------------------------------------

    function test_a_board_can_be_chosen_with_no_os_list() {
        // Without a list there is nothing to filter, but the USB boot still
        // needs the board, so the choice is offered regardless.
        step.applyHardwareFilter("cm4")
        compare(fakeContainer.selectedDeviceName, "Raspberry Pi Compute Module 4",
                "the board is named whether or not the list had an entry for it")
    }
}
