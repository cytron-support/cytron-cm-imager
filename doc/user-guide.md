# User guide

How to flash a Raspberry Pi Compute Module 4 or 5 with Cytron CM Imager.

## What you need

- A CM4 or CM5 (with eMMC, or with an NVMe drive on the carrier board) on a
  carrier board that has a **boot switch** (labelled BOOT, nRPIBOOT or
  EMMC-DISABLE) and a USB port that can act as a device (usually USB-C or
  micro-USB).
- A **data** USB cable. Charge-only cables are a common cause of "board not
  detected".
- Windows 10 or 11 (64-bit). The installer also installs the USB driver the
  board needs in boot mode.
- An internet connection to download the OS list and the image. Local image
  files also work offline (choose **Use custom** in the OS list).

## Flashing a board

```mermaid
flowchart LR
    A["Choose CM4 / CM5"] --> B["Boot switch to 1<br/>USB connected<br/>power on"]
    B --> C["Choose OS"]
    C --> D["Wait for banner:<br/>ready"]
    D --> E["Choose drive tagged<br/>Compute Module"]
    E --> F["Customise<br/>(optional)"]
    F --> G["Write + verify"]
    G --> H["Power off<br/>switch to 0<br/>power on"]
    G -. "Write another" .-> B
```

1. **Choose the board.** Pick **Compute Module 4** or **Compute Module 5**.
   A dialog asks you to put the board into USB boot mode:
   1. Disconnect the carrier board's power.
   2. Set the boot switch to **1**.
   3. Connect the board's USB port to this computer.
   4. Reconnect the power.

   Tick the confirmation box and press **Continue**. The app starts looking
   for the board in the background.

2. **Choose an OS.** The list shows images for the board you picked:
   Raspberry Pi 4 images for CM4, Raspberry Pi 5 images for CM5.

3. **Choose the storage.** The banner at the top shows the board's progress:
   *waiting for USB boot* → *loading mass-storage gadget* → *ready*. When it's
   ready, the module's storage appears in the list as a USB drive tagged
   **Compute Module**. This can take up to 30 seconds. Choose that drive.

   If you choose any other drive, the app asks you to confirm, because it's
   probably another USB drive on your computer and writing to it erases it.

4. **Customise** (optional): hostname, user, Wi-Fi, SSH and so on. This is
   the same as in Raspberry Pi Imager.

5. **Write.** The app writes the image and checks it.

6. **Finish.** Disconnect the power, set the boot switch back to **0**, and
   reconnect the power. The board now boots from the storage you wrote.

To flash another board of the same type, press **Write another**. The app
waits for the next board in USB boot mode and keeps your OS and
customisation choices.

## Good habits

- **Flash one board at a time.** With two boards of the same type in USB
  boot mode at once, the app uses whichever it finds first.
- **Connect other USB drives before choosing the board, or not at all.** The
  **Compute Module** tag goes on whichever new USB drive appears after you
  choose the board. A stick plugged in while the module is starting up would
  be tagged too.

## Troubleshooting

Start at the top and follow the first branch that matches.

```mermaid
flowchart TD
    S["Problem"] --> A{"What does the<br/>banner say?"}
    A -- "waiting for USB boot<br/>(stays there)" --> B{"Boot switch at 1 and board<br/>powered on after setting it?"}
    B -- no --> B1["Power off, set switch to 1,<br/>power on, press Retry"]
    B -- yes --> B2["Try a data USB cable and a<br/>direct port (no hub), press Retry"]
    A -- "different Raspberry Pi model" --> C1["Go back and pick the board<br/>that is actually connected"]
    A -- "USB boot driver<br/>not installed" --> D1["Accept the driver install,<br/>then press Retry"]
    A -- "ready" --> E{"Drive tagged<br/>Compute Module listed?"}
    E -- "no, after 30 s" --> E1["Press Detect again.<br/>CM4 Lite: needs storage attached"]
    E -- yes --> F{"Did writing<br/>succeed?"}
    F -- no --> F1["Check Controlled Folder Access;<br/>collect logs (see below)"]
    F -- yes --> G{"Board boots?"}
    G -- no --> G1["Switch back to 0<br/>and power-cycle"]
```

| What you see | What to do |
|---|---|
| Banner stays on "waiting for USB boot" | Check the boot switch is at **1** and that the board was powered on *after* you set it. Try another USB cable (data, not charge-only) and another USB port, avoiding hubs. Then press **Retry**. |
| "A different Raspberry Pi model is connected in USB boot mode" | You picked CM5 but a CM4 is connected, or the other way round. Go back and choose the right board. |
| "The Raspberry Pi USB boot driver is not installed" | Accept the offer to install the driver (Windows asks for administrator permission), then press **Retry**. |
| "No Compute Module … was detected" (after 5 minutes) | Disconnect and reconnect the power with the switch at **1**, then press **Retry**. |
| Banner says *ready* but no drive appears | Wait 30 seconds. If nothing appears, press **Detect again**. A CM4 Lite has no eMMC, so it only shows a drive if it has storage attached. |
| Writing fails with "Controlled Folder Access" | In Windows Security, allow `cytron-cm-imager.exe` under Controlled Folder Access. |
| Board doesn't boot after writing | Set the boot switch back to **0** and power-cycle the board. |

### Logs

Start the app with a log file when reporting a problem:

```
"C:\Program Files\Cytron Technologies\CM Imager\cytron-cm-imager.exe" --log-file %TEMP%\cm-imager.log --debug
```

The elevated writer helper logs to `%TEMP%\cytron-cm-imager-helper.log`.
Send both files with your report.

## Command-line options

| Option | Effect |
|---|---|
| `--repo <url-or-file>` | Use your own OS list instead of Raspberry Pi's |
| `--log-file <path>` | Write a log |
| `--debug` | Print debug messages |
| `--cli` | Command-line mode; `--cli --help` lists its options |
| `--enable-language-selection` | Show the language choice on start-up |

## Privacy

This app sends no usage statistics and doesn't check for app updates. The
OS list and OS images are downloaded from Raspberry Pi's servers (or from
your `--repo`). The USB boot files ship with the app. If they're missing,
they're downloaded from a fixed version of Raspberry Pi's usbboot repository
and checked before use.
