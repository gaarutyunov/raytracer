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
    return .{
        .world = try .init(.sphere, .{
            .static = .{
                .center = .{ 0, 0, 0 },
                .radius = 2,
                .material = .initLambertian(
                    .{
                        .texture = try .loadImage(
                            gpa,
                            @embedFile("../assets/earthmap.jpg"),
                        ),
                    },
                ),
            },
        }),
        .camera = try .init(.{}),
    };
}
