const std = @import("std");
const testing = std.testing;

const Huffman = @import("huffman");
const HuffmanNode = Huffman.HuffmanNode;
const HuffmanQueue = Huffman.HuffmanQueue;
const HuffmanTree = Huffman.HuffmanTree;
const HuffmanCode = Huffman.HuffmanCode;

test "HuffmanNode initializes empty" {
    const node = HuffmanNode{};

    try testing.expect(node.byte == null);
    try testing.expectEqual(0, node.freq);
    try testing.expect(node.left == null);
    try testing.expect(node.right == null);
}

test "HuffmanNode initializes multiple connected nodes" {
    const a = HuffmanNode{
        .byte = 'a',
        .freq = 1,
    };

    const b = HuffmanNode{
        .byte = 'b',
        .freq = 2,
    };

    const parent = HuffmanNode{
        .freq = 3,
        .left = &a,
        .right = &b,
    };

    const a_byte = a.byte orelse return error.UnexpectedNull;
    const b_byte = b.byte orelse return error.UnexpectedNull;
    try testing.expectEqual('a', a_byte);
    try testing.expectEqual('b', b_byte);
    try testing.expect(parent.byte == null);

    try testing.expectEqual(1, a.freq);
    try testing.expectEqual(2, b.freq);
    try testing.expectEqual(3, parent.freq);

    try testing.expect(a.left == null);
    try testing.expect(a.right == null);

    try testing.expect(b.left == null);
    try testing.expect(b.right == null);

    const p_left = parent.left orelse return error.UnexpectedNull;
    const p_right = parent.right orelse return error.UnexpectedNull;
    try testing.expectEqual(&a, p_left);
    try testing.expectEqual(&b, p_right);
}

test "HuffmanQueue extracts minimum in ascending order" {
    const a = HuffmanNode{ .byte = 'a' };

    const b = HuffmanNode{ .byte = 'b' };

    const c = HuffmanNode{ .byte = 'c' };

    var queue = HuffmanQueue.init(testing.allocator);
    defer queue.deinit();

    try queue.insert(&a);
    try queue.insert(&b);
    try queue.insert(&c);

    const expected = [_]u8{ 'a', 'c', 'b' };

    try testing.expectEqual(3, queue.len());

    for (expected) |want| {
        const got = queue.extractMin() orelse return error.UnexpectedNull;
        try testing.expectEqual(want, got.byte);
    }

    try testing.expect(queue.extractMin() == null);
}

test "buildFreqTable returns error when data is empty" {
    const data = "";

    try testing.expectError(
        error.DataEmpty,
        Huffman.buildFreqTable(data),
    );
}

test "buildFreqTable only updates bytes present in data" {
    const data = "aaabbccbde";

    const freq = try Huffman.buildFreqTable(data);

    try testing.expectEqual(3, freq['a']);
    try testing.expectEqual(3, freq['b']);
    try testing.expectEqual(2, freq['c']);
    try testing.expectEqual(1, freq['d']);
    try testing.expectEqual(1, freq['e']);

    // Unseen values remain 0
    try testing.expectEqual(0, freq[0]);
    try testing.expectEqual(0, freq['z']);
    try testing.expectEqual(0, freq['A']);
    try testing.expectEqual(0, freq[255]);
}

test "buildFreqTable returns total frequencies matching data length" {
    const data = "aaabbccbde";

    const freq = try Huffman.buildFreqTable(data);
    var total: u64 = 0;
    for (freq) |value| {
        total += value;
    }

    try testing.expectEqual(data.len, total);
}

test "buildTree returns error when data is empty" {
    const data = "";

    try testing.expectError(
        error.DataEmpty,
        Huffman.buildTree(testing.allocator, data),
    );
}

test "buildTree returns a tree with single node as root for single-byte input" {
    const data = "aaaaa";
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();

    const tree = try Huffman.buildTree(arena.allocator(), data);
    const byte = tree.root.byte orelse return error.UnexpectedNull;

    try testing.expectEqual('a', byte);
    try testing.expectEqual(5, tree.root.freq);
    try testing.expect(tree.root.left == null);
    try testing.expect(tree.root.right == null);
}

test "buildTree builds a valid Huffman tree for multiple distinct bytes" {
    const data = "aaabbcd";
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();

    const tree = try Huffman.buildTree(arena.allocator(), data);

    try testing.expectEqual(data.len, tree.root.freq);
    try testing.expect(tree.root.left != null);
    try testing.expect(tree.root.right != null);

    var seen: [256]u64 = @splat(0);
    const leaf_freq_sum = sumLeaves(tree.root, &seen);

    try testing.expectEqual(data.len, leaf_freq_sum);
    try testing.expectEqual(3, seen['a']);
    try testing.expectEqual(2, seen['b']);
    try testing.expectEqual(1, seen['c']);
    try testing.expectEqual(1, seen['d']);
    try testing.expectEqual(0, seen['z']);
}

fn sumLeaves(node: *const Huffman.HuffmanNode, seen: *[256]u64) u64 {
    if (node.left == null and node.right == null) {
        if (node.byte) |byte| {
            seen[byte] += node.freq;
        }
        return node.freq;
    }

    var total: u64 = 0;
    if (node.left) |left| {
        total += sumLeaves(left, seen);
    }
    if (node.right) |right| {
        total += sumLeaves(right, seen);
    }
    return total;
}

