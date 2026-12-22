## Decisions for this unit

- `src/mc/world/IBlockAccess.zig` has a stand-in, `WorldChunkManager = opaque`, that blocks use through
  `func_4069_a(x, z, x_size, z_size)`, `temperature(i)` and `humidity(i)`. Keep those three meanings.
- `WorldChunkManager` is a root class with `Kind { plain, hell }` and `Type`. `init(self, gpa, world)`
  makes the three `NoiseGeneratorOctaves2`; the arrays `temperature`, `humidity` and the scratch noise are
  `[]f64` grown with `gpa` when they are too small, as Java does, and freed in `deinit`.
- Java asks the noise for `x_size` by `x_size` values, also when `z_size` differs: keep it.
- `(double)0.025F` is `@as(f64, @as(f32, 0.025))`, which is not `0.025`.

Proof: a world is only its seed (`getRandomSeed`; `../oracle/src/oracle/fixtures/client/TerrainBehaviour.java` shows such a
world). Record the temperatures, humidities and biome names of a few areas for several seeds.
