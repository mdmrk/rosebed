# Deliberate differences from b1.7.3

Everything not listed here must behave exactly like b1.7.3. Add an entry when you keep a
difference on purpose, and say why and where it lives.

## Platform (`src/app`, `replaced` in status.tsv)
- SDL3 stands for LWJGL's window, keyboard and mouse, and SDL_mixer for paulscode.
- The window is called "Rosebed" and its version, not "Minecraft".
- The game's folder is the program's own (or `$ROSEBED_DIR`), not `~/.minecraft`.
- The sounds come embedded or from `resources/` (`zig build fetch-assets`), not from minecraft.net.
- On the web and on phones `src/app/gles.zig` stands for the fixed functions of OpenGL 2.1, and there are touch controls
  (`src/app/touch.zig`). The game's folder is `/rosebed` in the browser's storage, or the app's own.
- A gamepad plays as the keyboard and the mouse (`src/app/gamepad.zig`); b1.7.3 has no gamepads. It draws its own cursor
  in the menus.
- The web is single player: a browser has no sockets or threads. There is no Quit button, and the loading screens do not
  move, because a page is drawn only between frames.

## Reference JVM
- The oracle runs OpenJDK 8. Where Java 6 (what players ran in 2011) would differ, for
  example in HashMap iteration order or Math intrinsics, rosebed follows Java 8.

## Accepted divergences
- Statistics (`src/mc/stats`).
  - `StatTypeDistance`/`StatTypeTime` always format with `.`; Java's `DecimalFormat` follows the
    machine's locale.
  - The stats file is read with `std.json`, not the bundled Argo parser: inputs that only one of
    the two accepts, or that repeat a key, can load differently. Argo overflows Java's stack with
    a file nested too deep: at about 1000 levels when the JVM has just started, more once it has
    compiled the parser. The port returns `error.StackOverflow` past 1000. When that ends the start
    of the game, the program ends; Java's window stays open with nothing behind it.
  - The names of the files fold case as `ConsoleCommandHandler` does (below).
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
- `new Random()` and `Math.random()`: Java mixes the clock in at each call; the port does it once, when
  the program starts (`java.Random.seedFromClock`), so that the tests stay repeatable.
- `NetworkManager` (NetworkManager): the argument of `disconnect.genericReason` is
  `Internal exception: ` plus the Zig error name, not the Java exception's `toString()`.
  `setTrafficClass(24)` is not set. The 30 s read timeout is checked by the writer thread.
  `NetworkMasterThread` has no counterpart: shutting the socket down ends both threads, which
  Java would stop after 5 s.
- `Packet51MapChunk` (packets-2): the server compresses with `java.Deflater`, which gives the bytes of
  the classic zlib, the one that Java brought in 2011. A Java that takes the zlib of its system gives
  others where that is zlib-ng, and then a small region that does not fit its buffer is cut off
  elsewhere. In what a client receives from a short stream, the bytes past the inflated data are
  zero; zlib may leave scratch data there.
- `PropertyManager` (server-1) writes the date comment of `server.properties` in UTC; Java uses
  the local time zone. A save that keeps failing returns `error.StackOverflow` after 64 retries
  where Java recurses until the stack overflows.
- `ConsoleCommandHandler` folds case for ASCII, Latin-1 and the few other characters that can
  spell a command. Java's `toLowerCase`/`equalsIgnoreCase` also fold the rest of Unicode, so a
  player name with, say, Greek capitals is not lowercased by `whitelist add`, and `kick` must
  match its case.
- `NetworkListenThread` (server-1) guards the pending connections with a mutex; Java shares the
  list between the accept thread and the tick unguarded.
- `MinecraftServer` (MinecraftServer): there is no window, so it always starts as with `nogui` (`init_gui` is for one). There is no
  JVM heap either: "NOT ENOUGH RAM" is only said if the platform sets `max_memory`. When the port cannot be opened, the
  reasons Java 8 gives on Linux read the same; any other shows its Zig name.
- `NetLoginHandler` (server-2): `ThreadLoginVerifier` is not ported (na). In online mode an
  application must install `NetLoginHandler.verify_login`, otherwise the login is refused with
  "Failed to verify username!". The address in log lines and in the IP ban check is always
  numeric, as for an accepted socket whose host name was never resolved.
- `GuiIngame` (GuiIngame): the memory lines of the debug screen read `GuiIngame.runtime`, which the
  platform fills in with the memory of the process; there is no JVM heap to ask.
- `NetClientHandler` (NetClientHandler): the session check of `joinserver.jsp` on minecraft.net is not made,
  so no session id leaves the game. `join_server` fails unless an application installs one, and the player reads
  what Java shows when it cannot find that host: "Internal client error: java.net.UnknownHostException: www.minecraft.net".
- `GuiConnecting` (client-8): the connecting thread does not change the screen itself; a failure is
  shown by the next `updateScreen` on the main thread. Refused connections, timeouts and unknown
  hosts read as in Java 8 on Linux; any other error shows its Zig name where Java shows the
  exception's `toString()`.
- `GuiSelectWorld` (client-9): the date of a save is formatted as Java does in the en_US locale
  (`M/d/yy h:mm a`) with the platform's current UTC offset, whatever the system locale is.
- `RenderEngine` (RenderEngine): the "missingtex" lettering is the pixels Java 8 drew with its
  default font on Linux, kept as a constant. `java.ImageIO` reads every kind of PNG,
  but not a JPEG, GIF or BMP under the name of a `.png`, which Java would draw: here it is a broken
  picture. So is a PNG over 16384 pixels a side, where Java may run out of memory.
