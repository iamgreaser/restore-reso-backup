//! BSON braindamaging (from JSON) and debraindamaging (to JSON) implementation.
const std = @import("std");
const log = std.log.scoped(.bson);
const Io = std.Io;

// WARNING: This code does stuff with Io.Reader.fixed() that you absolutely cannot do with a normal reader! For example, if you aren't using a fixed reader, you MUST NOT assume that nothing is going to move around in memory!

// Liberties taken:
// - This uses u32 for lengths instead of i32.

const document_type_t = enum(u8) { object, array };

const elem_type_t = enum(i8) {
    float64 = 1,
    string = 2,
    document = 3,
    array = 4,

    boolean = 8,

    null = 10,

    int64 = 18,

    _,
};

const doc_overhead = 5; // u32 length + u8 NUL

pub fn decode(arena: std.mem.Allocator, src: []const u8) !std.json.Value {
    return try decode_document(arena, src, .object);
}

fn decode_document(arena: std.mem.Allocator, src: []const u8, comptime document_type: document_type_t) !std.json.Value {
    var outer_reader = Io.Reader.fixed(src);
    const doc_len = try outer_reader.takeInt(u32, .little);
    if (doc_len < doc_overhead) {
        log.err("document length too small to contain overhead", .{});
        return error.BSONDecodeError;
    }
    const doc_body = try outer_reader.take(doc_len - doc_overhead);
    if (try outer_reader.takeInt(u8, .little) != 0) {
        log.err("document did not terminate with NUL byte", .{});
        return error.BSONDecodeError;
    }
    var reader = Io.Reader.fixed(doc_body);
    return try decode_document_body(arena, &reader, document_type);
}

fn decode_document_body(arena: std.mem.Allocator, reader: *Io.Reader, comptime document_type: document_type_t) anyerror!std.json.Value {
    var result: std.json.Value = switch (document_type) {
        .object => .{ .object = .empty },
        .array => .{ .array = .init(arena) },
    };

    // Now start fetching!
    while (true) {
        const elem_type: elem_type_t = @fromBackingInt(reader.takeInt(i8, .little) catch |e| switch (e) {
            error.EndOfStream => return result,
            else => return e,
        });

        // One reason BSON is shit: Some strings are not length-prefixed, but they're NUL-terminated! Most notably names in objects ("documents") and arrays. But also used for some Mongo brainrot with regular expressions.
        //log.debug("seek {d} {d} {d} {any}", .{ reader.seek, reader.end, reader.buffer.len, reader.buffer[reader.seek..][0..100] });
        const key_untrimmed = try reader.takeDelimiterInclusive(0);
        const key_base = key_untrimmed[0 .. key_untrimmed.len - 1];

        const value: std.json.Value = value: switch (elem_type) {
            .float64 => .{ .float = @bitCast(try reader.takeInt(i64, .little)) },

            .string => {
                const len = try reader.takeInt(u32, .little);
                if (len < 1) {
                    log.err("string length too small to contain overhead", .{});
                    return error.BSONDecodeError;
                }
                //log.debug("string length {d}", .{len - 1});
                const s = try reader.take(len - 1);
                if (try reader.takeInt(u8, .little) != 0) {
                    log.err("string did not terminate with NUL byte", .{});
                    return error.BSONDecodeError;
                }
                break :value .{ .string = try arena.dupe(u8, s) };
            },

            inline .document, .array => |ct_tag| {
                const doc_len = try reader.takeInt(u32, .little);
                if (doc_len < doc_overhead) {
                    log.err("document length too small to contain overhead", .{});
                    return error.BSONDecodeError;
                }
                const doc_body = try reader.take(doc_len - doc_overhead);
                if (try reader.takeInt(u8, .little) != 0) {
                    log.err("document did not terminate with NUL byte", .{});
                    return error.BSONDecodeError;
                }
                var inner_reader = Io.Reader.fixed(doc_body);
                break :value try decode_document_body(arena, &inner_reader, switch (ct_tag) {
                    .document => .object,
                    .array => .array,
                    else => @compileError("unreachable"),
                });
            },

            .boolean => switch (try reader.takeInt(u8, .little)) {
                0 => .{ .bool = false },
                1 => .{ .bool = true },
                else => |d| {
                    log.err("invalid boolean value {d}", .{d});
                    return error.BSONDecodeError;
                },
            },

            .null => .null,

            .int64 => .{ .integer = try reader.takeInt(i64, .little) },

            else => {
                log.err("unhandled BSON element type {}", .{elem_type});
                return error.BSONDecodeError;
            },
        };

        // Debug spam if needed
        if (false) {
            if (value == .string) {
                log.debug("key \"{s}\" value \"{s}\"", .{ key_base, value.string });
            } else {
                log.debug("key \"{s}\" value {any}", .{ key_base, value });
            }
        }

        switch (document_type) {
            .object => {
                const key = try arena.dupe(u8, key_base);
                try result.object.put(arena, key, value);
            },
            .array => {
                const expected_ikey = result.array.items.len;
                const ikey = std.fmt.parseInt(usize, key_base, 10) catch {
                    log.err("mismatched array key, expected \"{d}\", got \"{s}\" (invalid unsigned decimal)", .{ expected_ikey, key_base });
                    return error.BSONDecodeError;
                };
                if (ikey != expected_ikey) {
                    log.err("mismatched array key, expected \"{d}\", got \"{s}\"", .{ expected_ikey, key_base });
                    return error.BSONDecodeError;
                }
                try result.array.append(value);
            },
        }
    }
    return result;
}

