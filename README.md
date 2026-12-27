# Rosebed

[![license](https://img.shields.io/github/license/mdmrk/rosebed)](LICENSE)
[![ci](https://img.shields.io/github/actions/workflow/status/mdmrk/rosebed/ci.yml?branch=main)](https://github.com/mdmrk/rosebed/actions/workflows/ci.yml)

Minecraft Beta 1.7.3 rewritten in Zig, with a client and a dedicated server. It is a port of the original game's decompiled source, obtained with [RetroMCP-Java](https://github.com/MCPHackers/RetroMCP-Java), and matches it: same behavior, same worlds from the same seed, and multiplayer that works with it.

> [!IMPORTANT]
> The whole game is implemented. Anything that behaves differently from the real b1.7.3 is a bug. If you find one, [open an issue](https://github.com/mdmrk/rosebed/issues) saying what you did and what the original does instead.

## Index

- [Play](#play)
- [Build](#build)
  - [Web](#web)
  - [Android](#android)
  - [iOS](#ios)
- [License](#license)

## Play

**[Play in the browser](https://mdmrk.github.io/rosebed/)** (single player only)

Or download a build:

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
zig build port -- check      # porting tracker (see port/PORTING.md)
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

## License

GPLv3, see [LICENSE](LICENSE). Not affiliated with Mojang or Microsoft.
