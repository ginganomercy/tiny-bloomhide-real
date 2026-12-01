/**
 * Botanical 2.5D Terrarium Diorama World Renderer & Walkable Surface Solver.
 *
 * Draws layered painterly glass enclosure scenery (distant fern mist, terraced mossy
 * soil hills, limestone ledge, shallow marsh dew pool, diagonal perched driftwood branch
 * with moss & miniature buds, and foreground grass framing) directly from
 * `data/terrarium_habitat.json`, while exporting exact spline interpolation helpers so
 * non-flying insects (`ORC_01`, `MSH_03`, `MDW_02`, `MSH_01`) keep their feet physically
 * grounded on every frame and airborne insects project real shadows below.
 */
(function (globalScope) {
  "use strict";

  const INK_SEPIA = "#2B2118";
  const DEFAULT_HORIZON_Y = 0.56;

  function evalPolylineAt(points, u) {
    if (!points || points.length === 0) return { x: 0.5, y: 0.78, slopeRad: 0 };
    if (points.length === 1) return { x: points[0][0], y: points[0][1], slopeRad: 0 };
    const clampedU = Math.max(0, Math.min(1, u));
    const maxSeg = points.length - 1;
    const scaled = clampedU * maxSeg;
    const idx = Math.min(maxSeg - 1, Math.floor(scaled));
    const frac = scaled - idx;
    const a = points[idx];
    const b = points[idx + 1];
    const dx = b[0] - a[0];
    const dy = b[1] - a[1];
    return {
      x: a[0] + dx * frac,
      y: a[1] + dy * frac,
      slopeRad: Math.atan2(dy, Math.abs(dx) > 0.001 ? dx : 0.001),
    };
  }

  /**
   * Sample ground/floor height at normalized x across main terraced moss substrate.
   */
  function evalFloorHeightAtX(habitatLayout, normX) {
    const pts = habitatLayout?.walkableSplines?.MOSS_FLOOR_WIDE?.points || [
      [0.10, 0.73],
      [0.24, 0.70],
      [0.40, 0.76],
      [0.62, 0.78],
      [0.84, 0.74],
    ];
    const cx = Math.max(0, Math.min(1, normX));
    for (let i = 0; i < pts.length - 1; i++) {
      const a = pts[i];
      const b = pts[i + 1];
      if (cx <= b[0] || i === pts.length - 2) {
        const span = Math.max(0.0001, b[0] - a[0]);
        const frac = Math.max(0, Math.min(1, (cx - a[0]) / span));
        return a[1] + (b[1] - a[1]) * frac;
      }
    }
    return 0.76;
  }

  class TerrariumHabitatWorld {
    constructor(habitatLayout) {
      this.layout = habitatLayout || {};
      this.horizonY = this.layout.horizonY || DEFAULT_HORIZON_Y;
    }

    drawBackdropAndHardscape(ctx, w, h, tSec) {
      ctx.clearRect(0, 0, w, h);

      // 1. Warm conservatory glass atmosphere sky & sunlit botanical depth haze
      const skyGrad = ctx.createLinearGradient(0, 0, 0, h * (this.horizonY + 0.10));
      skyGrad.addColorStop(0, "#FBF7E9");
      skyGrad.addColorStop(0.55, "#EDF1DF");
      skyGrad.addColorStop(1, "#D4E0C5");
      ctx.fillStyle = skyGrad;
      ctx.fillRect(0, 0, w, h);

      // Soft sunbeams angled through conservatory glass
      ctx.save();
      ctx.fillStyle = "rgba(255, 252, 232, 0.42)";
      const rayShift = Math.sin(tSec * 0.25) * w * 0.015;
      for (let i = 0; i < 3; i++) {
        const rx = w * (0.14 + i * 0.28) + rayShift;
        ctx.beginPath();
        ctx.moveTo(rx, 0);
        ctx.lineTo(rx + w * 0.11, 0);
        ctx.lineTo(rx - w * 0.14, h * 0.75);
        ctx.lineTo(rx - w * 0.25, h * 0.75);
        ctx.closePath();
        ctx.fill();
      }
      ctx.restore();

      // Distant misty conservatory fern silhouettes behind moss ridge
      ctx.save();
      ctx.strokeStyle = "rgba(116, 138, 96, 0.24)";
      ctx.lineWidth = Math.max(2, w * 0.004);
      ctx.lineCap = "round";
      for (let f = 0; f < 10; f++) {
        const fx = w * (0.06 + f * 0.10);
        const sway = Math.sin(tSec * 0.7 + f) * 5;
        ctx.beginPath();
        ctx.moveTo(fx, h * (this.horizonY + 0.04));
        ctx.quadraticCurveTo(
          fx + sway * 0.5,
          h * (this.horizonY - 0.10),
          fx + sway,
          h * (this.horizonY - 0.18 - (f % 3) * 0.03)
        );
        ctx.stroke();
      }
      ctx.restore();

      // 2. Broad 2.5D Terraced Mossy Substrate Hillocks (horizonY ~ 0.56 down to glass base)
      ctx.save();
      const backMoss = ctx.createLinearGradient(0, h * 0.54, 0, h * 0.78);
      backMoss.addColorStop(0, "#97B079");
      backMoss.addColorStop(1, "#6C8852");
      ctx.fillStyle = backMoss;
      ctx.beginPath();
      ctx.moveTo(0, h * 0.62);
      ctx.quadraticCurveTo(w * 0.24, h * 0.54, w * 0.52, h * 0.60);
      ctx.quadraticCurveTo(w * 0.78, h * 0.64, w, h * 0.56);
      ctx.lineTo(w, h);
      ctx.lineTo(0, h);
      ctx.closePath();
      ctx.fill();

      // Deep layered midground soil & cushion moss floor
      const floorGrad = ctx.createLinearGradient(0, h * 0.66, 0, h);
      floorGrad.addColorStop(0, "#759753");
      floorGrad.addColorStop(0.32, "#54733B");
      floorGrad.addColorStop(0.62, "#5E432C");
      floorGrad.addColorStop(1, "#3A281A");
      ctx.fillStyle = floorGrad;
      ctx.beginPath();
      ctx.moveTo(0, h * 0.72);
      ctx.bezierCurveTo(w * 0.22, h * 0.66, w * 0.38, h * 0.77, w * 0.62, h * 0.76);
      ctx.bezierCurveTo(w * 0.78, h * 0.75, w * 0.90, h * 0.70, w, h * 0.73);
      ctx.lineTo(w, h);
      ctx.lineTo(0, h);
      ctx.closePath();
      ctx.fill();

      // Crisp botanical ink soil-crest line
      ctx.strokeStyle = "rgba(43, 33, 24, 0.35)";
      ctx.lineWidth = 1.6;
      ctx.beginPath();
      ctx.moveTo(0, h * 0.72);
      ctx.bezierCurveTo(w * 0.22, h * 0.66, w * 0.38, h * 0.77, w * 0.62, h * 0.76);
      ctx.bezierCurveTo(w * 0.78, h * 0.75, w * 0.90, h * 0.70, w, h * 0.73);
      ctx.stroke();
      ctx.restore();

      // 3. Limestone mossy terrace rock on left (anchor bed for Lantana & crawlers)
      this._drawLimestoneRock(ctx, w * 0.19, h * 0.73, w * 0.16, h * 0.065);

      // 4. Shallow Dew & Lotus Reflection Pool (Lantern Marsh niche)
      this._drawDewPool(ctx, w * 0.54, h * 0.81, w * 0.16, h * 0.04, tSec);

      // 5. Hero Diagonal Driftwood Branch & Orchid Twig Spray (Right-Center Perch for ORC_01!)
      this._drawDriftwoodBranch(ctx, w, h, tSec);
    }

    _drawLimestoneRock(ctx, cx, cy, rx, ry) {
      ctx.save();
      const grad = ctx.createRadialGradient(cx - rx * 0.25, cy - ry * 0.4, ry * 0.2, cx, cy, rx * 1.1);
      grad.addColorStop(0, "#D6D1C2");
      grad.addColorStop(0.65, "#A6A08E");
      grad.addColorStop(1, "#746E5D");
      ctx.fillStyle = grad;
      ctx.strokeStyle = INK_SEPIA;
      ctx.lineWidth = 1.4;
      ctx.beginPath();
      ctx.moveTo(cx - rx, cy + ry * 0.5);
      ctx.quadraticCurveTo(cx - rx * 0.75, cy - ry, cx - rx * 0.15, cy - ry * 0.92);
      ctx.quadraticCurveTo(cx + rx * 0.55, cy - ry * 0.85, cx + rx, cy + ry * 0.45);
      ctx.quadraticCurveTo(cx, cy + ry * 0.85, cx - rx, cy + ry * 0.5);
      ctx.closePath();
      ctx.fill();
      ctx.stroke();

      // Cushioned green moss cap draping the stone
      ctx.fillStyle = "#6F944C";
      ctx.beginPath();
      ctx.ellipse(cx - rx * 0.1, cy - ry * 0.62, rx * 0.62, ry * 0.34, -0.06, 0, Math.PI * 2);
      ctx.fill();
      ctx.restore();
    }

    _drawDewPool(ctx, cx, cy, rx, ry, tSec) {
      ctx.save();
      // Damp moss rim shadow
      ctx.fillStyle = "rgba(43, 33, 24, 0.28)";
      ctx.beginPath();
      ctx.ellipse(cx, cy + 2, rx * 1.07, ry * 1.15, 0, 0, Math.PI * 2);
      ctx.fill();

      const water = ctx.createLinearGradient(cx - rx, cy - ry, cx + rx, cy + ry);
      water.addColorStop(0, "#6E9893");
      water.addColorStop(0.5, "#8BB7AD");
      water.addColorStop(1, "#527975");
      ctx.fillStyle = water;
      ctx.beginPath();
      ctx.ellipse(cx, cy, rx, ry, 0, 0, Math.PI * 2);
      ctx.fill();

      // Gentle watercolor shimmer ripples
      ctx.strokeStyle = "rgba(250, 244, 228, 0.45)";
      ctx.lineWidth = 1.2;
      const rShift = Math.sin(tSec * 1.1) * rx * 0.08;
      ctx.beginPath();
      ctx.moveTo(cx - rx * 0.45 + rShift, cy - ry * 0.2);
      ctx.lineTo(cx + rx * 0.25 + rShift, cy - ry * 0.2);
      ctx.moveTo(cx - rx * 0.15 - rShift, cy + ry * 0.28);
      ctx.lineTo(cx + rx * 0.50 - rShift, cy + ry * 0.28);
      ctx.stroke();
      ctx.restore();
    }

    _drawDriftwoodBranch(ctx, w, h, tSec) {
      const branchPts = this.layout?.walkableSplines?.BRANCH_ORCHID_PERCH?.points || [
        [0.43, 0.79],
        [0.55, 0.68],
        [0.67, 0.57],
        [0.79, 0.46],
        [0.90, 0.36],
      ];
      const thickness = Math.max(12, w * 0.024);

      ctx.save();
      // Contact shadow beneath log base on mossy floor
      ctx.fillStyle = "rgba(43, 33, 24, 0.24)";
      ctx.beginPath();
      ctx.ellipse(w * 0.44, h * 0.80, w * 0.08, h * 0.025, 0, 0, Math.PI * 2);
      ctx.fill();

      // Secondary lower fork off the log
      ctx.strokeStyle = "#5D422A";
      ctx.lineCap = "round";
      ctx.lineWidth = thickness * 0.65;
      ctx.beginPath();
      ctx.moveTo(w * 0.64, h * 0.59);
      ctx.quadraticCurveTo(w * 0.76, h * 0.62, w * 0.87, h * 0.58);
      ctx.stroke();

      // Main diagonal driftwood trunk (botanical sepia outline + warm wood gradient + highlight ridge)
      const grad = ctx.createLinearGradient(w * 0.42, h * 0.80, w * 0.90, h * 0.36);
      grad.addColorStop(0, "#5E432B");
      grad.addColorStop(0.5, "#7C5A3B");
      grad.addColorStop(1, "#6A4E33");

      // Outer sepia ink stroke
      ctx.strokeStyle = INK_SEPIA;
      ctx.lineWidth = thickness + 3.0;
      ctx.beginPath();
      ctx.moveTo(branchPts[0][0] * w, branchPts[0][1] * h);
      for (let i = 1; i < branchPts.length; i++) {
        ctx.lineTo(branchPts[i][0] * w, branchPts[i][1] * h);
      }
      ctx.stroke();

      // Main bark body fill stroke
      ctx.strokeStyle = grad;
      ctx.lineWidth = thickness;
      ctx.stroke();

      // Warm sunlit top highlight along wood ridge so top edge reads clearly as a walkable perch
      ctx.strokeStyle = "rgba(232, 210, 172, 0.48)";
      ctx.lineWidth = thickness * 0.24;
      ctx.beginPath();
      ctx.moveTo(branchPts[0][0] * w, branchPts[0][1] * h - thickness * 0.26);
      for (let i = 1; i < branchPts.length; i++) {
        ctx.lineTo(branchPts[i][0] * w, branchPts[i][1] * h - thickness * 0.26);
      }
      ctx.stroke();

      // Lichen & moss tufts hugging underside of branch
      ctx.fillStyle = "#6F944C";
      for (const tu of [0.22, 0.52, 0.76]) {
        const pt = evalPolylineAt(branchPts, tu);
        ctx.beginPath();
        ctx.ellipse(pt.x * w, pt.y * h + thickness * 0.32, thickness * 0.65, thickness * 0.26, pt.slopeRad, 0, Math.PI * 2);
        ctx.fill();
      }

      // Soft pink orchid-like buds & young leaves at top-right twig tip
      const tipX = branchPts[branchPts.length - 1][0] * w;
      const tipY = branchPts[branchPts.length - 1][1] * h;
      const sway = Math.sin(tSec * 1.3) * 3.5;
      const leafOffsets = [
        { dx: -14, dy: -6, rot: -0.7, rx: 14, ry: 5, col: "#7CA155" },
        { dx: 12, dy: -10, rot: 0.45, rx: 15, ry: 5.5, col: "#6F944C" },
      ];
      for (const lf of leafOffsets) {
        ctx.save();
        ctx.translate(tipX + lf.dx + sway * 0.4, tipY + lf.dy);
        ctx.rotate(lf.rot);
        ctx.fillStyle = lf.col;
        ctx.strokeStyle = INK_SEPIA;
        ctx.lineWidth = 1.0;
        ctx.beginPath();
        ctx.ellipse(0, 0, lf.rx, lf.ry, 0, 0, Math.PI * 2);
        ctx.fill();
        ctx.stroke();
        ctx.restore();
      }
      // Subtle orchid pink buds at branch apex
      for (const bud of [
        { dx: 4, dy: -15, r: 5.2, col: "#F9A8D4" },
        { dx: 14, dy: -18, r: 4.0, col: "#FBCFE8" },
      ]) {
        ctx.fillStyle = bud.col;
        ctx.strokeStyle = INK_SEPIA;
        ctx.lineWidth = 1.0;
        ctx.beginPath();
        ctx.arc(tipX + bud.dx + sway, tipY + bud.dy, bud.r, 0, Math.PI * 2);
        ctx.fill();
        ctx.stroke();
      }

      ctx.restore();
    }

    drawForegroundFraming(ctx, w, h, tSec) {
      // Soft foreground botanical grass silhouettes along glass bottom corners (depth layering)
      ctx.save();
      ctx.strokeStyle = "rgba(48, 72, 34, 0.48)";
      ctx.lineWidth = 2.4;
      ctx.lineCap = "round";
      const clusters = [0.03, 0.055, 0.08, 0.91, 0.94, 0.965];
      clusters.forEach((bx, idx) => {
        const sway = Math.sin(tSec * 1.4 + idx * 0.9) * 5;
        ctx.beginPath();
        ctx.moveTo(bx * w, h * 0.98);
        ctx.quadraticCurveTo(bx * w + sway * 0.5, h * 0.89, bx * w + sway, h * (0.83 + (idx % 2) * 0.03));
        ctx.stroke();
      });
      ctx.restore();
    }
  }

  globalScope.TerrariumHabitatWorld = {
    evalPolylineAt,
    evalFloorHeightAtX,
    TerrariumHabitatWorld,
  };
})(window);
