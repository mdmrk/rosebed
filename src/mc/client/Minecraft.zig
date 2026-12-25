const std = @import("std");
const builtin = @import("builtin");

const java = @import("java");

const Blocks = @import("../block/Blocks.zig");
const InventoryPlayer = @import("../entity/InventoryPlayer.zig");
const IInventory = @import("../item/IInventory.zig");
const TileEntityFurnace = @import("../block/TileEntityFurnace.zig");
const TileEntityDispenser = @import("../block/TileEntityDispenser.zig");
const TileEntitySign = @import("../block/TileEntitySign.zig");
const Entity = @import("../entity/Entity.zig");
const EntityPlayer = @import("../entity/EntityPlayer.zig");
const AchievementList = @import("../stats/AchievementList.zig");
const StatFileWriter = @import("../stats/StatFileWriter.zig");
const StatList = @import("../stats/StatList.zig");
const StatStringFormatKeyInv = @import("../stats/StatStringFormatKeyInv.zig");
const AxisAlignedBB = @import("../util/AxisAlignedBB.zig");
const ChunkCoordinates = @import("../util/ChunkCoordinates.zig");
const IProgressUpdate = @import("../util/IProgressUpdate.zig");
const MathHelper = @import("../util/MathHelper.zig");
const Vec3D = @import("../util/Vec3D.zig");
const ChunkProviderLoadOrGenerate = @import("../world/ChunkProviderLoadOrGenerate.zig");
const IChunkProvider = @import("../world/IChunkProvider.zig");
const ISaveFormat = @import("../world/ISaveFormat.zig");
const SaveConverterMcRegion = @import("../world/SaveConverterMcRegion.zig");
const Teleporter = @import("../world/Teleporter.zig");
const World = @import("../world/World.zig");
const WorldProvider = @import("../world/WorldProvider.zig");
const GameSettings = @import("GameSettings.zig");
const LoadingScreenRenderer = @import("LoadingScreenRenderer.zig");
const MouseHelper = @import("MouseHelper.zig");
const MovementInputFromOptions = @import("MovementInputFromOptions.zig");
const PlayerController = @import("PlayerController.zig");
const ScaledResolution = @import("ScaledResolution.zig");
const ScreenShotHelper = @import("ScreenShotHelper.zig");
const Session = @import("Session.zig");
const SoundManager = @import("SoundManager.zig");
const TexturePackBase = @import("TexturePackBase.zig");
const TexturePackList = @import("TexturePackList.zig");
const Timer = @import("Timer.zig");

const oop = java.oop;
const int = java.int;

const Minecraft = @This();

pub var field_28006_b: []u8 = &.{};
pub var the_minecraft: ?*Minecraft = null;
pub var frame_times: [512]i64 = @splat(0);
pub var tick_times: [512]i64 = @splat(0);
pub var num_recorded_frame_times: i32 = 0;
pub var has_paid_check_time: i64 = 0;
var minecraft_dir: ?[]const u8 = null;

// What Java reads from System.getProperty and System.getenv. The entry point sets them.
pub var os_name: []const u8 = switch (builtin.os.tag) {
    .windows => "Windows",
    .macos => "Mac OS X",
    else => "Linux",
};
pub var user_home: []const u8 = ".";
pub var app_data: ?[]const u8 = null;
// What Calendar.getInstance() gets from the time zone.
pub var utc_offset_seconds: i64 = 0;

pub var lwjgl: Lwjgl = .{};

gpa: std.mem.Allocator = std.heap.smp_allocator,
io: std.Io = undefined,
player_controller: ?*PlayerController = null,
fullscreen: bool = false,
has_crashed: bool = false,
display_width: i32 = 0,
display_height: i32 = 0,
gl_capabilities: ?OpenGlCapsChecker = null,
timer: Timer = undefined,
the_world: ?*World = null,
render_global: RenderGlobal = .{},
the_player: ?*EntityPlayer = null,
render_view_entity: ?*EntityPlayer = null,
effect_renderer: EffectRenderer = .{},
session: ?*Session = null,
minecraft_uri: []const u8 = "",
mc_canvas: ?*MouseHelper.Component = null,
hide_quit_button: bool = true,
is_game_paused: bool = false,
render_engine: RenderEngine = .{},
texture_effects: ?*TextureEffects = null,
font_renderer: FontRenderer = .{},
current_screen: ?*GuiScreen = null,
// One instance of each screen that is not ported, so that no one has to free them.
stub_screens: std.EnumArray(GuiScreen.Screen, GuiScreen) = .initFill(.{}),
loading_screen: *LoadingScreenRenderer = undefined,
entity_renderer: EntityRenderer = .{},
download_resources_thread: ?ThreadDownloadResources = null,
ticks_ran: i32 = 0,
left_click_counter: i32 = 0,
temp_display_width: i32 = 0,
temp_display_height: i32 = 0,
gui_achievement: GuiAchievement = .{},
ingame_gui: GuiIngame = .{},
skip_render_world: bool = false,
object_mouse_over: ?@import("../util/MovingObjectPosition.zig") = null,
game_settings: *GameSettings = undefined,
mc_applet: ?*MinecraftApplet = null,
snd_manager: *SoundManager = undefined,
mouse_helper: MouseHelper = undefined,
texture_pack_list: *TexturePackList = undefined,
mc_data_dir: []const u8 = "",
save_converter: ?*SaveConverterMcRegion = null,
save_loader: ?ISaveFormat = null,
stat_file_writer: *StatFileWriter = undefined,
key_inv_format: StatStringFormatKeyInv = undefined,
server_name: ?[]const u8 = null,
server_port: i32 = 0,
running: bool = true,
debug: []const u8 = "",
debug_buffer: [96]u8 = undefined,
is_taking_screenshot: bool = false,
prev_frame_time: i64 = -1,
in_game_has_focus: bool = false,
mouse_ticks_ran: i32 = 0,
is_raining: bool = false,
system_time: i64 = 0,
join_player_counter: i32 = 0,
// The abstract displayUnexpectedThrowable, which MinecraftImpl provides.
/// java: MinecraftImpl.displayUnexpectedThrowable(LUnexpectedThrowable;)V
display_unexpected_throwable: ?*const fn (*Minecraft, UnexpectedThrowable) void = null,
/// What a Java subclass's displayGuiScreen does instead (a test's).
display_gui_screen_override: ?*const fn (*Minecraft, ?*GuiScreen) anyerror!void = null,
download_terrain: ?GuiDownloadTerrain = null,
error_screen: ?GuiErrorScreen = null,
conflict_warning: ?GuiConflictWarning = null,
connect_failed: ?GuiConnectFailed = null,
controls: ?GuiControls = null,
video_settings: ?GuiVideoSettings = null,
main_menu: ?GuiMainMenu = null,
ingame_menu: ?GuiIngameMenu = null,
multiplayer: ?GuiMultiplayer = null,
stats_screen: ?GuiStats = null,
texture_packs: ?GuiTexturePacks = null,
achievements: ?GuiAchievements = null,
options_screen: ?GuiOptions = null,
chat: ?GuiChat = null,
sleep_mp: ?GuiSleepMP = null,
player_screens: [2]?PlayerScreen = @splat(null),
// The connecting thread holds it, so it has its own memory.
connecting: ?*GuiConnecting = null,
create_world: ?GuiCreateWorld = null,
select_world: ?GuiSelectWorld = null,
rename_world: ?GuiRenameWorld = null,
yes_no: ?GuiYesNo = null,
game_over: ?GuiGameOver = null,
/// What a Java subclass's changeWorld does instead (a test's).
change_world_override: ?*const fn (*Minecraft, ?*World, []const u8, ?*EntityPlayer) anyerror!void = null,
/// What a Java subclass's startWorld does instead (a test's).
start_world_override: ?*const fn (*Minecraft, []const u8, []const u8, i64) anyerror!void = null,

/// The LWJGL calls this class and MouseHelper make, which the window backend provides.
pub const Lwjgl = struct {
    keyboardCreate: *const fn () void = Silent.nothing,
    enableRepeatEvents: *const fn (bool) void = Silent.flag,
    keyboardDestroy: *const fn () void = Silent.nothing,
    keyboardNext: *const fn () bool = Silent.no,
    getEventKey: *const fn () i32 = Silent.zero,
    getEventKeyState: *const fn () bool = Silent.no,
    isKeyDown: *const fn (i32) bool = Silent.noKey,
    mouseCreate: *const fn () void = Silent.nothing,
    mouseDestroy: *const fn () void = Silent.nothing,
    mouseNext: *const fn () bool = Silent.no,
    getEventDWheel: *const fn () i32 = Silent.zero,
    getEventX: *const fn () i32 = Silent.zero,
    getEventY: *const fn () i32 = Silent.zero,
    getEventCharacter: *const fn () u16 = Silent.character,
    // AWT's clipboard, as UTF-8.
    getClipboardString: *const fn () ?[]const u8 = Silent.clipboard,
    getEventButton: *const fn () i32 = Silent.zero,
    getEventButtonState: *const fn () bool = Silent.no,
    isButtonDown: *const fn (i32) bool = Silent.noKey,
    setGrabbed: *const fn (bool) void = Silent.flag,
    setCursorPosition: *const fn (i32, i32) void = Silent.position,
    // org.lwjgl.Sys.openURL
    openURL: *const fn ([]const u8) void = Silent.title,
    // Mouse.getX/getY
    getMouseX: *const fn () i32 = Silent.zero,
    getMouseY: *const fn () i32 = Silent.zero,
    getDX: *const fn () i32 = Silent.zero,
    getDY: *const fn () i32 = Silent.zero,
    controllersCreate: *const fn () void = Silent.nothing,
    displayCreate: *const fn () anyerror!void = Silent.create,
    displayDestroy: *const fn () void = Silent.nothing,
    displayUpdate: *const fn () void = Silent.nothing,
    swapBuffers: *const fn () void = Silent.nothing,
    isActive: *const fn () bool = Silent.yes,
    isCloseRequested: *const fn () bool = Silent.no,
    setFullscreen: *const fn (bool) void = Silent.flag,
    setDisplayMode: *const fn (DisplayMode) void = Silent.mode,
    getDisplayMode: *const fn () DisplayMode = Silent.desktop,
    getDesktopDisplayMode: *const fn () DisplayMode = Silent.desktop,
    setTitle: *const fn ([]const u8) void = Silent.title,
    // Java first paints the canvas black.
    setParent: *const fn (*MouseHelper.Component, i32, i32) void = Silent.parent,

    pub const DisplayMode = struct { width: i32, height: i32 };

    const Silent = struct {
        fn nothing() void {}
        fn no() bool {
            return false;
        }
        fn yes() bool {
            return true;
        }
        fn zero() i32 {
            return 0;
        }
        fn character() u16 {
            return 0;
        }
        fn clipboard() ?[]const u8 {
            return null;
        }
        fn noKey(_: i32) bool {
            return false;
        }
        fn flag(_: bool) void {}
        fn position(_: i32, _: i32) void {}
        fn create() anyerror!void {}
        fn mode(_: DisplayMode) void {}
        fn desktop() DisplayMode {
            return .{ .width = 854, .height = 480 };
        }
        fn title(_: []const u8) void {}
        fn parent(_: *MouseHelper.Component, _: i32, _: i32) void {}
    };
};

