const std = @import("std");

const java = @import("java");
const oop = java.oop;

const Block = @import("../block/Block.zig");
const BlockBed = @import("../block/BlockBed.zig");
const Blocks = @import("../block/Blocks.zig");
const Material = @import("../block/Material.zig");
const TileEntityDispenser = @import("../block/TileEntityDispenser.zig");
const TileEntityFurnace = @import("../block/TileEntityFurnace.zig");
const TileEntitySign = @import("../block/TileEntitySign.zig");
const Container = @import("../item/Container.zig");
const ContainerPlayer = @import("../item/ContainerPlayer.zig");
const IInventory = @import("../item/IInventory.zig");
const Item = @import("../item/Item.zig");
const Items = @import("../item/Items.zig");
const ItemStack = @import("../item/ItemStack.zig");
const NBTBase = @import("../nbt/NBTBase.zig");
const NBTTagCompound = @import("../nbt/NBTTagCompound.zig");
const NBTTagList = @import("../nbt/NBTTagList.zig");
const AchievementList = @import("../stats/AchievementList.zig");
const StatBase = @import("../stats/StatBase.zig");
const StatList = @import("../stats/StatList.zig");
const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const ChunkCoordinates = @import("../util/ChunkCoordinates.zig");
const EnumStatus = @import("../util/EnumStatus.zig").EnumStatus;
const MathHelper = @import("../util/MathHelper.zig");
const ChunkLoader = @import("../world/ChunkLoader.zig");
const World = @import("../world/World.zig");
const Entity = @import("Entity.zig");
const EntityArrow = @import("EntityArrow.zig");
const EntityBoat = @import("EntityBoat.zig");
const EntityCreature = @import("EntityCreature.zig");
const EntityCreeper = @import("EntityCreeper.zig");
const EntityFish = @import("EntityFish.zig");
const EntityGhast = @import("EntityGhast.zig");
const EntityItem = @import("EntityItem.zig");
const EntityLiving = @import("EntityLiving.zig");
const EntityMinecart = @import("EntityMinecart.zig");
const EntityMob = @import("EntityMob.zig");
const EntityPig = @import("EntityPig.zig");
const EntityWolf = @import("EntityWolf.zig");
const InventoryPlayer = @import("InventoryPlayer.zig");

const EntityPlayer = @This();

pub const Base = EntityLiving;

const pi_f: f32 = @floatCast(java.Math.PI);

base: EntityLiving = .{ .base = .{ .kind = .player } },
inventory: InventoryPlayer = .{},
inventory_slots: ?*Container = null,
crafting_inventory: ?*Container = null,
field_9371_f: i8 = 0,
score: i32 = 0,
field_775_e: f32 = 0,
field_774_f: f32 = 0,
is_swinging: bool = false,
swing_progress_int: i32 = 0,
username: []const u8 = "",
dimension: i32 = 0,
player_cloak_url: ?[]u8 = null,
field_20066_r: f64 = 0,
field_20065_s: f64 = 0,
field_20064_t: f64 = 0,
field_20063_u: f64 = 0,
field_20062_v: f64 = 0,
field_20061_w: f64 = 0,
sleeping: bool = false,
bed_chunk_coordinates: ?ChunkCoordinates = null, // server name: playerLocation
sleep_timer: i32 = 0,
field_22063_x: f32 = 0,
field_22062_y: f32 = 0,
field_22061_z: f32 = 0,
player_spawn_coordinate: ?ChunkCoordinates = null,
start_minecart_riding_coordinate: ?ChunkCoordinates = null,
time_until_portal: i32 = 20,
in_portal: bool = false,
time_in_portal: f32 = 0,
prev_time_in_portal: f32 = 0,
damage_remainder: i32 = 0,
fish_entity: ?*EntityFish = null,

// Stand for the overrides of the probe players of the parity tests.
stat_hook: ?*const fn (*EntityPlayer, ?*StatBase, i32) void = null,
chest_gui_hook: ?*const fn (*EntityPlayer, ?IInventory) void = null,
drop_hook: ?*const fn (*EntityPlayer, *ItemStack, bool) void = null,
item_changed_hook: ?*const fn (*EntityPlayer, ?*ItemStack) void = null,

fn asEntity(self: *EntityPlayer) *Entity {
    return &self.base.base;
}

fn theWorld(self: *EntityPlayer) *World {
    return self.base.base.world_obj.?;
}

fn stat(found: anytype) ?*StatBase {
    return if (found) |a| &a.base else null;
}

fn count(self: *EntityPlayer, found: ?*StatBase, amount: i32) void {
    oop.virtual(EntityPlayer, "addStat", self, .{ found, amount });
}

fn setSize(self: *EntityPlayer, width: f32, height: f32) void {
    oop.virtual(Entity, "setSize", self.asEntity(), .{ width, height });
}

fn setPosition(self: *EntityPlayer, x: f64, y: f64, z: f64) void {
    oop.virtual(Entity, "setPosition", self.asEntity(), .{ x, y, z });
}

/// java: EntityPlayer.<init>(LWorld;)V
pub fn init(self: *EntityPlayer, kind: Entity.Kind, world: *World) void {
    self.* = .{};
    EntityLiving.init(&self.base, kind, world);
    const e = self.asEntity();
    const slots = ContainerPlayer.initSinglePlayer(e.gpa, &self.inventory, !world.isMultiplayerWorld()) catch @panic("OOM");
    self.inventory_slots = &slots.base;
    self.crafting_inventory = self.inventory_slots;
    e.y_offset = 1.62;
    const spawn = world.getSpawnPoint();
    e.setLocationAndAngles(@as(f64, @floatFromInt(spawn.x)) + 0.5, @floatFromInt(spawn.y +% 1), @as(f64, @floatFromInt(spawn.z)) + 0.5, 0.0, 0.0);
    self.base.health = 20;
    self.base.field_9351_c = "humanoid";
    self.base.field_9353_b = 180.0;
    e.fire_resistance = 20;
    self.base.texture = "/mob/char.png";
}

