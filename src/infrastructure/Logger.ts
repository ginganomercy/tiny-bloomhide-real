import { randomUUID } from "node:crypto";

export type LogLevel = "info" | "warn" | "error";

export interface LogEntry {
  readonly timestamp: string;
  readonly level: LogLevel;
  readonly service: string;
  readonly traceId: string;
  readonly message: string;
  readonly context: Record<string, string | number | boolean>;
}

/**
 * Structured logger enforcing non-PII contextual logging across all layers.
 */
export class StructuredLogger {
  private readonly service: string;

  /**
   * @param service Logical module name emitting logs.
   */
  public constructor(service: string) {
    this.service = service;
  }

  /**
   * Emit a structured log record to stdout/stderr.
   *
   * @param level Severity level.
   * @param message Human-readable event description.
   * @param context Primitive-only metadata (never pass raw secrets or PII).
   * @param traceId Optional correlation ID; generated if omitted.
   */
  public log(
    level: LogLevel,
    message: string,
    context: Record<string, string | number | boolean> = {},
    traceId: string = randomUUID()
  ): LogEntry {
    const entry: LogEntry = {
      timestamp: new Date().toISOString(),
      level,
      service: this.service,
      traceId,
      message,
      context,
    };

    const serialized = JSON.stringify(entry);
    if (level === "error") {
      console.error(serialized);
    } else if (level === "warn") {
      console.warn(serialized);
    }
    return entry;
  }
}
