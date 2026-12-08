"""Space Tour's deep-space views: nebulae, star clusters, dying stars, galaxies, deep fields and the two black holes ever
imaged. Cut by ../solar-system/prep.py with TOUR=deep; see ../space-tour.md and ../deep-space.md for what the keys mean. `body` is the
object the tour moves between; `group` is what Settings → Show holds it on. Each object's views in the order the tour
shows them, best first. Real photos only: no artist's impressions, simulations or catalogue maps."""

HEADER = """# Space Tour's deep-space views, cut by docs/solar-system/prep.py (TOUR=deep) from these originals. Public domain, CC BY or
# CC BY-SA; CC BY and CC BY-SA require this attribution. file\tbody\tcredit\tlicence\tsource\tcaption\tkind\tfocus x,y[,zoom]\tgroup, if not the body\twidth x height in pixels
"""

HUBBLE = 'CC BY 4.0'


def whole(name, src, body, group, credit, licence, source, caption, **kw):
    """An object on dark sky, shown whole: the photo is already on black, so no levelling, just a soft edge."""
    d = dict(name=name, src=src, body=body, group=group, kind='disc', keepblack=True, box=(0, 0, 1, 1), margin=0, feather=0.05,
             cap=4096, credit=credit, licence=licence, source=source, caption=caption)
    d.update(kw)
    return {k: v for k, v in d.items() if v is not None}  # None drops a default (the black holes are levelled and boxed)


def closeup(name, src, body, group, credit, licence, source, caption, **kw):
    """A photo that fills the screen and pans."""
    return dict(name=name, src=src, body=body, group=group, kind='closeup', credit=credit, licence=licence, source=source,
                caption=caption, **kw)


G, R = '../deep/galaxies/', '../deep/remnants/'
DYING = 'Dying stars'

