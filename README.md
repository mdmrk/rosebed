# Rosebed

[![license](https://img.shields.io/github/license/mdmrk/rosebed)](LICENSE)
[![ci](https://img.shields.io/github/actions/workflow/status/mdmrk/rosebed/ci.yml?branch=main)](https://github.com/mdmrk/rosebed/actions/workflows/ci.yml)

Minecraft Beta 1.7.3 rewritten in Zig, with a client and a dedicated server. It is a port of the original game's decompiled source, obtained with [RetroMCP-Java](https://github.com/MCPHackers/RetroMCP-Java), and matches it: same behavior, same worlds from the same seed, and multiplayer that works with it.

> [!IMPORTANT]
> The whole game is implemented. Anything that behaves differently from the real b1.7.3 is a bug. If you find one, [open an issue](https://github.com/mdmrk/rosebed/issues) saying what you did and what the original does instead.

## Index

- [Play](#play)
- [Build](#build)
- [License](#license)

## Play

Download a build:

| Platform         | Stable                                                                                               | Nightly                                                                                               |
| ---------------- | ---------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------- |
| Linux (x86_64)   | [tar.gz](https://github.com/mdmrk/rosebed/releases/latest/download/rosebed-x86_64-linux.tar.gz)      | [tar.gz](https://github.com/mdmrk/rosebed/releases/download/nightly/rosebed-x86_64-linux.tar.gz)      |
| Windows (x86_64) | [zip](https://github.com/mdmrk/rosebed/releases/latest/download/rosebed-x86_64-windows.zip)          | [zip](https://github.com/mdmrk/rosebed/releases/download/nightly/rosebed-x86_64-windows.zip)          |
| macOS (arm64)    | [tar.gz](https://github.com/mdmrk/rosebed/releases/latest/download/rosebed-aarch64-macos.tar.gz)     | [tar.gz](https://github.com/mdmrk/rosebed/releases/download/nightly/rosebed-aarch64-macos.tar.gz)     |

```sh
./rosebed          # client
./rosebed-server   # server
```

The client keeps its worlds, options and texture packs in its own folder (or in `$ROSEBED_DIR`); `./rosebed <name>` sets the player's name.

The server is set up as the original: `server.properties` in the folder it is run from, and commands on its console (`help` lists them).

## Build

You need [Zig 0.17.0](https://ziglang.org/download/).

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

## License

GPLv3, see [LICENSE](LICENSE). Not affiliated with Mojang or Microsoft.
