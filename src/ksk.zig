//! This is the l10n/i18n/国際化/kokusaika/KSK module with all the messages in it.
const std = @import("std");
const Io = std.Io;
const log = std.log.scoped(.rrb_ksk);

pub const locale_t = enum(u8) { en_GB, ja };
pub var current_locale: locale_t = .en_GB;

pub const KSKTAG = union(enum) {
    cli_usage: void,
    cli_usage_show_this_help: void,
    cli_usage_hint: struct { buf: *[1024]u8, arg0: []const u8 },
    cli_err_invalid_args: void,
};

pub fn init_locale(arena: std.mem.Allocator, init: std.process.Init) !void {
    // TODO: The Windows version. This is the not-Windows version.
    const lang = try init.minimal.environ.getAlloc(arena, "LANG");
    log.debug("LANG: \"{s}\"", .{lang});

    // This is minimal, and only supports UTF-8.
    if (std.mem.startsWith(u8, lang, "en")) {
        // English, assumed to be British English
        current_locale = .en_GB;
    } else if (std.mem.startsWith(u8, lang, "ja")) {
        // "Japanese", AKA ja_NZ (ごめんw)
        current_locale = .ja;
    } else {
        log.warn("Locale not detected from \"{s}\", defaulting to en_GB (English)", .{lang});
        current_locale = .en_GB;
    }
}

pub fn KSK(tag: KSKTAG) []const u8 {
    return KSK_for_locale(current_locale, tag);
}

pub fn KSK_for_locale(locale: locale_t, tag: KSKTAG) [:0]const u8 {
    return switch (tag) {
        .cli_usage => switch (locale) {
            .ja => "使用:",
            else => "Usage:",
        },
        .cli_usage_show_this_help => switch (locale) {
            .ja => "この助けの見せる。",
            else => "Show this help information.",
        },
        .cli_usage_hint => |d| switch (locale) {
            .ja => std.mem.printSentinel(d.buf, "助けのために: {s} --help", .{d.arg0}, 0) catch unreachable,
            else => std.mem.printSentinel(d.buf, "For help, run: {s} --help", .{d.arg0}, 0) catch unreachable,
        },
        .cli_err_invalid_args => switch (locale) {
            .ja => "そのコマンドラインの入力わからん",
            else => "Invalid command line arguments",
        },
    };
}