// The garbage collector's part.
pub fn deinit(self: *EntityPlayer) void {
    const e = self.asEntity();
    if (self.inventory_slots) |slots| {
        const container = oop.cast(ContainerPlayer, slots);
        const gpa = slots.gpa;
        gpa.free(container.craft_matrix.stack_list);
        gpa.destroy(container.craft_matrix);
        slots.deinit();
        gpa.destroy(container);
        self.inventory_slots = null;
        self.crafting_inventory = null;
    }
    if (self.player_cloak_url) |url| e.gpa.free(url);
    self.player_cloak_url = null;
    e.deinit();
}

/// java: EntityPlayer.entityInit()V
pub fn entityInit(self: *EntityPlayer) void {
    oop.super(EntityPlayer, "entityInit", self, .{});
    const e = self.asEntity();
    e.data_watcher.addObject(e.gpa, 16, .{ .byte = 0 }) catch @panic("OOM");
}

/// java: EntityPlayer.onUpdate()V
pub fn onUpdate(self: *EntityPlayer) void {
    const e = self.asEntity();
    if (oop.virtual(EntityLiving, "isPlayerSleeping", &self.base, .{})) {
        self.sleep_timer +%= 1;
        if (self.sleep_timer > 100) {
            self.sleep_timer = 100;
        }

        if (!self.theWorld().isMultiplayerWorld()) {
            if (!self.isInBed()) {
                oop.virtual(EntityPlayer, "wakeUpPlayer", self, .{ true, true, false });
            } else if (self.theWorld().isDaytime()) {
                oop.virtual(EntityPlayer, "wakeUpPlayer", self, .{ false, true, true });
            }
        }
    } else if (self.sleep_timer > 0) {
        self.sleep_timer +%= 1;
        if (self.sleep_timer >= 110) {
            self.sleep_timer = 0;
        }
    }

    oop.super(EntityPlayer, "onUpdate", self, .{});
    if (!self.theWorld().isMultiplayerWorld()) {
        if (self.crafting_inventory) |container| {
            if (!oop.virtual(Container, "isUsableByPlayer", container, .{self})) {
                oop.virtual(EntityPlayer, "closeScreen", self, .{});
                self.crafting_inventory = self.inventory_slots;
            }
        }
    }

    self.field_20066_r = self.field_20063_u;
    self.field_20065_s = self.field_20062_v;
    self.field_20064_t = self.field_20061_w;
    const dx = e.pos_x - self.field_20063_u;
    const dy = e.pos_y - self.field_20062_v;
    const dz = e.pos_z - self.field_20061_w;
    const limit: f64 = 10.0;
    if (dx > limit) {
        self.field_20063_u = e.pos_x;
        self.field_20066_r = self.field_20063_u;
    }

    if (dz > limit) {
        self.field_20061_w = e.pos_z;
        self.field_20064_t = self.field_20061_w;
    }

    if (dy > limit) {
        self.field_20062_v = e.pos_y;
        self.field_20065_s = self.field_20062_v;
    }

    if (dx < -limit) {
        self.field_20063_u = e.pos_x;
        self.field_20066_r = self.field_20063_u;
    }

    if (dz < -limit) {
        self.field_20061_w = e.pos_z;
        self.field_20064_t = self.field_20061_w;
    }

    if (dy < -limit) {
        self.field_20062_v = e.pos_y;
        self.field_20065_s = self.field_20062_v;
    }

    self.field_20063_u += dx * 0.25;
    self.field_20061_w += dz * 0.25;
    self.field_20062_v += dy * 0.25;
    self.count(StatList.minutesPlayedStat, 1);
    if (e.riding_entity == null) {
        self.start_minecart_riding_coordinate = null;
    }
}

/// java: EntityPlayer.isMovementBlocked()Z
pub fn isMovementBlocked(self: *EntityPlayer) bool {
    return self.base.health <= 0 or oop.virtual(EntityLiving, "isPlayerSleeping", &self.base, .{});
}

/// java: EntityPlayer.closeScreen()V
pub fn closeScreen(self: *EntityPlayer) void {
    self.crafting_inventory = self.inventory_slots;
}

/// java: EntityPlayer.updateCloak()V (client only)
pub fn updateCloak(self: *EntityPlayer) void {
    const e = self.asEntity();
    const url = std.fmt.allocPrint(e.gpa, "http://s3.amazonaws.com/MinecraftCloaks/{s}.png", .{self.username}) catch @panic("OOM");
    if (self.player_cloak_url) |old| e.gpa.free(old);
    self.player_cloak_url = url;
    e.cloak_url = url;
}

/// java: EntityPlayer.updateRidden()V
pub fn updateRidden(self: *EntityPlayer) void {
    const e = self.asEntity();
    const x = e.pos_x;
    const y = e.pos_y;
    const z = e.pos_z;
    oop.super(EntityPlayer, "updateRidden", self, .{});
    self.field_775_e = self.field_774_f;
    self.field_774_f = 0.0;
    self.addMountedMovementStat(e.pos_x - x, e.pos_y - y, e.pos_z - z);
}

/// java: EntityPlayer.preparePlayerToSpawn()V (client only)
pub fn preparePlayerToSpawn(self: *EntityPlayer) void {
    self.base.base.y_offset = 1.62;
    self.setSize(0.6, 1.8);
    oop.super(EntityPlayer, "preparePlayerToSpawn", self, .{});
    self.base.health = 20;
    self.base.death_time = 0;
}

