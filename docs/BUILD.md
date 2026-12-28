# Build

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

## Web

You need [emscripten](https://emscripten.org/docs/getting_started/downloads.html):

```sh
sysroot="$(em-config CACHE)/sysroot"
zig build -Dtarget=wasm32-emscripten -Doptimize=fast \
  --sysroot "$sysroot" -Demscripten-sysroot="$sysroot"
```

The site ends up in `zig-out/www`.

## Android

You need the [Android NDK](https://developer.android.com/ndk/downloads), the Android SDK (with build-tools and a platform), `zip` and `keytool`.

```sh
zig build fetch-android-sdl   # once: downloads SDL3
zig build -Dtarget=aarch64-linux-android -Doptimize=fast \
  -Dandroid-ndk="$ANDROID_NDK_HOME" -Dandroid-sdk="$ANDROID_HOME"
```

For phones that only run 32-bit apps, use `-Dtarget=arm-linux-androideabi`.

If `ANDROID_NDK_HOME` and `ANDROID_HOME` are set, you can leave out the two `-D` options.

## iOS

You need macOS with Xcode and `zip`:

```sh
zig build fetch-ios-sdl   # once: downloads SDL3
zig build -Dtarget=aarch64-ios -Doptimize=fast
```

The iPhoneOS SDK is found with `xcrun`; pass `-Dios-sdk=<path>` if that fails.
