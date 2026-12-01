import { copyFileSync, existsSync, mkdirSync, readFileSync, renameSync, writeFileSync } from "node:fs";
import { dirname } from "node:path";
import { GameSaveState } from "../domain/models/GameModels";
import { StructuredLogger } from "./Logger";

export const CURRENT_SAVE_SCHEMA_VERSION = 1;

/**
 * Atomic file-based save store with backup fallback and strict schema version checking.
 */
export class AtomicSaveStore {
  private readonly saveFilePath: string;
  private readonly logger: StructuredLogger;

  /**
   * @param saveFilePath Target JSON path for player save state.
   * @param logger Structured logger instance.
   */
  public constructor(saveFilePath: string, logger: StructuredLogger = new StructuredLogger("AtomicSaveStore")) {
    this.saveFilePath = saveFilePath;
    this.logger = logger;
  }

  /**
   * Persist save state atomically via temporary file write + backup rotation + atomic rename.
   *
   * @throws Error When filesystem write or rename fails.
   */
  public writeSave(state: GameSaveState): void {
    const dir = dirname(this.saveFilePath);
    const tempPath = `${this.saveFilePath}.tmp`;
    const backupPath = `${this.saveFilePath}.bak`;

    try {
      mkdirSync(dir, { recursive: true });
      const payload = JSON.stringify({ ...state, schemaVersion: CURRENT_SAVE_SCHEMA_VERSION }, null, 2);
      writeFileSync(tempPath, payload, "utf-8");

      if (existsSync(this.saveFilePath)) {
        copyFileSync(this.saveFilePath, backupPath);
      }

      renameSync(tempPath, this.saveFilePath);
      this.logger.log("info", "Save persisted atomically", {
        schemaVersion: CURRENT_SAVE_SCHEMA_VERSION,
        insectCount: state.insects.length,
      });
    } catch (error: unknown) {
      const reason = error instanceof Error ? error.message : String(error);
      this.logger.log("error", "Atomic save failed", { reason });
      throw error;
    }
  }

  /**
   * Load save state from primary path, falling back to backup if primary is corrupted.
   *
   * @returns Parsed GameSaveState or null if no save exists yet.
   * @throws Error When both primary and backup files are corrupted or incompatible.
   */
  public readSave(): GameSaveState | null {
    const backupPath = `${this.saveFilePath}.bak`;
    if (!existsSync(this.saveFilePath) && !existsSync(backupPath)) {
      return null;
    }

    try {
      return this.parseAndValidate(this.saveFilePath);
    } catch (primaryErr: unknown) {
      const primaryReason = primaryErr instanceof Error ? primaryErr.message : String(primaryErr);
      this.logger.log("warn", "Primary save unreadable, attempting backup restore", { primaryReason });

      if (!existsSync(backupPath)) {
        throw primaryErr;
      }

      const restored = this.parseAndValidate(backupPath);
      this.logger.log("info", "Save recovered from backup", { schemaVersion: restored.schemaVersion });
      return restored;
    }
  }

  private parseAndValidate(filePath: string): GameSaveState {
    const raw = readFileSync(filePath, "utf-8");
    const parsed = JSON.parse(raw) as Partial<GameSaveState>;
    if (typeof parsed.schemaVersion !== "number" || parsed.schemaVersion > CURRENT_SAVE_SCHEMA_VERSION) {
      throw new Error(`Unsupported save schemaVersion: ${String(parsed.schemaVersion)}`);
    }
    if (!Array.isArray(parsed.insects) || typeof parsed.coins !== "number") {
      throw new Error("Corrupted save structure: missing insects or coins");
    }
    return parsed as GameSaveState;
  }
}
