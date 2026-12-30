import * as THREE from 'three';
import { getTerrainHeight } from './environment.js';
import { getRampPoint } from './tower.js';

export const EYE_HEIGHT = 1.75;
export const WALK_SPEED = 6.2;
export const SPRINT_SPEED = 16.5;
export const FLY_SPEED = 24.0;
export const FLY_SPRINT_SPEED = 52.0;

function computeWaypoints() {
  // Waypoint 4: Mid-tower spiral ramp — stand on outer half looking straight along the curving ramp & valley!
  const rp = getRampPoint(0.35);
  const rpLook = getRampPoint(0.39);
  const outerOffset = 1.15;
  const rx = Math.sin(rp.theta) * (rp.r + outerOffset);
  const rz = Math.cos(rp.theta) * (rp.r + outerOffset);
  const lx = Math.sin(rpLook.theta) * (rpLook.r + 2.4);
  const lz = Math.cos(rpLook.theta) * (rpLook.r + 2.4);

  return [
    {
      name: 'Overlook Ridge',
      // Seated cleanly atop the natural Overlook Ridge crest (zero gravity drop, completely unobstructed vista!)
      pos: new THREE.Vector3(26, getTerrainHeight(26, 152) + EYE_HEIGHT, 152),
      lookAt: new THREE.Vector3(-4, 42, 0),
    },
    {
      name: 'Kilns & Construction Yard',
      // Clear ground vista framing the smoking beehive kilns on left, carts & tents, and spiral tower base on right
      pos: new THREE.Vector3(-22, getTerrainHeight(-22, 108) + EYE_HEIGHT, 108),
      lookAt: new THREE.Vector3(-28, 16, 26),
    },
    {
      name: 'Inside Tower — Grand Atrium',
      // Clear unobstructed cathedral vista between colonnade pillars looking across the dais & up the sunlit oculus!
      pos: new THREE.Vector3(5.8, 2.5, 29.0),
      lookAt: new THREE.Vector3(-2, 24, -14),
    },
    {
      name: 'Mid-Tower Spiral Ramp',
      pos: new THREE.Vector3(rx, rp.y + EYE_HEIGHT + 0.15, rz),
      lookAt: new THREE.Vector3(lx, rpLook.y + 1.8, lz),
    },
    {
      name: 'Cloud-Wrapped Summit',
      // Clear open balcony terrace between the twin jagged summit peaks overlooking the clouds & desert valley!
      pos: new THREE.Vector3(0, 92.2 + EYE_HEIGHT, 11.4),
      lookAt: new THREE.Vector3(10, 82, 72),
    },
  ];
}

export class PlayerController {
  constructor(camera, domElement, { walkables, colliders, onZoneChange, onWaypointChange, onStep, onJump, onLand }) {
    this.camera = camera;
    this.domElement = domElement;
    this.walkables = walkables;
    this.colliders = colliders;
    this.onZoneChange = onZoneChange;
    this.onWaypointChange = onWaypointChange;
    this.onStep = onStep;
    this.onJump = onJump;
    this.onLand = onLand;
    this._stepAccum = 0.7;
    this._wasGrounded = true;

    this.waypoints = computeWaypoints();
    this.activeWaypoint = 0;

    this.position = new THREE.Vector3();
    this.velocity = new THREE.Vector3();
    this.yaw = 0;
    this.pitch = 0;
    this.isGrounded = true;
    this.flyMode = false;
    this.isLocked = false;
    this.bobTimer = 0;

    this.keys = new Set();
    this.isDragging = false;
    this.lastMouse = { x: 0, y: 0 };

    // Reusable math & raycasters (zero per-frame allocations)
    this.downRay = new THREE.Raycaster();
    this.horizRay = new THREE.Raycaster();
    this.downDir = new THREE.Vector3(0, -1, 0);
    this.tmpVec = new THREE.Vector3();
    this.tmpOrigin = new THREE.Vector3();
    this.tmpDir = new THREE.Vector3();
    this.forward = new THREE.Vector3();
    this.right = new THREE.Vector3();
    this.euler = new THREE.Euler(0, 0, 0, 'YXZ');

    this._lastZone = '';
    this.cinematic = false;
    this._cineTime = 0;
    this._cineLoop = 20;
    this._cineKeys = null;
    this._bindEvents();
    this.teleportToWaypoint(0);
    this._cineKeys = this._buildCineKeys();
  }

