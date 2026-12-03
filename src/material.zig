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
};
