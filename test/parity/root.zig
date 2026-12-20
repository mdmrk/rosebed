//! Parity tests: real b1.7.3 behaviour (fixtures from ../oracle) vs the Zig port.
//! One file per Java class or fixture generator. Run: zig build parity
pub const fixture = @import("fixture.zig");

test {
    _ = @import("JavaRandom.zig");
    _ = @import("MathHelper.zig");
}
