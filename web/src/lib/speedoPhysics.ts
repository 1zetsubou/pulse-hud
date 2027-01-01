import { clamp } from '$lib/defaults';

export type DriveModeKey = 'ECO' | 'NORMAL' | 'SPORT' | 'RACE' | 'EV' | 'TOWN';
export type CvtDriveModeKey = 'TOWN' | 'SPORT';
export type SpeedoPhysicsFlavor = 'lfa' | 's2000' | 'vintage' | 'cvt';

export interface DrivePhysicsProfile {
  /** Spring stiffness / damping while RPM rises (throttle open) */
  rpmKUp: number;
  rpmDUp: number;
  /** Spring stiffness / damping while RPM falls (off-throttle / engine braking) */
  rpmKDown: number;
  rpmDDown: number;
  /** Downshift rev-match throttle-blip envelope (0..1 RPM fraction) */
  downBlipAmp: number;
  downBlipDur: number;
  downBlipHoldFrac: number;
  downBlipKick: number;
  /** Upshift clutch-cut flywheel drop impulse */
  upDropAmp: number;
  upDropDur: number;
  upDropKick: number;
  /** Off-throttle engine-braking & exhaust overrun burble/pop amplitude */
  overrunAmp: number;
  overrunPop: number;
  /** Fuel-cut sawtooth rev-limiter at redline */
  limiterThreshold: number;
  limiterAmp: number;
  limiterPeriodMs: number;
  /** Classic VDO mechanical cable engine-braking feel on downshift */
  vdoCableKick: number;
  vdoCableJitter: number;
}

export const DRIVE_PHYSICS_PROFILES: Record<DriveModeKey, DrivePhysicsProfile> = {
  ECO: {
    rpmKUp: 165,
    rpmDUp: 24.5,
    rpmKDown: 135,
    rpmDDown: 21.5,
    downBlipAmp: 0.045,
    downBlipDur: 0.15,
    downBlipHoldFrac: 0.12,
    downBlipKick: 0.55,
    upDropAmp: 0.04,
    upDropDur: 0.16,
    upDropKick: 0.45,
    overrunAmp: 0.0,
    overrunPop: 0.0,
    limiterThreshold: 0.96,
    limiterAmp: 0.01,
    limiterPeriodMs: 140,
    vdoCableKick: 0.7,
    vdoCableJitter: 0.14,
  },
  NORMAL: {
    rpmKUp: 220,
    rpmDUp: 25.0,
    rpmKDown: 170,
    rpmDDown: 20.5,
    downBlipAmp: 0.125,
    downBlipDur: 0.24,
    downBlipHoldFrac: 0.18,
    downBlipKick: 1.45,
    upDropAmp: 0.065,
    upDropDur: 0.18,
    upDropKick: 0.85,
    overrunAmp: 0.0045,
    overrunPop: 0.0,
    limiterThreshold: 0.95,
    limiterAmp: 0.018,
    limiterPeriodMs: 120,
    vdoCableKick: 1.5,
    vdoCableJitter: 0.3,
  },
  SPORT: {
    rpmKUp: 280,
    rpmDUp: 25.0,
    rpmKDown: 195,
    rpmDDown: 19.2,
    downBlipAmp: 0.225,
    downBlipDur: 0.3,
    downBlipHoldFrac: 0.22,
    downBlipKick: 2.35,
    upDropAmp: 0.095,
    upDropDur: 0.21,
    upDropKick: 1.15,
    overrunAmp: 0.012,
    overrunPop: 0.006,
    limiterThreshold: 0.945,
    limiterAmp: 0.025,
    limiterPeriodMs: 112,
    vdoCableKick: 2.6,
    vdoCableJitter: 0.55,
  },
  RACE: {
    rpmKUp: 345,
    rpmDUp: 24.0,
    rpmKDown: 225,
    rpmDDown: 18.0,
    downBlipAmp: 0.305,
    downBlipDur: 0.33,
    downBlipHoldFrac: 0.24,
    downBlipKick: 3.1,
    upDropAmp: 0.125,
    upDropDur: 0.22,
    upDropKick: 1.45,
    overrunAmp: 0.02,
    overrunPop: 0.016,
    limiterThreshold: 0.94,
    limiterAmp: 0.032,
    limiterPeriodMs: 96,
    vdoCableKick: 3.6,
    vdoCableJitter: 0.85,
  },
  EV: {
    rpmKUp: 300,
    rpmDUp: 32.0,
    rpmKDown: 220,
    rpmDDown: 28.0,
    downBlipAmp: 0.0,
    downBlipDur: 0.0,
    downBlipHoldFrac: 0.0,
    downBlipKick: 0.0,
    upDropAmp: 0.0,
    upDropDur: 0.0,
    upDropKick: 0.0,
    overrunAmp: 0.0,
    overrunPop: 0.0,
    limiterThreshold: 1.1,
    limiterAmp: 0.0,
    limiterPeriodMs: 120,
    vdoCableKick: 0.4,
    vdoCableJitter: 0.0,
  },
  TOWN: {
    rpmKUp: 76,
    rpmDUp: 18.2,
    rpmKDown: 48,
    rpmDDown: 14.5,
    downBlipAmp: 0.0,
    downBlipDur: 0.0,
    downBlipHoldFrac: 0.0,
    downBlipKick: 0.0,
    upDropAmp: 0.0,
    upDropDur: 0.0,
    upDropKick: 0.0,
    overrunAmp: 0.0,
    overrunPop: 0.0,
    limiterThreshold: 1.05,
    limiterAmp: 0.0,
    limiterPeriodMs: 140,
    vdoCableKick: 0.0,
    vdoCableJitter: 0.0,
  },
};

