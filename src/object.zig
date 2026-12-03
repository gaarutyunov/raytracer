const std = @import("std");
const vec = @import("vec.zig");
const Ray = @import("Ray.zig");
const Hit = @import("Hit.zig");
const Interval = @import("Interval.zig");
const World = @import("World.zig");
const Material = @import("material.zig").Material;
const BoundingBox = @import("BoundingBox.zig");
const UnionInit = @import("utils.zig").UnionInit;
const Point3 = vec.Point3;
const Vec3 = vec.Vec3;

pub const Object = union(enum) {
    sphere: @import("objects/Sphere.zig"),
    quad: @import("objects/Quad.zig"),
    disk: @import("objects/Disk.zig"),
    ring: @import("objects/Ring.zig"),
    triangle: @import("objects/Triangle.zig"),
    list: @import("objects/List.zig"),
    tree: @import("objects/Tree.zig"),
    box: @import("objects/Box.zig"),
    translate: @import("objects/Translate.zig"),
    rotate_y: @import("objects/RotateY.zig"),
    constant_medium: @import("objects/ConstantMedium.zig"),

    pub const init = UnionInit(Object).init;

    pub fn hit(self: Object, world: World, rand: std.Random, ray: Ray, ray_t: Interval) ?Hit {
        return switch (self) {
            inline else => |m| m.hit(world, rand, ray, ray_t),
        };
    }

    pub fn boundingBox(self: Object) BoundingBox {
        return switch (self) {
            inline else => |m| m.boundingBox(),
        };
    }
};

test "init" {
    const quad: Object = try .init(.quad, .{
        .q = .{ 0, 0, 0 },
        .u = .{ 0, 0, 0 },
        .v = .{ 0, 0, 0 },
        .material = try .init(.lambertian, .{ .color = .{ 0, 0, 0 } }),
    });

    switch (quad) {
        .quad => {},
        else => return error.NotQuad,
    }
}
