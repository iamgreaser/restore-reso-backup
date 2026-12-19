const std = @import("std");
const log = std.log.scoped(.rrb_cli);
const rrb = @import("restore_reso_backup");
const Io = std.Io;
const KSK = rrb.KSK;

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

    var stdout_writer_backing: [1024]u8 = undefined;
    var stdout_writer_obj = Io.File.stdout().writer(io, &stdout_writer_backing);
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

fn list_records(gpa: std.mem.Allocator, io: Io, writer: *Io.Writer, base_dir: []const u8) !void {
    // Don't forget to flush!
    defer writer.flush() catch {};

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
        try writer.print("- \"{s}\" \"{?s}\\[{?s}]{?s}\" {} \"{?s}\"\n", .{ record.id, record.path, record.creationTime, record.name, record.recordType, record.assetUri });
    }
}

// Watch out! Here comes the copy-paste!
fn pack_record(gpa: std.mem.Allocator, io: Io, writer: *Io.Writer, base_dir: []const u8, record_id: []const u8, out_fname: []const u8) !void {
    // Don't forget to flush!
    defer writer.flush() catch {};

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
    _ = .{ user, assets };

    // Prepare an arena for all the JSON data
    var json_arena_base = std.heap.ArenaAllocator.init(gpa);
    defer json_arena_base.deinit();
    const json_arena = json_arena_base.allocator();

    // Fetch the record
    const file_data = try user.readFileAlloc(io, try json_arena.print("{s}.json", .{record_id}), json_arena, .unlimited);
    //log.debug("entry {d:>10} bytes, name {s}", .{ file_data.len, entry.name });
    // Process the raw JSON record because we need to modify a few fields but keep the rest intact
    const raw_record = try std.json.parseFromSliceLeaky(std.json.Value, json_arena, file_data, .{});
    const record = try std.json.parseFromValueLeaky(record_t, json_arena, raw_record, .{
        .ignore_unknown_fields = true,
    });

    log.debug("record {s} = \"{s}\"", .{ record_id, record.assetUri.? });
    for (record.assetManifest orelse &.{}) |asset_info| {
        log.debug("- {s} = {d} bytes", .{ asset_info.hash, asset_info.bytes });
    }

    _ = out_fname;
    log.debug("TODO!", .{});
}

pub const record_t = struct {
    id: []const u8,
    recordType: enum(u8) { directory, link, object, world, texture, audio },
    name: ?[]const u8 = null,
    assetUri: ?[]const u8 = null,
    path: ?[]const u8 = null,
    creationTime: ?[]const u8 = null,
    lastModificationTime: ?[]const u8 = null,
    assetManifest: ?[]asset_info_t = null,

    pub const asset_info_t = struct {
        hash: []const u8,
        bytes: u64,
    };

    pub fn sort_less_fn(_ctx: void, lhs: record_t, rhs: record_t) bool {
        _ = _ctx;
        // Sort by path, nulls last (greater)
        if (lhs.path) |lp| {
            if (rhs.path) |rp| {
                switch (std.mem.order(u8, lp, rp)) {
                    .lt => return true,
                    .gt => return false,
                    .eq => {}, // Continue
                }
            } else {
                return true;
            }
        } else if (rhs.name != null) {
            return false;
        }

        // If equal, sort by creation time, assuming not null
        return std.mem.lessThan(u8, lhs.creationTime.?, rhs.creationTime.?);
    }
};