  // First and last keys match so the overlook shot loops without a pop.
  _buildCineKeys() {
    const wp = this.waypoints[0];
    const startPos = [wp.pos.x, wp.pos.y, wp.pos.z];
    const startLook = [wp.lookAt.x, wp.lookAt.y, wp.lookAt.z];
    const yClear = (x, z, clearance) => getTerrainHeight(x, z) + clearance;
    return [
      { t: 0, pos: startPos, look: startLook },
      { t: 0.18, pos: [10, yClear(10, 102, 7), 102], look: [-4, 42, 2] },
      { t: 0.36, pos: [-30, yClear(-30, 78, 4.5), 78], look: [-18, 18, 22] },
      { t: 0.54, pos: [-72, yClear(-72, 6, 16), 6], look: [0, 46, 0] },
      { t: 0.72, pos: [18, Math.max(yClear(18, -54, 20), 58), -54], look: [0, 50, 8] },
      { t: 0.88, pos: [36, Math.max(yClear(36, 40, 10), 102), 40], look: [-4, 72, 0] },
      { t: 1, pos: startPos, look: startLook },
    ];
  }

  startCinematic() {
    this.cinematic = true;
    this._cineTime = 0;
    this.flyMode = true;
    this.velocity.set(0, 0, 0);
    this._sampleCinematic(0);
    this._emitZone(true);
  }

  stopCinematic() {
    if (!this.cinematic) return;
    this.cinematic = false;
    this.flyMode = false;
    this.velocity.set(0, 0, 0);
    this._emitZone(true);
  }

  _sampleCinematic(t01) {
    const keys = this._cineKeys;
    let i = 0;
    while (i < keys.length - 2 && t01 >= keys[i + 1].t) i += 1;
    const a = keys[i];
    const b = keys[i + 1];
    const span = Math.max(0.0001, b.t - a.t);
    const u = Math.min(1, Math.max(0, (t01 - a.t) / span));
    const s = u * u * (3 - 2 * u);
    this.position.set(
      a.pos[0] + (b.pos[0] - a.pos[0]) * s,
      a.pos[1] + (b.pos[1] - a.pos[1]) * s,
      a.pos[2] + (b.pos[2] - a.pos[2]) * s
    );
    const look = this.tmpVec.set(
      a.look[0] + (b.look[0] - a.look[0]) * s,
      a.look[1] + (b.look[1] - a.look[1]) * s,
      a.look[2] + (b.look[2] - a.look[2]) * s
    );
    const dir = look.sub(this.position);
    if (dir.lengthSq() < 1e-6) return;
    dir.normalize();
    this.yaw = Math.atan2(-dir.x, -dir.z);
    this.pitch = Math.asin(THREE.MathUtils.clamp(dir.y, -0.95, 0.95));
    this._applyCameraTransform(0);
  }

  _bindEvents() {
    window.addEventListener('keydown', (e) => {
      if (['ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight', 'Space'].includes(e.code)) {
        e.preventDefault();
      }
      this.keys.add(e.code);

      if (e.code === 'KeyF') {
        this.flyMode = !this.flyMode;
        this.velocity.y = 0;
        this._emitZone(true);
      } else if (e.code === 'Digit1') {
        this.teleportToWaypoint(0);
      } else if (e.code === 'Digit2') {
        this.teleportToWaypoint(1);
      } else if (e.code === 'Digit3') {
        this.teleportToWaypoint(2);
      } else if (e.code === 'Digit4') {
        this.teleportToWaypoint(3);
      } else if (e.code === 'Digit5') {
        this.teleportToWaypoint(4);
      }
    });

    window.addEventListener('keyup', (e) => {
      this.keys.delete(e.code);
    });

    document.addEventListener('pointerlockchange', () => {
      this.isLocked = document.pointerLockElement === this.domElement;
    });

    window.addEventListener('mousemove', (e) => {
      const sensitivity = 0.0021;
      if (this.isLocked) {
        this.yaw -= e.movementX * sensitivity;
        this.pitch = THREE.MathUtils.clamp(
          this.pitch - e.movementY * sensitivity,
          -Math.PI * 0.48,
          Math.PI * 0.48
        );
      } else if (this.isDragging) {
        const dx = e.clientX - this.lastMouse.x;
        const dy = e.clientY - this.lastMouse.y;
        this.lastMouse.x = e.clientX;
        this.lastMouse.y = e.clientY;
        this.yaw -= dx * sensitivity * 1.4;
        this.pitch = THREE.MathUtils.clamp(
          this.pitch - dy * sensitivity * 1.4,
          -Math.PI * 0.48,
          Math.PI * 0.48
        );
      }
    });

    // Drag-to-look fallback if pointer lock isn't engaged
    this.domElement.addEventListener('mousedown', (e) => {
      if (!this.isLocked && e.button === 0) {
        this.isDragging = true;
        this.lastMouse.x = e.clientX;
        this.lastMouse.y = e.clientY;
      }
    });
    window.addEventListener('mouseup', () => {
      this.isDragging = false;
    });
  }

