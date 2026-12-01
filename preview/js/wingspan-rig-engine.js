/**
 * Wingspan Hybrid Hierarchical Rig Engine (WebGL2).
 *
 * Shared GPU renderer powering both Studio (/) and Mobile Landscape Play (/play):
 * - Forward-kinematics bone hierarchy (up to MAX_RIG_BONES = 6 with parentId).
 * - Root anchor pinning (pinRoot) to prevent rubbery jelly sliding at feet/branches.
 * - Biomechanical motion curves (asymmetrical wing-stroke, burst antenna twitch,
 *   damped spring predator lunge, step-cycle gait, wind gusts, lantern glow).
 * - Seamless GPU dual-texture cross-fade (uTexA <-> uTexB) between multi-pose sprites.
 * - Independent foliage/host-plant draw helper + full rarity/lighting shader suite.
 */
(function (globalScope) {
  "use strict";

  const MAX_RIG_BONES = 6;
  const DEFAULT_MESH_SUBDIVISIONS = 48;
  const DEFAULT_POSE_BLEND_MS = 220;
  const DEFAULT_TAP_REACT_MS = 1400;
  const DEFAULT_REACTIVE_BOOST = 2.1;

  const VERT_SRC = `#version 300 es
    in vec2 aPos;
    in vec2 aUv;
    out vec2 vUv;

    uniform vec2 uCenterNdc;
    uniform vec2 uSizeNdc;
    uniform float uFlipX;
    uniform float uWholeTiltRad;
    uniform vec2 uPivot[${MAX_RIG_BONES}];
    uniform vec2 uTarget[${MAX_RIG_BONES}];
    uniform vec4 uParams[${MAX_RIG_BONES}]; // x=radius, y=angleRad, z=squash, w=activeFlag
    uniform float uRigid[${MAX_RIG_BONES}];
    uniform float uPinRoot[${MAX_RIG_BONES}];

    vec2 rotateAround(vec2 p, vec2 c, float a) {
      float s = sin(a);
      float cs = cos(a);
      vec2 d = p - c;
      return c + vec2(d.x * cs - d.y * s, d.x * s + d.y * cs);
    }

    void main() {
      vec2 uv = aUv;
      vec2 totalDelta = vec2(0.0);
      float anchorDamp = 1.0;

      for (int i = 0; i < ${MAX_RIG_BONES}; i++) {
        if (uParams[i].w < 0.5) continue;
        vec2 piv = uPivot[i];
        vec2 tgt = uTarget[i];
        vec2 seg = tgt - piv;
        float segLenSq = max(dot(seg, seg), 0.0001);
        float t = clamp(dot(uv - piv, seg) / segLenSq, 0.0, 1.0);
        vec2 closest = piv + seg * t;
        float dAxis = length(uv - closest);

        if (uPinRoot[i] > 0.5) {
          float distToRoot = length(uv - piv);
          float pinFalloff = smoothstep(0.03, max(0.14, uParams[i].x * 0.45), distToRoot);
          anchorDamp = min(anchorDamp, mix(0.18, 1.0, pinFalloff));
        }

        float w = 0.0;
        if (uRigid[i] > 0.5) {
          w = smoothstep(uParams[i].x, uParams[i].x * 0.46, dAxis);
        } else {
          float wSocket = smoothstep(0.0, 0.24, t);
          float wRadius = smoothstep(uParams[i].x, 0.0, dAxis);
          w = wSocket * wRadius;
        }

        if (w > 0.0001) {
          vec2 rotated = rotateAround(uv, piv, uParams[i].y * w);
          if (uRigid[i] < 0.5 && abs(uParams[i].z) > 0.0001) {
            vec2 dir = normalize(seg);
            vec2 perp = vec2(-dir.y, dir.x);
            vec2 rel = rotated - piv;
            float along = dot(rel, dir);
            float across = dot(rel, perp) * clamp(1.0 - uParams[i].z * w, 0.45, 1.25);
            rotated = piv + dir * along + perp * across;
          }
          totalDelta += (rotated - uv);
        }
      }

      vec2 finalUv = uv + totalDelta * anchorDamp;
      vUv = aUv;

      vec2 localCentered = (finalUv - 0.5) * 2.0;
      localCentered.x *= uFlipX;
      localCentered.y = -localCentered.y;

      if (abs(uWholeTiltRad) > 0.0001) {
        float ts = sin(uWholeTiltRad);
        float tc = cos(uWholeTiltRad);
        localCentered = vec2(
          localCentered.x * tc - localCentered.y * ts,
          localCentered.x * ts + localCentered.y * tc
        );
      }

      vec2 ndc = uCenterNdc + localCentered * uSizeNdc;
      gl_Position = vec4(ndc, 0.0, 1.0);
    }
  `;

  const FRAG_SRC = `#version 300 es
    precision highp float;
    in vec2 vUv;
    out vec4 outColor;

    uniform sampler2D uTexA;
    uniform sampler2D uTexB;
    uniform float uPoseMix;
    uniform int uRarityMode;
    uniform float uLightAngle;
    uniform float uTime;
    uniform vec3 uAmbientTint;
    uniform float uGlowPulse;
    uniform float uOpacity;
    uniform float uDormantMix;

    void main() {
      vec4 texA = texture(uTexA, vUv);
      vec4 texB = texture(uTexB, vUv);
      vec4 tex = mix(texA, texB, clamp(uPoseMix, 0.0, 1.0));
      float alpha = tex.a * uOpacity;
      if (alpha < 0.02) discard;

      vec3 col = tex.rgb;
      float luma = dot(col, vec3(0.299, 0.587, 0.114));
      bool isFoliageGreen = (col.g > col.r + 0.032) && (col.g > col.b + 0.015);

      if (uRarityMode == 1) {
        col = pow(col, vec3(1.06));
      } else if (uRarityMode == 2 && !isFoliageGreen) {
        col = vec3(
          clamp(col.r * 1.13 + 0.04, 0.0, 1.0),
          col.g * 0.78,
          clamp(col.b * 1.18 + 0.06, 0.0, 1.0)
        );
      } else if (uRarityMode == 3 && !isFoliageGreen) {
        vec3 pearl = mix(vec3(0.26, 0.23, 0.22), vec3(0.98, 0.96, 0.93), smoothstep(0.18, 0.85, luma));
        col = mix(col, pearl, 0.82);
      } else if (uRarityMode == 4 && !isFoliageGreen) {
        float wave = 0.5 + 0.5 * sin(vUv.x * 13.0 + vUv.y * 9.0 - uLightAngle * 6.283 + uTime * 1.4);
        vec3 prism = mix(vec3(0.15, 0.78, 0.95), vec3(0.92, 0.35, 0.85), wave);
        float specMask = smoothstep(0.25, 0.85, 1.0 - luma) * 0.45;
        col = mix(col, prism * 1.15, specMask);
        col += vec3(0.12, 0.10, 0.04) * pow(wave, 3.0);
      }

      if (uGlowPulse > 0.01) {
        // Warm golden lantern pulse highlights yellow/amber abdomen pigments
        float warmGold = smoothstep(0.15, 0.45, col.r - col.b) * smoothstep(0.42, 0.92, luma);
        col += vec3(0.32, 0.24, 0.04) * warmGold * uGlowPulse;
      }

      if (uDormantMix > 0.01) {
        vec3 desat = vec3(luma);
        col = mix(col, desat * 0.86, uDormantMix);
      }

      float lightDirDot = clamp((1.0 - vUv.y) * 0.65 + (vUv.x - 0.5) * (uLightAngle - 0.5) * 1.1, 0.0, 1.0);
      col = mix(col, col * uAmbientTint * 1.06, 0.18);
      col += uAmbientTint * lightDirDot * 0.055;

      outColor = vec4(clamp(col, 0.0, 1.0), alpha);
    }
  `;

  function hexToRgbNorm(hex) {
    const clean = String(hex || "#FAF4E4").replace("#", "");
    const num = parseInt(clean, 16);
    if (Number.isNaN(num)) return [0.98, 0.95, 0.89];
    return [((num >> 16) & 255) / 255, ((num >> 8) & 255) / 255, (num & 255) / 255];
  }

  function rotatePoint2D(px, py, cx, cy, angleRad) {
    const s = Math.sin(angleRad);
    const c = Math.cos(angleRad);
    const dx = px - cx;
    const dy = py - cy;
    return [cx + dx * c - dy * s, cy + dx * s + dy * c];
  }

  /**
   * Compute expressive biomechanical waveform for a single rig bone.
   */
  function evalBiomechanicalWave(motion, tSec, bone, reactAgeSec, activityGain) {
    const w = tSec * bone.freqHz * Math.PI * 2.0 + bone.phase;
    const gain = Math.max(0.15, activityGain);

    if (motion === "WING_FLAP") {
      // Asymmetrical swift downstroke + lingering elastic glide recovery
      const raw = Math.sin(w) + 0.34 * Math.sin(2.0 * w - 0.45);
      const val = raw / 1.28;
      return { val: val * gain, squashNorm: 0.5 + 0.5 * val };
    }

    if (motion === "ANTENNA_TWITCH") {
      // Burst-and-pause chemoreceptor flick (two rapid flicks every ~2.2s)
      const cycle = (tSec * Math.max(0.45, bone.freqHz * 0.45) + bone.phase) % 1.0;
      const burst = cycle < 0.35 ? Math.sin((cycle / 0.35) * Math.PI * 4.0) * Math.exp(-cycle * 3.5) : Math.sin(w * 0.35) * 0.14;
      return { val: burst * gain, squashNorm: 0.0 };
    }

    if (motion === "PREDATOR_LUNGE") {
      // Damped spring overshoot if reactive tap recently triggered, else subtle stalk poise
      let spring = 0.0;
      if (reactAgeSec >= 0 && reactAgeSec < 1.2) {
        spring = -1.65 * Math.exp(-reactAgeSec * 4.2) * Math.cos(reactAgeSec * 14.0);
      }
      const idle = Math.sin(w) * 0.45 + Math.pow(Math.max(0, Math.sin(w * 0.5)), 3.0) * 0.6;
      return { val: (idle + spring) * gain, squashNorm: 0.5 + 0.5 * idle };
    }

    if (motion === "STEP_CYCLE") {
      // Brisk locomotive cadence
      const cadence = Math.sin(w) * 0.85 + Math.sin(w * 2.0) * 0.22;
      return { val: cadence * gain, squashNorm: 0.5 + 0.5 * Math.abs(Math.sin(w)) };
    }

    if (motion === "LANTERN_PULSE") {
      const pulse = 0.5 + 0.5 * Math.sin(w);
      return { val: Math.sin(w) * 0.65 * gain, squashNorm: pulse };
    }

    if (motion === "HEAD_NOD") {
      // Occasional sideways glance with calm hold
      const glance = Math.sin(w) * 0.6 + Math.sin(w * 0.5 + 0.8) * 0.4;
      return { val: glance * gain, squashNorm: 0.25 + 0.25 * glance };
    }

    if (motion === "FOLIAGE_WIND") {
      const gust = Math.sin(w) * 0.72 + Math.sin(w * 0.41 + 1.3) * 0.38;
      return { val: gust * gain, squashNorm: 0.3 };
    }

    // BODY_BREATH / SWAY default
    const breath = Math.sin(w);
    return { val: breath * gain, squashNorm: 0.5 + 0.5 * breath };
  }

  /**
   * Resolve hierarchical forward kinematics (FK) across bone parentId links.
   * Returns transformed pivot/target coords + angle/squash for GPU uniforms.
   */
  function solveHierarchicalBones(bones, tSec, options) {
    const reactAgeSec = options?.reactAgeSec ?? -1;
    const isReacting = reactAgeSec >= 0 && reactAgeSec < (options?.reactDurSec ?? 1.4);
    const reactBoost = isReacting ? (options?.reactBoost ?? DEFAULT_REACTIVE_BOOST) : 1.0;
    const activityGain = options?.activityGain ?? 1.0;
    const motionScale = options?.motionScale ?? 1.0;

    const list = (bones || []).slice(0, MAX_RIG_BONES);
    const resolvedById = new Map();
    const resolved = new Array(list.length);

    function solveOne(index, depth) {
      if (resolved[index]) return resolved[index];
      const b = list[index];
      if (!b) return null;

      let pivX = b.pivotX;
      let pivY = b.pivotY;
      let tgtX = b.targetX;
      let tgtY = b.targetY;
      let inheritedAngle = 0.0;

      if (b.parentId && depth < MAX_RIG_BONES) {
        const pIdx = list.findIndex((cand) => cand.id === b.parentId);
        if (pIdx >= 0 && pIdx !== index) {
          const parentState = solveOne(pIdx, depth + 1);
          if (parentState) {
            const pRot = parentState.worldAngle * 0.78;
            [pivX, pivY] = rotatePoint2D(pivX, pivY, parentState.pivotX, parentState.pivotY, pRot);
            [tgtX, tgtY] = rotatePoint2D(tgtX, tgtY, parentState.pivotX, parentState.pivotY, pRot);
            inheritedAngle = pRot * 0.25;
          }
        }
      }

      const wave = evalBiomechanicalWave(b.motion, tSec, b, reactAgeSec, activityGain);
      const localAngleRad = ((b.ampDeg * Math.PI) / 180.0) * wave.val * reactBoost * motionScale;
      const squashVal = (b.squash || 0.0) * wave.squashNorm * (isReacting ? 1.35 : 1.0) * motionScale;

      const entry = {
        id: b.id,
        mode: b.mode,
        pinRoot: Boolean(b.pinRoot),
        pivotX: pivX,
        pivotY: pivY,
        targetX: tgtX,
        targetY: tgtY,
        radius: b.radius,
        angleRad: localAngleRad,
        worldAngle: inheritedAngle + localAngleRad,
        squash: squashVal,
      };
      resolved[index] = entry;
      resolvedById.set(b.id, entry);
      return entry;
    }

    for (let i = 0; i < list.length; i++) {
      solveOne(i, 0);
    }
    return resolved;
  }

  class WingspanRigEngine {
    constructor(canvas, subdivs) {
      this.canvas = canvas;
      this.gl = canvas.getContext("webgl2", { alpha: true, premultipliedAlpha: false });
      if (!this.gl) {
        throw new Error("WebGL2 context unavailable");
      }
      this.subdivs = subdivs || DEFAULT_MESH_SUBDIVISIONS;
      this.textureCache = new Map();
      this.pendingTextures = new Map();
      this.program = null;
      this.vao = null;
      this.indexCount = 0;
      this.uniforms = {};
      this._initGL();
    }

    _compileShader(type, src) {
      const gl = this.gl;
      const sh = gl.createShader(type);
      gl.shaderSource(sh, src);
      gl.compileShader(sh);
      if (!gl.getShaderParameter(sh, gl.COMPILE_STATUS)) {
        throw new Error(gl.getShaderInfoLog(sh) || "Shader compile failed");
      }
      return sh;
    }

    _initGL() {
      const gl = this.gl;
      const vs = this._compileShader(gl.VERTEX_SHADER, VERT_SRC);
      const fs = this._compileShader(gl.FRAGMENT_SHADER, FRAG_SRC);
      this.program = gl.createProgram();
      gl.attachShader(this.program, vs);
      gl.attachShader(this.program, fs);
      gl.linkProgram(this.program);
      if (!gl.getProgramParameter(this.program, gl.LINK_STATUS)) {
        throw new Error(gl.getProgramInfoLog(this.program) || "Program link failed");
      }

      const positions = [];
      const indices = [];
      const s = this.subdivs;
      for (let y = 0; y <= s; y++) {
        for (let x = 0; x <= s; x++) positions.push(x / s, y / s);
      }
      const stride = s + 1;
      for (let y = 0; y < s; y++) {
        for (let x = 0; x < s; x++) {
          const i0 = y * stride + x;
          const i1 = i0 + 1;
          const i2 = i0 + stride;
          const i3 = i2 + 1;
          indices.push(i0, i2, i1, i1, i2, i3);
        }
      }
      this.indexCount = indices.length;

      this.vao = gl.createVertexArray();
      gl.bindVertexArray(this.vao);

      const vbo = gl.createBuffer();
      gl.bindBuffer(gl.ARRAY_BUFFER, vbo);
      gl.bufferData(gl.ARRAY_BUFFER, new Float32Array(positions), gl.STATIC_DRAW);

      const ibo = gl.createBuffer();
      gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, ibo);
      gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, new Uint16Array(indices), gl.STATIC_DRAW);

      const posLoc = gl.getAttribLocation(this.program, "aPos");
      const uvLoc = gl.getAttribLocation(this.program, "aUv");
      gl.enableVertexAttribArray(posLoc);
      gl.vertexAttribPointer(posLoc, 2, gl.FLOAT, false, 0, 0);
      gl.enableVertexAttribArray(uvLoc);
      gl.vertexAttribPointer(uvLoc, 2, gl.FLOAT, false, 0, 0);

      const uNames = [
        "uCenterNdc", "uSizeNdc", "uFlipX", "uWholeTiltRad",
        "uPivot", "uTarget", "uParams", "uRigid", "uPinRoot",
        "uTexA", "uTexB", "uPoseMix", "uRarityMode", "uLightAngle",
        "uTime", "uAmbientTint", "uGlowPulse", "uOpacity", "uDormantMix"
      ];
      for (const name of uNames) {
        this.uniforms[name] = gl.getUniformLocation(this.program, name);
      }

      gl.enable(gl.BLEND);
      gl.blendFunc(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA);
    }

    loadTexture(relPath) {
      const clean = String(relPath || "").replace(/^\/+/, "");
      if (!clean) return Promise.resolve(null);
      if (this.textureCache.has(clean)) return Promise.resolve(this.textureCache.get(clean));
      if (this.pendingTextures.has(clean)) return this.pendingTextures.get(clean);

      const prom = new Promise((resolve) => {
        const img = new Image();
        img.onload = () => {
          const gl = this.gl;
          const tex = gl.createTexture();
          gl.bindTexture(gl.TEXTURE_2D, tex);
          gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, img);
          gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
          gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
          gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
          gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
          const entry = { tex, w: img.width, h: img.height, path: clean };
          this.textureCache.set(clean, entry);
          this.pendingTextures.delete(clean);
          resolve(entry);
        };
        img.onerror = () => {
          this.pendingTextures.delete(clean);
          resolve(null);
        };
        img.src = `/${clean}?v=4`;
      });
      this.pendingTextures.set(clean, prom);
      return prom;
    }

    getTextureSync(relPath) {
      const clean = String(relPath || "").replace(/^\/+/, "");
      if (!clean) return null;
      if (this.textureCache.has(clean)) return this.textureCache.get(clean);
      void this.loadTexture(clean);
      return null;
    }

    beginFrame() {
      const gl = this.gl;
      gl.viewport(0, 0, this.canvas.width, this.canvas.height);
      gl.clearColor(0, 0, 0, 0);
      gl.clear(gl.COLOR_BUFFER_BIT);
      gl.useProgram(this.program);
      gl.bindVertexArray(this.vao);
    }

    /**
     * Draw an animated layered specimen (or host prop) into a sub-rectangle of the canvas.
     * Supports dual-texture cross-fade between prevTexturePath and texturePath.
     */
    drawSpriteRig(params) {
      const texB = this.getTextureSync(params.texturePath);
      const texA = params.prevTexturePath ? (this.getTextureSync(params.prevTexturePath) || texB) : texB;
      if (!texB || !texA) return;

      const gl = this.gl;
      const cw = Math.max(1, this.canvas.width);
      const ch = Math.max(1, this.canvas.height);
      const boxW = params.boxWidthPx ?? cw;
      const boxH = params.boxHeightPx ?? ch;

      // Preserve natural aspect ratio of target sprite inside target box
      const imgAspect = texB.w / Math.max(1, texB.h);
      const boxAspect = boxW / Math.max(1, boxH);
      let halfWpx = boxW * 0.5;
      let halfHpx = boxH * 0.5;
      if (imgAspect > boxAspect) halfHpx = halfWpx / imgAspect;
      else halfWpx = halfHpx * imgAspect;

      const scale = params.scale ?? 1.0;
      const ndcX = ((params.centerXPx ?? cw * 0.5) / cw) * 2.0 - 1.0;
      const ndcY = 1.0 - ((params.centerYPx ?? ch * 0.5) / ch) * 2.0;
      const sizeNdcX = ((halfWpx * scale) / cw) * 2.0;
      const sizeNdcY = ((halfHpx * scale) / ch) * 2.0;

      const resolvedBones = params.resolvedBones || [];
      const pivFlat = new Float32Array(MAX_RIG_BONES * 2);
      const tgtFlat = new Float32Array(MAX_RIG_BONES * 2);
      const parFlat = new Float32Array(MAX_RIG_BONES * 4);
      const rigFlat = new Float32Array(MAX_RIG_BONES);
      const pinFlat = new Float32Array(MAX_RIG_BONES);

      for (let i = 0; i < Math.min(MAX_RIG_BONES, resolvedBones.length); i++) {
        const b = resolvedBones[i];
        if (!b) continue;
        pivFlat[i * 2] = b.pivotX;
        pivFlat[i * 2 + 1] = b.pivotY;
        tgtFlat[i * 2] = b.targetX;
        tgtFlat[i * 2 + 1] = b.targetY;
        parFlat[i * 4] = b.radius;
        parFlat[i * 4 + 1] = b.angleRad;
        parFlat[i * 4 + 2] = b.squash;
        parFlat[i * 4 + 3] = 1.0;
        rigFlat[i] = b.mode === "RIGID" ? 1.0 : 0.0;
        pinFlat[i] = b.pinRoot ? 1.0 : 0.0;
      }

      const amb = hexToRgbNorm(params.ambientTintHex || "#FAF4E4");

      gl.uniform2f(this.uniforms.uCenterNdc, ndcX, ndcY);
      gl.uniform2f(this.uniforms.uSizeNdc, sizeNdcX, sizeNdcY);
      gl.uniform1f(this.uniforms.uFlipX, params.flipX ? -1.0 : 1.0);
      gl.uniform1f(this.uniforms.uWholeTiltRad, params.wholeTiltRad ?? 0.0);
      gl.uniform2fv(this.uniforms.uPivot, pivFlat);
      gl.uniform2fv(this.uniforms.uTarget, tgtFlat);
      gl.uniform4fv(this.uniforms.uParams, parFlat);
      gl.uniform1fv(this.uniforms.uRigid, rigFlat);
      gl.uniform1fv(this.uniforms.uPinRoot, pinFlat);

      gl.activeTexture(gl.TEXTURE0);
      gl.bindTexture(gl.TEXTURE_2D, texA.tex);
      gl.uniform1i(this.uniforms.uTexA, 0);

      gl.activeTexture(gl.TEXTURE1);
      gl.bindTexture(gl.TEXTURE_2D, texB.tex);
      gl.uniform1i(this.uniforms.uTexB, 1);

      gl.uniform1f(this.uniforms.uPoseMix, params.poseMix ?? 1.0);
      gl.uniform1i(this.uniforms.uRarityMode, params.rarityMode ?? 0);
      gl.uniform1f(this.uniforms.uLightAngle, params.lightAngle ?? 0.35);
      gl.uniform1f(this.uniforms.uTime, params.tSec ?? 0.0);
      gl.uniform3f(this.uniforms.uAmbientTint, amb[0], amb[1], amb[2]);
      gl.uniform1f(this.uniforms.uGlowPulse, params.glowPulse ?? 0.0);
      gl.uniform1f(this.uniforms.uOpacity, params.opacity ?? 1.0);
      gl.uniform1f(this.uniforms.uDormantMix, params.dormantMix ?? 0.0);

      gl.drawElements(gl.TRIANGLES, this.indexCount, gl.UNSIGNED_SHORT, 0);
    }
  }

  globalScope.WingspanRigEngine = {
    MAX_RIG_BONES,
    DEFAULT_POSE_BLEND_MS,
    DEFAULT_TAP_REACT_MS,
    DEFAULT_REACTIVE_BOOST,
    solveHierarchicalBones,
    WingspanRigEngine,
  };
})(window);
