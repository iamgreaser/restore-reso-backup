//! Special builtin and comctl32 styles for Win32 GUI.
const std = @import("std");
const log = std.log.scoped(.rrb_win32_gui_special_styles);
const Io = std.Io;

const C = @import("C");

const win32_gui = @import("../win32_gui.zig");

const rrb = @import("restore_reso_backup");
const KSK = rrb.KSK;

// NOTE: BS_RIGHTBUTTON is BS_LEFTTEXT
pub const button_style_t = packed struct(u16) {
    type: enum(u4) {
        pushbutton = 0x0,
        defpushbutton = 0x1,
        checkbox = 0x2,
        autocheckbox = 0x3,
        radiobutton = 0x4,
        @"3state" = 0x5,
        auto3state = 0x6,
        groupbox = 0x7,
        userbutton = 0x8,
        autoradiobutton = 0x9,
        //pushbox = 0xA,
        ownerdraw = 0xB,
    } = .pushbutton,
    _pad04: u1 = 0,
    lefttext: bool = false,
    text_type: enum(u2) {
        text = 0x0,
        icon = 0x1,
        bitmap = 0x2,
    } = .text,
    text_halign: enum(u2) {
        none = 0,
        left = 0x1,
        right = 0x2,
        center = 0x3,
    } = .none,
    text_valign: enum(u2) {
        none = 0,
        top = 0x1,
        bottom = 0x2,
        vcenter = 0x3,
    } = .none,
    pushlike: bool = false,
    multiline: bool = false,
    notify: bool = false,
    _pad15: u1 = 0, //flat: bool = false,
};

pub const static_style_t = packed struct(u16) {
    type: enum(u5) {
        left = 0x00,
        center = 0x01,
        right = 0x02,
        icon = 0x03,
        blackrect = 0x04,
        grayrect = 0x05,
        whiterect = 0x06,
        blackframe = 0x07,
        grayframe = 0x08,
        whiteframe = 0x09,
        // useritem = 0x0A,
        simple = 0x0B,
        leftnowordwrap = 0x0C,
        ownerdraw = 0x0D,
        bitmap = 0x0E,
        enhmetafile = 0x0F, // SS_METAPICT?
        etchedhoriz = 0x10,
        etchedvert = 0x11,
        etchedframe = 0x12,
    } = .left,
    _pad05: u1 = 0,
    _pad06: u1 = 0, // realsizecontrol: bool = false,
    noprefix: bool = false,
    notify: bool = false,
    centerimage: bool = false,
    rightjust: bool = false, // SS_RIGHTIMAGE?
    realsizeimage: bool = false,
    sunken: bool = false,
    _pad13: u1 = 0, // editcontrol: bool = false,
    ellipsis: enum(u2) {
        none = 0x0,
        // end = 0x1,
        // path = 0x2,
        // word = 0x3,
    } = .none,
};

pub const listview_style_t = packed struct(u16) {
    type: enum(u2) {
        icon = 0x0,
        report = 0x1,
        smallicon = 0x2,
        list = 0x3,
    } = .icon,
    singlesel: bool = false,
    showselalways: bool = false,
    sort: enum(u2) {
        none = 0,
        ascending = 0x1,
        descending = 0x2,
    } = .none,
    shareimagelists: bool = false,
    nolabelwrap: bool = false,
    autoarrange: bool = false,
    editlabels: bool = false,
    ownerdrawfixed: bool = false,
    @"align": enum(u1) {
        top = 0x0,
        left = 0x1,
    } = .top,
    ownerdata: bool = false,
    noscroll: bool = false,
    nocolumnheader: bool = false,
    nosortheader: bool = false,
};
