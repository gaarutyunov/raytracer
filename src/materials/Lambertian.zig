const std = @import("std");
const Ray = @import("../Ray.zig");
const Texture = @import("../texture.zig").Texture;
const vec = @import("../vec.zig");
const Hit = @import("../Hit.zig");

texture: Texture,

pub const Options = union(enum) { color: vec.Color, texture: Texture };

pub fn init(opts: Options) @This() {
    return .{
        .texture = switch (opts) {
            .color => |c| .{
                .solid_color = .{ .albedo = c },
            },
            .texture => |t| t,
        },
    };
}

pub fn scatter(
    self: @This(),
    rand: std.Random,
    r_in: Ray,
    rec: Hit,
) ?struct { Ray, vec.Color } {
    var scatter_direction = rec.normal + vec.randomUnit(rand);

    if (vec.isNearZero(scatter_direction)) scatter_direction = rec.normal;

    return .{
        .init(rec.p, scatter_direction, r_in.time),
        self.texture.color(rec.u, rec.v, rec.p),
    };
}
