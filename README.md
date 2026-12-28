<div align="center">

<img src="web/favicon.svg" width="96" alt="">

# Rosebed

Minecraft Beta 1.7.3, client and server, ported to Zig

[**Play in the browser**](https://mdmrk.github.io/rosebed/) · [Download](#play) · [Build](#build)

[![ci](https://img.shields.io/github/actions/workflow/status/mdmrk/rosebed/ci.yml?branch=main)](https://github.com/mdmrk/rosebed/actions/workflows/ci.yml)
[![release](https://img.shields.io/github/v/release/mdmrk/rosebed)](https://github.com/mdmrk/rosebed/releases/latest)
[![license](https://img.shields.io/github/license/mdmrk/rosebed)](LICENSE)

<img src="docs/hero.png" alt="A beach under a cliff with a cave, in Rosebed">

</div>

Rosebed is a port of the decompiled b1.7.3 client and dedicated server, done method by method. A seed gives the same world as in the original, b1.7.3 saves and texture packs load, and either side can play online with the original client or server.

It runs natively on Linux, Windows, macOS, Android and iOS, and as WebAssembly in the browser. Phones get touch controls, and gamepads are supported. The client is a single file of about 10 MB and does not need Java.

|  |  |
| --- | --- |
| ![A snowy shore](docs/snow.png) | ![The player beside a cactus](docs/desert.png) |
| ![The inventory](docs/inventory.png) | ![The touch controls](docs/touch.png) |

## How close it is to the original

The original has 5504 methods. For 4019 of them, results recorded from the Java code are compared with Rosebed's on every commit; the [report](docs/port/REPORT.md) lists the state of each class. Whole play sessions are also run in both games and compared.

Bugs of b1.7.3 are kept. The few differences made on purpose are in [`docs/port/DIVERGENCES.md`](docs/port/DIVERGENCES.md).

If something behaves differently from the real b1.7.3 and is not on that list, please [open an issue](https://github.com/mdmrk/rosebed/issues) with what you did and what the original does.

## Play

The [browser version](https://mdmrk.github.io/rosebed/) is single player only and keeps your worlds in the browser. For multiplayer, download a build:

| Platform         | Stable                                                                                               | Nightly                                                                                               |
| ---------------- | ---------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------- |
| Linux (x86_64)   | [tar.gz](https://github.com/mdmrk/rosebed/releases/latest/download/rosebed-x86_64-linux.tar.gz)      | [tar.gz](https://github.com/mdmrk/rosebed/releases/download/nightly/rosebed-x86_64-linux.tar.gz)      |
| Windows (x86_64) | [zip](https://github.com/mdmrk/rosebed/releases/latest/download/rosebed-x86_64-windows.zip)          | [zip](https://github.com/mdmrk/rosebed/releases/download/nightly/rosebed-x86_64-windows.zip)          |
| macOS (arm64)    | [tar.gz](https://github.com/mdmrk/rosebed/releases/latest/download/rosebed-aarch64-macos.tar.gz)     | [tar.gz](https://github.com/mdmrk/rosebed/releases/download/nightly/rosebed-aarch64-macos.tar.gz)     |
| Web              | [tar.gz](https://github.com/mdmrk/rosebed/releases/latest/download/rosebed-wasm32-emscripten.tar.gz) | [tar.gz](https://github.com/mdmrk/rosebed/releases/download/nightly/rosebed-wasm32-emscripten.tar.gz) |
| Android (arm64)  | [apk](https://github.com/mdmrk/rosebed/releases/latest/download/rosebed-aarch64-linux-android.apk)   | [apk](https://github.com/mdmrk/rosebed/releases/download/nightly/rosebed-aarch64-linux-android.apk)   |
| iOS (arm64)      | [ipa](https://github.com/mdmrk/rosebed/releases/latest/download/rosebed-aarch64-ios.ipa)             | [ipa](https://github.com/mdmrk/rosebed/releases/download/nightly/rosebed-aarch64-ios.ipa)             |

```sh
./rosebed          # client
./rosebed-server   # server
```

The client keeps its worlds, options and texture packs in its own folder (or in `$ROSEBED_DIR`); `./rosebed <name>` sets the player's name.

With a gamepad (Xbox names):

| Button | In the world | In menus |
| --- | --- | --- |
| Left stick | Walk | Move the cursor |
| Right stick | Look | |
| RT / LT | Attack / use | |
| A | Jump | Left click |
| B | Sneak | Back |
| X | Drop an item | Right click |
| Y | Inventory | Close the inventory |
| LB / RB, D-pad left / right | Change the held item | |
| D-pad up | Chat (multiplayer) | |
| Back | Third person | |
| Start | Menu | Back |

The server is set up as the original: `server.properties` in the folder it is run from, and commands on its console (`help` lists them).

## Build

You need [Zig 0.17.1](https://ziglang.org/download/).

```sh
zig build fetch-assets      # once: downloads the game assets
zig build -Doptimize=fast   # builds into zig-out/bin
```

Other commands:

```sh
zig build run                # run the client
zig build run-server         # run the server
zig build test               # run the tests
zig build parity             # parity tests against fixtures recorded from the real game
zig build port -- check      # porting tracker (see docs/port/PORTING.md)
zig build run -- Steve       # pass arguments after --
```

Debug builds (plain `zig build`) may be too slow to play.

### Web

You need [emscripten](https://emscripten.org/docs/getting_started/downloads.html):

```sh
sysroot="$(em-config CACHE)/sysroot"
zig build -Dtarget=wasm32-emscripten -Doptimize=fast \
  --sysroot "$sysroot" -Demscripten-sysroot="$sysroot"
```

The site ends up in `zig-out/www`.

### Android

You need the [Android NDK](https://developer.android.com/ndk/downloads), the Android SDK (with build-tools and a platform), `zip` and `keytool`.

```sh
zig build fetch-android-sdl   # once: downloads SDL3
zig build -Dtarget=aarch64-linux-android -Doptimize=fast \
  -Dandroid-ndk="$ANDROID_NDK_HOME" -Dandroid-sdk="$ANDROID_HOME"
```

If `ANDROID_NDK_HOME` and `ANDROID_HOME` are set, you can leave out the two `-D` options.

### iOS

You need macOS with Xcode and `zip`:

```sh
zig build fetch-ios-sdl   # once: downloads SDL3
zig build -Dtarget=aarch64-ios -Doptimize=fast
```

The iPhoneOS SDK is found with `xcrun`; pass `-Dios-sdk=<path>` if that fails.

## How it was made

The original was decompiled with [RetroMCP-Java](https://github.com/MCPHackers/RetroMCP-Java) and ported one method at a time. Every ported function is marked with the Java method it comes from. The rules are in [`docs/port/PORTING.md`](docs/port/PORTING.md), and [`docs/port/SAME.md`](docs/port/SAME.md) records what has been compared so far.

## License

GPLv3, see [LICENSE](LICENSE). Not affiliated with Mojang or Microsoft. Minecraft is a trademark of Mojang.