PHOTOS = [
    # Dying stars: planetary nebulae, supernova remnants and stars in outburst
    whole('ring-webb', R + 'ring-webb-nircam-2023.jpg', 'Ring Nebula', DYING, 'ESA/Webb, NASA, CSA, M. Barlow, N. Cox, R. Wesson', HUBBLE,
          'https://esawebb.org/images/weic2320b/', 'Webb, 2023 · infrared', at=(0.48, 0.47)),
    whole('southern-ring-webb', R + 'southern-ring-webb-nircam-2022.jpg', 'Southern Ring Nebula', DYING,
          'NASA, ESA, CSA, STScI, and the Webb ERO Production Team', HUBBLE, 'https://esawebb.org/images/weic2207b/', 'Webb, 2022 · infrared',
          at=(0.50, 0.46)),
    whole('southern-ring-spokes', R + 'southern-ring-webb-spokes-2022.jpg', 'Southern Ring Nebula', DYING,
          'NASA, ESA, CSA, STScI, O. De Marco (Macquarie University), J. DePasquale (STScI)', HUBBLE,
          'https://esawebb.org/images/southernring3/', 'Webb, 2022 · near and mid infrared', at=(0.45, 0.48)),
    closeup('helix-webb', R + 'helix-webb-nircam-2026.jpg', 'Helix Nebula', DYING, 'NASA, ESA, CSA, STScI, A. Pagan (STScI)', HUBBLE,
            'https://esawebb.org/images/weic2601a/', 'Its inner rim of comet-like knots · Webb, 2026 · infrared'),
    whole('helix-hubble', R + 'helix-hubble-ctio-2003.jpg', 'Helix Nebula', DYING,
          'NASA, NOAO, ESA, the Hubble Helix Nebula Team, M. Meixner (STScI), and T.A. Rector (NRAO)', HUBBLE,
          'https://esahubble.org/images/heic0307a/', 'Hubble and Cerro Tololo, 2003', cap=3200, at=(0.45, 0.40)),
    whole('cats-eye', R + 'cats-eye-euclid-hubble-2026.jpg', "Cat's Eye Nebula", DYING,
          'ESA/Hubble & NASA, ESA Euclid/Euclid Consortium/NASA/Q1-2025, J.-C. Cuillandre & E. Bertin (CEA Paris-Saclay), Z. Tsvetanov', HUBBLE,
          'https://esahubble.org/images/potm2602c/', 'Hubble and Euclid, 2026', at=(0.50, 0.48), zoom=1.6),
    whole('butterfly', R + 'butterfly-ngc6302-hubble-2009.jpg', 'Butterfly Nebula', DYING, 'NASA, ESA and the Hubble SM4 ERO Team', HUBBLE,
          'https://esahubble.org/images/heic0910h/', 'Hubble, 2009 · narrowband color', at=(0.53, 0.46)),
    whole('red-spider', R + 'red-spider-ngc6537-webb-2025.jpg', 'Red Spider Nebula', DYING,
          'ESA/Webb, NASA & CSA, J. H. Kastner (Rochester Institute of Technology)', HUBBLE, 'https://esawebb.org/images/potm2510a/',
          'Webb, 2025 · infrared', at=(0.53, 0.46)),
    closeup('ngc6072', R + 'ngc6072-webb-nircam-2025.jpg', 'NGC 6072', DYING, 'NASA, ESA, CSA, STScI', HUBBLE,
            'https://esawebb.org/images/weic2514a/', 'A dying star in Scorpius · Webb, 2025 · infrared', at=(0.50, 0.52)),
    whole('cranium', R + 'exposed-cranium-pmr1-webb-nircam-2026.jpg', 'Exposed Cranium Nebula', DYING,
          'NASA, ESA, CSA, STScI, image processing: Joseph DePasquale (STScI)', HUBBLE, 'https://esawebb.org/images/weic2605c/',
          'Webb, 2026 · infrared', at=(0.48, 0.55)),
    whole('ngc5189', R + 'ngc5189-hubble-2012.jpg', 'NGC 5189', DYING, 'NASA, ESA and the Hubble Heritage Team (STScI/AURA)', HUBBLE,
          'https://esahubble.org/images/heic1220a/', 'A dying star in Musca · Hubble, 2012 · narrowband color', at=(0.55, 0.47)),
    whole('lion', R + 'lion-ngc2392-webb-2026.jpg', 'Lion Nebula', DYING, 'NASA, ESA, CSA, STScI. Image processing: A. Pagan (STScI)', HUBBLE,
          'https://esawebb.org/images/weic2616a/', 'NGC 2392 · Webb, 2026 · infrared', at=(0.50, 0.49)),
    closeup('crab-webb', R + 'crab-webb-2023.jpg', 'Crab Nebula', DYING, 'NASA, ESA, CSA, STScI, T. Temim (Princeton University)', HUBBLE,
            'https://esawebb.org/images/weic2326a/', 'Webb, 2023 · infrared', at=(0.52, 0.50)),
    whole('crab-hubble', R + 'crab-hubble-mosaic-2005.jpg', 'Crab Nebula', DYING,
          'NASA, ESA and Allison Loll/Jeff Hester (Arizona State University). Acknowledgement: Davide De Martin (ESA/Hubble)', HUBBLE,
          'https://esahubble.org/images/heic0515a/', 'Hubble, 2005 · narrowband color'),
    closeup('crab-core', R + 'crab-core-chandra-hubble-spitzer-2018.tif', 'Crab Nebula', DYING,
            'X-ray: NASA/CXC/SAO; Optical: NASA/STScI; Infrared: NASA-JPL-Caltech', 'Public domain', 'https://chandra.si.edu/photo/2018/crab/',
            'The pulsar at its heart · Chandra, Hubble and Spitzer, 2018 · X-ray, visible and infrared', at=(0.48, 0.48)),
    whole('cas-a-webb', R + 'cas-a-webb-nircam-2023.jpg', 'Cassiopeia A', DYING,
          'NASA, ESA, CSA, STScI, D. Milisavljevic (Purdue University), T. Temim (Princeton University), I. De Looze (University of Gent)', HUBBLE,
          'https://esawebb.org/images/weic2330a/', 'Webb, 2023 · infrared', at=(0.55, 0.30)),
    whole('cas-a-chandra', R + 'cas-a-chandra-webb-hubble-spitzer-2024.tif', 'Cassiopeia A', DYING,
          'X-ray: NASA/CXC/SAO; Optical: NASA/ESA/STScI; IR: NASA/ESA/CSA/STScI/Milisavljevic et al., NASA/JPL/CalTech; image processing: NASA/CXC/SAO/J. Schmidt and K. Arcand',
          'Public domain', 'https://chandra.si.edu/photo/2024/casa/', 'Chandra, Webb, Hubble and Spitzer, 2024 · X-ray, infrared and visible',
          at=(0.45, 0.48)),
    closeup('cas-a-hubble', R + 'cas-a-hubble-2006.jpg', 'Cassiopeia A', DYING,
            'NASA, ESA, and the Hubble Heritage (STScI/AURA)-ESA/Hubble Collaboration. Acknowledgement: Robert A. Fesen (Dartmouth College, USA) and James Long (ESA/Hubble)',
            HUBBLE, 'https://esahubble.org/images/heic0609a/', 'Its filaments · Hubble, 2006 · narrowband color', at=(0.47, 0.30)),
    closeup('veil', R + 'veil-hubble-2021.jpg', 'Veil Nebula', DYING, 'ESA/Hubble & NASA, Z. Levay', HUBBLE,
            'https://esahubble.org/images/potw2113a/', 'Hubble, 2021 · narrowband color'),
    closeup('vela', R + 'vela-snr-vst-2022-10k.tif', 'Vela Supernova Remnant', DYING,
            'ESO/VPHAS+ team. Acknowledgement: Cambridge Astronomical Survey Unit', HUBBLE, 'https://www.eso.org/public/images/eso2214a/',
            'ESO VLT Survey Telescope, 2022'),
    closeup('vela-bird', R + 'vela-snr-ghostly-bird-vst-2024.jpg', 'Vela Supernova Remnant', DYING,
            'ESO/VPHAS+ team. Acknowledgement: CASU', HUBBLE, 'https://www.eso.org/public/images/potw2403a/', 'ESO VLT Survey Telescope, 2024'),
    whole('pencil', R + 'vela-snr-pencil-eso-wfi-2012.jpg', 'Pencil Nebula', DYING, 'ESO', HUBBLE,
          'https://www.eso.org/public/images/eso1236a/', 'Part of the Vela supernova remnant · ESO, 2012', at=(0.40, 0.62)),
    whole('wr124', R + 'wr124-webb-2023.jpg', 'WR 124', DYING, 'NASA, ESA, CSA, STScI, Webb ERO Production Team', HUBBLE,
          'https://esawebb.org/images/weic2307a/', 'A star shedding its outer layers · Webb, 2023 · infrared', at=(0.52, 0.50)),
    whole('v838', R + 'v838-mon-hubble-2004.jpg', 'V838 Monocerotis', DYING, 'NASA, ESA, and The Hubble Heritage Team (AURA/STScI)', HUBBLE,
          'https://esahubble.org/images/heic0503a/', 'Its light echo · Hubble, 2004', at=(0.52, 0.50)),
    whole('tycho', R + 'tycho-snr-chandra-xray-2019.tif', "Tycho's Supernova Remnant", DYING, 'NASA/CXC/RIKEN & GSFC/T. Sato et al', 'Public domain',
          'https://chandra.si.edu/photo/2019/tycho/', 'Chandra, 2019 · X-ray, colored by element'),
    whole('kepler', R + 'kepler-snr-chandra-xray-2026.tif', "Kepler's Supernova Remnant", DYING, 'NASA/CXC/SAO', 'Public domain',
          'https://chandra.si.edu/photo/2026/kepler/', 'Chandra, 2026 · X-ray', shrink=0.4),
    whole('e0102', R + 'e0102-chandra-vlt-hubble-2018.tif', 'E0102', DYING, 'X-ray (NASA/CXC/ESO/F.Vogt et al); Optical (ESO/VLT/MUSE & NASA/STScI)',
          'Public domain and CC BY 4.0', 'https://chandra.si.edu/photo/2018/e0102/',
          'A supernova remnant in the Small Magellanic Cloud · Chandra, VLT and Hubble, 2018 · X-ray and visible', shrink=0.6),
    # Galaxies
    closeup('andromeda', G + 'm31-andromeda-hubble-phast-2025.jpg', 'Andromeda Galaxy', 'Galaxies', 'NASA, ESA, B. Williams (University of Washington)',
            HUBBLE, 'https://esahubble.org/images/heic2501a/', "Hubble's largest mosaic, 10 years in the making, 2025", crop=(0.085, 0.27, 0.87, 0.73), split=3),  # to 0.965 until 2026-12-03: the last view was half empty sky, with the mosaic's notched edge
    whole('whirlpool', G + 'm51-whirlpool-hubble-2005.jpg', 'Whirlpool Galaxy', 'Galaxies',
          'NASA, ESA, S. Beckwith (STScI), and The Hubble Heritage Team (STScI/AURA)', HUBBLE, 'https://esahubble.org/images/heic0506a/',
          'Hubble, 2005', at=(0.38, 0.48)),
    whole('pinwheel', G + 'm101-pinwheel-hubble-2006.jpg', 'Pinwheel Galaxy', 'Galaxies',
          'European Space Agency & NASA; Hubble data: K.D. Kuntz (GSFC), F. Bresolin (University of Hawaii), J. Trauger (JPL), J. Mould (NOAO), Y.-H. Chu (University of Illinois, Urbana); image processing: Davide De Martin (ESA/Hubble); CFHT: Canada-France-Hawaii Telescope/J.-C. Cuillandre/Coelum; NOAO: George Jacoby, Bruce Bohannan, Mark Hanna/NOAO/AURA/NSF',
          HUBBLE, 'https://esahubble.org/images/heic0602a/', 'Hubble, CFHT and Kitt Peak, 2006', at=(0.49, 0.50)),
    whole('sombrero', G + 'sombrero-hubble-2003.jpg', 'Sombrero Galaxy', 'Galaxies', 'NASA/ESA and The Hubble Heritage Team (STScI/AURA)', HUBBLE,
          'https://esahubble.org/images/opo0328a/', 'Hubble, 2003'),
    whole('sombrero-webb', G + 'sombrero-webb-nircam-2025.jpg', 'Sombrero Galaxy', 'Galaxies', 'NASA, ESA, CSA, STScI', HUBBLE,
          'https://esawebb.org/images/sombrerogalaxy1/', 'Webb, 2025 · infrared'),
    closeup('triangulum', G + 'm33-triangulum-hubble-2019.tif', 'Triangulum Galaxy', 'Galaxies',
            'NASA, ESA, and M. Durbin, J. Dalcanton, and B. F. Williams (University of Washington)', HUBBLE,
            'https://esahubble.org/images/heic1901a/', "Hubble's 54-field mosaic, 2019", at=(0.45, 0.60)),
    whole('stephans-quintet', G + 'stephans-quintet-webb-2022.jpg', "Stephan's Quintet", 'Galaxies', 'NASA, ESA, CSA, and STScI', HUBBLE,
          'https://esawebb.org/images/weic2208a/', 'Webb, 2022 · infrared', at=(0.50, 0.45)),
    whole('cartwheel', G + 'cartwheel-webb-2022.jpg', 'Cartwheel Galaxy', 'Galaxies', 'NASA, ESA, CSA, STScI', HUBBLE,
          'https://esawebb.org/images/weic2211a/', 'Webb, 2022 · infrared', at=(0.63, 0.52)),
    whole('centaurus-a', G + 'centaurus-a-eso-wfi-2012.jpg', 'Centaurus A', 'Galaxies', 'ESO', HUBBLE, 'https://www.eso.org/public/images/eso1221a/',
          'ESO, 2012, from more than 50 hours of exposures', at=(0.50, 0.52)),
    closeup('centaurus-a-hubble', G + 'centaurus-a-hubble-2011.jpg', 'Centaurus A', 'Galaxies',
            "NASA, ESA, and the Hubble Heritage (STScI/AURA)-ESA/Hubble Collaboration. Acknowledgment: R. O'Connell (University of Virginia) and the WFC3 Scientific Oversight Committee",
            HUBBLE, 'https://esahubble.org/images/heic1110a/', 'Its dust lane · Hubble, 2011'),
    closeup('centaurus-a-webb', G + 'centaurus-a-webb-2026.jpg', 'Centaurus A', 'Galaxies',
            'NASA, ESA, CSA, STScI. Image processing: A. Pagan (STScI), J. DePasquale (STScI), M. Garcia Marin (ESA Office at STScI)', HUBBLE,
            'https://esawebb.org/images/weic2615b/', 'Its dust lane · Webb, 2026 · infrared', at=(0.50, 0.50)),
    whole('cigar', G + 'm82-cigar-hubble-2006.jpg', 'Cigar Galaxy', 'Galaxies',
          'NASA, ESA and the Hubble Heritage Team (STScI/AURA). Acknowledgment: J. Gallagher (University of Wisconsin), M. Mountain (STScI) and P. Puxley (NSF)',
          HUBBLE, 'https://esahubble.org/images/heic0604a/', 'Hubble, 2006', at=(0.45, 0.25)),
    whole('cigar-webb', G + 'm82-cigar-webb-2026.jpg', 'Cigar Galaxy', 'Galaxies',
          'NASA, ESA, CSA, A. Smercina (STScI), T. Williams (University of Manchester). Image processing: A. Pagan (STScI)', HUBBLE,
          'https://esawebb.org/images/weic2612b/', 'Webb, 2026 · infrared', at=(0.50, 0.53)),
    closeup('antennae', G + 'antennae-hubble-2013.jpg', 'Antennae Galaxies', 'Galaxies', 'ESA/Hubble & NASA', HUBBLE,
            'https://esahubble.org/images/potw1345a/', 'Hubble, 2013', at=(0.58, 0.30)),
    closeup('antennae-tails', G + 'antennae-decam-2026.jpg', 'Antennae Galaxies', 'Galaxies',
            "CTIO/NOIRLab/DOE/NSF/AURA. Image processing: T.A. Rector (University of Alaska Anchorage/NSF’s NOIRLab), M. Rodriguez (Gemini Observatory/NSF’s NOIRLab), D. de Martin & M. Zamani (NSF NOIRLab)",
            HUBBLE, 'https://noirlab.edu/public/images/iotw2648a/', 'Their tails · Dark Energy Camera, 2026', at=(0.50, 0.52)),
    whole('arp273', G + 'arp273-rose-hubble-2011.jpg', 'Arp 273', 'Galaxies', 'NASA, ESA and the Hubble Heritage Team (STScI/AURA)', HUBBLE,
          'https://esahubble.org/images/heic1107a/', 'Two galaxies pulled into a rose · Hubble, 2011', at=(0.50, 0.25)),
    whole('rubins-galaxy', G + 'ugc2885-rubins-galaxy-hubble-2020.jpg', "Rubin's Galaxy", 'Galaxies',
          'NASA, ESA, and B. Holwerda (University of Louisville)', HUBBLE, 'https://esahubble.org/images/heic2002a/', 'UGC 2885 · Hubble, 2020',
          at=(0.51, 0.55)),
    whole('ngc1300', G + 'ngc1300-hubble-2005.jpg', 'NGC 1300', 'Galaxies', 'NASA, ESA, and The Hubble Heritage Team (STScI/AURA)', HUBBLE,
          'https://esahubble.org/images/opo0501a/', 'A barred spiral · Hubble, 2005', at=(0.49, 0.47)),
    whole('m81', G + 'm81-bodes-hubble-2007.jpg', "Bode's Galaxy", 'Galaxies',
          'NASA, ESA and the Hubble Heritage Team (STScI/AURA). Acknowledgment: A. Zezas and J. Huchra (Harvard-Smithsonian Center for Astrophysics)',
          HUBBLE, 'https://esahubble.org/images/heic0710a/', 'M81 · Hubble, 2007', at=(0.50, 0.48)),
    closeup('southern-pinwheel', G + 'm83-southern-pinwheel-hubble-2014.jpg', 'Southern Pinwheel Galaxy', 'Galaxies',
            'NASA, ESA, and the Hubble Heritage Team (STScI/AURA). Acknowledgement: William Blair (Johns Hopkins University)', HUBBLE,
            'https://esahubble.org/images/heic1403a/', 'M83 · Hubble, 2014', at=(0.47, 0.57)),
    closeup('m88', G + 'm88-hubble-2026.jpg', 'Messier 88', 'Galaxies', 'ESA/Hubble & NASA, D. Thilker and the MAUVE-HST Team', HUBBLE,
            'https://esahubble.org/images/potm2605a/', 'A spiral in the Virgo Cluster · Hubble, 2026', at=(0.52, 0.42)),
    whole('ngc6744', G + 'ngc6744-euclid-2024.tif', 'NGC 6744', 'Galaxies', 'ESA/Euclid/Euclid Consortium/NASA, image processing by J.-C. Cuillandre (CEA Paris-Saclay), G. Anselmi', 'CC BY-SA 3.0 IGO',
          'https://www.esa.int/ESA_Multimedia/Images/2024/05/Euclid_s_new_image_of_spiral_galaxy_NGC_6744',
          'A spiral in Pavo · Euclid, 2024 · visible and infrared', at=(0.50, 0.50)),
    closeup('phantom', G + 'm74-phantom-hubble-2022.jpg', 'Phantom Galaxy', 'Galaxies', 'ESA/Hubble & NASA, R. Chandar', HUBBLE,
            'https://esahubble.org/images/potw2235a/', 'M74 · Hubble, 2022', at=(0.44, 0.64)),
    closeup('m77', G + 'm77-webb-2026.jpg', 'Messier 77', 'Galaxies', 'ESA/Webb, NASA & CSA, A. Leroy', HUBBLE,
            'https://esawebb.org/images/potm2604b/', 'Webb, 2026 · infrared', at=(0.50, 0.55)),
    closeup('m106', G + 'm106-hubble-2013.jpg', 'Messier 106', 'Galaxies',
            'NASA, ESA, the Hubble Heritage Team (STScI/AURA), and R. Gendler (for the Hubble Heritage Team). Acknowledgment: J. GaBany', HUBBLE,
            'https://esahubble.org/images/heic1302a/', 'Hubble, 2013', at=(0.50, 0.42)),
    whole('penguin-egg', G + 'arp142-penguin-egg-webb-2024.tif', 'Penguin and Egg', 'Galaxies', 'NASA, ESA, CSA, STScI', HUBBLE,
          'https://esawebb.org/images/weic2420a/', 'Arp 142 · Webb, 2024 · infrared', at=(0.47, 0.47)),
    whole('lmc', G + 'lmc-vista-2019.tif', 'Large Magellanic Cloud', 'Galaxies', 'ESO/VMC Survey', HUBBLE,
          'https://www.eso.org/public/images/eso1914a/', 'ESO VISTA, 2019 · infrared', at=(0.35, 0.38)),
    whole('smc', G + 'smc-vista-2017.tif', 'Small Magellanic Cloud', 'Galaxies', 'ESO/VISTA VMC', HUBBLE,
          'https://www.eso.org/public/images/eso1714a/', 'ESO VISTA, 2017 · infrared', at=(0.50, 0.45)),
    closeup('milky-way-centre', G + 'milky-way-centre-vista-vvv-2012.tif', "The Milky Way's center", 'Galaxies',
            'ESO/VVV Survey/D. Minniti. Acknowledgement: Ignacio Toledo, Martin Kornmesser', HUBBLE, 'https://www.eso.org/public/images/eso1242a/',
            'ESO VISTA, 2012 · infrared', crop=(0, 0.12, 1, 0.48), split=2),
    whole('milky-way', G + 'milky-way-panorama-eso-brunier-2009.jpg', 'The Milky Way', 'Galaxies', 'ESO/S. Brunier', HUBBLE,
          'https://www.eso.org/public/images/eso0932a/', 'The whole sky from Chile, 2009', cap=6000, feather=0.02),
    # Deep fields and galaxy clusters
    closeup('hudf', G + 'hubble-ultra-deep-field-2004.jpg', 'Hubble Ultra Deep Field', 'Deep fields',
            'NASA, ESA, and S. Beckwith (STScI) and the HUDF Team', HUBBLE, 'https://esahubble.org/images/heic0406a/', 'Hubble, 2004', shrink=0.8),
    closeup('smacs0723', G + 'webb-first-deep-field-smacs0723-2022.jpg', "Webb's First Deep Field", 'Deep fields', 'NASA, ESA, CSA, and STScI',
            HUBBLE, 'https://esawebb.org/images/weic2209a/', 'SMACS 0723 · Webb, 2022 · infrared', at=(0.52, 0.50)),
    closeup('jades', G + 'jades-goods-south-webb-2023.jpg', 'JADES Deep Field', 'Deep fields',
            'NASA, ESA, CSA, B. Robertson (UC Santa Cruz), B. Johnson (Center for Astrophysics, Harvard & Smithsonian), S. Tacchella (University of Cambridge), M. Rieke (Univ. of Arizona), D. Eisenstein (Center for Astrophysics, Harvard & Smithsonian), A. Pagan (STScI)',
            HUBBLE, 'https://esawebb.org/images/JADES2/', 'Webb, 2023 · infrared'),
    closeup('pandora', G + 'pandoras-cluster-abell2744-webb-2023.jpg', "Pandora's Cluster", 'Deep fields',
            'NASA, ESA, CSA, I. Labbe (Swinburne University of Technology), R. Bezanson (University of Pittsburgh), A. Pagan (STScI)', HUBBLE,
            'https://esawebb.org/images/weic2305a/', 'Abell 2744 · Webb, 2023 · infrared'),
    closeup('bullet', G + 'bullet-cluster-webb-2025.jpg', 'Bullet Cluster', 'Deep fields',
            'NASA, ESA, CSA, STScI, J. Jee (Yonsei University, UC Davis), S. Cha (Yonsei University), K. Finner (Caltech/IPAC)', HUBBLE,
            'https://esawebb.org/images/bullet-cluster/', 'Webb, 2025 · infrared'),
    closeup('abell370', G + 'abell370-hubble-buffalo-2018.jpg', 'Abell 370', 'Deep fields',
            'NASA, ESA, A. Koekemoer, M. Jauzac, C. Steinhardt, and the BUFFALO team', HUBBLE, 'https://esahubble.org/images/heic1816a/',
            'A cluster that bends the light of galaxies behind it · Hubble, 2018', at=(0.47, 0.50)),
    closeup('macs0416', G + 'macs0416-webb-hubble-2023.tif', 'MACS 0416', 'Deep fields',
            'NASA, ESA, CSA, STScI, J. Diego (Instituto de Física de Cantabria, Spain), J. D’Silva (U. Western Australia), A. Koekemoer (STScI), J. Summers & R. Windhorst (ASU), and H. Yan (U. Missouri)',
            HUBBLE, 'https://esawebb.org/images/weic2327a/', 'Webb and Hubble, 2023 · visible and infrared', at=(0.50, 0.45)),
    closeup('perseus', G + 'perseus-cluster-euclid-2023.tif', 'Perseus Cluster', 'Deep fields',
            'ESA/Euclid/Euclid Consortium/NASA, image processing by J.-C. Cuillandre (CEA Paris-Saclay), G. Anselmi', 'CC BY-SA 3.0 IGO',
            'https://www.esa.int/ESA_Multimedia/Images/2023/11/Euclid_s_view_of_the_Perseus_cluster_of_galaxies', 'Euclid, 2023 · visible and infrared',
            at=(0.45, 0.72)),
    closeup('virgo', G + 'virgo-treasure-chest-rubin-2025.tif', 'Virgo Cluster', 'Deep fields', 'NSF–DOE Vera C. Rubin Observatory/NOIRLab/SLAC/AURA',
            HUBBLE, 'https://noirlab.edu/public/images/noirlab2521a/', "The Rubin Observatory's first look, 2025", at=(0.47, 0.34)),
    # The two black holes ever imaged
    whole('m87', R + 'm87-eht-2017-first-image-2019.jpg', 'M87*', 'Black holes', 'EHT Collaboration', HUBBLE,
          'https://www.eso.org/public/images/eso1907a/', 'The first image of a black hole · Event Horizon Telescope, 2019 · radio',
          keepblack=False, box=None, margin=0.6),
    whole('sgr-a', R + 'sgr-a-eht-2017-2022release.tif', 'Sagittarius A*', 'Black holes', 'EHT Collaboration', HUBBLE,
          'https://www.eso.org/public/images/eso2208-eht-mwa/', 'The black hole at the center of our galaxy · Event Horizon Telescope, 2022 · radio',
          feather=0.2),
]

