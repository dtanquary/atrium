"""Turns a picture into the route Etching's stylus takes: one unbroken line, the picture's own outlines first
and then its shading, written as Sources/Atrium/Resources/etching-<name>.route (docs/etching.md has the format).

    python3 bake.py <folder of source pictures> <Resources folder> [name ...] [--fine]

The source pictures are not in the repo: PICTURES gives each one's address, and the file name it is looked for
under. Needs numpy, scipy and Pillow, and clang for route.c. --fine bakes the half-width line (twice the detail)
as etching-<name>-fine.route. A picture in FINE_ONLY is too dense for the standard line and is baked fine only.

A patent's file is one sheet of the Patent Office's PDF, taken out as it is: `pdfimages -png -f 1 -l 1 US0059915.pdf
US0059915-p1` (poppler), then renamed. A Bourgoin plate is the Internet Archive's own JPEG of that leaf. A drawing on
a stained sheet, or a painted leaf, has its paper's tone taken out first (`flatten`).

The grid is the stylus's own: a cell is one step, 1024 x 640 of them to a 16:10 screen (2048 x 1280 fine), and the
line is 1.44 cells wide. Measured on the real toy, a line is about 1/700 of the screen's width.
"""
import ctypes, os, struct, subprocess, sys, tempfile, zlib
import numpy as np
from PIL import Image
from scipy import ndimage as ndi

Image.MAX_IMAGE_PIXELS = None
HERE = os.path.dirname(os.path.abspath(__file__))
ROWS = "--rows" in sys.argv   # the hatching of before 2026-11-24, rows and then columns, as Bourgoin's three (KEPT) still have it

WELLCOME = "https://iiif.wellcomecollection.org/image/%s/full/max/0/default.jpg"
HYDE_PARK = ("https://archive.org/download/McGillLibrary-rbsc_building-erected-hyde-park_folioNA6750L6D71852-21979/rbsc_building-erected-hyde-park_folioNA6750L6D71852"
             "_jp2.zip/rbsc_building-erected-hyde-park_folioNA6750L6D71852_jp2%%2Frbsc_building-erected-hyde-park_folioNA6750L6D71852_%s.jp2")
MADRID = "https://bnedigital.bne.es/bd/es/viewer?id=1354ee8e-5c8d-4f9c-bb4c-6963121b7a7e&page=%d"
RIJKS = "https://iiif.micr.io/%s/full/max/0/default.jpg"
LEVENTHAL = "https://iiif.digitalcommonwealth.org/iiif/2/commonwealth:%s/full/full/0/default.jpg"
IA = "https://archive.org/download/%s/page/n%d.jpg"
AIC = "https://www.artic.edu/iiif/2/%s/full/3000,/0/default.jpg"   # 3000 px across is the most the Art Institute's image server gives ("max" is refused)
ERARA = "https://www.e-rara.ch/i3f/v20/%d/full/full/0/default.jpg"
DUTTON = "https://archive.org/download/atlasaccompanym00dutt/atlasaccompanym00dutt_jp2.zip/atlasaccompanym00dutt_jp2%%2Fatlasaccompanym00dutt_%04d.jp2"
def HAMON(vol, leaf):
    """One opening of Mori Yuzan's Hamonshu at the Internet Archive: the file's name and its address, a leaf of the volume's JP2 zip."""
    return ("%s_%04d.jp2" % (vol, leaf), "https://archive.org/download/%s/%s_jp2.zip/%s_jp2%%2F%s_%04d.jp2" % (vol, vol, vol, vol, leaf))
MARSH = "dinosaursofnort00mars"