const Keys = struct {
    const escape = 1;
    const key_1 = 2;
    const s = 31;
    const lshift = 42;
    const rshift = 54;
    const f1 = 59;
    const f2 = 60;
    const f3 = 61;
    const f5 = 63;
    const f7 = 65;
    const f8 = 66;
    const f11 = 87;
};

// TODO(port: GL11)
const GL11 = struct {
    fn glGetError() i32 {
        return 0;
    }
    fn glEnable(_: i32) void {}
    fn glDisable(_: i32) void {}
    fn glShadeModel(_: i32) void {}
    fn glClearDepth(_: f64) void {}
    fn glClearColor(_: f32, _: f32, _: f32, _: f32) void {}
    fn glClear(_: i32) void {}
    fn glDepthFunc(_: i32) void {}
    fn glAlphaFunc(_: i32, _: f32) void {}
    fn glCullFace(_: i32) void {}
    fn glMatrixMode(_: i32) void {}
    fn glLoadIdentity() void {}
    fn glOrtho(_: f64, _: f64, _: f64, _: f64, _: f64, _: f64) void {}
    fn glTranslatef(_: f32, _: f32, _: f32) void {}
    fn glViewport(_: i32, _: i32, _: i32, _: i32) void {}
    fn glBindTexture(_: i32, _: i32) void {}
    fn glColor4f(_: f32, _: f32, _: f32, _: f32) void {}
    fn glLineWidth(_: f32) void {}
};

const Tessellator = @import("Tessellator.zig");

const ColorizerFoliage = @import("../world/ColorizerFoliage.zig");
const ColorizerGrass = @import("../world/ColorizerGrass.zig");
const ColorizerWater = @import("../world/ColorizerWater.zig");
const GLAllocation = @import("GLAllocation.zig");

pub const WorldRenderer = @import("WorldRenderer.zig");

pub const RenderBlocks = @import("RenderBlocks.zig");

pub const GuiIngame = @import("GuiIngame.zig");

pub const GuiAchievement = @import("GuiAchievement.zig");
const GuiDownloadTerrain = @import("GuiDownloadTerrain.zig");
const GuiErrorScreen = @import("GuiErrorScreen.zig");
pub const GuiScreen = @import("GuiScreen.zig");
const GuiConflictWarning = @import("GuiConflictWarning.zig");
const GuiConnectFailed = @import("GuiConnectFailed.zig");
const GuiControls = @import("GuiControls.zig");
const GuiVideoSettings = @import("GuiVideoSettings.zig");
const GuiMainMenu = @import("GuiMainMenu.zig");
const GuiIngameMenu = @import("GuiIngameMenu.zig");
const GuiMultiplayer = @import("GuiMultiplayer.zig");
const GuiStats = @import("GuiStats.zig");
const GuiTexturePacks = @import("GuiTexturePacks.zig");
const GuiAchievements = @import("GuiAchievements.zig");
const GuiOptions = @import("GuiOptions.zig");
const GuiChat = @import("GuiChat.zig");
const GuiConnecting = @import("GuiConnecting.zig");
const GuiCreateWorld = @import("GuiCreateWorld.zig");
const GuiRenameWorld = @import("GuiRenameWorld.zig");
const GuiSelectWorld = @import("GuiSelectWorld.zig");
const GuiYesNo = @import("GuiYesNo.zig");
const GuiGameOver = @import("GuiGameOver.zig");
const ICamera = @import("ICamera.zig");
const EntityLiving = @import("../entity/EntityLiving.zig");
const ItemStack = @import("../item/ItemStack.zig");
const MovingObjectPosition = @import("../util/MovingObjectPosition.zig");

// TODO(port: RenderGlobal) only what the ported classes use
pub const RenderGlobal = struct {
    load_renderers_calls: i32 = 0,
    damage_partial_time: f32 = 0,

    pub const Call = union(enum) {
        func_27307_a: struct { x: f64, y: f64, z: f64, partial: f32 },
        render_sky: f32,
        clip_renderers_by_frustrum: struct { camera: ICamera, partial: f32 },
        update_renderers: struct { viewer: *EntityLiving, all: bool },
        sort_and_render: struct { viewer: *EntityLiving, pass: i32, partial: f64 },
        render_entities: struct { from: Vec3D, camera: ICamera, partial: f32 },
        render_all_render_lists: struct { pass: i32, partial: f64 },
        draw_block_breaking: Highlight,
        draw_selection_box: Highlight,
        render_clouds: f32,
    };
    pub const Highlight = struct { player: *EntityPlayer, hit: MovingObjectPosition, pass: i32, stack: ?*ItemStack, partial: f32 };

    // Stands in for the class; what it returns answers the three calls that return something.
    pub var sink: ?*const fn (Call) i32 = null;

    fn emit(call: Call) i32 {
        return if (sink) |f| f(call) else 0;
    }

    pub fn func_27307_a(_: *RenderGlobal, x: f64, y: f64, z: f64, partial: f32) bool {
        return emit(.{ .func_27307_a = .{ .x = x, .y = y, .z = z, .partial = partial } }) != 0;
    }
    pub fn renderSky(_: *RenderGlobal, partial: f32) void {
        _ = emit(.{ .render_sky = partial });
    }
    pub fn clipRenderersByFrustrum(_: *RenderGlobal, camera: ICamera, partial: f32) void {
        _ = emit(.{ .clip_renderers_by_frustrum = .{ .camera = camera, .partial = partial } });
    }
    pub fn updateRenderers(_: *RenderGlobal, viewer: *EntityLiving, all: bool) bool {
        const f = sink orelse return true;
        return f(.{ .update_renderers = .{ .viewer = viewer, .all = all } }) != 0;
    }
    pub fn sortAndRender(_: *RenderGlobal, viewer: *EntityLiving, pass: i32, partial: f64) i32 {
        return emit(.{ .sort_and_render = .{ .viewer = viewer, .pass = pass, .partial = partial } });
    }
    pub fn renderEntities(_: *RenderGlobal, from: Vec3D, camera: ICamera, partial: f32) void {
        _ = emit(.{ .render_entities = .{ .from = from, .camera = camera, .partial = partial } });
    }
    pub fn renderAllRenderLists(_: *RenderGlobal, pass: i32, partial: f64) void {
        _ = emit(.{ .render_all_render_lists = .{ .pass = pass, .partial = partial } });
    }
    pub fn drawBlockBreaking(_: *RenderGlobal, player: *EntityPlayer, hit: MovingObjectPosition, pass: i32, stack: ?*ItemStack, partial: f32) void {
        _ = emit(.{ .draw_block_breaking = .{ .player = player, .hit = hit, .pass = pass, .stack = stack, .partial = partial } });
    }
    pub fn drawSelectionBox(_: *RenderGlobal, player: *EntityPlayer, hit: MovingObjectPosition, pass: i32, stack: ?*ItemStack, partial: f32) void {
        _ = emit(.{ .draw_selection_box = .{ .player = player, .hit = hit, .pass = pass, .stack = stack, .partial = partial } });
    }
    pub fn renderClouds(_: *RenderGlobal, partial: f32) void {
        _ = emit(.{ .render_clouds = partial });
    }
    pub fn loadRenderers(self: *RenderGlobal) void {
        self.load_renderers_calls += 1;
    }
    pub fn changeWorld(_: *RenderGlobal, _: ?*World) void {}
    pub fn updateClouds(_: *RenderGlobal) void {}
    pub fn func_28137_f(_: *RenderGlobal) void {}
    pub fn getDebugInfoRenders(_: *RenderGlobal) []const u8 {
        return "";
    }
    pub fn getDebugInfoEntities(_: *RenderGlobal) []const u8 {
        return "";
    }
};

pub const RenderEngine = @import("RenderEngine.zig");

// The nine TextureFX instances of startGame, which Java leaves to its collector.
pub const TextureEffects = struct {
    lava: @import("TextureLavaFX.zig"),
    water: @import("TextureWaterFX.zig"),
    portal: @import("TexturePortalFX.zig"),
    compass: @import("TextureCompassFX.zig"),
    watch: @import("TextureWatchFX.zig"),
    water_flow: @import("TextureWaterFlowFX.zig"),
    lava_flow: @import("TextureLavaFlowFX.zig"),
    flames: [2]@import("TextureFlamesFX.zig"),
};

pub const EffectRenderer = @import("EffectRenderer.zig");

pub const EntityRenderer = @import("EntityRenderer.zig");

pub const FontRenderer = @import("Gui.zig").FontRenderer;

// OpenGL extension probing, the renderer's own business.
pub const OpenGlCapsChecker = struct {};

// MinecraftApplet is na: only what this class asks of it.
pub const MinecraftApplet = struct {
    stand_alone: ?[]const u8 = null,
    active: bool = true,

    fn clearApplet(_: *MinecraftApplet) void {}
};

// The resource download of minecraft.net, which no longer serves.
pub const ThreadDownloadResources = struct {
    pub fn reloadResources(_: *ThreadDownloadResources) void {}
    pub fn closeMinecraft(_: *ThreadDownloadResources) void {}
};

pub const UnexpectedThrowable = struct {
    description: []const u8,
    cause: anyerror,
};

const EntityPlayerSP = @import("../entity/EntityPlayerSP.zig");
const EntityClientPlayerMP = @import("../entity/EntityClientPlayerMP.zig");
const GuiInventory = @import("GuiInventory.zig");
const GuiSleepMP = @import("GuiSleepMP.zig");
const GuiChest = @import("GuiChest.zig");
const GuiCrafting = @import("GuiCrafting.zig");
const GuiFurnace = @import("GuiFurnace.zig");
const GuiDispenser = @import("GuiDispenser.zig");
const GuiEditSign = @import("GuiEditSign.zig");
pub const NetClientHandler = @import("../net/NetClientHandler.zig");

fn isControllerTest(controller: ?*PlayerController) bool {
    return if (controller) |c| c.kind == .controller_test else false;
}

// thePlayer is an EntityPlayerSP in Java; a test's may be a plain player.
fn playerSp(player: *EntityPlayer) ?*EntityPlayerSP {
    return if (oop.instanceOf(EntityPlayerSP, player)) oop.cast(EntityPlayerSP, player) else null;
}

fn asEntity(player: *EntityPlayer) *Entity {
    return oop.cast(Entity, player);
}

fn currentTimeMillis(io: std.Io) i64 {
    return @intCast(@divFloor(std.Io.Clock.now(.real, io).nanoseconds, std.time.ns_per_ms));
}

fn nanoTime(io: std.Io) i64 {
    return @truncate(std.Io.Clock.now(.awake, io).nanoseconds);
}

/// java: Minecraft.<clinit>()V
pub fn clinit(gpa: std.mem.Allocator) std.mem.Allocator.Error!void {
    field_28006_b = try gpa.alloc(u8, 10485760);
}

