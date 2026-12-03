# Standar Penulisan & Dokumentasi Kode — Tiny Bloomhide

## 1. TypeScript (`src/`, `tests/`)
- Selalu gunakan `tsconfig.json` dengan `strict: true` — **dilarang** memakai tipe `any`.
- Setiap `export type`, `export interface`, `export class`, dan `export function` wajib memiliki blok JSDoc (`/** ... */`) yang menjelaskan tujuan, `@param`, `@returns`, dan `@throws` bila relevan.
- Nilai threshold numerik harus menggunakan konstanta `SCREAMING_SNAKE_CASE` (atau berasal dari `BalanceConstants` XML).
- Error async wajib ditangani eksplisit tanpa menelan exception secara diam-diam.

## 2. GDScript (`godot/scripts/`)
- Gunakan static typing eksplisit untuk seluruh parameter, variabel penting, dan return type (`-> void`, `-> Dictionary`, `-> int`, dll.).
- Setiap class memiliki header `##` di bagian atas dan setiap fungsi/method publik maupun helper non-trivial memiliki komentar `##` singkat sebelum `func`.
- Prefiks boolean wajib komunikatif (`is_`, `has_`, `can_`, `should_`).
- Konstanta numerik atau warna tema harus berada di `const SCREAMING_SNAKE_CASE` atau `BotanicalTheme` / `UiNavStyleHelper`, bukan di-hardcode berulang di controller.
- Hindari God Class (`> 350` baris) atau fungsi panjang (`> 45` baris); pecah UI presenter dan logika domain ke helper terpisah.

## 3. Python (`scripts/`)
- Wajib memiliki module docstring, type hints eksplisit (hindari `dict`/`list` polos untuk struktur kompleks), dan `from __future__ import annotations`.
- Setiap fungsi non-trivial memiliki docstring PEP 257.
