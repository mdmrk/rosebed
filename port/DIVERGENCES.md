# Deliberate differences from b1.7.3

Everything not listed here must behave exactly like b1.7.3. Add an entry when you keep a
difference on purpose, and say why and where it lives.

## Rosebed extras (opt-in or outside the original's behaviour)
- Chat and commands in single player (`/help`, `/give`, `/tp`, `/time`, `/weather`, `/fill`, `/freecam`, …): `src/game/commands.zig`
- Chat input editing (history, ctrl+backspace, paste) and a scrollable chat log
- Fullscreen option in Video Settings
- Optional mipmaps and anisotropic filtering (off by default)
- Touch controls (Android/iOS), gamepad support
- Platform layer: SDL3 windowing/input, modern GL renderer, audio mixer (`replaced` in status.tsv)

## Reference JVM
- The oracle runs OpenJDK 8. Where Java 6 (what players ran in 2011) would differ, for
  example in HashMap iteration order or Math intrinsics, rosebed follows Java 8.

## Accepted divergences
None yet.
