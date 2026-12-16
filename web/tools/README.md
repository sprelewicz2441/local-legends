# Brand art

`brandArt.ts` draws the social card (`public/og-image.jpg`) and the app icons (`public/icon-*.png`,
`apple-touch-icon.png`, `favicon-32.png`) with the game's own canvas code (gold crest, Cinzel, night skyline).
`public/favicon.svg` is hand-written to match the crest.

To regenerate: start `npm run dev`, open the app in a browser tab, and in its console run

    const m = await import('/tools/brandArt.ts'); (await m.homeCard()).toDataURL('image/png')

(and `m.icon(512)` etc.), then save the images into `public/`. Sizes: icon-512 and icon-192 and apple-touch-icon are
full-bleed (PWA "maskable" safe); favicon-32 is rounded and `bold`.