// Java also starts a sleeping thread so that Windows keeps a fine timer.
/// java: Minecraft.<init>(Ljava/awt/Component;Ljava/awt/Canvas;LMinecraftApplet;IIZ)V
pub fn init(gpa: std.mem.Allocator, io: std.Io, canvas: ?*MouseHelper.Component, applet: ?*MinecraftApplet, width: i32, height: i32, fullscreen: bool) !*Minecraft {
    const self = try gpa.create(Minecraft);
    self.* = .{ .gpa = gpa, .io = io };
    self.timer = .init(io, 20.0);
    self.loading_screen = try LoadingScreenRenderer.init(gpa, io, self);
    self.snd_manager = try gpa.create(SoundManager);
    self.snd_manager.* = .init(gpa);
    self.system_time = currentTimeMillis(io);
    StatList.func_27360_a();
    self.temp_display_height = height;
    self.fullscreen = fullscreen;
    self.mc_applet = applet;
    self.mc_canvas = canvas;
    self.display_width = width;
    self.display_height = height;
    self.fullscreen = fullscreen;
    if (applet == null or (applet.?.stand_alone != null and std.mem.eql(u8, applet.?.stand_alone.?, "true"))) {
        self.hide_quit_button = false;
    }
    self.gui_achievement = .init(self);
    the_minecraft = self;
    return self;
}

/// java: Minecraft.onMinecraftCrash(LUnexpectedThrowable;)V
pub fn onMinecraftCrash(self: *Minecraft, throwable: UnexpectedThrowable) void {
    self.has_crashed = true;
    self.displayUnexpectedThrowable(throwable);
}

/// java: Minecraft.displayUnexpectedThrowable(LUnexpectedThrowable;)V
pub fn displayUnexpectedThrowable(self: *Minecraft, throwable: UnexpectedThrowable) void {
    if (self.display_unexpected_throwable) |display| display(self, throwable);
}

/// java: Minecraft.setServer(Ljava/lang/String;I)V
pub fn setServer(self: *Minecraft, name: []const u8, port: i32) void {
    self.server_name = name;
    self.server_port = port;
}

/// java: Minecraft.startGame()V
pub fn startGame(self: *Minecraft) anyerror!void {
    if (self.mc_canvas) |canvas| {
        lwjgl.setParent(canvas, self.display_width, self.display_height);
    } else if (self.fullscreen) {
        lwjgl.setFullscreen(true);
        self.display_width = lwjgl.getDisplayMode().width;
        self.display_height = lwjgl.getDisplayMode().height;
        if (self.display_width <= 0) self.display_width = 1;
        if (self.display_height <= 0) self.display_height = 1;
    } else {
        lwjgl.setDisplayMode(.{ .width = self.display_width, .height = self.display_height });
    }
    lwjgl.setTitle("Minecraft Minecraft Beta 1.7.3");
    lwjgl.displayCreate() catch |err| {
        std.log.warn("{s}", .{@errorName(err)});
        self.io.sleep(.fromMilliseconds(1000), .awake) catch {};
        try lwjgl.displayCreate();
    };
    self.mc_data_dir = try getMinecraftDir(self.gpa, self.io);
    const saves = try std.fs.path.join(self.gpa, &.{ self.mc_data_dir, "saves" });
    defer self.gpa.free(saves);
    const converter = try self.gpa.create(SaveConverterMcRegion);
    converter.* = try .init(self.gpa, self.io, saves);
    self.save_converter = converter;
    self.save_loader = converter.base.interface();
    self.game_settings = try self.gpa.create(GameSettings);
    self.game_settings.* = try .init(self.gpa, self.io, self, self.mc_data_dir);
    self.texture_pack_list = try TexturePackList.init(self.gpa, self.io, self, self.mc_data_dir);
    self.render_engine = try .init(self.gpa, self.texture_pack_list, self.game_settings);
    self.font_renderer = try .init(self.gpa, self.game_settings, "/font/default.png", &self.render_engine);
    ColorizerWater.func_28182_a(self.render_engine.func_28149_a("/misc/watercolor.png"));
    ColorizerGrass.func_28181_a(self.render_engine.func_28149_a("/misc/grasscolor.png"));
    ColorizerFoliage.func_28152_a(self.render_engine.func_28149_a("/misc/foliagecolor.png"));
    self.entity_renderer = .init(self);
    // TODO(port: render-5) RenderManager.instance.itemRenderer = new ItemRenderer(this)
    self.stat_file_writer = try StatFileWriter.init(self.gpa, self.io, self.session.?, self.mc_data_dir);
    self.key_inv_format = .init(self);
    _ = AchievementList.openInventory.?.setStatStringFormatter(self.key_inv_format.statStringFormat());
    try self.loadScreen();
    lwjgl.keyboardCreate();
    lwjgl.mouseCreate();
    self.mouse_helper = .init(self.mc_canvas.?);
    lwjgl.controllersCreate();
    self.checkGLError("Pre startup");
    GL11.glEnable(3553);
    GL11.glShadeModel(7425);
    GL11.glClearDepth(1.0);
    GL11.glEnable(2929);
    GL11.glDepthFunc(515);
    GL11.glEnable(3008);
    GL11.glAlphaFunc(516, 0.1);
    GL11.glCullFace(1029);
    GL11.glMatrixMode(5889);
    GL11.glLoadIdentity();
    GL11.glMatrixMode(5888);
    self.checkGLError("Startup");
    self.gl_capabilities = .{};
    self.snd_manager.loadSoundSettings(self.game_settings);
    const fx = try self.gpa.create(TextureEffects);
    self.texture_effects = fx;
    fx.lava = .init();
    self.render_engine.registerTextureFX(&fx.lava.base);
    fx.water = .init();
    self.render_engine.registerTextureFX(&fx.water.base);
    fx.portal = .init();
    self.render_engine.registerTextureFX(&fx.portal.base);
    fx.compass = try .init(self.gpa, self);
    self.render_engine.registerTextureFX(&fx.compass.base);
    fx.watch = try .init(self.gpa, self);
    self.render_engine.registerTextureFX(&fx.watch.base);
    fx.water_flow = .init();
    self.render_engine.registerTextureFX(&fx.water_flow.base);
    fx.lava_flow = .init();
    self.render_engine.registerTextureFX(&fx.lava_flow.base);
    for (&fx.flames, 0..) |*flame, i| {
        flame.* = .init(@intCast(i));
        self.render_engine.registerTextureFX(&flame.base);
    }
    self.render_global = .{};
    GL11.glViewport(0, 0, self.display_width, self.display_height);
    self.effect_renderer = .init(self.gpa, self.the_world, &self.render_engine);
    self.download_resources_thread = .{};
    self.checkGLError("Post startup");
    self.ingame_gui = .init(self);
    if (self.server_name != null) {
        try self.displayGuiScreen(try self.newConnecting(self.server_name.?, self.server_port));
    } else {
        try self.displayGuiScreen(self.newMainMenu());
    }
}

/// java: Minecraft.loadScreen()V
fn loadScreen(self: *Minecraft) anyerror!void {
    const res: ScaledResolution = .init(self.game_settings, self.display_width, self.display_height);
    GL11.glClear(256 | 16384);
    GL11.glMatrixMode(5889);
    GL11.glLoadIdentity();
    GL11.glOrtho(0.0, res.field_25121_a, res.field_25120_b, 0.0, 1000.0, 3000.0);
    GL11.glMatrixMode(5888);
    GL11.glLoadIdentity();
    GL11.glTranslatef(0.0, 0.0, -2000.0);
    GL11.glViewport(0, 0, self.display_width, self.display_height);
    GL11.glClearColor(0.0, 0.0, 0.0, 0.0);
    GL11.glDisable(2896);
    GL11.glEnable(3553);
    GL11.glDisable(2912);
    GL11.glBindTexture(3553, self.render_engine.getTexture("/title/mojang.png"));
    Tessellator.instance.startDrawingQuads();
    Tessellator.instance.setColorOpaque_I(16777215);
    const width: f64 = @floatFromInt(self.display_width);
    const height: f64 = @floatFromInt(self.display_height);
    Tessellator.instance.addVertexWithUV(0.0, height, 0.0, 0.0, 0.0);
    Tessellator.instance.addVertexWithUV(width, height, 0.0, 0.0, 0.0);
    Tessellator.instance.addVertexWithUV(width, 0.0, 0.0, 0.0, 0.0);
    Tessellator.instance.addVertexWithUV(0.0, 0.0, 0.0, 0.0, 0.0);
    Tessellator.instance.draw();
    const logo_width: i32 = 256;
    const logo_height: i32 = 256;
    GL11.glColor4f(1.0, 1.0, 1.0, 1.0);
    Tessellator.instance.setColorOpaque_I(16777215);
    self.func_6274_a(int.idiv(res.getScaledWidth() -% logo_width, 2), int.idiv(res.getScaledHeight() -% logo_height, 2), 0, 0, logo_width, logo_height);
    GL11.glDisable(2896);
    GL11.glDisable(2912);
    GL11.glEnable(3008);
    GL11.glAlphaFunc(516, 0.1);
    lwjgl.swapBuffers();
}

/// java: Minecraft.func_6274_a(IIIIII)V
pub fn func_6274_a(_: *Minecraft, x: i32, y: i32, u: i32, v: i32, width: i32, height: i32) void {
    const scale_u: f32 = 0.00390625;
    const scale_v: f32 = 0.00390625;
    Tessellator.instance.startDrawingQuads();
    Tessellator.instance.addVertexWithUV(toDouble(x), toDouble(y +% height), 0.0, texCoord(u, scale_u), texCoord(v +% height, scale_v));
    Tessellator.instance.addVertexWithUV(toDouble(x +% width), toDouble(y +% height), 0.0, texCoord(u +% width, scale_u), texCoord(v +% height, scale_v));
    Tessellator.instance.addVertexWithUV(toDouble(x +% width), toDouble(y), 0.0, texCoord(u +% width, scale_u), texCoord(v, scale_v));
    Tessellator.instance.addVertexWithUV(toDouble(x), toDouble(y), 0.0, texCoord(u, scale_u), texCoord(v, scale_v));
    Tessellator.instance.draw();
}

fn toDouble(v: i32) f64 {
    return @floatFromInt(v);
}

fn texCoord(v: i32, scale: f32) f64 {
    return @as(f32, @floatFromInt(v)) * scale;
}

// The caller does not own the string: it lives as long as the program.
/// java: Minecraft.getMinecraftDir()Ljava/io/File;
pub fn getMinecraftDir(gpa: std.mem.Allocator, io: std.Io) anyerror![]const u8 {
    if (minecraft_dir == null) minecraft_dir = try getAppDir(gpa, io, "minecraft");
    return minecraft_dir.?;
}

