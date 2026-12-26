//! Parity tests over the port built for the dedicated server.
const ChunkProvider = @import("ChunkProvider.zig");
const ChunkProviderSky = @import("ChunkProviderSky.zig");
const Entity = @import("Entity.zig");
const EntityFish = @import("EntityFish.zig");
const MapStorage = @import("MapStorage.zig");
const WorldEdges = @import("WorldEdges.zig");

test "ChunkProvider: the server's copy keeps its chunks in the order of b1.7.3's" {
    try ChunkProvider.check(@embedFile("fixtures/ChunkProvider.server.tsv"));
}

test "ChunkProviderSky: the server generates and decorates the Sky like b1.7.3's" {
    try ChunkProviderSky.check(@embedFile("fixtures/ChunkProviderSky.server.tsv"));
}

test "Entity: the server's entities move, burn, ride and save as b1.7.3's" {
    try Entity.check(@embedFile("fixtures/EntityBase.server.tsv"), .server);
}

test "EntityFish: the server's fishing hooks fly, float and catch as b1.7.3's" {
    try EntityFish.check(@embedFile("fixtures/EntityFish.server.tsv"));
}

test "MapStorage: the server keeps its maps as b1.7.3's" {
    try MapStorage.check(@embedFile("fixtures/MapStorage.server.tsv"));
}

test "WorldEdges: a world of the server at its edges behaves as b1.7.3's" {
    try WorldEdges.check(@embedFile("fixtures/WorldEdges.server.tsv"));
}