/// java: EntityPlayer.updatePlayerActionState()V
pub fn updatePlayerActionState(self: *EntityPlayer) void {
    if (self.is_swinging) {
        self.swing_progress_int +%= 1;
        if (self.swing_progress_int >= 8) {
            self.swing_progress_int = 0;
            self.is_swinging = false;
        }
    } else {
        self.swing_progress_int = 0;
    }

    self.base.swing_progress = @as(f32, @floatFromInt(self.swing_progress_int)) / 8.0;
}

/// java: EntityPlayer.onLivingUpdate()V
pub fn onLivingUpdate(self: *EntityPlayer) void {
    const e = self.asEntity();
    if (self.theWorld().difficulty_setting == 0 and self.base.health < 20 and java.int.irem(e.ticks_existed, 20) *% 12 == 0) {
        oop.virtual(EntityLiving, "heal", &self.base, .{1});
    }

    self.inventory.decrementAnimations();
    self.field_775_e = self.field_774_f;
    oop.super(EntityPlayer, "onLivingUpdate", self, .{});
    var bob = MathHelper.sqrtDouble(e.motion_x * e.motion_x + e.motion_z * e.motion_z);
    var tilt = @as(f32, @floatCast(java.StrictMath.atan(-e.motion_y * @as(f64, @as(f32, 0.2))))) * 15.0;
    if (bob > 0.1) {
        bob = 0.1;
    }

    if (!e.on_ground or self.base.health <= 0) {
        bob = 0.0;
    }

    if (e.on_ground or self.base.health <= 0) {
        tilt = 0.0;
    }

    self.field_774_f += (bob - self.field_774_f) * 0.4;
    self.base.field_9328_r += (tilt - self.base.field_9328_r) * 0.8;
    if (self.base.health > 0) {
        const world = self.theWorld();
        const near = world.getEntitiesWithinAABBExcludingEntity(e, e.bounding_box.expand(1.0, 0.0, 1.0));
        var i: usize = 0;
        // Java walks the world's own list, which a collision can refill under the loop.
        while (true) : (i += 1) {
            const live = if (world.hooks == null) world.field_1012_m.items else near;
            if (i >= live.len) break;
            const other = live[i];
            if (!other.is_dead) {
                self.collideWithPlayer(other);
            }
        }
    }
}

/// java: EntityPlayer.collideWithPlayer(LEntity;)V
fn collideWithPlayer(self: *EntityPlayer, other: *Entity) void {
    oop.virtual(Entity, "onCollideWithPlayer", other, .{self});
}

/// java: EntityPlayer.getScore()I (client only)
pub fn getScore(self: *EntityPlayer) i32 {
    return self.score;
}

/// java: EntityPlayer.onDeath(LEntity;)V
pub fn onDeath(self: *EntityPlayer, killer: ?*Entity) void {
    const e = self.asEntity();
    oop.super(EntityPlayer, "onDeath", self, .{killer});
    self.setSize(0.2, 0.2);
    self.setPosition(e.pos_x, e.pos_y, e.pos_z);
    e.motion_y = @as(f32, 0.1);
    if (std.mem.eql(u8, self.username, "Notch")) {
        var apple: ItemStack = .init(Items.id.appleRed, 1, 0);
        self.dropPlayerItemWithRandomChoice(&apple, true);
    }

    self.inventory.dropAllItems();
    if (killer != null) {
        e.motion_x = -MathHelper.cos((self.base.attacked_at_yaw + e.rotation_yaw) * pi_f / 180.0) * 0.1;
        e.motion_z = -MathHelper.sin((self.base.attacked_at_yaw + e.rotation_yaw) * pi_f / 180.0) * 0.1;
    } else {
        e.motion_z = 0.0;
        e.motion_x = 0.0;
    }

    e.y_offset = 0.1;
    self.count(StatList.deathsStat, 1);
}

/// java: EntityPlayer.addToPlayerScore(LEntity;I)V
pub fn addToPlayerScore(self: *EntityPlayer, victim: *Entity, amount: i32) void {
    self.score +%= amount;
    if (oop.instanceOf(EntityPlayer, victim)) {
        self.count(StatList.playerKillsStat, 1);
    } else {
        self.count(StatList.mobKillsStat, 1);
    }
}

/// java: EntityPlayer.dropCurrentItem()V
pub fn dropCurrentItem(self: *EntityPlayer) void {
    self.dropPlayerItemWithRandomChoice(self.inventory.decrStackSize(self.inventory.current_item, 1), false);
}

/// java: EntityPlayer.dropPlayerItem(LItemStack;)V
pub fn dropPlayerItem(self: *EntityPlayer, stack: ?*ItemStack) void {
    self.dropPlayerItemWithRandomChoice(stack, false);
}

