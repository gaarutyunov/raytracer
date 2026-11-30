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
    var list: std.ArrayList(Object) = try .initCapacity(gpa, 20);
    const ground: Material = try .init(.lambertian, .{
        .color = .{ 0.48, 0.83, 0.53 },
    });

    try list.appendSlice(gpa, &.{
        try .init(.tree, .{
            .gpa = gpa,
            .objects = blk: {
                const n: usize = 20;
                var boxes: std.ArrayList(Object) = try .initCapacity(gpa, n * n);

                for (0..n) |i| {
                    const fi: f64 = @floatFromInt(i);
                    for (0..n) |j| {
                        const fj: f64 = @floatFromInt(j);
                        const w: f64 = 100;
                        const x0 = -1000.0 + fi * w;
                        const z0 = -1000.0 + fj * w;
                        const y0 = 0.0;
                        const x1 = x0 + w;
                        const y1 = 1 + 100 * rand.float(f64);
                        const z1 = z0 + w;

                        try boxes.append(gpa, try .init(.box, .{
                            .gpa = gpa,
                            .a = .{ x0, y0, z0 },
                            .b = .{ x1, y1, z1 },
                            .material = ground,
                        }));
                    }
                }

                break :blk boxes.items;
            },
        }),
        try .init(.quad, .{
            .q = .{ 123, 554, 147 },
            .u = .{ 300, 0, 0 },
            .v = .{ 0, 0, 265 },
            .material = try .init(.diffuse_light, .{
                .color = .{ 7, 7, 7 },
            }),
        }),
        blk: {
            const center1: vec.Point3 = .{ 400, 400, 200 };
            const center2 = center1 + vec.Vec3{ 30, 0, 0 };
            break :blk try .init(.sphere, .{
                .moving = .{
                    .center1 = center1,
                    .center2 = center2,
                    .radius = 50,
                    .material = try .init(.lambertian, .{
                        .color = .{ 0.7, 0.3, 0.1 },
                    }),
                },
            });
        },
        try .init(.sphere, .{
            .static = .{
                .center = .{ 260, 150, 45 },
                .radius = 50,
                .material = try .init(.dielectric, .{
                    .refraction_index = 1.5,
                }),
            },
        }),
        try .init(.sphere, .{
            .static = .{
                .center = .{ 0, 150, 145 },
                .radius = 50,
                .material = try .init(.metal, .{
                    .albedo = .{ 0.8, 0.8, 0.9 },
                    .fuzz = 1.0,
                }),
            },
        }),
        try .init(.sphere, .{
            .static = .{
                .center = .{ 400, 200, 400 },
                .radius = 100,
                .material = try .init(.lambertian, .{
                    .texture = try .init(.image, .{
                        .gpa = gpa,
                        .data = @embedFile("../assets/earthmap.jpg"),
                    }),
                }),
            },
        }),
        blk: {
            const generator = try gpa.create(Noise);
            generator.* = try .init(.perlin, .{
                .rand = rand,
            });
            break :blk try .init(.sphere, .{
                .static = .{
                    .center = .{ 220, 280, 300 },
                    .radius = 80,
                    .material = try .init(.lambertian, .{
                        .texture = try .init(.noise, .{
                            .generator = generator,
                            .scale = 0.2,
                        }),
                    }),
                },
            });
        },
        blk: {
            const tree = try gpa.create(Object);
            tree.* = try .init(.tree, .{
                .gpa = gpa,
                .objects = blk1: {
                    const n: usize = 1000;
                    var boxes: std.ArrayList(Object) = try .initCapacity(gpa, n);
                    const white: Material = try .init(.lambertian, .{
                        .color = @splat(0.73),
                    });

                    for (0..n) |_| {
                        try boxes.append(gpa, try .init(.sphere, .{
                            .static = .{
                                .center = vec.randomRange(rand, 0, 165),
                                .radius = 10,
                                .material = white,
                            },
                        }));
                    }

                    break :blk1 boxes.items;
                },
            });

            const rotate_y = try gpa.create(Object);
            rotate_y.* = try .init(.rotate_y, .{
                .object = tree,
                .angle = 15,
            });

            break :blk try .init(.translate, .{
                .object = rotate_y,
                .offset = .{ -100, 270, 395 },
            });
        },
        blk: {
            const boundary = try gpa.create(Object);
            boundary.* = try .init(.sphere, .{
                .static = .{
                    .center = .{ 0, 0, 0 },
                    .radius = 5000,
                    .material = try .init(.dielectric, .{
                        .refraction_index = 1.5,
                    }),
                },
            });

            break :blk try .init(.constant_medium, .{
                .boundary = boundary,
                .density = 0.0001,
                .rand = rand,
                .material = .{ .color = @splat(1) },
            });
        },
    });

    {
        const boundary = try gpa.create(Object);
        boundary.* = try .init(.sphere, .{
            .static = .{
                .center = .{ 360, 150, 145 },
                .radius = 70,
                .material = try .init(.dielectric, .{
                    .refraction_index = 1.5,
                }),
            },
        });

        try list.appendSlice(gpa, &.{
            boundary.*,
            try .init(.constant_medium, .{
                .boundary = boundary,
                .density = 0.2,
                .rand = rand,
                .material = .{ .color = .{ 0.2, 0.4, 0.9 } },
            }),
        });
    }

    return .{
        .world = try .init(.list, .{
            .objects = list.items,
        }),
        .camera = try .init(.{
            .max_depth = 4,
            .samples_per_pixel = 250,
            .background_color = @splat(0),
            .size = .{
                .aspect_ratio = 1.0,
                .image_width = 400,
            },
            .orientation = .{
                .look_from = .{ 478, 278, -600 },
                .look_at = .{ 278, 278, 0 },
                .vup = .{ 0, 1, 0 },
                .vfov = 40,
            },
        }),
    };
}
