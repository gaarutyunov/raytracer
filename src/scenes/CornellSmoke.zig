const std = @import("std");
const Object = @import("../object.zig").Object;
const Texture = @import("../texture.zig").Texture;
const Material = @import("../material.zig").Material;
const Camera = @import("../Camera.zig");
const vec = @import("../vec.zig");
const zigimg = @import("zigimg");

const Self = @This();

world: Object,
camera: Camera,

pub fn init(gpa: std.mem.Allocator, rand: std.Random) !Self {
    var list: std.ArrayList(Object) = try .initCapacity(gpa, 10);
    const red: Material = try .init(.lambertian, .{ .color = .{ 0.65, 0.05, 0.05 } });
    const white: Material = try .init(.lambertian, .{ .color = .{ 0.73, 0.73, 0.73 } });
    const green: Material = try .init(.lambertian, .{ .color = .{ 0.12, 0.45, 0.15 } });
    const light: Material = try .init(.diffuse_light, .{ .color = .{ 15, 15, 15 } });

    try list.appendSlice(gpa, &.{
        try .init(.quad, .{
            .q = .{ 555, 0, 0 },
            .u = .{ 0, 555, 0 },
            .v = .{ 0, 0, 555 },
            .material = green,
        }),
        try .init(.quad, .{
            .q = .{ 0, 0, 0 },
            .u = .{ 0, 555, 0 },
            .v = .{ 0, 0, 555 },
            .material = red,
        }),
        try .init(.quad, .{
            .q = .{ 343, 554, 332 },
            .u = .{ -130, 0, 0 },
            .v = .{ 0, 0, -105 },
            .material = light,
        }),
        try .init(.quad, .{
            .q = .{ 0, 0, 0 },
            .u = .{ 555, 0, 0 },
            .v = .{ 0, 0, 555 },
            .material = white,
        }),
        try .init(.quad, .{
            .q = .{ 555, 555, 555 },
            .u = .{ -555, 0, 0 },
            .v = .{ 0, 0, -555 },
            .material = white,
        }),
        try .init(.quad, .{
            .q = .{ 0, 0, 555 },
            .u = .{ 555, 0, 0 },
            .v = .{ 0, 555, 0 },
            .material = white,
        }),
        blk: {
            const box = try gpa.create(Object);

            box.* = try .init(.box, .{
                .gpa = gpa,
                .a = .{ 0, 0, 0 },
                .b = .{ 165, 330, 165 },
                .material = white,
            });

            const rotate_y = try gpa.create(Object);

            rotate_y.* = try .init(.rotate_y, .{
                .object = box,
                .angle = 15,
            });

            const translate = try gpa.create(Object);

            translate.* = try .init(.translate, .{
                .object = rotate_y,
                .offset = .{ 265, 0, 295 },
            });

            break :blk try .init(.constant_medium, .{
                .boundary = translate,
                .density = 0.01,
                .material = .{ .color = .{ 0, 0, 0 } },
                .rand = rand,
            });
        },
        blk: {
            const box = try gpa.create(Object);

            box.* = try .init(.box, .{
                .gpa = gpa,
                .a = .{ 0, 0, 0 },
                .b = .{ 165, 165, 165 },
                .material = white,
            });

            const rotate_y = try gpa.create(Object);

            rotate_y.* = try .init(.rotate_y, .{
                .object = box,
                .angle = -18,
            });

            const translate = try gpa.create(Object);

            translate.* = try .init(.translate, .{
                .object = rotate_y,
                .offset = .{ 130, 0, 65 },
            });

            break :blk try .init(.constant_medium, .{
                .boundary = translate,
                .density = 0.01,
                .material = .{ .color = .{ 1, 1, 1 } },
                .rand = rand,
            });
        },
    });

    return .{
        .world = try .init(.list, .{
            .objects = list.items,
        }),
        .camera = try .init(.{
            .max_depth = 50,
            .samples_per_pixel = 200,
            .background_color = .{ 0, 0, 0 },
            .size = .{
                .image_width = 600,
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
}
