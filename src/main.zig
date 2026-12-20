const std = @import("std");
const log = std.log.scoped(.rrb_cli);
const Io = std.Io;

const rrb = @import("restore_reso_backup");
const KSK = rrb.KSK;
const record_t = rrb.record_t;
const record_uri_t = rrb.record_uri_t;

const C = @import("C");

const SEP = std.fs.path.sep_str;

// Return codes:
// - 0 = success
// - 1 = failure
// - 2 = invalid arguments, or CLI help requested
pub fn main(init: std.process.Init) !u8 {
    const io = init.io;
    const arena = init.arena.allocator();
    const gpa = init.gpa;

    try rrb.init(arena, init);

    const args = try init.minimal.args.toSlice(arena);
    //for (args, 0..) |arg, i| log.info("arg {d}: {s}", .{ i, arg });

    var stdout_writer_buf: [1024]u8 = undefined;
    var stdout_writer_obj = Io.File.stdout().writer(io, &stdout_writer_buf);
    const stdout_writer = &stdout_writer_obj.interface;
    if (args.len == 1) {
        // `rrb`
        try show_cli_help(stdout_writer, args[0]);
        return 2;
    } else if (args.len == 2 and std.mem.eql(u8, args[1], "--help")) {
        // `rrb --help`
        try show_cli_help(stdout_writer, args[0]);
        return 2;
    } else if (args.len == 3 and std.mem.eql(u8, args[2], "list")) {
        // `rrb path/to/backup/dir/ list`
        try list_records(gpa, io, stdout_writer, args[1]);
        return 0;
    } else if (args.len == 5 and std.mem.eql(u8, args[2], "pack")) {
        // `rrb path/to/backup/dir/ pack R-item-id output.resonitepackage`
        try pack_record(gpa, io, stdout_writer, args[1], args[3], args[4]);
        return 0;
    } else {
        var buf: [1024]u8 = undefined;
        log.err("{s}", .{KSK(.cli_err_invalid_args)});
        log.err("{s}", .{KSK(.{ .cli_usage_hint = .{ .buf = &buf, .arg0 = args[0] } })});
        return 2;
    }
}

fn show_cli_help(writer: *Io.Writer, arg0: []const u8) !void {
    // Don't forget to flush!
    defer writer.flush() catch {};

    try writer.print("{s}\n", .{KSK(.cli_usage)});
    try writer.print("  {s} --help\n", .{arg0});
    try writer.print("  {s}\n", .{arg0});
    try writer.print("    {s}\n", .{KSK(.cli_usage_show_this_help)});
    try writer.print("  {s} path" ++ SEP ++ "to" ++ SEP ++ "backup" ++ SEP ++ "dir" ++ SEP ++ " list\n", .{arg0});
    try writer.print("    {s}\n", .{KSK(.cli_usage_list)});
    try writer.print("  {s} path" ++ SEP ++ "to" ++ SEP ++ "backup" ++ SEP ++ "dir" ++ SEP ++ " pack R-item-id output.resonitepackage\n", .{arg0});
    try writer.print("    {s}\n", .{KSK(.cli_usage_pack)});
}

