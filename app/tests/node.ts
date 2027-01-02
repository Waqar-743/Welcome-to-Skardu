import { readFile } from 'node:fs/promises';
import type { MapId } from '../src/core/types.ts';
import { loadGround } from '../src/map/ground.ts';
/** Loads a real map in Node for simulation tests. */
export const nodeGround = (id: MapId) => loadGround(id, async f => { const b = await readFile(new URL(`../public/${f}`, import.meta.url)); return b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength) as ArrayBuffer; });
