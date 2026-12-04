const std = @import("std");
const Ray = @import("Ray.zig");
const vec = @import("vec.zig");
const Interval = @import("Interval.zig");
const Hit = @import("Hit.zig");
const World = @import("World.zig");
const pdf = @import("pdf.zig");
const ProbDistribFn = pdf.ProbDistribFn;
const Vec3 = vec.Vec3;
const Point3 = vec.Point3;
const Color = vec.Color;
const degreesToRadians = vec.degreesToRadians;

const Self = @This();

pub const Options = struct {
    max_depth: u32 = 50,
    samples_per_pixel: u32 = 100,
    background_color: Color = .{ 0.7, 0.8, 1 },
    size: Size = .{},
    orientation: Orientation = .{},
    focus: Focus = .{},
};

pub const Size = struct {
    aspect_ratio: f64 = 16.0 / 9.0,
    image_width: u32 = 400,
};

pub const Orientation = struct {
    look_at: Vec3 = .{ 0, 0, 0 },
    look_from: Vec3 = .{ 13, 2, 3 },
    vup: Vec3 = .{ 0, 1, 0 },
    vfov: u32 = 20,
};

pub const Focus = struct {
    defocus_angle: f64 = 0.0,
    focus_distance: f64 = 10.0,
};

image_height: u32,
image_width: u32,
center: Point3,
pixel00_loc: Point3,
pixel_delta_u: Vec3,
pixel_delta_v: Vec3,
pixel_samples_scale: f64,
samples_per_pixel: u32,
sqrt_spp: u32,
recip_sqrt_spp: f64,
max_depth: u32,
defocus_disc_u: Vec3,
defocus_disc_v: Vec3,
defocus_angle: f64,
background_color: Color,

pub fn init(options: Options) !Self {
    const size = options.size;
    const orientation = options.orientation;
    const focus = options.focus;
    const max_depth = options.max_depth;
    const samples_per_pixel = options.samples_per_pixel;

    const image_height: u32 = @max(1, @as(u32, @trunc(@as(f64, @floatFromInt(size.image_width)) / size.aspect_ratio)));
    const center = orientation.look_from;

    const h = std.math.tan(degreesToRadians(orientation.vfov) / 2);
    const viewport_height = 2.0 * h * focus.focus_distance;
    const viewport_width = viewport_height * @as(f64, @floatFromInt(size.image_width)) / @as(f64, @floatFromInt(image_height));

    const w = vec.unit(orientation.look_from - orientation.look_at);
    const u = vec.unit(vec.cross(orientation.vup, w));
    const v = vec.cross(w, u);

    const viewport_u: Vec3 = @as(Vec3, @splat(viewport_width)) * u;
    const viewport_v: Vec3 = @as(Vec3, @splat(-viewport_height)) * v;

    const pixel_delta_u = viewport_u / @as(Vec3, @splat(@as(f64, @floatFromInt(size.image_width))));
    const pixel_delta_v = viewport_v / @as(Vec3, @splat(@as(f64, @floatFromInt(image_height))));

    const viewport_upper_left = center - (@as(Vec3, @splat(focus.focus_distance)) * w) -
        @as(Vec3, @splat(0.5)) * viewport_u - @as(Vec3, @splat(0.5)) * viewport_v;
    const pixel00_loc = viewport_upper_left + @as(Vec3, @splat(0.5)) * (pixel_delta_u + pixel_delta_v);

    const defocus_radius = focus.focus_distance * std.math.tan(degreesToRadians(@trunc(focus.defocus_angle / 2)));

    const sqrt_spp = @sqrt(@as(f64, @floatFromInt(samples_per_pixel)));
    const pixel_samples_scale = 1.0 / (sqrt_spp * sqrt_spp);
    const recip_sqrt_spp = 1.0 / sqrt_spp;

    return .{
        .pixel00_loc = pixel00_loc,
        .center = center,
        .pixel_delta_v = pixel_delta_v,
        .pixel_delta_u = pixel_delta_u,
        .image_width = size.image_width,
        .image_height = image_height,
        .samples_per_pixel = samples_per_pixel,
        .max_depth = max_depth,
        .defocus_disc_u = u * @as(Vec3, @splat(defocus_radius)),
        .defocus_disc_v = v * @as(Vec3, @splat(defocus_radius)),
        .defocus_angle = focus.defocus_angle,
        .background_color = options.background_color,
        .sqrt_spp = @trunc(sqrt_spp),
        .pixel_samples_scale = pixel_samples_scale,
        .recip_sqrt_spp = recip_sqrt_spp,
    };
}