N = '../deep/nebulae/'
NEB, CLUSTERS = 'Nebulae', 'Star clusters'
PHOTOS += [
    # Nebulae
    closeup('pillars-webb', N + 'pillars-webb-nircam-2022.jpg', 'Pillars of Creation', NEB, 'NASA, ESA, CSA, STScI; J. DePasquale, A. Koekemoer, A. Pagan (STScI)',
            HUBBLE, 'https://esawebb.org/images/weic2216b/', 'In the Eagle Nebula · Webb, 2022 · infrared', at=(0.70, 0.22)),
    closeup('pillars-hubble', N + 'pillars-hubble-wfc3-2014.jpg', 'Pillars of Creation', NEB, 'NASA, ESA/Hubble and the Hubble Heritage Team', HUBBLE,
            'https://esahubble.org/images/heic1501a/', 'In the Eagle Nebula · Hubble, 2015 · narrowband color', at=(0.38, 0.17)),
    closeup('cosmic-cliffs', N + 'cosmic-cliffs-webb-nircam-2022.jpg', 'Cosmic Cliffs', NEB, 'NASA, ESA, CSA, and STScI', HUBBLE,
            'https://esawebb.org/images/weic2205a/', 'NGC 3324, in the Carina Nebula · Webb, 2022 · infrared', at=(0.50, 0.45)),
    closeup('mystic-mountain', N + 'mystic-mountain-hubble-wfc3-2010.jpg', 'Mystic Mountain', NEB,
            'NASA, ESA and M. Livio and the Hubble 20th Anniversary Team (STScI)', HUBBLE, 'https://esahubble.org/images/heic1007c/',
            'In the Carina Nebula · Hubble, 2010 · narrowband color', at=(0.50, 0.30)),
    closeup('carina-hubble', N + 'carina-hubble-acs-mosaic-2007.jpg', 'Carina Nebula', NEB,
            'NASA, ESA, N. Smith (University of California, Berkeley), and The Hubble Heritage Team (STScI/AURA)', HUBBLE,
            'https://esahubble.org/images/heic0707a/', 'Hubble and Cerro Tololo, 2007 · narrowband color', at=(0.25, 0.45)),
    closeup('carina-treasure', N + 'carina-treasure-chest-webb-nircam-2026.jpg', 'Carina Nebula', NEB, 'ESA/Webb, NASA & CSA, M. Reiter', HUBBLE,
            'https://esawebb.org/images/potm2607a/', "The 'Treasure Chest' cluster · Webb, 2026 · infrared", at=(0.42, 0.38)),
    whole('carina-vst', N + 'carina-vst-eso-2012.jpg', 'Carina Nebula', NEB,
          'ESO. Acknowledgement: VPHAS+ Consortium/Cambridge Astronomical Survey Unit', HUBBLE, 'https://www.eso.org/public/images/eso1250a/',
          'ESO VLT Survey Telescope, 2012', at=(0.50, 0.30)),
    closeup('carina-cats-head', N + 'carina-cats-head-webb-nircam-2026.jpg', 'Carina Nebula', NEB,
            'NASA, ESA, CSA, STScI. Image processing: J. DePasquale (STScI)', HUBBLE, 'https://esawebb.org/images/weic2622c/',
            "The 'Cat's Head' pillar · Webb, 2026 · infrared", at=(0.50, 0.26), crop=(0, 0.10, 1, 0.80)),  # the pillar, of a frame 2.6 times as tall as wide
    whole('orion-hubble', N + 'orion-hubble-acs-mosaic-2006.jpg', 'Orion Nebula', NEB,
          'NASA, ESA, M. Robberto (Space Telescope Science Institute/ESA) and the Hubble Space Telescope Orion Treasury Project Team', HUBBLE,
          'https://esahubble.org/images/heic0601a/', "Hubble's mosaic, 2006", at=(0.45, 0.42)),
    closeup('orion-hawki', N + 'orion-hawki-eso-2016.jpg', 'Orion Nebula', NEB, 'ESO/H. Drass et al.', HUBBLE,
            'https://www.eso.org/public/images/eso1625a/', 'ESO Very Large Telescope, 2016 · infrared', at=(0.60, 0.45)),
    whole('horsehead-euclid', N + 'horsehead-euclid-2023.tif', 'Horsehead Nebula', NEB,
          'ESA/Euclid/Euclid Consortium/NASA, image processing by J.-C. Cuillandre (CEA Paris-Saclay), G. Anselmi', 'CC BY-SA 3.0 IGO',
          'https://www.esa.int/ESA_Multimedia/Images/2023/11/Euclid_s_view_of_the_Horsehead_Nebula', 'Euclid, 2023 · visible and infrared',
          at=(0.40, 0.64)),
    closeup('horsehead-webb', N + 'horsehead-webb-nircam-2024.jpg', 'Horsehead Nebula', NEB,
            'ESA/Webb, NASA, CSA, K. Misselt (University of Arizona) and A. Abergel (IAS/University Paris-Saclay, CNRS)', HUBBLE,
            'https://esawebb.org/images/weic2411a/', 'Its mane · Webb, 2024 · infrared', zoom=1.1),
    closeup('lagoon-hubble', N + 'lagoon-hubble-wfc3-2018.jpg', 'Lagoon Nebula', NEB, 'NASA, ESA, STScI', HUBBLE,
            'https://esahubble.org/images/heic1808a/', 'Its heart · Hubble, 2018', at=(0.42, 0.45)),
    whole('lagoon-eso', N + 'lagoon-wfi-eso-2009.jpg', 'Lagoon Nebula', NEB, 'ESO', HUBBLE, 'https://www.eso.org/public/images/eso0936a/',
          'ESO, 2009', at=(0.50, 0.55)),
    whole('trifid', N + 'trifid-rubin-2025.jpg', 'Trifid Nebula', NEB, 'NSF–DOE Vera C. Rubin Observatory/NOIRLab/SLAC/AURA', HUBBLE,
          'https://noirlab.edu/public/images/noirlab2521ah/', "The Rubin Observatory's first look, 2025", at=(0.50, 0.52)),
    closeup('trifid-hubble', N + 'trifid-hubble-wfc3-2026.jpg', 'Trifid Nebula', NEB, 'NASA, ESA, STScI. Image processing: J. DePasquale (STScI)',
            HUBBLE, 'https://esahubble.org/images/heic2608a/', 'A pillar and its jet · Hubble, 2026', at=(0.32, 0.30)),
    closeup('tarantula', N + 'tarantula-webb-nircam-2022.jpg', 'Tarantula Nebula', NEB, 'NASA, ESA, CSA, and STScI', HUBBLE,
            'https://esawebb.org/images/weic2212a/', 'In the Large Magellanic Cloud · Webb, 2022 · infrared', at=(0.57, 0.55)),
    closeup('tarantula-hubble', N + 'tarantula-hubble-eso-2012.jpg', 'Tarantula Nebula', NEB,
            'NASA, ESA, ESO, D. Lennon and E. Sabbi (ESA/STScI), J. Anderson, S. E. de Mink, R. van der Marel, T. Sohn, and N. Walborn (STScI), N. Bastian (Excellence Cluster, Munich), L. Bedin (INAF, Padua), E. Bressert (ESO), P. Crowther (Sheffield), A. de Koter (Amsterdam), C. Evans (UKATC/STFC, Edinburgh), A. Herrero (IAC, Tenerife), N. Langer (AifA, Bonn), I. Platais (JHU) and H. Sana (Amsterdam)',
            HUBBLE, 'https://esahubble.org/images/heic1206a/', 'In the Large Magellanic Cloud · Hubble and ESO, 2012', at=(0.31, 0.42)),
    whole('rosette', N + 'rosette-decam-2024.jpg', 'Rosette Nebula', NEB,
          'CTIO/NOIRLab/DOE/NSF/AURA. Image processing: T.A. Rector (University of Alaska Anchorage/NSF NOIRLab), D. de Martin & M. Zamani (NSF NOIRLab)',
          HUBBLE, 'https://noirlab.edu/public/images/noirlab2424a/', 'Dark Energy Camera, 2024 · narrowband color', at=(0.65, 0.30)),
    closeup('rho-ophiuchi', N + 'rho-ophiuchi-webb-nircam-2023.jpg', 'Rho Ophiuchi', NEB,
            'NASA, ESA, CSA, STScI, K. Pontoppidan (STScI), A. Pagan (STScI)', HUBBLE, 'https://esawebb.org/images/weic2316a/',
            'The nearest star nursery · Webb, 2023 · infrared', at=(0.60, 0.12)),
    whole('ngc346', N + 'ngc346-webb-nircam-2023.jpg', 'NGC 346', NEB, 'NASA, ESA, CSA, STScI, A. Pagan (STScI)', HUBBLE,
          'https://esawebb.org/images/weic2301a/', 'A star nursery in the Small Magellanic Cloud · Webb, 2023 · infrared', at=(0.50, 0.45)),
    whole('cosmic-reef', N + 'cosmic-reef-hubble-2020.jpg', 'Cosmic Reef', NEB, 'NASA, ESA, and STScI', HUBBLE,
          'https://esahubble.org/images/heic2007a/', 'NGC 2014 and NGC 2020 · Hubble, 2020', at=(0.45, 0.45)),
    whole('bubble', N + 'bubble-hubble-wfc3-2016.jpg', 'Bubble Nebula', NEB, 'NASA, ESA, Hubble Heritage Team', HUBBLE,
          'https://esahubble.org/images/heic1608a/', 'Hubble, 2016 · narrowband color', at=(0.45, 0.45)),
    closeup('cats-paw', N + 'cats-paw-webb-nircam-2025.jpg', "Cat's Paw Nebula", NEB, 'NASA, ESA, CSA, STScI', HUBBLE,
            'https://esawebb.org/images/weic2513a/', 'Webb, 2025 · infrared', at=(0.57, 0.33)),
    closeup('pismis24', N + 'pismis24-webb-nircam-2025.jpg', 'Pismis 24', NEB, 'NASA, ESA, CSA, and STScI, A. Pagan (STScI)', HUBBLE,
            'https://esawebb.org/images/weic2518a/', 'In the Lobster Nebula · Webb, 2025 · infrared', at=(0.58, 0.60)),
    whole('hh46', N + 'hh46-47-webb-nircam-2023.jpg', 'Herbig–Haro 46/47', NEB, 'NASA, ESA, CSA, J. DePasquale (STScI)', HUBBLE,
          'https://esawebb.org/images/weic2319a/', 'Jets from two newborn stars · Webb, 2023 · infrared', at=(0.50, 0.48)),
    whole('s106', N + 's106-hubble-subaru-2011.jpg', 'Sharpless 2-106', NEB, 'NASA, ESA, the Hubble Heritage Team (STScI/AURA) and NAOJ', HUBBLE,
          'https://esahubble.org/images/heic1118b/', 'Hubble and Subaru, 2011 · infrared and hydrogen light', at=(0.52, 0.45)),
    whole('running-chicken', N + 'running-chicken-vst-eso-2023.tif', 'Running Chicken Nebula', NEB, 'ESO/VPHAS+ team. Acknowledgement: CASU', HUBBLE,
          'https://www.eso.org/public/images/eso2320a/', 'ESO VLT Survey Telescope, 2023', at=(0.47, 0.42)),
    closeup('ngc7129', N + 'ngc7129-webb-nircam-2026.jpg', 'NGC 7129', NEB, 'NASA, ESA, CSA, STScI. Image processing: A. Pagan (STScI)', HUBBLE,
            'https://esawebb.org/images/weic2620a/', 'A young star clearing its cloud · Webb, 2026 · infrared', at=(0.53, 0.50)),
    closeup('ic348', N + 'ic348-webb-nircam-2026.jpg', 'IC 348', NEB, 'ESA/Webb, NASA, CSA, K. Luhman, C. Alves De Oliveira, M. Zamani (ESA/Webb)',
            HUBBLE, 'https://esawebb.org/images/weic2619a/', 'A star nursery in Perseus · Webb, 2026 · infrared', at=(0.44, 0.55)),
    closeup('cg4', N + 'cg4-decam-2024.jpg', 'CG 4', NEB, 'CTIO/NOIRLab/DOE/NSF/AURA. Image processing: T.A. Rector (University of Alaska Anchorage/NSF NOIRLab), D. de Martin & M. Zamani (NSF NOIRLab)', HUBBLE,
            'https://noirlab.edu/public/images/noirlab2412a/', "A cometary globule, 'God's Hand' · Dark Energy Camera, 2024", at=(0.33, 0.45)),
    closeup('chamaeleon', N + 'chamaeleon-decam-2025.jpg', 'Chamaeleon I', NEB, 'CTIO/NOIRLab/DOE/NSF/AURA. Image processing: T.A. Rector (University of Alaska Anchorage/NSF NOIRLab), M. Zamani & D. de Martin (NSF NOIRLab)', HUBBLE,
            'https://noirlab.edu/public/images/noirlab2519a/', 'Dark Energy Camera, 2025', at=(0.50, 0.48)),
    closeup('n159', N + 'n159-webb-nircam-2026.jpg', 'N159', NEB, 'ESA/Webb, NASA & CSA, E. Sabbi, M. Zamani (ESA/Webb). Acknowledgement: M. H. Özsaraç',
            HUBBLE, 'https://esawebb.org/images/potm2610b/', 'In the Large Magellanic Cloud · Webb, 2026 · infrared', at=(0.42, 0.45)),
    closeup('omc2', N + 'omc2-young-stars-webb-2026.jpg', 'Orion Molecular Cloud 2', NEB,
            'ESA/Webb, NASA & CSA, T. Megeath, M. Zamani (ESA/Webb). Acknowledgement: M. H. Özsaraç', HUBBLE,
            'https://esawebb.org/images/potm2605a/', 'Newborn stars just north of the Orion Nebula · Webb, 2026 · infrared', at=(0.60, 0.45)),
    closeup('m78', N + 'm78-euclid-2024.tif', 'Messier 78', NEB, 'ESA/Euclid/Euclid Consortium/NASA, image processing by J.-C. Cuillandre (CEA Paris-Saclay), G. Anselmi', 'CC BY-SA 3.0 IGO',
            'https://www.esa.int/ESA_Multimedia/Images/2024/05/Euclid_s_new_image_of_star-forming_region_Messier_78',
            'Euclid, 2024 · visible and infrared', at=(0.52, 0.42)),
    closeup('corona-australis', N + 'corona-australis-decam-2026.jpg', 'Corona Australis', NEB,
            'Dark Energy Survey/DOE/FNAL/DECam/CTIO/NOIRLab/NSF/AURA. Image processing: T.A. Rector (University of Alaska Anchorage/NSF NOIRLab), R. Colombari & M. Zamani (NSF NOIRLab)',
            HUBBLE, 'https://noirlab.edu/public/images/noirlab2617a/', 'Dark Energy Camera, 2026', at=(0.30, 0.50)),
    whole('omega', N + 'omega-m17-eso-wfi-2015.jpg', 'Omega Nebula', NEB, 'ESO', HUBBLE, 'https://www.eso.org/public/images/eso1537a/',
          'Messier 17 · ESO, 2015', at=(0.62, 0.45)),
    closeup('serpens', N + 'serpens-webb-nircam-2024.jpg', 'Serpens Nebula', NEB,
            "NASA, ESA, CSA, STScI, K. Pontoppidan (NASA's Jet Propulsion Laboratory), J. Green (Space Telescope Science Institute)", HUBBLE,
            'https://esawebb.org/images/weic2415c/', 'Jets from newborn stars, all pointing one way · Webb, 2024 · infrared',
            crop=(0, 0.004, 1, 0.996), at=(0.60, 0.60)),
    closeup('rs-puppis', N + 'rs-puppis-hubble-2013.jpg', 'RS Puppis', NEB,
            'NASA, ESA, and the Hubble Heritage Team (STScI/AURA)-Hubble/Europe Collaboration. Acknowledgment: H. Bond (STScI and Penn State University)',
            HUBBLE, 'https://esahubble.org/images/heic1323a/', 'Light echoes around a pulsing star · Hubble, 2013', at=(0.50, 0.49)),
    # Star clusters
    whole('pleiades', N + 'pleiades-kpno-noao.jpg', 'Pleiades', CLUSTERS,
          'NOIRLab/NSF/AURA/T.A. Rector (University of Alaska Anchorage), R. Cool (University of Arizona) and WIYN', HUBBLE,
          'https://noirlab.edu/public/images/noao-m45/', 'The Seven Sisters · Kitt Peak', at=(0.35, 0.50), zoom=1.15),
    whole('omega-centauri', N + 'omega-centauri-vst-eso-2011.jpg', 'Omega Centauri', CLUSTERS,
          'ESO/INAF-VST/OmegaCAM. Acknowledgement: A. Grado, L. Limatola/INAF-Capodimonte Observatory', HUBBLE,
          'https://www.eso.org/public/images/eso1119b/', 'ESO VLT Survey Telescope, 2011'),
    closeup('omega-centauri-core', N + 'omega-centauri-hubble-acs-2008.jpg', 'Omega Centauri', CLUSTERS,
            'NASA, ESA and the Hubble Heritage Team (STScI/AURA). Acknowledgement: A. Cool (San Francisco State Univ.) and J. Anderson (STScI)', HUBBLE,
            'https://esahubble.org/images/heic0809a/', 'Its crowded core · Hubble, 2008'),
    whole('47tuc', N + '47tuc-vista-eso-2013.jpg', '47 Tucanae', CLUSTERS,
          'ESO/M.-R. Cioni/VISTA Magellanic Cloud survey. Acknowledgment: Cambridge Astronomical Survey Unit', HUBBLE,
          'https://www.eso.org/public/images/eso1302a/', 'ESO VISTA, 2013 · infrared'),
    closeup('r136', N + 'r136-hubble-wfc3-2016.jpg', 'R136', CLUSTERS, 'NASA, ESA, P Crowther (University of Sheffield)', HUBBLE,
            'https://esahubble.org/images/heic1605a/', 'In the Tarantula Nebula · Hubble, 2016', at=(0.57, 0.72)),
    closeup('westerlund2', N + 'westerlund2-hubble-2015.jpg', 'Westerlund 2', CLUSTERS,
            'NASA, ESA, the Hubble Heritage Team (STScI/AURA), A. Nota (ESA/STScI), and the Westerlund 2 Science Team', HUBBLE,
            'https://esahubble.org/images/heic1509a/', "Hubble's 25th-anniversary picture, 2015", at=(0.58, 0.38)),
    whole('ngc602', N + 'ngc602-webb-nircam-miri-2024.jpg', 'NGC 602', CLUSTERS, 'ESA/Webb, NASA & CSA, P. Zeidler, E. Sabbi, A. Nota, M. Zamani (ESA/Webb)',
          HUBBLE, 'https://esawebb.org/images/weic2425a/', 'At the edge of the Small Magellanic Cloud · Webb, 2024 · infrared', at=(0.40, 0.45)),
    closeup('ngc3603', N + 'ngc3603-hubble-acs-2007.jpg', 'NGC 3603', CLUSTERS,
            'NASA, ESA and the Hubble Heritage (STScI/AURA)-ESA/Hubble Collaboration', HUBBLE, 'https://esahubble.org/images/heic0715a/',
            'Hubble, 2007', zoom=1.05),
]

