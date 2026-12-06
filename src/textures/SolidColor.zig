const vec = @import("../vec.zig");
const World = @import("../World.zig");
const Hit = @import("../Hit.zig");

albedo: vec.Color,

pub const Options = struct { albedo: vec.Color };

pub fn init(options: Options) @This() {
    return .{ .albedo = options.albedo };
}

pub fn color(self: @This(), _: World, comptime _: u32, _: Hit) vec.Color {
    return self.albedo;
}
