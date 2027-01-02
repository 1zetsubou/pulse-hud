import {
  COLOR_PALETTES,
  DEFAULT_SETTINGS,
  PLAYER_INFO_ALIGNS,
  PLAYER_INFO_STYLES,
  SPEEDO_MODELS_BY_TYPE,
  SPEEDO_VEHICLE_TYPES,
  STATUS_ORDER,
  WEAPON_STYLES,
  clamp,
  deepClone,
  isSupportedLocale,
  minimapAspect,
} from '$lib/defaults';
import { fetchNui, isFiveM } from '$lib/nui';
import type { ClusterId, HudSettings, IndicatorId, MinimapRect, MinimapShape, MinimapVisibility } from '$lib/types';

const DEV_STORAGE_KEY = 'pulse_hud:dev:layout:v1';
const MAX_HISTORY = 40;

class SettingsStore {
  saved = $state<HudSettings>(deepClone(DEFAULT_SETTINGS));
  draft = $state<HudSettings>(deepClone(DEFAULT_SETTINGS));
  defaultMinimap = $state<MinimapRect>({
    x: DEFAULT_SETTINGS.minimap.x,
    y: DEFAULT_SETTINGS.minimap.y,
    width: DEFAULT_SETTINGS.minimap.width,
    height: DEFAULT_SETTINGS.minimap.height,
  });

  undoStack = $state<HudSettings[]>([]);
  redoStack = $state<HudSettings[]>([]);

  private previewRaf = 0;
  private pendingMinimap: MinimapRect | null = null;

  get active(): HudSettings {
    return this.draft;
  }

  get canUndo(): boolean {
    return this.undoStack.length > 0;
  }

  get canRedo(): boolean {
    return this.redoStack.length > 0;
  }

  pushHistory(snapshot?: HudSettings): void {
    const entry = deepClone(snapshot ?? this.draft);
    const prev = this.undoStack[this.undoStack.length - 1];
    if (prev && JSON.stringify(prev) === JSON.stringify(entry)) return;
    this.undoStack = [...this.undoStack.slice(-(MAX_HISTORY - 1)), entry];
    this.redoStack = [];
  }

  undo(): boolean {
    if (this.undoStack.length === 0) return false;
    const prev = this.undoStack[this.undoStack.length - 1];
    this.undoStack = this.undoStack.slice(0, -1);
    this.redoStack = [...this.redoStack.slice(-(MAX_HISTORY - 1)), deepClone(this.draft)];
    this.draft = deepClone(prev);
    this.queueMinimapPreview();
    return true;
  }

  redo(): boolean {
    if (this.redoStack.length === 0) return false;
    const next = this.redoStack[this.redoStack.length - 1];
    this.redoStack = this.redoStack.slice(0, -1);
    this.undoStack = [...this.undoStack.slice(-(MAX_HISTORY - 1)), deepClone(this.draft)];
    this.draft = deepClone(next);
    this.queueMinimapPreview();
    return true;
  }

  clearHistory(): void {
    this.undoStack = [];
    this.redoStack = [];
  }