fn list_records(gpa: std.mem.Allocator, io: Io, stdout: *Io.Writer, base_dir: []const u8) !void {
    // Don't forget to flush!
    defer stdout.flush() catch {};

    // Get any subdirectories that we might care about
    // We want these subdirectories:
    // - "Assets"
    // - The first thing starting with "U-"
    var base = try Io.Dir.cwd().openDir(io, base_dir, .{ .iterate = true });
    defer base.close(io);
    var opt_result_user_records: ?Io.Dir = null;
    defer if (opt_result_user_records) |d| d.close(io);
    {
        var iter = base.iterate();
        while (try iter.next(io)) |entry| {
            if (entry.kind == .directory) {
                if (std.mem.startsWith(u8, entry.name, "U-")) {
                    if (opt_result_user_records == null) user_dir: {
                        var user_dir = base.openDir(io, entry.name, .{}) catch break :user_dir;
                        defer user_dir.close(io);
                        opt_result_user_records = user_dir.openDir(io, "Records", .{ .iterate = true }) catch null;
                    }
                }
            }
        }
    }
    const user = &(opt_result_user_records orelse {
        log.err("{s}", .{KSK(.err_could_not_find_user_dir)});
        return error.FileNotFound;
    });

    // Prepare an arena for all the JSON data
    var json_arena_base = std.heap.ArenaAllocator.init(gpa);
    defer json_arena_base.deinit();
    const json_arena = json_arena_base.allocator();

    // Set up a list of all the records we care about
    var record_list: std.ArrayList(record_t) = .empty;

    // Now iterate!
    {
        var iter = user.iterate();
        each_entry: while (try iter.next(io)) |entry| {
            if (entry.kind != .file) continue :each_entry;
            // Load this file!
            const file_data = user.readFileAlloc(io, entry.name, json_arena, .unlimited) catch |e| {
                log.err("{s}: could not load record: {}", .{ entry.name, e });
                continue :each_entry;
            };
            //log.debug("entry {d:>10} bytes, name {s}", .{ file_data.len, entry.name });
            const record = std.json.parseFromSliceLeaky(record_t, json_arena, file_data, .{
                .ignore_unknown_fields = true,
            }) catch |e| {
                log.err("{s}: could not parse record: {}", .{ entry.name, e });
                continue :each_entry;
            };

            // Stuff in the "Workspaces\" subdirectory needs to be skipped until I can make sense of this kludge.
            // Or is it the "Workspaces/" subdirectory?
            // Either way, I don't want to have to deal with this right now. I need stuff in the inventory dealt with first.
            // And the two slightly different timestamp formats is an absolute blight and I have to deal with it anyway, so I don't want to also have to deal with the inconsistent path separators.
            // - "Workspaces\Private\RadiantDash\TopBar" (2024-06-02T03:51:42.036595Z)
            // - "Workspaces/Private/RadiantDash\Screens" (2024-06-02T03:51:42.4189508Z)
            // - "Workspaces/Private/RadiantDash\Screens" (2024-06-02T03:58:26.941+00:00)
            // - "Workspaces/Private/RadiantDash\Screens" (2025-08-13T08:06:08.727858Z)
            // - "Workspaces/Private/RadiantDash\Screens" (2025-08-13T08:07:25.7874431Z)
            // - "Workspaces/Private/RadiantDash\Screens" (2025-08-16T11:33:20.202+00:00)
            // - "Workspaces/Private/RadiantDash\Screens" (2025-08-16T11:36:48.017+00:00)
            // - "Workspaces/Private/RadiantDash\Screens" (2025-08-16T11:44:36.892236Z)
            // - "Workspaces/Private/RadiantDash\Screens" (2025-08-16T11:52:08.152+00:00)
            // - "Workspaces/Private/RadiantDash\Screens" (2025-08-16T11:54:12.282+00:00)
            // - "Workspaces/Private/RadiantDash\Screens" (2025-08-16T11:56:52.877+00:00)
            // - "Workspaces/Private/RadiantDash\Screens" (2025-08-16T11:57:58.822+00:00)
            // - "Workspaces/Private/RadiantDash\Screens" (2025-08-16T12:01:06.3852306Z)
            // - "Workspaces/Private/RadiantDash\Screens" (2025-08-16T12:09:44.1127856Z)
            // - "Workspaces/Private/RadiantDash\Screens" (2025-08-16T12:18:33.192+00:00)
            // - "Workspaces/Private/RadiantDash\Screens" (2025-08-16T21:58:13.1328865Z)
            // - "Workspaces/Private/RadiantDash\Screens" (2025-08-17T00:03:39.5704729Z)
            // - "Workspaces/Private/RadiantDash\Screens" (2025-08-17T06:01:12.8989002Z)
            // - "Workspaces/Private/RadiantDash\Screens" (2025-08-17T07:40:46.061903Z)
            // - "Workspaces\Private\RadiantDash\Screens" (2025-08-17T07:44:46.9070025Z)
            // - "Workspaces\Private\RadiantDash\Screens" (2025-08-17T08:09:33.213+00:00)
            //
            // Also there are some null paths that I don't want to touch right now. I think those are objects sent in messages.
            if (!(record.path != null and std.mem.startsWith(u8, record.path.?, "Inventory"))) {
                continue :each_entry;
            }

            // Currently, only objects are supported.
            if (record.recordType == .object) {
                //log.debug("record: {} \"{s}\" \"{?s}\" \"{?s}\" \"{?s}\"", .{ record.recordType, record.id, record.path, record.name, record.assetUri });
                // Add this to the list!
                // WARNING: This will fail if it can't add an item to the list!
                // (I trust your OS's memory management code and your system's memory way more than I trust FrooxEngine to spit out a consistent format.)
                try record_list.append(json_arena, record);
            }
        }
    }

    // Sort records
    std.sort.block(record_t, record_list.items, {}, record_t.sort_less_fn);

    // Print record list
    for (record_list.items) |*record| {
        try stdout.print("- \"{s}\" \"{?s}\\[{?s}]{?s}\" {} \"{?s}\"\n", .{ record.id, record.path, record.creationTime, record.name, record.recordType, record.assetUri });
    }
}