/// java: Minecraft.getAppDir(Ljava/lang/String;)Ljava/io/File;
pub fn getAppDir(gpa: std.mem.Allocator, io: std.Io, name: []const u8) anyerror![]u8 {
    const dotted = try std.mem.concat(gpa, u8, &.{ ".", name });
    defer gpa.free(dotted);
    const dir = switch (getOs()) {
        .linux, .solaris => try std.fs.path.join(gpa, &.{ user_home, dotted }),
        .windows => try std.fs.path.join(gpa, &.{ app_data orelse user_home, dotted }),
        .macos => try std.fs.path.join(gpa, &.{ user_home, "Library/Application Support", name }),
        .unknown => try std.fs.path.join(gpa, &.{ user_home, name }),
    };
    errdefer gpa.free(dir);
    const cwd = std.Io.Dir.cwd();
    cwd.access(io, dir, .{}) catch cwd.createDirPath(io, dir) catch return error.WorkingDirectoryNotCreated;
    return dir;
}

pub const EnumOS2 = enum { linux, solaris, windows, macos, unknown };

/// java: Minecraft.getOs()LEnumOS2;
pub fn getOs() EnumOS2 {
    var buffer: [128]u8 = undefined;
    const name = std.ascii.lowerString(&buffer, os_name[0..@min(os_name.len, buffer.len)]);
    const has = struct {
        fn has(haystack: []const u8, needle: []const u8) bool {
            return std.mem.indexOf(u8, haystack, needle) != null;
        }
    }.has;
    return if (has(name, "win")) .windows else if (has(name, "mac")) .macos else if (has(name, "solaris")) .solaris else if (has(name, "sunos")) .solaris else if (has(name, "linux")) .linux else if (has(name, "unix")) .linux else .unknown;
}

/// java: Minecraft.getSaveLoader()LISaveFormat;
pub fn getSaveLoader(self: *Minecraft) ?ISaveFormat {
    return self.save_loader;
}

// Java's new of a screen that is not ported.
pub fn newScreen(self: *Minecraft, which: GuiScreen.Screen) *GuiScreen {
    const screen = self.stub_screens.getPtr(which);
    screen.deinit(self.gpa);
    screen.* = .init();
    screen.screen = which;
    return screen;
}

// Java's new of the screens. Each has one place, which the next one of its class takes over.
pub fn newChat(self: *Minecraft) *GuiScreen {
    if (self.chat) |*old| old.deinit(self.gpa);
    self.chat = .init();
    return &self.chat.?.base;
}

pub fn newConnecting(self: *Minecraft, host: []const u8, port: i32) anyerror!*GuiScreen {
    const screen = try GuiConnecting.init(self, host, port);
    // One whose thread still runs is left to it.
    if (self.connecting) |old| {
        if (old.finished.load(.acquire) and self.current_screen != &old.base) old.destroy();
    }
    self.connecting = screen;
    return &screen.base;
}

pub fn newCreateWorld(self: *Minecraft, parent: *GuiScreen) *GuiScreen {
    if (self.create_world) |*old| old.deinit(self.gpa);
    self.create_world = .init(parent);
    return &self.create_world.?.base;
}

pub fn newSelectWorld(self: *Minecraft, parent: *GuiScreen) *GuiScreen {
    if (self.select_world) |*old| old.deinit(self.gpa);
    self.select_world = .init(parent);
    return &self.select_world.?.base;
}

pub fn newRenameWorld(self: *Minecraft, parent: *GuiScreen, folder: []const u8) *GuiScreen {
    if (self.rename_world) |*old| old.deinit(self.gpa);
    self.rename_world = .init(parent, folder);
    return &self.rename_world.?.base;
}

pub fn newYesNo(self: *Minecraft, parent: *GuiScreen, message1: []const u8, message2: []const u8, yes: []const u8, no: []const u8, world_number: i32) *GuiScreen {
    if (self.yes_no) |*old| old.deinit(self.gpa);
    self.yes_no = .init(parent, message1, message2, yes, no, world_number);
    return &self.yes_no.?.base;
}

pub fn newGameOver(self: *Minecraft) *GuiScreen {
    if (self.game_over) |*old| old.deinit(self.gpa);
    self.game_over = .init();
    return &self.game_over.?.base;
}

pub fn newMainMenu(self: *Minecraft) *GuiScreen {
    if (self.main_menu) |*old| old.deinit(self.gpa);
    self.main_menu = .init();
    return &self.main_menu.?.base;
}

pub fn newIngameMenu(self: *Minecraft) *GuiScreen {
    if (self.ingame_menu) |*old| old.deinit(self.gpa);
    self.ingame_menu = .init();
    return &self.ingame_menu.?.base;
}

pub fn newMultiplayer(self: *Minecraft, parent: *GuiScreen) *GuiScreen {
    if (self.multiplayer) |*old| old.deinit(self.gpa);
    self.multiplayer = .init(parent);
    return &self.multiplayer.?.base;
}

pub fn newStats(self: *Minecraft, parent: *GuiScreen) *GuiScreen {
    if (self.stats_screen) |*old| old.deinit(self.gpa);
    self.stats_screen = .init(parent, self.stat_file_writer);
    return &self.stats_screen.?.base;
}

pub fn newTexturePacks(self: *Minecraft, parent: *GuiScreen) *GuiScreen {
    if (self.texture_packs) |*old| old.deinit(self.gpa);
    self.texture_packs = .init(parent);
    return &self.texture_packs.?.base;
}

pub fn newAchievements(self: *Minecraft) *GuiScreen {
    if (self.achievements) |*old| old.deinit(self.gpa);
    self.achievements = .init(self.stat_file_writer);
    return &self.achievements.?.base;
}

pub fn newOptions(self: *Minecraft, parent: *GuiScreen) *GuiScreen {
    if (self.options_screen) |*old| old.deinit(self.gpa);
    self.options_screen = .init(parent, self.game_settings);
    return &self.options_screen.?.base;
}

// The screens a player opens. Two places: the one on screen is still to be closed when the next is made.
const PlayerScreen = union(enum) {
    inventory: GuiInventory,
    chest: GuiChest,
    crafting: GuiCrafting,
    furnace: GuiFurnace,
    dispenser: GuiDispenser,
    edit_sign: GuiEditSign,

    fn screen(self: *PlayerScreen) *GuiScreen {
        return switch (self.*) {
            .edit_sign => |*s| &s.base,
            inline else => |*s| &s.base.base,
        };
    }
};

fn freePlayerScreen(self: *Minecraft) *?PlayerScreen {
    const first = &self.player_screens[0];
    const first_shown = first.* != null and first.*.?.screen() == self.current_screen;
    const slot = if (first_shown) &self.player_screens[1] else first;
    if (slot.*) |*old| switch (old.*) {
        inline else => |*s| s.deinit(self.gpa),
    };
    slot.* = null;
    return slot;
}

pub fn newInventory(self: *Minecraft, player: *EntityPlayer) *GuiScreen {
    const slot = self.freePlayerScreen();
    slot.* = .{ .inventory = .init(player) };
    return slot.*.?.screen();
}

pub fn newChest(self: *Minecraft, upper: IInventory, lower: IInventory) std.mem.Allocator.Error!*GuiScreen {
    const slot = self.freePlayerScreen();
    slot.* = .{ .chest = try .init(self.gpa, upper, lower) };
    return slot.*.?.screen();
}

pub fn newCrafting(self: *Minecraft, inventory: *InventoryPlayer, world: *World, x: i32, y: i32, z: i32) std.mem.Allocator.Error!*GuiScreen {
    const slot = self.freePlayerScreen();
    slot.* = .{ .crafting = try .init(self.gpa, inventory, world, x, y, z) };
    return slot.*.?.screen();
}

pub fn newFurnace(self: *Minecraft, inventory: *InventoryPlayer, furnace: *TileEntityFurnace) std.mem.Allocator.Error!*GuiScreen {
    const slot = self.freePlayerScreen();
    slot.* = .{ .furnace = try .init(self.gpa, inventory, furnace) };
    return slot.*.?.screen();
}

pub fn newDispenser(self: *Minecraft, inventory: *InventoryPlayer, dispenser: *TileEntityDispenser) std.mem.Allocator.Error!*GuiScreen {
    const slot = self.freePlayerScreen();
    slot.* = .{ .dispenser = try .init(self.gpa, inventory, dispenser) };
    return slot.*.?.screen();
}

pub fn newEditSign(self: *Minecraft, sign: *TileEntitySign) *GuiScreen {
    const slot = self.freePlayerScreen();
    slot.* = .{ .edit_sign = .init(sign) };
    return slot.*.?.screen();
}

pub fn newSleepMp(self: *Minecraft) *GuiScreen {
    if (self.sleep_mp) |*old| old.deinit(self.gpa);
    self.sleep_mp = .init();
    return &self.sleep_mp.?.base.base;
}

/// java: Minecraft.displayGuiScreen(LGuiScreen;)V
pub fn displayGuiScreen(self: *Minecraft, screen_in: ?*GuiScreen) anyerror!void {
    if (self.display_gui_screen_override) |display| return display(self, screen_in);
    var screen = screen_in;
    if (self.current_screen != null and self.current_screen.?.screen == .unused) return;
    if (self.current_screen) |current| try oop.virtual(GuiScreen, "onGuiClosed", current, .{});
    if (screen != null and screen.?.base.kind == .main_menu) self.stat_file_writer.func_27175_b();
    try self.stat_file_writer.syncStats();
    if (screen == null and self.the_world == null) {
        screen = self.newMainMenu();
    } else if (screen == null and self.the_player.?.base.health <= 0) {
        screen = self.newGameOver();
    }
    if (screen != null and screen.?.base.kind == .main_menu) self.ingame_gui.clearChatMessages();
    self.current_screen = screen;
    if (screen != null) {
        try self.setIngameNotInFocus();
        const res: ScaledResolution = .init(self.game_settings, self.display_width, self.display_height);
        const width = res.getScaledWidth();
        const height = res.getScaledHeight();
        try self.current_screen.?.setWorldAndResolution(self, width, height);
        self.skip_render_world = false;
    } else {
        try self.setIngameFocus();
    }
}

/// java: Minecraft.checkGLError(Ljava/lang/String;)V
fn checkGLError(_: *Minecraft, where: []const u8) void {
    const code = GL11.glGetError();
    if (code != 0) {
        std.log.err("########## GL ERROR ##########\n@ {s}\n{d}", .{ where, code });
    }
}

/// java: Minecraft.shutdownMinecraftApplet()V
pub fn shutdownMinecraftApplet(self: *Minecraft) void {
    defer {
        lwjgl.displayDestroy();
        if (!self.has_crashed) std.process.exit(0);
    }
    self.stat_file_writer.func_27175_b();
    self.stat_file_writer.syncStats() catch return;
    if (self.mc_applet) |applet| applet.clearApplet();
    if (self.download_resources_thread) |*thread| thread.closeMinecraft();
    std.log.info("Stopping!", .{});
    self.changeWorld1(null) catch {};
    GLAllocation.deleteTexturesAndDisplayLists(self.gpa) catch {};
    self.snd_manager.closeMinecraft();
    lwjgl.mouseDestroy();
    lwjgl.keyboardDestroy();
}