  hydrate(incoming: Partial<HudSettings>, defaultMinimap?: MinimapRect): void {
    if (defaultMinimap) {
      this.defaultMinimap = { ...defaultMinimap };
    }
    const merged = deepClone({
      ...DEFAULT_SETTINGS,
      ...incoming,
      clusters: {
        status: { ...DEFAULT_SETTINGS.clusters.status, ...(incoming.clusters?.status ?? {}) },
        mic: { ...DEFAULT_SETTINGS.clusters.mic, ...(incoming.clusters?.mic ?? {}) },
        fuel: { ...DEFAULT_SETTINGS.clusters.fuel, ...(incoming.clusters?.fuel ?? {}) },
        stamina: { ...DEFAULT_SETTINGS.clusters.stamina, ...(incoming.clusters?.stamina ?? {}) },
        speedo: { ...DEFAULT_SETTINGS.clusters.speedo, ...(incoming.clusters?.speedo ?? {}) },
        telemetry: { ...DEFAULT_SETTINGS.clusters.telemetry, ...(incoming.clusters?.telemetry ?? {}) },
        podFuel: { ...DEFAULT_SETTINGS.clusters.podFuel, ...(incoming.clusters?.podFuel ?? {}) },
        podTemp: { ...DEFAULT_SETTINGS.clusters.podTemp, ...(incoming.clusters?.podTemp ?? {}) },
        playerInfo: { ...DEFAULT_SETTINGS.clusters.playerInfo, ...(incoming.clusters?.playerInfo ?? {}) },
        weapon: { ...DEFAULT_SETTINGS.clusters.weapon, ...(incoming.clusters?.weapon ?? {}) },
        compass: { ...DEFAULT_SETTINGS.clusters.compass, ...(incoming.clusters?.compass ?? {}) },
        compassFoot: { ...DEFAULT_SETTINGS.clusters.compassFoot, ...(incoming.clusters?.compassFoot ?? {}) },
      },
      indicators: Object.fromEntries(
        (Object.keys(DEFAULT_SETTINGS.indicators) as IndicatorId[]).map((id) => [
          id,
          { ...DEFAULT_SETTINGS.indicators[id], ...(incoming.indicators?.[id] ?? {}) },
        ])
      ) as HudSettings['indicators'],
      minimap: {
        ...DEFAULT_SETTINGS.minimap,
        ...(incoming.minimap ?? {}),
      },
      speedo: {
        ...DEFAULT_SETTINGS.speedo,
        ...(incoming.speedo ?? {}),
        models: {
          ...DEFAULT_SETTINGS.speedo.models,
          ...(incoming.speedo?.models ?? {}),
        },
        colors: {
          ...DEFAULT_SETTINGS.speedo.colors,
          ...(incoming.speedo?.colors ?? {}),
        },
      },
      playerInfo: {
        ...DEFAULT_SETTINGS.playerInfo,
        ...(incoming.playerInfo ?? {}),
      },
      compassBar: {
        ...DEFAULT_SETTINGS.compassBar,
        ...(incoming.compassBar ?? {}),
      },
      audio: {
        ...DEFAULT_SETTINGS.audio,
        ...(incoming.audio ?? {}),
      },
      vehicleMenu: {
        ...DEFAULT_SETTINGS.vehicleMenu,
        ...(incoming.vehicleMenu ?? {}),
      },
    });
    if (!PLAYER_INFO_STYLES.includes(merged.playerInfo.style)) {
      merged.playerInfo.style = DEFAULT_SETTINGS.playerInfo.style;
    }
    if (!WEAPON_STYLES.includes(merged.playerInfo.weaponStyle)) {
      merged.playerInfo.weaponStyle = DEFAULT_SETTINGS.playerInfo.weaponStyle;
    }
    if (!PLAYER_INFO_ALIGNS.includes(merged.playerInfo.align)) {
      merged.playerInfo.align = DEFAULT_SETTINGS.playerInfo.align;
    }
    const rawDir = merged.clusters.status.direction as string | undefined;
    if (rawDir === 'column' || rawDir === 'grid') {
      merged.clusters.status.direction = 'map';
    } else if (rawDir !== 'row' && rawDir !== 'map') {
      merged.clusters.status.direction = 'row';
    }
    merged.clockMode = merged.clockMode === 'real' ? 'real' : 'game';
    merged.locale = isSupportedLocale(merged.locale) ? merged.locale : 'auto';
    for (const vt of SPEEDO_VEHICLE_TYPES) {
      const allowed = SPEEDO_MODELS_BY_TYPE[vt];
      if (allowed.length > 0 && !allowed.includes(merged.speedo.models[vt])) {
        merged.speedo.models[vt] = DEFAULT_SETTINGS.speedo.models[vt];
      }
    }
    this.saved = deepClone(merged);
    this.draft = deepClone(merged);
  }

  beginEdit(): void {
    this.draft = deepClone(this.saved);
    this.clearHistory();
  }

  cancelEdit(): void {
    this.draft = deepClone(this.saved);
    this.clearHistory();
    this.queueMinimapPreview();
  }

  async commit(): Promise<void> {
    this.clearHistory();
    const res = await fetchNui<{ ok: boolean; settings?: HudSettings }>('saveSettings', {
      settings: deepClone(this.draft),
    });
    if (res?.settings) {
      this.hydrate(res.settings);
    } else {
      this.saved = deepClone(this.draft);
      if (!isFiveM && typeof localStorage !== 'undefined') {
        try {
          localStorage.setItem(DEV_STORAGE_KEY, JSON.stringify(this.saved));
        } catch {
          // ignore quota errors in dev preview
        }
      }
    }
  }