test "buildTree produces a valid acyclic Huffman tree structure" {
    const data = "aaabbcd";
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();

    const tree = try Huffman.buildTree(arena.allocator(), data);

    var visited = std.AutoHashMap(*const Huffman.HuffmanNode, void).init(testing.allocator);
    defer visited.deinit();

    var leaf_count: usize = 0;
    var internal_count: usize = 0;

    try checkTreeStructure(
        tree.root,
        &visited,
        &leaf_count,
        &internal_count,
    );

    try testing.expectEqual(4, leaf_count);
    try testing.expectEqual(3, internal_count);
    try testing.expectEqual(leaf_count + internal_count, visited.count());
}

fn checkTreeStructure(
    node: *const Huffman.HuffmanNode,
    visited: *std.AutoHashMap(*const Huffman.HuffmanNode, void),
    leaf_count: *usize,
    internal_count: *usize,
) !void {
    const entry = try visited.getOrPut(node);
    if (entry.found_existing) return error.CycleOrSharedNode;

    const has_left = node.left != null;
    const has_right = node.right != null;

    if (!has_left and !has_right) {
        leaf_count.* += 1;
        return;
    }

    // Full Huffman tree invariant: internal nodes must have both children.
    if (!has_left or !has_right) return error.InvalidInternalNode;

    const left = node.left.?;
    const right = node.right.?;

    if (node.freq != left.freq + right.freq) return error.InvalidParentFreq;

    internal_count.* += 1;
    try checkTreeStructure(
        left,
        visited,
        leaf_count,
        internal_count,
    );
    try checkTreeStructure(
        right,
        visited,
        leaf_count,
        internal_count,
    );
}

test "buildHuffmanTable from single leaf" {
    const leaf = HuffmanNode{ .byte = 'a' };
    const tree = HuffmanTree{ .root = &leaf };

    const table = try Huffman.buildHuffmanTable(&tree);

    try testing.expectEqual(1, table['a'].len);
}

test "buildHuffmanTable from two leaves" {
    const left = HuffmanNode{ .byte = 'a' };
    const right = HuffmanNode{ .byte = 'b' };

    const root = HuffmanNode{
        .left = &left,
        .right = &right,
    };

    const tree = HuffmanTree{ .root = &root };
    const table = try Huffman.buildHuffmanTable(&tree);

    try testing.expectEqual(1, table['a'].len);
    try testing.expectEqual(1, table['b'].len);
    try testing.expectEqual(0, table['a'].code);
    try testing.expectEqual(1, table['b'].code);
}

test "buildHuffmanTable from unbalanced tree" {
    const a = HuffmanNode{ .byte = 'a' };
    const b = HuffmanNode{ .byte = 'b' };
    const c = HuffmanNode{ .byte = 'c' };

    const left = HuffmanNode{
        .left = &a,
        .right = &b,
    };

    const root = HuffmanNode{
        .left = &left,
        .right = &c,
    };

    const tree = HuffmanTree{ .root = &root };
    const table = try Huffman.buildHuffmanTable(&tree);

    try testing.expectEqual(2, table['a'].len);
    try testing.expectEqual(2, table['b'].len);
    try testing.expectEqual(1, table['c'].len);

    try testing.expectEqual(0b00, table['a'].code);
    try testing.expectEqual(0b01, table['b'].code);
    try testing.expectEqual(0b1, table['c'].code);
}

test "buildHuffmanTable rejects code exceeding 32 bits" {
    var nodes: [67]HuffmanNode = undefined;

    // Construct a skewed tree with a deepest leaf at depth 33.
    nodes[0] = .{ .byte = 0 };

    for (0..33) |i| {
        nodes[i * 2 + 1] = .{ .byte = @intCast(i + 1) };

        nodes[i * 2 + 2] = .{
            .left = &nodes[i * 2],
            .right = &nodes[i * 2 + 1],
        };
    }

    const tree = HuffmanTree{ .root = &nodes[66] };

    try testing.expectError(
        error.CodeTooLong,
        Huffman.buildHuffmanTable(&tree),
    );
}

test "buildHuffmanTable rejects root with only left child" {
    const leaf = HuffmanNode{ .byte = 65 };

    const root = HuffmanNode{
        .left = &leaf,
        .right = null,
    };

    const tree = HuffmanTree{ .root = &root };

    try testing.expectError(
        error.InvalidRoot,
        Huffman.buildHuffmanTable(&tree),
    );
}

test "buildHuffmanTable rejects root with only right child" {
    const leaf = HuffmanNode{ .byte = 65 };

    const root = HuffmanNode{
        .left = null,
        .right = &leaf,
    };

    const tree = HuffmanTree{ .root = &root };

    try testing.expectError(
        error.InvalidRoot,
        Huffman.buildHuffmanTable(&tree),
    );
}

test "buildHuffmanTable rejects internal node with only one child" {
    const a = HuffmanNode{ .byte = 65 };
    const b = HuffmanNode{ .byte = 66 };

    const malformed = HuffmanNode{
        .left = &a,
    };

    const root = HuffmanNode{
        .left = &malformed,
        .right = &b,
    };

    const tree = HuffmanTree{ .root = &root };

    try testing.expectError(
        error.InvalidInternalNode,
        Huffman.buildHuffmanTable(&tree),
    );
}

test "buildHuffmanTable rejects internal node without children" {
    const a = HuffmanNode{ .byte = 65 };

    const malformed = HuffmanNode{};

    const root = HuffmanNode{
        .left = &malformed,
        .right = &a,
    };

    const tree = HuffmanTree{ .root = &root };

    try testing.expectError(
        error.InvalidInternalNode,
        Huffman.buildHuffmanTable(&tree),
    );
}
