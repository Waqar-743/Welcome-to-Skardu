import { type IUniform, Mesh, NoBlending, OrthographicCamera, PlaneGeometry, Scene, ShaderMaterial, type WebGLRenderer, type WebGLRenderTarget } from 'three';
/** Runs a fragment shader over a whole target, in strips when the work is heavy, so no single frame blocks the graphics chip. */
export class ScreenPass {
  readonly material: ShaderMaterial; private readonly scene = new Scene(); private readonly camera = new OrthographicCamera(-1, 1, 1, -1, 0, 1);
  constructor(fragmentShader: string, uniforms: Record<string, IUniform>, defines: Record<string, string | number> = {}) {
    this.material = new ShaderMaterial({ vertexShader: 'varying vec2 vUv; void main() { vUv = uv; gl_Position = vec4(position.xy, 0., 1.); }', fragmentShader, uniforms, defines, depthTest: false, depthWrite: false, blending: NoBlending, fog: false, toneMapped: false });
    const m = new Mesh(new PlaneGeometry(2, 2), this.material); m.frustumCulled = false; this.scene.add(m);
  }
  render(r: WebGLRenderer, target: WebGLRenderTarget | null): void { const old = r.getRenderTarget(); r.setRenderTarget(target); r.render(this.scene, this.camera); r.setRenderTarget(old); }
  async strips(r: WebGLRenderer, target: WebGLRenderTarget, count: number): Promise<void> {
    const mips = target.texture.generateMipmaps; target.scissorTest = true; r.autoClear = false;
    for (let i = 0; i < count; i++) {
      const a = Math.floor(target.height * i / count), b = Math.floor(target.height * (i + 1) / count); target.scissor.set(0, a, target.width, b - a); target.texture.generateMipmaps = mips && i === count - 1; this.render(r, target);
      const gl = r.getContext() as WebGL2RenderingContext, sync = gl.fenceSync(gl.SYNC_GPU_COMMANDS_COMPLETE, 0)!; gl.flush();
      while (gl.clientWaitSync(sync, 0, 0) === gl.TIMEOUT_EXPIRED) await new Promise(k => setTimeout(k, 2)); gl.deleteSync(sync);
    }
    target.scissorTest = false; r.autoClear = true;
  }
  dispose(): void { this.material.dispose(); }
}
