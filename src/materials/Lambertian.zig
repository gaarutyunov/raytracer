const std = @import("std");
const Ray = @import("../Ray.zig");
const vec = @import("../vec.zig");
const Hit = @import("../Hit.zig");
const World = @import("../World.zig");
const Scatter = @import("../Scatter.zig");

texture: u32,

pub const Options = struct { texture: u32 };

pub fn init(opts: Options) @This() {
    return .{
        .texture = opts.texture,
    };
}

pub fn scatter(
    self: @This(),
    world: World,
    comptime depth: u32,
    _: anytype,
    _: Ray,
    rec: Hit,
) ?Scatter {
    return .{
        .behaviour = .{
            .diffuse = .{
                .pdf = .{
                    .cosine = .{
                        .basis = .init(rec.normal),
                    },
                },
            },
        },
        .attenuation = world.color(self.texture, depth + 1, rec),
    };
}

pub fn scatteringPDF(
    _: @This(),
    _: World,
    comptime _: u32,
    _: anytype,
    _: Ray,
    rec: Hit,
    scattered: Ray,
) vec.Float {
    const cos_theta = vec.dot(rec.normal, vec.unit(scattered.direction));
    return if (cos_theta < 0) 0 else cos_theta / std.math.pi;
}
