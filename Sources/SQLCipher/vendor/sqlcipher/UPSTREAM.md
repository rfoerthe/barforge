SQLCipher Community Edition, amalgamation, unmodified.

Source: https://github.com/sqlcipher/sqlcipher
Release: 4.20.0 (SQLite 3.54.1)
License: BSD-3-Clause (see LICENSE); SQLite itself is in the public domain.

The amalgamation is the one Tagwerk builds with: the crate `sqlcipher-src`
420.0.0 (https://crates.io/crates/sqlcipher-src), which generates it from the
signed SQLCipher release. SHA-256 of the crate, as in Tagwerk's Cargo.lock:
fd6b5280ed2593d07b2816ec531821c15c306903bcca224716f1fbcc2bbfedfe

SHA-256 of the files here:

    8cd2347d18886fee4651153fabeeeffb7cec008700987dab1c00261febc4220f  sqlcipher.c
    e36eb6ed4de77e56a633866a8f84ed339785662d0cf79cf099f420b638bf28ec  sqlite3.h

`build.sh` compiles it with Apple's CommonCrypto as the crypto provider and
checks these sums first. To update, replace both files and the license, and
change the release and the sums here.
