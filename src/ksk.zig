//! This is the l10n/i18n/国際化/kokusaika/KSK module with all the messages in it.
const std = @import("std");
const Io = std.Io;
const log = std.log.scoped(.rrb_ksk);

pub const locale_t = enum(u8) { en_GB, ja };
pub var current_locale: locale_t = .en_GB;

const SEP = std.fs.path.sep_str;

pub const KSKTAG = union(enum) {
    asset_is_corrupted_prefix: void,
    cli_usage: void,
    cli_usage_show_this_help: void,
    cli_usage_list: void,
    cli_usage_pack: void,
    cli_usage_hint: struct { buf: *[1024]u8, arg0: []const u8 },
    cli_err_invalid_args: void,
    corrupt_asset_count: void,
    err_asset_corrupted: struct { buf: *[1024]u8, hash: []const u8 },
    err_could_not_find_assets_dir: void,
    err_could_not_find_user_dir: void,
    gui_usage_run_gui: void,
    gui_usage_run_gui_with_dir: void,
};

// Win32 API declarations.
extern fn GetUserDefaultLangID() std.os.windows.LANGID;
extern fn SetConsoleOutputCP(std.os.windows.UINT) std.os.windows.BOOL;

pub fn init_locale(arena: std.mem.Allocator, init: std.process.Init) !void {
    if (@import("builtin").target.os.tag == .windows) {
        // Force console output to UTF-8.
        _ = SetConsoleOutputCP(65001);
    }

    switch (@import("builtin").target.os.tag) {
        .windows => {
            // The Windows version.
            const langid = GetUserDefaultLangID();
            log.debug("LANGID: 0x{X:0>4}", .{langid});
            switch (langid) {
                0x0411 => {
                    // "Japanese", AKA ja_NZ (ごめんw)
                    current_locale = .ja;
                },
                else => {
                    // Defaulting to English, assumed to be British English
                    current_locale = .en_GB;
                },
            }
        },

        else => {
            // The not-Windows version.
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
        },
    }
}

pub fn KSK(tag: KSKTAG) []const u8 {
    return KSK_for_locale(current_locale, tag);
}

pub fn KSK_for_locale(locale: locale_t, tag: KSKTAG) [:0]const u8 {
    return switch (tag) {
        .asset_is_corrupted_prefix => switch (locale) {
            .ja => "[使われないゴミなアセット] ",
            else => "[CORRUPTED ASSETS] ",
        },
        .cli_usage => switch (locale) {
            .ja => "使用:",
            else => "Usage:",
        },
        .cli_usage_show_this_help => switch (locale) {
            .ja => "この助けの見せる。",
            else => "Show this help information.",
        },
        .cli_usage_list => switch (locale) {
            .ja => "アカウントバックアップを読み込んでインベントリに全部を見せる。",
            else => "Reads the account backup and lists everything in your inventory.",
        },
        .cli_usage_pack => switch (locale) {
            .ja => "インベントリから読み込んで*.resonitepackageに保存する。",
            else => "Reads an item from your inventory, and saves it as a *.resonitepackage.",
        },
        .cli_usage_hint => |d| switch (locale) {
            .ja => std.mem.printSentinel(d.buf, "助けのために: {s} --help", .{d.arg0}, 0) catch unreachable,
            else => std.mem.printSentinel(d.buf, "For help, run: {s} --help", .{d.arg0}, 0) catch unreachable,
        },
        .cli_err_invalid_args => switch (locale) {
            .ja => "そのコマンドラインの入力わからん",
            else => "Invalid command line arguments",
        },
        .corrupt_asset_count => switch (locale) {
            .ja => "ゴミなアセット数",
            else => "Number of corrupt assets",
        },
        .err_asset_corrupted => |d| switch (locale) {
            .ja => std.mem.printSentinel(d.buf, "「{s}」っていうアセットはゴミですよ！", .{d.hash}, 0) catch unreachable,
            else => std.mem.printSentinel(d.buf, "Asset \"{s}\" is corrupted!", .{d.hash}, 0) catch unreachable,
        },
        .err_could_not_find_assets_dir => switch (locale) {
            .ja => "「Assets」ディレクトリを見つけれなかった",
            else => "Could not find \"Assets\" subdirectory",
        },
        .err_could_not_find_user_dir => switch (locale) {
            .ja => "ユーザーの「U-*" ++ SEP ++ "Records」ディレクトリを見つけれなかった",
            else => "Could not find a \"U-*" ++ SEP ++ "Records\" subdirectory for the user",
        },
        .gui_usage_run_gui => switch (locale) {
            .ja => "restore-reso-backupのGUIを開く。",
            else => "Runs the restore-reso-backup GUI.",
        },
        .gui_usage_run_gui_with_dir => switch (locale) {
            .ja => "restore-reso-backupのGUIを開いてアカウントバックアップを読み込む。",
            else => "Runs the restore-reso-backup GUI and loads the given account backup.",
        },
    };
}
