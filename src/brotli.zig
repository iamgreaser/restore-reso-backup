//! Brotli compression and decompression helpers.
const std = @import("std");
const log = std.log.scoped(.brotli);
const Io = std.Io;

const C = @import("C");

pub fn decompress(gpa: std.mem.Allocator, reader: *Io.Reader, writer: *Io.Writer) !void {
    const decoder = C.BrotliDecoderCreateInstance(brotli_allocator_alloc, brotli_allocator_free, @ptrCast(@alignCast(@constCast(&gpa)))) orelse {
        return error.DecompressFailed;
    };
    defer C.BrotliDecoderDestroyInstance(decoder);
    var total_out: usize = 0;

    var out_buf: [16384]u8 = undefined;
    each_decode: while (true) {
        const in_slice = try reader.peekGreedy(0);
        var available_in: usize = in_slice.len;
        var next_in: [*c]const u8 = in_slice.ptr;
        var available_out: usize = out_buf.len;
        var next_out: [*c]u8 = &out_buf[0];
        const done = switch (C.BrotliDecoderDecompressStream(decoder, &available_in, &next_in, &available_out, &next_out, &total_out)) {
            C.BROTLI_DECODER_RESULT_ERROR => return error.DecompressBrotliError,
            C.BROTLI_DECODER_RESULT_SUCCESS => true,
            C.BROTLI_DECODER_RESULT_NEEDS_MORE_INPUT => return error.DecompressBrotliEndOfInputStream,
            C.BROTLI_DECODER_RESULT_NEEDS_MORE_OUTPUT => false,
            else => unreachable,
        };
        try writer.writeAll(out_buf[0 .. out_buf.len - available_out]);
        try reader.discardAll(in_slice.len - available_in);
        if (done) break :each_decode;
    }
}

pub fn compress(gpa: std.mem.Allocator, reader: *Io.Reader, writer: *Io.Writer) !void {
    const encoder = C.BrotliEncoderCreateInstance(brotli_allocator_alloc, brotli_allocator_free, @ptrCast(@alignCast(@constCast(&gpa)))) orelse {
        return error.CompressFailed;
    };
    defer C.BrotliEncoderDestroyInstance(encoder);

    // Set some parameters because otherwise this gets stupidly slow.
    // 10 uses "Zopflification", and the default of 11 uses "HQ Zoplification".
    if (C.BrotliEncoderSetParameter(encoder, C.BROTLI_PARAM_QUALITY, 9) != C.BROTLI_TRUE) {
        log.err("Could not set Brotli encoder quality", .{});
        return error.CompressFailed;
    }

    log.debug("start", .{});
    var total_out: usize = 0;

    // The compression stream API is weird.
    // TODO: Make sense of this, I'm just forcing it
    var out_buf: [16384]u8 = undefined;
    var available_in: usize = 0;
    var next_in: [*c]const u8 = null;
    each_encode: while (true) {
        const in_slice = try reader.peekGreedy(0);
        if (in_slice.len == 0) break :each_encode;
        available_in = in_slice.len;
        next_in = in_slice.ptr;
        log.debug("process {d}", .{available_in});
        var available_out: usize = out_buf.len;
        var next_out: [*c]u8 = &out_buf[0];
        switch (C.BrotliEncoderCompressStream(encoder, C.BROTLI_OPERATION_PROCESS, &available_in, &next_in, &available_out, &next_out, &total_out)) {
            C.BROTLI_FALSE => return error.CompressBrotliError,
            C.BROTLI_TRUE => {},
            else => unreachable,
        }
        try writer.writeAll(out_buf[0 .. out_buf.len - available_out]);
        reader.toss(in_slice.len - available_in);
        while (available_in != 0 or C.BrotliEncoderHasMoreOutput(encoder) != C.BROTLI_FALSE) {
            log.debug("flush {d}", .{available_in});
            available_out = out_buf.len;
            next_out = &out_buf[0];
            switch (C.BrotliEncoderCompressStream(encoder, C.BROTLI_OPERATION_FLUSH, &available_in, &next_in, &available_out, &next_out, &total_out)) {
                C.BROTLI_FALSE => return error.CompressBrotliError,
                C.BROTLI_TRUE => {},
                else => unreachable,
            }
            try writer.writeAll(out_buf[0 .. out_buf.len - available_out]);
        }
    }
    while (available_in != 0 or C.BrotliEncoderHasMoreOutput(encoder) != C.BROTLI_FALSE) {
        log.debug("flush {d}", .{available_in});
        var available_out: usize = out_buf.len;
        var next_out: [*c]u8 = &out_buf[0];
        switch (C.BrotliEncoderCompressStream(encoder, C.BROTLI_OPERATION_FLUSH, &available_in, &next_in, &available_out, &next_out, &total_out)) {
            C.BROTLI_FALSE => return error.CompressBrotliError,
            C.BROTLI_TRUE => {},
            else => unreachable,
        }
        try writer.writeAll(out_buf[0 .. out_buf.len - available_out]);
    }
    each_finish: while (true) {
        log.debug("finish {d}", .{available_in});
        var available_out: usize = out_buf.len;
        var next_out: [*c]u8 = &out_buf[0];
        switch (C.BrotliEncoderCompressStream(encoder, C.BROTLI_OPERATION_FINISH, &available_in, &next_in, &available_out, &next_out, &total_out)) {
            C.BROTLI_FALSE => return error.CompressBrotliError,
            C.BROTLI_TRUE => {},
            else => unreachable,
        }
        try writer.writeAll(out_buf[0 .. out_buf.len - available_out]);
        if (available_in == 0 and C.BrotliEncoderHasMoreOutput(encoder) == C.BROTLI_FALSE) {
            break :each_finish;
        }
    }
}

pub const mem_wrapper_t = struct {
    size: usize,
    data: [0]u8,
};

pub fn brotli_allocator_alloc(opt_ud: ?*anyopaque, size: usize) callconv(.c) ?*anyopaque {
    const allocator: *std.mem.Allocator = @ptrCast(@alignCast(@constCast(opt_ud.?)));
    const wrapper: *mem_wrapper_t = @ptrCast(allocator.allocBytesAligned(.of(mem_wrapper_t), size + @sizeOf(mem_wrapper_t), 0) catch return null);
    wrapper.size = size;
    return &wrapper.data;
}

pub fn brotli_allocator_free(opt_ud: ?*anyopaque, opt_addr: ?*anyopaque) callconv(.c) void {
    if (opt_addr == null) return; // It is acceptable to pass NULL as an address, and one MUST do nothing in that case.
    const allocator: *std.mem.Allocator = @ptrCast(@alignCast(@constCast(opt_ud.?)));
    // Why yes, this part is ugly, bear with me on this one.
    const wrapper: *mem_wrapper_t = @ptrFromInt(@intFromPtr(opt_addr.?) - @sizeOf(mem_wrapper_t));
    allocator.free(@as([]align(@alignOf(mem_wrapper_t)) u8, @alignCast(@as([*]u8, @ptrCast(@alignCast(wrapper)))[0 .. @sizeOf(mem_wrapper_t) + wrapper.size])));
}
