const MapColor = @This();

pub var mapColorArray: [16]?*MapColor = @splat(null);
pub var airColor: MapColor = undefined;
pub var grassColor: MapColor = undefined;
pub var sandColor: MapColor = undefined;
pub var clothColor: MapColor = undefined;
pub var tntColor: MapColor = undefined;
pub var iceColor: MapColor = undefined;
pub var ironColor: MapColor = undefined;
pub var foliageColor: MapColor = undefined;
pub var snowColor: MapColor = undefined;
pub var clayColor: MapColor = undefined;
pub var dirtColor: MapColor = undefined;
pub var stoneColor: MapColor = undefined;
pub var waterColor: MapColor = undefined;
pub var woodColor: MapColor = undefined;

var initialized = false;

color_value: i32,
color_index: i32,

/// java: MapColor.<clinit>()V
pub fn clinit() void {
    if (initialized) return;
    initialized = true;
    mapColorArray = @splat(null);
    airColor.init(0, 0);
    grassColor.init(1, 8368696);
    sandColor.init(2, 16247203);
    clothColor.init(3, 10987431);
    tntColor.init(4, 16711680);
    iceColor.init(5, 10526975);
    ironColor.init(6, 10987431);
    foliageColor.init(7, 31744);
    snowColor.init(8, 16777215);
    clayColor.init(9, 10791096);
    dirtColor.init(10, 12020271);
    stoneColor.init(11, 7368816);
    waterColor.init(12, 4210943);
    woodColor.init(13, 6837042);
}

/// java: MapColor.<init>(II)V
fn init(self: *MapColor, color_index: i32, color_value: i32) void {
    self.color_index = color_index;
    self.color_value = color_value;
    mapColorArray[@intCast(color_index)] = self;
}