  loadDevStorage(): boolean {
    if (isFiveM || typeof localStorage === 'undefined') return false;
    try {
      const raw = localStorage.getItem(DEV_STORAGE_KEY);
      if (!raw) return false;
      const parsed = JSON.parse(raw) as Partial<HudSettings>;
      if (!parsed || typeof parsed !== 'object') return false;
      this.hydrate(parsed);
      return true;
    } catch {
      return false;
    }
  }

  async resetAll(): Promise<void> {
    this.clearHistory();
    const res = await fetchNui<{ ok: boolean; settings?: HudSettings }>('resetSettings');
    if (res?.settings) {
      this.hydrate(res.settings);
    } else {
      if (!isFiveM && typeof localStorage !== 'undefined') {
        try {
          localStorage.removeItem(DEV_STORAGE_KEY);
        } catch {
          // ignore storage errors in dev preview
        }
      }
      const next = deepClone(DEFAULT_SETTINGS);
      next.minimap.x = this.defaultMinimap.x;
      next.minimap.y = this.defaultMinimap.y;
      next.minimap.width = this.defaultMinimap.width;
      next.minimap.height = this.defaultMinimap.height;
      this.saved = deepClone(next);
      this.draft = deepClone(next);
    }
  }

  setDetached(detached: boolean): void {
    if (this.draft.detached === detached) return;
    this.pushHistory();

    if (detached) {
      // Project each indicator from its current cluster anchor so nothing visually jumps
      const vw = Math.max(window.innerWidth, 1);
      const vh = Math.max(window.innerHeight, 1);
      const status = this.draft.clusters.status;
      const stepPx = (44 + (status.gap ?? 8)) * status.scale;
      const layout = status.direction ?? 'row';
      const isCol = layout === 'map';

      STATUS_ORDER.forEach((id, index) => {
        const colIdx = isCol ? 0 : index;
        const rowIdx = isCol ? index : 0;
        const dxPct = ((colIdx * stepPx) / vw) * 100;
        const dyPct = ((rowIdx * stepPx) / vh) * 100;
        this.draft.indicators[id].x = clamp(Number((status.x + dxPct).toFixed(2)), 0, 96);
        this.draft.indicators[id].y = clamp(Number((status.y + dyPct).toFixed(2)), 0, 96);
      });

      this.draft.indicators.mic.x = this.draft.clusters.mic.x;
      this.draft.indicators.mic.y = this.draft.clusters.mic.y;
      this.draft.indicators.fuel.x = this.draft.clusters.fuel.x;
      this.draft.indicators.fuel.y = this.draft.clusters.fuel.y;
    }

    this.draft.detached = detached;
  }

  updateClusterPosition(id: ClusterId, xPct: number, yPct: number): void {
    this.draft.clusters[id].x = clamp(Number(xPct.toFixed(2)), 0, 98);
    this.draft.clusters[id].y = clamp(Number(yPct.toFixed(2)), 0, 98);
  }

  updateClusterScale(id: ClusterId, scale: number): void {
    this.draft.clusters[id].scale = clamp(Number(scale.toFixed(2)), 0.6, 1.6);
  }

  setPlayerInfoAlign(nextAlign: 'left' | 'center' | 'right'): void {
    const prev = this.draft.playerInfo.align;
    if (prev === nextAlign) return;

    const pi = this.draft.clusters.playerInfo;
    const isCornerDefault =
      (prev === 'right' && pi.x >= 94) ||
      (prev === 'left' && pi.x <= 6) ||
      (prev === 'center' && Math.abs(pi.x - 50) <= 4);

    if (isCornerDefault) {
      pi.x = nextAlign === 'left' ? 2.4 : nextAlign === 'center' ? 50 : 97.6;
    } else {
      const anchorOffset = (a: 'left' | 'center' | 'right') => (a === 'right' ? 18 : a === 'center' ? 9 : 0);
      pi.x = clamp(Number((pi.x - anchorOffset(prev) + anchorOffset(nextAlign)).toFixed(2)), 2, 98);
    }

    const wp = this.draft.clusters.weapon;
    const wpIsDefault =
      Math.abs(wp.x - 97.6) < 0.8 && (Math.abs(wp.y - 12.6) < 0.8 || Math.abs(wp.y - 13.8) < 0.8);
    if (!wpIsDefault) {
      const wpOffset = (a: 'left' | 'center' | 'right') => (a === 'right' ? 10 : a === 'center' ? 5 : 0);
      wp.x = clamp(Number((wp.x - wpOffset(prev) + wpOffset(nextAlign)).toFixed(2)), 2, 98);
    }

    this.draft.playerInfo.align = nextAlign;
  }

