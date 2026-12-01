/**
 * State-Driven Terrarium Diorama Animator (/play Glass Enclosure).
 *
 * Couples `TerrariumHabitatWorld` hardscape & walkable splines with `WingspanRigEngine`:
 * - Grounded creatures (`ORC_01`, crawlers, eggs, juveniles) clamp `footAnchorV`
 *   precisely onto `BRANCH_ORCHID_PERCH`, `LOG_BARK_MAIN`, or `MOSS_FLOOR_WIDE`
 *   so insects never float in empty air.
 * - Flyers (`MDW_01`, `MRS_01`) fly Bezier arcs between botanical perches while
 *   projecting realistic shadows down onto the ground contour below.
 */
(function (globalScope) {
  "use strict";

  const RARITY_SHADER_MAP = {
    COMMON: 0,
    UNCOMMON: 1,
    RARE: 2,
    EPIC: 3,
    MYTHIC: 4,
  };

  const STAGE_SCALE_FACTORS = {
    EGG: 0.44,
    JUVENILE: 0.62,
    PUPA: 0.56,
    IMAGO: 1.0,
  };

  function hashString(str) {
    let h = 2166136261;
    for (let i = 0; i < str.length; i++) {
      h ^= str.charCodeAt(i);
      h = Math.imul(h, 16777619);
    }
    return Math.abs(h);
  }

  function cubicBezier(p0, p1, p2, p3, t) {
    const u = 1 - t;
    return (
      u * u * u * p0 +
      3 * u * u * t * p1 +
      3 * u * t * t * p2 +
      t * t * t * p3
    );
  }

  class TerrariumSpriteAnimator {
    constructor(opts) {
      this.bgCanvas = opts.bgCanvas;
      this.bgCtx = this.bgCanvas.getContext("2d");
      this.glCanvas = opts.glCanvas;
      this.fxCanvas = opts.fxCanvas;
      this.fxCtx = this.fxCanvas.getContext("2d");

      this.speciesCatalog = opts.speciesCatalog || [];
      this.rigsById = new Map((opts.visuals?.specimens || []).map((s) => [s.id, s]));
      this.constants = opts.visuals?.constants || {};
      this.manifest = opts.visuals?.spriteManifest || null;
      this.habitatLayout = opts.visuals?.habitatLayout || {
        horizonY: 0.56,
        defaultFootAnchorV: 0.86,
        hardscapeProps: [],
        walkableSplines: {},
        airPerches: [
          { x: 0.19, y: 0.44 },
          { x: 0.52, y: 0.34 },
          { x: 0.85, y: 0.33 },
        ],
      };

      this.world = new globalScope.TerrariumHabitatWorld.TerrariumHabitatWorld(this.habitatLayout);
      this.engine = new globalScope.WingspanRigEngine.WingspanRigEngine(
        this.glCanvas,
        this.constants.MESH_GRID_SUBDIVISIONS || 48
      );

      this.selectedId = opts.selectedId || null;
      this.onSelectCreature = opts.onSelectCreature || (() => {});
      this.creatures = new Map();
      this.ambientParticles = Array.from({ length: 22 }, (_, i) => ({
        x: (i * 0.137) % 1,
        y: (i * 0.293) % 1,
        r: 1.2 + (i % 3) * 0.85,
        speed: 0.015 + (i % 5) * 0.005,
        phase: i * 0.8,
      }));
      this.rafId = null;
      this.destroyed = false;

      this._preloadManifestTextures();
      this._bindCanvasClick();
      this._startLoop();
    }

    _preloadManifestTextures() {
      if (!this.manifest) return;
      const paths = new Set();
      Object.values(this.manifest.sharedStages || {}).forEach((p) => paths.add(p));
      for (const spec of Object.values(this.manifest.speciesSprites || {})) {
        if (spec.hostPlant) paths.add(spec.hostPlant);
        Object.values(spec.stages || {}).forEach((p) => paths.add(p));
        Object.values(spec.imagoPoses || {}).forEach((p) => paths.add(p));
      }
      for (const p of paths) void this.engine.loadTexture(p);
    }

    _bindCanvasClick() {
      this._clickHandler = (ev) => {
        const rect = this.glCanvas.getBoundingClientRect();
        if (rect.width <= 0 || rect.height <= 0) return;
        const nx = (ev.clientX - rect.left) / rect.width;
        const ny = (ev.clientY - rect.top) / rect.height;

        let best = null;
        let bestDist = 0.14;
        for (const cr of this.creatures.values()) {
          const hitY = cr.renderCenterY ?? cr.y;
          const d = Math.hypot(cr.x - nx, hitY - ny);
          if (d < bestDist) {
            bestDist = d;
            best = cr;
          }
        }
        if (best) {
          this.triggerTapReaction(best.instanceId);
          this.selectedId = best.instanceId;
          this.onSelectCreature(best.instanceId);
        }
      };
      this.glCanvas.addEventListener("click", this._clickHandler);
    }

    triggerTapReaction(instanceId) {
      const cr = this.creatures.get(instanceId);
      if (!cr) return;
      const now = performance.now();
      cr.reactUntil = now + (this.constants.DEFAULT_TAP_REACT_MS || 1800);
      cr.reactStart = now;

      if (cr.behavior === "FLYER_GLIDE" && cr.stage === "IMAGO" && cr.state === "PERCHED") {
        cr.stateTimer = 0.01;
      }
    }

    _selectWalkableSpline(speciesId, stage) {
      const splines = this.habitatLayout?.walkableSplines || {};
      if (stage === "PUPA" && splines.BRANCH_ORCHID_PERCH) {
        return { key: "BRANCH_ORCHID_PERCH", spec: splines.BRANCH_ORCHID_PERCH };
      }
      if (speciesId === "ORC_01" && stage === "IMAGO" && splines.BRANCH_ORCHID_PERCH) {
        return { key: "BRANCH_ORCHID_PERCH", spec: splines.BRANCH_ORCHID_PERCH };
      }
      if ((speciesId === "MSH_03" || speciesId === "MDW_02") && stage === "IMAGO" && splines.LOG_BARK_MAIN) {
        return { key: "LOG_BARK_MAIN", spec: splines.LOG_BARK_MAIN };
      }
      if (splines.MOSS_FLOOR_WIDE) {
        return { key: "MOSS_FLOOR_WIDE", spec: splines.MOSS_FLOOR_WIDE };
      }
      return {
        key: "DEFAULT_FLOOR",
        spec: { uMin: 0.1, uMax: 0.9, points: [[0.10, 0.75], [0.85, 0.75]] },
      };
    }

    _getFootAnchorV(speciesId, poseKey, stage) {
      if (stage === "EGG") return 0.78;
      if (stage === "PUPA") return 0.18;
      const table = this.habitatLayout?.footAnchorBySpecies?.[speciesId];
      if (!table) return this.habitatLayout?.defaultFootAnchorV ?? 0.86;
      return table[poseKey] ?? table.default ?? this.habitatLayout?.defaultFootAnchorV ?? 0.86;
    }

    syncInsects(insects, selectedId) {
      this.selectedId = selectedId;
      const activeIds = new Set();
      const airPerches = this.habitatLayout?.airPerches || [{ x: 0.20, y: 0.45 }];

      insects.forEach((ins, idx) => {
        activeIds.add(ins.instanceId);
        const existing = this.creatures.get(ins.instanceId);
        const spManifest = this.manifest?.speciesSprites?.[ins.speciesId] || null;
        const behavior = spManifest?.behavior || "PATROL_CRAWLER";

        if (existing) {
          existing.speciesId = ins.speciesId;
          existing.stage = ins.lifecycleStage;
          existing.rarity = ins.rarity;
          existing.isDormant = Boolean(ins.isDormant);
          existing.sizeFactor = ins.sizeFactor || 1.0;
          existing.behavior = behavior;
          const nextSpline = this._selectWalkableSpline(ins.speciesId, ins.lifecycleStage);
          if (existing.splineKey !== nextSpline.key) {
            existing.splineKey = nextSpline.key;
            existing.splineSpec = nextSpline.spec;
            existing.splineU = Math.max(nextSpline.spec.uMin ?? 0.15, Math.min(nextSpline.spec.uMax ?? 0.85, existing.splineU || 0.45));
          }
          return;
        }

        const seed = hashString(ins.instanceId);
        const perchIdx = idx % airPerches.length;
        const chosenSpline = this._selectWalkableSpline(ins.speciesId, ins.lifecycleStage);
        const uMin = chosenSpline.spec.uMin ?? 0.15;
        const uMax = chosenSpline.spec.uMax ?? 0.85;
        const initU = uMin + ((seed % 100) / 100) * (uMax - uMin);
        const pt = globalScope.TerrariumHabitatWorld.evalPolylineAt(chosenSpline.spec.points, initU);

        const isFlyerAdult = behavior === "FLYER_GLIDE" && ins.lifecycleStage === "IMAGO";
        const initX = isFlyerAdult ? airPerches[perchIdx].x : pt.x;
        const initY = isFlyerAdult ? airPerches[perchIdx].y : pt.y;

        const defaultPoseKey = spManifest?.defaultPose || null;
        const defaultPath = this._resolveSpritePath(ins.speciesId, ins.lifecycleStage, defaultPoseKey);
        this.creatures.set(ins.instanceId, {
          instanceId: ins.instanceId,
          speciesId: ins.speciesId,
          stage: ins.lifecycleStage,
          rarity: ins.rarity,
          isDormant: Boolean(ins.isDormant),
          sizeFactor: ins.sizeFactor || 1.0,
          behavior,
          splineKey: chosenSpline.key,
          splineSpec: chosenSpline.spec,
          splineU: initU,
          x: initX,
          y: initY,
          footX: initX,
          footY: initY,
          renderCenterY: initY,
          slopeRad: pt.slopeRad,
          isGrounded: !isFlyerAdult,
          flipX: (seed % 2) === 0,
          wholeTiltRad: 0,
          state: isFlyerAdult ? "PERCHED" : "PATROL",
          stateTimer: 1.8 + (seed % 25) * 0.12,
          perchIdx,
          dir: (seed % 2) === 0 ? 1 : -1,
          flightArc: null,
          activePoseKey: defaultPoseKey,
          currentTexPath: defaultPath,
          prevTexPath: defaultPath,
          poseMix: 1.0,
          poseBlendStartMs: performance.now(),
          reactUntil: 0,
          reactStart: 0,
          phaseOffset: (seed % 360) * (Math.PI / 180),
        });
      });

      for (const key of this.creatures.keys()) {
        if (!activeIds.has(key)) this.creatures.delete(key);
      }
    }

    _resolveSpritePath(speciesId, stage, poseKey) {
      const spMan = this.manifest?.speciesSprites?.[speciesId];
      if (!spMan) {
        return this.rigsById.get(speciesId)?.imagePath || "";
      }
      if (stage !== "IMAGO") {
        if (spMan.stages?.[stage]) return spMan.stages[stage];
        const defPose = spMan.defaultPose;
        return (defPose && spMan.imagoPoses?.[defPose]) || this.rigsById.get(speciesId)?.imagePath || "";
      }
      if (poseKey && spMan.imagoPoses?.[poseKey]) {
        return spMan.imagoPoses[poseKey];
      }
      const defKey = spMan.defaultPose;
      return (defKey && spMan.imagoPoses?.[defKey]) || this.rigsById.get(speciesId)?.imagePath || "";
    }

    _setCreaturePose(cr, poseKey, nowMs) {
      cr.activePoseKey = poseKey;
      const targetPath = this._resolveSpritePath(cr.speciesId, cr.stage, poseKey);
      if (targetPath && targetPath !== cr.currentTexPath) {
        cr.prevTexPath = cr.currentTexPath || targetPath;
        cr.currentTexPath = targetPath;
        cr.poseMix = 0.0;
        cr.poseBlendStartMs = nowMs;
      }
    }

    _snapToSpline(cr) {
      const sp = cr.splineSpec;
      const pt = globalScope.TerrariumHabitatWorld.evalPolylineAt(sp.points, cr.splineU);
      cr.x = pt.x;
      cr.y = pt.y;
      cr.footX = pt.x;
      cr.footY = pt.y;
      cr.slopeRad = pt.slopeRad;
      cr.isGrounded = true;
    }

    _updateCreature(cr, dtSec, nowMs, tSec) {
      const blendMs = this.constants.POSE_BLEND_MS || 220;
      cr.poseMix = Math.min(1.0, (nowMs - cr.poseBlendStartMs) / blendMs);
      const isReacting = nowMs < cr.reactUntil;
      const airPerches = this.habitatLayout?.airPerches || [{ x: 0.20, y: 0.45 }];

      if (cr.isDormant) {
        this._setCreaturePose(cr, null, nowMs);
        if (cr.behavior !== "FLYER_GLIDE" || cr.stage !== "IMAGO") {
          this._snapToSpline(cr);
        }
        cr.wholeTiltRad = 0;
        return;
      }

      if (cr.stage !== "IMAGO") {
        this._setCreaturePose(cr, null, nowMs);
        if (cr.stage === "JUVENILE") {
          const uMin = cr.splineSpec.uMin ?? 0.15;
          const uMax = cr.splineSpec.uMax ?? 0.85;
          cr.splineU += cr.dir * 0.025 * dtSec;
          if (cr.splineU >= uMax) { cr.splineU = uMax; cr.dir = -1; }
          if (cr.splineU <= uMin) { cr.splineU = uMin; cr.dir = 1; }
          this._snapToSpline(cr);
          cr.flipX = cr.dir > 0;
          cr.wholeTiltRad = cr.slopeRad * 0.35 + Math.sin(tSec * 3.8 + cr.phaseOffset) * 0.03;
        } else {
          this._snapToSpline(cr);
          cr.wholeTiltRad = cr.stage === "PUPA" ? Math.sin(tSec * 1.4 + cr.phaseOffset) * 0.06 : 0;
        }
        return;
      }

      // === Airborne Flyers (MDW_01, MRS_01) ===
      if (cr.behavior === "FLYER_GLIDE") {
        const isFirefly = cr.speciesId === "MRS_01";
        if (isReacting && cr.state === "PERCHED") {
          this._setCreaturePose(cr, isFirefly ? "PERCHED_GLOW" : "WINGS_OPEN", nowMs);
        }

        if (cr.state === "PERCHED") {
          cr.isGrounded = true;
          cr.footX = cr.x;
          cr.footY = globalScope.TerrariumHabitatWorld.evalFloorHeightAtX(this.habitatLayout, cr.x);
          cr.stateTimer -= dtSec;
          cr.wholeTiltRad = Math.sin(tSec * 1.6 + cr.phaseOffset) * 0.035;
          if (!isReacting) {
            const flashOpen = Math.sin(tSec * 0.8 + cr.phaseOffset) > 0.72;
            this._setCreaturePose(
              cr,
              isFirefly ? "PERCHED_GLOW" : (flashOpen ? "WINGS_OPEN" : "IDLE_PERCHED"),
              nowMs
            );
          }
          if (cr.stateTimer <= 0) {
            const nextIdx = (cr.perchIdx + 1 + Math.floor(Math.random() * Math.max(1, airPerches.length - 1))) % airPerches.length;
            const dest = airPerches[nextIdx];
            const midX = (cr.x + dest.x) * 0.5;
            const arcLift = Math.min(cr.y, dest.y) - 0.14 - Math.random() * 0.07;
            cr.flightArc = {
              x0: cr.x, y0: cr.y,
              cx1: cr.x + (midX - cr.x) * 0.45, cy1: Math.max(0.14, arcLift),
              cx2: dest.x + (midX - dest.x) * 0.45, cy2: Math.max(0.14, arcLift),
              x3: dest.x, y3: dest.y,
              duration: 1.7 + Math.random() * 0.7,
              elapsed: 0,
            };
            cr.perchIdx = nextIdx;
            cr.state = "FLYING";
            cr.flipX = dest.x > cr.x;
          }
        } else if (cr.state === "FLYING" && cr.flightArc) {
          cr.isGrounded = false;
          const arc = cr.flightArc;
          arc.elapsed += dtSec;
          const u = Math.min(1.0, arc.elapsed / arc.duration);
          const easeU = u < 0.5 ? 2 * u * u : 1 - Math.pow(-2 * u + 2, 2) / 2;

          const prevX = cr.x;
          const prevY = cr.y;
          cr.x = cubicBezier(arc.x0, arc.cx1, arc.cx2, arc.x3, easeU);
          cr.y = cubicBezier(arc.y0, arc.cy1, arc.cy2, arc.y3, easeU) + Math.sin(u * Math.PI * 6) * 0.014;
          cr.footX = cr.x;
          cr.footY = globalScope.TerrariumHabitatWorld.evalFloorHeightAtX(this.habitatLayout, cr.x);

          const vx = cr.x - prevX;
          const vy = cr.y - prevY;
          cr.wholeTiltRad = Math.atan2(vy, Math.abs(vx) + 0.01) * 0.30;

          if (isFirefly) {
            this._setCreaturePose(cr, "PERCHED_GLOW", nowMs);
          } else {
            const beat = Math.sin(tSec * 14.0 + cr.phaseOffset);
            this._setCreaturePose(cr, beat > 0 ? "FLIGHT_GLIDE" : "WINGS_OPEN", nowMs);
          }

          if (u >= 1.0) {
            cr.state = "PERCHED";
            cr.stateTimer = 2.6 + Math.random() * 3.0;
            cr.wholeTiltRad = 0;
          }
        }
        return;
      }

      // === Foot-Grounded Branch Stalker (ORC_01 Orchid Mantis walking strictly on driftwood_main!) ===
      if (cr.behavior === "AMBUSH_STALKER") {
        this._snapToSpline(cr);
        if (isReacting) {
          this._setCreaturePose(cr, "STRIKE_DISPLAY", nowMs);
          cr.wholeTiltRad = cr.slopeRad * 0.25 + Math.sin((nowMs - cr.reactStart) * 0.015) * 0.05;
          return;
        }

        const uMin = cr.splineSpec.uMin ?? 0.22;
        const uMax = cr.splineSpec.uMax ?? 0.84;
        cr.stateTimer -= dtSec;

        if (cr.state === "PATROL") {
          cr.splineU += cr.dir * 0.045 * dtSec;
          if (cr.splineU >= uMax) {
            cr.splineU = uMax;
            cr.dir = -1;
            cr.state = "PAUSE";
            cr.stateTimer = 2.8 + Math.random() * 2.2;
          } else if (cr.splineU <= uMin) {
            cr.splineU = uMin;
            cr.dir = 1;
            cr.state = "PAUSE";
            cr.stateTimer = 2.8 + Math.random() * 2.2;
          } else if (cr.stateTimer <= 0) {
            cr.state = "PAUSE";
            cr.stateTimer = 2.6 + Math.random() * 2.5;
          }
          this._snapToSpline(cr);
          cr.flipX = cr.dir > 0;
          this._setCreaturePose(cr, "ALERT_GLANCE", nowMs);
          cr.wholeTiltRad = cr.slopeRad * 0.35 + Math.sin(tSec * 3.2 + cr.phaseOffset) * 0.03;
        } else {
          const cycle = (tSec + cr.phaseOffset) % 7.0;
          this._setCreaturePose(cr, cycle > 4.6 ? "ALERT_GLANCE" : "SWAY_REST", nowMs);
          cr.wholeTiltRad = cr.slopeRad * 0.25 + Math.sin(tSec * 1.15 + cr.phaseOffset) * 0.035;
          if (cr.stateTimer <= 0) {
            cr.state = "PATROL";
            cr.stateTimer = 2.2 + Math.random() * 2.0;
            if (Math.random() < 0.4) cr.dir = -cr.dir;
          }
        }
        return;
      }

      // === Foot-Grounded Patrol Crawlers (MSH_03, MDW_02, MSH_01 along logs & broad mossy substrate) ===
      this._snapToSpline(cr);
      if (isReacting) {
        const reactPose =
          cr.speciesId === "MSH_03" ? "HORN_LIFT" :
          cr.speciesId === "MDW_02" ? "SHIELD_TUCK" :
          "CONGLOBATE";
        this._setCreaturePose(cr, reactPose, nowMs);
        cr.wholeTiltRad = cr.slopeRad * 0.4 + Math.sin(tSec * 6.5) * 0.04;
        return;
      }

      const uMin = cr.splineSpec.uMin ?? 0.10;
      const uMax = cr.splineSpec.uMax ?? 0.90;
      cr.stateTimer -= dtSec;

      if (cr.state === "PATROL") {
        const speedU = cr.speciesId === "MSH_01" ? 0.048 : 0.036;
        cr.splineU += cr.dir * speedU * dtSec;
        if (cr.splineU >= uMax) {
          cr.splineU = uMax;
          cr.dir = -1;
          cr.state = "PAUSE";
          cr.stateTimer = 1.6 + Math.random() * 1.6;
        } else if (cr.splineU <= uMin) {
          cr.splineU = uMin;
          cr.dir = 1;
          cr.state = "PAUSE";
          cr.stateTimer = 1.6 + Math.random() * 1.6;
        } else if (cr.stateTimer <= 0) {
          cr.state = "PAUSE";
          cr.stateTimer = 1.6 + Math.random() * 1.8;
        }
        this._snapToSpline(cr);
        cr.flipX = cr.dir > 0;
        const gaitPhase = Math.floor((tSec * 4.2 + cr.phaseOffset) % 2);
        this._setCreaturePose(cr, gaitPhase === 0 ? "CRAWL_A" : "CRAWL_B", nowMs);
        cr.wholeTiltRad = cr.slopeRad * 0.45 + Math.sin(tSec * 8.0 + cr.phaseOffset) * 0.02;
      } else {
        this._setCreaturePose(cr, null, nowMs);
        cr.wholeTiltRad = cr.slopeRad * 0.45;
        if (cr.stateTimer <= 0) {
          cr.state = "PATROL";
          cr.stateTimer = 2.8 + Math.random() * 2.4;
          if (Math.random() < 0.35) cr.dir = -cr.dir;
        }
      }
    }

    _resizeCanvases() {
      const parent = this.glCanvas.parentElement;
      if (!parent) return;
      const rect = parent.getBoundingClientRect();
      if (rect.width <= 0 || rect.height <= 0) return;
      const dpr = Math.min(window.devicePixelRatio || 1, 2);
      const tw = Math.round(rect.width * dpr);
      const th = Math.round(rect.height * dpr);
      if (this.glCanvas.width !== tw || this.glCanvas.height !== th) {
        this.bgCanvas.width = tw;
        this.bgCanvas.height = th;
        this.glCanvas.width = tw;
        this.glCanvas.height = th;
        this.fxCanvas.width = tw;
        this.fxCanvas.height = th;
      }
    }

    _drawFxOverlay(w, h, tSec) {
      const ctx = this.fxCtx;
      ctx.clearRect(0, 0, w, h);

      // Foreground swaying grass silhouettes framing lower corners
      this.world.drawForegroundFraming(ctx, w, h, tSec);

      // Floating sunlight pollen & mist motes
      for (const p of this.ambientParticles) {
        const px = ((p.x + Math.sin(tSec * 0.3 + p.phase) * 0.02) % 1) * w;
        const py = ((1.0 + ((p.y - tSec * p.speed * 0.12) % 1)) % 1) * h;
        ctx.beginPath();
        ctx.arc(px, py, p.r * 1.35, 0, Math.PI * 2);
        ctx.fillStyle = "rgba(254, 243, 199, 0.44)";
        ctx.fill();
      }

      // Grounded contact shadows (feet-locked!) + Altitude-projected flight shadows
      for (const cr of this.creatures.values()) {
        const cx = cr.x * w;
        const cy = (cr.renderCenterY ?? cr.y) * h;
        const stScale = STAGE_SCALE_FACTORS[cr.stage] || 1.0;

        ctx.save();
        if (cr.behavior === "FLYER_GLIDE" && cr.stage === "IMAGO") {
          // Projected shadow cast down onto real floor substrate directly below flyer
          const fx = cr.footX * w;
          const fy = cr.footY * h;
          const altitudeNorm = Math.max(0.05, cr.footY - cr.y);
          const shadowW = Math.max(14, (32 - altitudeNorm * 35) * cr.sizeFactor);
          const shadowAlpha = Math.max(0.06, 0.22 - altitudeNorm * 0.32);
          ctx.fillStyle = `rgba(32, 22, 14, ${shadowAlpha})`;
          ctx.beginPath();
          ctx.ellipse(fx, fy, shadowW, Math.max(4, shadowW * 0.22), 0, 0, Math.PI * 2);
          ctx.fill();
        } else {
          // Strict foot-contact ambient occlusion shadow right at branch/moss touch point!
          const fx = cr.footX * w;
          const fy = cr.footY * h;
          const shadowW = 28 * stScale * cr.sizeFactor;
          ctx.fillStyle = "rgba(28, 19, 12, 0.24)";
          ctx.beginPath();
          ctx.ellipse(fx, fy, shadowW, Math.max(4, shadowW * 0.22), cr.slopeRad * 0.45, 0, Math.PI * 2);
          ctx.fill();
        }

        if (cr.stage === "JUVENILE" || cr.stage === "PUPA") {
          ctx.strokeStyle = "rgba(180, 130, 58, 0.35)";
          ctx.lineWidth = 1.6;
          ctx.beginPath();
          ctx.arc(cx, cy, 30, 0, Math.PI * 2);
          ctx.stroke();
        }

        if (cr.speciesId === "MRS_01" && cr.stage === "IMAGO" && !cr.isDormant) {
          const glowR = 46 + Math.sin(tSec * 4.2 + cr.phaseOffset) * 10;
          const g = ctx.createRadialGradient(cx, cy + 8, 2, cx, cy + 8, glowR);
          g.addColorStop(0, "rgba(253, 224, 71, 0.52)");
          g.addColorStop(1, "rgba(253, 224, 71, 0)");
          ctx.fillStyle = g;
          ctx.beginPath();
          ctx.arc(cx, cy + 8, glowR, 0, Math.PI * 2);
          ctx.fill();
        }

        if (cr.instanceId === this.selectedId) {
          ctx.strokeStyle = "rgba(217, 119, 6, 0.88)";
          ctx.lineWidth = 2.2;
          ctx.setLineDash([6, 4]);
          ctx.beginPath();
          ctx.arc(cx, cy, 46 * stScale, 0, Math.PI * 2);
          ctx.stroke();
        }
        ctx.restore();
      }
    }

    _startLoop() {
      let lastMs = performance.now();
      const frame = (nowMs) => {
        if (this.destroyed) return;
        const dtSec = Math.min(0.05, Math.max(0.001, (nowMs - lastMs) / 1000));
        lastMs = nowMs;
        const tSec = nowMs / 1000;

        this._resizeCanvases();
        const cw = this.glCanvas.width;
        const ch = this.glCanvas.height;

        if (cw > 0 && ch > 0) {
          // 1. Paint layered 2.5D hardscape & terrain beneath WebGL2 specimens
          this.world.drawBackdropAndHardscape(this.bgCtx, cw, ch, tSec);

          this.engine.beginFrame();

          // 2. Draw independent swaying host botanical props pinned on hardscape props
          for (const hp of this.habitatLayout?.hardscapeProps || []) {
            if (!hp.speciesRef) continue;
            const spMan = this.manifest?.speciesSprites?.[hp.speciesRef];
            if (!spMan?.hostPlant) continue;
            const rig = this.rigsById.get(hp.speciesRef);
            const plantBone = [{
              id: "host_sway",
              mode: "SOFT",
              motion: "FOLIAGE_WIND",
              parentId: null,
              pinRoot: true,
              pivotX: 0.5,
              pivotY: 0.90,
              targetX: 0.5,
              targetY: 0.25,
              radius: 0.52,
              ampDeg: 2.2,
              freqHz: 0.42,
              phase: (hp.x || 0.2) * 5.0,
              squash: 0.015,
            }];
            const resolvedHost = globalScope.WingspanRigEngine.solveHierarchicalBones(plantBone, tSec, {});
            this.engine.drawSpriteRig({
              texturePath: spMan.hostPlant,
              centerXPx: (hp.x || 0.2) * cw,
              centerYPx: (hp.y || 0.62) * ch,
              boxWidthPx: 145 * (hp.scale || 1) * (cw / 620),
              boxHeightPx: 145 * (hp.scale || 1) * (cw / 620),
              resolvedBones: resolvedHost,
              ambientTintHex: rig?.backdrop?.ambientTintHex || "#F3EED8",
              tSec,
              opacity: 0.96,
            });
          }

          // 3. Update & draw every animated specimen with foot-grounded alignment!
          const creaturesArr = Array.from(this.creatures.values()).sort((a, b) => a.footY - b.footY);
          for (const cr of creaturesArr) {
            this._updateCreature(cr, dtSec, nowMs, tSec);
            const rig = this.rigsById.get(cr.speciesId);
            const isReacting = nowMs < cr.reactUntil;
            const reactAgeSec = isReacting ? (nowMs - cr.reactStart) / 1000 : -1;
            const activityGain = cr.isDormant
              ? 0.08
              : cr.behavior === "FLYER_GLIDE" && cr.state === "FLYING"
                ? 1.85
                : 1.0;

            const resolvedBones = cr.stage === "IMAGO" && rig
              ? globalScope.WingspanRigEngine.solveHierarchicalBones(rig.bones, tSec + cr.phaseOffset, {
                  reactAgeSec,
                  reactDurSec: (this.constants.DEFAULT_TAP_REACT_MS || 1400) / 1000,
                  reactBoost: this.constants.REACTIVE_BOOST_MULTIPLIER || 2.1,
                  activityGain,
                })
              : [];

            const stageFactor = STAGE_SCALE_FACTORS[cr.stage] || 1.0;
            // Subtle perspective scale for ground dwellers (closer foreground slightly larger)
            const depthScale = cr.isGrounded && cr.behavior !== "FLYER_GLIDE" ? (0.90 + Math.max(0, cr.footY - 0.5) * 0.45) : 1.0;
            const spritePx = 114 * stageFactor * cr.sizeFactor * depthScale * (cw / 620);

            let drawCenterYPx = cr.y * ch;
            if (cr.behavior !== "FLYER_GLIDE" || cr.stage !== "IMAGO") {
              const anchorV = this._getFootAnchorV(cr.speciesId, cr.activePoseKey, cr.stage);
              drawCenterYPx = cr.footY * ch - spritePx * (anchorV - 0.5);
            }
            cr.renderCenterY = drawCenterYPx / ch;

            const lanternPulse =
              cr.speciesId === "MRS_01" && cr.stage === "IMAGO" && !cr.isDormant
                ? (cr.state === "FLYING" ? 0.95 : 0.45 + 0.45 * Math.sin(tSec * 3.2))
                : 0.0;

            this.engine.drawSpriteRig({
              texturePath: cr.currentTexPath,
              prevTexturePath: cr.prevTexPath,
              poseMix: cr.poseMix,
              centerXPx: cr.x * cw,
              centerYPx: drawCenterYPx,
              boxWidthPx: spritePx,
              boxHeightPx: spritePx,
              flipX: cr.flipX,
              wholeTiltRad: cr.wholeTiltRad,
              resolvedBones,
              rarityMode: RARITY_SHADER_MAP[cr.rarity] ?? 0,
              lightAngle: 0.38,
              tSec,
              ambientTintHex: rig?.backdrop?.ambientTintHex || "#FAF4E4",
              glowPulse: lanternPulse,
              dormantMix: cr.isDormant ? 0.82 : 0.0,
            });
          }

          this._drawFxOverlay(cw, ch, tSec);
        }
        this.rafId = requestAnimationFrame(frame);
      };
      this.rafId = requestAnimationFrame(frame);
    }

    destroy() {
      this.destroyed = true;
      if (this.rafId !== null) cancelAnimationFrame(this.rafId);
      if (this._clickHandler) this.glCanvas.removeEventListener("click", this._clickHandler);
    }
  }

  globalScope.TerrariumSpriteAnimator = TerrariumSpriteAnimator;
})(window);
