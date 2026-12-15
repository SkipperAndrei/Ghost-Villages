export const OBIECTIVE_URL = '/mock/obiective.geojson';

export const ROMANIA_CENTER: [number, number] = [25, 45.9];
export const ROMANIA_ZOOM = 6;

export type TipObiectiv = 'sat' | 'conac' | 'biserica';

export const TIPURI: { value: TipObiectiv; label: string; color: string }[] = [
	{ value: 'sat', label: 'Sate', color: '#e11d48' },
	{ value: 'conac', label: 'Conace', color: '#f59e0b' },
	{ value: 'biserica', label: 'Biserici', color: '#3b82f6' }
];