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
- Statistics (`src/mc/stats`).
  - `StatTypeDistance`/`StatTypeTime` always format with `.`; Java's `DecimalFormat` follows the
    machine's locale.
  - The stats file is read with `std.json`, not the bundled Argo parser: inputs that only one of
    the two accepts, or that repeat a key, can load differently.
  - The entries of the stats file are written in `statId` hash order. Java hashes stats by
    identity, so its order changes from run to run.
- NBT (`src/mc/nbt`).
  - `NBTTagCompound` iterates in Java 8's `HashMap` order, including the `treeifyBin` resizes,
    but not a treeified bin (a 9th colliding key at 64 slots, where Java moves the red-black root
    to the front). Game NBT keys never collide that much.
  - A wrong tag type in a getter (`ClassCastException`) panics instead of throwing.
  - `NBTTagByteArray` borrows the array it is given, as Java shares it, and only frees the arrays
    it read itself. `NBTTagString` copies its string.
- `DataWatcher` (`src/mc/util/DataWatcher.zig`). None of these can be reached from b1.7.3 game
  code, which only watches ids 0 and 16–18 holding Byte, String and Integer:
  - `values()` order follows Java 8's `HashMap`, including the `treeifyBin` resizes, but not a
    treeified bin (a 9th id in one bucket of a 64-slot table). There Java moves the
    red-black root to the front of the bin.
  - `updateObject` with an `ItemStack`: Java compares identity (no `equals`), so passing the
    same instance again is a no-op. Values have no identity, so every stack counts as changed.
  - `getChangedObjects` returns copies. Java returns the live objects, and the network thread
    can see later updates if it writes the packet after them.
  - `writeWatchableObject` writes `itemID` where Java writes `getItem().shiftedIndex`. They
    are equal for registered items, and Java throws for unregistered ones. Revisit once
    `Item` is ported.

- StringTranslate / ChatAllowedCharacters (base-3): the language tables are built at compile time from the embedded resources (`java.Properties.parse` rejects escapes and continuation lines, which the files do not use); `java.Format` only knows `%s`, `%d`, `%%`, `%n` and `%N$`. `CompressedStreamTools.func_1138_a` parses the gzip header like `GZIPInputStream` and, like Java, never reads the trailer. Strings are UTF-8 slices except `allowedCharacters` (UTF-16 code units).

- Region files (regionfile): the layout is Java's, but `std.compress.flate` does not compress to
  the same bytes as Java's `Deflater`, so a chunk's stored length (and, at a 4096-byte boundary,
  its sector count) can differ. `RegionFileCache` holds its files strongly; Java's soft
  references may drop one under memory pressure.
- `TileEntityDispenser.dispenserRandom` (blocks-9): Java's `new Random()` is seeded from the clock;
  the port starts it at seed 0, so every dispenser draws the same sequence.
- `Math.random()`: Java seeds the generator from the clock on first use; `java.Math.random_source`
  is seeded by whoever runs the game (the parity tests seed both sides).
- `NetworkManager` (NetworkManager): the argument of `disconnect.genericReason` is
  `Internal exception: ` plus the Zig error name, not the Java exception's `toString()`.
  `setTrafficClass(24)` is not set. The 30 s read timeout is checked by the writer thread.
  `NetworkMasterThread` has no counterpart: shutting the socket down ends both threads, which
  Java would stop after 5 s.
- `Packet15Place` (packets-0) holds a copy of the `ItemStack`. Java holds the player's instance, so
  a change made before the writer thread serialises the packet can reach the wire there.
- `Packet51MapChunk` (packets-2): the server compresses with `std.compress.flate`, whose bytes (and
  so `chunkSize`) differ from Java's `Deflater`. When a small region does not fit its buffer, both
  cut the stream off, but not necessarily after the same bytes of the region. In what a client
  receives from a short stream, the bytes past the inflated data are zero; zlib may leave scratch
  data there.
- `Packet24MobSpawn` (packets-1) serialises the mob's `DataWatcher` in the constructor. Java keeps
  the live watcher, so a change made before the writer thread serialises the packet can reach
  the wire there.
- `PropertyManager` (server-1) writes the date comment of `server.properties` in UTC; Java uses
  the local time zone. A save that keeps failing returns `error.StackOverflow` after 64 retries
  where Java recurses until the stack overflows.
- `ConsoleCommandHandler` folds case for ASCII, Latin-1 and the few other characters that can
  spell a command. Java's `toLowerCase`/`equalsIgnoreCase` also fold the rest of Unicode, so a
  player name with, say, Greek capitals is not lowercased by `whitelist add`, and `kick` must
  match its case.
- `NetworkListenThread` (server-1) guards the pending connections with a mutex; Java shares the
  list between the accept thread and the tick unguarded.
- `NetLoginHandler` (server-2): `ThreadLoginVerifier` is not ported (na). In online mode an
  application must install `NetLoginHandler.verify_login`, otherwise the login is refused with
  "Failed to verify username!". The address in log lines and in the IP ban check is always
  numeric, as for an accepted socket whose host name was never resolved.
- `GuiIngame` (GuiIngame): the memory lines of the debug screen read `GuiIngame.runtime`, which the
  platform fills in; there is no JVM heap to ask.
- `NetClientHandler` (NetClientHandler): the session check of `joinserver.jsp` on minecraft.net is not made,
  so no session id leaves the game. `join_server` fails unless an application installs one, which shows
  "Internal client error".
- `GuiConnecting` (client-8): the connecting thread does not change the screen itself; a failure is
  shown by the next `updateScreen` on the main thread. Refused connections, timeouts and unknown
  hosts read as in Java 8 on Linux; any other error shows its Zig name where Java shows the
  exception's `toString()`.
- `GuiSelectWorld` (client-9): the date of a save is formatted as Java does in the en_US locale
  (`M/d/yy h:mm a`) with the platform's current UTC offset, whatever the system locale is.
- `RenderEngine` (RenderEngine): the "missingtex" lettering is the pixels Java 8 drew with its
  default font on Linux, kept as a constant. `java.ImageIO` reads non-interlaced PNGs with 8-bit
  RGB or RGBA or a palette; any other image in a texture pack shows as missing, where Java
  would draw it.
