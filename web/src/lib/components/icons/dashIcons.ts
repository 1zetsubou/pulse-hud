import { DASH_ICONS_CAUTION } from './dashIconsCaution';
import { DASH_ICONS_STATUS } from './dashIconsStatus';
import { DASH_ICONS_WARNING, type DashIconEntry, type DashIconTone } from './dashIconsWarning';

export type { DashIconEntry, DashIconTone };

export const DASH_TONE_HEX: Record<DashIconTone, string> = {
  red: '#f05252',
  amber: '#f59e0b',
  green: '#2dd47a',
  blue: '#5b8def',
  white: '#f3f4f6',
};

export const DASH_ICON_OFF_COLOR = 'rgba(255, 255, 255, 0.22)';

/**
 * 92 automotive dashboard telltale icons backed by Material Design Icons
 * (`@mdi/js` by Pictogrammers, Apache-2.0 License).
 */
export const DASH_ICONS = {
  ...DASH_ICONS_WARNING,
  ...DASH_ICONS_CAUTION,
  ...DASH_ICONS_STATUS,
} satisfies Record<string, DashIconEntry>;

export type DashIconName = keyof typeof DASH_ICONS;

export const DASH_ICON_LIST: { name: DashIconName; tone: DashIconTone; label: string; source: string }[] = (
  Object.entries(DASH_ICONS) as [DashIconName, DashIconEntry][]
).map(([name, meta]) => ({
  name,
  tone: meta.tone,
  label: meta.label,
  source: meta.source,
}));
