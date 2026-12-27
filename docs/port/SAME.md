# Same behaviour as b1.7.3: state and next steps
Goal (the owner's): be sure the game behaves exactly like the original, and tidy up on the way.
The game as it was: no fixes, no conveniences. `tools/same-loop.sh` works through this note.

## How to work
```sh
zig build play -Doptimize=safe                  # play, play-game and play-server (about a minute)
../oracle/game.sh server-1 items-3              # record sessions in the real game (kinds: session.py, server_session.py)
../oracle/compare-game.sh server-1 items-3      # play them here; the first frame that differs
../oracle/diff-game.sh server-1 45              # that frame in full, both sides
../oracle/cover.py                              # how much of the original's branches is compared
../oracle/cover.py --next 10                    # the classes with most gaps
../oracle/cover.py BlockLever                   # the gaps of a class: method, outcome, side, line of the Java
../oracle/cover-fixtures.sh Block Item.server   # measures fixture generators again after changing them
```
- Once out of a difference, read both sources: the Java is in `../build-artifacts`, never copied here.
- First ask whether the harness differs (its `Fakes`/`Serve` against `test/play`), then the port.
- Keep commands under a minute or two: a few sessions at a time (6 run in parallel).
- No fixture is edited to pass. Nothing decompiled goes into this repo. `build-artifacts` is not touched.
- After a fix run again the sessions of other kinds, then the four checks of `CLAUDE.md`.

## The loop: paused on 2026-12-27, by the owner
The game plays well, so the owner left the rest for later. At that point: no open difference, 523 gaps (2.1%).
To resume, from the folder above this repo, with clean trees here and in `../oracle`:
```sh
./rosebed-auto.sh start "2027-01-10 08:00"      # the loop and the fuzzer; the time is when the fuzzer stops
./rosebed-auto.sh status
./rosebed-auto.sh stop
```
- `tools/same-loop.sh [--max N] [--model M]`: one fresh Claude session per open item below, then the four checks and
  a commit here and in `../oracle`. It never pushes. A second session reviews new lines of `cover-except.tsv`. Work that fails goes to `git stash` in
  both repos, and two failures in a row stop it. Logs: `docs/port/logs/same-*.log`.
- `tools/same-forever.sh` runs it again after each usage limit. It has no end time.
- `../oracle/fuzz.py` is the fuzzer; it works in `../fuzz` (its clones, corpus and state), so start it by the script.
- `../oracle/out` (recorded sessions, coverage, findings) and `../fuzz` are in no git: deleting them loses hours of
  recordings, and the fuzzer's sessions exist nowhere else.

## Coverage: when this is finished
The measure is taken in the **original** game: each entry of a method, each side of an `if`, each case of a
`switch` and each `catch` must be reached by a session or scene that comes out the same in rosebed, or by a
recorded fixture. `game.sh` and `play.sh` note it as they record (`*.cov`); a session that differs, or was not
compared since it was recorded, does not count. **Say `SAME: FINISHED` only if `../oracle/cover.py --check`
exits 0**; the script then plays everything again and has the last word.
- Reach a gap with the whole game first: a new kind or command in `session.py`, `server_session.py` or
  `Play.java`. Use a fixture for what a game cannot bring about in a few minutes. Extend the generators there are.
- A fixture must record what the branch changes (result, fields, packets, draws). Running the code and
  recording nothing about it is cheating. Its parity test must read the new records.
- On the way try the values around each comparison: both sides and equal, negatives, 0, overflow, NaN.
- What is really impossible goes in `../oracle/cover-except.tsv`: id, outcome, reason. Another session reviews it.
  Rare or laborious is not impossible.
- New sessions get new names. Keep the ones there are: deleting or recording fewer loses coverage.
- First measure, 2026-12-26: 25321 outcomes; 60.8% by whole games, 25.9% only by fixtures, 3360 gaps (13.3%).
  Later that day, with the fuzzer's sessions and multi-1 to 18: 79.6%, 12.5%, 1999 gaps (7.9%).
- Fixtures that use the clock or an unseeded random (Timer, Particles, WorldClient, PistonBlockTextures) do not
  come out the same twice and do not count. Do not record them again: add a repeatable generator beside them.
- One class, or a few small ones of a kind, per session of Claude. Note here what was learnt, not each branch.

## Done (2026-12-25)
- Scenes (`play.sh`): 110 of 110 the same, before the player was split into `trace.zig`.
- Client in single player: 49 sessions the same in all they draw, sound, do and save: menus, walk,
  survive, build, screens, nether, mobs (1-3), items, use, stats (1-8), sleep (1-4; 1 repeated since).
- Found with them or by reading: maps never saw water as liquid; a texture pack without a second line drew one;
  `Math.random` and the randoms of dispensers, chests, furnaces and items always started at seed 0;
  the memory lines of F3 were empty.
- Server (2026-12-26): server-1 to 12 the same (3, 6, 9 and 12 with the Nether): packets, log lines, worlds, saves.
  Found with them:
  - `handlePlace` must leave a **new** stack in the slot: its identity is what sends packet 5. Do not free the old
    one there: a reused address would hide the change.
  - A fishing rod in a server inventory panicked. The manifest pairs the server's `Item.func_28019_b` with the
    client's `shouldRotateAroundWhenRendering` only because both bodies are `false`: they are two methods.
    Other such pairs of constant bodies could hide the same mistake.
  - Packet 24 keeps the live `DataWatcher` (`DataWatcher.Live`): a sheep is coloured after it is made.
    Packet 40 still holds a copy (`DIVERGENCES.md`); no session has shown a difference.
  - Packet 131 had item id 0 instead of 358, and the client compared with 0 too. The server half is proved by
    server-4, the client half by multi-4.
  - A click on a slot the window lacks panicked the server; Java kicks the player.
- Multiplayer client (2026-12-26): multi-1 to 18 the same, in what they draw, sound, do and send. `multi-<n>` joins
  the whole client to what `server-<(n-1)%12+1>` sent its first player (`out/game/<session>.wire`: tick, length,
  bytes); `game.sh` records the server first if its `.wire` is missing. The server is deaf: it repeats its
  recording whatever the client sends. Script commands: `wire`, `net` (the connecting thread runs), `quiet`, `hangup`.
  Found with them:
  - Packet 15 is written after the block is placed, with the stack as it is by then (one fewer): it needs the
    player's own stack (`Packet15Place.held`), not a copy. The client never frees a player's stack, so it is safe.
  - The connecting screen draws no text for a null line; a port out of range shows Java's message.
  - Read, not played (the fake has its own order): for an unknown host **and** a port out of range Java says
    "Unknown host", because it looks the host up first; `NetClientHandler.init` checks the port first.
- `fuzz-124` (2026-12-26) was the harness, not the port. `WorldRenderer.updateRenderer` passes the new tile entities
  of a chunk through a `HashSet`, and `TileEntity` has no `hashCode`: the two halves of a moving piston are drawn in
  an order that changes with each run of Java. `Boot` now makes it a `LinkedHashSet` there (the order found, which
  is what rosebed does). `diff-game.sh` ran Java without the coverage agent, which changes the identity hashes,
  so its dump showed no difference; it now runs as `game.sh` does. When the dump and the recording disagree,
  suspect such an order. Sessions recorded before this may still hold the other order until recorded again.
  The fuzzer has played it again and closed it.
- `World` (2026-12-26): from 175 gaps to 1 (see item 2). No difference in the port was found. What there is now:
  - The fixture generator `WorldEdges`, one for each side. The server's is checked over the port **built for the
    server**: `test/parity/server.zig`, a second test program of `zig build parity`. Before, no parity test ran that
    build. Add there what the server does apart; the harness in `WorldEdges.zig` works for both sides.
  - Sessions `hell-<n>` (saved and loaded again in the Nether) and `server-sleep-<n>` (a player alone goes to bed
    until a monster finds the bed). The server counts the sleep by the packets of the client: without one each
    tick nobody ever falls fully asleep. Near the spawn a player who is not an operator cannot even use a bed.
  - The first lines of `cover-except.tsv`: 16 outcomes of `World`. **A second session has yet to review them.**
- "Load it again" at the end of our client sessions did nothing: the list of worlds centres a single world, and asks
  once a frame if the button is down, so the click fell above it and between two frames. `session.py` now does it
  right (`pick`). All our client sessions in single player are recorded again with it, and the same.
- `Minecraft` (2026-12-26): from 126 gaps to 1 (see item 2). New sessions, all the same, where each number is a case
  of its own and not a seed: `start-1` to `22` (how the program starts: options, folder of the game, applet, full
  screen, what fails on the way) and `edge-1` to `16` (what a player rarely meets: a lost save lock, memory that
  runs out, GL errors, a hand-made server). Found with them, all in what happens when something fails:
  - A chunk that cannot be saved because another game took the world was logged and forgotten. Java stops at it:
    `MinecraftException` is not an `IOException`. The same in the server's chunk provider, there only from reading.
  - A `session.lock` that cannot be written crashes the game; rosebed showed the screen of the conflict.
  - Memory that runs out a second time, a game without a canvas, and F3+S without the thread of the resources
    panicked. Full screen or controllers that fail were ignored, and GL errors were printed without their text.
  - The script commands for this: `boot <option>` (before the first frame), `fail memory|save|panel` (the next
    screen throws), `file` (writes bytes in the folder of the game), `glerror`, `nofullscreen`, `interrupt`, `print`
    (what the game prints is compared from there on). A word of a script has no spaces, and a line at most five.
  - `hear` gives the client the bytes of a server. `login`, `land` and `packet` in `session.py` make a small one by
    hand: **the cheap way to the gaps of `NetClientHandler`**, with no server to record.
  - 26 outcomes of `Minecraft` went to `cover-except.tsv`. **A second session has yet to review them** too.
- `ChunkProviderSky` and `ChunkProvider` (2026-12-26): from 150 gaps to 0. No difference in the port was found. No game
  makes either provider, so they are fixtures: whole chunks of the Sky (terrain, caves, light, heights), its
  decoration over odd columns (empty, full to the top, ice, a flower), and a `ChunkProvider` without a generator.
  - Both generators now have a twin in `fixtures/server`, checked by `server.zig` with the same harness (`check`).
    The bodies of the two sides differ only in names, but `cover.py` counts each side when it cannot pair them:
    a class with nearly all its gaps in `s` needs just this twin.
  - In a harness, ask a `Material` with `oop.virtual`: called directly, a flower is solid.
  - Five lines went to `cover-except.tsv`. **A second session has yet to review them** too.
- `RenderBlocks` (2026-12-26): from 47 gaps to 0. No difference in the port was found. 36 are reached by the fixture,
  which now ends with 600 more faces, with bounds that leave the block, and 1800 records `direct`: the public methods
  that draw a block (colour, cactus, smooth light, door, lever, wire) called on their own, with bounds, light and
  settings that `renderBlockByRenderType` never gives them. The records there were did not change: new ones go at the
  end, with a `Random` of their own. A wrong comparison put in the door on purpose was noticed by them.
  - 11 lines went to `cover-except.tsv` (the bed's bounds, constant locals). **A second session has yet to review them** too.
- `StatsSyncher` and `StatFileWriter` (2026-12-26): from 56 gaps to 0. New sessions `statfile-1` to `17`, all the same, where
  each number is a case: the files of the statistics under their old names, broken, badly signed, with folders in their
  place, or with a thread that takes its time. Found with them:
  - "16 achievements", which Java prints when it starts, was a debug line that no release build prints.
  - From reading, fixed before it was played: a name such as `Émile` kept its capital in the names of the files. `toLowerCase`
    moved from `ConsoleCommandHandler` to `java.string` for it.
  - From reading too: a file nested too deep overflows Java's stack. That ends the thread that reads the file of the server, or
    the game while it starts, with no crash screen (`statfile-16`, `17`). Here it is an error past 1000 levels (`DIVERGENCES.md`).
  - The harness runs the threads of the statistics itself now, at once as Java's side does (`StatsSyncher.launch`), so their
    waits of 100 ms count in the clock of both. Script commands: `hold 1` keeps those threads waiting, `hold 0` lets them run; at the
    start, `boot hold`, and `boot print` to compare what the game prints from its first line.
  - The stack traces of Java are not compared: what stands for them in the port logs with the scope `.stack_trace`
    (only `StatsSyncher` so far; do the same where a session with `print` meets another).
  - The fixture `StatsSyncher` has the order in which `.dat`, `.old` and `.tmp` are read, for when one goes between two looks.
  - 12 lines went to `cover-except.tsv`. **A second session has yet to review them** too.
- `MinecraftServer` (2026-12-26): from 41 gaps to 0. New sessions `server-start-1` to `28`, all the same, where each number is a
  case: how the server starts (by `main`, with a window, an old world, no memory, a clock that jumps), what stops it from
  starting (the port, the address, the lock of the world) and when it is closed. Found with them:
  - A second server started on the port of the first: the `reuse_address` of `std.Io` also sets `SO_REUSEPORT`. On Linux
    `NetworkListenThread.listen` now asks the system itself. Other systems still do it the old way (not tried).
  - `server-ip` only took addresses: `localhost` ended the server. And a port that is taken gave the name of the Zig error.
  - A server that could not start still reads its console. There `list`, `say` and even `stop` panicked, for lack of a
    manager; in Java they are a `NullPointerException`: the first is logged, the second ends the process.
  - With the lock of the world not written, stopping failed; Java passes over worlds that are null (`world_slots`).
  - The server prints its recipes before its achievements, the client the other way round.
  - What Java prints with `System.out` can log with the scope `.stdout`: the server's sessions only compare it so, after `boot print`
    (`CraftingManager`, `AchievementList` and `SaveConverterMcRegion` do; the others in `src/mc` still use the plain log).
  - The player runs the real `run` and `main` now, through `MinecraftServer.start`, `exit` and `init_gui`. Script lines, before
    `start`: `boot main|window|memory|clock|bind|busy|halt|print|file`; after it: `skip <ms>` (the clock is set), `interrupt`, `close`
    (the window). A server that cannot tick writes `idle <n>` every 10 ms, and takes commands there.
  - `worlds.py` has the worlds written by hand, for both session scripts.
  - Five lines went to `cover-except.tsv`. **A second session has yet to review them** too.
- `RenderGlobal` (2026-12-26): from 38 gaps to 0. No difference in the port was found. New sessions `video-1` to `4`, all the
  same, where each number is a case: the settings of the picture changed before there is a world and inside one (red and
  blue, advanced OpenGL, distance), and a small server that puts the player exactly at x or z 0, where the pieces share an origin.
  - `options(...)` and `in_world(...)` in `video` of `session.py` press the buttons of the video settings by number: reuse them
    for other settings. `packet(13, …)` after `login` is the way to an exact position: `tp` always adds 0.5.
  - The client's chunk provider says that every chunk exists, so an entity in a missing chunk is a fixture. So are the sides of
    `drawBlockBreaking` with a stack (nothing depends on them) and a particle with no viewer. They are the last records of each round.
  - 26 lines went to `cover-except.tsv`: 17 are a branch behind a local that is always false. **A second session has yet to
    review them** too.
  - `zig build parity` ends its output with "failed command" even when all is well, because the tests write to stderr. Ask it
    with `--summary all`, or look at its exit code.
- `Entity` (2026-12-26): from 34 gaps to 0, all by the fixture `EntityBase`. No difference in the port was found. It has new
  records at the end (`edges`): moves by exact values (0, -0, the height of a step and the numbers next to it, 0.05, NaN) of a
  probe that stops where it touches (`field_9293_aM` false), a rider that a hit throws off, places past the range of an int.
  - It has a twin in `fixtures/server` now, checked by `server.zig`: 23 of the gaps were only `moveEntity` on the server.
    Importing a harness there runs the client's own test over the server's build too, so what depends on the side must ask
    which side **recorded** the records (an argument of `check`), not `mc.side`.
  - For item 7: a probe that stops where it touches never climbs a step. What the second pass of `moveEntity` does with it is
    always undone, so two changes there (its conditions on the height) go unnoticed, rightly. One in the first pass is noticed.
  - Two lines went to `cover-except.tsv` (`setPositionAndRotation` compares a number less itself with 180). **A second session
    has yet to review them** too.
- `BlockPistonBase` (2026-12-26): from 26 gaps to 0, and with it `BlockPistonMoving`, `BlockPistonExtension` and
  `TileEntityPiston`. No difference in the port was found. New sessions `piston-1` to `6`, all the same: 1, alone on a flat
  world (current from every place, every block pushed and pulled, 11 to 13 of them, pistons that push pistons, the floor and
  the roof of the world); 2, on a small server that says what moves; from 3 on the number is a seed, with random contraptions.
  - `old_world` in `worlds.py` takes `tiles` now: tile entities with any tags, in any block. A chunk 15 away is not loaded
    until something is `put` in it: the way to meet a tile entity before its first tick.
  - Packet 54 makes a client's piston move without asking whether it can: the way to what the server never says.
  - `BlockPistonMoving` keeps the bounds of the last block it carried, so a click on one without a tile entity only hits
    if no piston has moved before.
  - After `login()` the player comes to rest with the feet at 63, not 64 (both games): count the `y` of `aim` from there.
  - The records `pistonElsewhere` and `movingEntity` at the end of the client's `WorldEdges` are for what no game does.
  - Four lines went to `cover-except.tsv`. **A second session has yet to review them** too.
- `server-f221` (2026-12-26) was the harness, not the port. A small region that does not compress is cut off by the server
  (packet 51 has room for its plain size only). Java's `Inflater` gives what there is of such a stream, but
  `test/play/server.zig` read it with `std.compress.flate`, which fails. It uses `java.Inflater` now, as the port's client does.
  - Where the stream is cut hangs on the compressor: see `server-f232` below.
  - A panic loses what the trace had not yet written out, so the frame that `compare-game.sh` names is **before** the real
    one. `diff-game.sh` then shows no difference in that frame: read the panic in `out/game/<session>.zig.err` instead.
- `NetClientHandler` (2026-12-26): from 25 gaps to 0. New sessions `packets-1` to `27`, all the same, where each number is a
  case: 1, what a server seldom says and breaks nothing (another player who sleeps, swings, collects and dresses, entities
  that are not there, windows of no known type); 2, a login after a goodbye in the same tick, which gives a world that hears
  nothing more; 3 to 8, a server that checks the names; 9 to 27, packets that Java stops at, with its crash screen (25
  is the exception: it is what still works after a goodbye). All these were found by reading, and fixed before they were played:
  - A packet that Java cannot take panicked here: one that needs the player before the login or after a goodbye, a slot
    that the window lacks, a piece of armour past the fourth. Now it is an error, so the crash is the game's own. The
    table of handlers in `netHandler` says what each packet needs (`Needs`): give a new one its own.
  - The reason of a lost connection was cut at 128 bytes. A failed check of the names shows Java's text now.
  - "Unknown itemid" was a debug line; it logs with the scope `.stdout`.
  - Script command `check <answer>`: what minecraft.net says of the names from then on (`nobody`: no such host, which is also
    what it is without the command; `nothing`: an empty page; + is a space). Java's side never goes out to the network.
  - Not played: ids of items or blocks that do not exist (they break where they are drawn, not in the handler), and
    lists with a negative length.
  - One line went to `cover-except.tsv`. **A second session has yet to review it** too.
- `BlockBed` and `EntityPlayer` (2026-12-26): from 48 gaps to 0. No difference in the port was found, and nothing in `src` changed.
  New sessions, all the same, where each number is a case: `server-bed-1` (two players, beds of each direction, taken, too far,
  by day, half a bed, beds that explode in the Nether, a server without monsters, where players heal); `bed-1` (several beds, and
  tools that break at a blow), `bed-2` (beds in the Nether), `bed-3` (a small server: a long sleep, riding a sheep, a thousand blocks
  by cart), `bed-4` and `5` (a player saved with half a place to come back to).
  - In single player no screen opens for one who sleeps: he can still click, so another bed is clicked from the first.
  - A bed that explodes looks for its other half on the wrong side, past the pillow: only a second bed there is taken away too.
  - A portal needs its frame: `put` of the block 90 alone vanishes, so the old line for the Nether in `server_session.py` brings nobody
    there: `server-3`, `6`, `9` and `12` have a Nether, but no player ever gets to it. `server-bed-1` has the way: a frame, fire, and a packet `b10` each tick,
    because the server counts the time in the portal by them. On the client clear the ground first, and look for `dim -1` in the trace.
  - `old_world` in `worlds.py` takes `player` now: tags of a saved player. The way to what `readEntityFromNBT` seldom reads.
  - Ten lines went to `cover-except.tsv`. **A second session has yet to review them** too.
- `WorldClient` (2026-12-26): from 23 gaps to 0, all by the new fixture `WorldClientEdges`. No difference in the port was found, and
  nothing in `src` changed. Nothing went to `cover-except.tsv`: no game calls its `updateWeather`, `TickUpdates` or
  `updateBlocksAndPlayCaveSounds` (only `World.tick` does, and `WorldClient` has its own), so the fixture calls them directly.
  - The old fixture `WorldClient` does not repeat because eight entities or more in one bucket of a `HashSet` become a tree, which
    Java orders by `identityHashCode`: a generator with sets of entities needs ids that do not collide. Both are checked by `check`
    in `WorldClient.zig`, and share `WorldClient.start` in Java.
  - An entity that waits for its chunk with the id of a loaded one holds up all those behind it for ever (`equals` goes by the id).
    The first version of the records only had that case, and did not notice 11 tries a tick instead of 10. With `waiting` they do:
    try a wrong number like this before believing a new fixture.
- `ChunkLoader` (2026-12-26): from 21 gaps to 0. New sessions `chunks-1` and `server-start-29`, both the same: an old world whose
  chunks are broken, each in its way (`broken` in `worlds.py`): no `Level`, no `Blocks`, tags of another type, one that says it is
  another chunk, entities and tile entities that nobody knows or that cannot be made, a tile entity in the air or outside its chunk.
  - Found with them, all in what is printed: "Wrong location!" lacked the class of the entity (Java's `toString`). And what `System.out`
    says of chunks, entities and tile entities went where no session compares it, while the stack traces of the chunk providers
    counted as lines of the server's log. They have the scopes `.stdout` and `.stack_trace` now.
  - `old_world` takes `change` now: a function that gets the tags of each chunk and gives those of its file.
  - The fixture `ChunkLoader` has new records at the end: no file, a `tmp_chunk.dat` that cannot be written, the empty methods.
  - Not played: a chunk without `Data`, `SkyLight` or `BlockLight`. From reading, Java gets an empty array and throws when the light
    is asked for; rosebed would panic. Nor an entity without `Pos`, `Motion` or `Rotation`: Java throws in `readFromNBT`, so the
    chunk is made anew; `doubleAt` in `Entity.zig` would probably panic.
  - Six lines went to `cover-except.tsv`. **A second session has yet to review them** too.
- `Container` (2026-12-26): from 20 gaps to 0, and with it its four subclasses and `CraftingManager`. No difference in the port was
  found, and nothing in `src` changed. New sessions `craft-1` and `2`, both the same, where each number is a case: 1, crafting with
  the hand full of the same item, of another kind of it, or of what does not pile up, in the inventory and at a bench; 2, a small
  server that gives stacks of 0, -1, -128, 65 or 127, in the hand, in a slot and in the place of the helmet.
  - Packet 103 is the way to a stack that no game makes: window 0 for a slot, window -1 and slot -1 for the hand (`case` in `craft`).
  - A wrong comparison put in on purpose (`n >= 0` in `func_27280_a`) was noticed by `craft-2`.
  - 23 lines went to `cover-except.tsv`: slots that are null, `get` past the last slot, and the same `stackSize == 0` in the
    `decrStackSize` of seven inventories. **A second session has yet to review them** too.
- `MapStorage` (2026-12-26): from 20 gaps to 0, and with it `MapData`; `ItemMap` from 13 to 6. New sessions `maps-1` and `2`, and
  `server-start-30` and `31`, all the same: an old world with 20 files of maps, most of them broken (`broken_maps` in `worlds.py`: garbage,
  cut short, a folder, tags of another type, other sizes), each held in turn, saved and, on the client, loaded again. In `maps-2` and
  `server-start-31` a folder stands in the place of `idcounts.dat`. Found by reading, and fixed before it was played:
  - A tag of another type in the file of a map would have panicked; Java prints the exception and keeps the map with what it had read until
    then. `MapData.readFromNBT` and `MapStorage` ask `ChunkLoader.checkType` first now. **Any other reader of a file whose Java
    catches the exception has the same hole** where it uses the getters of `NBTTagCompound` alone (they panic).
  - The exceptions of `MapStorage` log with the scope `.stack_trace`.
  - A last number lower than the maps there are gives a new map the name of an old one: the way to `setData` over another.
  - The fixture `MapStorage` has new records at the end (no handler, one without files, a class that cannot be made), and a twin in
    `fixtures/server`. A generator there named as a class of the game hides it from the others: `WorldEdges` imports its own by name.
  - Not played: a map of 128 by 128 whose `colors` are missing or too short. Both should break when it is drawn or updated.
  - Three lines went to `cover-except.tsv`. **A second session has yet to review them** too.
- `MCHashEntry` and `PlayerHashEntry` (2026-12-26): from 38 gaps to 0, by new records at the end of the fixtures `MCHash` and
  `PlayerHash.server`: two entries on their own, with every pair of keys. No game calls these methods. Found by reading:
  - `equals` compared the values by identity, where Java asks their own `equals` (two path points in the same place are equal).
    And `toString` was `blocked`. Both take the class of the values as an argument now (`V`), since a table keeps them opaque.
    Put back on purpose, the comparison by identity was noticed on both sides.
  - Two lines went to `cover-except.tsv` (a boxed number that is null). **A second session has yet to review them** too.
  - Left of `MCHash` and `PlayerHash`, one each: a table that already has 2^30 places. It is not proved impossible: a fixture
    could only set such an array by reflection, and it takes 4 GB in Java and 8 GB here.
- `PlayerNBTManager` (2026-12-26): from 19 gaps to 0. Nothing went to `cover-except.tsv`. No session had had a player with a saved
  file join before. New sessions `server-start-32` to `40`, all the same, where each number is a case: 32, 49 players whose files are
  sound or broken (`broken_players` in `worlds.py`), and one who comes back; 33, none of them can be written; 34 to 37, a `level.dat`
  that is broken, or a folder in its place or in that of the old or the new one; 38 to 40, a `session.lock` that changes or breaks while people play.
  Found with them:
  - A player's file with a tag missing or of another type, or with an item id that does not fit the table, **ended the server**. Java
    turns the player away with "Internal server error". `EntityPlayer.checkTags` now asks first, all at once.
  - What it does not do as Java: with `Sleeping` 1 and a `SpawnX` of another type, Java wakes the player before it fails, which could
    free a bed marked as taken where he lay. Read, not played.
  - After a login that fails, the packets that came with it are not read any more (`login_error` in `NetLoginHandler`). From reading.
  - The exceptions of `SaveFormatOld` counted as lines of the server's log. They have the scope `.stack_trace` now.
  - The command `file <path> <hex>` works in the middle of a server session now, not only after `boot`. Without bytes, the file is empty.
  - The last six gaps are new records at the end of the fixture `PlayerNBTManager.server`: the loaders (`SaveOldDir` has its own), a
    world saved without its players, and a lock on a full disk (`session.lock` as a link to `/dev/full`: the way to a write that fails).
  - Not played: a player's file with a place that is NaN or very far.
- `EntityFish`, `EntityMinecart` and `EntityBoat` (2026-12-26): from 51 gaps to 0. No difference in the port was found, and nothing in `src`
  changed. A new session, `vehicles-1`, the same: a small server that turns hooks right round (pitch -128 and 127, which no hook
  reaches by itself), has a piston push a boat down onto a stone, and puts a pig in a boat that the player clicks.
  - Wrong comparisons put in on purpose were noticed: two in the hook (session and fixtures) and one in the boat on the ground (session).
  - A piston only pushes what its head overlaps **at the end** of its way, by 0.56: the boat had to hang between 0.4 and 0.56 over the stone.
  - The fixture `EntityFish` has a twin in `fixtures/server`, checked by `server.zig`. It has the records `motion` and `turned`, since the
    server's hook has no `setVelocity` nor `setPositionAndRotation2`. `EntityTracker` there names the game's hook in full now.
  - Most gaps of the boat and the minecart were the server's copy of what only a client does, behind `singleplayerWorld` or a counter that
    nothing sets there. Other entities may have the same: look for who writes the field before making a fixture.
  - 31 lines went to `cover-except.tsv`. **A second session has yet to review them** too. A line there has no side: those that say "only the
    server's" would also hide a client's gap of the same number, if the session that reaches it were lost.
- `SoundManager` (2026-12-27): from 16 gaps to 0. Nothing went to `cover-except.tsv`. No session had started with a volume at 0 before. New
  sessions `sound-1` to `8`, all the same, where each number is a case: silent from the start to the end, turned up in the menu or in a
  world, one volume only, volumes that no slider gives (NaN, below 0), and a sound system that cannot be made (6 and 7).
  Found by reading, and fixed before they were played:
  - Without a sound system the game panicked on leaving, and when a slider of the volumes was pressed. In Java it leaves, or shows
    its crash screen. `onSoundOptionsChanged` and `closeMinecraft` give an error now, and with them `GuiButton.mousePressed`.
  - "error linking with the LibraryJavaSound plug-in" goes to `System.err` in Java: it has the scope `.stack_trace` now.
  - `src/app/client.zig`: on a computer without a sound device, `Sound.create` failed, so both volumes were saved as 0. From what is
    known of paulscode, it goes on in silence there, so the program now uses `SoundSystem.silent`. Built, but not tried without a device.
  - Script line `boot badsound`: the sound system cannot be made. `slide` in `sound` of `session.py` presses and drags a slider of the
    first row of the options to an exact place (`button` only presses the middle).
  - The fixture `SoundManager` has two new records at the end: no options at all, which no game does.
- `Tessellator` (2026-12-27): from 15 gaps to 0. No difference in what it draws was found. New records at the end of its fixture: calls out
  of order (`draw` and `startDrawing` that throw, also after a flush by itself, and `setNormal` outside a drawing).
  - "But.." went straight to stderr; it has the scope `.stdout` now, so a session with `print` would compare it. Nothing in the
    sessions prints it. `std.debug.print` still stands for `System.out` or a stack trace in `EntityMinecart`, `Item`, `MetadataChunkBlock`, `PlayerInstance`, `RegionFile` and `World`:
    give each its scope when its turn comes.
  - An exception that Java never catches is a panic here. `expectSaid` in `test/parity/Tessellator.zig` makes the call in a process of its own
    and looks for the text of the panic (only on Linux): reuse it for other gaps of this kind. Two wrong conditions put in on purpose were noticed.
  - 12 lines went to `cover-except.tsv`: vertex buffers and quads left whole, behind two private statics that nothing sets, and a big
    endian machine. **A second session has yet to review them** too.
- `ServerConfigurationManager` (2026-12-27): from 13 gaps to 0. No difference in the port was found, and nothing in `src` changed.
  Nothing went to `cover-except.tsv`. New sessions, both the same: `server-trip-1`, a player who goes to the Nether and back, who dies on
  the way there, on the way back and in the Nether, and who comes back to life by a bed, by one that is gone and by one with no room
  beside it (each direction); `server-start-41`, a folder in the place of each of the four lists (banned, addresses, operators, white list).
  - No session had come back from the Nether on a server before. `trip` in `server_session.py` does it: clear the ground, 25 packets `b10`
    out of the portal (until it would take the player again), `portal`, and 84 more. Reuse it for more life in the Nether.
  - To die on the way, `hp 0` comes in the last few of those 80 packets. A dead player still counts the time in a portal, and joins no world on arrival.
  - Three mistakes put in on purpose were noticed: the reason of packet 70, a dead player who joins the world, and the warning of a list not saved.
  - Not compared: what follows "Failed to load ban list:". Here it is the name of the Zig error, in Java the text of the exception.
    Each new server prints it, so whoever runs one sees the difference.
- The particles (2026-12-27): `EntitySnowShovelFX`, `EntityFootStepFX`, `EntityNoteFX`, `EntityHeartFX`, `EntityFX`, `EntityFlameFX`,
  `EntityReddustFX` and `EntitySmokeFX`, from 33 gaps to 0. No difference in the port was found, and nothing in `src` changed. Nothing
  went to `cover-except.tsv`. No game asks for a snow shovel or a footstep, so it is a fixture: `ParticleEdges`, all 17 classes,
  checked by `Particles.zig` with the same `check` as the old one.
  - The old fixture `Particles` does not repeat because each entity makes its own unseeded `rand`. The constructor of `Entity` calls
    `entityInit` before anything is drawn from it, so a subclass that seeds `rand` there makes it repeat: **the way to a repeatable
    fixture of any entity whose constructor draws numbers**.
  - It draws at the limits of each fade (age below 0, the exact end, the numbers next to it), lands particles on the ground, and says
    that a flame, which passes through blocks, is on it (`ground`): no game does that.
  - Of four mistakes put in on purpose three were noticed (snow shovel, flame, footstep). The fourth, a limit of 1.001 for 1 in the
    fade of the footstep, gives the same byte of colour, so nothing can notice it.
    That of the footstep (1.03) only since the fixture draws at an age of 140: `cover.py` already gave no gap there before.
  - Not tried: a scale below 1/8, whose lifetime can be 0. Java then divides by zero; no game gives such a scale to these.
- `GuiMainMenu` (2026-12-27): from 12 gaps to 0. Nothing went to `cover-except.tsv`. New sessions `title-1` to `15`, all the same,
  where each number is a case: the four days that the title greets and the day after each (1 to 8), midnight with the title open (9 to
  11), a clock before 1970 (12), and lists of splashes with empty lines, without any line and with blank ones only (13 to 15).
  - Script lines `boot date <seconds since 1970>` (when the clock starts) and `boot splashes <hex>` (the list, in place of the game's).
  - Found by reading, and fixed before it was played: a clock before 1970 panicked in the title and in the name of a screenshot.
    `PropertyManager` (the date in the comment of `server.properties`) still takes such a clock for 1970: not played.
  - Escape in the list of worlds gives a new title, the options go back to the old one: `again` and `same` in `title` of `session.py`.
  - Three mistakes put in on purpose (two days, a line of spaces that counts) were noticed.
  - `session.py` now refuses a kind it does not know, which before came out as a plain world, "the same".
  - Read, not played: `src/app/client.zig` asks for the time zone's offset once, when the program starts. Java's `Calendar` asks for
    that of each date, so the hours differ for a world saved on the other side of a change of the clocks, or after one while playing.
- `TexturePackCustom` (2026-12-27): from 12 gaps to 0. New sessions `packs-1` to `10`, all the same, where each number is a case:
  every kind of `pack.txt` and `pack.png` (1), broken zips and pictures (2), packs replaced and removed (3), a pack chosen before the
  start, with anaglyph (4), a chosen pack that is gone (5), and five that end in Java's crash screen (6 to 10): pictures over the size of
  the buffer, a `gui.png` that is not a picture, an entry whose header cannot be read.
  - Differences fixed: `java.ImageIO` only read 8-bit RGB, RGBA and palettes, not interlaced. It reads every kind of PNG now, checked by
    the new fixture `PngKinds` (426 pictures). Grey ones of 8 and 16 bits go through Java's linear grey, so they come out lighter.
  - The zip reader follows `zip_util.c`: the directory is found from the end, of two entries with a name the last counts, a folder answers
    without its slash, and a broken stream still gives the bytes before the error. Packs that are links are listed.
  - A picture too large for the buffer or an entry without a readable header panicked; now it is an error that reaches the crash screen.
    Running out of memory while a pack is read is no longer swallowed.
  - The exceptions of `TexturePackCustom`, `TexturePackList` and `RenderEngine` log with the scope `.stack_trace`.
  - Script line `remove <path>` (both games) deletes a file. `picture` and `zipped` in `session.py` make PNGs and zips, broken ones too.
  - **Zig 0.17's debug backend compiled an optional slice in `ImageIO.unfilter` wrongly**: 121 pictures wrong in a debug build and 2 in
    a safe one. It takes an empty slice now. If a parity test fails only in debug, think of this.
  - Two mistakes put in on purpose (the first of two entries counts, a removed pack keeps its texture) were noticed.
  - One line went to `cover-except.tsv` (a second `close`). **A second session has yet to review it** too.
  - Read, not played: `getTexture` and `func_28149_a` still panic when a picture of the chosen pack is broken or too large and is first
    asked for while playing or at the start; so does a `foliagecolor.png` or `grasscolor.png` that is too small at the start (Java
    crashes there in `ColorizerFoliage`). In a `pack.txt` over 8 KB that breaks off, Java may read a line before the error; here none.
- `server-f232` (2026-12-27): a small packet 51 that does not fit was cut off one byte apart. Both sides were to blame:
  - The port compressed with `std.compress.flate`. It has `java.Deflater` now, which gives the very bytes of zlib at its default level.
    `test/parity/zlib.zig` (part of `zig build parity`) compares it with zlib's own C code, a lazy dependency that sdl3 brings
    anyway: 20240 inputs, up to 200000 bytes. A limit wrong by one, put in on purpose, was noticed.
  - Java's `Deflater` calls the zlib of the system, and here that is **zlib-ng**: it finds other matches than the classic zlib that Java
    brought in 2011, and not the same on every CPU. In the server, packet 51 now goes through `Serve.Zlib` (`Boot` puts it there), a
    second port of the same code. It is in the sources of the harness so that the fuzzer gets it too.
  - `diff-game.sh` shows the size and hash of each compressed stream (`stream`) now. That is the only check of `Serve.Zlib`: 2689 streams of
    `server-f221`, `f232` and `server-trip-1` have the same bytes in both games. If one ever differs, look there first.
  - `game.sh` records `fuzz-N` and `server-fN` again from the script in `out/game`. Only for a change of the harness, as here:
    `server-f221` and `f232` are recorded again. All 144 server sessions were compared after the change, and are the same.
  - Compare one batch of sessions at a time. With two or three at once some server sessions pass the 170 s of `compare-game.sh`,
    and that looks like a difference in frame `(start)` with nothing on our side.
- `server-f233` (2026-12-27): the server panicked when a player died in a minecart and went on sending packets. The cart's own tick forgets a
  rider who is dead, but the rider still points at the cart; Java stops at a null in `Entity.updateRiderPosition`, logs it and kicks the
  player ("Internal server error"). `NetServerHandler.placeRider` gives that error now. A boat looks for its rider first, and `World` cuts the
  bond with a pig on both sides, so only the cart does this.
  - New session `server-ride-1`, the same: a player dies in a boat, on a pig and in a minecart, and somebody else joins afterwards.
  - To get on is a teleport: the server hears no move of that player until a `settle`. Without it the session came out the same and
    proved nothing. Look in the `.err` of Java for the exception that a session is meant to reach.
  - Read, not played: `Entity.updateRidden` has the same call and would still panic, since it cannot give an error. No way to it was found:
    the server's world does not tick a vehicle with a player in it, and `World.updateEntities` cuts a bond that only one side has.
- `NetServerHandler` (2026-12-27): from 11 gaps to 0. No difference in what it does was found. New session `server-odd-1`, the same: what no real
  client sends (places that are no number, half of the sign of a ride, the answer to a refused click for another window), a player put off
  a boat by their own tick in the middle of a packet, and digging in the Nether.
  - "Got position" and "Expected" went straight to stderr; they have the scope `.stdout` now, and the session compares them (`boot print`).
  - A place that is NaN is refused by nothing. At the end of the tick the world makes it 0, so to get the player back use `tp`: a packet
    with a sound place far from 0 is "moved too quickly".
  - The way to be put off in one's own tick is a portal: be in it, take it away and get on in the same tick (its blocks hide the boat from
    the click). It takes 20 packets before a portal counts. A mount that dies puts its rider off elsewhere, in the world's tick of it.
  - Two mistakes put in on purpose (the world in `handleBlockDig`, the window in `func_20008_a`) were noticed.
  - Four lines went to `cover-except.tsv` (a counter that nothing sets, a sleeper past the return for sleepers). **A second session has yet
    to review them** too.
- `BlockChest` and the inventories (2026-12-27): `BlockChest` from 9 gaps to 0, and with it `InventoryLargeChest`, `InventoryPlayer`,
  `InventoryBasic`, `TileEntityFurnace`, `TileEntityChest` and `TileEntityDispenser`. No difference in the port was found, and nothing in `src`
  changed. New sessions, both the same, where each number is a case: `chest-1`, double chests in each direction with every set of stones
  beside them, placed beside one, two and a pair, opened under stone and glass, with either half taken away while open or out of reach,
  and furnaces with no room for what they make; `chest-2`, the same clicks on a small server.
  - The fixture `InventoryPlayer` has new records at its end: who may use it from exactly 8 blocks away, and the numbers next to 8.
  - After `login()` the player stands a block deep in the ground: the top of the grass is at 64, the eyes at 64.62. `aim` at the
    middle of a block of grass two away clicks a **nearer** one; aim at the block twice as far (`click` in `chest`).
  - The hour of a `hear` counts from `net`: after `net` and `wait(20)` it is 20 (`craft` has 23 because it also presses a key).
  - `chest-2` first came out the same and proved nothing, for both reasons. A mistake put in on purpose showed it, not `cover.py`, since
    `chest-1` had reached the same outcomes. Look at the class in `out/game/<session>.cov` to see what one session reaches by itself.
  - Three mistakes put in on purpose were noticed: the front of a pair, a stone over its other half, and a chest placed beside a pair.
  - Nine lines went to `cover-except.tsv` (a list that nothing sets, slots that are a byte & 255, what `canSmelt` has just ruled out).
    **A second session has yet to review them** too.
- A parity test no longer passes over a record because it checked another of the same name (`fixture.Coverage`).
- `compare_game.py` leaves out the date in `server.properties` (the JDK's own clock) and `server.log` (item 3).

## Open, in order
Item 1 first, since what differs does not count as coverage. Then item 2, again and again until no gap is left.
1. **The fuzzer's open findings**: `../oracle/out/fuzz/FINDINGS.md` (see `../CLAUDE.md`). None is open: the fuzzer has closed all four.
   Look there first for new ones; if there are none, go on with item 2.
2. **The gaps of `cover.py`**: 523 (2.1%) in 201 classes. Take the class at the top of `--next` that nobody has
   marked here as stuck; now `BlockFluid` (9), `EntityRenderer` (9), `NetworkManager` (9), `RailLogic` (9), `NetLoginHandler` (9).
   - Cheap ones beside the texture packs, for a `packs-11`: `GuiTexturePacks.actionPerformed` 2, 3 and 6, the panics of `RenderEngine`
     named above (`getTexture` 11, `func_28149_a` 11), and `TexturePackList.updateAvaliableTexturePacks` 2, 4 and 15.
   The fuzzer's sessions move these figures by themselves: ask `--next` again before choosing.
   - Left of `ItemMap` (6): `onCreated` (a map made at a bench), one carried by what is not a player
     (`onUpdate` 4: perhaps impossible), and four of the ground it draws.
   - Left of `McRegionChunkLoader`: the `catch` of `saveChunk` (1).
   - Try the two broken chunks that were not played (see `ChunkLoader` above): add them to a new session, not to `broken`,
     which `chunks-1` and `server-start-29` use as it is.
   - Cheap ones beside what is done: `ChunkProviderGenerate` (5): `prepareChunk`, a value of the noise below 0 (line 249), and
     tops of -1 and 128 in `populate`.
     Its generator shares `FakeWorld` with the Sky's: set `odd`, and give it a twin in `fixtures/server`.
   - Left of `Minecraft`: `runTick` 146, a world without a player. From reading: memory runs out while the world is
     being built, before there is a player, and the save's lock is lost too, so the world is not taken away. Java then
     crashes in `EntityRenderer.updateRenderer`; rosebed would probably panic at `render_view_entity.?` or
     `the_player.?` (not tried). `fail` only throws from `displayGuiScreen`: it needs a way to throw from the
     loading screen.
   - Read, not played: when a screenshot fails, "Failed to save: " is followed by the name of the Zig error, where
     Java shows the text of its exception (`ScreenShotHelper`).
   - Left of `World`: `spawnPlayerWithLoadedChunks` 5, the `catch`. Java prints the error of a `Player` tag that it
     cannot read and goes on without the player in the world. From reading, rosebed has no such way out and would
     probably panic (not tried). It needs a `level.dat` with, say, an empty `Player`. `EntityPlayer.checkTags`
     now says when Java would throw, but Java keeps what it had read until then, so the check alone is not enough here.
   - `test/parity/WorldServer.zig` and `NetLoginHandler.zig` are not in `root.zig` and have no fixture, so they check
     nothing. The generator `WorldServer.server` stops at the field `weatherEffects`, which is the client's name (the
     server's is `lightningEntities`); `NetLoginHandler.server` was asked for in the same run and has not been
     tried alone. Put both right, and run them from `server.zig`.
   Sessions still lack: life in the Nether on a server (`server-trip-1` goes and comes back, but does little there, and without monsters), dispensers, doors with redstone, ice and snow, screenshots,
   the sky dimension, note blocks.
3. **Server log**: Java prints `2026-12-25 21:03:58 [INFO] …` and appends it to `server.log`; `src/app/server.zig`
   prints `[INFO] …`, writes no file, and does not set the loggers of `NetServerHandler`,
   `NetLoginHandler`, `ServerConfigurationManager` and the other classes. It also calls `run` and not
   `MinecraftServer.main`, and prints the scopes `.stdout` and `.stack_trace` as any other line. Then take the `server.log` line out of
   `../oracle/compare_game.py`, or compare the file without its dates.
4. **Speed of the server start**: a session of 2 to 3 thousand ticks takes 30 s here in a safe build;
   Java seems faster (four at once in 22 s). Measure it and find out why.
5. **Statuses**: what a session proves could be `verified` in `status.tsv` (rules in `PORTING.md`); then `REPORT.md`.
6. **Tidying**: done on 2026-12-27 (scripts of the finished port and comments).
7. **Do the tests notice?** With no gaps left: change one thing at a time in `src/mc` (`<` to `<=`, `+ 1` to `- 1`, a
   condition turned round), build, play and run parity. A change that nothing notices shows a missing check.
   Sample some of each layer, put every change back, and write the script for it in `../oracle`.
8. **Seeds never used**: five new seeds of each kind of session and theme. Any difference reopens the list.
9. **Saved files with the bytes of zlib**: `RegionFile` and `CompressedStreamTools` still write with `std.compress.flate`, so the sizes in a
   region file and the size of the world in the list of worlds differ from Java's. `java.Deflater` could do it: gather what is written and
   compress it on close (check that Java's `DeflaterOutputStream` gives the same in pieces; gzip needs its own header and no zlib one).
10. Only the owner can check: sound by ear, playing with sdl3 0.2.8, the Nether portal (5c25067).
   Skins are not downloaded (`ThreadDownloadImageData` is `na`): the owner's decision.
