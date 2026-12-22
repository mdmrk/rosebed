const oop = @import("java").oop;

const EntityLiving = @import("../entity/EntityLiving.zig");
const EntityPig = @import("../entity/EntityPig.zig");
const Item = @import("Item.zig");
const ItemStack = @import("ItemStack.zig");

const ItemSaddle = @This();

pub const Base = Item;

base: Item,

/// java: ItemSaddle.<init>(I)V
pub fn init(self: *ItemSaddle, id: i32) void {
    self.base.init(.saddle, id);
    self.base.max_stack_size = 1;
}

/// java: ItemSaddle.saddleEntity(LItemStack;LEntityLiving;)V
pub fn saddleEntity(_: *ItemSaddle, stack: *ItemStack, entity: *EntityLiving) void {
    if (asPig(entity)) |pig| {
        if (!pig.getSaddled()) {
            pig.setSaddled(true);
            stack.stack_size -%= 1;
        }
    }
}

/// java: ItemSaddle.hitEntity(LItemStack;LEntityLiving;LEntityLiving;)Z
pub fn hitEntity(self: *ItemSaddle, stack: *ItemStack, target: *EntityLiving, _: *EntityLiving) bool {
    oop.virtual(Item, "saddleEntity", &self.base, .{ stack, target });
    return true;
}

// TODO(port: entities-4) `entity instanceof EntityPig`.
fn asPig(_: *EntityLiving) ?*EntityPig {
    @panic("TODO(port: entities-4)");
}
