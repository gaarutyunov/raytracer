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

pub fn emit(self: @This(), u: f64, v: f64, p: @Vector(3, f64)) vec.Color {
    return self.texture.color(u, v, p);
}
