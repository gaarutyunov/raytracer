const std = @import("std");
const Object = @import("../object.zig").Object;
const Texture = @import("../texture.zig").Texture;
const Camera = @import("../Camera.zig");
const vec = @import("../vec.zig");
const zigimg = @import("zigimg");

const Self = @This();

world: Object,
camera: Camera,

pub fn init(gpa: std.mem.Allocator, _: std.Random) !Self {
    const texture: Texture = try .init(.checker, .{
        .gpa = gpa,
        .scale = 0.05,
        .even = .{ .color = .{ 0.2, 0.3, 0.1 } },
        .odd = .{ .color = .{ 0.9, 0.9, 0.9 } },
    });

    var objects = try gpa.alloc(Object, 2);
    objects[0] = try .init(.sphere, .{
        .static = .{
            .center = .{ 0, -10, 0 },
            .radius = 10,
            .material = try .init(.lambertian, .{ .texture = texture }),
        },
    });
    objects[1] = try .init(.sphere, .{
        .static = .{
            .center = .{ 0, 10, 0 },
            .radius = 10,
            .material = try .init(.lambertian, .{ .texture = texture }),
        },
    });

    return .{
        .world = try .init(.list, .{ .objects = objects }),
        .camera = try .init(.{}),
    };
}
