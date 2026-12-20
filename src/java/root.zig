//! Java semantics the port needs, bit for bit. Everything here is checked
//! against the JVM by test/parity. See port/PORTING.md ("The `java` module").
//!
//! Planned (Phase 0 in port/PLAN.md): Random (from world/JavaRandom.zig),
//! int (wrapping, d2i/f2i, idiv/irem, shifts), StrictMath (fdlibm sin/cos/log/
//! atan2/pow/exp), HashMap/HashSet with Java 8 iteration order, String.hashCode,
//! utf16 length helpers.
pub const oop = @import("oop.zig");

test {
    _ = oop;
}
