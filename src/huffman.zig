//! Huffman logic implementation

const std = @import("std");

/// Node to build Huffman tree and min queue
pub const HuffmanNode = struct {
    byte: ?u8 = null, // byte can be null for parent node
    freq: u64 = 0,
    left: ?*HuffmanNode = null,
    right: ?*HuffmanNode = null,
};

// Min-heap comparator
fn lessThanHuffmanNode(a: *const HuffmanNode, b: *const HuffmanNode) bool {
    return a.freq < b.freq;
}

/// Huffman min priority queue using min-heap logic
pub const HuffmanQueue = @import("min_heap").MinHeap(
    *HuffmanNode,
    lessThanHuffmanNode,
);

/// Build frequency table of bytes
pub fn buildFreqTable(data: []const u8) ![256]u64 {
    // Return early if data is empty
    if (data.len == 0) return error.DataEmpty;

    var frequencies: [256]u64 = @splat(0);

    for (data) |value| {
        frequencies[value] += 1;
    }

    return frequencies;
}

/// Huffman tree object that owns the root
/// relies on the caller's arena rather than managing teardown itself
pub const HuffmanTree = struct {
    root: *HuffmanNode, // A tree must have a root, if not there is no tree at all
};

/// Build Huffman tree from data
/// Prefer passing an ArenaAllocator so all HuffmanNode allocations are freed
/// together on arena.deinit(), since this function does not defer-destroy
/// individual nodes on the caller's heap.
pub fn buildTree(allocator: std.mem.Allocator, data: []const u8) !HuffmanTree {
    // Return early if data is empty
    if (data.len == 0) return error.DataEmpty;

    var queue = HuffmanQueue.init(allocator);
    defer queue.deinit();

    const frequencies = try buildFreqTable(data);

    // Populate the queue
    for (frequencies, 0..) |frequency, byte| {
        if (frequency == 0) continue;

        const byte_u8 = std.math.cast(u8, byte) orelse return error.ByteOutOfRange;
        const node = try allocator.create(HuffmanNode);
        node.* = .{
            .byte = byte_u8,
            .freq = frequency,
        };

        try queue.insert(node);
    }

    // Start building the tree
    while (queue.len() > 1) {
        const left = queue.extractMin() orelse return error.QueueEmpty;
        const right = queue.extractMin() orelse return error.QueueEmpty;

        const parent = try allocator.create(HuffmanNode);
        parent.* = .{
            .freq = left.freq + right.freq,
            .left = left,
            .right = right,
        };

        try queue.insert(parent);
    }

    const root = queue.extractMin() orelse return error.QueueEmpty;
    return .{ .root = root };
}
