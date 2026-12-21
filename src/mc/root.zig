const std = @import("std");

pub const side = @import("mc_options").side;

pub const AxisAlignedBB = @import("util/AxisAlignedBB.zig");
pub const Block = @import("block/Block.zig");
pub const BlockCactus = @import("block/BlockCactus.zig");
pub const Blocks = @import("block/Blocks.zig");
pub const ChatAllowedCharacters = @import("misc/ChatAllowedCharacters.zig");
pub const ChunkCoordinates = @import("util/ChunkCoordinates.zig");
pub const ChunkCoordIntPair = @import("util/ChunkCoordIntPair.zig");
pub const ChunkPosition = @import("util/ChunkPosition.zig");
pub const CompressedStreamTools = @import("misc/CompressedStreamTools.zig");
pub const DataWatcher = @import("util/DataWatcher.zig");
pub const EntityItem = @import("entity/EntityItem.zig");
pub const EntityPlayer = @import("entity/EntityPlayer.zig");
pub const Entity = @import("entity/Entity.zig");
pub const EntityLiving = @import("entity/EntityLiving.zig");
pub const EnumArt = @import("util/EnumArt.zig").EnumArt;
pub const EnumMobType = @import("util/EnumMobType.zig").EnumMobType;
pub const EnumMovingObjectType = @import("util/EnumMovingObjectType.zig").EnumMovingObjectType;
pub const EnumSkyBlock = @import("util/EnumSkyBlock.zig").EnumSkyBlock;
pub const EnumStatus = @import("util/EnumStatus.zig").EnumStatus;
pub const EnumToolMaterial = @import("util/EnumToolMaterial.zig").EnumToolMaterial;
pub const IAnimals = @import("entity/IAnimals.zig");
pub const IBlockAccess = @import("world/IBlockAccess.zig");
pub const ICrafting = @import("item/ICrafting.zig");
pub const IInventory = @import("item/IInventory.zig");
pub const IMob = @import("entity/IMob.zig");
pub const IProgressUpdate = @import("util/IProgressUpdate.zig");
pub const IRecipe = @import("item/IRecipe.zig");
pub const IWorldAccess = @import("world/IWorldAccess.zig");
pub const Item = @import("item/Item.zig");
pub const Items = @import("item/Items.zig");
pub const ItemStack = @import("item/ItemStack.zig");
pub const MapColor = @import("block/MapColor.zig");
pub const Material = @import("block/Material.zig");
pub const MaterialLiquid = @import("block/MaterialLiquid.zig");
pub const MaterialLogic = @import("block/MaterialLogic.zig");
pub const MaterialPortal = @import("block/MaterialPortal.zig");
pub const MaterialTransparent = @import("block/MaterialTransparent.zig");
pub const MathHelper = @import("util/MathHelper.zig");
pub const MCHash = @import("util/MCHash.zig");
pub const MCHashEntry = @import("util/MCHashEntry.zig");
pub const MovingObjectPosition = @import("util/MovingObjectPosition.zig");
pub const NBTBase = @import("nbt/NBTBase.zig");
pub const NBTTagByte = @import("nbt/NBTTagByte.zig");
pub const NBTTagByteArray = @import("nbt/NBTTagByteArray.zig");
pub const NBTTagCompound = @import("nbt/NBTTagCompound.zig");
pub const NBTTagDouble = @import("nbt/NBTTagDouble.zig");
pub const NBTTagEnd = @import("nbt/NBTTagEnd.zig");
pub const NBTTagFloat = @import("nbt/NBTTagFloat.zig");
pub const NBTTagInt = @import("nbt/NBTTagInt.zig");
pub const NBTTagList = @import("nbt/NBTTagList.zig");
pub const NBTTagLong = @import("nbt/NBTTagLong.zig");
pub const NBTTagShort = @import("nbt/NBTTagShort.zig");
pub const NBTTagString = @import("nbt/NBTTagString.zig");
pub const NextTickListEntry = @import("util/NextTickListEntry.zig");
pub const NibbleArray = @import("util/NibbleArray.zig");
pub const PistonBlockTextures = @import("util/PistonBlockTextures.zig");
pub const PlayerHash = @import("util/PlayerHash.zig");
pub const PlayerHashEntry = @import("util/PlayerHashEntry.zig");
pub const RedstoneUpdateInfo = @import("util/RedstoneUpdateInfo.zig");
pub const StatCollector = @import("misc/StatCollector.zig");
pub const StepSound = @import("block/StepSound.zig");
pub const StepSoundSand = @import("block/StepSoundSand.zig");
pub const StepSoundStone = @import("block/StepSoundStone.zig");
pub const StringTranslate = @import("misc/StringTranslate.zig");
pub const Vec3D = @import("util/Vec3D.zig");
pub const World = @import("world/World.zig");
pub const WatchableObject = @import("util/WatchableObject.zig");

test {
    inline for (comptime std.meta.declarations(@This())) |name| {
        const value = @field(@This(), name);
        if (@TypeOf(value) == type) std.testing.refAllDecls(value);
    }
}
