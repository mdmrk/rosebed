## Decisions for this unit

The nine classes go together because `BiomeGenBase` creates its own subclasses.
- `BiomeGenBase` has the usual `Kind` (`plain`, `desert`, `swamp`, `rainforest`, `forest`, `taiga`,
  `hell`, `sky`) with `Type`; each subclass has `pub const Base = BiomeGenBase;`, `base: BiomeGenBase`
  and `init(self) void` that sets `self.base.kind`. `getRandomWorldGenForTrees` and
  `getSkyColorByTemp` are the overridden methods.
- The biomes (`rainforest` ... `sky`) are `pub var name: *BiomeGenBase`, built by `pub fn clinit() void`
  over file-level storage (as in `Material.zig`), which ends with `generateBiomeLookup()`. The
  setters return `*BiomeGenBase`.
- The entity classes are not ported, and a spawn list only names them: `SpawnListEntry` is
  `{ entity_class: EntityClass, spawn_rarity_rate: i32 }` with `pub const EntityClass = enum { spider,
  zombie, skeleton, creeper, slime, sheep, pig, chicken, cow, squid, wolf, ghast, pig_zombie }`.
- A list never changes after the constructor, so it is a `[]const SpawnListEntry` over constant
  arrays (`&(default_creatures ++ .{ ... })` for forest and taiga; `&.{}` for a cleared one). No allocator.
- `EnumCreatureType` belongs to another unit: if `src/mc/world/EnumCreatureType.zig` does not exist,
  create it with only `pub const EnumCreatureType = enum { monster, creature, water_creature };` and
  a `// TODO(port: SpawnerAnimals)` line.
- `getRandomWorldGenForTrees(self, rand: *java.Random) Trees` returns by value a `pub const Trees =
  union(enum)` of `BiomeGenBase` (`big: WorldGenBigTree`, `trees: WorldGenTrees`, `forest`, `taiga1`,
  `taiga2`) with `pub fn generator(self: *Trees) *WorldGenerator`: no allocation. Draw in Java's order.
- `Color.getHSBColor(h, s, b).getRGB()` is written in `BiomeGenBase.zig`, all in f32: `f = (h -
  floor(h)) * 6`, `i = floor(f)`, `f -= i`, `p = b*(1-s)`, `q = b*(1-s*f)`, `t = b*(1-s*(1-f))`; (r,g,b) by
  i = 0 (b,t,p), 1 (q,b,p), 2 (p,b,t), 3 (p,q,b), 4 (t,p,b), 5 (b,p,q); each is `(int)(v * 255 + 0.5)`; the
  result is `0xff000000 | r << 16 | g << 8 | b` as an i32.

- Other units already needed biomes and left stand-ins. Replace them and their uses: `BiomeGenBase` as an
  enum in `WorldChunkManager.zig` becomes the real class (`*BiomeGenBase`, compared by pointer, as in
  Java); `topBlock`, `fillerBlock` and `plantTree` in `ChunkProviderSky.zig` (also used by
  `ChunkProviderGenerate.zig`) become the fields and `getRandomWorldGenForTrees`; `BlockGrass` and
  `BlockTallGrass` read `temperature` and `humidity`. Their parity tests must stay green; a test that needs
  the biomes calls `BiomeGenBase.clinit()`. Print only the parts of those files that name a biome.

Proof: one fixture `BiomeGenBase.tsv` for all the classes. It needs no world. Record for every biome
(by name) the fields, `getEnableSnow`, `canSpawnLightningBolt`, the three lists as text
(`Spider:10,Zombie:10,...` from `entityClass.getSimpleName()` without `Entity`), `getSkyColorByTemp`
of about 20 temperatures, and for 20 seeds the class of `getRandomWorldGenForTrees` with
`rand.nextInt()` after it; `getBiome` and `getBiomeFromLookup` over a grid of temperature and humidity
in [0, 1]. `BiomeGenBase` is public but its lists and setters are not: read them with `getSpawnableList`.
