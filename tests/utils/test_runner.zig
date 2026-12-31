const std = @import("std");
const builtin = @import("builtin");

const Color = struct {
    const reset = "\x1b[0m";
    const bold = "\x1b[1m";
    const dim = "\x1b[2m";

    const red = "\x1b[31m";
    const green = "\x1b[32m";
    const yellow = "\x1b[33m";
    const cyan = "\x1b[36m";
    const gray = "\x1b[90m";
};

fn printDuration(ns: i96) void {
    const milliseconds: u64 = @intCast(@divTrunc(ns, 1_000_000));
    const microseconds: u64 = @intCast(
        @divTrunc(@rem(ns, 1_000_000), 1_000),
    );

    std.debug.print("{s}{d}.{d:0>3} ms{s}", .{
        Color.dim,
        milliseconds,
        microseconds,
        Color.reset,
    });
}

fn getTestFile(name: []const u8) []const u8 {
    const marker = ".test.";

    if (std.mem.indexOf(u8, name, marker)) |index| {
        return name[0..index];
    }

    return "unknown";
}

fn getTestName(name: []const u8) []const u8 {
    const marker = ".test.";

    if (std.mem.indexOf(u8, name, marker)) |index| {
        return name[index + marker.len ..];
    }

    return name;
}

pub fn main(init: std.process.Init) void {
    const io = init.io;

    var passed: usize = 0;
    var failed: usize = 0;

    var file_passed: usize = 0;
    var file_failed: usize = 0;

    var current_file: []const u8 = "";
    var current_group: []const u8 = "";

    const total_start = std.Io.Timestamp.now(io, .awake);

    for (builtin.test_functions) |t| {
        const file = getTestFile(t.name);

        // Detect a new test file.
        if (!std.mem.eql(u8, current_file, file)) {
            // Print previous file summary.
            if (current_file.len > 0) {
                std.debug.print(
                    "  {s}Summary: {d} passed, {d} failed{s}\n",
                    .{
                        Color.gray,
                        file_passed,
                        file_failed,
                        Color.reset,
                    },
                );
            }

            current_file = file;
            file_passed = 0;
            file_failed = 0;

            std.debug.print("\n{s}{s}{s}.zig\n", .{
                Color.bold,
                Color.cyan,
                current_file,
            });
            std.debug.print("{s}", .{Color.reset});
        }

        // Separate consecutive test groups with a blank line.
        const test_name = getTestName(t.name);
        const group = getTestGroup(test_name);

        if (!std.mem.eql(u8, current_group, group)) {
            if (current_group.len > 0) {
                std.debug.print("\n", .{});
            }

            current_group = group;
        }

        // Initialize testing allocator.
        std.testing.allocator_instance = .init(std.heap.page_allocator, .{
            .canary = 0xc3a701ba,
            .check_write_after_free = true,
        });

        // Execute test and measure duration.
        const test_start = std.Io.Timestamp.now(io, .awake);

        const result = t.func();

        const elapsed = test_start.untilNow(io, .awake);
        const elapsed_ns = elapsed.toNanoseconds();

        // Check memory leaks.
        const leaked_bytes = std.testing.allocator_instance.deinit();

        if (result) |_| {
            if (leaked_bytes != 0) {
                std.debug.print("  {s}[LEAK]{s} {s} (", .{
                    Color.yellow,
                    Color.reset,
                    getTestName(t.name),
                });

                printDuration(elapsed_ns);

                std.debug.print(", {d} bytes)\n", .{leaked_bytes});

                failed += 1;
                file_failed += 1;
            } else {
                std.debug.print("  {s}[PASS]{s} {s} (", .{
                    Color.green,
                    Color.reset,
                    getTestName(t.name),
                });

                printDuration(elapsed_ns);

                std.debug.print(")\n", .{});

                passed += 1;
                file_passed += 1;
            }
        } else |err| {
            std.debug.print("  {s}[FAIL]{s} {s} ({s}, ", .{
                Color.red,
                Color.reset,
                getTestName(t.name),
                @errorName(err),
            });

            printDuration(elapsed_ns);

            std.debug.print(")\n", .{});

            failed += 1;
            file_failed += 1;
        }
    }

    // Print final file summary.
    if (current_file.len > 0) {
        std.debug.print(
            "  {s}Summary: {d} passed, {d} failed{s}\n",
            .{
                Color.gray,
                file_passed,
                file_failed,
                Color.reset,
            },
        );
    }

    // Calculate total execution time.
    const total_elapsed = total_start.untilNow(io, .awake);
    const total_ns = total_elapsed.toNanoseconds();

    std.debug.print("\n{s}========================================{s}\n", .{
        Color.gray,
        Color.reset,
    });

    // Final summary.
    std.debug.print(
        "{s}{d} passed{s}, {s}{d} failed{s}, {s}{d} total{s} (",
        .{
            Color.green,
            passed,
            Color.reset,
            if (failed > 0) Color.red else Color.green,
            failed,
            Color.reset,
            Color.bold,
            passed + failed,
            Color.reset,
        },
    );

    printDuration(total_ns);

    std.debug.print(")\n", .{});

    if (failed > 0) {
        std.process.exit(1);
    }
}

fn getTestGroup(name: []const u8) []const u8 {
    const space = std.mem.indexOfScalar(u8, name, ' ');

    return if (space) |index| name[0..index] else name;
}
