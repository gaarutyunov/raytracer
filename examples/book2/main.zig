const std = @import("std");
const spear = @import("spear");
const options = @import("options");
const Camera = spear.Camera;
const vec = spear.vec;
const World = spear.World;
const Scene = spear.Scene;

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    var arena: std.heap.ArenaAllocator = .init(init.gpa);
    defer arena.deinit();
    const gpa = arena.allocator();
    var prng: std.Random.DefaultPrng = .init(42);
    const rand = prng.random();

    var builder: World.Builder = try .init(gpa, .{});
    const ground = try builder.append(gpa, .material, .lambertian, .{
        .texture = try builder.append(gpa, .texture, .solid_color, .{
            .albedo = .{ 0.48, 0.83, 0.53 },
        }),
    });
    const glass_sphere = try builder.append(gpa, .object, .sphere, .{
        .static = .{
            .center = .{ 360, 150, 145 },
            .radius = 70,
            .material = try builder.append(gpa, .material, .dielectric, .{
                .refraction_index = 1.5,
            }),
        },
    });
    _ = try builder.append(gpa, .light, .sphere, .{
        .static = .{
            .center = .{ 360, 150, 145 },
            .radius = 70,
            .material = 0,
        },
    });

    var objects: []u32 = try gpa.alloc(u32, 11);
    _ = &objects;
    @memcpy(objects, &[_]u32{
        glass_sphere,
        blk: {
            const n: u32 = 20;
            var boxes: []u32 = try gpa.alloc(u32, n * n);

            for (0..n) |i| {
                const fi: vec.Float = @floatFromInt(i);
                for (0..n) |j| {
                    const fj: vec.Float = @floatFromInt(j);
                    const w: vec.Float = 100;
                    const x0 = -1000.0 + fi * w;
                    const z0 = -1000.0 + fj * w;
                    const y0 = 0.0;
                    const x1 = x0 + w;
                    const y1 = 1 + 100 * rand.float(vec.Float);
                    const z1 = z0 + w;

                    const sides = try builder.addMany(gpa, .object, 6);
                    boxes[i * n + j] = try builder.append(gpa, .object, .box, .{
                        .all = builder.objects.items,
                        .objects = sides,
                        .a = .{ x0, y0, z0 },
                        .b = .{ x1, y1, z1 },
                        .material = ground,
                    });
                }
            }
            break :blk try builder.append(gpa, .object, .tree, .{
                .all = builder.objects.items,
                .objects = boxes,
                .gpa = gpa,
            });
        },
        try builder.append(gpa, .object, .quad, .{
            .q = .{ 123, 554, 147 },
            .u = .{ 300, 0, 0 },
            .v = .{ 0, 0, 265 },
            .material = try builder.append(gpa, .material, .diffuse_light, .{
                .texture = try builder.append(gpa, .texture, .solid_color, .{
                    .albedo = @splat(7),
                }),
            }),
        }),
        blk: {
            const center1: vec.Point3 = .{ 400, 400, 200 };
            const center2 = center1 + vec.Vec3{ 30, 0, 0 };
            break :blk try builder.append(gpa, .object, .sphere, .{
                .moving = .{
                    .center1 = center1,
                    .center2 = center2,
                    .radius = 50,
                    .material = try builder.append(gpa, .material, .lambertian, .{
                        .texture = try builder.append(gpa, .texture, .solid_color, .{
                            .albedo = .{ 0.7, 0.3, 0.1 },
                        }),
                    }),
                },
            });
        },
        try builder.append(gpa, .object, .sphere, .{
            .static = .{
                .center = .{ 260, 150, 45 },
                .radius = 50,
                .material = try builder.append(gpa, .material, .dielectric, .{
                    .refraction_index = 1.5,
                }),
            },
        }),
        try builder.append(gpa, .object, .sphere, .{
            .static = .{
                .center = .{ 0, 150, 145 },
                .radius = 50,
                .material = try builder.append(gpa, .material, .metal, .{
                    .albedo = .{ 0.8, 0.8, 0.9 },
                    .fuzz = 1.0,
                }),
            },
        }),
        try builder.append(gpa, .object, .sphere, .{
            .static = .{
                .center = .{ 400, 200, 400 },
                .radius = 100,
                .material = try builder.append(gpa, .material, .lambertian, .{
                    .texture = try builder.append(gpa, .texture, .image, .{
                        .gpa = gpa,
                        .data = @embedFile("earthmap.jpg"),
                    }),
                }),
            },
        }),
        try builder.append(gpa, .object, .sphere, .{
            .static = .{
                .center = .{ 220, 280, 300 },
                .radius = 80,
                .material = try builder.append(gpa, .material, .lambertian, .{
                    .texture = try builder.append(gpa, .texture, .noise, .{
                        .generator = try builder.append(gpa, .noise, .perlin, .{
                            .rand = rand,
                        }),
                        .scale = 0.2,
                    }),
                }),
            },
        }),
        blk: {
            const white = try builder.append(gpa, .material, .lambertian, .{
                .texture = try builder.append(gpa, .texture, .solid_color, .{
                    .albedo = @splat(0.73),
                }),
            });
            const n: u32 = 1000;
            var boxes: []u32 = try gpa.alloc(u32, n);

            for (0..n) |i| {
                boxes[i] = try builder.append(gpa, .object, .sphere, .{
                    .static = .{
                        .center = vec.randomRange(rand, 0, 165),
                        .radius = 10,
                        .material = white,
                    },
                });
            }

            const tree = try builder.append(gpa, .object, .tree, .{
                .gpa = gpa,
                .objects = boxes,
                .all = builder.objects.items,
            });

            const rotate_y = try builder.append(gpa, .object, .rotate_y, .{
                .object = tree,
                .angle = 15,
                .bbox = builder.objects.items[tree].boundingBox(),
            });

            break :blk try builder.append(gpa, .object, .translate, .{
                .object = rotate_y,
                .offset = .{ -100, 270, 395 },
                .bbox = builder.objects.items[rotate_y].boundingBox(),
            });
        },
        blk: {
            const boundary = try builder.append(gpa, .object, .sphere, .{
                .static = .{
                    .center = .{ 0, 0, 0 },
                    .radius = 5000,
                    .material = try builder.append(gpa, .material, .dielectric, .{
                        .refraction_index = 1.5,
                    }),
                },
            });

            break :blk try builder.append(gpa, .object, .constant_medium, .{
                .boundary = boundary,
                .density = 0.0001,
                .material = try builder.append(gpa, .material, .isotropic, .{
                    .texture = try builder.append(gpa, .texture, .solid_color, .{
                        .albedo = @splat(1),
                    }),
                }),
                .bbox = builder.objects.items[boundary].boundingBox(),
            });
        },
        try builder.append(gpa, .object, .constant_medium, .{
            .boundary = glass_sphere,
            .density = 0.2,
            .material = try builder.append(gpa, .material, .isotropic, .{
                .texture = try builder.append(gpa, .texture, .solid_color, .{
                    .albedo = .{ 0.2, 0.4, 0.9 },
                }),
            }),
            .bbox = builder.objects.items[glass_sphere].boundingBox(),
        }),
    });

    _ = try builder.append(gpa, .light, .quad, .{
        .q = .{ 123, 554, 147 },
        .u = .{ 300, 0, 0 },
        .v = .{ 0, 0, 265 },
        .material = 0,
    });
    _ = try builder.append(gpa, .light, .sphere, .{
        .static = .{
            .center = .{ 260, 150, 45 },
            .radius = 50,
            .material = 0,
        },
    });

    const scene: Scene = .{
        .world = try builder.build(gpa, .list, objects),
        .camera = try .init(.{
            .max_depth = 4,
            .samples_per_pixel = options.samples_per_pixel,
            .background_color = @splat(0),
            .size = .{
                .aspect_ratio = 1.0,
                .image_width = options.image_width,
            },
            .orientation = .{
                .look_from = .{ 478, 278, -600 },
                .look_at = .{ 278, 278, 0 },
                .vup = .{ 0, 1, 0 },
                .vfov = 40,
            },
        }),
    };

    try scene.render(gpa, io, 0, options.output, null);
}
