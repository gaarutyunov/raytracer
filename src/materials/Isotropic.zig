const std = @import("std");
const Ray = @import("../Ray.zig");
const vec = @import("../vec.zig");
const Hit = @import("../Hit.zig");
const Scatter = @import("../Scatter.zig");
const World = @import("../World.zig");

texture: usize,

pub const Options = struct { texture: usize };

pub fn init(opts: Options) @This() {
    return .{
        .texture = opts.texture,
    };
}

pub fn scatter(
    self: @This(),
    world: World,
    _: std.Random,
    _: Ray,
    rec: Hit,
) ?Scatter {
    return .{
        .behaviour = .{ .diffuse = .{ .pdf = .{ .sphere = .{} } } },
        .attenuation = world.color(self.texture, rec),
    };
}

pub fn scatteringPDF(
    _: @This(),
    _: World,
    _: std.Random,
    _: Ray,
    _: Hit,
    _: Ray,
) f64 {
    return 1.0 / (4.0 * std.math.pi);
}
