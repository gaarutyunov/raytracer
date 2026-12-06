const std = @import("std");
const Ray = @import("../Ray.zig");
const vec = @import("../vec.zig");
const Hit = @import("../Hit.zig");
const Scatter = @import("../Scatter.zig");
const World = @import("../World.zig");

texture: u32,

pub const Options = struct { texture: u32 };

pub fn init(opts: Options) @This() {
    return .{
        .texture = opts.texture,
    };
}

pub fn scatter(
    self: @This(),
    world: World,
    comptime depth: u32,
    _: anytype,
    _: Ray,
    rec: Hit,
) ?Scatter {
    return .{
        .behaviour = .{ .diffuse = .{ .pdf = .{ .sphere = .{} } } },
        .attenuation = world.color(self.texture, depth + 1, rec),
    };
}

pub fn scatteringPDF(
    _: @This(),
    _: World,
    comptime _: u32,
    _: anytype,
    _: Ray,
    _: Hit,
    _: Ray,
) vec.Float {
    return 1.0 / (4.0 * std.math.pi);
}
