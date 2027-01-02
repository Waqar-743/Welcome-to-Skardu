/** three ships this module without types; only what the parked vehicles use. */
declare module 'three/addons/libs/meshopt_simplifier.module.js' {
  export const MeshoptSimplifier: {
    ready: Promise<void>;
    simplifyWithAttributes(indices: Uint32Array, positions: Float32Array, stride: number, attributes: Float32Array, attributeStride: number, weights: number[], lock: null, targetIndexCount: number, targetError: number, flags: string[]): [Uint32Array, number];
  };
}
