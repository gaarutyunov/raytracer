const std = @import("std");
const Ray = @import("Ray.zig");
const World = @import("World.zig");
const vec = @import("vec.zig");
const pdf = @import("pdf.zig");
const ProbDistribFn = pdf.ProbDistribFn;
const Color = vec.Color;
const Vec3 = vec.Vec3;
const Point3 = vec.Point3;
const degreesToRadians = vec.degreesToRadians;

const Self = @This();

pub const Options = struct {
    max_depth: u32 = 50,
    samples_per_pixel: u32 = 100,
    background_color: Color = .{ 0.7, 0.8, 1 },
    clamp_color: Color = @splat(10),
    aspect_ratio: vec.Float = 16.0 / 9.0,
    image_width: u32 = 400,
    look_at: Vec3 = .{ 0, 0, 0 },
    look_from: Vec3 = .{ 13, 2, 3 },
    vup: Vec3 = .{ 0, 1, 0 },
    vfov: u32 = 20,
    defocus_angle: vec.Float = 0.0,
    focus_distance: vec.Float = 10.0,
};

center: Point3,
pixel00_loc: Point3,
pixel_delta_u: Vec3,
pixel_delta_v: Vec3,
pixel_samples_scale: vec.Float,
defocus_disc_u: Vec3,
defocus_disc_v: Vec3,
defocus_angle: vec.Float,
background_color: Color,
clamp_color: Color,
sqrt_spp: u32,
recip_sqrt_spp: vec.Float,
max_depth: u32,

pub fn init(options: Options) Self {
    const max_depth = options.max_depth;
    const samples_per_pixel = options.samples_per_pixel;

    const image_height: u32 =
        @max(
            1,
            @as(u32, @trunc(@as(vec.Float, @floatFromInt(options.image_width)) /
                options.aspect_ratio)),
        );
    const center = options.look_from;

    const h = std.math.tan(degreesToRadians(options.vfov) / 2);
    const viewport_height = 2.0 * h * options.focus_distance;
    const viewport_width = viewport_height * @as(vec.Float, @floatFromInt(options.image_width)) / @as(vec.Float, @floatFromInt(image_height));

    const w = vec.unit(options.look_from - options.look_at);
    const u = vec.unit(vec.cross(options.vup, w));
    const v = vec.cross(w, u);

    const viewport_u: Vec3 = @as(Vec3, @splat(viewport_width)) * u;
    const viewport_v: Vec3 = @as(Vec3, @splat(-viewport_height)) * v;

    const pixel_delta_u = viewport_u / @as(Vec3, @splat(@as(vec.Float, @floatFromInt(options.image_width))));
    const pixel_delta_v = viewport_v / @as(Vec3, @splat(@as(vec.Float, @floatFromInt(image_height))));

    const viewport_upper_left = center - (@as(Vec3, @splat(options.focus_distance)) * w) -
        @as(Vec3, @splat(0.5)) * viewport_u - @as(Vec3, @splat(0.5)) * viewport_v;
    const pixel00_loc = viewport_upper_left + @as(Vec3, @splat(0.5)) * (pixel_delta_u + pixel_delta_v);

    const defocus_radius = options.focus_distance * std.math.tan(degreesToRadians(@trunc(options.defocus_angle / 2)));

    const sqrt_spp = @trunc(@sqrt(@as(vec.Float, @floatFromInt(samples_per_pixel))));
    const pixel_samples_scale = 1.0 / (sqrt_spp * sqrt_spp);
    const recip_sqrt_spp = 1.0 / sqrt_spp;

    return .{
        .pixel00_loc = pixel00_loc,
        .center = center,
        .pixel_delta_v = pixel_delta_v,
        .pixel_delta_u = pixel_delta_u,
        .max_depth = max_depth,
        .defocus_disc_u = u * @as(Vec3, @splat(defocus_radius)),
        .defocus_disc_v = v * @as(Vec3, @splat(defocus_radius)),
        .defocus_angle = options.defocus_angle,
        .background_color = options.background_color,
        .sqrt_spp = @trunc(sqrt_spp),
        .pixel_samples_scale = pixel_samples_scale,
        .recip_sqrt_spp = recip_sqrt_spp,
        .clamp_color = options.clamp_color,
    };
}

