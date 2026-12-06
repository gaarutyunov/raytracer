const std = @import("std");
const vec = @import("../vec.zig");
const World = @import("../World.zig");
const Interval = @import("../Interval.zig");
const Hit = @import("../Hit.zig");

width: u32,
height: u32,
data: u32,

pub const Options = struct { width: u32, height: u32, data: u32 };

pub fn init(options: Options) !@This() {
    return .{
        .width = options.width,
        .height = options.height,
        .data = options.data,
    };
}

pub fn color(self: @This(), world: World, comptime _: u32, rec: Hit) vec.Color {
    const interval: Interval = .{ .min = 0, .max = 1 };
    const u_ = interval.clamp(rec.u);
    const v_ = 1.0 - interval.clamp(rec.v);

    const i: u32 = @trunc(u_ * @as(vec.Float, @floatFromInt(self.width)));
    const j: u32 = @trunc(v_ * @as(vec.Float, @floatFromInt(self.height)));

    const start = clamp(j, 0, self.height) * self.width +
        clamp(i, 0, self.width);
    const end = start + 3;

    const data = world.getRange(.f32data, start, end);

    return data[0..3].*;
}

fn clamp(x: u32, low: u32, high: u32) u32 {
    return if (x < low)
        low
    else if (x < high)
        x
    else
        high - 1;
}

test "color" {
    const gpa = std.testing.allocator;

    var builder: World.Builder = try .init(gpa, .{});

    const image = try builder.appendImage(gpa, @embedFile("testdata/earthmap.jpg"));

    const texture_id = try builder.append(gpa, .texture, .image, .{
        .width = image.width,
        .height = image.height,
        .data = image.data,
    });

    const material_id = try builder.append(gpa, .material, .lambertian, .{
        .texture = texture_id,
    });

    const world = try builder.build(.{
        .gpa = gpa,
    });
    defer world.deinit(gpa);

    try std.testing.expectEqual(vec.Color{ 0.003921569, 0.039215688, 0.25490198 }, world.color(texture_id, 0, .{
        .u = 0.5,
        .v = 0.5,
        .normal = @splat(0),
        .p = @splat(0),
        .t = 0,
        .front_face = true,
        .mat = material_id,
    }));
}