  lockPointer() {
    try {
      if (this.domElement.requestPointerLock) {
        const res = this.domElement.requestPointerLock();
        if (res && typeof res.catch === 'function') {
          res.catch(() => {});
        }
      }
    } catch {
      // Gracefully fall back to click-drag look in restricted webviews/iframes
    }
  }

  teleportToWaypoint(index) {
    const wp = this.waypoints[index];
    if (!wp) return;
    this.activeWaypoint = index;
    this.position.copy(wp.pos);
    this.velocity.set(0, 0, 0);
    this.isGrounded = true;

    // Derive yaw & pitch looking directly at target
    const dir = this.tmpVec.copy(wp.lookAt).sub(wp.pos).normalize();
    this.yaw = Math.atan2(-dir.x, -dir.z);
    this.pitch = Math.asin(THREE.MathUtils.clamp(dir.y, -0.95, 0.95));

    this._applyCameraTransform(0);
    this.onWaypointChange?.(index);
    this._emitZone(true);
  }

  _applyCameraTransform(bobY) {
    this.euler.set(this.pitch, this.yaw, 0, 'YXZ');
    this.camera.quaternion.setFromEuler(this.euler);
    this.camera.position.set(this.position.x, this.position.y + bobY, this.position.z);
  }

  _sampleGroundY(x, z, footY) {
    const terrainY = getTerrainHeight(x, z);
    let bestY = terrainY;

    // Raycast slightly above knees down to catch ramps, stairs, galleries, and atrium floor
    this.tmpOrigin.set(x, footY + 1.35, z);
    this.downRay.set(this.tmpOrigin, this.downDir);
    this.downRay.near = 0;
    this.downRay.far = 4.2;

    const hits = this.downRay.intersectObjects(this.walkables, false);
    for (let i = 0; i < hits.length; i++) {
      const hy = hits[i].point.y;
      if (hy <= footY + 1.15 && hy > bestY) {
        bestY = hy;
      }
    }
    return bestY;
  }

  _resolveHorizontalCollision(moveVec) {
    if (this.flyMode || moveVec.lengthSq() < 1e-7) return moveVec;

    const playerRadius = 0.72;
    const heights = [this.position.y - EYE_HEIGHT + 0.85, this.position.y - EYE_HEIGHT + 1.5];

    const out = moveVec.clone();
    const len = out.length();
    const dir = this.tmpDir.copy(out).normalize();

    for (const h of heights) {
      this.tmpOrigin.set(this.position.x, h, this.position.z);
      this.horizRay.set(this.tmpOrigin, dir);
      this.horizRay.near = 0;
      this.horizRay.far = len + playerRadius;

      const hits = this.horizRay.intersectObjects(this.colliders, false);
      if (hits.length > 0 && hits[0].face) {
        // Project velocity along wall plane for smooth sliding instead of snagging
        const normal = hits[0].face.normal.clone().transformDirection(hits[0].object.matrixWorld);
        normal.y = 0;
        if (normal.lengthSq() > 0.01) {
          normal.normalize();
          const dot = out.dot(normal);
          if (dot < 0) {
            out.addScaledVector(normal, -dot);
          }
        } else {
          out.set(0, 0, 0);
        }
      }
    }
    return out;
  }

  _computeZoneName() {
    const r = Math.hypot(this.position.x, this.position.z);
    const y = this.position.y;
    if (y > 88 && r < 22) return 'Cloud-Wrapped Summit';
    if (r < 34.8 && y < 15.5) return 'Inside Tower — Grand Atrium';
    if (r < 31.2 && y >= 15.5 && y < 29.5) return 'Inside Tower — Gallery Tier 2';
    if (r < 27.2 && y >= 29.5 && y < 43.5) return 'Inside Tower — Gallery Tier 3';
    if (r < 23.0 && y >= 43.5 && y < 56.5) return 'Inside Tower — Gallery Tier 4';
    if (r < 49 && y >= 1.5 && y <= 90) {
      const tier = Math.min(7, Math.max(1, Math.floor(y / 13.5) + 1));
      return `Exterior — Spiral Ramp (Tier ${tier})`;
    }
    if (r < 54 && y < 3.5) return 'Tower Base & Portals';
    if (this.position.x > 22 && this.position.z > 98) return 'Overlook Ridge';
    if (this.position.x < -20 && this.position.z > 30) return 'Kilns & Construction Yard';
    if (r > 130) return 'Mesopotamian Plains & River';
    return 'Babylonian Construction Yard';
  }

