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

## Open, in order
Items 1 and 2 first, since what differs does not count as coverage. Then item 3, again and again until no gap is left.
1. **Server sessions** (`server-<seed>`). They play in both, and the worlds match, but:
   - server-1, tick 45: a packet 5 (what a player holds, slot 0, item 33) is not sent to player 0.
   - server-4, tick 131: another packet 5 is missing, and packets 52 and 53 go out in another order
     (see `PlayerManager`/`PlayerInstance`; perhaps the order of a HashSet or list).
   - server-6 panicked with "reached unreachable code" in `EntityPlayerMP.onUpdateEntity`, near tick 1140.
     Not looked at: perhaps a player whose handler is gone, or an item that is not in `itemsList`.
   - server-2, 3 and 5 have not been compared yet. The logs are compared too.
   A session cut short on 2026-12-26 left work on this, unchecked: `git diff 0702e44^ 0702e44` (four files). Take what is right.
   Go on until several seeds with and without the Nether (`seed % 3 == 0`) are the same.
2. **Multiplayer client**. `Serve` writes what the server sent to the first player to
   `out/game/<session>.wire` (tick, length, bytes). Feed it to the whole client in both games
   (a connection without a socket, as in `Serve` and `test/play/server.zig`) and compare as `game.sh` does.
3. **The gaps of `cover.py`**. Take the class at the top of `--next` that nobody has marked here as stuck.
   Sessions still lack: pistons that move, dispensers, doors with redstone, ice and snow, screenshots,
   texture packs, the sky dimension.
4. **Server log**: Java prints `2026-12-25 21:03:58 [INFO] …` and appends it to `server.log`; `src/app/server.zig`
   prints `[INFO] …`, writes no file, and does not set the loggers of `NetServerHandler`,
   `NetLoginHandler`, `ServerConfigurationManager` and the other classes.
5. **Speed of the server start**: a session of 2 to 3 thousand ticks takes 30 s here in a safe build;
   Java seems faster (four at once in 22 s). Measure it and find out why.
6. **Statuses**: what a session proves could be `verified` in `status.tsv` (rules in `PORTING.md`); then `REPORT.md`.
7. **Tidying**: boxes of phase 0 in `PLAN.md`, and whether the scripts of the finished port loop still
   have a use. Ask the owner before deleting them, and before clearing `.zig-cache` (118 GB).
8. **Do the tests notice?** With no gaps left: change one thing at a time in `src/mc` (`<` to `<=`, `+ 1` to `- 1`, a
   condition turned round), build, play and run parity. A change that nothing notices shows a missing check.
   Sample some of each layer, put every change back, and write the script for it in `../oracle`.
9. **Seeds never used**: five new seeds of each kind of session and theme. Any difference reopens the list.
10. Only the owner can check: sound by ear, playing with sdl3 0.2.8, the Nether portal (5c25067).
   Skins are not downloaded (`ThreadDownloadImageData` is `na`): the owner's decision.