// Watch out! Here comes the copy-paste!
fn pack_record(gpa: std.mem.Allocator, io: Io, stdout: *Io.Writer, base_dir: []const u8, record_id: []const u8, out_fname: []const u8) !void {
    // Don't forget to flush!
    defer stdout.flush() catch {};

    // Get any subdirectories that we might care about
    // We want these subdirectories:
    // - "Assets"
    // - The first thing starting with "U-"
    var base = try Io.Dir.cwd().openDir(io, base_dir, .{ .iterate = true });
    defer base.close(io);
    var opt_result_assets: ?Io.Dir = null;
    defer if (opt_result_assets) |d| d.close(io);
    var opt_result_user_records: ?Io.Dir = null;
    defer if (opt_result_user_records) |d| d.close(io);
    {
        var iter = base.iterate();
        while (try iter.next(io)) |entry| {
            if (entry.kind == .directory) {
                if (std.mem.eql(u8, entry.name, "Assets")) {
                    if (opt_result_assets == null) {
                        opt_result_assets = base.openDir(io, entry.name, .{}) catch null;
                    }
                } else if (std.mem.startsWith(u8, entry.name, "U-")) {
                    if (opt_result_user_records == null) user_dir: {
                        var user_dir = base.openDir(io, entry.name, .{}) catch break :user_dir;
                        defer user_dir.close(io);
                        opt_result_user_records = user_dir.openDir(io, "Records", .{ .iterate = true }) catch null;
                    }
                }
            }
        }
    }
    const assets = &(opt_result_assets orelse {
        log.err("{s}", .{KSK(.err_could_not_find_assets_dir)});
        return error.FileNotFound;
    });
    const user = &(opt_result_user_records orelse {
        log.err("{s}", .{KSK(.err_could_not_find_user_dir)});
        return error.FileNotFound;
    });

    // Prepare an arena for all the JSON data
    var json_arena_base = std.heap.ArenaAllocator.init(gpa);
    defer json_arena_base.deinit();
    const json_arena = json_arena_base.allocator();

    // Fetch the record
    const file_data = try user.readFileAlloc(io, try json_arena.print("{s}.json", .{record_id}), json_arena, .unlimited);
    //log.debug("entry {d:>10} bytes, name {s}", .{ file_data.len, entry.name });
    // Process the raw JSON record because we need to modify a few fields but keep the rest intact
    var raw_record = try std.json.parseFromSliceLeaky(std.json.Value, json_arena, file_data, .{});
    const record = try std.json.parseFromValueLeaky(record_t, json_arena, raw_record, .{
        .ignore_unknown_fields = true,
    });

    // Set up a dictionary of assets
    var asset_map: std.StringArrayHashMapUnmanaged(asset_entry_t) = .empty;
    defer ({
        // Release asset data
        for (asset_map.values()) |entry| gpa.free(entry.data);
        // Free map!
        asset_map.clearAndFree(gpa);
    });

    const record_uri = try record_uri_t.decode(record.assetUri.?);
    log.debug("record {s} = \"{s}\" scheme={s} user={s}, id={s}, format={s}", .{ record_id, record.name orelse "(null)", record_uri.scheme, record_uri.user orelse "", record_uri.id, record_uri.format orelse "" });
    for (record.assetManifest orelse &.{}) |asset_info| {
        log.debug("- {s} = {d} bytes", .{ asset_info.hash, asset_info.bytes });
        const data = try record.read_asset(gpa, io, assets, asset_info.hash);
        errdefer gpa.free(data);
        if (asset_info.bytes != data.len) {
            log.err("Asset {s} size mismatch: expected {d} bytes, got {d} bytes", .{ asset_info.hash, asset_info.bytes, data.len });
            return error.AssetCorrupted;
        }
        try asset_map.putNoClobber(gpa, try json_arena.print("Assets/{s}", .{asset_info.hash}), .{ .data = data });
    }

    // Update record
    // Set ID to "R-Main" otherwise it will break
    try raw_record.object.put(gpa, "id", .{ .string = try json_arena.dupe(u8, "R-Main") });
    // Use packdb for asset URI
    if (std.mem.eql(u8, record_uri.scheme, "resdb")) {
        log.debug("Converting resdb to packdb", .{});
        // packdb for the main asset does not have a file extension
        try raw_record.object.put(gpa, "assetUri", .{ .string = try json_arena.print(
            "packdb:///{s}",
            .{record_uri.id},
        ) });
    }
    // Scrub out the thumbnail URI as otherwise we'd have to redo it (and it's not used in .resonitepackage)
    try raw_record.object.put(gpa, "thumbnailUri", .null);

    // Dump packed record
    var record_writer_base: std.Io.Writer.Allocating = .init(gpa);
    defer record_writer_base.deinit();
    const record_writer = &record_writer_base.writer;
    try std.json.Stringify.value(raw_record, .{
        .escape_unicode = true,
    }, record_writer);
    {
        const record_dupe = try gpa.dupe(u8, record_writer_base.written());
        errdefer gpa.free(record_dupe);
        try asset_map.putNoClobber(gpa, "R-Main.record", .{ .data = record_dupe });
    }
    log.debug("R-Main.record dump: [{s}]", .{record_writer_base.written()});

    // Decompress .brson / .7zbson (the latter is important for stuff migrated from NeosVR)
    {
        var root_writer_base: std.Io.Writer.Allocating = .init(gpa);
        defer root_writer_base.deinit();
        const root_writer = &root_writer_base.writer;
        const root_input_ptr = asset_map.getPtr(try json_arena.print("Assets/{s}", .{record_uri.id})) orelse unreachable;
        if (std.mem.startsWith(u8, root_input_ptr.data, "FrDT\x00\x00\x00\x00\x03")) {
            // .brson
            const decoder = C.BrotliDecoderCreateInstance(brotli_allocator_alloc, brotli_allocator_free, @ptrCast(@alignCast(@constCast(&gpa)))) orelse {
                return error.DecompressFailed;
            };
            defer C.BrotliDecoderDestroyInstance(decoder);
            var total_out: usize = 0;
            var available_in: usize = root_input_ptr.data[9..].len;
            var next_in: [*c]const u8 = root_input_ptr.data[9..].ptr;

            var out_buf: [16384]u8 = undefined;
            each_decode: while (true) {
                var available_out: usize = out_buf.len;
                var next_out: [*c]u8 = &out_buf[0];
                const done = switch (C.BrotliDecoderDecompressStream(decoder, &available_in, &next_in, &available_out, &next_out, &total_out)) {
                    C.BROTLI_DECODER_RESULT_ERROR => return error.DecompressBrotliError,
                    C.BROTLI_DECODER_RESULT_SUCCESS => true,
                    C.BROTLI_DECODER_RESULT_NEEDS_MORE_INPUT => return error.DecompresBrotliEndOfInputStream,
                    C.BROTLI_DECODER_RESULT_NEEDS_MORE_OUTPUT => false,
                    else => unreachable,
                };
                try root_writer.writeAll(out_buf[0 .. out_buf.len - available_out]);
                if (done) break :each_decode;
            }
            try root_writer.flush();
            log.debug("Decompressed root {d} bytes -> {d} bytes", .{ root_input_ptr.data.len, root_writer_base.written().len });
        } else {
            // TODO: Detect .7zbson LZMA!
            // TODO: Remember how that works! I think it was LZMA1? I do remember it injecting bytes into the header for some truly cursed reason... I believe it was a 5-byte header and then that gets interrupted by an 8-byte length?
            log.err("unhandled root object file", .{});
            return error.DecompressUnknownFile;
        }

        // TODO: Debraindamage BSON back into JSON

        // TODO: Modify URIs in JSON

        // TODO: Braindamage JSON into BSON

        // Compress .brson
        const bson_to_compress = root_writer_base.written();
        var root_compressor_base: std.Io.Writer.Allocating = .init(gpa);
        defer root_compressor_base.deinit();
        const root_compressor = &root_compressor_base.writer;
        try root_compressor.writeAll("FrDT\x00\x00\x00\x00\x03");
        {
            const encoder = C.BrotliEncoderCreateInstance(brotli_allocator_alloc, brotli_allocator_free, @ptrCast(@alignCast(@constCast(&gpa)))) orelse {
                return error.CompressFailed;
            };
            defer C.BrotliEncoderDestroyInstance(encoder);
            var total_out: usize = 0;
            var available_in: usize = bson_to_compress.len;
            var next_in: [*c]const u8 = bson_to_compress.ptr;

            // The compression stream API is weird.
            // TODO: Make sense of this, I'm just forcing it
            var out_buf: [16384]u8 = undefined;
            each_encode: while (true) {
                var available_out: usize = out_buf.len;
                var next_out: [*c]u8 = &out_buf[0];
                const done1 = switch (C.BrotliEncoderCompressStream(encoder, C.BROTLI_OPERATION_PROCESS, &available_in, &next_in, &available_out, &next_out, &total_out)) {
                    C.BROTLI_DECODER_RESULT_ERROR => return error.DecompressBrotliError,
                    C.BROTLI_DECODER_RESULT_SUCCESS => true,
                    C.BROTLI_DECODER_RESULT_NEEDS_MORE_INPUT => return error.DecompresBrotliEndOfInputStream,
                    C.BROTLI_DECODER_RESULT_NEEDS_MORE_OUTPUT => false,
                    else => unreachable,
                };
                try root_compressor.writeAll(out_buf[0 .. out_buf.len - available_out]);
                if (!done1) continue :each_encode;
                const done2 = switch (C.BrotliEncoderCompressStream(encoder, C.BROTLI_OPERATION_FLUSH, &available_in, &next_in, &available_out, &next_out, &total_out)) {
                    C.BROTLI_DECODER_RESULT_ERROR => return error.DecompressBrotliError,
                    C.BROTLI_DECODER_RESULT_SUCCESS => true,
                    C.BROTLI_DECODER_RESULT_NEEDS_MORE_INPUT => return error.DecompresBrotliEndOfInputStream,
                    C.BROTLI_DECODER_RESULT_NEEDS_MORE_OUTPUT => false,
                    else => unreachable,
                };
                try root_compressor.writeAll(out_buf[0 .. out_buf.len - available_out]);
                if (done2) break :each_encode;
            }
            each_finish: while (true) {
                var available_out: usize = out_buf.len;
                var next_out: [*c]u8 = &out_buf[0];
                const done = switch (C.BrotliEncoderCompressStream(encoder, C.BROTLI_OPERATION_FINISH, &available_in, &next_in, &available_out, &next_out, &total_out)) {
                    C.BROTLI_DECODER_RESULT_ERROR => return error.DecompressBrotliError,
                    C.BROTLI_DECODER_RESULT_SUCCESS => true,
                    C.BROTLI_DECODER_RESULT_NEEDS_MORE_INPUT => return error.DecompresBrotliEndOfInputStream,
                    C.BROTLI_DECODER_RESULT_NEEDS_MORE_OUTPUT => false,
                    else => unreachable,
                };
                try root_compressor.writeAll(out_buf[0 .. out_buf.len - available_out]);
                if (done) break :each_finish;
            }
            try root_compressor.flush();
            log.debug("Compressed root {d} bytes -> {d} bytes", .{ bson_to_compress.len, root_compressor_base.written().len });

            // Replace it!
            replace_hash_size: {
                for (raw_record.object.get("assetManifest").?.array.items) |*asset_info| {
                    if (std.mem.eql(u8, asset_info.object.get("hash").?.string, record_uri.id)) {
                        try asset_info.object.put(json_arena, "bytes", .{ .integer = @intCast(root_compressor_base.written().len) });
                        break :replace_hash_size;
                    }
                }
                log.err("Could not find root record in asset manifest", .{});
                return error.AssetManifestUpdateFailed;
            }
            {
                const old = root_input_ptr.data;
                const new = try root_compressor_base.toOwnedSlice();
                errdefer gpa.free(new);
                {
                    root_input_ptr.data = new;
                    gpa.free(old);
                }
            }
        }
    }

    // Pack it all into a Zip output file
    log.info("Writing resonitepackage \"{s}\"", .{out_fname});
    {
        var out_file = try Io.Dir.cwd().createFile(io, out_fname, .{
            .read = true,
        });
        errdefer Io.Dir.cwd().deleteFile(io, out_fname) catch {};
        defer out_file.close(io);
        var writer_buf: [1024 * 16]u8 = undefined;
        var writer_obj = out_file.writer(io, &writer_buf);
        const writer = &writer_obj.interface;

        // Main part
        {
            var iter = asset_map.iterator();
            while (iter.next()) |kv| {
                const entry = kv.value_ptr;
                entry.offset = @intCast(writer_obj.logicalPos());
                log.info("- {X:0>8}: entry \"{s}\" ({d} bytes)", .{ entry.offset.?, kv.key_ptr.*, entry.data.len });

                //
                // Local file header
                //
                // We assume PKUNZIP version 2.0 as a minimum, as we have subdirectories.
                // .resonitepackage files are also probably noncompliant as they lack subdirectory entries, so we will continue this tradition of probable noncompliance.
                try writer.writeInt(u32, 0x04034B50, .little); // "PK\x03\x04"
                try writer.writeInt(u16, 20, .little); // Minimum Zip file version
                try writer.writeInt(u16, 0, .little); // General purpose bit flag
                try writer.writeInt(u16, 0, .little); // Compression method (Deflate is slow and not even Resonite does that, so don't compress it)
                try writer.writeInt(u16, 0, .little); // Last modified file time
                try writer.writeInt(u16, 0, .little); // Last modified file date
                try writer.writeInt(u32, std.hash.Crc32.hash(entry.data), .little); // CRC-32
                try writer.writeInt(u32, @intCast(entry.data.len), .little); // Compressed size
                try writer.writeInt(u32, @intCast(entry.data.len), .little); // Uncompressed size
                try writer.writeInt(u16, @intCast(kv.key_ptr.*.len), .little); // File name length
                try writer.writeInt(u16, 0, .little); // Extra field length
                try writer.writeAll(kv.key_ptr.*); // File name

                //
                // Data
                //
                try writer.writeAll(entry.data);
            }
        }

        // Central directory
        const central_directory_start = writer_obj.logicalPos();
        {
            var iter = asset_map.iterator();
            while (iter.next()) |kv| {
                const entry = kv.value_ptr;
                try writer.writeInt(u32, 0x02014B50, .little); // "PK\x01\x02"
                try writer.writeInt(u16, 20 + (0 << 8), .little); // Zip file created by version
                try writer.writeInt(u16, 20, .little); // Minimum Zip file version
                try writer.writeInt(u16, 0, .little); // General purpose bit flag
                try writer.writeInt(u16, 0, .little); // Compression method (Deflate is slow and not even Resonite does that, so don't compress it)
                try writer.writeInt(u16, 0, .little); // Last modified file time
                try writer.writeInt(u16, 0, .little); // Last modified file date
                try writer.writeInt(u32, std.hash.Crc32.hash(entry.data), .little); // CRC-32
                try writer.writeInt(u32, @intCast(entry.data.len), .little); // Compressed size
                try writer.writeInt(u32, @intCast(entry.data.len), .little); // Uncompressed size
                try writer.writeInt(u16, @intCast(kv.key_ptr.*.len), .little); // File name length
                try writer.writeInt(u16, 0, .little); // Extra field length
                try writer.writeInt(u16, 0, .little); // File comment length
                try writer.writeInt(u16, 0, .little); // Disk number start
                try writer.writeInt(u16, 0, .little); // Internal file attributes
                try writer.writeInt(u32, 0, .little); // External file attributes
                try writer.writeInt(u32, entry.offset.?, .little); // Relative offset of local header
                try writer.writeAll(kv.key_ptr.*); // File name
            }
        }
        const central_directory_end = writer_obj.logicalPos();
        const central_directory_size: u32 = @intCast(central_directory_end - central_directory_start);
        // End of central directory record
        {
            try writer.writeInt(u32, 0x06054B50, .little); // "PK\x05\x06"
            try writer.writeInt(u16, 0, .little); // Disk number
            try writer.writeInt(u16, 0, .little); // Which disk has the start of the central directory?
            try writer.writeInt(u16, @intCast(asset_map.count()), .little); // Central directory entries on this disk
            try writer.writeInt(u16, @intCast(asset_map.count()), .little); // Central directory entry count
            try writer.writeInt(u32, central_directory_size, .little); // Central directory size
            try writer.writeInt(u32, @intCast(central_directory_start), .little); // Central directory start offset
            try writer.writeInt(u16, 0, .little); // File comment length
        }

        // Don't forget to flush!
        try writer.flush();
    }
}