/// java: EntityPlayer.dropPlayerItemWithRandomChoice(LItemStack;Z)V
pub fn dropPlayerItemWithRandomChoice(self: *EntityPlayer, stack_in: ?*ItemStack, random: bool) void {
    const stack = stack_in orelse return;
    if (self.drop_hook) |hook| return hook(self, stack, random);
    const e = self.asEntity();
    const eye = oop.virtual(Entity, "getEyeHeight", e, .{});
    const item = EntityItem.create(self.theWorld(), e.pos_x, e.pos_y - @as(f64, @as(f32, 0.3)) + @as(f64, eye), e.pos_z, stack.*);
    item.delay_before_can_pickup = 40;
    const dropped = &item.base;
    var speed: f32 = 0.1;
    if (random) {
        const strength = e.rand.nextFloat() * 0.5;
        const angle = e.rand.nextFloat() * pi_f * 2.0;
        dropped.motion_x = -MathHelper.sin(angle) * strength;
        dropped.motion_z = MathHelper.cos(angle) * strength;
        dropped.motion_y = @as(f32, 0.2);
    } else {
        speed = 0.3;
        dropped.motion_x = -MathHelper.sin(e.rotation_yaw / 180.0 * pi_f) * MathHelper.cos(e.rotation_pitch / 180.0 * pi_f) * speed;
        dropped.motion_z = MathHelper.cos(e.rotation_yaw / 180.0 * pi_f) * MathHelper.cos(e.rotation_pitch / 180.0 * pi_f) * speed;
        dropped.motion_y = -MathHelper.sin(e.rotation_pitch / 180.0 * pi_f) * speed + 0.1;
        speed = 0.02;
        const angle = e.rand.nextFloat() * pi_f * 2.0;
        speed *= e.rand.nextFloat();
        dropped.motion_x += java.Math.cos(@as(f64, angle)) * @as(f64, speed);
        const up = e.rand.nextFloat();
        const down = e.rand.nextFloat();
        dropped.motion_y += @as(f64, (up - down) * 0.1);
        dropped.motion_z += java.Math.sin(@as(f64, angle)) * @as(f64, speed);
    }

    oop.virtual(EntityPlayer, "joinEntityItemWithWorld", self, .{item});
    self.count(StatList.dropStat, 1);
}

/// java: EntityPlayer.joinEntityItemWithWorld(LEntityItem;)V
pub fn joinEntityItemWithWorld(self: *EntityPlayer, item: *EntityItem) void {
    _ = self.theWorld().entityJoinedWorld(&item.base);
}

/// java: EntityPlayer.getCurrentPlayerStrVsBlock(LBlock;)F
pub fn getCurrentPlayerStrVsBlock(self: *EntityPlayer, block: *Block) f32 {
    var strength = self.inventory.getStrVsBlock(block);
    if (self.asEntity().isInsideOfMaterial(Material.water)) {
        strength /= 5.0;
    }

    if (!self.base.base.on_ground) {
        strength /= 5.0;
    }

    return strength;
}

/// java: EntityPlayer.canHarvestBlock(LBlock;)Z
pub fn canHarvestBlock(self: *EntityPlayer, block: *Block) bool {
    return self.inventory.canHarvestBlock(block);
}

/// Fails where readFromNBT would throw in Java, for a file that may be broken. Ask before reading: the readers panic.
pub fn checkTags(tag: *NBTTagCompound) error{ OutOfMemory, ClassCast, IndexOutOfBounds }!void {
    const check = ChunkLoader.checkType;
    for ([_]struct { []const u8, NBTBase.Kind, usize }{ .{ "Pos", .double, 3 }, .{ "Motion", .double, 3 }, .{ "Rotation", .float, 2 } }) |numbers| {
        const key, const kind, const least = numbers;
        try check(tag, key, .list);
        const list = (try tag.getTagList(key)).tag_list.items;
        if (list.len < least) return error.IndexOutOfBounds;
        for (list[0..least])|number| if (number.kind != kind) return error.ClassCast;
    }
    for ([_]struct { []const u8, NBTBase.Kind }{
        .{ "FallDistance", .float }, .{ "Fire", .short },     .{ "Air", .short },       .{ "OnGround", .byte },
        .{ "Health", .short },       .{ "HurtTime", .short }, .{ "DeathTime", .short }, .{ "AttackTime", .short },
        .{ "Inventory", .list },     .{ "Dimension", .int },  .{ "Sleeping", .byte },   .{ "SleepTimer", .short },
    }) |value| try check(tag, value[0], value[1]);

    for ((try tag.getTagList("Inventory")).tag_list.items) |entry| {
        if (entry.kind != .compound) return error.ClassCast;
        const stack = oop.cast(NBTTagCompound, entry);
        for ([_]struct { []const u8, NBTBase.Kind }{ .{ "Slot", .byte }, .{ "id", .short }, .{ "Count", .byte }, .{ "Damage", .short } }) |value| {
            try check(stack, value[0], value[1]);
        }
        const id = stack.getShort("id");
        if (id < 0 or id >= Item.itemsList.len) return error.IndexOutOfBounds;
    }

    const spawn = [_][]const u8{ "SpawnX", "SpawnY", "SpawnZ" };
    for (spawn) |key| if (!tag.hasKey(key)) return;
    for (spawn) |key| try check(tag, key, .int);
}

/// java: EntityPlayer.readEntityFromNBT(LNBTTagCompound;)V
pub fn readEntityFromNBT(self: *EntityPlayer, tag: *NBTTagCompound) void {
    oop.super(EntityPlayer, "readEntityFromNBT", self, .{tag});
    const list = tag.getTagList("Inventory") catch @panic("OOM");
    self.inventory.readFromNBT(list);
    self.dimension = tag.getInteger("Dimension");
    self.sleeping = tag.getBoolean("Sleeping");
    self.sleep_timer = tag.getShort("SleepTimer");
    if (self.sleeping) {
        const e = self.asEntity();
        self.bed_chunk_coordinates = .init(MathHelper.floorDouble(e.pos_x), MathHelper.floorDouble(e.pos_y), MathHelper.floorDouble(e.pos_z));
        oop.virtual(EntityPlayer, "wakeUpPlayer", self, .{ true, true, false });
    }

    if (tag.hasKey("SpawnX") and tag.hasKey("SpawnY") and tag.hasKey("SpawnZ")) {
        self.player_spawn_coordinate = .init(tag.getInteger("SpawnX"), tag.getInteger("SpawnY"), tag.getInteger("SpawnZ"));
    }
}

