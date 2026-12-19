# WARNING! WARNING! WARNING! If you run a backup with ResoniteAccountDownloader and the download fails part way through, it will dump a bunch of empty files where the assets should be, and then if you attempt to update the backup, it will skip these files, and you will have a corrupt backup! Before you start deleting things, make damn sure this hasn't happened!

This will soon have a tool to take any [ResoniteAccountDownloader](https://github.com/Yellow-Dog-Man/ResoniteAccountDownloader) backup and convert it to a resonitepackage, so that it can be re-imported at will.

## Roadmap

- [x] Bourne shell prototype
  - This can't do everything and the end result is going to break, so I need some native tooling because BSON is so shitty that nobody who can code actually cares about it, so I don't have any command-line tools on hand.
- [?] Tcl/Tk prototype, which will use external tools as per the Bourne shell prototype, and will have English and Japanese localisation
  - Not sure if I'll do this.
- [ ] Native code CLI, written in Zig
- [ ] The "real thing", will will be that as a single .exe with a GUI, and will probably be written with Zig (because LLMs are bad at C, and it's likely that one will break things if I go with C)

I will do what I can to make sure this works nicely in Wine with the Linux version of Resonite.
But I'll also provide a portable CLI version.

I will eventually track down someone who can do a Korean localisation.

### Native CLI

Titled `rrb` ("Restore Resonite Backup")

Subtools:

- [x] `rrb` - Same as `rrb --help`.
- [x] `rrb --help` - Show help.
- [x] `rrb path/to/backup/directory list` - Lists all items that can be recovered, based on where they are in the inventory directory tree.
- [ ] `rrb path/to/backup/directory pack R-item-id path/to/output-package.resonitepackage` - Packs an item into a resonitepackage.

### The "real thing" (Win32 native GUI)

Same title, but if you're building for Windows, there's a good chance you only know how to use a GUI.

- `rrb` - Spawn GUI (this differs from the CLI).
- `rrb path/to/backup/directory` - Spawn GUI and open the provided backup directory.
- The rest: As per the CLI.

I will be making use of comctl32 here. Yep, this is going to be a raw native Win32 GUI.

## AI disclosure

LLMs will be used to help with translation. I do know how to speak broken Japanese, and I have dictionary software on hand.

AI-assisted commits can be accepted, but you are responsible for what you commit. They will be human-verified, and I reserve the right to reject anything that's too complicated, so be considerate.
