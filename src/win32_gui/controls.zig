//! Standard Win32 controls (built-in + comctl32).
//! bi_ denotes built-in controls (probably in user32).
//! cc_ denotes common controls (in comctl32).
const std = @import("std");
const log = std.log.scoped(.rrb_win32_gui_controls);
const Io = std.Io;

const C = @import("C");

const win32_gui = @import("../win32_gui.zig");
const wcls_t = win32_gui.wcls_t;
const special_styles = win32_gui.special_styles;

const rrb = @import("restore_reso_backup");
const KSK = rrb.KSK;

pub const bi_frame_cls: wcls_t(.{
    .wnd_special_style_t = special_styles.static_style_t,
}, .{
    .name = "STATIC",
    .style = .{},
    .wnd_style = .{
        .main = .child,
        .special = .{
            .type = .etchedframe,
            .noprefix = true,
        },
        .visible = true,
    },
    .wndproc = C.DefWindowProcW,
}) = .builtin(.{});

pub const bi_group_cls: wcls_t(.{
    .wnd_special_style_t = special_styles.button_style_t,
}, .{
    .name = "BUTTON",
    .style = .{},
    .wnd_style = .{
        .main = .child,
        .special = .{
            .type = .groupbox,
            .text_type = .text,
            .text_halign = .left,
            .text_valign = .vcenter,
        },
        .visible = true,
    },
    .wndproc = C.DefWindowProcW,
}) = .builtin(.{});

pub const bi_pushbutton_cls: wcls_t(.{
    .wnd_special_style_t = special_styles.button_style_t,
}, .{
    .name = "BUTTON",
    .style = .{},
    .wnd_style = .{
        .main = .child,
        .special = .{
            .type = .pushbutton,
            .text_type = .text,
            .text_halign = .center,
            .text_valign = .vcenter,
        },
        .visible = true,
    },
    .wndproc = C.DefWindowProcW,
}) = .builtin(.{});

pub const bi_radio_cls: wcls_t(.{
    .wnd_special_style_t = special_styles.button_style_t,
}, .{
    .name = "BUTTON",
    .style = .{},
    .wnd_style = .{
        .main = .child,
        .special = .{
            .type = .autoradiobutton,
            .text_type = .text,
            .text_halign = .left,
            .text_valign = .vcenter,
        },
        .visible = true,
    },
    .wndproc = C.DefWindowProcW,
}) = .builtin(.{});

pub const bi_text_left_cls: wcls_t(.{
    .wnd_special_style_t = special_styles.static_style_t,
}, .{
    .name = "STATIC",
    .style = .{},
    .wnd_style = .{
        .main = .child,
        .special = .{
            .type = .left,
            .noprefix = true,
        },
        .visible = true,
    },
    .wndproc = C.DefWindowProcW,
}) = .builtin(.{});
pub const bi_text_center_cls: wcls_t(.{
    .wnd_special_style_t = special_styles.static_style_t,
}, .{
    .name = "STATIC",
    .style = .{},
    .wnd_style = .{
        .main = .child,
        .special = .{
            .type = .center,
            .noprefix = true,
        },
        .visible = true,
    },
    .wndproc = C.DefWindowProcW,
}) = .builtin(.{});

pub const cc_listview_cls: wcls_t(.{
    .wnd_special_style_t = special_styles.listview_style_t,
}, .{
    .name = "SysListView32", // WC_LISTVIEW
    .style = .{},
    .wnd_style = .{
        .main = .child,
        .special = .{
            .type = .icon,
            .shareimagelists = true, // It's easier to let a `defer` do the cleanup.
            .autoarrange = true,
        },
        .visible = true,
        //.vscroll = true,
    },
    .wndproc = C.DefWindowProcW,
}) = .builtin(.{});