const asset_entry_t = struct {
    data: []u8,
    offset: ?u32 = null,
};

const mem_wrapper_t = struct {
    size: usize,
    data: [0]u8,
};
fn brotli_allocator_alloc(opt_ud: ?*anyopaque, size: usize) callconv(.c) ?*anyopaque {
    const allocator: *std.mem.Allocator = @ptrCast(@alignCast(@constCast(opt_ud.?)));
    const wrapper: *mem_wrapper_t = @ptrCast(allocator.allocBytesAligned(.of(mem_wrapper_t), size + @sizeOf(mem_wrapper_t), 0) catch return null);
    wrapper.size = size;
    return &wrapper.data;
}
fn brotli_allocator_free(opt_ud: ?*anyopaque, opt_addr: ?*anyopaque) callconv(.c) void {
    if (opt_addr == null) return; // It is acceptable to pass NULL as an address, and one MUST do nothing in that case.
    const allocator: *std.mem.Allocator = @ptrCast(@alignCast(@constCast(opt_ud.?)));
    // Why yes, this part is ugly, bear with me on this one.
    const wrapper: *mem_wrapper_t = @ptrFromInt(@intFromPtr(opt_addr.?) - @sizeOf(mem_wrapper_t));
    allocator.free(@as([]align(@alignOf(mem_wrapper_t)) u8, @alignCast(@as([*]u8, @ptrCast(@alignCast(wrapper)))[0 .. @sizeOf(mem_wrapper_t) + wrapper.size])));
}