/// java: EntityPlayer.writeEntityToNBT(LNBTTagCompound;)V
pub fn writeEntityToNBT(self: *EntityPlayer, tag: *NBTTagCompound) void {
    oop.super(EntityPlayer, "writeEntityToNBT", self, .{tag});
    const list = NBTTagList.init(tag.base.gpa) catch @panic("OOM");
    tag.setTag("Inventory", &self.inventory.writeToNBT(list).base) catch @panic("OOM");
    tag.setInteger("Dimension", self.dimension) catch @panic("OOM");
    tag.setBoolean("Sleeping", self.sleeping) catch @panic("OOM");
    tag.setShort("SleepTimer", @truncate(self.sleep_timer)) catch @panic("OOM");
    if (self.player_spawn_coordinate) |spawn| {
        tag.setInteger("SpawnX", spawn.x) catch @panic("OOM");
        tag.setInteger("SpawnY", spawn.y) catch @panic("OOM");
        tag.setInteger("SpawnZ", spawn.z) catch @panic("OOM");
    }
}

/// java: EntityPlayer.displayGUIChest(LIInventory;)V
pub fn displayGUIChest(self: *EntityPlayer, inventory: ?IInventory) void {
    if (self.chest_gui_hook) |hook| hook(self, inventory);
}

/// java: EntityPlayer.displayWorkbenchGUI(III)V
pub fn displayWorkbenchGUI(_: *EntityPlayer, _: i32, _: i32, _: i32) void {}

/// java: EntityPlayer.onItemPickup(LEntity;I)V
pub fn onItemPickup(_: *EntityPlayer, _: *Entity, _: i32) void {}

/// java: EntityPlayer.getEyeHeight()F
pub fn getEyeHeight(_: *EntityPlayer) f32 {
    return 0.12;
}

/// java: EntityPlayer.resetHeight()V
pub fn resetHeight(self: *EntityPlayer) void {
    self.base.base.y_offset = 1.62;
}

/// java: EntityPlayer.attackEntityFrom(LEntity;I)Z
pub fn attackEntityFrom(self: *EntityPlayer, attacker: ?*Entity, damage_in: i32) bool {
    var damage = damage_in;
    self.base.entity_age = 0;
    if (self.base.health <= 0) return false;

    if (oop.virtual(EntityLiving, "isPlayerSleeping", &self.base, .{}) and !self.theWorld().isMultiplayerWorld()) {
        oop.virtual(EntityPlayer, "wakeUpPlayer", self, .{ true, true, false });
    }

    if (attacker) |by| {
        if (oop.instanceOf(EntityMob, by) or oop.instanceOf(EntityArrow, by)) {
            if (self.theWorld().difficulty_setting == 0) {
                damage = 0;
            }

            if (self.theWorld().difficulty_setting == 1) {
                damage = java.int.idiv(damage, 3) +% 1;
            }

            if (self.theWorld().difficulty_setting == 3) {
                damage = java.int.idiv(damage *% 3, 2);
            }
        }
    }

    if (damage == 0) return false;

    var source = attacker;
    if (attacker) |by| {
        if (oop.instanceOf(EntityArrow, by)) {
            if (oop.cast(EntityArrow, by).owner) |shooter| source = &shooter.base;
        }
    }

    if (source) |by| {
        if (oop.instanceOf(EntityLiving, by)) {
            self.alertWolves(oop.cast(EntityLiving, by), false);
        }
    }

    self.count(StatList.damageTakenStat, damage);
    return oop.super(EntityPlayer, "attackEntityFrom", self, .{ attacker, damage });
}

/// java: EntityPlayer.func_27025_G()Z
pub fn func_27025_G(_: *EntityPlayer) bool {
    return false;
}

/// java: EntityPlayer.alertWolves(LEntityLiving;Z)V
pub fn alertWolves(self: *EntityPlayer, target: *EntityLiving, skip_sitting: bool) void {
    const prey = &target.base;
    if (oop.instanceOf(EntityCreeper, prey) or oop.instanceOf(EntityGhast, prey)) return;

    if (oop.instanceOf(EntityWolf, prey)) {
        const wolf = oop.cast(EntityWolf, prey);
        if (wolf.isWolfTamed() and std.mem.eql(u8, self.username, wolf.getWolfOwner())) {
            return;
        }
    }

    // The dedicated server's player overrides it.
    if (oop.instanceOf(EntityPlayer, prey) and !oop.virtual(EntityPlayer, "func_27025_G", self, .{})) return;

    const e = self.asEntity();
    const world = self.theWorld();
    const box = AxisAlignedBB.getBoundingBoxFromPool(e.pos_x, e.pos_y, e.pos_z, e.pos_x + 1.0, e.pos_y + 1.0, e.pos_z + 1.0).expand(16.0, 4.0, 16.0);
    const wolves = world.getEntitiesWithinAABB(EntityWolf, box);
    defer world.gpa.free(wolves);
    for (wolves) |found| {
        const wolf = oop.cast(EntityWolf, found);
        const creature = oop.cast(EntityCreature, found);
        if (!wolf.isWolfTamed()) continue;
        if (creature.getTarget() != null) continue;
        if (!std.mem.eql(u8, self.username, wolf.getWolfOwner())) continue;
        if (skip_sitting and wolf.isWolfSitting()) continue;

        wolf.setWolfSitting(false);
        creature.setTarget(prey);
    }
}