const Loop = struct { last_second: i64, frames: i32 = 0 };

/// java: Minecraft.run()V
pub fn run(self: *Minecraft) void {
    self.running = true;
    self.startGame() catch |err| {
        std.log.err("{s}", .{@errorName(err)});
        self.onMinecraftCrash(.{ .description = "Failed to start game", .cause = err });
        return;
    };
    defer self.shutdownMinecraftApplet();
    self.runLoop() catch |err| switch (err) {
        error.MinecraftError => {},
        else => {
            self.func_28002_e();
            std.log.err("{s}", .{@errorName(err)});
            self.onMinecraftCrash(.{ .description = "Unexpected error", .cause = err });
        },
    };
}

// The body of run's try block.
fn runLoop(self: *Minecraft) anyerror!void {
    var loop: Loop = .{ .last_second = currentTimeMillis(self.io) };
    while (self.running) {
        const more = self.runFrame(&loop) catch |err| switch (err) {
            error.SessionLockFailed, error.SaveAccessedElsewhere => blk: {
                try self.onSaveConflict();
                break :blk true;
            },
            error.OutOfMemory => blk: {
                self.func_28002_e();
                if (self.error_screen) |*old| old.deinit(self.gpa);
                self.error_screen = .init();
                try self.displayGuiScreen(&self.error_screen.?.base);
                break :blk true;
            },
            else => return err,
        };
        if (!more) break;
    }
}

// The catch of MinecraftException, which run has twice.
fn onSaveConflict(self: *Minecraft) anyerror!void {
    self.the_world = null;
    try self.changeWorld1(null);
    if (self.conflict_warning) |*old| old.deinit(self.gpa);
    self.conflict_warning = .init();
    try self.displayGuiScreen(&self.conflict_warning.?.base);
}

// One iteration of run's loop; false is its break.
fn runFrame(self: *Minecraft, loop: *Loop) anyerror!bool {
    if (self.mc_applet != null and !self.mc_applet.?.active) return false;
    AxisAlignedBB.clearBoundingBoxPool();
    Vec3D.initialize();
    if (self.mc_canvas == null and lwjgl.isCloseRequested()) self.shutdown();
    if (self.is_game_paused and self.the_world != null) {
        const partial = self.timer.render_partial_ticks;
        self.timer.updateTimer(self.io);
        self.timer.render_partial_ticks = partial;
    } else {
        self.timer.updateTimer(self.io);
    }
    const tick_start = nanoTime(self.io);
    var tick: i32 = 0;
    while (tick < self.timer.elapsed_ticks) : (tick += 1) {
        self.ticks_ran +%= 1;
        self.runTick() catch |err| switch (err) {
            error.SessionLockFailed, error.SaveAccessedElsewhere => try self.onSaveConflict(),
            else => return err,
        };
    }
    const tick_time = nanoTime(self.io) -% tick_start;
    self.checkGLError("Pre render");
    RenderBlocks.fancy_grass = self.game_settings.fancy_graphics;
    self.snd_manager.setListener(if (self.the_player) |p| &p.base else null, self.timer.render_partial_ticks);
    GL11.glEnable(3553);
    if (self.the_world) |world| _ = world.updatingLighting();
    if (!lwjgl.isKeyDown(Keys.f7)) lwjgl.displayUpdate();
    if (self.the_player != null and oop.virtual(Entity, "isEntityInsideOpaqueBlock", asEntity(self.the_player.?), .{})) {
        self.game_settings.third_person_view = false;
    }
    if (!self.skip_render_world) {
        if (self.player_controller) |controller| oop.virtual(PlayerController, "setPartialTime", controller, .{self.timer.render_partial_ticks});
        try self.entity_renderer.updateCameraAndRender(self.timer.render_partial_ticks);
    }
    if (!lwjgl.isActive()) {
        if (self.fullscreen) self.toggleFullscreen();
        try self.io.sleep(.fromMilliseconds(10), .awake);
    }
    if (self.game_settings.show_debug_info) {
        self.displayDebugInfo(tick_time);
    } else {
        self.prev_frame_time = nanoTime(self.io);
    }
    self.gui_achievement.updateAchievementWindow();
    std.Thread.yield() catch {};
    if (lwjgl.isKeyDown(Keys.f7)) lwjgl.displayUpdate();
    try self.screenshotListener();
    if (self.mc_canvas) |canvas| {
        if (!self.fullscreen and (canvas.width != self.display_width or canvas.height != self.display_height)) {
            self.display_width = canvas.width;
            self.display_height = canvas.height;
            if (self.display_width <= 0) self.display_width = 1;
            if (self.display_height <= 0) self.display_height = 1;
            try self.resize(self.display_width, self.display_height);
        }
    }
    self.checkGLError("Post render");
    loop.frames +%= 1;
    self.is_game_paused = !self.isMultiplayerWorld() and self.current_screen != null and oop.virtual(GuiScreen, "doesGuiPauseGame", self.current_screen.?, .{});
    while (currentTimeMillis(self.io) >= loop.last_second +% 1000) {
        self.debug = std.fmt.bufPrint(&self.debug_buffer, "{d} fps, {d} chunk updates", .{ loop.frames, WorldRenderer.chunks_updated }) catch unreachable;
        WorldRenderer.chunks_updated = 0;
        loop.last_second +%= 1000;
        loop.frames = 0;
    }
    return true;
}

/// java: Minecraft.func_28002_e()V
pub fn func_28002_e(self: *Minecraft) void {
    if (field_28006_b.len > 0) self.gpa.free(field_28006_b);
    field_28006_b = &.{};
    self.render_global.func_28137_f();
    AxisAlignedBB.clearPoolStorage();
    Vec3D.clearPool();
    self.changeWorld1(null) catch {};
}

/// java: Minecraft.screenshotListener()V
fn screenshotListener(self: *Minecraft) anyerror!void {
    if (lwjgl.isKeyDown(Keys.f2)) {
        if (!self.is_taking_screenshot) {
            self.is_taking_screenshot = true;
            const message = try ScreenShotHelper.saveScreenshot(self.gpa, self.io, minecraft_dir.?, self.display_width, self.display_height);
            defer self.gpa.free(message);
            self.ingame_gui.addChatMessage(message);
        }
    } else {
        self.is_taking_screenshot = false;
    }
}

/// java: Minecraft.displayDebugInfo(J)V
fn displayDebugInfo(self: *Minecraft, tick_time: i64) void {
    const frame_budget: i64 = 16666666;
    if (self.prev_frame_time == -1) self.prev_frame_time = nanoTime(self.io);
    const now = nanoTime(self.io);
    const len: i32 = frame_times.len;
    tick_times[@intCast(num_recorded_frame_times & (len - 1))] = tick_time;
    frame_times[@intCast(num_recorded_frame_times & (len - 1))] = now -% self.prev_frame_time;
    num_recorded_frame_times +%= 1;
    self.prev_frame_time = now;
    GL11.glClear(256);
    GL11.glMatrixMode(5889);
    GL11.glLoadIdentity();
    GL11.glOrtho(0.0, toDouble(self.display_width), toDouble(self.display_height), 0.0, 1000.0, 3000.0);
    GL11.glMatrixMode(5888);
    GL11.glLoadIdentity();
    GL11.glTranslatef(0.0, 0.0, -2000.0);
    GL11.glLineWidth(1.0);
    GL11.glDisable(3553);
    Tessellator.instance.startDrawing(7);
    const budget_height = int.l2i(int.ldiv(frame_budget, 200000));
    const height = self.display_height;
    const right: f64 = @floatFromInt(len);
    Tessellator.instance.setColorOpaque_I(536870912);
    Tessellator.instance.addVertex(0.0, toDouble(height -% budget_height), 0.0);
    Tessellator.instance.addVertex(0.0, toDouble(height), 0.0);
    Tessellator.instance.addVertex(right, toDouble(height), 0.0);
    Tessellator.instance.addVertex(right, toDouble(height -% budget_height), 0.0);
    Tessellator.instance.setColorOpaque_I(538968064);
    Tessellator.instance.addVertex(0.0, toDouble(height -% budget_height *% 2), 0.0);
    Tessellator.instance.addVertex(0.0, toDouble(height -% budget_height), 0.0);
    Tessellator.instance.addVertex(right, toDouble(height -% budget_height), 0.0);
    Tessellator.instance.addVertex(right, toDouble(height -% budget_height *% 2), 0.0);
    Tessellator.instance.draw();
    var total: i64 = 0;
    for (frame_times) |time| total +%= time;
    const average = int.l2i(int.ldiv(int.ldiv(total, 200000), len));
    Tessellator.instance.startDrawing(7);
    Tessellator.instance.setColorOpaque_I(541065216);
    Tessellator.instance.addVertex(0.0, toDouble(height -% average), 0.0);
    Tessellator.instance.addVertex(0.0, toDouble(height), 0.0);
    Tessellator.instance.addVertex(right, toDouble(height), 0.0);
    Tessellator.instance.addVertex(right, toDouble(height -% average), 0.0);
    Tessellator.instance.draw();
    Tessellator.instance.startDrawing(1);
    var i: i32 = 0;
    while (i < len) : (i += 1) {
        const age = int.idiv(((i -% num_recorded_frame_times) & (len - 1)) *% 255, len);
        var shade = int.idiv(age *% age, 255);
        shade = int.idiv(shade *% shade, 255);
        var dim = int.idiv(shade *% shade, 255);
        dim = int.idiv(dim *% dim, 255);
        const index: usize = @intCast(i);
        if (frame_times[index] > frame_budget) {
            Tessellator.instance.setColorOpaque_I(-16777216 +% shade *% 65536);
        } else {
            Tessellator.instance.setColorOpaque_I(-16777216 +% shade *% 256);
        }
        const frame_height = int.ldiv(frame_times[index], 200000);
        const tick_height = int.ldiv(tick_times[index], 200000);
        const x: f64 = @as(f32, @floatFromInt(i)) + 0.5;
        Tessellator.instance.addVertex(x, graphY(@as(i64, height) -% frame_height), 0.0);
        Tessellator.instance.addVertex(x, @as(f32, @floatFromInt(height)) + 0.5, 0.0);
        Tessellator.instance.setColorOpaque_I(-16777216 +% shade *% 65536 +% shade *% 256 +% shade *% 1);
        Tessellator.instance.addVertex(x, graphY(@as(i64, height) -% frame_height), 0.0);
        Tessellator.instance.addVertex(x, graphY(@as(i64, height) -% (frame_height -% tick_height)), 0.0);
    }
    Tessellator.instance.draw();
    GL11.glEnable(3553);
}

fn graphY(v: i64) f64 {
    return @as(f32, @floatFromInt(v)) + 0.5;
}

/// java: Minecraft.shutdown()V
pub fn shutdown(self: *Minecraft) void {
    self.running = false;
}

