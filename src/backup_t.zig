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

assets_dir: Io.Dir,
user_dir: Io.Dir,

pub fn open(gpa: std.mem.Allocator, io: Io, base_path: []const u8) !backup_t {
    const dup_base_path = try gpa.dupe(u8, base_path);
    errdefer gpa.free(dup_base_path);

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
        .assets_dir = assets_dir,
        .user_dir = user_dir,
    };
}

pub fn close(backup: *backup_t) void {
    backup.user_dir.close(backup.io);
    backup.assets_dir.close(backup.io);

    backup.gpa.free(backup.base_path);

    backup.* = undefined;
}
