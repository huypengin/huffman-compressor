//! Huffman logic implementation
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
pub fn buildFreqTable(data: []const u8) [256]u64 {
    var frequencies: [256]u64 = @splat(0);

    for (data) |value| {
        frequencies[value] += 1;
    }

    return frequencies;
}