pub fn sample(self: Self, world: World, rand: anytype, col: u32, row: u32) Color {
    var pixel_color: Color = .{ 0, 0, 0 };

    for (0..self.sqrt_spp) |s_j| {
        for (0..self.sqrt_spp) |s_i| {
            const r = self.getRay(
                rand,
                col,
                row,
                @intCast(s_i),
                @intCast(s_j),
            );
            const c = self.rayColor(
                rand,
                r,
                world,
                self.max_depth,
            );
            pixel_color += @min(c, self.clamp_color);
        }
    }

    return pixel_color * @as(Vec3, @splat(self.pixel_samples_scale));
}

fn rayColor(
    self: Self,
    rand: anytype,
    initial_ray: Ray,
    world: World,
    max_depth: u32,
) Color {
    var result: Color = @splat(0);
    var throughput: Color = @splat(1);
    var r = initial_ray;

    var depth = max_depth;
    while (depth > 0) : (depth -= 1) {
        const rec = world.hit(
            world.root,
            0,
            rand,
            r,
            .{ .min = 0.001, .max = std.math.inf(vec.Float) },
        ) orelse {
            result += throughput * self.background_color;
            break;
        };

        const color_from_emission = world.emit(rec.mat, 0, r, rec);

        const srec = world.scatter(rec.mat, 0, rand, r, rec) orelse {
            result += throughput * color_from_emission;
            break;
        };

        switch (srec.behaviour) {
            .specular => |s| {
                throughput *= srec.attenuation;
                r = s.ray;
            },
            .diffuse => |s| {
                result += throughput * color_from_emission;

                const has_lights = world.data.light.len > 1;

                const p0: ProbDistribFn = .{
                    .object = .{
                        .object = world.root_light,
                        .origin = rec.p,
                    },
                };
                const mix: pdf.Mix = .{ .p0 = p0, .p1 = s.pdf };

                const scattered: Ray = .init(
                    rec.p,
                    if (has_lights)
                        mix.generate(world, 0, rand)
                    else
                        s.pdf.generate(world, 0, rand),
                    r.time,
                );
                const pdf_value = if (has_lights)
                    mix.value(world, 0, rand, scattered.direction)
                else
                    s.pdf.value(world, 0, rand, scattered.direction);
                if (pdf_value < 1e-6) break;

                const scattering_pdf = world.scatteringPDF(rec.mat, 0, rand, r, rec, scattered);

                throughput *= srec.attenuation *
                    @as(Vec3, @splat(scattering_pdf)) /
                    @as(Vec3, @splat(pdf_value));
                r = scattered;
            },
        }
    }

    return result;
}

fn getRay(self: Self, rand: anytype, i: u32, j: u32, s_i: u32, s_j: u32) Ray {
    const x = (@as(vec.Float, @floatFromInt(s_i)) +
        rand.float(vec.Float)) * self.recip_sqrt_spp - 0.5;
    const y = (@as(vec.Float, @floatFromInt(s_j)) +
        rand.float(vec.Float)) * self.recip_sqrt_spp - 0.5;

    const pixel_sample = self.pixel00_loc +
        @as(Vec3, @splat(@as(vec.Float, @floatFromInt(i)) + x)) * self.pixel_delta_u +
        @as(Vec3, @splat(@as(vec.Float, @floatFromInt(j)) + y)) * self.pixel_delta_v;

    const ray_origin = if (self.defocus_angle <= 0)
        self.center
    else
        self.defocusDiskSample(rand);

    const ray_time = rand.float(vec.Float);

    return .init(ray_origin, pixel_sample - ray_origin, ray_time);
}

fn defocusDiskSample(self: Self, rand: anytype) Point3 {
    const p = vec.randomInUnitDisk(rand);

    return self.center + @as(Vec3, @splat(p[0])) *
        self.defocus_disc_u + @as(Vec3, @splat(p[1])) * self.defocus_disc_v;
}