/// java: EntityPlayer.damageEntity(I)V
pub fn damageEntity(self: *EntityPlayer, damage_in: i32) void {
    const armor = 25 -% self.inventory.getTotalArmorValue();
    const total = damage_in *% armor +% self.damage_remainder;
    self.inventory.damageArmor(damage_in);
    const damage = java.int.idiv(total, 25);
    self.damage_remainder = java.int.irem(total, 25);
    oop.super(EntityPlayer, "damageEntity", self, .{damage});
}

/// java: EntityPlayer.displayGUIFurnace(LTileEntityFurnace;)V
pub fn displayGUIFurnace(_: *EntityPlayer, _: *TileEntityFurnace) void {}

/// java: EntityPlayer.displayGUIDispenser(LTileEntityDispenser;)V
pub fn displayGUIDispenser(_: *EntityPlayer, _: *TileEntityDispenser) void {}

/// java: EntityPlayer.displayGUIEditSign(LTileEntitySign;)V
pub fn displayGUIEditSign(_: *EntityPlayer, _: *TileEntitySign) void {}

/// java: EntityPlayer.useCurrentItemOnEntity(LEntity;)V
pub fn useCurrentItemOnEntity(self: *EntityPlayer, target: *Entity) void {
    if (!oop.virtual(Entity, "interact", target, .{self})) {
        const held = self.getCurrentEquippedItem();
        if (held) |stack| {
            if (oop.instanceOf(EntityLiving, target)) {
                stack.useItemOnEntity(oop.cast(EntityLiving, target));
                if (stack.stack_size <= 0) {
                    stack.func_1097_a(self);
                    self.destroyCurrentEquippedItem();
                }
            }
        }
    }
}

/// java: EntityPlayer.getCurrentEquippedItem()LItemStack;
pub fn getCurrentEquippedItem(self: *EntityPlayer) ?*ItemStack {
    return self.inventory.getCurrentItem();
}

/// java: EntityPlayer.destroyCurrentEquippedItem()V
pub fn destroyCurrentEquippedItem(self: *EntityPlayer) void {
    self.inventory.setInventorySlotContents(self.inventory.current_item, null);
}

/// java: EntityPlayer.getYOffset()D
pub fn getYOffset(self: *EntityPlayer) f64 {
    return @as(f64, self.base.base.y_offset - 0.5);
}

/// java: EntityPlayer.swingItem()V
pub fn swingItem(self: *EntityPlayer) void {
    self.swing_progress_int = -1;
    self.is_swinging = true;
}

/// java: EntityPlayer.attackTargetEntityWithCurrentItem(LEntity;)V
pub fn attackTargetEntityWithCurrentItem(self: *EntityPlayer, target: *Entity) void {
    var damage = self.inventory.getDamageVsEntity(target);
    if (damage > 0) {
        if (self.base.base.motion_y < 0.0) {
            damage +%= 1;
        }

        _ = oop.virtual(Entity, "attackEntityFrom", target, .{ self.asEntity(), damage });
        if (self.getCurrentEquippedItem()) |stack| {
            if (oop.instanceOf(EntityLiving, target)) {
                stack.hitEntity(oop.cast(EntityLiving, target), self);
                if (stack.stack_size <= 0) {
                    stack.func_1097_a(self);
                    self.destroyCurrentEquippedItem();
                }
            }
        }

        if (oop.instanceOf(EntityLiving, target)) {
            if (oop.virtual(Entity, "isEntityAlive", target, .{})) {
                self.alertWolves(oop.cast(EntityLiving, target), true);
            }

            self.count(StatList.damageDealtStat, damage);
        }
    }
}

/// java: EntityPlayer.respawnPlayer()V (client only)
pub fn respawnPlayer(_: *EntityPlayer) void {}

/// java: EntityPlayer.onItemStackChanged(LItemStack;)V
pub fn onItemStackChanged(self: *EntityPlayer, stack: ?*ItemStack) void {
    if (self.item_changed_hook) |hook| hook(self, stack);
}

/// java: EntityPlayer.setEntityDead()V
pub fn setEntityDead(self: *EntityPlayer) void {
    oop.super(EntityPlayer, "setEntityDead", self, .{});
    oop.virtual(Container, "onCraftGuiClosed", self.inventory_slots.?, .{self});
    if (self.crafting_inventory) |container| {
        oop.virtual(Container, "onCraftGuiClosed", container, .{self});
    }
}

/// java: EntityPlayer.isEntityInsideOpaqueBlock()Z
pub fn isEntityInsideOpaqueBlock(self: *EntityPlayer) bool {
    return !self.sleeping and oop.super(EntityPlayer, "isEntityInsideOpaqueBlock", self, .{});
}

/// java: EntityPlayer.sleepInBedAt(III)LEnumStatus;
pub fn sleepInBedAt(self: *EntityPlayer, x: i32, y: i32, z: i32) EnumStatus {
    const e = self.asEntity();
    const world = self.theWorld();
    if (!world.isMultiplayerWorld()) {
        if (oop.virtual(EntityLiving, "isPlayerSleeping", &self.base, .{}) or !oop.virtual(Entity, "isEntityAlive", e, .{})) {
            return .other_problem;
        }

        if (world.worldProvider().is_nether) return .not_possible_here;
        if (world.isDaytime()) return .not_possible_now;

        if (java.Math.abs(e.pos_x - @as(f64, @floatFromInt(x))) > 3.0 or java.Math.abs(e.pos_y - @as(f64, @floatFromInt(y))) > 2.0 or java.Math.abs(e.pos_z - @as(f64, @floatFromInt(z))) > 3.0) {
            return .too_far_away;
        }
    }

    self.setSize(0.2, 0.2);
    e.y_offset = 0.2;
    const top = @as(f32, @floatFromInt(y)) + 15.0 / 16.0;
    if (world.blockExists(x, y, z)) {
        const dir = BlockBed.getDirectionFromMetadata(world.getBlockMetadata(x, y, z));
        var off_x: f32 = 0.5;
        var off_z: f32 = 0.5;
        switch (dir) {
            0 => off_z = 0.9,
            1 => off_x = 0.1,
            2 => off_z = 0.1,
            3 => off_x = 0.9,
            else => {},
        }

        self.func_22052_e(dir);
        self.setPosition(@as(f32, @floatFromInt(x)) + off_x, top, @as(f32, @floatFromInt(z)) + off_z);
    } else {
        self.setPosition(@as(f32, @floatFromInt(x)) + 0.5, top, @as(f32, @floatFromInt(z)) + 0.5);
    }

    self.sleeping = true;
    self.sleep_timer = 0;
    self.bed_chunk_coordinates = .init(x, y, z);
    e.motion_y = 0.0;
    e.motion_z = 0.0;
    e.motion_x = 0.0;
    if (!world.isMultiplayerWorld()) {
        world.updateAllPlayersSleepingFlag();
    }

    return .ok;
}

