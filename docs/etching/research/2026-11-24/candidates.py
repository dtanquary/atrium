"""Every candidate of research set A, 2026-11-24 (real etchings; line pattern and ornament; line landscapes, the Moon
and Mars), as bake.py's PICTURES has them: name: file, address, crop as fractions of the file, tone gamma, options.
Imported by nothing but this folder's copy of bake.py: to bake one, copy its entry (and any constant above it) into
bake.py's PICTURES. candidates.md says what each is, its licence as read, which read at which width and what was
dropped; the three contact sheets (etchings.jpg, ornament.jpg, landscapes.jpg) show them, standard on the left and fine
on the right. The files are in /Users/dave/Development/atrium-etching-candidates/2026-11-24/a/ under these names."""
RIJKS = "https://iiif.micr.io/%s/full/max/0/default.jpg"
IA = "https://archive.org/download/%s/page/n%d.jpg"
AIC = "https://www.artic.edu/iiif/2/%s/full/3000,/0/default.jpg"   # 3000 px across is the most the Art Institute's image server gives ("max" is refused)
ERARA = "https://www.e-rara.ch/i3f/v20/%d/full/full/0/default.jpg"

# ---- 1. real etchings and line prints (E1 to E8, then the reserves) ----
ETCH = {
    # Rembrandt at the Rijksmuseum (Public Domain Mark): signatures painted out
    "windmill": ("rijks-RP-P-OB-473.jpg", RIJKS % "IVahi", (0.05, 0.075, 0.955, 0.934), 0.9, dict(lift=0.16, blank=[(0.85, 0.955, 1.0, 1.0)])),
    "shell": ("rijks-RP-P-OB-241.jpg", RIJKS % "vCLZb", (0.0, 0.12, 0.90, 0.85), 1.6,
              dict(lift=0.25, blank=[(0.0, 0.42, 0.025, 0.76), (0.93, 0.72, 1.0, 1.0)])),   # the first state, on bare paper; a plate mark and a scratch painted out
    "sixbridge": ("rijks-RP-P-1961-1115.jpg", RIJKS % "zbfVe", (0.035, 0.07, 0.975, 0.94), 1.0,
                  dict(lift=0.2, blank=[(0.865, 0.94, 1.0, 1.0), (0.2, 0.655, 0.225, 0.735), (0.98, 0.28, 1.0, 0.38)])),   # the distant spire between the two trees painted out
    # at the Art Institute of Chicago (CC0)
    "hog": ("aic-55218.jpg", AIC % "e0db287b-ba02-5db1-204f-357d6c52a971", (0.04, 0.20, 0.965, 0.955), 1.0,
            dict(lift=0.2, flatten="paper", blank=[(0.80, 0.88, 1.0, 1.0)])),   # cut below the head of the man sketched at the top, to make it landscape
    "blacklion": ("aic-138162.jpg", AIC % "ceb5eef8-3774-9375-1d7c-db14e321559b", (0.142, 0.135, 0.86, 0.85), 1.0,
                  dict(lift=0.2, flatten="paper", blank=[(0.90, 0.83, 0.985, 0.885)])),
    "eaglewharf": ("aic-73634.jpg", AIC % "9650b930-a7e7-5487-eeab-0c229c8232c8", (0.092, 0.10, 0.925, 0.895), 1.0, dict(lift=0.2, blank=[(0.49, 0.92, 0.59, 0.97)])),
    "hirschvogel": ("aic-79469.jpg", AIC % "3ece32b8-476a-fde2-41ac-c5644c54d850", (0.01, 0.01, 0.985, 0.985), 1.0, dict(lift=0.2)),
    "bull": ("aic-72.jpg", AIC % "ded2fc0d-564a-670a-178e-5acc0af5d823", (0.045, 0.045, 0.96, 0.895), 2.2,
             dict(lift=0.2, blank=[(0.09, 0.105, 0.275, 0.245), (0.41, 0.753, 0.443, 0.797)])),   # the signature on the wall, and a distant tower on the horizon, painted out
    # reserves
    "thamespolice": ("aic-73639.jpg", AIC % "7ad13f52-2375-05c7-c2f7-4e2ed71fc1d2", (0.105, 0.11, 0.895, 0.89), 1.0, dict(lift=0.2, blank=[(0.83, 0.925, 0.94, 0.975)])),
    "squaretower": ("rijks-RP-P-OB-449.jpg", RIJKS % "suZzT", (0.02, 0.05, 0.975, 0.93), 1.0, dict(lift=0.2, blank=[(0.84, 0.9, 1.0, 1.0)])),
}

