const std = @import("std");
const Ray = @import("../Ray.zig");
const vec = @import("../vec.zig");
const Hit = @import("../Hit.zig");
const World = @import("../World.zig");
const Scatter = @import("../Scatter.zig");

texture: usize,

pub const Options = struct { texture: usize };

pub fn init(opts: Options) @This() {
    return .{
        .texture = opts.texture,
    };
}

pub fn scatter(
    self: @This(),
    world: World,
    _: std.Random,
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
        .attenuation = world.color(self.texture, rec),
    };
}

pub fn scatteringPDF(
    _: @This(),
    _: World,
    _: std.Random,
    _: Ray,
    rec: Hit,
    scattered: Ray,
) f64 {
    const cos_theta = vec.dot(rec.normal, vec.unit(scattered.direction));
    return if (cos_theta < 0) 0 else cos_theta / std.math.pi;
}
