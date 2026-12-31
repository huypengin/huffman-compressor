//! Huffman logic implementation

const std = @import("std");

/// Node to build Huffman tree and min queue
pub const HuffmanNode = struct {
    byte: ?u8 = null, // Byte can be null for parent node
    freq: u64 = 0,
    left: ?*const HuffmanNode = null,
    right: ?*const HuffmanNode = null,
};

// Min-heap comparator
fn lessThanHuffmanNode(a: *const HuffmanNode, b: *const HuffmanNode) bool {
    return a.freq < b.freq;
}

/// Huffman min priority queue using min-heap logic
pub const HuffmanQueue = @import("min_heap").MinHeap(
    *const HuffmanNode,
    lessThanHuffmanNode,
);

/// Build frequency table of bytes
pub fn buildFreqTable(data: []const u8) ![256]u64 {
    // Return early if data is empty
    if (data.len == 0) return error.DataEmpty;

    var frequencies: [256]u64 = @splat(0);

    // Safe: a byte's frequency cannot exceed the input slice length.
    for (data) |value| {
        frequencies[value] += 1;
    }

    return frequencies;
}

/// Huffman tree object that owns the root
/// relies on the caller's arena rather than managing teardown itself
pub const HuffmanTree = struct {
    root: *const HuffmanNode, // A tree must have a root, if not there is no tree at all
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

        const sum = std.math.add(u64, left.freq, right.freq) catch {
            return error.FrequencyOverflow;
        };

        const parent = try allocator.create(HuffmanNode);
        parent.* = .{
            .freq = sum,
            .left = left,
            .right = right,
        };

        try queue.insert(parent);
    }

    const root = queue.extractMin() orelse return error.QueueEmpty;
    return .{ .root = root };
}

/// Huffman bit pattern and length for a single byte symbol.
pub const HuffmanCode = struct {
    code: u32, // Bitwise Huffman code (up to 32 bits).
    len: u8, // Valid bit length (tree depth).
};

/// Builds a 256-entry Huffman lookup table from a tree.
pub fn buildHuffmanTable(tree: *const HuffmanTree) ![256]HuffmanCode {
    // Fixed 256-entry table for single-byte symbols.
    var codes: [256]HuffmanCode = @splat(.{ .code = 0, .len = 0 });

    const root = tree.root;

    // Single-node tree: use len = 1 since there is no edge to count.
    if (root.byte) |byte| {
        if (root.left != null or root.right != null) return error.InvalidLeaf;

        const code = HuffmanCode{
            .code = 0,
            .len = 1,
        };
        codes[byte] = code;

        return codes;
    }

    const left = root.left orelse return error.InvalidRoot;
    const right = root.right orelse return error.InvalidRoot;

    const sum = std.math.add(u64, left.freq, right.freq) catch {
        return error.FrequencyOverflow;
    };

    if (root.freq != sum) return error.InvalidParentFreq;

    try collectCodes(codes[0..], left, 0, 1);
    try collectCodes(codes[0..], right, 1, 1);

    return codes;
}

/// Recursively populates `codes` for leaf nodes under `node`.
fn collectCodes(codes: []HuffmanCode, node: *const HuffmanNode, code: u32, depth: u8) !void {
    // Store code if is a leaf before recursing into children.
    if (node.byte) |byte| {
        if (node.left != null or node.right != null) return error.InvalidLeaf;

        codes[byte] = .{ .code = code, .len = depth };
        return;
    }

    if (depth >= 32) return error.CodeTooLong;

    const left = node.left orelse return error.InvalidInternalNode;
    const right = node.right orelse return error.InvalidInternalNode;

    const sum = std.math.add(u64, left.freq, right.freq) catch {
        return error.FrequencyOverflow;
    };

    if (node.freq != sum) return error.InvalidParentFreq;

    try collectCodes(codes, left, code << 1, depth + 1);
    try collectCodes(codes, right, (code << 1) | 1, depth + 1);

    return;
}
