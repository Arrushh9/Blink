<p align="center"><img src="Blink.gif" width="128" alt="A black and white eye blinking"></p>

# Blink for macOS

A small menu bar app that reminds you to blink. A soft strip of color moves across your screen every five seconds. The eye in the menu bar blinks with it. Your clicks pass through the reminder.

[Download Blink for Mac](https://github.com/Arrushh9/Blink/releases/latest/download/Blink-macOS.zip) · [SHA-256 checksum](https://github.com/Arrushh9/Blink/releases/latest/download/SHA256SUMS)

## Watch the 15-second promo

https://github.com/user-attachments/assets/89be8ac0-0309-4d80-abdb-3bde0ac0a6bf

## Install

Requires macOS 13 or later on Apple silicon or Intel. Open the [latest release](https://github.com/Arrushh9/Blink/releases/latest) and download **Blink-macOS.zip** and **SHA256SUMS** from the same version. In Terminal, from the folder containing both files, verify the archive.

```sh
shasum -a 256 -c SHA256SUMS
```

If the result says **OK**, unzip the archive, drag Blink into Applications, and open it. Look for the eye in the menu bar. Quit a running copy before updating.

This build is ad hoc signed and has not been notarized by Apple. macOS may decline to open it. Leave security settings intact. You can review the code and build locally below.

## Ask your AI assistant

Copy this prompt.

> Download Blink for macOS from the latest stable release at https://github.com/Arrushh9/Blink/releases/latest. Check that this Mac runs macOS 13 or later. Download Blink-macOS.zip and SHA256SUMS together. Verify the ZIP's SHA-256 against the Blink-macOS.zip entry before extracting it. Stop on a mismatch or missing checksum. Install Blink.app in Applications and open it. Ask before replacing an existing installation. If macOS blocks it, leave security protections enabled and offer to build from the matching source tag.

## Make it yours

Click the eye to change the interval, pause reminders, or preview a sweep. A closed eye means paused.

Choose **Edit Strip…** and drag the band to eye level. Drag either edge to resize it. Click the swatch for the color wheel or RGB sliders. Set opacity, then click **Done** to save or **Cancel** to discard the changes. With the strip focused, the arrow keys move it and Shift with Up or Down adjusts the upper edge.

Blink respects Reduce Motion by fading the strip in place and keeping the menu bar eye still. Settings stay on your Mac. Blink uses no camera, screen capture, analytics, or network connection.

## Build from source

On a Mac with a recent Swift compiler and macOS SDK from Xcode or the Command Line Tools, review the files and run these commands in the source folder.

```sh
sh build.sh
open .build/Blink.app
```

The build generates the icon locally, compiles both architectures, combines them into a universal app, and signs it locally. No third-party packages are required.

## License

[MIT](LICENSE)
