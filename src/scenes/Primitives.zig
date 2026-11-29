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

pub fn init(gpa: std.mem.Allocator, _: std.Random) !Self {
    var list: std.ArrayList(Object) = try .initCapacity(gpa, 5);

    // Materials
    const left_red: Material = try .init(.lambertian, .{ .color = .{ 1.0, 0.2, 0.2 } });
    const back_green: Material = try .init(.lambertian, .{ .color = .{ 0.2, 1.0, 0.2 } });
    const right_blue: Material = try .init(.lambertian, .{ .color = .{ 0.2, 0.2, 1.0 } });
    const upper_orange: Material = try .init(.lambertian, .{ .color = .{ 1.0, 0.5, 0.0 } });
    const lower_teal: Material = try .init(.lambertian, .{ .color = .{ 0.2, 0.8, 0.8 } });

    // Primitives
    try list.appendSlice(gpa, &.{
        try .init(.quad, .{
            .q = .{ -3, -2, 5 },
            .u = .{ 0, 0, -4 },
            .v = .{ 0, 4, 0 },
            .material = left_red,
        }),
        try .init(.quad, .{
            .q = .{ -2, -2, 0 },
            .u = .{ 4, 0, 0 },
            .v = .{ 0, 4, 0 },
            .material = back_green,
        }),
        try .init(.ring, .{
            .q = .{ 3, -2, 1 },
            .u = .{ 0, 0, 4 },
            .v = .{ 0, 4, 0 },
            .r = 0.5,
            .t = 0.2,
            .material = right_blue,
        }),
        try .init(.disk, .{
            .q = .{ -2, 3, 1 },
            .u = .{ 4, 0, 0 },
            .v = .{ 0, 0, 4 },
            .r = 0.5,
            .material = upper_orange,
        }),
        try .init(.triangle, .{
            .q = .{ -2, -3, 5 },
            .u = .{ 4, 0, 0 },
            .v = .{ 2, 0, -4 },
            .material = lower_teal,
        }),
    });

    return .{
        .world = try .init(.list, .{ .objects = list.items }),
        .camera = try .init(.{
            .size = .{
                .aspect_ratio = 1.0,
                .image_width = 400,
            },
            .orientation = .{
                .vfov = 80,
                .look_from = .{ 0, 0, 9 },
                .look_at = .{ 0, 0, 0 },
                .vup = .{ 0, 1, 0 },
            },
        }),
    };
}