/// java: EntityPlayer.func_22052_e(I)V
fn func_22052_e(self: *EntityPlayer, dir: i32) void {
    self.field_22063_x = 0.0;
    self.field_22061_z = 0.0;
    switch (dir) {
        0 => self.field_22061_z = -1.8,
        1 => self.field_22063_x = 1.8,
        2 => self.field_22061_z = 1.8,
        3 => self.field_22063_x = -1.8,
        else => {},
    }
}

/// java: EntityPlayer.wakeUpPlayer(ZZZ)V
pub fn wakeUpPlayer(self: *EntityPlayer, reset_timer: bool, update_flag: bool, set_spawn: bool) void {
    self.setSize(0.6, 1.8);
    oop.virtual(EntityPlayer, "resetHeight", self, .{});
    if (self.bed_chunk_coordinates) |at| {
        const world = self.theWorld();
        if (world.getBlockId(at.x, at.y, at.z) == Blocks.id.blockBed) {
            BlockBed.setBedOccupied(world, at.x, at.y, at.z, false);
            const free = BlockBed.getNearestEmptyChunkCoordinates(world, at.x, at.y, at.z, 0) orelse ChunkCoordinates.init(at.x, at.y +% 1, at.z);
            self.setPosition(@as(f32, @floatFromInt(free.x)) + 0.5, @as(f32, @floatFromInt(free.y)) + self.base.base.y_offset + 0.1, @as(f32, @floatFromInt(free.z)) + 0.5);
        }
    }

    self.sleeping = false;
    if (!self.theWorld().isMultiplayerWorld() and update_flag) {
        self.theWorld().updateAllPlayersSleepingFlag();
    }

    if (reset_timer) {
        self.sleep_timer = 0;
    } else {
        self.sleep_timer = 100;
    }

    if (set_spawn) {
        self.setPlayerSpawnCoordinate(self.bed_chunk_coordinates);
    }
}

/// java: EntityPlayer.isInBed()Z
fn isInBed(self: *EntityPlayer) bool {
    const at = self.bed_chunk_coordinates.?;
    return self.theWorld().getBlockId(at.x, at.y, at.z) == Blocks.id.blockBed;
}

/// java: EntityPlayer.func_25060_a(LWorld;LChunkCoordinates;)LChunkCoordinates;
pub fn func_25060_a(world: *World, at: ChunkCoordinates) !?ChunkCoordinates {
    const provider = world.getIChunkProvider().?;
    _ = try provider.prepareChunk(world.gpa, (at.x -% 3) >> 4, (at.z -% 3) >> 4);
    _ = try provider.prepareChunk(world.gpa, (at.x +% 3) >> 4, (at.z -% 3) >> 4);
    _ = try provider.prepareChunk(world.gpa, (at.x -% 3) >> 4, (at.z +% 3) >> 4);
    _ = try provider.prepareChunk(world.gpa, (at.x +% 3) >> 4, (at.z +% 3) >> 4);
    if (world.getBlockId(at.x, at.y, at.z) != Blocks.id.blockBed) return null;
    return BlockBed.getNearestEmptyChunkCoordinates(world, at.x, at.y, at.z, 0);
}

/// java: EntityPlayer.getBedOrientationInDegrees()F (client only)
pub fn getBedOrientationInDegrees(self: *EntityPlayer) f32 {
    if (self.bed_chunk_coordinates) |at| {
        const meta = self.theWorld().getBlockMetadata(at.x, at.y, at.z);
        switch (BlockBed.getDirectionFromMetadata(meta)) {
            0 => return 90.0,
            1 => return 0.0,
            2 => return 270.0,
            3 => return 180.0,
            else => {},
        }
    }

    return 0.0;
}

/// java: EntityPlayer.isPlayerSleeping()Z
pub fn isPlayerSleeping(self: *EntityPlayer) bool {
    return self.sleeping;
}

/// java: EntityPlayer.isPlayerFullyAsleep()Z
pub fn isPlayerFullyAsleep(self: *EntityPlayer) bool {
    return self.sleeping and self.sleep_timer >= 100;
}

/// java: EntityPlayer.func_22060_M()I (client only)
pub fn func_22060_M(self: *EntityPlayer) i32 {
    return self.sleep_timer;
}

/// java: EntityPlayer.addChatMessage(Ljava/lang/String;)V
pub fn addChatMessage(_: *EntityPlayer, _: []const u8) void {}

/// java: EntityPlayer.getPlayerSpawnCoordinate()LChunkCoordinates;
pub fn getPlayerSpawnCoordinate(self: *EntityPlayer) ?ChunkCoordinates {
    return self.player_spawn_coordinate;
}