export function resolveDriveMode(rawMode?: string, isElectric?: boolean): DriveModeKey {
  if (isElectric) return 'EV';
  const upper = rawMode?.toUpperCase();
  if (upper === 'EV') return 'EV';
  if (upper === 'TOWN') return 'TOWN';
  if (upper === 'ECO') return 'ECO';
  if (upper === 'RACE') return 'RACE';
  if (upper === 'SPORT') return 'SPORT';
  return 'NORMAL';
}

export function resolveCvtDriveMode(rawMode?: string): CvtDriveModeKey {
  const upper = rawMode?.toUpperCase();
  if (upper === 'SPORT' || upper === 'RACE') return 'SPORT';
  return 'TOWN';
}

export function parseGearNum(gear?: string): number {
  const n = Number.parseInt(gear ?? '', 10);
  return Number.isFinite(n) && n >= 1 && n <= 9 ? n : 0;
}

export interface SpeedoPhysicsState {
  flavor: SpeedoPhysicsFlavor;
  mode: DriveModeKey;
  /** Raw incoming targets */
  tSpeed: number;
  tRpm: number;
  /** Simulated needle values */
  smoothSpeed: number;
  smoothRpm: number;
  lagRpm: number;
  /** Spring velocities */
  speedVel: number;
  rpmVel: number;
  /** Gear tracking */
  lastGearNum: number;
  /** Downshift rev-match throttle blip envelope */
  blipElapsed: number;
  blipDur: number;
  blipAmp: number;
  blipHoldFrac: number;
  /** Upshift flywheel drop envelope */
  upDropElapsed: number;
  upDropDur: number;
  upDropAmp: number;
  /** Off-throttle deceleration & overrun tracking */
  prevTargetRpm: number;
  prevTargetAt: number;
  rpmDropRate: number;
  overrunIntensity: number;
  /** Mechanical cable shudder timer for Classic VDO */
  vdoCableElapsed: number;
  vdoCableDur: number;
  vdoCableAmp: number;
  /** YECVT electric pulley Y-Shift step impulse (0..3, zero manual clutch/gear drops) */
  yShift: number;
  lastYShift: number;
  cvtStepElapsed: number;
  cvtStepDur: number;
  cvtStepAmp: number;
}