# ---- 2. pure line pattern and ornament (P1 to P8, then a reserve and three dropped) ----
# Mori Yuzan, Hamonshu (Kyoto: Yamada Geisodo, 1903), three volumes, Smithsonian Libraries' copy at the Internet Archive: each file is one
# opening (two upright pages, 6167 x 5045) from the volume's JP2 zip, kept in a folder named for the volume; each crop is a landscape
# part of one page, inside its printed frame. `flatten` takes the tan paper out.
def HAMON(vol, leaf): return ("%s/%s_%04d.jp2" % (vol, vol, leaf), "https://archive.org/download/%s/%s_jp2.zip/%s_jp2%%2F%s_%04d.jp2" % (vol, vol, vol, vol, leaf))
V1, V2, V3 = "hamonshuyv1mori", "hamonshuy00mori", "hamonshuyv3mori"
ORNAMENT = {
    "breakers": HAMON(V1, 3) + ((0.067, 0.47, 0.462, 0.792), 1.0, dict(lift=0.25, flatten="paper")),
    "curl": HAMON(V3, 22) + ((0.512, 0.315, 0.912, 0.64), 1.0, dict(lift=0.25, flatten="paper")),
    # Leonhart Fuchs, De historia stirpium (Basel: Isingrin, 1542), the Universitaetsbibliothek Basel's uncoloured copy at e-rara (Public Domain
    # Mark): a landscape part of an upright page; the next leaf's type shows through, which lift drops
    "pepo": ("erara-544410.jpg", ERARA % 544410, (0.05, 0.425, 0.675, 0.752), 0.8, dict(lift=0.4, flatten="paper")),
    "cucumer": ("erara-544408.jpg", ERARA % 544408, (0.09, 0.335, 0.65, 0.628), 0.8, dict(lift=0.4, flatten="paper")),
    "rapids": HAMON(V2, 9) + ((0.06, 0.50, 0.455, 0.825), 1.0, dict(lift=0.25, flatten="paper")),
    "scales": HAMON(V1, 9) + ((0.522, 0.25, 0.922, 0.575), 1.0, dict(lift=0.25, flatten="paper")),
    "swirl": HAMON(V2, 2) + ((0.075, 0.385, 0.443, 0.685), 1.0, dict(lift=0.25, flatten="paper")),
    "spirals": HAMON(V3, 10) + ((0.512, 0.215, 0.915, 0.545), 1.0, dict(lift=0.25, flatten="paper")),
    # a reserve
    "clouds": HAMON(V3, 21) + ((0.045, 0.255, 0.455, 0.589), 1.0, dict(lift=0.25, flatten="paper")),
    # dropped (candidates.md says why)
    "swells": HAMON(V3, 5) + ((0.522, 0.47, 0.928, 0.80), 0.7, dict(lift=0.2, flatten="paper")),
    "stream": HAMON(V2, 23) + ((0.05, 0.47, 0.455, 0.80), 1.0, dict(lift=0.25, flatten="paper")),
    "blackwaves": HAMON(V2, 18) + ((0.515, 0.635, 0.92, 0.915), 1.0, dict(lift=0.25, flatten="paper")),
}

