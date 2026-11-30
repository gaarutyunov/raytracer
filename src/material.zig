const Ray = @import("Ray.zig");
const Texture = @import("texture.zig").Texture;
const vec = @import("vec.zig");
const std = @import("std");
const UnionInit = @import("utils.zig").UnionInit;
const Color = vec.Color;
const Hit = @import("Hit.zig");

pub const Material = union(enum) {
    lambertian: @import("materials/Lambertian.zig"),
    metal: @import("materials/Metal.zig"),
    dielectric: @import("materials/Dielectric.zig"),
    diffuse_light: @import("materials/DiffuseLight.zig"),
    isotropic: @import("materials/Isotropic.zig"),

    pub const init = UnionInit(Material).init;

    pub fn emit(
        self: @This(),
        u: f64,
        v: f64,
        p: vec.Point3,
    ) vec.Color {
        return switch (self) {
            inline else => |m| if (std.meta.hasFn(@TypeOf(m), "emit"))
                m.emit(u, v, p)
            else
                .{ 0, 0, 0 },
        };
    }

    pub fn scatter(
        self: @This(),
        rand: std.Random,
        r_in: Ray,
        rec: Hit,
    ) ?struct { Ray, Color } {
        return switch (self) {
            inline else => |m| if (std.meta.hasFn(@TypeOf(m), "scatter"))
                m.scatter(rand, r_in, rec)
            else
                null,
        };
    }
};