/// java: Minecraft.setIngameFocus()V
pub fn setIngameFocus(self: *Minecraft) anyerror!void {
    if (lwjgl.isActive()) {
        if (!self.in_game_has_focus) {
            self.in_game_has_focus = true;
            self.mouse_helper.grabMouseCursor();
            try self.displayGuiScreen(null);
            self.left_click_counter = 10000;
            self.mouse_ticks_ran = self.ticks_ran +% 10000;
        }
    }
}

/// java: Minecraft.setIngameNotInFocus()V
pub fn setIngameNotInFocus(self: *Minecraft) anyerror!void {
    if (self.in_game_has_focus) {
        if (self.the_player) |player| if (playerSp(player)) |sp| sp.resetPlayerKeyState();
        self.in_game_has_focus = false;
        self.mouse_helper.ungrabMouseCursor();
    }
}

/// java: Minecraft.displayInGameMenu()V
pub fn displayInGameMenu(self: *Minecraft) anyerror!void {
    if (self.current_screen == null) try self.displayGuiScreen(self.newIngameMenu());
}

/// java: Minecraft.func_6254_a(IZ)V
pub fn func_6254_a(self: *Minecraft, button: i32, held: bool) void {
    if (!self.player_controller.?.field_1064_b) {
        if (!held) self.left_click_counter = 0;
        if (button != 0 or self.left_click_counter <= 0) {
            if (held and self.object_mouse_over != null and self.object_mouse_over.?.type_of_hit == .tile and button == 0) {
                const hit = self.object_mouse_over.?;
                oop.virtual(PlayerController, "sendBlockRemoving", self.player_controller.?, .{ hit.block_x, hit.block_y, hit.block_z, hit.side_hit });
                self.effect_renderer.addBlockHitEffects(hit.block_x, hit.block_y, hit.block_z, self.object_mouse_over.?.side_hit);
            } else {
                oop.virtual(PlayerController, "resetBlockRemoving", self.player_controller.?, .{});
            }
        }
    }
}

/// java: Minecraft.clickMouse(I)V
fn clickMouse(self: *Minecraft, button: i32) anyerror!void {
    if (button != 0 or self.left_click_counter <= 0) {
        if (button == 0) oop.virtual(EntityPlayer, "swingItem", self.the_player.?, .{});
        var use_item = true;
        if (self.object_mouse_over == null) {
            if (button == 0 and !isControllerTest(self.player_controller)) self.left_click_counter = 10;
        } else if (self.object_mouse_over.?.type_of_hit == .entity) {
            if (button == 0) oop.virtual(PlayerController, "attackEntity", self.player_controller.?, .{ self.the_player.?, self.object_mouse_over.?.entity_hit.? });
            if (button == 1) oop.virtual(PlayerController, "interactWithEntity", self.player_controller.?, .{ self.the_player.?, self.object_mouse_over.?.entity_hit.? });
        } else if (self.object_mouse_over.?.type_of_hit == .tile) {
            const x = self.object_mouse_over.?.block_x;
            const y = self.object_mouse_over.?.block_y;
            const z = self.object_mouse_over.?.block_z;
            const side = self.object_mouse_over.?.side_hit;
            if (button == 0) {
                oop.virtual(PlayerController, "clickBlock", self.player_controller.?, .{ x, y, z, self.object_mouse_over.?.side_hit });
            } else {
                const stack = self.the_player.?.inventory.getCurrentItem();
                const size = if (stack) |s| s.stack_size else 0;
                if (oop.virtual(PlayerController, "sendPlaceBlock", self.player_controller.?, .{ self.the_player.?, self.the_world.?, stack, x, y, z, side })) {
                    use_item = false;
                    oop.virtual(EntityPlayer, "swingItem", self.the_player.?, .{});
                }
                const held = stack orelse return;
                if (held.stack_size == 0) {
                    const inventory = &self.the_player.?.inventory;
                    inventory.main_inventory[@intCast(inventory.current_item)] = null;
                } else if (held.stack_size != size) {
                    self.entity_renderer.item_renderer.func_9449_b();
                }
            }
        }
        if (use_item and button == 1) {
            const stack = self.the_player.?.inventory.getCurrentItem();
            if (stack != null and oop.virtual(PlayerController, "sendUseItem", self.player_controller.?, .{ self.the_player.?, self.the_world.?, stack.? })) {
                self.entity_renderer.item_renderer.func_9450_c();
            }
        }
    }
}

/// java: Minecraft.toggleFullscreen()V
pub fn toggleFullscreen(self: *Minecraft) void {
    self.fullscreen = !self.fullscreen;
    if (self.fullscreen) {
        lwjgl.setDisplayMode(lwjgl.getDesktopDisplayMode());
        self.display_width = lwjgl.getDisplayMode().width;
        self.display_height = lwjgl.getDisplayMode().height;
        if (self.display_width <= 0) self.display_width = 1;
        if (self.display_height <= 0) self.display_height = 1;
    } else {
        if (self.mc_canvas) |canvas| {
            self.display_width = canvas.width;
            self.display_height = canvas.height;
        } else {
            self.display_width = self.temp_display_width;
            self.display_height = self.temp_display_height;
        }
        if (self.display_width <= 0) self.display_width = 1;
        if (self.display_height <= 0) self.display_height = 1;
    }
    // Java prints what fails in here and gives up on the rest.
    if (self.current_screen != null) self.resize(self.display_width, self.display_height) catch |err| {
        std.log.err("{s}", .{@errorName(err)});
        return;
    };
    lwjgl.setFullscreen(self.fullscreen);
    lwjgl.displayUpdate();
}

/// java: Minecraft.resize(II)V
fn resize(self: *Minecraft, width_in: i32, height_in: i32) anyerror!void {
    var width = width_in;
    var height = height_in;
    if (width <= 0) width = 1;
    if (height <= 0) height = 1;
    self.display_width = width;
    self.display_height = height;
    if (self.current_screen != null) {
        const res: ScaledResolution = .init(self.game_settings, width, height);
        const scaled_width = res.getScaledWidth();
        const scaled_height = res.getScaledHeight();
        try self.current_screen.?.setWorldAndResolution(self, scaled_width, scaled_height);
    }
}

/// java: Minecraft.clickMiddleMouseButton()V
pub fn clickMiddleMouseButton(self: *Minecraft) void {
    if (self.object_mouse_over) |hit| {
        var id = self.the_world.?.getBlockId(hit.block_x, hit.block_y, hit.block_z);
        if (id == Blocks.id.grass) id = Blocks.id.dirt;
        if (id == Blocks.id.stairDouble) id = Blocks.id.stairSingle;
        if (id == Blocks.id.bedrock) id = Blocks.id.stone;
        self.the_player.?.inventory.setCurrentItem(id, isControllerTest(self.player_controller));
    }
}

// The paid-account check against minecraft.net, which is gone.
/// java: Minecraft.func_28001_B()V
fn func_28001_B(_: *Minecraft) void {}

// The player's chunk, as the two loaded-chunk windows compute it.
fn centreChunks(self: *Minecraft, provider: ?IChunkProvider) void {
    const chunks = loadOrGenerate(provider) orelse return;
    const x = MathHelper.floorFloat(@floatFromInt(int.d2i(asEntity(self.the_player.?).pos_x))) >> 4;
    const z = MathHelper.floorFloat(@floatFromInt(int.d2i(asEntity(self.the_player.?).pos_z))) >> 4;
    chunks.setCurrentChunkOver(x, z);
}

// `instanceof ChunkProviderLoadOrGenerate`: only its own interface table makes chunkExists of it.
fn loadOrGenerate(provider: ?IChunkProvider) ?*ChunkProviderLoadOrGenerate {
    const found = provider orelse return null;
    var probe: ChunkProviderLoadOrGenerate = undefined;
    if (found.vtable != probe.iface().vtable) return null;
    return @ptrCast(@alignCast(found.ptr));
}

/// java: Minecraft.runTick()V
pub fn runTick(self: *Minecraft) anyerror!void {
    if (self.ticks_ran == 6000) self.func_28001_B();
    try self.stat_file_writer.func_27178_d();
    self.ingame_gui.updateTick();
    self.entity_renderer.getMouseOver(1.0);
    if (self.the_player != null) self.centreChunks(self.the_world.?.getIChunkProvider());
    if (!self.is_game_paused and self.the_world != null) oop.virtual(PlayerController, "updateController", self.player_controller.?, .{});
    GL11.glBindTexture(3553, self.render_engine.getTexture("/terrain.png"));
    if (!self.is_game_paused) self.render_engine.updateDynamicTextures();
    if (self.current_screen == null and self.the_player != null) {
        if (self.the_player.?.base.health <= 0) {
            try self.displayGuiScreen(null);
        } else if (oop.virtual(EntityPlayer, "isPlayerSleeping", self.the_player.?, .{}) and self.the_world != null and self.the_world.?.multiplayer_world) {
            try self.displayGuiScreen(self.newSleepMp());
        }
    } else if (self.current_screen != null and self.current_screen.?.base.kind == .sleep_mp and !oop.virtual(EntityPlayer, "isPlayerSleeping", self.the_player.?, .{})) {
        try self.displayGuiScreen(null);
    }
    if (self.current_screen != null) {
        self.left_click_counter = 10000;
        self.mouse_ticks_ran = self.ticks_ran +% 10000;
    }
    if (self.current_screen != null) {
        try self.current_screen.?.handleInput();
        if (self.current_screen != null) {
            self.current_screen.?.field_25091_h.?.func_25088_a();
            try oop.virtual(GuiScreen, "updateScreen", self.current_screen.?, .{});
        }
    }
    if (self.current_screen == null or self.current_screen.?.field_948_f) try self.handleInputEvents();

    if (self.the_world) |_| {
        if (self.the_player) |player| {
            self.join_player_counter +%= 1;
            if (self.join_player_counter == 30) {
                self.join_player_counter = 0;
                self.the_world.?.joinEntityInSurroundings(asEntity(player));
            }
        }
        self.the_world.?.difficulty_setting = self.game_settings.difficulty;
        if (self.the_world.?.multiplayer_world) self.the_world.?.difficulty_setting = 3;
        if (!self.is_game_paused) self.entity_renderer.updateRenderer();
        if (!self.is_game_paused) self.render_global.updateClouds();
        if (!self.is_game_paused) {
            if (self.the_world.?.field_27172_i > 0) self.the_world.?.field_27172_i -= 1;
            self.the_world.?.updateEntities();
        }
        if (!self.is_game_paused or self.isMultiplayerWorld()) {
            self.the_world.?.setAllowedMobSpawns(self.game_settings.difficulty > 0, true);
            try self.the_world.?.tick();
        }
        if (!self.is_game_paused and self.the_world != null) {
            const player = asEntity(self.the_player.?);
            self.the_world.?.randomDisplayUpdates(MathHelper.floorDouble(player.pos_x), MathHelper.floorDouble(player.pos_y), MathHelper.floorDouble(player.pos_z));
        }
        if (!self.is_game_paused) self.effect_renderer.updateEffects();
    }
    self.system_time = currentTimeMillis(self.io);
}