# ---- 3. line landscapes, mountains, the Moon and Mars (L1 to L8, then a reserve and two dropped) ----
DUTTON = "https://archive.org/download/atlasaccompanym00dutt/atlasaccompanym00dutt_jp2.zip/atlasaccompanym00dutt_jp2%%2Fatlasaccompanym00dutt_%04d.jp2"
LAND = {
    # W. H. Holmes's panoramas in Hayden's atlas of Colorado (1877), the two sheets "Panoramic Views": Brigham Young University's copy at the
    # Internet Archive, each leaf's own JPEG (14975 x 10463, 17 MB); each crop is a part of one strip
    "laplata": ("hayden1877-n26.jpg", IA % ("geologicalgeogra00hayd", 26), (0.44, 0.66, 0.68, 0.865), 1.0, dict(lift=0.35)),
    "elk": ("hayden1877-n25.jpg", IA % ("geologicalgeogra00hayd", 25), (0.20, 0.64, 0.42, 0.826), 1.0, dict(lift=0.35)),
    "quartzite": ("hayden1877-n26.jpg", IA % ("geologicalgeogra00hayd", 26), (0.60, 0.39, 0.84, 0.598), 1.0, dict(lift=0.35)),
    # Holmes's panoramas from Point Sublime in Dutton's atlas (USGS, 1882), Smithsonian Libraries' copy at the Internet Archive: a leaf of its
    # JP2 zip (7846 x 4737). Colour lithographs: `flatten` takes the tints out and leaves the drawing. Fine only.
    "sublime_east": ("dutton-0065.jp2", DUTTON % 65, (0.055, 0.17, 0.85, 0.92), 1.0, dict(lift=0.25, flatten="paper")),
    "sublime_west": ("dutton-0073.jp2", DUTTON % 73, (0.20, 0.20, 0.955, 0.922), 1.0, dict(lift=0.25, flatten="paper")),
    # Percival Lowell, Mars (Boston, 1895), "Map of Mars on Mercator's Projection": the Library of Congress's copy at the Internet Archive, where
    # the folded map was scanned as two leaves; each crop is one half. `specks` paints out the reference numerals that stand clear of the canals
    "mars_w": ("lowell1895-n281.jpg", IA % ("mars00lowe_0", 281), (0.065, 0.325, 0.905, 0.70), 1.0, dict(lift=0.3, specks=(450, 120, 2))),
    "mars_e": ("lowell1895-n282.jpg", IA % ("mars00lowe_0", 282), (0.07, 0.245, 0.915, 0.685), 1.0, dict(lift=0.3, specks=(450, 120, 2))),
    # Hevelius, Selenographia (Danzig, 1647), Fig. R, ETH-Bibliothek Zurich's copy at e-rara (Public Domain Mark): the disc from limb to limb,
    # cut above and below. The corners are painted out, where the plate's banners (one a line of a psalm) and winged putti reach in: they are
    # not to come back if the crop is moved. Fine only.
    "moon": ("erara-160563.jpg", ERARA % 160563, (0.228, 0.243, 0.808, 0.797), 1.4,
             dict(lift=0.3, blank=[(0.0, 0.0, 0.059, 0.103), (0.059, 0.0, 0.098, 0.058), (0.891, 0.0, 1.0, 0.05), (0.969, 0.96, 1.0, 1.0)])),
    # a reserve
    "sublime_south": ("dutton-0069.jp2", DUTTON % 69, (0.15, 0.19, 0.95, 0.918), 1.0, dict(lift=0.25, flatten="paper")),
    # dropped (candidates.md says why)
    "moonmap": ("erara-160524.jpg", ERARA % 160524, (0.222, 0.245, 0.803, 0.796), 1.2,
                dict(lift=0.3, blank=[(0.0, 0.0, 0.05, 0.05), (0.955, 0.0, 1.0, 0.07)])),   # Fig. Q, the Moon mapped with the Earth's names
    "matterhorn": ("whymper1900-n116.jpg", IA % ("scramblesamongst00whymuoft", 116), (0.085, 0.08, 0.925, 0.96), 1.5, dict(rot=-90, lift=0.42)),
}