# More official Event Horizon Telescope images of the same two black holes: M87* a year on, and both in polarised light.
PHOTOS += [
    whole('m87-2018', R + 'm87-eht-2018-2024release.png', 'M87*', 'Black holes', 'EHT Collaboration', HUBBLE,
          'https://perimeterinstitute.ca/news/m87-one-year-later-proof-persistent-black-hole-shadow',
          'A year later, from 2018 data · Event Horizon Telescope, 2024 · radio', keepblack=None, box=None, margin=0.5, feather=0.08,
          crop=(0.0158, 0.0155, 0.9843, 0.9096)),  # the EHT's own PNG: a 60 px transparent border, and a scale bar along the bottom
    whole('m87-polarised-2017', R + 'm87-eht-polarised-2017.png', 'M87*', 'Black holes', 'EHT Collaboration', HUBBLE,
          'https://www.eso.org/public/images/eso2105a/',  # the 2017 picture's own release, which states its licence (the file is the CfA page's)
          'In polarized light, 2017 · Event Horizon Telescope · radio', keepblack=None, box=None, margin=0.5),
    whole('m87-polarised-2018', R + 'm87-eht-polarised-2018.png', 'M87*', 'Black holes', 'EHT Collaboration', HUBBLE,
          'https://www.cfa.harvard.edu/news/new-eht-images-reveal-unexpected-polarization-flips-m87',
          'In polarized light, 2018 · Event Horizon Telescope · radio', keepblack=None, box=None, margin=0.5),
    whole('m87-polarised-2021', R + 'm87-eht-polarised-2021.png', 'M87*', 'Black holes', 'EHT Collaboration', HUBBLE,
          'https://www.cfa.harvard.edu/news/new-eht-images-reveal-unexpected-polarization-flips-m87',
          'In polarized light, 2021, its field now spiraling the other way · Event Horizon Telescope · radio', keepblack=None, box=None, margin=0.5),
    whole('sgr-a-polarised', R + 'sgr-a-eht-polarised-2017-2024release.tif', 'Sagittarius A*', 'Black holes', 'EHT Collaboration', HUBBLE,
          'https://www.eso.org/public/images/eso2406a/', 'In polarized light · Event Horizon Telescope, 2024 · radio', feather=0.2),
    whole('hercules-a', G + 'hercules-a-hubble-vla-2012.tif', 'Hercules A', 'Black holes',
          "NASA, ESA, S. Baum and C. O'Dea (RIT), R. Perley and W. Cotton (NRAO/AUI/NSF), and the Hubble Heritage Team (STScI/AURA)", HUBBLE,
          'https://esahubble.org/images/opo1247a/', 'Jets from a black hole · Hubble and the Very Large Array, 2012 · visible and radio',
          at=(0.52, 0.50)),
]