  _emitZone(force = false) {
    const z = this._computeZoneName();
    if (force || z !== this._lastZone) {
      this._lastZone = z;
      this.onZoneChange?.(z, this.flyMode, Math.round(Math.max(0, this.position.y - EYE_HEIGHT)));
    }
  }

  update(dt) {
    const clampDt = Math.min(dt, 0.05);

    if (this.cinematic) {
      this._cineTime += clampDt;
      const t01 = (this._cineTime % this._cineLoop) / this._cineLoop;
      this._sampleCinematic(t01);
      this._emitZone(false);
      return;
    }

    const moveF = (this.keys.has('KeyW') || this.keys.has('ArrowUp') ? 1 : 0) -
                  (this.keys.has('KeyS') || this.keys.has('ArrowDown') ? 1 : 0);
    const moveR = (this.keys.has('KeyD') || this.keys.has('ArrowRight') ? 1 : 0) -
                  (this.keys.has('KeyA') || this.keys.has('ArrowLeft') ? 1 : 0);
    const sprint = this.keys.has('ShiftLeft') || this.keys.has('ShiftRight');

    this.forward.set(-Math.sin(this.yaw), 0, -Math.cos(this.yaw));
    this.right.set(Math.cos(this.yaw), 0, -Math.sin(this.yaw));

    const wishDir = this.tmpVec.set(0, 0, 0);
    wishDir.addScaledVector(this.forward, moveF);
    wishDir.addScaledVector(this.right, moveR);
    if (wishDir.lengthSq() > 0.001) wishDir.normalize();

    if (this.flyMode) {
      const speed = sprint ? FLY_SPRINT_SPEED : FLY_SPEED;
      const moveV = (this.keys.has('Space') ? 1 : 0) -
                    (this.keys.has('KeyC') || this.keys.has('ControlLeft') ? 1 : 0);
      this.position.addScaledVector(wishDir, speed * clampDt);
      this.position.y += moveV * speed * 0.75 * clampDt;
      const minY = getTerrainHeight(this.position.x, this.position.z) + 1.0;
      if (this.position.y < minY) this.position.y = minY;
      this.position.x = THREE.MathUtils.clamp(this.position.x, -360, 360);
      this.position.z = THREE.MathUtils.clamp(this.position.z, -360, 360);
      this.position.y = Math.min(220, this.position.y);
      this._applyCameraTransform(0);
    } else {
      const speed = sprint ? SPRINT_SPEED : WALK_SPEED;
      const horizMove = wishDir.clone().multiplyScalar(speed * clampDt);
      const slid = this._resolveHorizontalCollision(horizMove);
      this.position.x += slid.x;
      this.position.z += slid.z;

      // Clamp world outer boundary
      this.position.x = THREE.MathUtils.clamp(this.position.x, -320, 320);
      this.position.z = THREE.MathUtils.clamp(this.position.z, -320, 320);

      // Jump & gravity
      const footY = this.position.y - EYE_HEIGHT;
      const groundY = this._sampleGroundY(this.position.x, this.position.z, footY);

      if (this.isGrounded && this.keys.has('Space')) {
        this.velocity.y = 8.4;
        this.isGrounded = false;
        this.onJump?.();
      }

      const prevVy = this.velocity.y;
      this.velocity.y -= 21.0 * clampDt;
      let nextFootY = footY + this.velocity.y * clampDt;

      if (nextFootY <= groundY + 0.08 && this.velocity.y <= 0.1) {
        // Smooth step interpolation up/down ramps & stairs
        nextFootY = groundY;
        this.velocity.y = 0;
        if (!this._wasGrounded && prevVy < -4.5) {
          this.onLand?.(prevVy);
        }
        this.isGrounded = true;
      } else {
        this.isGrounded = false;
      }
      this._wasGrounded = this.isGrounded;

      this.position.y = nextFootY + EYE_HEIGHT;

      // Subtle walking head-bob + footsteps
      let bobY = 0;
      if (this.isGrounded && slid.lengthSq() > 0.0001) {
        this.bobTimer += clampDt * (sprint ? 12.5 : 8.2);
        bobY = Math.sin(this.bobTimer) * (sprint ? 0.07 : 0.04);
        this._stepAccum += clampDt * (sprint ? 3.1 : 1.85);
        if (this._stepAccum >= 1.0) {
          this._stepAccum -= 1.0;
          this.onStep?.(Math.hypot(this.position.x, this.position.z) < 48, sprint);
        }
      } else {
        this._stepAccum = 0.7;
      }
      this._applyCameraTransform(bobY);
    }

    this._emitZone(false);
  }
}
