const vec = @import("../vec.zig");
const World = @import("../World.zig");
const Hit = @import("../Hit.zig");

generator: u32,
scale: vec.Float,

pub const Options = struct { generator: u32, scale: vec.Float };

pub fn init(options: Options) @This() {
    return .{
        .generator = options.generator,
        .scale = options.scale,
    };
}

pub fn color(self: @This(), world: World, comptime _: u32, rec: Hit) vec.Color {
    const noise = world.turbulence(self.generator, rec.p, 7);
    const modifier: vec.Vec3 = @splat(
        1 + @sin(self.scale * rec.p[2] + 10 * noise),
    );
    return vec.Color{ 0.5, 0.5, 0.5 } * modifier;
}