# The Nancy Grace Roman Space Telescope's first pictures (NASA, 2026-12-07): pictures 25,000 to 54,000 px across here, so
# each is in once whole and then as close-ups cut from its best parts (`crop`), near the telescope's own sharpness.
# Public domain: NASA and STScI claim no copyright. Its coronagraph's clip of Beta Carinae is left out (Dave).
_ROMAN = 'NASA, STScI, Caltech/IPAC; Image Processing: %s, Dario Fadda (STScI), Maxime Rizzo (NASA-GSFC)'
_PAGAN = _ROMAN % 'Alyssa Pagan (STScI), Joseph DePasquale (STScI), Robert Hurt (Caltech/IPAC)'
_WIDE, _NEAR = 'Roman Space Telescope, 2026 · infrared', ' · Roman, 2026 · infrared'


def _roman(src, body, group, credit, page, views):
    """One of Roman's pictures as its views, each (whole or closeup, name, caption, crop or None, focus)."""
    return [kind(name, src, body, group, credit, 'Public domain', f'https://science.nasa.gov/asset/roman/{page}/', caption, at=at,
                 **({} if crop is None else dict(crop=crop, box=crop) if kind is whole else dict(crop=crop)))  # a whole view's box is its crop
            for kind, name, caption, crop, at in views]