/// java: EntityPlayer.setPlayerSpawnCoordinate(LChunkCoordinates;)V
pub fn setPlayerSpawnCoordinate(self: *EntityPlayer, at: ?ChunkCoordinates) void {
    if (at) |found| {
        self.player_spawn_coordinate = .initCopy(found);
    } else {
        self.player_spawn_coordinate = null;
    }
}

/// java: EntityPlayer.triggerAchievement(LStatBase;)V
pub fn triggerAchievement(self: *EntityPlayer, achievement: ?*StatBase) void {
    self.count(achievement, 1);
}

/// java: EntityPlayer.addStat(LStatBase;I)V
pub fn addStat(self: *EntityPlayer, found: ?*StatBase, amount: i32) void {
    if (self.stat_hook) |hook| hook(self, found, amount);
}

/// java: EntityPlayer.jump()V
pub fn jump(self: *EntityPlayer) void {
    oop.super(EntityPlayer, "jump", self, .{});
    self.count(StatList.jumpStat, 1);
}

/// java: EntityPlayer.moveEntityWithHeading(FF)V
pub fn moveEntityWithHeading(self: *EntityPlayer, strafe: f32, forward: f32) void {
    const e = self.asEntity();
    const x = e.pos_x;
    const y = e.pos_y;
    const z = e.pos_z;
    oop.super(EntityPlayer, "moveEntityWithHeading", self, .{ strafe, forward });
    self.addMovementStat(e.pos_x - x, e.pos_y - y, e.pos_z - z);
}

fn centimetres(length: f32) i32 {
    return java.Math.roundf(length * 100.0);
}

/// java: EntityPlayer.addMovementStat(DDD)V
fn addMovementStat(self: *EntityPlayer, dx: f64, dy: f64, dz: f64) void {
    const e = self.asEntity();
    if (e.riding_entity == null) {
        if (e.isInsideOfMaterial(Material.water)) {
            const moved = centimetres(MathHelper.sqrtDouble(dx * dx + dy * dy + dz * dz));
            if (moved > 0) {
                self.count(StatList.distanceDoveStat, moved);
            }
        } else if (oop.virtual(Entity, "isInWater", e, .{})) {
            const moved = centimetres(MathHelper.sqrtDouble(dx * dx + dz * dz));
            if (moved > 0) {
                self.count(StatList.distanceSwumStat, moved);
            }
        } else if (self.base.isOnLadder()) {
            if (dy > 0.0) {
                self.count(StatList.distanceClimbedStat, java.int.l2i(java.Math.round(dy * 100.0)));
            }
        } else if (e.on_ground) {
            const moved = centimetres(MathHelper.sqrtDouble(dx * dx + dz * dz));
            if (moved > 0) {
                self.count(StatList.distanceWalkedStat, moved);
            }
        } else {
            const moved = centimetres(MathHelper.sqrtDouble(dx * dx + dz * dz));
            if (moved > 25) {
                self.count(StatList.distanceFlownStat, moved);
            }
        }
    }
}

/// java: EntityPlayer.addMountedMovementStat(DDD)V
fn addMountedMovementStat(self: *EntityPlayer, dx: f64, dy: f64, dz: f64) void {
    const e = self.asEntity();
    if (e.riding_entity) |mount| {
        const moved = centimetres(MathHelper.sqrtDouble(dx * dx + dy * dy + dz * dz));
        if (moved > 0) {
            if (oop.instanceOf(EntityMinecart, mount)) {
                self.count(StatList.distanceByMinecartStat, moved);
                const x = MathHelper.floorDouble(e.pos_x);
                const y = MathHelper.floorDouble(e.pos_y);
                const z = MathHelper.floorDouble(e.pos_z);
                if (self.start_minecart_riding_coordinate) |start| {
                    if (start.getSqDistanceTo(x, y, z) >= 1000.0) {
                        self.count(stat(AchievementList.onARail), 1);
                    }
                } else {
                    self.start_minecart_riding_coordinate = .init(x, y, z);
                }
            } else if (oop.instanceOf(EntityBoat, mount)) {
                self.count(StatList.distanceByBoatStat, moved);
            } else if (oop.instanceOf(EntityPig, mount)) {
                self.count(StatList.distanceByPigStat, moved);
            }
        }
    }
}

/// java: EntityPlayer.fall(F)V
pub fn fall(self: *EntityPlayer, distance: f32) void {
    if (distance >= 2.0) {
        self.count(StatList.distanceFallenStat, java.int.l2i(java.Math.round(@as(f64, distance) * 100.0)));
    }

    oop.super(EntityPlayer, "fall", self, .{distance});
}

/// java: EntityPlayer.onKillEntity(LEntityLiving;)V
pub fn onKillEntity(self: *EntityPlayer, victim: *EntityLiving) void {
    if (oop.instanceOf(EntityMob, &victim.base)) {
        oop.virtual(EntityPlayer, "triggerAchievement", self, .{stat(AchievementList.killEnemy)});
    }
}

/// java: EntityPlayer.getItemIcon(LItemStack;)I (client only)
pub fn getItemIcon(self: *EntityPlayer, stack: *ItemStack) i32 {
    var icon = oop.super(EntityPlayer, "getItemIcon", self, .{stack});
    if (stack.item_id == Items.id.fishingRod and self.fish_entity != null) {
        icon = stack.getIconIndex() +% 16;
    }

    return icon;
}

/// java: EntityPlayer.setInPortal()V
pub fn setInPortal(self: *EntityPlayer) void {
    if (self.time_until_portal > 0) {
        self.time_until_portal = 10;
    } else {
        self.in_portal = true;
    }
}
