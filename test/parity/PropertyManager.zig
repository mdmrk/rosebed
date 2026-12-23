// b1.7.3's PropertyManager ships only in the server jar, which is not on the oracle classpath
// (the round-2 fixture could not resolve net.minecraft.src.PropertyManager), so there is no
// fixture data to check this class against; its methods are marked `na` in the port status.
test {
    _ = @import("mc");
}
