// Hybrid WebAudio + authentic MP3 SFX engine for pulse-hud
// - MP3 SFX: puttingseatbelt.mp3 (buckle ON), seatbelt.mp3 (unbuckle OFF), carseatbeltalarm.mp3 (looping unbuckled alarm)
// - Synthesized WebAudio: turn-signal relay click, two-tone driving door-ajar alarm, low fuel ding, aviation stall caution

const SFX_SEATBELT_ON = './sfx/puttingseatbelt.mp3';
const SFX_SEATBELT_OFF = './sfx/seatbelt.mp3';
const SFX_SEATBELT_ALARM = './sfx/carseatbeltalarm.mp3';

let audioCtx: AudioContext | null = null;
let localBeltAudio: HTMLAudioElement | null = null;
let alarmAudio: HTMLAudioElement | null = null;
let previewAudio: HTMLAudioElement | null = null;
let previewTimers: number[] = [];
const peerBeltPool = new Set<HTMLAudioElement>();
const MAX_PEER_CLIPS = 4;

function getCtx(): AudioContext | null {
  if (typeof window === 'undefined') return null;
  if (!audioCtx) {
    const Ctor =
      window.AudioContext ||
      (window as unknown as { webkitAudioContext?: typeof AudioContext }).webkitAudioContext;
    if (!Ctor) return null;
    try {
      audioCtx = new Ctor();
    } catch {
      return null;
    }
  }
  if (audioCtx.state === 'suspended') {
    void audioCtx.resume().catch(() => {});
  }
  return audioCtx;
}

function clampVol(volume: number): number {
  return Math.max(0.02, Math.min(1, Number.isFinite(volume) ? volume : 0.35));
}

function stopAudioEl(el: HTMLAudioElement | null): void {
  if (!el) return;
  try {
    el.pause();
    el.currentTime = 0;
  } catch {
    // ignore media teardown errors
  }
}

/** Mechanical dual-transient automotive turn-signal relay click ("tick" ON / "tock" OFF) */
export function playBlinkerTick(onPhase: boolean, volume = 0.35): void {
  const ctx = getCtx();
  if (!ctx) return;
  const now = ctx.currentTime;
  const vol = clampVol(volume) * 0.24;

  const osc = ctx.createOscillator();
  const gain = ctx.createGain();
  osc.type = 'triangle';
  const startFreq = onPhase ? 1820 : 1420;
  const endFreq = onPhase ? 520 : 390;
  osc.frequency.setValueAtTime(startFreq, now);
  osc.frequency.exponentialRampToValueAtTime(endFreq, now + 0.014);

  gain.gain.setValueAtTime(0.0001, now);
  gain.gain.linearRampToValueAtTime(vol, now + 0.002);
  gain.gain.exponentialRampToValueAtTime(0.0001, now + 0.018);

  osc.connect(gain);
  gain.connect(ctx.destination);
  osc.start(now);
  osc.stop(now + 0.022);
}

/**
 * Play authentic MP3 seatbelt buckle / unbuckle SFX:
 * - buckled=true  -> puttingseatbelt.mp3 (full webbing pull & latch click)
 * - buckled=false -> seatbelt.mp3 (crisp mechanical latch release snap)
 * - peer=true     -> co-occupant inside the same vehicle via OneSync (subtle 0.72x cabin attenuation, non-interrupting pool)
 */
export function playSeatbeltToggle(buckled: boolean, volume = 0.35, peer = false): void {
  if (typeof Audio === 'undefined') return;
  const src = buckled ? SFX_SEATBELT_ON : SFX_SEATBELT_OFF;
  const vol = clampVol(volume) * (peer ? 0.72 : 1.0);

  if (peer) {
    if (peerBeltPool.size >= MAX_PEER_CLIPS) {
      const oldest = peerBeltPool.values().next().value;
      if (oldest) {
        stopAudioEl(oldest);
        peerBeltPool.delete(oldest);
      }
    }
    const el = new Audio(src);
    el.preload = 'auto';
    el.volume = Math.min(1, vol);
    peerBeltPool.add(el);
    const cleanup = () => {
      peerBeltPool.delete(el);
    };
    el.addEventListener('ended', cleanup, { once: true });
    el.addEventListener('error', cleanup, { once: true });
    void el.play().catch(cleanup);
    return;
  }

  stopAudioEl(localBeltAudio);
  const el = new Audio(src);
  el.preload = 'auto';
  el.volume = Math.min(1, vol);
  localBeltAudio = el;
  const cleanup = () => {
    if (localBeltAudio === el) {
      localBeltAudio = null;
    }
  };
  el.addEventListener('ended', cleanup, { once: true });
  el.addEventListener('error', cleanup, { once: true });
  void el.play().catch(cleanup);
}

/**
 * Start or update the real car dashboard seatbelt warning alarm (carseatbeltalarm.mp3, seamless loop).
 * Calling repeatedly with a new volume/urgency adjusts gain smoothly without restarting the audio loop.
 */
export function startSeatbeltAlarm(volume = 0.35, urgent = true): void {
  if (typeof Audio === 'undefined') return;
  const targetVol = Math.min(1, clampVol(volume) * (urgent ? 0.92 : 0.68));

  if (!alarmAudio) {
    alarmAudio = new Audio(SFX_SEATBELT_ALARM);
    alarmAudio.preload = 'auto';
    alarmAudio.loop = true;
  }

  alarmAudio.volume = targetVol;
  if (alarmAudio.paused) {
    try {
      alarmAudio.currentTime = 0;
    } catch {
      // ignore seek before metadata
    }
    void alarmAudio.play().catch(() => {});
  }
}

