const std = @import("std");
const Object = @import("../object.zig").Object;
const Texture = @import("../texture.zig").Texture;
const Camera = @import("../Camera.zig");
const Noise = @import("../noise.zig").Noise;
const vec = @import("../vec.zig");
const zigimg = @import("zigimg");

const Self = @This();

world: Object,
camera: Camera,

pub fn init(gpa: std.mem.Allocator, rand: std.Random) !Self {
    const generator = try gpa.create(Noise);
    generator.* = try .init(.perlin, .{ .rand = rand });

    const texture: Texture = try .init(.noise, .{
        .generator = generator,
        .scale = 4,
    });

    var objects = try gpa.alloc(Object, 2);
    objects[0] = try .init(.sphere, .{
        .static = .{
            .center = .{ 0, -1000, 0 },
            .radius = 1000,
            .material = try .init(.lambertian, .{ .texture = texture }),
        },
    });
    objects[1] = try .init(.sphere, .{
        .static = .{
            .center = .{ 0, 2, 0 },
            .radius = 2,
            .material = try .init(.lambertian, .{ .texture = texture }),
        },
    });

    return .{
        .world = try .init(.list, .{ .objects = objects }),
        .camera = try .init(.{}),
    };
}