fn encode_node_type(value: std.json.Value) !elem_type_t {
    return switch (value) {
        .float => .float64,
        .string => .string,
        .integer => .int64,
        .array => .array,
        .bool => .boolean,
        .null => .null,
        .object => .document,
        else => |_, tag| {
            log.err("unable to encode JSON node type {}", .{tag});
            return error.BSONEncodeError;
        },
    };
}

pub fn encode(gpa: std.mem.Allocator, src: std.json.Value) ![]u8 {
    switch (src) {
        .float => |d| {
            var v: [8]u8 = undefined;
            std.mem.writeInt(u64, &v, @bitCast(d), .little);
            return try gpa.dupe(u8, &v);
        },

        .string => |d| {
            var writer_base: std.Io.Writer.Allocating = .init(gpa);
            defer writer_base.deinit();
            const writer = &writer_base.writer;
            try writer.writeInt(u32, 0, .little); // TO BE FILLED IN LATER
            try writer.writeAll(d);
            try writer.writeInt(u8, 0, .little);
            std.mem.writeInt(u32, writer_base.written()[0..][0..4], @intCast(writer_base.written().len - 4), .little);
            return try writer_base.toOwnedSlice();
        },

        .object => |d| {
            var writer_base: std.Io.Writer.Allocating = .init(gpa);
            defer writer_base.deinit();
            const writer = &writer_base.writer;
            try writer.writeInt(u32, 0, .little); // TO BE FILLED IN LATER
            for (d.keys(), d.values()) |key, value| {
                try writer.writeInt(i8, @backingInt(try encode_node_type(value)), .little);
                try writer.writeAll(key);
                try writer.writeInt(u8, 0, .little);
                const blob = try encode(gpa, value);
                defer gpa.free(blob);
                try writer.writeAll(blob);
            }
            try writer.writeInt(u8, 0, .little);
            std.mem.writeInt(u32, writer_base.written()[0..][0..4], @intCast(writer_base.written().len), .little);
            return try writer_base.toOwnedSlice();
        },

        .array => |d| {
            var writer_base: std.Io.Writer.Allocating = .init(gpa);
            defer writer_base.deinit();
            const writer = &writer_base.writer;
            try writer.writeInt(u32, 0, .little); // TO BE FILLED IN LATER
            for (d.items, 0..) |value, key| {
                try writer.writeInt(i8, @backingInt(try encode_node_type(value)), .little);
                try writer.print("{d}\x00", .{key});
                const blob = try encode(gpa, value);
                defer gpa.free(blob);
                try writer.writeAll(blob);
            }
            try writer.writeInt(u8, 0, .little);
            std.mem.writeInt(u32, writer_base.written()[0..][0..4], @intCast(writer_base.written().len), .little);
            return try writer_base.toOwnedSlice();
        },

        .bool => |d| return try gpa.dupe(u8, &.{@intFromBool(d)}),

        .null => return try gpa.dupe(u8, &.{}),

        .integer => |d| {
            var v: [8]u8 = undefined;
            std.mem.writeInt(i64, &v, d, .little);
            return try gpa.dupe(u8, &v);
        },

        else => |_, tag| {
            log.err("TODO encode JSON node type {}", .{tag});
            return error.BSONEncodeError;
        },
    }
}
