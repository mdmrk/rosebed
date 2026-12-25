# Same behaviour as b1.7.3: state and next steps
Goal (the owner's): be sure the game behaves exactly like the original, and tidy up on the way.
The game as it was: no fixes, no conveniences. `tools/same-loop.sh` works through this note.

## How to work
```sh
zig build play -Doptimize=safe                  # play, play-game and play-server (about a minute)
../oracle/game.sh server-1 items-3              # record sessions in the real game (kinds: session.py, server_session.py)
../oracle/compare-game.sh server-1 items-3      # play them here; the first frame that differs
../oracle/diff-game.sh server-1 45              # that frame in full, both sides
python3 ../oracle/unreached.py                  # ported methods that no recorded session reaches
```
- Once out of a difference, read both sources: the Java is in `../build-artifacts`, never copied here.
- First ask whether the harness differs (its `Fakes`/`Serve` against `test/play`), then the port.
- Keep commands under a minute or two: a few sessions at a time (6 run in parallel).
- No fixture is edited to pass. Nothing decompiled goes into this repo. `build-artifacts` is not touched.
- After a fix run again the sessions of other kinds, then the four checks of `CLAUDE.md`.

## Done (2026-12-25)
- Scenes (`play.sh`): 110 of 110 the same, before the player was split into `trace.zig`.
- Client in single player: 49 sessions the same in all they draw, sound, do and save: menus, walk,
  survive, build, screens, nether, mobs (1-3), items, use, stats (1-8), sleep (1-4; 1 repeated since).
- Found with them or by reading: maps never saw water as liquid; a texture pack without a second line drew one;
  `Math.random` and the randoms of dispensers, chests, furnaces and items always started at seed 0;
  the memory lines of F3 were empty.

## Open, in order
1. **Server sessions** (`server-<seed>`). They play in both, and the worlds match, but:
   - server-1, tick 45: a packet 5 (what a player holds, slot 0, item 33) is not sent to player 0.
   - server-4, tick 131: another packet 5 is missing, and packets 52 and 53 go out in another order
     (see `PlayerManager`/`PlayerInstance`; perhaps the order of a HashSet or list).
   - server-6 panicked with "reached unreachable code" in `EntityPlayerMP.onUpdateEntity`, near tick 1140.
     Not looked at: perhaps a player whose handler is gone, or an item that is not in `itemsList`.
   - server-2, 3 and 5 have not been compared yet. The logs are compared too.
   Go on until several seeds with and without the Nether (`seed % 3 == 0`) are the same.
2. **Multiplayer client**. `Serve` writes what the server sent to the first player to
   `out/game/<session>.wire` (tick, length, bytes). Feed it to the whole client in both games
   (a connection without a socket, as in `Serve` and `test/play/server.zig`) and compare as `game.sh` does.
3. **What is not reached**: see `unreached.py` (329 methods, 1387 lines of Java, many of them the
   server's, whose Java names differ from the manifest's). Add kinds or commands to `session.py`: pistons
   that move, dispensers, doors with redstone, ice and snow, screenshots, texture packs, the sky dimension.
   More seeds of each kind too.
4. **Server log**: Java prints `2026-12-25 21:03:58 [INFO] …` and appends it to `server.log`; `src/app/server.zig`
   prints `[INFO] …`, writes no file, and does not set the loggers of `NetServerHandler`,
   `NetLoginHandler`, `ServerConfigurationManager` and the other classes.
5. **Speed of the server start**: a session of 2 to 3 thousand ticks takes 30 s here in a safe build;
   Java seems faster (four at once in 22 s). Measure it and find out why.
6. **Statuses**: what a session proves could be `verified` in `status.tsv` (rules in `PORTING.md`); then `REPORT.md`.
7. **Tidying**: boxes of phase 0 in `PLAN.md`, and whether the scripts of the finished port loop still
   have a use. Ask the owner before deleting them, and before clearing `.zig-cache` (118 GB).
8. Only the owner can check: sound by ear, playing with sdl3 0.2.8, the Nether portal (5c25067).
   Skins are not downloaded (`ThreadDownloadImageData` is `na`): the owner's decision.
