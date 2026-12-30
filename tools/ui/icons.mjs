// node tools/ui/icons.mjs <ImageGen atlas.png> from the checkout, with ffmpeg on PATH.
// Prompt for the built-in ImageGen edit of the first atlas:
// Edit the supplied single 4-column × 3-row rally game sprite atlas. Preserve exactly the same order, twelve separate pictograms, equal spacing, transparent background and bold rounded minimalist flat cream (#fbf1d7) and burnt-orange (#ce5500) silhouettes, no outlines, shadows, gradients, letters or labels. Change only two symbols: row 1 column 2 should be a clear large thick ivory counterclockwise circular retry arrow curling left with a gap, no play sign. Row 3 column 4 should be a single car headlight (D-shaped ivory lamp on right with three parallel bold orange rays shining to left and two small orange rain drops above the rays), not a head strap. Keep all symbols centered in their own cells, with clear transparent gaps, ample outer margins and NO crop. Row one replay, retry, home, resume. Row two horn, keyboard, chase car, steering wheel. Row three bonnet view, mounted onboard camera, drone, headlight in rain. No people, branding or logos.
import { execFileSync } from 'node:child_process'

const keys = 'replay retry home resume horn keyboard view_chase view_cockpit view_bonnet view_onboard view_drone rain_lamps'.split(' ')
const ffmpeg = (args, input) => execFileSync('ffmpeg', ['-v','error','-y',...args], {input, maxBuffer: 8 << 20})
const rgba = ['-f','rawvideo','-pix_fmt','rgba']
const data = ffmpeg(['-i',process.argv[2],...rgba,'-'])
const width = 1448, height = 1086
if (data.length !== width*height*4) throw Error('Expected 1448x1086 sheet')
for (let i=0; i<keys.length; i++) {
    const x = i%4*362, y = Math.floor(i/4)*362
    let left = x+362, right = x, top = y+362, bottom = y
    // Retain the solid part of the generated alpha, removing the diffuse halo.
    for (let py=y; py<y+362; py++) for (let px=x; px<x+362; px++) {
        const pos = (py*width+px)*4
        const alpha = Math.max(0, Math.min(255, (data[pos+3]-235)*16))
        const color = data[pos+1]<155 ? [207,84,0] : [249,241,218]
        data.set([...color,alpha],pos)
        if (!alpha) continue
        left = Math.min(left,px)
        right = Math.max(right,px)
        top = Math.min(top,py)
        bottom = Math.max(bottom,py)
    }
    const w = right-left+1, h = bottom-top+1
    console.log(keys[i],left,top,w,h)
    const icon = Buffer.alloc(362*362*4)
    for (let py=0; py<h; py++) {
        const start = ((top+py)*width+left)*4
        data.copy(icon, ((py+Math.floor((362-h)/2))*362+Math.floor((362-w)/2))*4, start, start+w*4)
    }
    ffmpeg([...rgba,'-s','362x362','-i','-','-vf','scale=96:96:flags=lanczos,format=bgra',
        '-c:v','libwebp','-lossless','1','game/ui/icon_'+keys[i]+'.webp'],icon)
}
