//! Records in an account backup.
const std = @import("std");
const log = std.log.scoped(.rrb_backup);
const Io = std.Io;

const rrb = @import("root.zig");
const KSK = rrb.KSK;

const record_t = @This();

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

pub fn read_asset(record: *const record_t, gpa: std.mem.Allocator, io: Io, assets_dir: *Io.Dir, name: []const u8) ![]u8 {
    _ = record;
    const file_data = try assets_dir.readFileAlloc(io, name, gpa, .unlimited);
    errdefer gpa.free(file_data);
    return file_data;
}
