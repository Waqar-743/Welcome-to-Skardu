/** Rectangles of the painted atlas (public/models/trackside/stage.webp, 1024 x 1024). Layout of tools/trackside/atlas.py - change both. */
export interface Rect { u0: number; v0: number; u1: number; v1: number }
const px = (x: number, y: number, w: number, h: number, inset = 2): Rect => ({ u0: (x + inset) / 1024, v0: (y + inset) / 1024, u1: (x + w - inset) / 1024, v1: (y + h - inset) / 1024 });
export const BANNER = { sarfaranga: 0, deosai: 1, tea: 2, fuel: 3, tyres: 4, wool: 5, fruit: 6, guest: 7 } as const;
export const banner = (i: number): Rect => px((i % 2) * 512, Math.floor(i / 2) * 128, 512, 128);
export const SIGN = { crest: 0, ford: 1, hairpin: 2, boulders: 3, mud: 4, washboard: 5, exposed: 6, chevron: 7 } as const;
export const sign = (i: number): Rect => px(i * 128, 512, 128, 128, 3);
export const number = (i: number): Rect => px((i % 8) * 128, 640 + Math.floor(i / 8) * 128, 128, 128, 3);
export const ICON = { checker: 12, fuel: 13, repair: 14, tea: 15 } as const;
const mat = (i: number): Rect => px(i * 128, 896, 128, 128, 4);
export const FLAT: Rect = { u0: 40 / 1024, v0: 940 / 1024, u1: 44 / 1024, v1: 944 / 1024 };
export const CANVAS = mat(1), PLANKS = mat(2), SHEET = mat(3), RUBBER = mat(4), STRAW = mat(5);
export const digit = (d: number): Rect => px(768 + (d % 5) * 51, 896 + Math.floor(d / 5) * 64, 51, 64, 3);
