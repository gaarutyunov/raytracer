const std = @import("std");
const spear = @import("spear");
const options = @import("options");
const Sampler = spear.Sampler;
const vec = spear.vec;
const World = spear.World;
const cpu = spear.cpu;

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    var arena: std.heap.ArenaAllocator = .init(init.gpa);
    defer arena.deinit();
    const gpa = arena.allocator();
    var prng: std.Random.DefaultPrng = .init(42);
    const rand = prng.random();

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

    const n: u32 = 22;

    for (0..n) |i| {
        const a: vec.Float = @floatFromInt(@as(i64, @intCast(i)) - n / 2);
        for (0..n) |j| {
            const b: vec.Float = @floatFromInt(@as(i64, @intCast(j)) - n / 2);
            const choose_mat = rand.float(vec.Float);
            const center: vec.Point3 = .{
                a + 0.9 * rand.float(vec.Float),
                0.2,
                b + 0.9 * rand.float(vec.Float),
            };

            if (vec.length(center - vec.Point3{ 4, 0.2, 0 }) > 0.9) {
                if (choose_mat < 0.8) {
                    _ = try builder.append(gpa, .object, .sphere, .{
                        .moving = .{
                            .center1 = center,
                            .center2 = center + vec.Vec3{ 0, 0.5 * rand.float(vec.Float), 0 },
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
                                .fuzz = 0.5 * rand.float(vec.Float),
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

    const sampler: Sampler = .init(.{
        .max_depth = options.max_depth,
        .samples_per_pixel = options.samples_per_pixel,
        .image_width = options.image_width,
        .defocus_angle = 0.6,
    });

    const world = try builder.build(.{
        .gpa = gpa,
        .root_kind = .tree,
    });

    try cpu.render(world, .{
        .io = io,
        .image_width = options.image_width,
        .sampler = sampler,
        .gpa = gpa,
        .path = options.output,
    });
}