// The mouse and keyboard loops of runTick, its labelled block `label301`.
fn handleInputEvents(self: *Minecraft) anyerror!void {
    while (lwjgl.mouseNext()) {
        if (currentTimeMillis(self.io) -% self.system_time > 200) continue;
        var wheel = lwjgl.getEventDWheel();
        if (wheel != 0) {
            self.the_player.?.inventory.changeCurrentItem(wheel);
            if (self.game_settings.field_22275_c) {
                if (wheel > 0) wheel = 1;
                if (wheel < 0) wheel = -1;
                self.game_settings.field_22272_f += @as(f32, @floatFromInt(wheel)) * 0.25;
            }
        }
        if (self.current_screen == null) {
            if (!self.in_game_has_focus and lwjgl.getEventButtonState()) {
                try self.setIngameFocus();
            } else {
                if (lwjgl.getEventButton() == 0 and lwjgl.getEventButtonState()) {
                    try self.clickMouse(0);
                    self.mouse_ticks_ran = self.ticks_ran;
                }
                if (lwjgl.getEventButton() == 1 and lwjgl.getEventButtonState()) {
                    try self.clickMouse(1);
                    self.mouse_ticks_ran = self.ticks_ran;
                }
                if (lwjgl.getEventButton() == 2 and lwjgl.getEventButtonState()) self.clickMiddleMouseButton();
            }
        } else if (self.current_screen != null) {
            try oop.virtual(GuiScreen, "handleMouseInput", self.current_screen.?, .{});
        }
    }
    if (self.left_click_counter > 0) self.left_click_counter -= 1;
    while (lwjgl.keyboardNext()) {
        if (playerSp(self.the_player.?)) |sp| sp.handleKeyPress(lwjgl.getEventKey(), lwjgl.getEventKeyState());
        if (!lwjgl.getEventKeyState()) continue;
        if (lwjgl.getEventKey() == Keys.f11) {
            self.toggleFullscreen();
            continue;
        }
        if (self.current_screen != null) {
            try oop.virtual(GuiScreen, "handleKeyboardInput", self.current_screen.?, .{});
        } else {
            if (lwjgl.getEventKey() == Keys.escape) try self.displayInGameMenu();
            if (lwjgl.getEventKey() == Keys.s and lwjgl.isKeyDown(Keys.f3)) try self.forceReload();
            if (lwjgl.getEventKey() == Keys.f1) self.game_settings.hide_gui = !self.game_settings.hide_gui;
            if (lwjgl.getEventKey() == Keys.f3) self.game_settings.show_debug_info = !self.game_settings.show_debug_info;
            if (lwjgl.getEventKey() == Keys.f5) self.game_settings.third_person_view = !self.game_settings.third_person_view;
            if (lwjgl.getEventKey() == Keys.f8) self.game_settings.smooth_camera = !self.game_settings.smooth_camera;
            if (lwjgl.getEventKey() == self.game_settings.key_bind_inventory.key_code) try self.displayGuiScreen(self.newInventory(self.the_player.?));
            if (lwjgl.getEventKey() == self.game_settings.key_bind_drop.key_code) oop.virtual(EntityPlayer, "dropCurrentItem", self.the_player.?, .{});
            if (self.isMultiplayerWorld() and lwjgl.getEventKey() == self.game_settings.key_bind_chat.key_code) try self.displayGuiScreen(self.newChat());
        }
        var slot: i32 = 0;
        while (slot < 9) : (slot += 1) {
            if (lwjgl.getEventKey() == Keys.key_1 + slot) self.the_player.?.inventory.current_item = slot;
        }
        if (lwjgl.getEventKey() == self.game_settings.key_bind_toggle_fog.key_code) {
            self.game_settings.setOptionValue(.RENDER_DISTANCE, if (!lwjgl.isKeyDown(Keys.lshift) and !lwjgl.isKeyDown(Keys.rshift)) 1 else -1);
        }
    }
    if (self.current_screen == null) {
        if (lwjgl.isButtonDown(0) and @as(f32, @floatFromInt(self.ticks_ran -% self.mouse_ticks_ran)) >= self.timer.ticks_per_second / 4.0 and self.in_game_has_focus) {
            try self.clickMouse(0);
            self.mouse_ticks_ran = self.ticks_ran;
        }
        if (lwjgl.isButtonDown(1) and @as(f32, @floatFromInt(self.ticks_ran -% self.mouse_ticks_ran)) >= self.timer.ticks_per_second / 4.0 and self.in_game_has_focus) {
            try self.clickMouse(1);
            self.mouse_ticks_ran = self.ticks_ran;
        }
    }
    self.func_6254_a(0, self.current_screen == null and lwjgl.isButtonDown(0) and self.in_game_has_focus);
}

/// java: Minecraft.forceReload()V
fn forceReload(self: *Minecraft) anyerror!void {
    std.log.info("FORCING RELOAD!", .{});
    self.snd_manager.deinit();
    self.snd_manager.* = .init(self.gpa);
    self.snd_manager.loadSoundSettings(self.game_settings);
    self.download_resources_thread.?.reloadResources();
}

/// java: Minecraft.isMultiplayerWorld()Z
pub fn isMultiplayerWorld(self: *const Minecraft) bool {
    return self.the_world != null and self.the_world.?.multiplayer_world;
}

/// java: Minecraft.startWorld(Ljava/lang/String;Ljava/lang/String;J)V
pub fn startWorld(self: *Minecraft, folder: []const u8, name: []const u8, seed: i64) anyerror!void {
    if (self.start_world_override) |start| return start(self, folder, name, seed);
    try self.changeWorld1(null);
    if (try self.save_loader.?.isOldMapFormat(folder)) {
        try self.convertMapFormat(folder, name);
    } else {
        const handler = try self.save_loader.?.getSaveLoader(folder, false);
        const world = try World.initSeed(self.gpa, self.io, handler, name, seed);
        if (world.is_new_world) {
            try self.stat_file_writer.readStat(StatList.createWorldStat.?, 1);
            try self.stat_file_writer.readStat(StatList.startGameStat.?, 1);
            try self.changeWorld2(world, "Generating level");
        } else {
            try self.stat_file_writer.readStat(StatList.loadWorldStat.?, 1);
            try self.stat_file_writer.readStat(StatList.startGameStat.?, 1);
            try self.changeWorld2(world, "Loading level");
        }
    }
}

/// java: Minecraft.usePortal()V
pub fn usePortal(self: *Minecraft) anyerror!void {
    std.log.info("Toggling dimension!!", .{});
    const player = self.the_player.?;
    player.dimension = if (player.dimension == -1) 0 else -1;
    self.the_world.?.setEntityDead(asEntity(player));
    asEntity(self.the_player.?).is_dead = false;
    var x = asEntity(self.the_player.?).pos_x;
    var z = asEntity(self.the_player.?).pos_z;
    const scale: f64 = 8.0;
    const nether = self.the_player.?.dimension == -1;
    if (nether) {
        x /= scale;
        z /= scale;
    } else {
        x *= scale;
        z *= scale;
    }
    self.movePortalPlayer(x, z);
    if (oop.virtual(Entity, "isEntityAlive", asEntity(self.the_player.?), .{})) {
        self.the_world.?.updateEntityWithOptionalForce(asEntity(self.the_player.?), false);
    }
    const provider = (try WorldProvider.getProviderForDimension(self.gpa, if (nether) -1 else 0)).?;
    const world = try World.initCopy(self.gpa, self.io, self.the_world.?, provider);
    try self.changeWorld(world, if (nether) "Entering the Nether" else "Leaving the Nether", self.the_player);
    asEntity(self.the_player.?).world_obj = self.the_world;
    if (oop.virtual(Entity, "isEntityAlive", asEntity(self.the_player.?), .{})) {
        self.movePortalPlayer(x, z);
        self.the_world.?.updateEntityWithOptionalForce(asEntity(self.the_player.?), false);
        var teleporter: Teleporter = .init();
        teleporter.func_4107_a(self.the_world.?, asEntity(self.the_player.?));
    }
}

fn movePortalPlayer(self: *Minecraft, x: f64, z: f64) void {
    const entity = asEntity(self.the_player.?);
    entity.setLocationAndAngles(x, entity.pos_y, z, entity.rotation_yaw, entity.rotation_pitch);
}

/// java: Minecraft.changeWorld1(LWorld;)V
pub fn changeWorld1(self: *Minecraft, world: ?*World) anyerror!void {
    try self.changeWorld2(world, "");
}

/// java: Minecraft.changeWorld2(LWorld;Ljava/lang/String;)V
pub fn changeWorld2(self: *Minecraft, world: ?*World, message: []const u8) anyerror!void {
    try self.changeWorld(world, message, null);
}

// The world that is left behind is the garbage collector's in Java; here it is not freed.
/// java: Minecraft.changeWorld(LWorld;Ljava/lang/String;LEntityPlayer;)V
pub fn changeWorld(self: *Minecraft, world_in: ?*World, message: []const u8, carried: ?*EntityPlayer) anyerror!void {
    if (self.change_world_override) |change| return change(self, world_in, message, carried);
    self.stat_file_writer.func_27175_b();
    try self.stat_file_writer.syncStats();
    self.render_view_entity = null;
    try self.loading_screen.printText(message);
    try self.loading_screen.checkRunning();
    self.loading_screen.displayLoadingString("");
    self.snd_manager.playStreaming(null, 0.0, 0.0, 0.0, 0.0, 0.0);
    if (self.the_world) |old| try old.saveWorldIndirectly(IProgressUpdate.from(LoadingScreenRenderer, self.loading_screen));
    self.the_world = world_in;
    if (world_in) |world| {
        oop.virtual(PlayerController, "func_717_a", self.player_controller.?, .{world});
        if (!self.isMultiplayerWorld()) {
            if (carried == null) self.the_player = world.func_4085_a(EntityPlayer);
        } else if (self.the_player) |player| {
            oop.virtual(Entity, "preparePlayerToSpawn", asEntity(player), .{});
            _ = world.entityJoinedWorld(asEntity(player));
        }
        if (!world.multiplayer_world) try self.func_6255_d(message);
        if (self.the_player == null) {
            self.the_player = try oop.virtual(PlayerController, "createPlayer", self.player_controller.?, .{world});
            oop.virtual(Entity, "preparePlayerToSpawn", asEntity(self.the_player.?), .{});
            oop.virtual(PlayerController, "flipPlayer", self.player_controller.?, .{self.the_player.?});
        }
        if (playerSp(self.the_player.?)) |sp| sp.setMovementInput(.init(self.game_settings));
        self.render_global.changeWorld(world);
        self.effect_renderer.clearEffects(world);
        oop.virtual(PlayerController, "func_6473_b", self.player_controller.?, .{self.the_player.?});
        if (carried != null) world.emptyMethod1();
        self.centreChunks(world.getIChunkProvider());
        world.spawnPlayerWithLoadedChunks(self.the_player.?);
        if (world.is_new_world) try world.saveWorldIndirectly(IProgressUpdate.from(LoadingScreenRenderer, self.loading_screen));
        self.render_view_entity = self.the_player;
    } else {
        self.the_player = null;
    }
    self.system_time = 0;
}

