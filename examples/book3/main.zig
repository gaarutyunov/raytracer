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

    var builder: World.Builder = try .init(gpa, .{});

    const red = try builder.append(gpa, .material, .lambertian, .{
        .texture = try builder.append(gpa, .texture, .solid_color, .{
            .albedo = .{ 0.65, 0.05, 0.05 },
        }),
    });
    const white = try builder.append(gpa, .material, .lambertian, .{
        .texture = try builder.append(gpa, .texture, .solid_color, .{
            .albedo = @splat(0.73),
        }),
    });
    const green = try builder.append(gpa, .material, .lambertian, .{
        .texture = try builder.append(gpa, .texture, .solid_color, .{
            .albedo = .{ 0.12, 0.45, 0.15 },
        }),
    });
    const light = try builder.append(gpa, .material, .diffuse_light, .{
        .texture = try builder.append(gpa, .texture, .solid_color, .{
            .albedo = @splat(15),
        }),
    });

    var objects: []u32 = try gpa.alloc(u32, 8);
    _ = &objects;

    @memcpy(objects, &[_]u32{
        try builder.append(gpa, .object, .quad, .{
            .q = .{ 555, 0, 0 },
            .u = .{ 0, 555, 0 },
            .v = .{ 0, 0, 555 },
            .material = green,
        }),
        try builder.append(gpa, .object, .quad, .{
            .q = .{ 0, 0, 0 },
            .u = .{ 0, 555, 0 },
            .v = .{ 0, 0, 555 },
            .material = red,
        }),
        try builder.append(gpa, .object, .quad, .{
            .q = .{ 343, 554, 332 },
            .u = .{ -130, 0, 0 },
            .v = .{ 0, 0, -105 },
            .material = light,
        }),
        try builder.append(gpa, .object, .quad, .{
            .q = .{ 0, 0, 0 },
            .u = .{ 555, 0, 0 },
            .v = .{ 0, 0, 555 },
            .material = white,
        }),
        try builder.append(gpa, .object, .quad, .{
            .q = .{ 555, 555, 555 },
            .u = .{ -555, 0, 0 },
            .v = .{ 0, 0, -555 },
            .material = white,
        }),
        try builder.append(gpa, .object, .quad, .{
            .q = .{ 0, 0, 555 },
            .u = .{ 555, 0, 0 },
            .v = .{ 0, 555, 0 },
            .material = white,
        }),
        blk: {
            const sides = try builder.addMany(gpa, .object, 6);
            const box = try builder.append(gpa, .object, .box, .{
                .all = builder.objects.items,
                .objects = sides,
                .a = .{ 0, 0, 0 },
                .b = .{ 165, 330, 165 },
                .material = try builder.append(gpa, .material, .metal, .{
                    .albedo = .{ 0.8, 0.85, 0.88 },
                    .fuzz = 0.0,
                }),
            });
            const rotate_y = try builder.append(gpa, .object, .rotate_y, .{
                .object = box,
                .bbox = builder.objects.items[box].boundingBox(),
                .angle = 15,
            });
            break :blk try builder.append(gpa, .object, .translate, .{
                .object = rotate_y,
                .bbox = builder.objects.items[rotate_y].boundingBox(),
                .offset = .{ 265, 0, 295 },
            });
        },
        try builder.append(gpa, .object, .sphere, .{
            .static = .{
                .center = .{ 190, 90, 190 },
                .radius = 90,
                .material = try builder.append(gpa, .material, .dielectric, .{
                    .refraction_index = 1.5,
                }),
            },
        }),
    });

    _ = try builder.append(gpa, .light, .quad, .{
        .q = .{ 343, 554, 332 },
        .u = .{ -130, 0, 0 },
        .v = .{ 0, 0, -105 },
        .material = 0,
    });
    _ = try builder.append(gpa, .light, .sphere, .{
        .static = .{
            .center = .{ 190, 90, 190 },
            .radius = 90,
            .material = 0,
        },
    });

    const scene: Scene = .{
        .world = try builder.build(
            gpa,
            .list,
            objects,
        ),
        .camera = try .init(.{
            .max_depth = 50,
            .samples_per_pixel = options.samples_per_pixel,
            .background_color = .{ 0, 0, 0 },
            .size = .{
                .image_width = options.image_width,
                .aspect_ratio = 1.0,
            },
            .orientation = .{
                .look_from = .{ 278, 278, -800 },
                .look_at = .{ 278, 278, 0 },
                .vup = .{ 0, 1, 0 },
                .vfov = 40,
            },
        }),
    };

    try scene.render(gpa, io, 0, options.output, null);
}