PICTURES = {   # name: file, source, crop as fractions of the file, tone gamma, then options (rot, invert, lift, blank, flatten)
    "wave": ("45434-DP130155.jpg", "https://images.metmuseum.org/CRDImages/as/original/DP130155.jpg", (0.0, 0.0, 1.0, 1.0), 1.0, {}),
    "rhinoceros": ("356497-DT241450.jpg", "https://images.metmuseum.org/CRDImages/dp/original/DT241450.jpg", (0.0, 0.104, 1.0, 0.995), 1.0, {}),
    "flea": ("science-hooke-flea-1665-wellcome.jpg", "https://iiif.wellcomecollection.org/image/L0084699/full/max/0/default.jpg", (0.05, 0.04, 0.98, 0.95), 1.2, {}),
    "interlace": ("ornament-bourgoin-entrelacs-1879-gri-n240.png",
                  "https://archive.org/download/gri_33125012261786/gri_33125012261786_jp2.zip/gri_33125012261786_jp2%2Fgri_33125012261786_0240.jp2",
                  (0.10, 0.30, 0.835, 0.72), 1.0, {}),
    "flyer": ("machines-wright-flying-machine-1906-uspto-sheet1.png", "https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/0821393",
              (0.17, 0.215, 0.80, 0.765), 1.0, dict(rot=-90)),
    "mishima": ("56346-DP141065.jpg", "https://images.metmuseum.org/CRDImages/as/original/DP141065.jpg", (0.005, 0.012, 0.985, 0.975), 1.0,
                dict(fine=dict(lift=0.2, flatten="paper"))),   # the fine line on the print flattened: its tree and the land below as outlines, not solid hatching (2026-11-01)
    # the second set, 2026-10-12
    "velocipede": ("US0059915-p1.png", "https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/0059915", (0.16, 0.15, 0.73, 0.42), 1.0, {}),
    "airship": ("US0621195-p1.png", "https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/0621195", (0.15, 0.15, 0.72, 0.87), 1.0,
                dict(rot=-90, blank=[(0.0, 0.55, 0.20, 1.0), (0.0, 0.0, 0.22, 0.27)])),          # the sheet is sideways; signatures painted out
    "polyhedra": ("339008-DP239933.jpg", "https://images.metmuseum.org/CRDImages/dp/original/DP239933.jpg", (0.13, 0.155, 0.90, 0.835), 1.0, {}),
    "kajikazawa": ("56727-DP140973.jpg", "https://images.metmuseum.org/CRDImages/as/original/DP140973.jpg", (0.02, 0.03, 0.975, 0.955), 1.6, {}),
    "stars": ("bourgoin-n244.jpg", "https://archive.org/download/gri_33125012261786/page/n244.jpg", (0.105, 0.475, 0.775, 0.775), 1.0, dict(lift=0.35)),
    "bands": ("bourgoin-n190.jpg", "https://archive.org/download/gri_33125012261786/page/n190.jpg", (0.10, 0.33, 0.77, 0.63), 1.0, dict(lift=0.35)),
    "pontneuf": ("maps-turgot-paris-sheet11-1739-bpl.jpg",
                 "https://upload.wikimedia.org/wikipedia/commons/c/c3/Turgot_map_of_Paris%2C_sheet_11_-_Norman_B._Leventhal_Map_Center.jpg",
                 (0.012, 0.55, 0.348, 0.855), 1.3, {}),
    # the third set, 2026-10-13: old plans and plates
    "rotonda": ("698054-DP109542.jpg", "https://images.metmuseum.org/CRDImages/dp/original/DP109542.jpg", (0.03, 0.604, 0.97, 0.988), 1.0,
                dict(lift=0.2, blank=[(0.36, 0.0, 0.64, 0.17), (0.84, 0.60, 1.0, 0.76)])),       # the lower half of the page; the plan above it is cropped away
    "ant": ("wellcome-L0084697.jpg", WELLCOME % "L0084697", (0.185, 0.03, 0.992, 0.976), 1.6, dict(rot=90, blank=[(0.02, 0.555, 0.065, 0.80)])),
    "fanlight": ("hydepark-0155.jp2", HYDE_PARK % "0155", (0.08, 0.09, 0.985, 0.85), 1.0, {}),
    "crystal": ("hydepark-0074.jp2", HYDE_PARK % "0074", (0.316, 0.122, 0.677, 0.80), 1.0, {}),   # the elevation's middle third
    "stjerneborg": ("tycho-n104.jpg", "https://archive.org/download/gri_tychonisbrah00brah/page/n104.jpg", (0.035, 0.148, 0.893, 0.495), 1.0,
                    dict(lift=0.25)),                                                             # the next page's type shows through the paper
    "telescope": ("wellcome-V0024709.jpg", WELLCOME % "V0024709", (0.03, 0.112, 0.955, 0.95), 1.0,
                  dict(lift=0.15, blank=[(0.0, 0.574, 0.389, 0.678), (0.0, 0.678, 0.365, 0.762), (0.461, 0.574, 1.0, 0.671), (0.488, 0.671, 1.0, 0.762)])),
    "press": ("wellcome-V0023776.jpg", WELLCOME % "V0023776", (0.02, 0.115, 0.955, 0.875), 1.4, dict(blank=[(0.185, 0.17, 0.255, 0.215), (0.762, 0.86, 1.0, 1.0)])),
    "waterworks": ("wellcome-V0023884.jpg", WELLCOME % "V0023884", (0.05, 0.064, 0.93, 0.78), 1.0,
                   dict(blank=[(0.63, 0.275, 0.96, 0.34), (0.245, 0.35, 0.295, 0.385), (0.72, 0.35, 0.77, 0.385)])),
    "steamer": ("wellcome-V0024366.jpg", WELLCOME % "V0024366", (0.12, 0.528, 0.98, 0.912), 1.0,
                dict(blank=[(0.2, 0.0, 0.8, 0.06), (0.375, 0.305, 0.41, 0.355), (0.85, 0.945, 0.96, 0.995)])),   # one figure of the plate's four
    "balloons": ("loc-ppmsca-02501u.tif", "https://cdn.loc.gov/master/pnp/ppmsca/02500/02501u.tif", (0.06, 0.095, 0.89, 0.495), 1.3,
                 dict(lift=0.3, blank=[(0.0, 0.0, 0.215, 0.03), (0.245, 0.0, 0.5, 0.03), (0.66, 0.0, 0.95, 0.055), (0.0, 0.925, 0.55, 1.0)])),   # the top row
    "cayley": ("loc-ppmsca-02521u.tif", "https://cdn.loc.gov/master/pnp/ppmsca/02500/02521u.tif", (0.03, 0.06, 0.95, 0.85), 1.0,
               dict(blank=[(0.62, 0.03, 1.0, 0.085), (0.04, 0.77, 0.07, 0.90)])),
    "roadengine": ("US0549160-p1.png", "https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/0549160", (0.19, 0.225, 0.91, 0.54), 1.0,
                   dict(blank=[(0.50, 0.0, 0.67, 0.09), (0.0, 0.0, 0.5, 0.012)])),
    "draught": ("dimu-architecturan-XL.jpg", "https://ems.dimu.org/image/012uK3KjAwSh?dimension=max", (0.03, 0.10, 0.945, 0.93), 0.6,   # hair-thin lines: darkened to keep them
                dict(blank=[(0.0, 0.25, 0.225, 0.35), (0.0, 0.545, 0.235, 0.65), (0.0, 0.85, 0.25, 0.96), (0.585, 0.04, 0.645, 0.085), (0.89, 0.035, 0.95, 0.08),
                            (0.905, 0.465, 0.96, 0.51), (0.91, 0.755, 0.97, 0.81), (0.915, 0.10, 1.0, 0.27)])),
    "centres": ("wellcome-V0024341.jpg", WELLCOME % "V0024341", (0.03, 0.20, 0.97, 0.93), 1.0,
                dict(blank=[(0.43, 0.235, 0.56, 0.275), (0.23, 0.375, 0.75, 0.475), (0.75, 0.35, 1.0, 0.48), (0.40, 0.49, 0.61, 0.528), (0.44, 0.80, 0.56, 0.84), (0.76, 0.48, 1.0, 0.615)])),
    # and Leonardo and the old machine books. A Science History Institute file is the page's "Full-sized JPG".
    "screw": ("ravaisson2-n340.jpg", "https://archive.org/download/lesmanuscritsdel02lo/page/n340.jpg", (0.31, 0.375, 0.72, 0.565), 1.0,
              dict(lift=0.3, blank=[(0.0, 0.25, 0.21, 0.72), (0.0, 0.80, 1.0, 1.0)], flatten="paper")),
    "bear": ("459184-DP324213.jpg", "https://images.metmuseum.org/CRDImages/rl/original/DP324213.jpg", (0.06, 0.07, 0.94, 0.86), 1.0, dict(lift=0.35, flatten="paper")),
    "wing": ("atlanticus-f858r.jpg", "https://upload.wikimedia.org/wikipedia/commons/8/89/Leonardo_da_Vinci_-_Ambrosiana-Codice-Atlantico-Codex-Atlanticus-f-858-recto.jpg",
             (0.0, 0.0, 0.985, 0.985), 1.0, dict(lift=0.15, flatten="paper")),
    "fountain": ("ramelli-644.jpg", "https://digital.sciencehistory.org/downloads/deriv/d217qp85p/download_full", (0.186, 0.20, 0.855, 0.79), 1.6, dict(lift=0.3)),
    "furnaces": ("agricola-500.jpg", "https://digital.sciencehistory.org/downloads/deriv/kdc86qn/download_full", (0.105, 0.153, 0.682, 0.486), 1.5, {}),
    "peacocks": ("451302-DP369551.jpg", "https://images.metmuseum.org/CRDImages/is/original/DP369551.jpg", (0.07, 0.035, 0.93, 0.407), 1.0,
                 dict(lift=0.2, blank=[(0.0, 0.86, 0.20, 1.0)], flatten="paper")),   # its bottom edge is not to move: under it is a bent crank that, alone, reads as a hooked cross
    "dragon": ("358276-DP108930.jpg", "https://images.metmuseum.org/CRDImages/dp/original/DP108930.jpg", (0.105, 0.035, 0.895, 0.835), 1.0,
               dict(blank=[(0.497, 0.0, 0.522, 1.0), (0.0, 0.0, 0.33, 0.115), (0.74, 0.0, 1.0, 0.135)])),          # two facing pages: the gutter painted out
    # Leonardo's Codex Madrid I (Biblioteca Nacional de España, Mss/8937): each file is that page of BNE's own viewer, downloaded
    # from its panel as a JPEG (1578 x 2174) and renamed by its folio. The blanks paint out the page's writing.
    "spring": ("bne-mss8937-f004r.jpg", MADRID % 20, (0.054, 0.204, 0.951, 0.623), 1.0, dict(lift=0.15, blank=[(0.88, 0.0, 1.0, 1.0)], flatten="through", fine=dict(gamma=1.1))),   # (fine at 1.0 stood still for 3.2 s)
    "fusee": ("bne-mss8937-f016r.jpg", MADRID % 44, (0.044, 0.064, 0.936, 0.482), 1.0, dict(lift=0.15, blank=[(0.0, 0.76, 0.21, 1.0), (0.0, 0.0, 1.0, 0.05)], flatten="through")),
    "twister": ("bne-mss8937-f067v.jpg", MADRID % 131, (0.112, 0.100, 0.888, 0.463), 1.0,
                dict(lift=0.15, blank=[(0.19, 0.0, 0.77, 0.165), (0.0, 0.0, 0.105, 0.21), (0.0, 0.6, 0.11, 1.0), (0.905, 0.27, 1.0, 1.0), (0.78, 0.0, 0.845, 0.16)], flatten="through")),
    "sector": ("bne-mss8937-f030v.jpg", MADRID % 73, (0.029, 0.087, 0.979, 0.521), 1.0, dict(lift=0.15, blank=[(0.1, 0.0, 0.92, 0.205)], flatten="through")),
    "hammers": ("bne-mss8937-f092v.jpg", MADRID % 181, (0.015, 0.036, 0.985, 0.505), 1.0, dict(lift=0.15, blank=[(0.1, 0.80, 0.66, 1.0)], flatten="through")),
    "rack": ("bne-mss8937-f029r.jpg", MADRID % 70, (0.093, 0.219, 0.907, 0.598), 1.0, dict(lift=0.15, blank=[(0.28, 0.0, 0.82, 0.14)], flatten="through")),
    # the fourth set, 2026-11-01 (docs/etching/research/2026-11-01 has every candidate of that round). Art and natural history:
    "venuscomb": ("rijks-RP-P-1992-16.jpg", RIJKS % "MoMvw", (0.03, 0.03, 0.975, 0.885), 1.0, dict(lift=0.15)),
    "seaserpent": ("wellcome-V0021194.jpg", WELLCOME % "V0021194", (0.02, 0.065, 0.912, 0.95), 1.0,
                   dict(lift=0.4, blank=[(0.0, 0.0, 1.0, 0.04), (0.95, 0.0, 1.0, 0.24), (0.92, 0.55, 1.0, 1.0), (0.0, 0.70, 0.04, 1.0), (0.09, 0.74, 0.16, 0.88)])),
    "maze": ("rijks-200458486.jpg", RIJKS % "WBrGk", (0.115, 0.11, 0.90, 0.83), 1.4,
             dict(blank=[(0.128, 0.0, 0.447, 0.075), (0.97, 0.0, 1.0, 0.09), (0.70, 0.055, 0.98, 0.125), (0.86, 0.91, 0.95, 0.955), (0.59, 0.955, 0.85, 1.0),
                         (0.20, 0.37, 0.34, 0.405), (0.245, 0.46, 0.325, 0.50)])),
    "nautilus": ("rijks-RP-P-OB-11.659.jpg", RIJKS % "hvoTh", (0.0, 0.01, 1.0, 0.94), 1.0, dict(lift=0.2, blank=[(0.0, 0.0, 0.04, 1.0), (0.96, 0.0, 1.0, 1.0)])),
    "horseskeleton": ("359031-DP353983.jpg", "https://images.metmuseum.org/CRDImages/dp/original/DP353983.jpg", (0.08, 0.24, 0.95, 0.91), 1.0, dict(lift=0.15)),
    "clams": ("rijks-RP-P-1920-2772.jpg", RIJKS % "AQXHi", (0.07, 0.115, 0.915, 0.86), 1.0, dict(lift=0.2, blank=[(0.09, 0.07, 0.19, 0.20)])),
    "elephant": ("wellcome-V0021192.jpg", WELLCOME % "V0021192", (0.03, 0.0, 0.93, 0.97), 1.0, dict(lift=0.3, blank=[(0.0, 0.8, 0.06, 0.9)])),
    "fujiatsea": ("57793-LC-JIB108_a_b_b_010.jpg", "https://images.metmuseum.org/CRDImages/as/original/LC-JIB108_a_b_b_010.jpg", (0.03, 0.167, 0.948, 0.91), 1.0,
                  dict(lift=0.2, flatten="paper", blank=[(0.42, 0.0, 0.54, 1.0), (0.925, 0.0, 1.0, 0.07)])),   # two pages: the gutter painted out
    # plans and machines. An EPFL book's file is one leaf of its JP2 zip at the Internet Archive, as the Crystal Palace's is.
    "garabit": ("garabit-0034.jp2", "https://archive.org/download/TA624282EIF/TA624282EIF_jp2.zip/TA624282EIF_jp2%2FTA624282EIF_0034.jp2", (0.375, 0.172, 0.685, 0.634), 1.0,
                dict(lift=0.45, flatten="paper", blank=[(0.0, 0.0, 1.0, 0.075), (0.474, 0.20, 0.512, 0.93), (0.395, 0.495, 0.585, 0.556), (0.088, 0.31, 0.103, 0.39),
                     (0.884, 0.29, 0.898, 0.36), (0.10, 0.715, 0.135, 0.75), (0.855, 0.64, 0.887, 0.67), (0.077, 0.69, 0.092, 0.71), (0.435, 0.925, 0.555, 0.95), (0.49, 0.97, 0.51, 1.0)])),
    "crane": ("wellcome-V0024542.jpg", WELLCOME % "V0024542", (0.10, 0.06, 0.90, 0.90), 1.0, dict(lift=0.15, flatten="paper", blank=[(0.33, 0.06, 1.0, 0.25)])),
    "buddicom": ("armengaud-0082.jp2", "https://archive.org/download/CHEPFL_LIPR_AXB233_03/CHEPFL_LIPR_AXB233_03_jp2.zip/CHEPFL_LIPR_AXB233_03_jp2%2FCHEPFL_LIPR_AXB233_03_0082.jp2",
                 (0.15, 0.19, 0.84, 0.848), 1.0,
                 dict(lift=0.15, blank=[(0.0, 0.0, 0.142, 0.242), (0.142, 0.0, 0.16, 0.2), (0.615, 0.26, 0.66, 0.33), (0.655, 0.09, 0.72, 0.13), (0.16, 0.0, 0.66, 0.160),
                                        (0.17, 0.130, 0.35, 0.226), (0.35, 0.0, 0.62, 0.347), (0.63, 0.038, 0.82, 0.110), (0.9, 0.089, 1.0, 0.293)])),   # the plate's Figs. 12 and 9 and its captions painted out
    "plough": ("wellcome-V0024680.jpg", WELLCOME % "V0024680", (0.03, 0.0, 0.968, 0.99), 0.8,
               dict(lift=0.25, flatten="paper", blank=[(0.144, 0.146, 0.501, 0.182), (0.299, 0.318, 0.341, 0.341), (0.0, 0.96, 0.773, 1.0), (0.927, 0.965, 1.0, 1.0),
                                                      (0.0, 0.03, 0.612, 0.062), (0.693, 0.03, 1.0, 0.062)])),   # title, imprint and scale painted out
    "schooner": ("haer-ma1719-sheet02.tif", "https://tile.loc.gov/storage-services/master/pnp/habshaer/ma/ma1700/ma1719/sheet/00002a.tif", (0.055, 0.0, 0.88, 0.98), 0.7,
                 dict(blank=[(0.0, 0.0, 0.403, 0.033), (0.433, 0.0, 1.0, 0.033), (0.0, 0.054, 0.345, 0.159), (0.667, 0.066, 1.0, 0.133), (0.797, 0.155, 1.0, 0.352),
                             (0.342, 0.178, 0.373, 0.217), (0.448, 0.157, 0.479, 0.196), (0.542, 0.259, 0.573, 0.298), (0.729, 0.4, 0.759, 0.439), (0.313, 0.489, 0.344, 0.528),
                             (0.532, 0.629, 0.562, 0.668), (0.782, 0.635, 0.812, 0.674), (0.687, 0.707, 0.717, 0.746)])),   # a 1-bit sheet: darkened to keep its hairlines; title, sail table and numbers painted out
    "allerton": ("aic-215760.jpg", "https://www.artic.edu/iiif/2/ca5a19d3-5175-a64e-09fb-55ec14596718/full/3000,/0/default.jpg", (0.0475, 0.005, 0.845, 0.915), 1.0,
                 dict(lift=0.15, flatten="paper", blank=[(0.486, 0.111, 0.765, 0.223), (0.464, 0.254, 0.599, 0.276), (0.655, 0.225, 0.822, 0.295),
                                                        (0.696, 0.28, 0.742, 0.345), (0.365, 0.0, 0.405, 0.09)])),   # titles, the weathervane (its compass arms make a cross) and the dome's finial painted out
    "neuilly": ("perronet-0117.jp2", "https://archive.org/download/chepfl-lipr-axd-20-01/CHEPFL_LIPR_AXD20_01_jp2.zip/CHEPFL_LIPR_AXD20_01_jp2%2FCHEPFL_LIPR_AXD20_01_0117.jp2",
                (0.2028, 0.14, 0.5156, 0.4225), 1.0,
                dict(blank=[(0.44, 0.0, 1.0, 0.075), (0.0, 0.15, 0.05, 0.22), (0.105, 0.025, 0.152, 0.055), (0.302, 0.025, 0.348, 0.055),
                            (0.437, 0.15, 0.483, 0.178), (0.88, 0.15, 0.926, 0.178), (0.59, 0.255, 0.775, 0.288), (0.474, 0.437, 0.538, 0.466)])),
    "sawmill": ("vanzyl-0182.jp2", "https://archive.org/download/chepfl-lipr-axd-19/CHEPFL_LIPR_AXD19_jp2.zip/CHEPFL_LIPR_AXD19_jp2%2FCHEPFL_LIPR_AXD19_0182.jp2",
                (0.125, 0.135, 0.925, 0.838), 1.0, dict(lift=0.15, flatten="paper", blank=[(0.0, 0.0, 1.0, 0.03)])),   # plate LI: its title painted out
    "holt": ("US0874008-p1.png", "https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/0874008", (0.44, 0.185, 0.93, 0.80), 1.0,
             dict(rot=-90, lift=0.2, blank=[(0.0, 0.7, 0.02, 0.9), (0.32, 0.05, 0.475, 0.14), (0.56, 0.07, 0.61, 0.14), (0.77, 0.615, 0.85, 0.69), (0.64, 0.615, 0.69, 0.655),
                                            (0.49, 0.74, 0.54, 0.775), (0.405, 0.715, 0.43, 0.75), (0.04, 0.7, 0.08, 0.73), (0.3, 0.52, 0.39, 0.58), (0.225, 0.525, 0.26, 0.565),
                                            (0.165, 0.265, 0.2, 0.31)])),   # the sheet is sideways; "Fig. 1", the inventor's line and the reference numerals painted out
    # aircraft and a boat of the Second World War. A design patent's file is its sheet of the Office's PDF, as the airship's is.
    "b17": ("USD097355-p1.png", "https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/D097355", (0.075, 0.205, 0.71, 0.865), 1.0,
            dict(rot=-90, blank=[(0.0, 0.47, 0.14, 1.0), (0.0, 0.88, 0.3, 1.0), (0.83, 0.64, 0.93, 0.80)])),   # nose up; the signatures and "Fig. 1" painted out
    "spitfire": ("naca-spitfire-000.jpg", "https://ntrs.nasa.gov/api/citations/19930092582/downloads/19930092582.pdf", (0.12, 0.497, 0.92, 0.902), 1.0,
                 dict(rot=180, lift=0.2, blank=[(0.0, 0.66, 0.44, 0.84), (0.13, 0.485, 0.31, 0.56), (0.88, 0.0, 0.93, 0.25), (0.03, 0.0, 0.10, 0.25), (0.115, 0.0, 0.15, 0.215),
                                                (0.85, 0.0, 0.885, 0.215)])),   # the PDF's page 24 (pdfimages -j): the plan view, nose up; caption and dimensions painted out
    "p80": ("USD143822-p1.png", "https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/D143822", (0.05, 0.17, 0.84, 0.535), 1.0,
            dict(blank=[(0.325, 0.13, 0.49, 0.215), (0.965, 0.78, 1.0, 0.86)])),   # Fig. 1 alone; its label and a punch hole painted out
    "a20": ("USD128027-p2.png", "https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/D128027", (0.07, 0.145, 0.72, 0.80), 1.0,
            dict(rot=-90, blank=[(0.0, 0.75, 0.068, 1.0), (0.0, 0.63, 0.03, 0.68), (0.24, 0.09, 0.42, 0.2)])),
    "electra": ("USD092654-p2.png", "https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/D092654", (0.22, 0.20, 0.80, 0.80), 1.0,
                dict(rot=-90, blank=[(0.01, 0.21, 0.125, 0.30)])),
    "b24": ("USD129529-p1.png", "https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/D129529", (0.06, 0.14, 0.622, 0.765), 1.0,
            dict(rot=90, blank=[(0.045, 0.52, 0.165, 0.60), (0.0, 0.0, 0.2, 0.025)])),   # nose up; "Figure 1" and the edge of "Figure 2" painted out
    "mtb": ("dimu-mtb1946-bild1.jpg", "https://mm.dimu.org/image/032uK3D2krCA?dimension=max", (0.05, 0.06, 0.662, 0.635), 0.9,   # (0.9 and, fine, 1.0: at 1.0 the standard stylus stood still for 4.2 s)
            dict(lift=0.15, fine=dict(gamma=1.0), blank=[(0.062, 0.532, 0.163, 0.577), (0.76, 0.54, 0.882, 0.612), (0.882, 0.543, 1, 0.62), (0.975, 0.50, 1, 0.525), (0.08, 0.524, 1, 0.545),
                                   (0.965, 0.60, 1, 0.66)])),   # profile over plan; the handwritten notes painted out, and lift drops the fold creases
    # maps. A Kartverket sheet carries a tiny cross for each church: `specks` paints out every small mark standing alone.
    "craterlake": ("lev-4m90fc943.jpg", LEVENTHAL % "4m90fc943", (0.07, 0.225, 0.93, 0.69), 1.65, dict(lift=0.4, fine=dict(gamma=1.5))),   # (at 1.5 the standard stylus stood still for 3.3 s)
    "sognefjord": ("kv-93_amt1_nordre-bergenhus-amt-9-soe_1874.jpg", "https://kartverket.no/historiske/0/93_amt1_nordre-bergenhus-amt-9-soe_1874_jpg300dpi.jpg",
                   (0.105, 0.085, 0.86, 0.645), 1.4, dict(lift=0.2, specks=(400, 150, 2))),
    "iceland": ("lev-ht250b072.jpg", LEVENTHAL % "ht250b072", (0.06, 0.05, 0.95, 0.88), 1.3, dict(lift=0.45, blank=[(0.78, 0.74, 1.0, 0.95), (0.483, 0.0, 0.497, 0.19), (0.483, 0.83, 0.497, 1.0)])),   # the title, and the join of the map's two sheets where it crosses open sea
    "mississippi": ("fisk-22-6.jpg", "https://biotech.law.lsu.edu/climate/mississippi/fisk/plate_22-6.pdf", (0.02, 0.15, 0.72, 0.44), 1.4, dict(lift=0.2)),   # pdfimages -j
    "yosemite": ("lev-4m90fc57z.jpg", (LEVENTHAL % "4m90fc57z").replace("full/full", "full/5125,"), (0.1356, 0.1671, 0.8554, 0.7988), 1.5, dict(lift=0.5, blank=[(0.0, 0.0, 0.105, 0.23)])),   # the title painted out; closer on the valley, and its trails lifted out, from 2026-11-24 (they read as cracks in the paper)
    # the fifth set, 2026-11-01: dinosaurs, and a flying boat. An Internet Archive book's file is its own JPEG of that leaf (IA).
    # Marsh's plates are printed sideways (rot=90); their crops sit inside each plate's ruled frame, below its running head and above its caption.
    # The T. rex skull's file is the figure as embedded in the AMNH digital library's PDF of Osborn's memoir (`pdfimages -j -f 54 -l 54`, the
    # second image on p. 54, the skull in side view), renamed; its blanks paint out the labels, leader lines and rows of foramina dots.
    "rexskull": ("osborn1912-p54.jpg", "https://digitallibrary.amnh.org/server/api/core/bitstreams/c56a5e80-9468-4703-979e-fabbe65344f0/content", (0.0, 0.0, 1.0, 1.0), 1.0,
                 dict(lift=0.3, blank=[(0.072, 0.63, 0.282, 0.6625), (0.282, 0.6275, 0.372, 0.655), (0.212, 0.852, 0.30, 0.90), (0.30, 0.855, 0.40, 0.89),   # the rows of foramina dots
                                       (0.41, 0.835, 0.43, 0.855), (0.45, 0.77, 0.465, 0.79), (0.48, 0.80, 0.495, 0.82), (0.07, 0.565, 0.118, 0.595), (0.25, 0.567, 0.29, 0.592),
                                       (0.41, 0.865, 0.45, 0.89), (0.47, 0.61, 0.51, 0.64), (0.462, 0.672, 0.492, 0.70), (0.535, 0.60, 0.57, 0.63), (0.0, 0.70, 0.10, 0.80),
                                       (0.555, 0.0, 0.645, 0.065), (0.84, 0.0, 1.0, 0.095), (0.48, 0.10, 0.53, 0.14), (0.33, 0.2, 0.40, 0.272), (0.14, 0.30, 0.235, 0.355), (0.17, 0.33, 0.255, 0.375),
                                        (0.03, 0.45, 0.11, 0.49), (0.0, 0.545, 0.06, 0.585), (0.0, 0.70, 0.09, 0.88), (0.07, 0.78, 0.18, 0.84), (0.745, 0.905, 0.85, 1.0), (0.86, 0.85, 1.0, 1.0), (0.91, 0.735, 0.95, 0.78)])),
    "rex": ("osborn1906-n16.jpg", IA % ("bulletin-american-museum-natural-history-22-281-296", 16), (0.085, 0.015, 1.0, 0.905), 0.8,
            dict(lift=0.15, blank=[(0.89, 0.86, 0.99, 0.945), (0.55, 0.90, 0.64, 1.0)], fine=dict(gamma=0.9))),   # the plate's scale and caption cropped away, the man kept;
    # at gamma 0.8 the fine stylus went back along lines for 2.54 s with nothing changing, and at 0.9 the standard one for 3.95
    "stegosaurus": ("marsh-n324.jpg", IA % (MARSH, 324), (0.10, 0.115, 0.94, 0.895), 0.7, dict(rot=90)),
    "triceratops": ("marsh-n400.jpg", IA % (MARSH, 400), (0.10, 0.11, 0.93, 0.89), 0.7, dict(rot=90)),
    "ceratosaurus": ("marsh-n172.jpg", IA % (MARSH, 172), (0.10, 0.10, 0.925, 0.89), 0.7, dict(rot=90, blank=[(0.97, 0.0, 1.0, 1.0)])),
    "brontosaurus": ("marsh-n284.jpg", IA % (MARSH, 284), (0.10, 0.10, 0.935, 0.885), 0.7, dict(rot=90, blank=[(0.85, 0.0, 1.0, 0.04)])),
    "claosaurus": ("marsh-n412.jpg", IA % (MARSH, 412), (0.10, 0.10, 0.93, 0.88), 0.7, dict(rot=90)),
    "iguanodonmarsh": ("marsh-n456.jpg", IA % (MARSH, 456), (0.10, 0.07, 0.92, 0.92), 0.7, dict(rot=90, blank=[(0.92, 0.0, 1.0, 1.0), (0.0, 0.0, 1.0, 0.025)])),
    "iguanodon": ("guide1905-n52.jpg", IA % ("guidetofossilrep8190bmnh", 52), (0.0, 0.275, 0.92, 0.612), 1.0, dict(blank=[(0.54, 0.42, 0.6, 0.5), (0.545, 0.54, 0.58, 0.58), (0.1, 0.0, 0.16, 0.04)])),
    "scelidosaurus": ("guide1905-n50.jpg", IA % ("guidetofossilrep8190bmnh", 50), (0.015, 0.12, 0.97, 0.497), 0.8, dict(lift=0.15, blank=[(0.9, 0.1, 1.0, 0.2)])),
    "cryptocleidus": ("andrews1910-n217.jpg", IA % ("descriptivecatal01brit", 217), (0.145, 0.10, 0.85, 0.93), 0.8, dict(rot=-90, lift=0.2, blank=[(0.45, 0.19, 0.58, 0.25), (0.2, 0.80, 0.87, 0.86), (0.0, 0.0, 0.06, 1.0), (0.0, 0.0, 1.0, 0.02)])),
    "plesiosaurus": ("conybeare1824-n600.jpg", IA % ("per_geological-society-london-trans_transactions-of-the-geological-society_1824_1", 600), (0.035, 0.03, 0.962, 0.86), 1.0, dict(blank=[(0.75, 0.036, 1.0, 0.084), (0.40, 0.0, 0.68, 0.06), (0.44, 0.40, 0.68, 0.455), (0.72, 0.585, 0.97, 0.625), (0.32, 0.935, 0.52, 0.97), (0.69, 0.80, 0.84, 0.84), (0.86, 0.82, 0.99, 0.88), (0.6, 0.95, 0.85, 1.0), (0.985, 0.0, 1.0, 1.0)])),
    "struthiomimus": ("osborn1917-n44.jpg", IA % ("bulletin-american-museum-natural-history-35-733-771", 44), (0.0, 0.065, 1.0, 0.885), 0.8, dict(blank=[(0.62, 0.48, 0.70, 0.52), (0.44, 0.94, 0.52, 0.98), (0.88, 0.48, 0.96, 0.52), (0.76, 0.46, 0.80, 0.50), (0.805, 0.52, 0.85, 1.0), (0.585, 0.80, 0.61, 1.0), (0.585, 0.55, 0.61, 0.70), (0.05, 0.83, 0.09, 1.0), (0.585, 0.0, 0.61, 0.27)])),
    # the PBY Catalina: AN 01-5MA-2 (1945), Figure 1, the front view over the side view; the plan view above, and every dimension, painted out
    # (the page as the Internet Archive has served it since it made the item's images again on 2026-11-18: no copy of the one before is left)
    "pby": ("ia-an015ma2-n11.jpg", "https://archive.org/download/handbook-of-erection-and-maint.-instructions-navy-pby-5/page/n11.jpg", (0.05, 0.505, 0.88, 0.87), 1.0,
            dict(lift=0.25, blank=[(0.46, 0.0, 0.55, 0.025), (0.0, 0.025, 1.0, 0.095), (0.503, 0.0, 0.518, 0.121), (0.03, 0.095, 0.047, 0.232), (0.972, 0.095, 0.99, 0.228), (0.475, 0.095, 0.6, 0.121), (0.618, 0.12, 0.73, 0.168), (0.42, 0.461, 0.61, 0.51), (0.508, 0.461, 0.517, 0.735), (0.2, 0.51, 0.8, 0.553), (0.205, 0.548, 0.372, 0.566), (0.205, 0.566, 0.2145, 0.775), (0.366, 0.566, 0.372, 0.652), (0.4, 0.582, 0.575, 0.608), (0.1, 0.645, 0.318, 0.659), (0.1, 0.659, 0.205, 0.738), (0.1, 0.738, 0.271, 0.746), (0.1, 0.746, 0.205, 0.895), (0.1, 0.86, 0.249, 0.874), (0.1, 0.874, 0.249, 0.905), (0.249, 0.895, 0.257, 0.905), (0.1, 0.905, 0.93, 1.0), (0.205, 0.815, 0.2145, 0.905), (0.508, 0.785, 0.517, 0.822), (0.508, 0.836, 0.517, 0.86), (0.508, 0.868, 0.517, 0.905), (0.59, 0.868, 0.6, 0.905), (0.597, 0.858, 0.93, 0.872), (0.765, 0.548, 0.781, 0.584), (0.79, 0.578, 0.93, 0.594), (0.825, 0.594, 0.93, 0.858), (0.755, 0.772, 0.825, 0.812), (0.725, 0.812, 0.83, 0.862), (0.77, 0.762, 0.778, 0.772), (0.985, 0.87, 1.0, 0.9), (0.0, 0.94, 0.05, 1.0), (0.262, 0.896, 0.275, 0.905), (0.414, 0.896, 0.427, 0.905), (0.443, 0.868, 0.452, 0.905), (0.778, 0.762, 0.8, 0.772)])),
    # ---- the seventeen of 2026-11-24, Dave's picks from three sheets (docs/etching/research/2026-11-24) ----
    # Rembrandt at the Rijksmuseum: signatures painted out
    "windmill": ("rijks-RP-P-OB-473.jpg", RIJKS % "IVahi", (0.05, 0.075, 0.955, 0.928), 0.9, dict(lift=0.16, blank=[(0.85, 0.955, 1.0, 1.0)])),
    "shell": ("rijks-RP-P-OB-241.jpg", RIJKS % "vCLZb", (0.0, 0.12, 0.90, 0.85), 1.6,
              dict(lift=0.25, blank=[(0.0, 0.42, 0.025, 0.76), (0.93, 0.72, 1.0, 1.0)])),   # the first state, on bare paper; a plate mark and a scratch painted out
    "sixbridge": ("rijks-RP-P-1961-1115.jpg", RIJKS % "zbfVe", (0.035, 0.07, 0.975, 0.94), 1.0,
                  dict(lift=0.2, blank=[(0.865, 0.94, 1.0, 1.0), (0.2, 0.655, 0.225, 0.735), (0.447, 0.695, 0.465, 0.722), (0.98, 0.28, 1.0, 0.38)])),   # the distant spire between the two trees, and a far tower right of the bridge, painted out: they are not to come back
    # Whistler's Thames set and Hirschvogel's river, at the Art Institute of Chicago
    "blacklion": ("aic-138162.jpg", AIC % "ceb5eef8-3774-9375-1d7c-db14e321559b", (0.142, 0.135, 0.86, 0.85), 1.0,
                  dict(lift=0.2, flatten="paper", blank=[(0.90, 0.83, 0.985, 0.885), (0.42, 0.0, 1.0, 0.012), (0.97, 0.96, 1.0, 1.0)])),   # the signature, strokes of cloud along the top edge, a dark corner
    "eaglewharf": ("aic-73634.jpg", AIC % "9650b930-a7e7-5487-eeab-0c229c8232c8", (0.092, 0.10, 0.925, 0.895), 1.0, dict(lift=0.2, blank=[(0.49, 0.92, 0.59, 0.97)])),
    "hirschvogel": ("aic-79469.jpg", AIC % "3ece32b8-476a-fde2-41ac-c5644c54d850", (0.022, 0.024, 0.972, 0.972), 1.0,
                    dict(lift=0.2, blank=[(0.008, 0.562, 0.026, 0.625), (0.317, 0.466, 0.337, 0.493)])),   # inside the plate's border line; the far village's steeple at the left, and a small roofed building on the hilltop behind the tree, painted out: they are not to come back
    # Mori Yuzan, Hamonshu (Kyoto: Yamada Geisodo, 1903), Smithsonian Libraries' copy at the Internet Archive: each file is one opening (two
    # upright pages, 6167 x 5045), and each crop a landscape part of one page, inside its printed frame. `flatten` takes the tan paper out.
    "breakers": HAMON("hamonshuyv1mori", 3) + ((0.067, 0.47, 0.462, 0.792), 1.0, dict(lift=0.25, flatten="paper")),
    "curl": HAMON("hamonshuyv3mori", 22) + ((0.512, 0.315, 0.912, 0.64), 1.0, dict(lift=0.25, flatten="paper")),
    "rapids": HAMON("hamonshuy00mori", 9) + ((0.06, 0.50, 0.455, 0.825), 1.0, dict(lift=0.25, flatten="paper")),
    "scales": HAMON("hamonshuyv1mori", 9) + ((0.522, 0.25, 0.922, 0.575), 1.0, dict(lift=0.25, flatten="paper")),
    "spirals": HAMON("hamonshuyv3mori", 10) + ((0.512, 0.215, 0.915, 0.545), 1.0, dict(lift=0.25, flatten="paper")),
    # W. H. Holmes's panoramas in Hayden's atlas of Colorado (1877), the two sheets "Panoramic Views": Brigham Young University's copy at the
    # Internet Archive, each leaf's own JPEG (14975 x 10463, 17 MB); each crop is a part of one strip
    "laplata": ("hayden1877-n26.jpg", IA % ("geologicalgeogra00hayd", 26), (0.44, 0.66, 0.68, 0.865), 1.0, dict(lift=0.35)),
    "elk": ("hayden1877-n25.jpg", IA % ("geologicalgeogra00hayd", 25), (0.20, 0.64, 0.42, 0.826), 1.0, dict(lift=0.35)),
    "quartzite": ("hayden1877-n26.jpg", IA % ("geologicalgeogra00hayd", 26), (0.60, 0.39, 0.84, 0.582), 1.0, dict(lift=0.35)),
    # Holmes's panoramas from Point Sublime in Dutton's atlas of the Grand Canyon (USGS, 1882), Smithsonian Libraries' copy at the Internet
    # Archive: a leaf of its JP2 zip (7846 x 4737). Colour lithographs: `flatten` takes the tints out and leaves the drawing.
    "sublimeeast": ("dutton-0065.jp2", DUTTON % 65, (0.055, 0.17, 0.85, 0.92), 1.0, dict(lift=0.25, flatten="paper")),
    "sublimewest": ("dutton-0073.jp2", DUTTON % 73, (0.20, 0.20, 0.955, 0.922), 1.0, dict(lift=0.25, flatten="paper")),
    # Hevelius, Selenographia (Danzig, 1647), Fig. R, ETH-Bibliothek Zurich's copy at e-rara: the disc from limb to limb, cut above and below.
    # The corners are painted out, where the plate's banners (one a line of a psalm) and winged putti reach in: they are not to come back
    # if the crop is moved.
    "moon": ("erara-160563.jpg", ERARA % 160563, (0.228, 0.243, 0.808, 0.797), 1.4,
             dict(lift=0.3, blank=[(0.0, 0.0, 0.07, 0.115), (0.07, 0.0, 0.09, 0.095), (0.891, 0.0, 1.0, 0.05), (0.935, 0.0, 1.0, 0.10), (0.969, 0.96, 1.0, 1.0)])),
}
FINE_ONLY = {"pontneuf", "fujiatsea", "sawmill", "hirschvogel", "sublimeeast", "sublimewest", "moon"}   # a muddle at the standard line: no standard route is baked, and the app draws it fine whatever Detail says
KEPT = {"interlace", "stars", "bands"}   # Bourgoin's patterns keep their small pale scraps (hatch_layers): without them the stylus no longer goes back along the bands, and their dark line fell from about half to a quarter