export function createSpeedoPhysics(flavor: SpeedoPhysicsFlavor): SpeedoPhysicsState {
  return {
    flavor,
    mode: flavor === 'cvt' ? 'TOWN' : 'NORMAL',
    tSpeed: 0,
    tRpm: 0,
    smoothSpeed: 0,
    smoothRpm: 0,
    lagRpm: 0,
    speedVel: 0,
    rpmVel: 0,
    lastGearNum: 0,
    blipElapsed: 0,
    blipDur: 0,
    blipAmp: 0,
    blipHoldFrac: 0.2,
    upDropElapsed: 0,
    upDropDur: 0,
    upDropAmp: 0,
    prevTargetRpm: 0,
    prevTargetAt: 0,
    rpmDropRate: 0,
    overrunIntensity: 0,
    vdoCableElapsed: 0,
    vdoCableDur: 0,
    vdoCableAmp: 0,
    yShift: 0,
    lastYShift: 0,
    cvtStepElapsed: 0,
    cvtStepDur: 0,
    cvtStepAmp: 0,
  };
}

export function syncSpeedoPhysicsTargets(
  st: SpeedoPhysicsState,
  speedMs: number,
  rpm: number,
  gear: string | undefined,
  mode: DriveModeKey,
  compact: boolean,
  now = performance.now(),
  yShift = 0
): void {
  const nextSpeed = Math.max(0, speedMs);
  const nextRpm = clamp(rpm, 0, 1);
  const nextYShift = clamp(Math.round(yShift), 0, 3);
  st.mode = st.flavor === 'cvt' ? resolveCvtDriveMode(mode) : mode;
  st.yShift = nextYShift;

  if (st.prevTargetAt > 0) {
    const dt = Math.max(0.012, (now - st.prevTargetAt) / 1000);
    const instRate = (nextRpm - st.prevTargetRpm) / dt;
    // Exponential smoothing of target RPM slope to detect off-throttle deceleration cleanly
    st.rpmDropRate += (instRate - st.rpmDropRate) * Math.min(1, dt * 10);
  }
  st.prevTargetRpm = nextRpm;
  st.prevTargetAt = now;
  st.tSpeed = nextSpeed;
  st.tRpm = nextRpm;

  const gNum = parseGearNum(gear);
  if (compact) {
    st.smoothSpeed = nextSpeed;
    st.smoothRpm = nextRpm;
    st.lagRpm = nextRpm;
    st.speedVel = 0;
    st.rpmVel = 0;
    st.blipDur = 0;
    st.upDropDur = 0;
    st.overrunIntensity = 0;
    st.vdoCableDur = 0;
    st.cvtStepDur = 0;
    st.lastYShift = nextYShift;
    st.lastGearNum = gNum;
    return;
  }

  // Authentic CVT / YECVT roller & pulley physics: ZERO stepped gear-shift drops or manual downshift blips!
  if (st.flavor === 'cvt') {
    st.blipDur = 0;
    st.upDropDur = 0;
    st.overrunIntensity = 0;
    st.vdoCableDur = 0;
    st.lastGearNum = gNum;

    if (nextYShift !== st.lastYShift) {
      if (nextYShift > st.lastYShift && nextSpeed > 1.2) {
        // YECVT servo smoothly drops pulley ratio -> instant crisp RPM/torque surge (no oscillatory bounce)
        const stepDelta = nextYShift - st.lastYShift;
        st.cvtStepElapsed = 0;
        st.cvtStepDur = 0.26;
        st.cvtStepAmp = 0.055 * stepDelta;
        st.rpmVel = Math.max(st.rpmVel, 0) + 0.55 * stepDelta;
      } else if (nextYShift < st.lastYShift) {
        // Relaxing Y-Shift smoothly returns electric pulley to natural roller curve
        st.cvtStepDur = 0;
      }
      st.lastYShift = nextYShift;
    }
    return;
  }

  const profile = DRIVE_PHYSICS_PROFILES[mode];

  if (gNum !== st.lastGearNum) {
    if (st.lastGearNum >= 1 && gNum > st.lastGearNum) {
      // Upshift: clutch torque-cut flywheel drop on RPM needle (speed preserves momentum)
      st.blipDur = 0;
      if (profile.upDropAmp > 0) {
        st.upDropElapsed = 0;
        st.upDropDur = profile.upDropDur;
        st.upDropAmp = profile.upDropAmp;
        st.rpmVel = Math.min(st.rpmVel, 0) - profile.upDropKick;
      }
      if (st.flavor === 'vintage') {
        st.speedVel *= 0.42;
      }
    } else if (st.lastGearNum >= 2 && gNum >= 1 && gNum < st.lastGearNum && nextSpeed > 2.2) {
      // Downshift: authentic shaped ECU rev-match throttle blip (Attack -> Hang -> Engine-Brake Catch)
      st.upDropDur = 0;
      const gearDelta = Math.min(2, st.lastGearNum - gNum);
      const speedScale = clamp(nextSpeed / 22, 0.58, 1.16);
      const skipBoost = gearDelta > 1 ? 1.18 : 1.0;

      if (profile.downBlipAmp > 0) {
        st.blipElapsed = 0;
        st.blipDur = profile.downBlipDur;
        st.blipAmp = profile.downBlipAmp * speedScale * skipBoost;
        st.blipHoldFrac = profile.downBlipHoldFrac;
        st.rpmVel = Math.max(st.rpmVel, 0) + profile.downBlipKick * speedScale * skipBoost;
        // Boost overrun awareness right after an aggressive downshift so engine braking burbles into the catch
        st.overrunIntensity = Math.max(st.overrunIntensity, 0.85);
      }

      if (st.flavor === 'vintage') {
        // Mechanical speedometer cable feels real engine-braking drag & subtle vibration (never falsely jumps up)
        st.speedVel -= profile.vdoCableKick * speedScale;
        st.vdoCableElapsed = 0;
        st.vdoCableDur = 0.28;
        st.vdoCableAmp = profile.vdoCableJitter * speedScale;
      }
    }
    st.lastGearNum = gNum;
  }
}

