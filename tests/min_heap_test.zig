const std = @import("std");
const testing = std.testing;

fn lessThanU32(a: u32, b: u32) bool {
    return a < b;
}

const MinHeap = @import("min_heap").MinHeap(u32, lessThanU32);

test "MinHeap initializes empty" {
    var heap = MinHeap.init(testing.allocator);
    defer heap.deinit();

    try testing.expect(heap.peek() == null);
    try testing.expect(heap.extractMin() == null);
}

test "MinHeap inserts and peeks" {
    var heap = MinHeap.init(testing.allocator);
    defer heap.deinit();

    try heap.insert(30);
    try heap.insert(10);
    try heap.insert(20);

    const peek = heap.peek() orelse return error.UnexpectedNull;

    try testing.expectEqual(10, peek);
}

test "MinHeap handles single element" {
    var heap = MinHeap.init(testing.allocator);
    defer heap.deinit();

    try heap.insert(42);

    const peek = heap.peek() orelse return error.UnexpectedNull;
    try testing.expectEqual(42, peek);

    const min = heap.extractMin() orelse return error.UnexpectedNull;
    try testing.expectEqual(42, min);

    try testing.expect(heap.extractMin() == null);
}

test "MinHeap extracts minium in ascending order" {
    var heap = MinHeap.init(testing.allocator);
    defer heap.deinit();

    try heap.insert(50);
    try heap.insert(40);
    try heap.insert(30);
    try heap.insert(20);
    try heap.insert(10);

    const expected = [_]u32{ 10, 20, 30, 40, 50 };

    for (expected) |want| {
        const got = heap.extractMin() orelse return error.UnexpectedNull;
        try testing.expectEqual(want, got);
    }

    try testing.expect(heap.extractMin() == null);
}

test "MinHeap accepts duplicate values" {
    var heap = MinHeap.init(testing.allocator);
    defer heap.deinit();

    try heap.insert(10);
    try heap.insert(10);
    try heap.insert(5);
    try heap.insert(10);

    const first = heap.extractMin() orelse return error.UnexpectedNull;
    const second = heap.extractMin() orelse return error.UnexpectedNull;

    try testing.expectEqual(5, first);
    try testing.expectEqual(10, second);
}

test "MinHeap drains duplicate values in ascending order until empty" {
    var heap = MinHeap.init(testing.allocator);
    defer heap.deinit();

    try heap.insert(10);
    try heap.insert(5);
    try heap.insert(10);
    try heap.insert(2);
    try heap.insert(5);
    try heap.insert(10);

    const expected = [_]u32{ 2, 5, 5, 10, 10, 10 };

    for (expected) |want| {
        const got = heap.extractMin() orelse return error.UnexpectedNull;
        try testing.expectEqual(want, got);
    }

    try testing.expect(heap.peek() == null);
    try testing.expect(heap.extractMin() == null);
}