  updateIndicatorPosition(id: IndicatorId, xPct: number, yPct: number): void {
    this.draft.indicators[id].x = clamp(Number(xPct.toFixed(2)), 0, 98);
    this.draft.indicators[id].y = clamp(Number(yPct.toFixed(2)), 0, 98);
  }

  /** Disable / hide any HUD widget directly from Layout Editor (synced with real settings & Undo stack). */
  hideWidget(widgetId: string): boolean {
    if (!widgetId) return false;

    if (widgetId === 'minimap') {
      if (this.draft.minimap.visibility === 'hidden') return false;
      this.pushHistory();
      this.draft.minimap.visibility = 'hidden';
      this.queueMinimapPreview();
      return true;
    }

    if (widgetId.startsWith('item:')) {
      const iid = widgetId.slice('item:'.length) as IndicatorId;
      const ind = this.draft.indicators[iid];
      if (!ind || ind.showMode === 'hidden') return false;
      this.pushHistory();
      ind.showMode = 'hidden';
      return true;
    }

    if (widgetId.startsWith('cluster:')) {
      const cid = widgetId.slice('cluster:'.length) as ClusterId;
      switch (cid) {
        case 'status':
          if (this.draft.clusters.status.hidden) return false;
          this.pushHistory();
          this.draft.clusters.status.hidden = true;
          return true;
        case 'mic':
          if (this.draft.indicators.mic.showMode === 'hidden') return false;
          this.pushHistory();
          this.draft.indicators.mic.showMode = 'hidden';
          return true;
        case 'fuel':
          if (this.draft.indicators.fuel.showMode === 'hidden') return false;
          this.pushHistory();
          this.draft.indicators.fuel.showMode = 'hidden';
          return true;
        case 'stamina':
          if (this.draft.indicators.stamina.showMode === 'hidden') return false;
          this.pushHistory();
          this.draft.indicators.stamina.showMode = 'hidden';
          return true;
        case 'speedo':
          if (this.draft.clusters.speedo.hidden) return false;
          this.pushHistory();
          this.draft.clusters.speedo.hidden = true;
          return true;
        case 'telemetry':
          if (!this.draft.speedo.tripPops) return false;
          this.pushHistory();
          this.draft.speedo.tripPops = false;
          return true;
        case 'podFuel':
          if (!this.draft.speedo.showFuel) return false;
          this.pushHistory();
          this.draft.speedo.showFuel = false;
          return true;
        case 'podTemp':
          if (this.draft.clusters.podTemp.hidden) return false;
          this.pushHistory();
          this.draft.clusters.podTemp.hidden = true;
          return true;
        case 'playerInfo':
          if (!this.draft.playerInfo.enabled) return false;
          this.pushHistory();
          this.draft.playerInfo.enabled = false;
          return true;
        case 'weapon':
          if (!this.draft.playerInfo.showWeapon) return false;
          this.pushHistory();
          this.draft.playerInfo.showWeapon = false;
          return true;
        case 'compassFoot': {
          const vis = this.draft.compassBar.visibility;
          const am = this.draft.compassBar.alwaysMode;
          if (vis === 'hidden' || vis === 'vehicle' || (vis === 'always' && am === 'vehicle')) return false;
          this.pushHistory();
          if (vis === 'always' && am === 'auto') {
            this.draft.compassBar.visibility = 'vehicle';
          } else {
            this.draft.compassBar.visibility = 'hidden';
          }
          return true;
        }
        case 'compass': {
          const vis = this.draft.compassBar.visibility;
          const am = this.draft.compassBar.alwaysMode;
          if (vis === 'hidden' || vis === 'foot' || (vis === 'always' && am === 'foot')) return false;
          this.pushHistory();
          if (vis === 'always' && am === 'auto') {
            this.draft.compassBar.visibility = 'foot';
          } else {
            this.draft.compassBar.visibility = 'hidden';
          }
          return true;
        }
      }
    }

    return false;
  }

