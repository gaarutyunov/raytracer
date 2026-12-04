const std = @import("std");
const Camera = @import("../Camera.zig");
const vec = @import("../vec.zig");
const zigimg = @import("zigimg");
const World = @import("../World.zig");
const Sphere = @import("../objects/Sphere.zig");

const Self = @This();

world: World,
camera: Camera,

pub fn init(gpa: std.mem.Allocator, rand: std.Random) !Self {
    var builder: World.Builder = try .init(gpa, .{});

    _ = try builder.append(gpa, .object, .quad, .{
        .q = .{ -10, 0, -12 },
        .u = .{ 20, 0, 0 },
        .v = .{ 0, 0, 20 },
        .material = try builder.append(gpa, .material, .lambertian, .{
            .texture = try builder.append(gpa, .texture, .checker, .{
                .gpa = gpa,
                .scale = 0.05,
                .even = try builder.append(gpa, .texture, .solid_color, .{
                    .albedo = .{ 0.2, 0.3, 0.1 },
                }),
                .odd = try builder.append(gpa, .texture, .solid_color, .{
                    .albedo = .{ 0.9, 0.9, 0.9 },
                }),
            }),
        }),
    });

    const n: usize = 22;

    for (0..n) |i| {
        const a: f64 = @floatFromInt(@as(i64, @intCast(i)) - n / 2);
        for (0..n) |j| {
            const b: f64 = @floatFromInt(@as(i64, @intCast(j)) - n / 2);
            const choose_mat = rand.float(f64);
            const center: vec.Point3 = .{
                a + 0.9 * rand.float(f64),
                0.2,
                b + 0.9 * rand.float(f64),
            };

            if (vec.length(center - vec.Point3{ 4, 0.2, 0 }) > 0.9) {
                if (choose_mat < 0.8) {
                    _ = try builder.append(gpa, .object, .sphere, .{
                        .moving = .{
                            .center1 = center,
                            .center2 = center + vec.Vec3{ 0, 0.5 * rand.float(f64), 0 },
                            .radius = 0.2,
                            .material = try builder.append(gpa, .material, .lambertian, .{
                                .texture = try builder.append(gpa, .texture, .solid_color, .{
                                    .albedo = vec.random(rand) * vec.random(rand),
                                }),
                            }),
                        },
                    });
                } else if (choose_mat < 0.95) {
                    _ = try builder.append(gpa, .object, .sphere, .{
                        .static = .{
                            .center = center,
                            .radius = 0.2,
                            .material = try builder.append(gpa, .material, .metal, .{
                                .albedo = vec.randomRange(rand, 0.5, 1.0),
                                .fuzz = 0.5 * rand.float(f64),
                            }),
                        },
                    });
                } else {
                    _ = try builder.append(gpa, .object, .sphere, .{
                        .static = .{
                            .center = center,
                            .radius = 0.2,
                            .material = try builder.append(gpa, .material, .dielectric, .{
                                .refraction_index = 1.5,
                            }),
                        },
                    });
                    _ = try builder.append(gpa, .light, .sphere, .{
                        .static = .{
                            .center = center,
                            .radius = 0.2,
                            .material = 0,
                        },
                    });
                }
            }
        }
    }

    _ = try builder.append(gpa, .object, .sphere, .{
        .static = .{
            .center = .{ 0, 1, 0 },
            .radius = 1.0,
            .material = try builder.append(gpa, .material, .dielectric, .{
                .refraction_index = 1.5,
            }),
        },
    });
    _ = try builder.append(gpa, .light, .sphere, .{
        .static = .{
            .center = .{ 0, 1, 0 },
            .radius = 1.0,
            .material = 0,
        },
    });
    _ = try builder.append(gpa, .object, .sphere, .{
        .static = .{
            .center = .{ -4, 1, 0 },
            .radius = 1.0,
            .material = try builder.append(gpa, .material, .lambertian, .{
                .texture = try builder.append(gpa, .texture, .solid_color, .{
                    .albedo = .{ 0.4, 0.2, 0.1 },
                }),
            }),
        },
    });
    _ = try builder.append(gpa, .object, .sphere, .{
        .static = .{
            .center = .{ 4, 1, 0 },
            .radius = 1.0,
            .material = try builder.append(gpa, .material, .metal, .{
                .albedo = .{ 0.7, 0.6, 0.5 },
                .fuzz = 0.0,
            }),
        },
    });

    return .{
        .world = try builder.build(gpa, .tree, &.{}),
        .camera = try .init(.{
            .max_depth = 50,
            .samples_per_pixel = 10000,
            .focus = .{
                .defocus_angle = 0.6,
            },
        }),
    };
}
