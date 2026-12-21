//! By convention, root.zig is the root source file when making a package.
pub const VERSION_STRING = "0.1+dev";

const std = @import("std");
const log = std.log.scoped(.rrb_lib);
const Io = std.Io;

const ksk_module = @import("ksk.zig");
pub const KSK = ksk_module.KSK;

pub const brotli = @import("brotli.zig");
pub const bson = @import("bson.zig");

const C = @import("C");

pub fn init(arena: std.mem.Allocator, proc_init: std.process.Init) !void {
    try ksk_module.init_locale(arena, proc_init);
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

    pub fn read_asset(record: *const record_t, gpa: std.mem.Allocator, io: Io, assets_dir: *Io.Dir, name: []const u8) ![]u8 {
        _ = record;
        const file_data = try assets_dir.readFileAlloc(io, name, gpa, .unlimited);
        errdefer gpa.free(file_data);
        return file_data;
    }
};

pub const record_uri_t = struct {
    scheme: []const u8,
    user: ?[]const u8,
    id: []const u8,
    format: ?[]const u8,
    pub fn decode(s: []const u8) !record_uri_t {
        var rem = s;
        const scheme, rem = std.mem.cut(u8, rem, ":///") orelse return error.InvalidUri;
        const user, rem = std.mem.cut(u8, rem, "/") orelse .{ null, rem };
        const id, const format = std.mem.cut(u8, rem, ".") orelse .{ rem, null };
        return .{
            .scheme = scheme,
            .user = user,
            .id = id,
            .format = format,
        };
    }
};
test record_uri_t {
    // Example of a packdb.
    {
        const record_uri = try record_uri_t.decode(
            "packdb:///122222222222222222222222222222222222222222222222222222222222222f",
        );
        try std.testing.expectEqualStrings("packdb", record_uri.scheme);
        try std.testing.expect(record_uri.user == null);
        try std.testing.expectEqualStrings("122222222222222222222222222222222222222222222222222222222222222f", record_uri.id);
        try std.testing.expect(record_uri.format == null);
    }

    // Example of a .brson resdb.
    {
        const record_uri = try record_uri_t.decode(
            "resdb:///122222222222222222222222222222222222222222222222222222222222222f.brson",
        );
        try std.testing.expectEqualStrings("resdb", record_uri.scheme);
        try std.testing.expect(record_uri.user == null);
        try std.testing.expectEqualStrings("122222222222222222222222222222222222222222222222222222222222222f", record_uri.id);
        try std.testing.expectEqualStrings("brson", record_uri.format orelse "(null)");
    }

    // Example of a .7zbson resdb, as per NeosVR.
    {
        const record_uri = try record_uri_t.decode(
            "resdb:///122222222222222222222222222222222222222222222222222222222222222f.7zbson",
        );
        try std.testing.expectEqualStrings("resdb", record_uri.scheme);
        try std.testing.expect(record_uri.user == null);
        try std.testing.expectEqualStrings("122222222222222222222222222222222222222222222222222222222222222f", record_uri.id);
        try std.testing.expectEqualStrings("7zbson", record_uri.format orelse "(null)");
    }

    // Example of a .7zbson neosdb, as per NeosVR.
    {
        const record_uri = try record_uri_t.decode(
            "neosdb:///122222222222222222222222222222222222222222222222222222222222222f.7zbson",
        );
        try std.testing.expectEqualStrings("neosdb", record_uri.scheme);
        try std.testing.expect(record_uri.user == null);
        try std.testing.expectEqualStrings("122222222222222222222222222222222222222222222222222222222222222f", record_uri.id);
        try std.testing.expectEqualStrings("7zbson", record_uri.format orelse "(null)");
    }

    // NOTE: I don't have examples of the NeosVR equivalent of a `resrec` right now!

    // Concrete example of an important resrec owned by a user, specifically the "Creator Jam Public" folder.
    {
        const record_uri = try record_uri_t.decode(
            "resrec:///U-Medra/R-671603aa-4805-4c2b-bcce-3c9cca675626",
        );
        try std.testing.expectEqualStrings("resrec", record_uri.scheme);
        try std.testing.expectEqualStrings("U-Medra", record_uri.user orelse "(null)");
        try std.testing.expectEqualStrings("R-671603aa-4805-4c2b-bcce-3c9cca675626", record_uri.id);
        try std.testing.expect(record_uri.format == null);
    }

    // Concrete example of an important resrec owned by a group, specifically the "JP Publics" folder.
    {
        const record_uri = try record_uri_t.decode(
            "resrec:///G-Shared-Project-rheni/R-4f5d67b4-b913-4ca2-bc57-3d8141e36941",
        );
        try std.testing.expectEqualStrings("resrec", record_uri.scheme);
        try std.testing.expectEqualStrings("G-Shared-Project-rheni", record_uri.user orelse "(null)");
        try std.testing.expectEqualStrings("R-4f5d67b4-b913-4ca2-bc57-3d8141e36941", record_uri.id);
        try std.testing.expect(record_uri.format == null);
    }

    // Concrete proof that Froox has never written a standard.
    {
        const record_uri = try record_uri_t.decode(
            "resrec:///G-Resonite/Inventory/SpawnObjects",
        );
        try std.testing.expectEqualStrings("resrec", record_uri.scheme);
        try std.testing.expectEqualStrings("G-Resonite", record_uri.user orelse "(null)");
        try std.testing.expectEqualStrings("Inventory/SpawnObjects", record_uri.id);
        try std.testing.expect(record_uri.format == null);
    }
}