  /** Re-enable a disabled HUD widget directly from the Layout Editor Hidden drawer. */
  restoreWidget(widgetId: string): boolean {
    if (!widgetId) return false;

    if (widgetId === 'minimap') {
      if (this.draft.minimap.visibility !== 'hidden') return false;
      this.pushHistory();
      this.draft.minimap.visibility = 'always';
      this.queueMinimapPreview();
      return true;
    }

    if (widgetId.startsWith('item:')) {
      const iid = widgetId.slice('item:'.length) as IndicatorId;
      const ind = this.draft.indicators[iid];
      if (!ind || ind.showMode !== 'hidden') return false;
      this.pushHistory();
      ind.showMode = DEFAULT_SETTINGS.indicators[iid].showMode;
      return true;
    }

    if (widgetId.startsWith('cluster:')) {
      const cid = widgetId.slice('cluster:'.length) as ClusterId;
      switch (cid) {
        case 'status':
          if (!this.draft.clusters.status.hidden) return false;
          this.pushHistory();
          this.draft.clusters.status.hidden = false;
          return true;
        case 'mic':
          if (this.draft.indicators.mic.showMode !== 'hidden') return false;
          this.pushHistory();
          this.draft.indicators.mic.showMode = DEFAULT_SETTINGS.indicators.mic.showMode;
          return true;
        case 'fuel':
          if (this.draft.indicators.fuel.showMode !== 'hidden') return false;
          this.pushHistory();
          this.draft.indicators.fuel.showMode = DEFAULT_SETTINGS.indicators.fuel.showMode;
          return true;
        case 'stamina':
          if (this.draft.indicators.stamina.showMode !== 'hidden') return false;
          this.pushHistory();
          this.draft.indicators.stamina.showMode = DEFAULT_SETTINGS.indicators.stamina.showMode;
          return true;
        case 'speedo':
          if (!this.draft.clusters.speedo.hidden) return false;
          this.pushHistory();
          this.draft.clusters.speedo.hidden = false;
          return true;
        case 'telemetry':
          if (this.draft.speedo.tripPops) return false;
          this.pushHistory();
          this.draft.speedo.tripPops = true;
          return true;
        case 'podFuel':
          if (this.draft.speedo.showFuel) return false;
          this.pushHistory();
          this.draft.speedo.showFuel = true;
          return true;
        case 'podTemp':
          if (!this.draft.clusters.podTemp.hidden) return false;
          this.pushHistory();
          this.draft.clusters.podTemp.hidden = false;
          return true;
        case 'playerInfo':
          if (this.draft.playerInfo.enabled) return false;
          this.pushHistory();
          this.draft.playerInfo.enabled = true;
          return true;
        case 'weapon':
          if (this.draft.playerInfo.showWeapon) return false;
          this.pushHistory();
          this.draft.playerInfo.showWeapon = true;
          return true;
        case 'compassFoot': {
          const vis = this.draft.compassBar.visibility;
          const am = this.draft.compassBar.alwaysMode;
          if (vis === 'foot' || (vis === 'always' && am !== 'vehicle')) return false;
          this.pushHistory();
          if (vis === 'hidden') {
            this.draft.compassBar.visibility = 'foot';
          } else {
            this.draft.compassBar.visibility = 'always';
            this.draft.compassBar.alwaysMode = 'auto';
          }
          return true;
        }
        case 'compass': {
          const vis = this.draft.compassBar.visibility;
          const am = this.draft.compassBar.alwaysMode;
          if (vis === 'vehicle' || (vis === 'always' && am !== 'foot')) return false;
          this.pushHistory();
          if (vis === 'hidden') {
            this.draft.compassBar.visibility = 'vehicle';
          } else {
            this.draft.compassBar.visibility = 'always';
            this.draft.compassBar.alwaysMode = 'auto';
          }
          return true;
        }
      }
    }

    return false;
  }

