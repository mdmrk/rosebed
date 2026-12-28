<div align="center">

<img src="web/favicon.svg" width="96" alt="">

# Rosebed

Minecraft Beta 1.7.3, client and server, ported to Zig

[**Play in the browser**](https://mdmrk.github.io/rosebed/) · [Download](#play) · [Build](docs/BUILD.md)

[![ci](https://img.shields.io/github/actions/workflow/status/mdmrk/rosebed/ci.yml?branch=main)](https://github.com/mdmrk/rosebed/actions/workflows/ci.yml)
[![release](https://img.shields.io/github/v/release/mdmrk/rosebed)](https://github.com/mdmrk/rosebed/releases/latest)
[![downloads](https://img.shields.io/github/downloads/mdmrk/rosebed/total)](https://github.com/mdmrk/rosebed/releases)
[![license](https://img.shields.io/github/license/mdmrk/rosebed)](LICENSE)

<img src="docs/hero.png" alt="A beach under a cliff with a cave, in Rosebed">

</div>

Rosebed is a port of the decompiled b1.7.3 client and dedicated server, done method by method. Seeds give the same worlds, b1.7.3 saves and texture packs load, and it plays online with the original client and server.

It runs on Linux, Windows, macOS, Android, iOS and in the browser, without Java. It supports touch and [gamepads](docs/CONTROLS.md).

|  |  |
| --- | --- |
| ![A snowy shore](docs/snow.png) | ![The player beside a cactus](docs/desert.png) |
| ![The inventory](docs/inventory.png) | ![The touch controls](docs/touch.png) |

## Play

The [browser version](https://mdmrk.github.io/rosebed/) is single player only. For multiplayer, download a build:

| Platform         | Stable                                                                                               | Nightly                                                                                               |
| ---------------- | ---------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------- |
| Linux (x86_64)   | [tar.gz](https://github.com/mdmrk/rosebed/releases/latest/download/rosebed-x86_64-linux.tar.gz)      | [tar.gz](https://github.com/mdmrk/rosebed/releases/download/nightly/rosebed-x86_64-linux.tar.gz)      |
| Windows (x86_64) | [zip](https://github.com/mdmrk/rosebed/releases/latest/download/rosebed-x86_64-windows.zip)          | [zip](https://github.com/mdmrk/rosebed/releases/download/nightly/rosebed-x86_64-windows.zip)          |
| macOS (arm64)    | [tar.gz](https://github.com/mdmrk/rosebed/releases/latest/download/rosebed-aarch64-macos.tar.gz)     | [tar.gz](https://github.com/mdmrk/rosebed/releases/download/nightly/rosebed-aarch64-macos.tar.gz)     |
| Web              | [tar.gz](https://github.com/mdmrk/rosebed/releases/latest/download/rosebed-wasm32-emscripten.tar.gz) | [tar.gz](https://github.com/mdmrk/rosebed/releases/download/nightly/rosebed-wasm32-emscripten.tar.gz) |
| Android (arm64)  | [apk](https://github.com/mdmrk/rosebed/releases/latest/download/rosebed-aarch64-linux-android.apk)   | [apk](https://github.com/mdmrk/rosebed/releases/download/nightly/rosebed-aarch64-linux-android.apk)   |
| Android (32-bit) |                                                                                                      | [apk](https://github.com/mdmrk/rosebed/releases/download/nightly/rosebed-arm-linux-androideabi.apk)   |
| iOS (arm64)      | [ipa](https://github.com/mdmrk/rosebed/releases/latest/download/rosebed-aarch64-ios.ipa)             | [ipa](https://github.com/mdmrk/rosebed/releases/download/nightly/rosebed-aarch64-ios.ipa)             |

Run `./rosebed <name>` to play with that name, or `./rosebed-server` to host. The server reads `server.properties` from the folder it runs in. Worlds, options and texture packs are kept in the program's folder, or in `$ROSEBED_DIR`.

## Build

With [Zig 0.17.1](https://ziglang.org/download/):

```sh
zig build fetch-assets      # once: downloads the game assets
zig build -Doptimize=fast   # builds into zig-out/bin
```

[`docs/BUILD.md`](docs/BUILD.md) covers web, Android, iOS and the tests.

## How close it is to the original

Of the original's 5504 methods, 4019 are compared on every commit with results recorded from the Java code ([report](docs/port/REPORT.md)). Whole play sessions are also run in both games and compared. Bugs of b1.7.3 are kept, and the few deliberate differences are [listed](docs/port/DIVERGENCES.md).

If anything else behaves differently from b1.7.3, please [open an issue](https://github.com/mdmrk/rosebed/issues).

## License

GPLv3, see [LICENSE](LICENSE). Not affiliated with Mojang or Microsoft. Minecraft is a trademark of Mojang.