/** Immediately silence and rewind the looping seatbelt alarm. */
export function stopSeatbeltAlarm(): void {
  stopAudioEl(alarmAudio);
}

/** Immediately stop any in-progress Settings audio sample preview. */
export function stopAudioSamples(): void {
  for (const id of previewTimers) {
    window.clearTimeout(id);
  }
  previewTimers = [];
  stopAudioEl(previewAudio);
  previewAudio = null;
}

/**
 * Distinct modern automotive Door-Ajar Driving Warning Alarm (two-tone alternating high-low chime).
 * Uses D6 (1174.66 Hz) -> A5 (880 Hz) resonant metallic dash gong so it is instantly distinct from carseatbeltalarm.mp3.
 */
export function playDoorOpenAlarm(volume = 0.35): void {
  const ctx = getCtx();
  if (!ctx) return;
  const now = ctx.currentTime;
  const vol = clampVol(volume) * 0.24;

  const lpf = ctx.createBiquadFilter();
  lpf.type = 'lowpass';
  lpf.frequency.setValueAtTime(4800, now);
  lpf.connect(ctx.destination);

  const tones = [
    { freq: 1174.66, offset: 0, dur: 0.135 },
    { freq: 880.0, offset: 0.145, dur: 0.175 },
  ];

  for (const t of tones) {
    const t0 = now + t.offset;
    for (const [type, mult, weight] of [
      ['sine', 1, 1.0],
      ['triangle', 2, 0.26],
      ['sine', 3, 0.08],
    ] as const) {
      const osc = ctx.createOscillator();
      const gain = ctx.createGain();
      osc.type = type;
      osc.frequency.setValueAtTime(t.freq * mult, t0);

      gain.gain.setValueAtTime(0.0001, t0);
      gain.gain.linearRampToValueAtTime(vol * weight, t0 + 0.006);
      gain.gain.setValueAtTime(vol * weight * 0.82, t0 + t.dur * 0.35);
      gain.gain.exponentialRampToValueAtTime(0.0001, t0 + t.dur);

      osc.connect(gain);
      gain.connect(lpf);
      osc.start(t0);
      osc.stop(t0 + t.dur + 0.016);
    }
  }
}

/** Subtle dashboard low-fuel chime (single clean C6 bell) */
export function playLowFuelBeep(volume = 0.35): void {
  const ctx = getCtx();
  if (!ctx) return;
  const now = ctx.currentTime;
  const vol = clampVol(volume) * 0.18;

  const osc = ctx.createOscillator();
  const gain = ctx.createGain();
  osc.type = 'sine';
  osc.frequency.setValueAtTime(1046.5, now);

  gain.gain.setValueAtTime(0.0001, now);
  gain.gain.linearRampToValueAtTime(vol, now + 0.01);
  gain.gain.exponentialRampToValueAtTime(0.0001, now + 0.26);

  osc.connect(gain);
  gain.connect(ctx.destination);
  osc.start(now);
  osc.stop(now + 0.28);
}

/** Crisp cockpit aviation stall caution dual-pulse tone */
export function playStallWarning(volume = 0.35): void {
  const ctx = getCtx();
  if (!ctx) return;
  const now = ctx.currentTime;
  const vol = clampVol(volume) * 0.18;

  for (const offset of [0, 0.14]) {
    const osc = ctx.createOscillator();
    const gain = ctx.createGain();
    osc.type = 'square';
    osc.frequency.setValueAtTime(1380, now + offset);

    gain.gain.setValueAtTime(0.0001, now + offset);
    gain.gain.linearRampToValueAtTime(vol * 0.65, now + offset + 0.008);
    gain.gain.setValueAtTime(vol * 0.65, now + offset + 0.075);
    gain.gain.exponentialRampToValueAtTime(0.0001, now + offset + 0.095);

    osc.connect(gain);
    gain.connect(ctx.destination);
    osc.start(now + offset);
    osc.stop(now + offset + 0.11);
  }
}

export type PulseAudioSample = 'blinker' | 'seatbelt' | 'seatbeltClick' | 'doorOpen' | 'lowFuel' | 'stall';

export function playAudioSample(kind: PulseAudioSample, volume = 0.35): void {
  stopAudioSamples();
  switch (kind) {
    case 'blinker':
      playBlinkerTick(true, volume);
      previewTimers.push(window.setTimeout(() => playBlinkerTick(false, volume), 260));
      break;
    case 'seatbelt': {
      // Audition buckle ON (puttingseatbelt.mp3) followed by a short real alarm preview (carseatbeltalarm.mp3)
      playSeatbeltToggle(true, volume, false);
      previewTimers.push(
        window.setTimeout(() => {
          if (typeof Audio === 'undefined') return;
          const el = new Audio(SFX_SEATBELT_ALARM);
          el.volume = Math.min(1, clampVol(volume) * 0.92);
          previewAudio = el;
          void el.play().catch(() => {});
          previewTimers.push(
            window.setTimeout(() => {
              if (previewAudio === el) {
                stopAudioEl(el);
                previewAudio = null;
              }
            }, 2400)
          );
        }, 3550)
      );
      break;
    }
    case 'seatbeltClick':
      playSeatbeltToggle(true, volume, false);
      break;
    case 'doorOpen':
      playDoorOpenAlarm(volume);
      break;
    case 'lowFuel':
      playLowFuelBeep(volume);
      break;
    case 'stall':
      playStallWarning(volume);
      break;
  }
}