/// java: Minecraft.convertMapFormat(Ljava/lang/String;Ljava/lang/String;)V
fn convertMapFormat(self: *Minecraft, folder: []const u8, name: []const u8) anyerror!void {
    const title = try std.mem.concat(self.gpa, u8, &.{ "Converting World to ", self.save_loader.?.getFormatName() });
    defer self.gpa.free(title);
    try self.loading_screen.printText(title);
    try self.loading_screen.checkRunning();
    self.loading_screen.displayLoadingString("This may take a while :)");
    _ = try self.save_loader.?.convertMapFormat(folder, IProgressUpdate.from(LoadingScreenRenderer, self.loading_screen));
    try self.startWorld(folder, name, 0);
}

/// java: Minecraft.func_6255_d(Ljava/lang/String;)V
fn func_6255_d(self: *Minecraft, message: []const u8) anyerror!void {
    try self.loading_screen.printText(message);
    try self.loading_screen.checkRunning();
    self.loading_screen.displayLoadingString("Building terrain");
    const radius: i32 = 128;
    var done: i32 = 0;
    var total: i32 = radius * 2 / 16 + 1;
    total *= total;
    const provider = self.the_world.?.getIChunkProvider();
    var spawn: ChunkCoordinates = self.the_world.?.getSpawnPoint();
    if (self.the_player) |player| {
        spawn.x = int.d2i(asEntity(player).pos_x);
        spawn.z = int.d2i(asEntity(player).pos_z);
    }
    if (loadOrGenerate(provider)) |chunks| chunks.setCurrentChunkOver(spawn.x >> 4, spawn.z >> 4);
    var dx: i32 = -radius;
    while (dx <= radius) : (dx += 16) {
        var dz: i32 = -radius;
        while (dz <= radius) : (dz += 16) {
            try self.loading_screen.checkRunning();
            self.loading_screen.setLoadingProgress(int.idiv(done *% 100, total));
            done += 1;
            _ = self.the_world.?.getBlockId(spawn.x +% dx, 64, spawn.z +% dz);
            while (self.the_world.?.updatingLighting()) {}
        }
    }
    try self.loading_screen.checkRunning();
    self.loading_screen.displayLoadingString("Simulating world for a bit");
    try self.the_world.?.func_656_j();
}

/// java: Minecraft.installResource(Ljava/lang/String;Ljava/io/File;)V
pub fn installResource(self: *Minecraft, resource: []const u8, file: []const u8) anyerror!void {
    const slash = std.mem.indexOfScalar(u8, resource, '/') orelse return error.StringIndexOutOfBounds;
    const folder = resource[0..slash];
    const name = resource[slash + 1 ..];
    const eql = std.ascii.eqlIgnoreCase;
    if (eql(folder, "sound")) {
        try self.snd_manager.addSound(name, file);
    } else if (eql(folder, "newsound")) {
        try self.snd_manager.addSound(name, file);
    } else if (eql(folder, "streaming")) {
        try self.snd_manager.addStreaming(name, file);
    } else if (eql(folder, "music")) {
        try self.snd_manager.addMusic(name, file);
    } else if (eql(folder, "newmusic")) {
        try self.snd_manager.addMusic(name, file);
    }
}

/// java: Minecraft.getOpenGlCapsChecker()LOpenGlCapsChecker;
pub fn getOpenGlCapsChecker(self: *Minecraft) ?OpenGlCapsChecker {
    return self.gl_capabilities;
}

/// java: Minecraft.func_6241_m()Ljava/lang/String;
pub fn func_6241_m(self: *Minecraft) []const u8 {
    return self.render_global.getDebugInfoRenders();
}

/// java: Minecraft.func_6262_n()Ljava/lang/String;
pub fn func_6262_n(self: *Minecraft) []const u8 {
    return self.render_global.getDebugInfoEntities();
}

/// java: Minecraft.func_21002_o()Ljava/lang/String;
pub fn func_21002_o(self: *Minecraft) []const u8 {
    return self.the_world.?.func_21119_g();
}

// The caller frees the string.
/// java: Minecraft.func_6245_o()Ljava/lang/String;
pub fn func_6245_o(self: *Minecraft, gpa: std.mem.Allocator) std.mem.Allocator.Error![]u8 {
    const world = try self.the_world.?.func_687_d(gpa);
    defer gpa.free(world);
    return std.mem.concat(gpa, u8, &.{ "P: ", self.effect_renderer.getStatistics(), ". T: ", world });
}

/// java: Minecraft.respawn(ZI)V
pub fn respawn(self: *Minecraft, ignore_bed: bool, dimension: i32) anyerror!void {
    if (!self.the_world.?.multiplayer_world and !self.the_world.?.canRespawnHere()) try self.usePortal();
    var bed: ?ChunkCoordinates = null;
    var found: ?ChunkCoordinates = null;
    var from_bed = true;
    if (self.the_player != null and !ignore_bed) {
        bed = self.the_player.?.getPlayerSpawnCoordinate();
        if (bed) |at| {
            found = try EntityPlayer.func_25060_a(self.the_world.?, at);
            if (found == null) oop.virtual(EntityPlayer, "addChatMessage", self.the_player.?, .{"tile.bed.notValid"});
        }
    }
    if (found == null) {
        found = self.the_world.?.getSpawnPoint();
        from_bed = false;
    }
    const spawn = found.?;
    if (loadOrGenerate(self.the_world.?.getIChunkProvider())) |chunks| chunks.setCurrentChunkOver(spawn.x >> 4, spawn.z >> 4);
    self.the_world.?.setSpawnLocation();
    self.the_world.?.updateEntityList();
    var entity_id: i32 = 0;
    if (self.the_player) |player| {
        entity_id = asEntity(player).entity_id;
        self.the_world.?.setEntityDead(asEntity(player));
    }
    self.render_view_entity = null;
    self.the_player = try oop.virtual(PlayerController, "createPlayer", self.player_controller.?, .{self.the_world.?});
    self.the_player.?.dimension = dimension;
    self.render_view_entity = self.the_player;
    oop.virtual(Entity, "preparePlayerToSpawn", asEntity(self.the_player.?), .{});
    if (from_bed) {
        self.the_player.?.setPlayerSpawnCoordinate(bed);
        asEntity(self.the_player.?).setLocationAndAngles(@as(f32, @floatFromInt(spawn.x)) + 0.5, @as(f32, @floatFromInt(spawn.y)) + 0.1, @as(f32, @floatFromInt(spawn.z)) + 0.5, 0.0, 0.0);
    }
    oop.virtual(PlayerController, "flipPlayer", self.player_controller.?, .{self.the_player.?});
    self.the_world.?.spawnPlayerWithLoadedChunks(self.the_player.?);
    if (playerSp(self.the_player.?)) |sp| sp.setMovementInput(.init(self.game_settings));
    asEntity(self.the_player.?).entity_id = entity_id;
    if (playerSp(self.the_player.?)) |sp| sp.func_6420_o();
    oop.virtual(PlayerController, "func_6473_b", self.player_controller.?, .{self.the_player.?});
    try self.func_6255_d("Respawning");
    if (self.current_screen != null and self.current_screen.?.base.kind == .game_over) try self.displayGuiScreen(null);
}

/// java: Minecraft.func_6269_a(Ljava/lang/String;Ljava/lang/String;)V
pub fn func_6269_a(gpa: std.mem.Allocator, io: std.Io, username: ?[]const u8, session_id: ?[]const u8) anyerror!*Minecraft {
    return startMainThread(gpa, io, username, session_id, null);
}

// The AWT frame, the game thread and the window listener belong to the entry point, which calls
// `run` on the result. The strings must outlive it.
/// java: Minecraft.startMainThread(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;)V
/// java: MinecraftImpl.<init>(Ljava/awt/Component;Ljava/awt/Canvas;LMinecraftApplet;IIZLjava/awt/Frame;)V
pub fn startMainThread(gpa: std.mem.Allocator, io: std.Io, username: ?[]const u8, session_id: ?[]const u8, server: ?[]const u8) anyerror!*Minecraft {
    const canvas = try gpa.create(MouseHelper.Component);
    canvas.* = .{ .width = 854, .height = 480 };
    const self = try init(gpa, io, canvas, null, 854, 480, false);
    self.minecraft_uri = "www.minecraft.net";
    const session = try gpa.create(Session);
    if (username != null and session_id != null) {
        session.* = .init(username.?, session_id.?);
    } else {
        session.* = .init(try playerName(gpa, io), "");
    }
    self.session = session;
    if (server) |address| {
        const host, const port = try splitServer(address);
        self.setServer(host, port);
    }
    return self;
}

fn playerName(gpa: std.mem.Allocator, io: std.Io) std.mem.Allocator.Error![]u8 {
    return std.fmt.allocPrint(gpa, "Player{d}", .{int.lrem(currentTimeMillis(io), 1000)});
}

// String.split(":") drops trailing empty strings; the first two parts are the host and the port.
fn splitServer(address: []const u8) !struct { []const u8, i32 } {
    var parts = std.mem.splitScalar(u8, std.mem.trimEnd(u8, address, ":"), ':');
    const host = parts.first();
    const port = parts.next() orelse return error.ArrayIndexOutOfBounds;
    return .{ host, try int.parseInt(port) };
}

/// java: Minecraft.getSendQueue()LNetClientHandler;
pub fn getSendQueue(self: *Minecraft) ?*NetClientHandler {
    const player = self.the_player orelse return null;
    return if (oop.instanceOf(EntityClientPlayerMP, player)) oop.cast(EntityClientPlayerMP, player).send_queue else null;
}

/// java: Minecraft.main([Ljava/lang/String;)V
pub fn main(gpa: std.mem.Allocator, io: std.Io, args: []const []const u8) anyerror!*Minecraft {
    var username: []const u8 = try playerName(gpa, io);
    if (args.len > 0) username = args[0];
    var session_id: []const u8 = "-";
    if (args.len > 1) session_id = args[1];
    return func_6269_a(gpa, io, username, session_id);
}

/// java: Minecraft.isGuiEnabled()Z
pub fn isGuiEnabled() bool {
    return the_minecraft == null or !the_minecraft.?.game_settings.hide_gui;
}

/// java: Minecraft.isFancyGraphicsEnabled()Z
pub fn isFancyGraphicsEnabled() bool {
    return the_minecraft != null and the_minecraft.?.game_settings.fancy_graphics;
}

/// java: Minecraft.isAmbientOcclusionEnabled()Z
pub fn isAmbientOcclusionEnabled() bool {
    return the_minecraft != null and the_minecraft.?.game_settings.ambient_occlusion;
}

/// java: Minecraft.isDebugInfoEnabled()Z
pub fn isDebugInfoEnabled() bool {
    return the_minecraft != null and the_minecraft.?.game_settings.show_debug_info;
}

/// java: Minecraft.lineIsCommand(Ljava/lang/String;)Z
pub fn lineIsCommand(_: *Minecraft, _: []const u8) bool {
    return false;
}
