//! Parity tests over the port built for the dedicated server.
const WorldEdges = @import("WorldEdges.zig");

test "WorldEdges: a world of the server at its edges behaves as b1.7.3's" {
    try WorldEdges.check(@embedFile("fixtures/WorldEdges.server.tsv"));
}
