# Raspberry Pi PS Vita USB Dock (vd2027)

A simple, plug-and-play Raspberry Pi dock setup for the PS Vita using `cvlc`, `udev`, and `systemd`. Plugging in your PS Vita creates `/dev/vitavideo` and starts fullscreen video with USB audio automatically; unplugging it stops playback cleanly.

## Requirements

* **PS Vita (HENkaku):** Install an audio-enabled UVC kernel plugin under `*KERNEL` in `ur0:tai/config.txt` and reboot:
    *  [VitaStream](https://github.com/devnoname120/vitastream) (`vitastream.skprx`) — Automatically creates `ur0:/tai/vitastream.cfg` on startup; where you can set `screen=off` (and optionally `speakers=off` to mute the Vita's built-in speakers) and reboot to turn off either the OLED or LCD panel while docked. (Recommended if using cvlc or mpv) 
    *  [VitaUSBStream](https://github.com/BMK-Studio/VitaUSBStream) — Alternative USB video and audio option installed via VPK and toggled from **VUS Control** (including Screen On / Screen Off mode). Remove older `vitastream.skprx` or `vita-udcd-uvc` entries from `*KERNEL` so only one streaming plugin is active at a time. Note: `vita-uvc-app`'s `--audio` option uses `VitaUSBStream` (via PipeWire `pw-loopback`), not `VitaStream`.



* **Raspberry Pi:** Tested on Raspberry Pi 3 running Raspberry Pi OS (`vlc` and `alsa-utils` are installed by `install.sh`).

## Files

* `99-vitadock.rules` — `udev` rule matching Sony Vendor ID `054c` (`ATTR{index}=="0"`) to symlink `/dev/vitavideo` and start `vitadock.service`.
* `vitadock.service` — `systemd` unit bound to `/dev/vitavideo` that launches `vitadock.sh` directly from `vd2027` on connect and sends `SIGTERM` on disconnect.
* `vitadock.sh` — Matches Sony USB ID `054c:` first, then checks capture card names (defaulting to card 2, device 0) before launching fullscreen `cvlc` at rate `2.25` with `gles2,any` output, disabled time-stretch, empty analog standard, and `100` ms caching.
* `install.sh` — Installs `vlc` and `alsa-utils`, and installs `99-vitadock.rules` and `vitadock.service` pointing directly to `vitadock.sh` inside `vd2027`.
* `uninstall.sh` — Stops `vitadock.service`, removes the installed files, and reloads `udev` and `systemd`.
* `wizard.sh` — Opens a RetroPie-style `whiptail` menu that auto-detects `.sh` scripts in `vd2027` (turning subfolders containing `.sh` scripts into submenus and reading optional `# DESC:` labels) and runs them directly from the folder.
*  `pull.sh` — Runs `git fetch origin main + git reset --hard origin/main` with `safe.directory` inside `vd2027` (preserving repository ownership when launched via `sudo ./wizard.sh`), restores `+x` on all `.sh` files, and restarts `vitadock.service` if the Vita is plugged in.
*  `Live Diagnostics/` — Submenu scripts for checking `/dev/vitavideo`, USB audio capture cards, and recent `vitadock.service` logs (pausing `cvlc` while open so the dialog stays on top).
* `Raspberry Pi Fine Tuning/` — Submenu scripts for Pi 3 and under GPU memory tuning (`gpu_mem` with backup and revert) and `:live-caching` adjustments in `./vitadock.sh`.
* `Switch Launcher/` — Submenu scripts that swap the active launcher between `cvlc`, `mpv`, and `vita-uvc-app` while keeping a backup of the default script.


## Install
Install the scripts and run the install.sh either through the wizard or just install via command line. after you use the wizard to install exit and test. Same with just install run it and then test. The wizard has some other scripts just you can mess around with, but they are not requried.

### Wizard
```bash
git clone https://github.com/CrashCortez/vd2027.git
cd vd2027
chmod +x install.sh vitadock.sh uninstall.sh pull.sh wizard.sh
sudo ./wizard.sh
```
### Just Install

Without the wizard and just install.
```bash
git clone https://github.com/CrashCortez/vd2027.git
cd vd2027
chmod +x install.sh vitadock.sh uninstall.sh pull.sh wizard.sh
sudo ./install.sh
```

Keep the cloned `vd2027` folder in the same location so `vitadock.service` can launch `./vitadock.sh`. Plug in your PS Vita over USB to start playback, and unplug it to exit `cvlc`.

## Extending the Wizard

* **Custom labels:** Add an optional `# DESC: Your Menu Label` comment near the top of any `.sh` file to use that label in `wizard.sh`; otherwise, it falls back to the filename.
* **Submenus:** Place `.sh` scripts inside a subfolder in `vd2027` and `wizard.sh` automatically lists the folder name as a submenu entry.

## Tuning & Troubleshooting

* **Latency buffer:** `vitadock.sh` pairs `:live-caching=100` (100 ms) with `--rate=2.25`, `--vout=gles2,any`, and `--no-audio-time-stretch` for roughly half-second latency and clean USB audio on a Pi 3 with stock OS memory settings (falling back automatically if `gles2` has no window on headless Pi 4/5 setups). Adjust `:live-caching` inside `./vitadock.sh` if sound crackles (avoid `0`, which causes underwater audio).
* **Audio capture:** Checks `/proc/asound/card*/usbid` for `054c:` first, then scans capture labels (`vitastream`, `vitausb`, `vus`, `psvita`, `vita`, `usb audio`) before defaulting to `hw:2,0`.
* **Logs:** Run `journalctl -u vitadock.service -n 25 --no-pager` to check service output.
* **NO Sound/Bad Video size:** unplug the vita and plug it back into the raspberry pi.
  
## Uninstall

```bash
sudo ./uninstall.sh
```
## Credits

- [xerpi](https://github.com/xerpi) for [vita-udcd-uvc](https://github.com/xerpi/vita-udcd-uvc), the original plugin that made the Vita a USB webcam. vitastream and everything else here is built on it.
- [SilentNightx](https://github.com/SilentNightx) and the original VitaDock team (Bu, ZoidBerg, Si, David-OX and myself Crash) for [VitaDock+](https://github.com/SilentNightx/VitaDockPlus) and the original VitaDock.
- [devnoname120](https://github.com/devnoname120) for [VitaStream](https://github.com/devnoname120/vitastream), which the dock uses for picture and sound.
- [BMK-Studio](https://github.com/BMK-Studio) for [VitaUSBStream](https://github.com/BMK-Studio/VitaUSBStream), another take on picture and sound over USB that helped show what was possible.
- [TheOfficialFloW](https://github.com/TheOfficialFloW), Team Molecule, and [Yifan Lu](https://github.com/yifanlu) for HENkaku and [taiHEN](https://github.com/yifanlu/taiHEN), which loads kernel streaming modules such as `vitastream`.
- The [VitaSDK](https://vitasdk.org) team for the toolchain and the [vita-headers](https://github.com/vitasdk/vita-headers) docs.
- [EduardMaschine](https://github.com "EduardMaschine vita-uvc-app github") for `vita-uvc-app` (low-latency upscaled UVC viewer for Raspberry Pi)




