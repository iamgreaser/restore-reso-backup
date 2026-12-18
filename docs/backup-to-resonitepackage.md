The basic form of this:

ResonitePackage:

- R-Main.json
- Assets/(sha256 hash)
- Metadata/(asset hash).(type)
- Variants/(asset hash)/(args)

Variants are probably optional.

Backup:

- U-(user id)/Records/R-(asset id).json
- Assets/(256-bit id)

Potential problems to investigate:

- Asset IDs in backups are not SHA-256 hashes of their contents! They could be a random number.
- Metadata is not available in a backup. If I have to generate these, I'll need to start building part of the final result sooner rather than later.