pub fn render(
    self: Self,
    gpa: std.mem.Allocator,
    io: std.Io,
    pr: std.Progress.Node,
    writer: *std.Io.Writer,
    world: World,
    concurrency: usize,
) !usize {
    var group: std.Io.Group = .init;
    var semaphore: std.Io.Semaphore = .{ .permits = concurrency };
    var colors: []Color = try gpa.alloc(Color, self.image_width * self.image_height);
    _ = &colors;

    const Context = struct {
        io: std.Io,
        semaphore: *std.Io.Semaphore,
        camera: Self,
        progress: std.Progress.Node,
        world: World,

        pub fn worker(ctx: *@This(), result: []Color, row: usize) !void {
            try ctx.semaphore.wait(ctx.io);
            defer ctx.semaphore.post(ctx.io);
            defer ctx.progress.completeOne();

            var prng: std.Random.DefaultPrng = .init(row);
            const rand = prng.random();

            for (0..ctx.camera.image_width) |i| {
                var pixel_color: Color = .{ 0, 0, 0 };

                for (0..ctx.camera.sqrt_spp) |s_j| {
                    for (0..ctx.camera.sqrt_spp) |s_i| {
                        const r = ctx.camera.getRay(rand, i, row, s_i, s_j);
                        pixel_color += ctx.camera.rayColor(
                            rand,
                            r,
                            ctx.world,
                            ctx.camera.max_depth,
                        );
                    }
                }

                result[i] = pixel_color * @as(Vec3, @splat(ctx.camera.pixel_samples_scale));
            }
        }
    };

    var ctx: Context = .{
        .io = io,
        .progress = pr,
        .semaphore = &semaphore,
        .world = world,
        .camera = self,
    };

    for (0..self.image_height) |j| {
        try group.concurrent(
            io,
            Context.worker,
            .{ &ctx, colors[self.image_width * j ..][0..self.image_width], j },
        );
    }

    try group.await(io);

    var written: usize = blk: {
        var buffer: [64]u8 = undefined;

        break :blk try writer.write(try std.mem.print(
            &buffer,
            "P3\n{d} {d}\n255\n",
            .{ self.image_width, self.image_height },
        ));
    };

    for (colors) |value| {
        written += try vec.write(value, writer);
    }

    try writer.flush();

    return written;
}

fn rayColor(self: Self, rand: std.Random, r: Ray, world: World, depth: u32) Color {
    if (depth <= 0) return .{ 0, 0, 0 };

    const rec =
        world.hit(world.root, rand, r, .{ .min = 0.01, .max = std.math.inf(f64) }) orelse
        return self.background_color;

    const color_from_emission = world.emit(rec.mat, r, rec);

    const scat_rec =
        world.scatter(rec.mat, rand, r, rec) orelse
        return color_from_emission;

    return switch (scat_rec.behaviour) {
        .specular => |s| scat_rec.attenuation *
            self.rayColor(rand, s.ray, world, depth - 1),
        .diffuse => |s| blk: {
            const has_lights = world.lights.len > 1;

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
                    mix.generate(world, rand)
                else
                    s.pdf.generate(world, rand),
                r.time,
            );
            const pdf_value = if (has_lights)
                mix.value(world, rand, scattered.direction)
            else
                s.pdf.value(world, rand, scattered.direction);

            const scattering_pdf = world.scatteringPDF(rec.mat, rand, r, rec, scattered);

            const color_from_scatter = scat_rec.attenuation *
                @as(vec.Vec3, @splat(scattering_pdf)) *
                self.rayColor(rand, scattered, world, depth - 1) /
                @as(vec.Vec3, @splat(pdf_value));

            break :blk color_from_emission + color_from_scatter;
        },
    };
}

fn getRay(self: Self, rand: std.Random, i: usize, j: usize, s_i: usize, s_j: usize) Ray {
    const x = (@as(f64, @floatFromInt(s_i)) + rand.float(f64)) * self.recip_sqrt_spp - 0.5;
    const y = (@as(f64, @floatFromInt(s_j)) + rand.float(f64)) * self.recip_sqrt_spp - 0.5;
    const pixel_sample = self.pixel00_loc +
        @as(Vec3, @splat(@as(f64, @floatFromInt(i)) + x)) * self.pixel_delta_u +
        @as(Vec3, @splat(@as(f64, @floatFromInt(j)) + y)) * self.pixel_delta_v;
    const ray_origin = if (self.defocus_angle <= 0) self.center else self.defocusDiskSample(rand);
    const ray_time = rand.float(f64);

    return .init(ray_origin, pixel_sample - ray_origin, ray_time);
}

fn defocusDiskSample(self: Self, rand: std.Random) Point3 {
    const p = vec.randomInUnitDisk(rand);
    return self.center + @as(Vec3, @splat(p[0])) * self.defocus_disc_u + @as(Vec3, @splat(p[1])) * self.defocus_disc_v;
}