/**
 * Advances 2nd-order spring-damper + throttle-blip + overrun physics by rawDt seconds.
 * Returns true if the needle is still in motion (loop should keep running).
 */
export function stepSpeedoPhysics(st: SpeedoPhysicsState, rawDt: number, now: number): boolean {
  // Dedicated authentic CVT / YECVT variator roller + centrifugal clutch dynamics (zero stepped-gear oscillation)
  if (st.flavor === 'cvt') {
    const isSport = st.mode === 'SPORT';
    const subSteps = rawDt > 0.024 ? 2 : 1;
    const dt = rawDt / subSteps;

    // Critically/slightly over-damped variator roller response: silky in TOWN, sharper & tauter in SPORT
    const kUp = isSport ? 112 : 68;
    const dUp = isSport ? 22.0 : 17.6;
    const kDown = isSport ? 66 : 42;
    const dDown = isSport ? 16.8 : 13.8;
    const spdK = isSport ? 108 : 84;
    const spdD = isSport ? 21.4 : 19.2;

    for (let s = 0; s < subSteps; s++) {
      let yShiftPulse = 0;
      if (st.cvtStepDur > 0) {
        st.cvtStepElapsed += dt;
        const u = st.cvtStepElapsed / st.cvtStepDur;
        if (u >= 1) {
          st.cvtStepDur = 0;
        } else {
          // Smooth overdamped electric pulley ratio step (rapid rise, gentle settle — never rings)
          const shape = u < 0.25 ? u / 0.25 : Math.pow(1 - (u - 0.25) / 0.75, 1.5);
          yShiftPulse = st.cvtStepAmp * shape;
        }
      }

      // Centrifugal clutch low-speed release & smooth roller target gliding cleanly all the way down to 0
      const clutchFreewheel = st.tSpeed < 3.4 && st.rpmDropRate < -0.05 && st.yShift === 0;
      const baseAim = clutchFreewheel ? Math.min(st.tRpm, Math.max(0, (st.tSpeed / 3.4) * 0.12)) : st.tRpm;
      const aimRpm = clamp(baseAim + yShiftPulse, 0, 0.98);
      const rising = aimRpm >= st.smoothRpm;
      const rpmK = rising ? kUp : kDown;
      const rpmD = rising ? dUp : dDown;
      const rpmAcc = (aimRpm - st.smoothRpm) * rpmK - st.rpmVel * rpmD;
      st.rpmVel += rpmAcc * dt;
      st.smoothRpm = clamp(st.smoothRpm + st.rpmVel * dt, 0, 1);

      const spdAcc = (st.tSpeed - st.smoothSpeed) * spdK - st.speedVel * spdD;
      st.speedVel += spdAcc * dt;
      st.smoothSpeed = Math.max(0, st.smoothSpeed + st.speedVel * dt);

      st.lagRpm += (st.smoothRpm - st.lagRpm) * (1 - Math.exp(-dt * 4.5));
    }

    st.rpmDropRate *= Math.exp(-rawDt * 5.0);

    const settled =
      st.cvtStepDur <= 0 &&
      Math.abs(st.tSpeed - st.smoothSpeed) < 0.025 &&
      Math.abs(st.speedVel) < 0.04 &&
      Math.abs(st.tRpm - st.smoothRpm) < 0.0008 &&
      Math.abs(st.rpmVel) < 0.004 &&
      Math.abs(st.smoothRpm - st.lagRpm) < 0.0012;

    if (settled) {
      st.smoothSpeed = st.tSpeed;
      st.smoothRpm = st.tRpm;
      st.lagRpm = st.tRpm;
      st.speedVel = 0;
      st.rpmVel = 0;
      return false;
    }
    return true;
  }

  const profile = DRIVE_PHYSICS_PROFILES[st.mode];
  const kScale = st.flavor === 's2000' ? 1.12 : st.flavor === 'vintage' ? 0.92 : 1.0;
  const trailRate = st.flavor === 's2000' ? 4.6 : st.flavor === 'vintage' ? 4.0 : 4.2;
  const spdK = st.flavor === 'vintage' ? 112 : st.flavor === 's2000' ? 145 : 140;
  const spdD = st.flavor === 'vintage' ? 18.2 : st.flavor === 's2000' ? 23.5 : 23.0;

  const subSteps = rawDt > 0.024 ? 2 : 1;
  const dt = rawDt / subSteps;

  for (let s = 0; s < subSteps; s++) {
    // 1. Shaped Downshift Throttle-Blip Envelope: Fast Attack -> Brief Peak Hang -> Engine-Brake Decay
    let blipOffset = 0;
    if (st.blipDur > 0) {
      st.blipElapsed += dt;
      const u = st.blipElapsed / st.blipDur;
      if (u >= 1) {
        st.blipDur = 0;
      } else {
        const attackEnd = 0.2;
        const holdEnd = attackEnd + st.blipHoldFrac;
        let shape = 0;
        if (u < attackEnd) {
          const p = u / attackEnd;
          shape = 1 - Math.pow(1 - p, 3);
        } else if (u < holdEnd) {
          const p = (u - attackEnd) / Math.max(0.001, st.blipHoldFrac);
          shape = 1 - p * 0.08 + Math.sin(now * 0.095) * 0.025;
        } else {
          const p = (u - holdEnd) / Math.max(0.001, 1 - holdEnd);
          shape = 0.92 * Math.pow(1 - p, 1.85);
        }
        blipOffset = st.blipAmp * shape;
      }
    }

    // 2. Shaped Upshift Clutch-Cut Flywheel Drop Envelope
    let upDropOffset = 0;
    if (st.upDropDur > 0) {
      st.upDropElapsed += dt;
      const u = st.upDropElapsed / st.upDropDur;
      if (u >= 1) {
        st.upDropDur = 0;
      } else {
        const shape = u < 0.28 ? u / 0.28 : Math.pow(1 - (u - 0.28) / 0.72, 1.6);
        upDropOffset = -st.upDropAmp * shape;
      }
    }

    // 3. Off-Throttle Engine-Braking & Exhaust Overrun Burble/Pop Wave
    const decelerating =
      st.tSpeed > 3.5 &&
      st.smoothRpm > 0.2 &&
      (st.rpmDropRate < -0.16 || st.blipDur > 0);
    const targetOverrun = decelerating
      ? clamp((-st.rpmDropRate - 0.1) * 1.15, st.blipDur > 0 ? 0.65 : 0.25, 1)
      : 0;
    st.overrunIntensity += (targetOverrun - st.overrunIntensity) * (1 - Math.exp(-dt * (decelerating ? 9.5 : 5.5)));

    let overrunWave = 0;
    if (st.overrunIntensity > 0.02 && (profile.overrunAmp > 0 || profile.overrunPop > 0)) {
      const rumble = Math.sin(now * 0.056) * profile.overrunAmp;
      const popCarrier = Math.max(0, Math.sin(now * 0.031) * Math.sin(now * 0.077 + 1.15));
      const popBurst = Math.pow(popCarrier, 4) * profile.overrunPop;
      overrunWave = (rumble + popBurst) * st.overrunIntensity;
    }

    // 4. Sawtooth Fuel-Cut Rev-Limiter Bounce at Redline
    const onLimiter = st.tRpm >= profile.limiterThreshold && st.tSpeed > 2 && profile.limiterAmp > 0;
    const limiterBounce = onLimiter
      ? (now % profile.limiterPeriodMs) < profile.limiterPeriodMs * 0.48
        ? profile.limiterAmp * 0.48
        : -profile.limiterAmp
      : 0;

    // 5. Asymmetric 2nd-order Spring-Damper for RPM (with soft redline headroom so blips peak sharply without clipping flat)
    const headroom = Math.max(0.06, 0.96 - st.tRpm);
    const effectiveBlip = Math.min(blipOffset, headroom * 0.88);
    const aimRpm = clamp(st.tRpm + effectiveBlip + upDropOffset + overrunWave + limiterBounce, 0, 0.985);
    const rising = aimRpm >= st.smoothRpm;
    const rpmK = (rising ? profile.rpmKUp : profile.rpmKDown) * kScale;
    const rpmD = (rising ? profile.rpmDUp : profile.rpmDDown) * Math.sqrt(kScale);
    const rpmAcc = (aimRpm - st.smoothRpm) * rpmK - st.rpmVel * rpmD;
    st.rpmVel += rpmAcc * dt;
    st.smoothRpm = clamp(st.smoothRpm + st.rpmVel * dt, 0, 1);

    // 6. Vehicle Speed Momentum (+ Authentic Classic VDO Mechanical Cable Feel)
    let speedNoise = 0;
    if (st.flavor === 'vintage') {
      if (st.tSpeed > 8) {
        speedNoise += Math.sin(now * 0.038) * 0.12;
      }
      if (st.vdoCableDur > 0) {
        st.vdoCableElapsed += dt;
        const u = st.vdoCableElapsed / st.vdoCableDur;
        if (u >= 1) {
          st.vdoCableDur = 0;
        } else {
          // Slight mechanical cable tremor during engine-braking downshift catch (always biased <= 0, never lies upward)
          const fade = 1 - u;
          speedNoise += (Math.sin(now * 0.085) * 0.5 - 0.5) * st.vdoCableAmp * fade;
        }
      }
    }

    const spdAcc = (st.tSpeed + speedNoise - st.smoothSpeed) * spdK - st.speedVel * spdD;
    st.speedVel += spdAcc * dt;
    st.smoothSpeed = Math.max(0, st.smoothSpeed + st.speedVel * dt);

    // 7. Lagging Comet Trail for Glow Needles / VFD Arch
    st.lagRpm += (st.smoothRpm - st.lagRpm) * (1 - Math.exp(-dt * trailRate));
  }

  // Decay rpmDropRate gently when no new target updates arrive
  st.rpmDropRate *= Math.exp(-rawDt * 5.0);

  const onLimiter = st.tRpm >= profile.limiterThreshold && st.tSpeed > 2 && profile.limiterAmp > 0;
  const activeDynamics =
    onLimiter ||
    st.blipDur > 0 ||
    st.upDropDur > 0 ||
    st.vdoCableDur > 0 ||
    st.overrunIntensity > 0.04 ||
    (st.flavor === 'vintage' && st.tSpeed > 8);

  const settled =
    !activeDynamics &&
    Math.abs(st.tSpeed - st.smoothSpeed) < 0.025 &&
    Math.abs(st.speedVel) < 0.04 &&
    Math.abs(st.tRpm - st.smoothRpm) < 0.0008 &&
    Math.abs(st.rpmVel) < 0.004 &&
    Math.abs(st.smoothRpm - st.lagRpm) < 0.0012;

  if (settled) {
    st.smoothSpeed = st.tSpeed;
    st.smoothRpm = st.tRpm;
    st.lagRpm = st.tRpm;
    st.speedVel = 0;
    st.rpmVel = 0;
    st.overrunIntensity = 0;
    return false;
  }
  return true;
}
