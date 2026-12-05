const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const zigimg = b.dependency("zigimg", .{});

    const float = b.option(
        enum { f32, f64 },
        "float",
        "Floating point precision",
    ) orelse .f32;

    const config = b.addOptions();
    config.addOption(@TypeOf(float), "float", float);
    const config_mod = config.createModule();

    const root_mod = b.createModule(.{
        .root_source_file = b.path("src/root.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{
                .name = "zigimg",
                .module = zigimg.module("zigimg"),
            },
            .{
                .name = "config",
                .module = config_mod,
            },
        },
    });

    const main_mod = b.createModule(.{
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{
                .name = "zigimg",
                .module = zigimg.module("zigimg"),
            },
            .{
                .name = "config",
                .module = config_mod,
            },
        },
    });

    const main_exe = b.addExecutable(.{
        .name = "spear",
        .root_module = main_mod,
    });
    b.installArtifact(main_exe);

    const run_exe = b.addRunArtifact(main_exe);
    run_exe.addPassthruArgs();

    const run_step = b.step("run", "Run spear");
    run_step.dependOn(&run_exe.step);

    const test_main = b.addTest(.{
        .root_module = main_mod,
    });

    const run_test = b.addRunArtifact(test_main);

    const test_step = b.step("test", "Run tests");
    test_step.dependOn(&run_test.step);

    const example_name = b.option(
        []const u8,
        "example",
        "Example to run (examples/<name>.zig)",
    ) orelse "book1";
    const image_width = b.option(
        u32,
        "image_width",
        "Image width in pixels",
    ) orelse 600;
    const max_depth = b.option(
        u32,
        "max_depth",
        "Number of times a ray is sampled",
    ) orelse 20;
    const samples_per_pixel = b.option(
        u32,
        "samples_per_pixel",
        "Samples per pixel (affects the image quality)",
    ) orelse 1000;

    const example_exe = b.addExecutable(.{
        .name = example_name,
        .root_module = b.createModule(.{
            .root_source_file = b.path(b.fmt("examples/{s}/main.zig", .{example_name})),
            .target = target,
            .optimize = optimize,
            .imports = &.{
                .{ .name = "spear", .module = root_mod },
            },
        }),
    });

    const options = b.addOptions();
    options.addOptionPathUntracked(
        "output",
        b.path(b.fmt("examples/{s}/image.png", .{example_name})),
    );
    options.addOption(u32, "image_width", image_width);
    options.addOption(u32, "max_depth", max_depth);
    options.addOption(u32, "samples_per_pixel", samples_per_pixel);

    example_exe.root_module.addOptions("options", options);

    const run_example = b.addRunArtifact(example_exe);

    const example_step = b.step("example", "Run an example (-Dexample=<name>)");
    example_step.dependOn(&run_example.step);
}