  /** Re-enable all currently disabled HUD widgets in a single undoable step. */
  restoreAllHidden(): void {
    this.pushHistory();
    let minimapChanged = false;
    if (this.draft.minimap.visibility === 'hidden') {
      this.draft.minimap.visibility = 'always';
      minimapChanged = true;
    }
    this.draft.clusters.status.hidden = false;
    this.draft.clusters.speedo.hidden = false;
    this.draft.clusters.podTemp.hidden = false;
    this.draft.speedo.tripPops = true;
    this.draft.speedo.showFuel = true;
    this.draft.playerInfo.enabled = true;
    this.draft.playerInfo.showWeapon = true;
    if (this.draft.compassBar.visibility === 'hidden') {
      this.draft.compassBar.visibility = DEFAULT_SETTINGS.compassBar.visibility;
    }
    (Object.keys(DEFAULT_SETTINGS.indicators) as IndicatorId[]).forEach((id) => {
      if (this.draft.indicators[id].showMode === 'hidden') {
        this.draft.indicators[id].showMode = DEFAULT_SETTINGS.indicators[id].showMode;
      }
    });
    if (minimapChanged) {
      this.queueMinimapPreview();
    }
  }

  applyPalette(paletteId: string): void {
    const palette = COLOR_PALETTES.find((p) => p.id === paletteId);
    if (!palette) return;
    this.draft.accentColor = palette.accent;
    (Object.keys(palette.indicators) as IndicatorId[]).forEach((id) => {
      this.draft.indicators[id].color = palette.indicators[id];
    });
  }

  resetColors(): void {
    this.draft.accentColor = DEFAULT_SETTINGS.accentColor;
    (Object.keys(DEFAULT_SETTINGS.indicators) as IndicatorId[]).forEach((id) => {
      this.draft.indicators[id].color = DEFAULT_SETTINGS.indicators[id].color;
    });
    this.draft.speedo.colors = { ...DEFAULT_SETTINGS.speedo.colors };
  }

  setMinimapShape(shape: MinimapShape): void {
    this.draft.minimap.shape = shape;
    this.updateMinimapRect({});
  }

  setMinimapBorderRadius(borderRadius: number): void {
    this.draft.minimap.borderRadius = clamp(Math.round(borderRadius), 0, 24);
    this.queueMinimapPreview();
  }

  setMinimapVisibility(visibility: MinimapVisibility): void {
    this.draft.minimap.visibility = visibility;
    this.queueMinimapPreview();
  }

  updateMinimapRect(rect: Partial<MinimapRect>): void {
    const vw = Math.max(window.innerWidth, 1);
    const vh = Math.max(window.innerHeight, 1);
    const shape = rect.shape ?? this.draft.minimap.shape ?? 'circle';
    const aspect = minimapAspect(shape);
    const h = clamp(rect.height ?? this.draft.minimap.height, 0.10, 0.32);
    const w = (h * aspect * vh) / vw;
    const x = clamp(rect.x ?? this.draft.minimap.x, 0, Math.max(0, 1 - w));
    const y = clamp(rect.y ?? this.draft.minimap.y, 0, Math.max(0, 1 - h));
    this.draft.minimap.shape = shape;
    this.draft.minimap.width = Number(w.toFixed(4));
    this.draft.minimap.height = Number(h.toFixed(4));
    this.draft.minimap.x = Number(x.toFixed(4));
    this.draft.minimap.y = Number(y.toFixed(4));
    if (rect.borderRadius !== undefined) {
      this.draft.minimap.borderRadius = clamp(Math.round(rect.borderRadius), 0, 24);
    }
    this.draft.minimap.customized = true;
    this.queueMinimapPreview();
  }

  queueMinimapPreview(): void {
    this.pendingMinimap = {
      shape: this.draft.minimap.shape,
      x: this.draft.minimap.x,
      y: this.draft.minimap.y,
      width: this.draft.minimap.width,
      height: this.draft.minimap.height,
      borderRadius: this.draft.minimap.borderRadius,
      visibility: this.draft.minimap.visibility,
    };
    if (this.previewRaf !== 0) return;
    this.previewRaf = requestAnimationFrame(() => {
      this.previewRaf = 0;
      if (!this.pendingMinimap) return;
      const payload = this.pendingMinimap;
      this.pendingMinimap = null;
      void fetchNui('previewMinimap', { ...payload });
    });
  }
}

export const settingsStore = new SettingsStore();
