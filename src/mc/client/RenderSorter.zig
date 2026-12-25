const EntityLiving = @import("../entity/EntityLiving.zig");
const WorldRenderer = @import("Minecraft.zig").WorldRenderer;

const RenderSorter = @This();

base_entity: *const EntityLiving,

/// java: RenderSorter.<init>(LEntityLiving;)V
pub fn init(var1: *const EntityLiving) RenderSorter {
    return .{ .base_entity = var1 };
}

/// java: RenderSorter.doCompare(LWorldRenderer;LWorldRenderer;)I
pub fn doCompare(self: *const RenderSorter, var1: *const WorldRenderer, var2: *const WorldRenderer) i32 {
    const var3 = var1.is_in_frustum;
    const var4 = var2.is_in_frustum;
    if (var3 and !var4) {
        return 1;
    } else if (var4 and !var3) {
        return -1;
    } else {
        const var5: f64 = var1.distanceToEntitySquared(&self.base_entity.base);
        const var7: f64 = var2.distanceToEntitySquared(&self.base_entity.base);
        return if (var5 < var7) 1 else if (var5 > var7) -1 else if (var1.chunk_index < var2.chunk_index) 1 else -1;
    }
}

/// java: RenderSorter.compare(Ljava/lang/Object;Ljava/lang/Object;)I
pub fn compare(self: *const RenderSorter, var1: *const WorldRenderer, var2: *const WorldRenderer) i32 {
    return self.doCompare(var1, var2);
}
