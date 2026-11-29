// Generates the PWA icons (PNG) and the SVG favicon from the shapes below. No fonts, no external assets.
// Usage: NODE_PATH=/opt/npm-tools/node_modules node script/generate_icons.mjs
// Motif: a bold "L" and an underscore gap ("L_cke"), white on the primary blue of tokens.css (contrast 7.8:1).
import { createRequire } from "node:module"
import { writeFileSync, mkdirSync } from "node:fs"
const require = createRequire(import.meta.url)
const sharp = require("sharp")

const BLUE = "#1C4EA6"
const SOFT = "#E6EEFB"

// Artwork on a 512 grid, centred around (256, 256).
const art = `
  <rect x="118" y="104" width="68" height="264" rx="14" fill="#fff"/>
  <rect x="118" y="304" width="150" height="64" rx="14" fill="#fff"/>
  <rect x="300" y="176" width="100" height="120" rx="14" fill="${SOFT}" opacity="0.28"/>
  <rect x="300" y="304" width="100" height="64" rx="14" fill="#fff"/>`

const svg = ({ rounded, scale = 1 }) => `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512" width="512" height="512">
  <rect width="512" height="512" ${rounded ? 'rx="112"' : ""} fill="${BLUE}"/>
  <g transform="translate(256 256) scale(${scale}) translate(-259 -236)">${art}</g>
</svg>
`

mkdirSync("public/icons", { recursive: true })
const any = svg({ rounded: true })
const maskable = svg({ rounded: false, scale: 0.72 })
const apple = svg({ rounded: false, scale: 0.86 })

writeFileSync("public/icon.svg", any)
writeFileSync("public/icons/icon.svg", any)
writeFileSync("public/icons/maskable.svg", maskable)

const png = async (source, size, file) => {
  await sharp(Buffer.from(source), { density: 384 }).resize(size, size).png({ compressionLevel: 9 }).toFile(file)
  console.log("wrote", file)
}
await png(any, 512, "public/icon.png")
await png(any, 192, "public/icons/icon-192.png")
await png(any, 512, "public/icons/icon-512.png")
await png(maskable, 512, "public/icons/maskable-512.png")
await png(apple, 180, "public/icons/apple-touch-icon.png")
await png(any, 32, "public/icons/favicon-32.png")
