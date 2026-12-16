// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Roland Foerther

#ifndef BARFORGE_SQLCIPHER_H
#define BARFORGE_SQLCIPHER_H

// SQLite's API plus `sqlite3_key`, which the header only declares with the codec.
#ifndef SQLITE_HAS_CODEC
#define SQLITE_HAS_CODEC 1
#endif
#include "../vendor/sqlcipher/sqlite3.h"

#endif
