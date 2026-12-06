const std = @import("std");
const vec = @import("../vec.zig");
const World = @import("../World.zig");
const Interval = @import("../Interval.zig");
const Hit = @import("../Hit.zig");
const zigimg = @import("zigimg");

width: u32,
height: u32,
data: zigimg.color.PixelStorage,

pub const Options = struct { gpa: std.mem.Allocator, data: []const u8 };

pub fn init(options: Options) !@This() {
    const image: zigimg.Image = try .fromMemory(options.gpa, options.data);

    return .{
        .width = @intCast(image.width),
        .height = @intCast(image.height),
        .data = image.pixels,
    };
}

pub fn color(self: @This(), _: World, comptime _: u32, rec: Hit) vec.Color {
    const interval: Interval = .{ .min = 0, .max = 1 };
    const u_ = interval.clamp(rec.u);
    const v_ = 1.0 - interval.clamp(rec.v);

    const i: u32 = @trunc(u_ * @as(vec.Float, @floatFromInt(self.width)));
    const j: u32 = @trunc(v_ * @as(vec.Float, @floatFromInt(self.height)));

    return self.pixelColor(i, j);
}

pub fn pixelColor(self: @This(), i: u32, j: u32) vec.Color {
    return switch (self.data) {
        .rgb24 => |pixels| {
            const pixel: zigimg.color.Rgb24 = pixels[
                clamp(j, 0, self.height) * self.width +
                    clamp(i, 0, self.width)
            ];
            const c = pixel.to.color(zigimg.color.Colorf32);

            return .{ c.r, c.g, c.b };
        },
        else => .{ 0, 1, 1 },
    };
}

fn clamp(x: u32, low: u32, high: u32) u32 {
    return if (x < low)
        low
    else if (x < high)
        x
    else
        high - 1;
}
