//! Min-heap ultility
const std = @import("std");

/// Generic min-heap with custom comparator
pub fn MinHeap(comptime T: type, comptime lessThan: fn (a: T, b: T) bool) type {
    return struct {
        const Self = @This();
        allocator: std.mem.Allocator,
        items: std.ArrayList(T) = .empty,

        pub fn init(allocator: std.mem.Allocator) Self {
            return .{
                .allocator = allocator,
            };
        }

        pub fn deinit(self: *Self) void {
            self.items.deinit(self.allocator);
        }

        pub fn insert(self: *Self, value: T) !void {
            try self.items.append(self.allocator, value);
            self.siftUp(self.items.items.len - 1);
        }

        pub fn peek(self: *const Self) ?T {
            if (self.items.items.len == 0) return null;
            return self.items.items[0];
        }

        pub fn extractMin(self: *Self) ?T {
            if (self.items.items.len == 0) return null;

            const min = self.items.items[0];
            const last = self.items.pop() orelse return null;

            if (self.items.items.len > 0) {
                self.items.items[0] = last;
                self.siftDown(0);
            }

            return min;
        }

        pub fn len(self: *const Self) usize {
            return self.items.items.len;
        }

        pub fn isEmpty(self: *const Self) bool {
            return self.items.items.len == 0;
        }

        pub fn siftUp(self: *Self, index: usize) void {
            var i = index;

            while (i > 0) {
                const parent = (i - 1) / 2;

                if (!lessThan(
                    self.items.items[i],
                    self.items.items[parent],
                )) break;

                std.mem.swap(
                    T,
                    &self.items.items[parent],
                    &self.items.items[i],
                );

                i = parent;
            }
        }

        fn siftDown(self: *Self, index: usize) void {
            var i = index;
            const heap_len = self.items.items.len;

            while (true) {
                const left = 2 * i + 1;
                const right = 2 * i + 2;

                var smallest = i;

                if (left < heap_len and lessThan(
                    self.items.items[left],
                    self.items.items[smallest],
                )) {
                    smallest = left;
                }

                if (right < heap_len and lessThan(
                    self.items.items[right],
                    self.items.items[smallest],
                )) {
                    smallest = right;
                }

                if (smallest == i) break;

                std.mem.swap(
                    T,
                    &self.items.items[i],
                    &self.items.items[smallest],
                );

                i = smallest;
            }
        }
    };
}