PHOTOS += (
    _roman(N + 'orion-roman-2026.jpg', 'Orion Nebula', NEB, _ROMAN % 'Joseph DePasquale (STScI), Robert Hurt (Caltech/IPAC), Alyssa Pagan (STScI)',
           'orion-nebula', [
               (whole, 'orion-roman', _WIDE, None, (0.52, 0.47)),
               (closeup, 'orion-roman-trapezium', 'The Trapezium, the young stars at its heart' + _NEAR, (0.4350, 0.4304, 0.5950, 0.5396), (0.526, 0.497)),
               (closeup, 'orion-roman-m43', 'Messier 43 and its lane of dark dust' + _NEAR, (0.4200, 0.3454, 0.5800, 0.4546), (0.51, 0.40)),
               (closeup, 'orion-roman-running-man', 'The Running Man Nebula, just to its north' + _NEAR, (0.5400, 0.0326, 0.8400, 0.2374), (0.69, 0.14)),
               (closeup, 'orion-roman-protostars', 'Newborn stars in the dust to its north' + _NEAR, (0.4950, 0.2104, 0.6550, 0.3196), (0.60, 0.28))])  # stops short of a seam in the mosaic at 0.66
    + _roman(N + 'carina-gum31-roman-2026.jpg', 'Carina Nebula', NEB, _ROMAN % 'Joseph DePasquale (STScI), Alyssa Pagan (STScI), Robert Hurt (Caltech/IPAC)',
             'carina-nebula-complex', [
                 (whole, 'carina-roman', 'The Gum 31 bubble and the clouds around it · ' + _WIDE, None, (0.46, 0.60)),
                 (closeup, 'carina-roman-bubble', 'The Gum 31 bubble, carved by young stars' + _NEAR, (0.2870, 0.4497, 0.6270, 0.7503), (0.46, 0.62)),
                 (closeup, 'carina-roman-rim', "Pillars of dust on the bubble's rim" + _NEAR, (0.4800, 0.6193, 0.6400, 0.7607), (0.57, 0.69)),
                 (closeup, 'carina-roman-dust', 'A tangle of dark dust beside the bubble' + _NEAR, (0.1300, 0.5393, 0.2900, 0.6807), (0.21, 0.61)),
                 (closeup, 'carina-roman-jewel-box', 'The Little Jewel Box cluster, NGC 3293' + _NEAR, (0.7450, 0.7381, 0.8850, 0.8619), (0.815, 0.81))])
    # The Milky Way's center is the whole frame at half size (its cropped copy at that size answered 404): the first crop is where
    # NASA's own cropped picture sits in it.
    + _roman(G + 'milky-way-centre-roman-2026.jpg', "The Milky Way's center", 'Galaxies', _PAGAN, 'galactic-center', [
        (whole, 'milky-way-centre-roman', '300 million stars · ' + _WIDE, (0.0545, 0.0200, 0.9435, 0.9778), (0.3964, 0.6237)),
        (closeup, 'milky-way-centre-roman-core', 'The very center, glowing orange through the dust' + _NEAR, (0.3489, 0.5950, 0.4439, 0.6486), (0.3964, 0.6218)),
        (closeup, 'milky-way-centre-roman-nebula', 'A glowing nebula inside a cloud of dark dust' + _NEAR, (0.5509, 0.3430, 0.6609, 0.4052), (0.603, 0.375)),
        (closeup, 'milky-way-centre-roman-cloud', 'A cloud of dark dust against the stars' + _NEAR, (0.4811, 0.3281, 0.6950, 0.4490), (0.60, 0.38)),
        (closeup, 'milky-way-centre-roman-lanes', 'Dark dust across the crowded core' + _NEAR, (0.4350, 0.4582, 0.5450, 0.5204), (0.49, 0.49))])
    # Fornax A and Abell 3128 are single frames in the shape of Roman's camera: the first crop of each is the largest
    # rectangle clear of the frame's empty corners.
    + _roman(G + 'fornax-a-roman-2026.jpg', 'Fornax A', 'Galaxies', _PAGAN, 'fornax-a', [
        (whole, 'fornax-a', 'NGC 1316, with the spiral NGC 1317 · ' + _WIDE, (0.012, 0.168, 0.990, 0.835), (0.468, 0.452)),
        (closeup, 'fornax-a-shells', 'Its shells of stars, left by a merger' + _NEAR, (0.2900, 0.2881, 0.5900, 0.5719), (0.468, 0.452)),
        (closeup, 'fornax-a-ngc1317', 'Its neighbor, the spiral NGC 1317' + _NEAR, (0.2950, 0.3038, 0.4350, 0.4362), (0.367, 0.372)),
        (closeup, 'fornax-a-field', 'Galaxies in the same frame' + _NEAR, (0.0120, 0.3738, 0.1520, 0.5062), (0.09, 0.45))])
    + _roman(G + 'abell-3128-roman-2026.jpg', 'Abell 3128', 'Deep fields',
             'NASA, Caltech/IPAC, STScI; Image Processing: Robert Hurt (Caltech/IPAC), Alyssa Pagan (STScI), Joseph DePasquale (STScI), '
             'Dario Fadda (STScI), Vihang Mehta (Caltech/IPAC), Maxime Rizzo (NASA-GSFC)', 'abell-3128', [
                 (closeup, 'abell3128', 'A cluster of a few hundred galaxies · ' + _WIDE, (0.008, 0.186, 0.976, 0.832), (0.47, 0.50)),
                 (closeup, 'abell3128-galaxies', 'Galaxies of the cluster, and thousands far beyond' + _NEAR, (0.3800, 0.2177, 0.5800, 0.4023), (0.50, 0.31)),
                 (closeup, 'abell3128-core', 'The middle of the cluster' + _NEAR, (0.3300, 0.4001, 0.5900, 0.6399), (0.46, 0.52))])
    # The bar of the Large Magellanic Cloud is an even carpet of stars, so only its three nebulae are in, with no whole view.
    + _roman(G + 'lmc-bar-roman-2026.jpg', 'Large Magellanic Cloud', 'Galaxies', _PAGAN + ', Rachel Akeson (Caltech/IPAC), Andrea Bellini (STScI)',
             'large-magellanic-cloud', [
                 (closeup, 'lmc-roman-nebula', 'A nebula where stars are forming, and the cluster NGC 1916' + _NEAR, (0.5200, 0.6893, 0.7600, 0.9907), (0.69, 0.84)),
                 (closeup, 'lmc-roman-arc', 'Glowing gas among the stars of its bar' + _NEAR, (0.3200, 0.7184, 0.4500, 0.8816), (0.40, 0.78)),
                 (closeup, 'lmc-roman-bubble', 'A bubble of gas among millions of stars' + _NEAR, (0.3250, 0.4172, 0.4250, 0.5428), (0.385, 0.47))])
)

# Dense star fields compress badly; at 50 they look the same on screen and take about a third less room.
for _p in PHOTOS:
    if _p['name'] in {'andromeda', 'lmc', 'smc', 'milky-way-centre', 'milky-way', 'omega-centauri-core', 'omega-centauri', '47tuc',
                      'perseus', 'virgo', 'triangulum', 'antennae', 'ngc3603', 'pandora'} \
            or _p['name'].startswith(('milky-way-centre-roman', 'lmc-roman')):
        _p.setdefault('quality', 50)
