const std = @import("std");
const zigimg = @import("zigimg");
const vec = @import("vec.zig");
const Interval = @import("Interval.zig");
const Noise = @import("noise.zig").Noise;
const UnionInit = @import("utils.zig").UnionInit;
const Hit = @import("Hit.zig");
const World = @import("World.zig");

pub const Texture = union(enum) {
    solid_color: struct {
        albedo: vec.Color,

        pub const Options = struct { albedo: vec.Color };

        pub fn init(options: Options) @This() {
            return .{ .albedo = options.albedo };
        }

        pub fn color(self: @This(), _: World, _: Hit) vec.Color {
            return self.albedo;
        }
    },
    checker: struct {
        scale: f64,
        even: usize,
        odd: usize,

        pub const Options = struct {
            gpa: std.mem.Allocator,
            scale: f64,
            even: usize,
            odd: usize,
        };

        pub fn init(options: Options) !@This() {
            return .{
                .scale = options.scale,
                .even = options.even,
                .odd = options.odd,
            };
        }

        pub fn color(self: @This(), world: World, rec: Hit) vec.Color {
            const iu: i64 = @trunc(@floor(rec.u * 2.0 / self.scale));
            const iv: i64 = @trunc(@floor(rec.v / self.scale));
            const is_even = @mod(iu + iv, 2) == 0;

            return if (is_even)
                world.color(self.even, rec)
            else
                world.color(self.even, rec);
        }
    },
    image: struct {
        width: usize,
        height: usize,
        data: zigimg.color.PixelStorage,

        pub const Options = struct { gpa: std.mem.Allocator, data: []const u8 };

        pub fn init(options: Options) !@This() {
            const image: zigimg.Image = try .fromMemory(options.gpa, options.data);

            return .{
                .width = image.width,
                .height = image.height,
                .data = image.pixels,
            };
        }

        pub fn color(self: @This(), _: World, rec: Hit) vec.Color {
            const interval: Interval = .{ .min = 0, .max = 1 };
            const u_ = interval.clamp(rec.u);
            const v_ = 1.0 - interval.clamp(rec.v);

            const i: usize = @trunc(u_ * @as(f64, @floatFromInt(self.width)));
            const j: usize = @trunc(v_ * @as(f64, @floatFromInt(self.height)));

            return self.pixelColor(i, j);
        }

        pub fn pixelColor(self: @This(), i: usize, j: usize) vec.Color {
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

        fn clamp(x: usize, low: usize, high: usize) usize {
            return if (x < low)
                low
            else if (x < high)
                x
            else
                high - 1;
        }
    },
    noise: struct {
        generator: usize,
        scale: f64,

        pub const Options = struct { generator: usize, scale: f64 };

        pub fn init(options: Options) @This() {
            return .{
                .generator = options.generator,
                .scale = options.scale,
            };
        }

        pub fn color(self: @This(), world: World, rec: Hit) vec.Color {
            const noise = world.turbulence(self.generator, rec.p, 7);
            const modifier: vec.Vec3 = @splat(
                1 + @sin(self.scale * rec.p[2] + 10 * noise),
            );
            return vec.Color{ 0.5, 0.5, 0.5 } * modifier;
        }
    },

    pub const init = UnionInit(Texture).init;
};

test "loadImage" {
    const txt: Texture = try .init(.image, .{
        .gpa = std.testing.allocator,
        .data = @embedFile("assets/earthmap.jpg"),
    });
    defer txt.image.data.deinit(std.testing.allocator);

    const interval: Interval = .{ .min = 0, .max = 1 };
    const color: [3]f64 = txt.image.pixelColor(100, 200);
    try std.testing.expectEqual(false, std.mem.eql(f64, &color, &.{ 0, 1, 1 }));
    try std.testing.expectEqual(true, interval.contains(color[0]));
}
