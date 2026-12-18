# Mutmic

Mutmic is a simple Mac app for muting your microphone while using apps like Skydive. Press **Command + Shift + A** to mute your Mac’s default microphone. Press it again to unmute. The shortcut works even when another app is in front.

**Check which microphone your app uses.** Mutmic affects every app using the same microphone. If Skydive or another app uses a different microphone, it may still pick up your voice.

## Get started

### Ask an agent to build it

If you have a coding agent that can run commands on your Mac, copy and paste this prompt.

> Build Mutmic on my Mac from https://github.com/lorenmh/mutmic. Check for Xcode Command Line Tools and rustup, and help me install anything missing. Run `./bundle.sh`, verify the build, and show me where to find Mutmic.app in Finder.

### Build it yourself

You’ll need Xcode Command Line Tools and [rustup](https://rustup.rs/). If you need the Xcode tools, open Terminal and run `xcode-select --install`.

1. Download and unzip this repository.
2. In Terminal, type `cd` followed by a space, drag the unzipped folder into Terminal, and press Return.
3. Run the following commands to build the app and reveal it in Finder.

   ```sh
   ./bundle.sh
   open -R target/Mutmic.app
   ```

Move **Mutmic.app** to your Applications folder and double-click it. Look for the microphone in the menu bar at the top of your screen. Mutmic has no Dock icon.

## Using Mutmic

- **Mute or unmute** with **⌘⇧A** or click the menu bar microphone and choose the mute or unmute action. A slash through the microphone means it’s muted.
- **Change the shortcut** under **Settings…**. Try `ctrl+option+m` if the default conflicts with another app.
- **Hide the icon** by turning off **Show in menu bar**. The shortcut keeps working. Open Mutmic again from Finder to change settings or quit.

Mutmic remembers your settings. Quitting leaves the microphone in its current state. If you switch microphones, Mutmic follows the new default microphone and keeps its existing mute state. **Mute unavailable** means macOS can’t control mute on that input.

## How it works

Mutmic uses Rust and [Rune](https://github.com/anomalyco/rune) to register the global shortcut. It uses Apple’s AppKit for the menu and Core Audio to change the microphone’s mute setting. It never records audio.

- **Size** — The Apple silicon release executable measured about **1.2 MB** (1,207,888 bytes). The tools needed to build it take additional space.
- **Idle performance** — Mutmic waits for shortcut presses, menu clicks, and notifications from macOS when the microphone or mute state changes. It doesn’t repeatedly check the microphone or run a continuous drawing loop.

For developers, `cargo test --release` checks shortcut parsing. After building, run `target/release/mutmic --status` to check the default microphone without changing it.