class Grid:
    """The stylus's grid: cells across and down, and the bare margin round the picture."""
    def __init__(self, fine): self.w, self.h, self.margin = (2048, 1280, 52) if fine else (1024, 640, 26)

def flattened(path, through, wide=0.04):
    """A manuscript sheet as bare paper and ink, in grey: what a drawing on stained paper, or a painted leaf, needs
    before `darkness` can take one tone as bare screen. The paper's tone is taken channel by channel from the sheet
    itself (the 85th percentile of each neighbourhood `wide` of the sheet's width across, on a copy an eighth the
    size, then blurred by half that), and each channel is divided by it, so stains and the sheet's darker edges come
    out as bare paper. `through` takes the other side's writing out as well: on scans of Leonardo's Codex Madrid it
    shows through more in red than in green (14 to 19% darker than the paper against 6 to 12% on the copies the
    research measured; 10 to 18% against 6 to 14% on the library's own files, which ship), where the ink is 50 to
    85% darker in both, so twice the green less the red keeps the ink and takes most of what shows through away;
    the pictures' `lift` drops the rest."""
    a = np.asarray(Image.open(path).convert("RGB"), np.float32)
    h, w = a.shape[:2]
    small = np.asarray(Image.fromarray(a.astype(np.uint8)).resize((w // 8, h // 8), Image.BOX), np.float32)
    k = max(3, int(wide * w / 8))
    rel = []
    for c in range(3):
        paper = ndi.gaussian_filter(ndi.percentile_filter(small[..., c], 85, size=k), k / 2)
        paper = np.asarray(Image.fromarray(paper).resize((w, h), Image.BILINEAR))
        rel.append(a[..., c] / np.maximum(paper, 1))
    v = 2 * rel[1] - rel[0] if through else (rel[0] + rel[1] + rel[2]) / 3
    return Image.fromarray((np.clip(v, 0, 1) * 255).astype(np.uint8))

def despeckled(im, specks):
    """The sheet with every small dark mark that stands alone painted out as paper: a map's lettering and symbols
    where they stand clear of its coast and relief (a Kartverket sheet's church crosses among them). `specks` is the
    largest mark in the source's pixels, the darkness below which a pixel is ink (0..255), and how many pixels round
    each mark to paint as well."""
    most, ink, grow = specks
    a = np.asarray(im, np.uint8)
    dark = a < ink
    marks, n = ndi.label(dark, np.ones((3, 3)))
    small = (ndi.sum(dark, marks, np.arange(n + 1))[marks] <= most) & dark
    if grow: small = ndi.binary_dilation(small, iterations=grow) & (a < 250)
    out = a.copy(); out[small] = np.percentile(a, 97)
    return Image.fromarray(out)

def darkness(path, grid, crop, gamma=1.0, rot=0, invert=False, lift=0.08, blank=(), flatten=None, specks=None):
    """The picture as darkness (0 bare screen .. 1 solid) on the grid, centred with a margin; and its rect in cells.
    `lift` is the tone taken as bare screen: raised, it drops a plate's faint construction lines. `flatten` takes
    the paper's own tone out of the whole sheet first (`flattened`): "paper", or "through" where the other side's
    writing shows through as well. `specks` paints out the small marks that stand alone (`despeckled`)."""
    im = flattened(path, flatten == "through") if flatten else Image.open(path).convert("L")
    w, h = im.size
    im = im.crop((int(crop[0] * w), int(crop[1] * h), int(crop[2] * w), int(crop[3] * h)))
    if specks: im = despeckled(im, specks)
    if rot: im = im.rotate(rot, expand=True)                    # degrees anticlockwise: a plate printed sideways
    if invert: im = Image.eval(im, lambda v: 255 - v)           # white line on black: draw the line, not the ground
    for x0, y0, x1, y1 in blank:                                # signatures and captions, as fractions of the crop: painted out
        im.paste(255, (int(x0 * im.width), int(y0 * im.height), int(x1 * im.width), int(y1 * im.height)))
    s = min((grid.w - 2 * grid.margin) / im.width, (grid.h - 2 * grid.margin) / im.height)
    pw, ph = int(round(im.width * s)), int(round(im.height * s))
    a = np.asarray(im.resize((pw, ph), Image.BOX), dtype=np.float32)
    hi, lo = np.percentile(a, 97), np.percentile(a, 2)
    d = np.clip((hi - a) / (hi - lo), 0, 1)
    d = np.clip((d - lift) / (1 - lift), 0, 1) ** gamma        # paper tone is bare screen; gamma lightens a dark print
    out = np.zeros((grid.h, grid.w), np.float32)
    x0, y0 = (grid.w - pw) // 2, (grid.h - ph) // 2
    out[y0:y0 + ph, x0:x0 + pw] = d
    return out, (x0, y0, pw, ph)

def thin(m):
    """Zhang and Suen's thinning (CACM 27(3), 1984), then the corners of its staircases taken off."""
    m = m.astype(np.uint8).copy()
    while True:
        changed = False
        for step in (0, 1):
            P = np.pad(m, 1)
            p2, p3, p4, p5 = P[:-2, 1:-1], P[:-2, 2:], P[1:-1, 2:], P[2:, 2:]
            p6, p7, p8, p9 = P[2:, 1:-1], P[2:, :-2], P[1:-1, :-2], P[:-2, :-2]
            seq = [p2, p3, p4, p5, p6, p7, p8, p9, p2]
            B = sum(seq[:8]); A = sum(((seq[i] == 0) & (seq[i + 1] == 1)).astype(np.uint8) for i in range(8))
            c = ((p2 * p4 * p6 == 0) & (p4 * p6 * p8 == 0)) if step == 0 else ((p2 * p4 * p8 == 0) & (p2 * p6 * p8 == 0))
            rm = (m == 1) & (B >= 2) & (B <= 6) & (A == 1) & c
            if rm.any(): m[rm] = 0; changed = True
        if not changed: break
    for a, b, x, y, z in (((-1, 0), (0, 1), (1, 0), (0, -1), (1, -1)), ((0, 1), (1, 0), (-1, 0), (0, -1), (-1, -1)),
                          ((1, 0), (0, -1), (-1, 0), (0, 1), (-1, 1)), ((0, -1), (-1, 0), (1, 0), (0, 1), (1, 1))):
        P = np.pad(m, 1); g = lambda o: P[1 + o[0]:P.shape[0] - 1 + o[0], 1 + o[1]:P.shape[1] - 1 + o[1]]
        m[(m == 1) & (g(a) == 1) & (g(b) == 1) & (g(x) == 0) & (g(y) == 0) & (g(z) == 0)] = 0
    return m.astype(bool)

def line_mask(d, sigma=2.5, k=0.11, floor=0.22, least=12, bold=0.15):
    """The picture's own lines: cells darker than their surroundings, thinned to one cell wide.
    Returns (all lines, the bold ones): bold strokes still stand out after a blur, and are drawn first."""
    ds = ndi.gaussian_filter(d, 0.5)
    m = ((ds - ndi.gaussian_filter(d, sigma)) > k) & (ds > floor)
    sk = thin(m)
    def big(mask, n_):
        lab, n = ndi.label(mask, np.ones((3, 3))); size = ndi.sum(mask, lab, np.arange(n + 1)); return mask & (size[lab] >= n_)
    sk = big(sk, least)
    strong = (ndi.gaussian_filter(d, 1.0) - ndi.gaussian_filter(d, 4.5)) > bold
    major = big(sk & ndi.binary_dilation(sk & strong, np.ones((3, 3)), iterations=4), 30)
    return sk, major

def runs(row):
    """Inclusive (start, end) of each run of True in a 1-D array."""
    e = np.flatnonzero(np.diff(np.concatenate([[0], row.astype(np.int8), [0]])))
    return list(zip(e[::2], e[1::2] - 1))

# tone -> hatching, as the toy's best artists shade: horizontal lines, then vertical, then scraped solid
#   name, (rows or columns), every, offset, darker than
LAYERS = [("H8", 0, 8, 0, 0.20), ("H4", 0, 8, 4, 0.36), ("H2", 0, 4, 2, 0.54),
          ("V4", 1, 4, 0, 0.72), ("V2", 1, 4, 2, 0.84), ("solid", 0, 2, 1, 0.94)]

def hatch_layers(d, rng, cut, jitter=0.03, scraps=False):
    """One mask per layer of hatching, with the zigzag links that join one row's end to the next. `cut` is the
    lines drawn before them, which part one patch of hatching from the next. `scraps` keeps small pale scraps (KEPT)."""
    ds = ndi.gaussian_filter(d, 1.2)
    out = []
    for name, axis, every, off, thr in LAYERS:
        a = ds.T if axis else ds
        m = np.zeros(a.shape, bool)
        idx = np.arange(off, a.shape[0], every)
        t = thr + rng.uniform(-jitter, jitter, len(idx))[:, None]
        sub = a[idx] > t
        sub = ndi.binary_opening(ndi.binary_closing(sub, np.ones((1, 4))), np.ones((1, 5)))   # no gaps under 4, no runs under 5
        m[idx] = sub
        if name in ("H8", "H4", "H2"):                       # zigzag: join overlapping runs of neighbouring rows
            for k in range(len(idx) - 1):
                ya, yb = idx[k], idx[k + 1]; rb = runs(sub[k + 1])
                for (a0, a1) in runs(sub[k]):
                    for (b0, b1) in rb:
                        lo, hi = max(a0, b0), min(a1, b1)
                        if lo <= hi: m[ya:yb + 1, hi if k % 2 == 0 else lo] = True
        out.append(m.T if axis else m)
    if scraps: return out
    # a pale patch, of the two lightest layers together between the lines that part it from the next (side by side,
    # not corner to corner, so it doesn't slip across a line one cell wide), that spans fewer than three of their rows is
    # a scrap, a row or two and an upright between outlines, and goes: a shaded side gets a real patch of hatching or
    # none. Pale is lighter on average than the next layer's threshold: a dark tone cut small by the lines in it stays.
    light = (out[0] | out[1]) & ~cut
    lab, n = ndi.label(light)
    at = np.arange(d.shape[0])[:, None] % 8
    y, x = np.nonzero(light & (out[0] & (at == 0) | out[1] & (at == 4)))   # each layer's own rows, not an upright's cells
    rows = np.bincount(np.unique(lab[y, x] * d.shape[0] + y) // d.shape[0], minlength=n + 1)
    pale = np.r_[False, np.asarray(ndi.mean(ds, lab, np.arange(1, n + 1))) < LAYERS[2][4]]
    scrap = ((rows < 3) & pale)[lab] & light
    return [m & ~scrap if i < 2 else m for i, m in enumerate(out)]

def sheared(a, fall):
    """`a` with each diagonal as a row: row u holds the cells with x + y = u, or, falling, those with x - y + H - 1 = u,
    each at its column x. A step along a row is a diagonal step on the grid."""
    H, W = a.shape
    A = np.zeros((H + W - 1, W), a.dtype)
    for v in range(W): A[v:v + H, v] = a[::-1, v] if fall else a[:, v]
    return A

def unsheared(A, shape, fall):
    H, W = shape
    a = np.zeros(shape, A.dtype)
    for v in range(W): a[:, v] = A[v:v + H, v][::-1] if fall else A[v:v + H, v]
    return a

# tone -> hatching, as an engraver shades: lines rising to the right, closer and closer, then lines falling across them, then solid
#   name, falling, every (in diagonals, each 0.7 of a cell from the next), offset, darker than
DIAGONALS = [("D12", 0, 12, 0, 0.20), ("D6", 0, 12, 6, 0.36), ("D3", 0, 6, 3, 0.52), ("X6", 1, 6, 0, 0.66), ("X3", 1, 6, 3, 0.78)]

def hatch_diagonals(d, rng, cut, keep, jitter=0.03, snap=3):
    """One mask per layer of an engraver's hatching: `hatch_layers`' six depths, laid as diagonals, three sets rising
    to the right, two falling across them, then solid. `cut` is the lines drawn before them: a hatch line that stops
    within `snap` cells of one is carried on to it, so that the stylus gets from one hatch line to the next along the
    outline and leaves no mark of its own; where there is no outline it crosses as a stray mark, which the app rules
    and keeps faint. `keep` is where hatching may go (not inside a stroke, which is filled along its length)."""
    ds = ndi.gaussian_filter(d, 1.2)
    H, W = ds.shape
    out = []
    for name, fall, every, off, thr in DIAGONALS:
        a, line, room = sheared(ds, fall), sheared(cut, fall), sheared(keep, fall)
        m = np.zeros(a.shape, bool)
        idx = np.arange(off, a.shape[0], every)
        t = thr + rng.uniform(-jitter, jitter, len(idx))[:, None]
        sub = (a[idx] > t) & room[idx]
        sub = ndi.binary_opening(ndi.binary_closing(sub, np.ones((1, 4))), np.ones((1, 5)))   # no gaps under 4, no runs under 5
        for k, r in enumerate(idx):                          # carried on to a line just past either end
            for (a0, a1) in runs(sub[k]):
                ahead = np.flatnonzero(line[r, a1 + 1:a1 + 1 + snap]); behind = np.flatnonzero(line[r, max(a0 - snap, 0):a0][::-1])
                if len(ahead): sub[k, a1:a1 + 1 + ahead[0]] = True
                if len(behind): sub[k, a0 - behind[0] - 1:a0 + 1] = True
        m[idx] = sub                                         # (no links from one to the next, as the rows have: they were the brickwork)
        out.append(unsheared(m, ds.shape, fall))
    solid = np.zeros(ds.shape, bool); idx = np.arange(1, H, 2)
    solid[idx] = ndi.binary_opening(ndi.binary_closing((ds[idx] > 0.89) & keep[idx], np.ones((1, 4))), np.ones((1, 5)))
    out.append(solid)
    # the scrap rule, by the diagonals of the two lightest layers that cross a patch of tone: the ground their tone
    # covers, between the lines that part it from the next (a diagonal's cells touch only at their corners, so the
    # hatching itself is no patch)
    light = (out[0] | out[1]) & ~cut
    lab, n = ndi.label(ndi.binary_dilation(light, iterations=4) & ~cut)
    U = np.add.outer(np.arange(H), np.arange(W))
    y, x = np.nonzero(light)
    rows = np.bincount(np.unique(lab[y, x].astype(np.int64) * (H + W) + U[y, x]) // (H + W), minlength=n + 1)
    pale = np.r_[False, np.asarray(ndi.mean(ds, lab, np.arange(1, n + 1))) < 0.52] if n else np.array([False])
    scrap = ((rows < 3) & pale)[lab] & light
    return [m & ~scrap if i < 2 else m for i, m in enumerate(out)]

def stroke_mask(d, sigma=2.5, k=0.11, floor=0.22):
    """Where the picture is darker than its surroundings, as `line_mask` has it before thinning: its strokes, whole."""
    ds = ndi.gaussian_filter(d, 0.5)
    return ((ds - ndi.gaussian_filter(d, sigma)) > k) & (ds > floor)

def unspecked(ink, most, ratio=0.25, reach=48):
    """`ink` less its specks: small pieces that stand far from the picture for what they hold. Pieces of `most` cells or
    fewer are gathered into clusters of those within `reach` cells of each other (a broken line's dashes are one
    cluster), and a cluster goes if its ink is under `ratio` of its distance from the nearest larger piece: the stray
    mark that reached it would have been four times what it reached."""
    lab, n = ndi.label(ink, np.ones((3, 3)))
    if n < 2: return ink
    size = ndi.sum(ink, lab, np.arange(n + 1))
    small = ink & (size[lab] <= most)
    if not small.any() or small.sum() == ink.sum(): return ink
    far = ndi.distance_transform_edt(~(ink & ~small))
    clusters, m = ndi.label(ndi.distance_transform_edt(~small) <= reach / 2)
    clusters = clusters * small
    held = ndi.sum(small, clusters, np.arange(m + 1)); near = ndi.minimum(far, clusters, np.arange(m + 1))
    gone = (held < ratio * near) & (held <= 4 * most); gone[0] = False
    return ink & ~gone[clusters]

def wanted(d, rect, seed=1, scraps=False):
    """The grid of wanted ink as tiers (0 bare; drawn in order 1, 2, ...): a frame and the bold lines, the other
    lines, then each depth of shading over the whole picture. And the cell the stylus starts on."""
    rng = np.random.default_rng(seed)
    tier = np.zeros(d.shape, np.uint8)
    x0, y0, pw, ph = rect
    frame = np.zeros(d.shape, bool); o = 6                         # a frame first, as a way round the picture
    frame[y0 - o, x0 - o:x0 + pw + o] = frame[y0 + ph + o - 1, x0 - o:x0 + pw + o] = True
    frame[y0 - o:y0 + ph + o, x0 - o] = frame[y0 - o:y0 + ph + o, x0 + pw + o - 1] = True
    lines, major = line_mask(d)
    if scraps or ROWS:                                               # Bourgoin's three, and the routes as they were
        body = np.zeros(d.shape, bool)
        layers = hatch_layers(d, rng, lines | frame, scraps=scraps)
    else:
        strokes = stroke_mask(d)
        body = strokes & (ndi.distance_transform_edt(strokes) >= 1.5) & ~lines   # the inside of a stroke three cells wide or more: filled along its length
        layers = hatch_diagonals(d, rng, lines | frame, ~strokes)
    last = 3 + len(layers)
    tier[lines | body] = 2
    tier[major | frame] = 1
    first = lines | frame
    lab, n = ndi.label(first, np.ones((3, 3)))
    size = ndi.sum(first, lab, np.arange(n + 1))
    tier[first & (size[lab] < 60)] = last                           # small islands wait: later shading often reaches them
    for i, m in enumerate(layers):
        tier[m & (tier == 0)] = 3 + i
    if not (scraps or ROWS):
        inside = np.zeros(d.shape, bool); inside[y0:y0 + ph, x0:x0 + pw] = True
        keep = unspecked((tier > 0) & inside, 80 if d.shape[1] > 1500 else 40, reach=48 if d.shape[1] > 1500 else 24)
        tier[inside & ~keep] = 0
    return tier, (y0 + ph + o - 1) * d.shape[1] + x0 - o            # starting at the frame's lower left corner

def route(tier, start, bridge=20):
    """The stylus's cells in order, and how it came to each: 0 drawing, 1 back along its own line, 2 a stray mark."""
    lib = os.path.join(tempfile.gettempdir(), "etching-route.dylib")
    subprocess.check_call(["clang", "-O2", "-shared", "-o", lib, os.path.join(HERE, "route.c")])
    C = ctypes.CDLL(lib); p = ctypes.c_void_p
    C.route.restype = ctypes.c_long
    C.route.argtypes = [p, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_int, p, p, ctypes.c_long, p]
    cap = int(tier.astype(bool).sum()) * 12 + 1_000_000
    out = np.zeros(cap, np.int32); kind = np.zeros(cap, np.uint8); drawn = np.zeros(tier.size, np.uint8)
    t = np.ascontiguousarray(tier, np.uint8); h, w = tier.shape
    n = C.route(t.ctypes.data_as(p), w, h, int(tier.max()), int(start), bridge, out.ctypes.data_as(p), kind.ctypes.data_as(p), cap, drawn.ctypes.data_as(p))
    assert n > 0, "route: out of room"
    assert drawn.reshape(tier.shape)[tier > 0].all(), "route: ink left undrawn"
    return out[:n].copy(), kind[:n].copy()

DIRS = [(1, 0), (0, 1), (-1, 0), (0, -1), (1, 1), (-1, 1), (-1, -1), (1, -1)]
HASTE = 8   # how many times faster the stylus goes back along a line than it draws (LineRoute.haste)

def strays(cells, kind, grid, rect):
    """The steps along stray marks, as runs (first step, steps, whether a way to the frame), and the cells of each
    sort. A stray mark is the line the stylus leaves crossing bare screen; a step is along one if it begins or ends
    on a cell a stray mark drew, so going back along it counts, and its last step onto ink. Marks that touch are one
    mark, and one with any cell outside the picture's rect is a way to the frame the route begins with: the app
    draws no frame, so it draws none of that mark either, and keeps every other stray mark pale."""
    x0, y0, pw, ph = rect
    stray = np.zeros(grid.w * grid.h, bool); stray[cells[kind == 2]] = True
    marks, n = ndi.label(stray.reshape(grid.h, grid.w), np.ones((3, 3)))
    outside = np.ones((grid.h, grid.w), bool); outside[y0:y0 + ph, x0:x0 + pw] = False
    framed = np.zeros(n + 1, np.uint8); framed[np.unique(marks[outside & (marks > 0)])] = 1
    cell = np.where(marks > 0, 1 + framed[marks], 0).ravel()            # 0 ink or bare, 1 a stray mark in the picture, 2 a way to the frame
    step = np.maximum(cell[cells[:-1]], cell[cells[1:]])                # of step i + 1, which goes from cell i to cell i + 1
    edge = np.flatnonzero(np.r_[1, np.diff(step) != 0, 1])
    runs = [(int(a) + 1, int(b - a), bool(step[a] == 2)) for a, b in zip(edge[:-1], edge[1:]) if step[a]]
    return runs, int((cell == 1).sum()), int((cell == 2).sum())

def tail(marks):
    """The stray marks' runs of steps (`strays`) as bytes: their deflated length, then, deflated, two numbers to a
    run, the steps since the last run ended and its steps times two, plus one for a way to the frame, each seven bits
    to a byte, low first, the top bit set on all but the last byte."""
    out, end = bytearray(), 0
    for first, count, framed in marks:
        for n in (first - end, count * 2 + framed):
            while n >= 128: out.append(n & 127 | 128); n >>= 7
            out.append(n)
        end = first + count
    packed = zlib.compressobj(9, zlib.DEFLATED, -15); body = packed.compress(bytes(out)) + packed.flush()
    return struct.pack("<I", len(body)) + body

def pack(cells, kind, grid, rect, marks=()):
    """The route as bytes. Each run of steps one way is a byte: bit 7 set while the stylus goes back along its own
    line, bits 6-4 the direction (DIRS), bits 3-0 the run's length less one. The runs are deflated; before them:
    "LRT1", the grid's width and height, the picture's rect, the start cell, the number of steps, the route's clock
    (cells of drawing, going back counting an eighth), and the deflated length. After them, the stray marks
    (`tail`)."""
    x, y = cells % grid.w, cells // grid.w
    dx, dy = np.diff(x), np.diff(y)
    code = np.array([DIRS.index((int(a), int(b))) for a, b in zip(dx, dy)], np.uint8) << 4 | (kind[1:] == 1).astype(np.uint8) << 7
    edge = np.flatnonzero(np.r_[1, np.diff(code) != 0, 1])
    out = bytearray()
    for a, b in zip(edge[:-1], edge[1:]):
        n = int(b - a)
        while n > 0: out.append(int(code[a]) | (min(n, 16) - 1)); n -= 16
    # the clock, as the app works it out: positions eased by one step, a step going back taking an eighth of the time
    fx, fy = x + 0.5, y + 0.5
    for v in (fx, fy): v[1:-1] = (v[:-2] + 2 * v[1:-1] + v[2:]) / 4
    seg = np.hypot(np.diff(fx), np.diff(fy))
    clock = float(np.where(kind[1:] == 1, seg / HASTE, seg).sum())
    packed = zlib.compressobj(9, zlib.DEFLATED, -15); body = packed.compress(bytes(out)) + packed.flush()
    head = b"LRT1" + struct.pack("<8HIfI", grid.w, grid.h, *rect, int(x[0]), int(y[0]), len(cells) - 1, clock, len(body))
    return head + body + tail(marks), len(out), clock

def proved(path):
    """Stops a bake from a file that is not the one the shipped route came from: its SHA-256 has to be the one
    sources.sha256, beside this script, lists for its name. A file not listed (a new picture's) is let through."""
    import hashlib
    listed = dict(line.split()[::-1] for line in open(os.path.join(HERE, "sources.sha256")) if line.strip())
    name = os.path.basename(path)
    if name in listed:
        assert hashlib.sha256(open(path, "rb").read()).hexdigest() == listed[name], f"{name} is not the file sources.sha256 lists"

def check():
    """`bake.py --check`: the scrap rule in hatch_layers, on a made-up picture. Between two lines, a pale band one row
    of hatching tall goes, a dark band as small keeps its light rows, and a pale band four rows tall stays."""
    d = np.zeros((100, 160)); cut = np.zeros(d.shape, bool)
    cut[[12, 20, 40, 80], :] = True
    d[13:20, :60] = 0.3; d[13:20, 100:] = 0.7; d[41:80, :60] = 0.3
    light = np.logical_or(*hatch_layers(d, np.random.default_rng(1), cut)[:2])
    assert not light[13:20, :60].any() and light[13:20, 100:].any() and light[41:80, :60].sum() > 200, "hatch_layers: the scrap rule"
    # the engraver's hatching: a mid tone is lines rising to the right, a dark one has lines falling across them, none
    # is inside a stroke, and a hatch line that stops two cells short of an outline is carried on to it
    d = np.zeros((120, 200)); d[20:100, 20:90] = 0.4; d[20:100, 110:180] = 0.8
    cut = np.zeros(d.shape, bool); cut[20:100, 92] = True
    keep = np.ones(d.shape, bool); keep[40:60, :] = False
    layers = hatch_diagonals(d, np.random.default_rng(1), cut, keep)
    rising, falling = layers[0] | layers[1] | layers[2], layers[3] | layers[4]
    y, x = np.nonzero(rising[25:95, 25:85])
    assert len(x) > 200 and not falling[25:95, 25:85].any() and falling[25:95, 115:175].sum() > 200, "hatch_diagonals: tone to layers"
    assert not (rising | falling)[42:58, :].any() and rising[62:98, 91].any(), "hatch_diagonals: strokes kept clear, and lines carried to an outline"
    # specks: a speck far from the picture goes, a row of dashes that starts beside it stays, and so does a piece of any size
    ink = np.zeros((200, 400), bool); ink[20:180, 20:120] = True
    ink[100, 300:306] = True                                   # six cells, 180 away
    for k in range(6): ink[40, 124 + k * 30:140 + k * 30] = True   # dashes of 16 cells, 14 apart, from beside the picture
    ink[150:170, 300:330] = True                               # a far piece of 600 cells
    kept = unspecked(ink, 80)
    assert not kept[100, 300:306].any() and kept[40, 124:290].sum() == 96 and kept[150:170, 300:330].all() and kept[20:180, 20:120].all(), "unspecked"
    print("bake.py: checked")

if __name__ == "__main__":
    if "--check" in sys.argv: check(); sys.exit()
    args = [a for a in sys.argv[1:] if a not in ("--fine", "--rows")]; fine = "--fine" in sys.argv
    src, dst, names = args[0], args[1], args[2:] or list(PICTURES)
    grid = Grid(fine)
    for name in names:
        if name in FINE_ONLY and not fine: print(f"{name}: fine only, skipped"); continue
        file, _, crop, gamma, more = PICTURES[name]
        proved(os.path.join(src, file))
        more = dict(more); over = more.pop("fine", {})   # an entry's `fine`: its options (and gamma) for the fine line alone
        if fine: more.update(over)
        gamma = more.pop("gamma", gamma)
        d, rect = darkness(os.path.join(src, file), grid, crop, gamma, **more)
        tier, start = wanted(d, rect, scraps=name in KEPT)
        cells, kind = route(tier, start)
        assert not (kind[1:] == 3).any(), "the line lifted"
        marks, inside, framed = strays(cells, kind, grid, rect)
        data, nruns, clock = pack(cells, kind, grid, rect, marks)
        out = os.path.join(dst, f"etching-{name}{'-fine' if fine else ''}.route")
        open(out, "wb").write(data)
        print(f"{os.path.basename(out)}: {len(cells) - 1} steps in {nruns} runs, {len(data)} bytes; clock {clock:.1f} cells = "
              f"{clock / grid.w * 40 / 60:.0f} min at 1/40 of the width a second; {inside} cells of stray marks in the picture "
              f"and {framed} of ways to the frame, in {len(marks)} runs of steps; picture at {rect}")
