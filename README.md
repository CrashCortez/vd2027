# Raspberry Pi PS Vita USB Dock (vd2027)

A simple, plug-and-play Raspberry Pi dock setup for the PS Vita using `cvlc`, `udev`, and `systemd`. Plugging in your PS Vita creates `/dev/vitavideo` and starts fullscreen video with USB audio automatically; unplugging it stops playback cleanly.

## Requirements

* **PS Vita (HENkaku):** Install an audio-enabled UVC kernel plugin under `*KERNEL` in `ur0:tai/config.txt` and reboot:
    *  [VitaStream](https://github.com/devnoname120/vitastream) (`vitastream.skprx`) — Automatically creates `ur0:/tai/vitastream.cfg` on startup; where you can set `screen=off` (and optionally `speakers=off` to mute the Vita's built-in speakers) and reboot to turn off either the OLED or LCD panel while docked.

* **Raspberry Pi:** Tested on Raspberry Pi 3 running Raspberry Pi OS (`vlc` and `alsa-utils` are installed by `setup.sh`).

## Files

* `99-vitadock.rules` — `udev` rule matching Sony Vendor ID `054c` (`ATTR{index}=="0"`) to symlink `/dev/vitavideo` and start `vitadock.service`.
* `vitadock.service` — `systemd` unit bound to `/dev/vitavideo` that launches `vitadock.sh` directly from `vd2027` on connect and sends `SIGTERM` on disconnect.
* `vitadock.sh` — Detects the Vita ALSA capture device via `arecord -l` (falling back to `hw:2,0`) and runs `cvlc` fullscreen with `--rate=2.25`, `--vout=gles2,any`, `--no-audio-time-stretch`, `:v4l2-standard=`, and `:live-caching=100`.
* `setup.sh` — Installs `vlc` and `alsa-utils`, and installs `99-vitadock.rules` and `vitadock.service` pointing directly to `vitadock.sh` inside `vd2027`.
* `uninstall.sh` — Stops `vitadock.service`, removes the installed files, and reloads `udev` and `systemd`.
* `wizard.sh` — Opens a RetroPie-style `whiptail` menu that auto-detects `.sh` scripts in `vd2027` (turning subfolders containing `.sh` scripts into submenus and reading optional `# DESC:` labels) and runs them directly from the folder.
*  `pull.sh` — Runs `git fetch origin main + git reset --hard origin/main` with `safe.directory` inside `vd2027` (preserving repository ownership when launched via `sudo ./wizard.sh`), restores `+x` on all `.sh` files, and restarts `vitadock.service` if the Vita is plugged in.
*  `diagnostics/` — Submenu scripts for checking `/dev/vitavideo`, USB audio capture cards, and recent `vitadock.service` logs (pausing `cvlc` while open so the dialog stays on top).
*  `fine tuning/` — Submenu scripts for Pi 3 and under GPU memory tuning (`gpu_mem` with backup and revert) and `:live-caching` adjustments in `./vitadock.sh`.
*  `vita-uvc-app/` — Submenu scripts to install and switch `./vitadock.sh` to `vita-uvc-app` (with resolution, FPS, filter, `--pi3bp` MMAP, and `--audio` options) or restore the backed-up `cvlc` launcher.


## Install

```bash
git clone https://github.com/CrashCortez/vd2027.git
cd vd2027
chmod +x setup.sh vitadock.sh uninstall.sh pull.sh wizard.sh
sudo ./wizard.sh
```

Keep the cloned `vd2027` folder in the same location so `vitadock.service` can launch `./vitadock.sh`. Plug in your PS Vita over USB to start playback, and unplug it to exit `cvlc`.

## Extending the Wizard

* **Custom labels:** Add an optional `# DESC: Your Menu Label` comment near the top of any `.sh` file to use that label in `wizard.sh`; otherwise, it falls back to the filename.
* **Submenus:** Place `.sh` scripts inside a subfolder in `vd2027` and `wizard.sh` automatically lists the folder name as a submenu entry.

## Tuning & Troubleshooting

* **Latency buffer:** `vitadock.sh` pairs `:live-caching=100` (100 ms) with `--rate=2.25`, `--vout=gles2,any`, and `--no-audio-time-stretch` for roughly half-second latency and clean USB audio on a Pi 3 with stock OS memory settings (falling back automatically if `gles2` has no window on headless Pi 4/5 setups). Adjust `:live-caching` inside `./vitadock.sh` if sound crackles (avoid `0`, which causes underwater audio).
* **Audio device:** `vitadock.sh` searches `arecord -l` for `vitastream`, `psvita`, or `vita`, and falls back to `hw:2,0`. Check `arecord -l` with the Vita plugged in if your card number differs.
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
- [TheOfficialFloW](https://github.com/TheOfficialFloW), Team Molecule and everyone behind HENkaku, and [Yifan Lu](https://github.com/yifanlu) for [taiHEN](https://github.com/yifanlu/taiHEN), which vitadock_psfix uses to do its thing.
- The [VitaSDK](https://vitasdk.org) team for the toolchain and the [vita-headers](https://github.com/vitasdk/vita-headers) docs.
- [EduardMaschine](https://github.com "EduardMaschine vita-uvc-app github") for `vita-uvc-app` (low-latency upscaled UVC viewer for Raspberry Pi) and BenMitnicK for `VitaUSBStream` (USB audio extension for `udcd_uvc`).


