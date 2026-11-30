const std = @import("std");
const Object = @import("../object.zig").Object;
const Texture = @import("../texture.zig").Texture;
const Material = @import("../material.zig").Material;
const Noise = @import("../noise.zig").Noise;
const Camera = @import("../Camera.zig");
const vec = @import("../vec.zig");
const zigimg = @import("zigimg");

const Self = @This();

world: Object,
camera: Camera,

pub fn init(gpa: std.mem.Allocator, rand: std.Random) !Self {
    const generator = try gpa.create(Noise);
    generator.* = try .init(.perlin, .{
        .rand = rand,
    });
    const noise_texture: Texture = try .init(.noise, .{
        .generator = generator,
        .scale = 4,
    });

    const diffuse_light: Material = try .init(.diffuse_light, .{
        .color = .{ 4, 4, 4 },
    });

    return .{
        .world = try .init(.list, .{
            .objects = &.{
                try .init(.sphere, .{
                    .static = .{
                        .center = .{ 0, -1000, 0 },
                        .radius = 1000,
                        .material = try .init(.lambertian, .{
                            .texture = noise_texture,
                        }),
                    },
                }),
                try .init(.sphere, .{
                    .static = .{
                        .center = .{ 0, 2, 0 },
                        .radius = 2,
                        .material = try .init(.lambertian, .{
                            .texture = noise_texture,
                        }),
                    },
                }),
                try .init(.quad, .{
                    .q = .{ 3, 1, -2 },
                    .u = .{ 2, 0, 0 },
                    .v = .{ 0, 2, 0 },
                    .material = diffuse_light,
                }),
                try .init(.sphere, .{
                    .static = .{
                        .center = .{ 0, 7, 0 },
                        .radius = 2,
                        .material = diffuse_light,
                    },
                }),
            },
        }),
        .camera = try .init(.{
            .orientation = .{
                .look_from = .{ 26, 3, 6 },
                .look_at = .{ 0, 2, 0 },
                .vup = .{ 0, 1, 0 },
            },
            .background_color = .{ 0, 0, 0 },
        }),
    };
}
