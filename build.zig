const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    // Define reusable modules and their dependencies.
    const min_heap = b.addModule("min_heap", .{
        .root_source_file = b.path("src/min_heap.zig"),
        .target = target,
        .optimize = optimize,
    });

    const huffman = b.addModule("huffman", .{
        .root_source_file = b.path("src/huffman.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "min_heap", .module = min_heap },
        },
    });

    // Configure the application executable and installation target.
    const exe = b.addExecutable(.{
        .name = "huffman_compressor",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/main.zig"),
            .target = target,
            .optimize = optimize,
            .imports = &.{},
        }),
    });

    b.installArtifact(exe);

    // Register the "run" step to execute the installed application
    // and forward command-line arguments to the executable.
    const run_cmd = b.addRunArtifact(exe);
    run_cmd.step.dependOn(b.getInstallStep());
    run_cmd.addPassthruArgs();

    const run_step = b.step("run", "Run huffman_compressor");
    run_step.dependOn(&run_cmd.step);

    // Configure the test module with access to all production modules.
    const test_module = b.createModule(.{
        .root_source_file = b.path("tests/tests.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "min_heap", .module = min_heap },
            .{ .name = "huffman", .module = huffman },
        },
    });

    // Compile and register the test executable.
    const tests = b.addTest(.{
        .root_module = test_module,
        .test_runner = .{
            .path = b.path("tests/utils/test_runner.zig"),
            .mode = .simple,
        },
    });

    // Register the "test" step to execute all imported test suites.
    const run_tests = b.addRunArtifact(tests);
    run_tests.has_side_effects = true;

    const test_step = b.step("test", "Run all tests");
    test_step.dependOn(&run_tests.step);
}
