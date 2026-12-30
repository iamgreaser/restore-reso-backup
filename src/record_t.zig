//! Records in an account backup.
const std = @import("std");
const log = std.log.scoped(.rrb_backup);
const Io = std.Io;

const rrb = @import("root.zig");
const KSK = rrb.KSK;

const record_t = @This();

arena_base: *std.heap.ArenaAllocator,
arena: std.mem.Allocator,
blob: []u8,
raw: std.json.Value,
d: parsed_t,

pub const parsed_t = struct {
    id: []const u8,
    recordType: enum(u8) { directory, link, object, world, texture, audio },
    name: ?[]const u8 = null,
    assetUri: ?[]const u8 = null,
    path: ?[]const u8 = null,
    creationTime: ?[]const u8 = null,
    lastModificationTime: ?[]const u8 = null,
    assetManifest: ?[]asset_info_t = null,
};

pub const asset_info_t = struct {
    hash: []const u8,
    bytes: u64,
};

pub fn load_from_slice(gpa: std.mem.Allocator, blob: []u8) !record_t {
    var arena_base = try gpa.create(std.heap.ArenaAllocator);
    errdefer gpa.destroy(arena_base);
    arena_base.* = .init(gpa);
    errdefer arena_base.deinit();
    const arena = arena_base.allocator();
    const blob_dupe = try arena.dupe(u8, blob);
    const raw = try std.json.parseFromSliceLeaky(std.json.Value, arena, blob_dupe, .{});
    const d = try std.json.parseFromValueLeaky(record_t.parsed_t, arena, raw, .{
        .ignore_unknown_fields = true,
    });
    return .{
        .arena_base = arena_base,
        .arena = arena,
        .blob = blob,
        .raw = raw,
        .d = d,
    };
}

pub fn deinit(record: *record_t, gpa: std.mem.Allocator) void {
    record.arena_base.deinit();
    gpa.destroy(record.arena_base);
}

pub fn sort_less_fn(_ctx: void, lhs: record_t, rhs: record_t) bool {
    _ = _ctx;
    // Sort by path, nulls last (greater)
    if (lhs.d.path) |lp| {
        if (rhs.d.path) |rp| {
            switch (std.mem.order(u8, lp, rp)) {
                .lt => return true,
                .gt => return false,
                .eq => {}, // Continue
            }
        } else {
            return true;
        }
    } else if (rhs.d.name != null) {
        return false;
    }

    // If equal, sort by creation time, assuming not null
    return std.mem.lessThan(u8, lhs.d.creationTime orelse &.{}, rhs.d.creationTime orelse &.{});
}

pub fn read_asset(record: *const record_t, gpa: std.mem.Allocator, io: Io, assets_dir: *Io.Dir, name: []const u8) ![]u8 {
    _ = record;
    const file_data = try assets_dir.readFileAlloc(io, name, gpa, .unlimited);
    errdefer gpa.free(file_data);
    return file_data;
}
