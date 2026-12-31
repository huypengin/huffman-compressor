const std = @import("std");
const testing = std.testing;

const Huffman = @import("huffman");
const Node = Huffman.HuffmanNode;
const Queue = Huffman.HuffmanQueue;

test "HuffmanNode initializes empty" {
    const node = Node{};

    try testing.expect(node.byte == null);
    try testing.expectEqual(0, node.freq);
    try testing.expect(node.left == null);
    try testing.expect(node.right == null);
}

test "HuffmanNode initializes multiple connected nodes" {
    var a = Node{
        .byte = 'a',
        .freq = 1,
    };

    var b = Node{
        .byte = 'b',
        .freq = 2,
    };

    const parent = Node{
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
    var a = Node{
        .byte = 'a',
        .freq = 1,
    };

    var b = Node{
        .byte = 'b',
        .freq = 3,
    };

    var c = Node{
        .byte = 'c',
        .freq = 2,
    };

    var queue = Queue.init(testing.allocator);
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

test "buildFreqTable only updates bytes present in data" {
    const data = "aaabbccbde";

    const freq = Huffman.buildFreqTable(data);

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
