import { StructuredLogger } from "./Logger";

export interface AdRewardResult {
  readonly granted: boolean;
  readonly remainingToday: number;
  readonly reason: string | null;
}

/**
 * Port interface isolating rewarded ad monetization from application logic.
 */
export interface IAdRewardPort {
  requestWarmthLampBoost(adsWatchedToday: number, dailyCap: number): AdRewardResult;
}

/**
 * Sandbox implementation for local testing and playable Vertical Slice prototypes.
 */
export class SandboxAdRewardAdapter implements IAdRewardPort {
  private readonly logger: StructuredLogger;

  /**
   * @param logger Structured logger instance.
   */
  public constructor(logger: StructuredLogger = new StructuredLogger("SandboxAdRewardAdapter")) {
    this.logger = logger;
  }

  /**
   * Grant a 50% metamorphosis timer reduction if under the daily opt-in ad cap.
   *
   * @param adsWatchedToday Number of rewarded ads already claimed today.
   * @param dailyCap Configured AD_SKIP_DAILY_CAP constant.
   * @returns AdRewardResult indicating grant status and remaining daily quota.
   */
  public requestWarmthLampBoost(adsWatchedToday: number, dailyCap: number): AdRewardResult {
    if (adsWatchedToday >= dailyCap) {
      this.logger.log("warn", "Daily rewarded ad cap reached", { adsWatchedToday, dailyCap });
      return {
        granted: false,
        remainingToday: 0,
        reason: `Batas harian Warmth Lamp (${dailyCap}x/hari) telah tercapai.`,
      };
    }

    const nextCount = adsWatchedToday + 1;
    this.logger.log("info", "Sandbox rewarded ad granted", { nextCount, dailyCap });
    return {
      granted: true,
      remainingToday: Math.max(0, dailyCap - nextCount),
      reason: null,
    };
  }
}
