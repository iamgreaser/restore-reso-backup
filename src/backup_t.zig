//! Account backup data and logic.
const std = @import("std");
const log = std.log.scoped(.rrb_backup);
const Io = std.Io;

const rrb = @import("root.zig");
const KSK = rrb.KSK;

const backup_t = @This();
gpa: std.mem.Allocator,
io: Io,
base_path: []u8,

init_arena_base: *std.heap.ArenaAllocator,
init_arena: std.mem.Allocator,

assets_dir: Io.Dir,
user_dir: Io.Dir,

asset_length_map: std.StringArrayHashMapUnmanaged(u64) = .empty,
corrupt_assets: std.StringArrayHashMapUnmanaged(void) = .empty,
record_list: std.ArrayList(rrb.record_t) = .empty,

pub fn open(gpa: std.mem.Allocator, io: Io, base_path: []const u8) !backup_t {
    // Set up an arena
    const init_arena_base = try gpa.create(std.heap.ArenaAllocator);
    errdefer gpa.destroy(init_arena_base);
    init_arena_base.* = std.heap.ArenaAllocator.init(gpa);
    errdefer init_arena_base.deinit();
    const init_arena = init_arena_base.allocator();

    const dup_base_path = try init_arena.dupe(u8, base_path);

    // Get any subdirectories that we might care about
    // We want these subdirectories:
    // - "Assets"
    // - The first thing starting with "U-"
    var base = try Io.Dir.cwd().openDir(io, base_path, .{ .iterate = true });
    defer base.close(io);
    var opt_result_assets: ?Io.Dir = null;
    errdefer if (opt_result_assets) |d| d.close(io);
    var opt_result_user_records: ?Io.Dir = null;
    errdefer if (opt_result_user_records) |d| d.close(io);
    {
        var iter = base.iterate();
        while (try iter.next(io)) |entry| {
            if (entry.kind == .directory) {
                if (std.mem.eql(u8, entry.name, "Assets")) {
                    if (opt_result_assets == null) {
                        opt_result_assets = base.openDir(io, entry.name, .{
                            .iterate = true,
                        }) catch null;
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

    const assets_dir = (opt_result_assets orelse {
        log.err("{s}", .{KSK(.err_could_not_find_assets_dir)});
        return error.FileNotFound;
    });
    const user_dir = (opt_result_user_records orelse {
        log.err("{s}", .{KSK(.err_could_not_find_user_dir)});
        return error.FileNotFound;
    });

    return .{
        .gpa = gpa,
        .io = io,
        .base_path = dup_base_path,

        .init_arena_base = init_arena_base,
        .init_arena = init_arena,

        .assets_dir = assets_dir,
        .user_dir = user_dir,
    };
}

pub fn init_asset_lengths(backup: *backup_t) !void {
    // Set up a dictionary of asset lengths
    backup.asset_length_map = .empty;

    // Load all asset lengths
    {
        var iter = backup.assets_dir.iterate();
        each_entry: while (iter.next(backup.io) catch |e| entry: {
            log.err("error iterating an unknown asset: {}", .{e});
            break :entry null;
        }) |entry| {
            const stat = backup.assets_dir.statFile(backup.io, entry.name, .{}) catch |e| {
                log.err("error reading asset \"{s}\": {}", .{ entry.name, e });
                continue :each_entry;
            };
            //log.debug("stat: {s} {d}", .{ entry.name, stat.size });
            try backup.asset_length_map.put(backup.init_arena, try backup.init_arena.dupe(u8, entry.name), stat.size);
        }
    }
}

pub fn init_record_list(backup: *backup_t) !void {
    // Iterate over the directory
    var iter = backup.user_dir.iterate();
    each_entry: while (try iter.next(backup.io)) |entry| {
        if (entry.kind != .file) continue :each_entry;
        // Load this file!
        const file_data = backup.user_dir.readFileAlloc(backup.io, entry.name, backup.gpa, .unlimited) catch |e| {
            log.err("{s}: could not load record: {}", .{ entry.name, e });
            continue :each_entry;
        };
        defer backup.gpa.free(file_data);
        //log.debug("entry {d:>10} bytes, name {s}", .{ file_data.len, entry.name });
        var record = rrb.record_t.load_from_slice(backup.gpa, file_data) catch |e| {
            log.err("{s}: could not parse record: {}", .{ entry.name, e });
            continue :each_entry;
        };
        {
            errdefer record.deinit(backup.gpa);
            try backup.record_list.append(backup.init_arena, record);
        }

        // Check for corruption
        if (record.d.assetManifest) |asset_list| {
            for (asset_list) |asset| {
                if (asset.bytes != (backup.asset_length_map.get(asset.hash) orelse (asset.bytes ^ 1))) {
                    if (backup.corrupt_assets.get(asset.hash) == null) {
                        var buf: [1024]u8 = undefined;
                        log.err("{s}", .{KSK(.{ .err_asset_corrupted = .{
                            .buf = &buf,
                            .hash = asset.hash,
                        } })});
                        try backup.corrupt_assets.put(backup.init_arena, try backup.init_arena.dupe(u8, asset.hash), {});
                    }
                }
            }
        }
    }

    // Sort records
    std.sort.block(rrb.record_t, backup.record_list.items, {}, rrb.record_t.sort_less_fn);
}

pub fn close(backup: *backup_t) void {
    for (backup.record_list.items) |*record| record.deinit(backup.gpa);

    backup.user_dir.close(backup.io);
    backup.assets_dir.close(backup.io);

    backup.init_arena_base.deinit();
    backup.gpa.destroy(backup.init_arena_base);

    backup.* = undefined;
}
