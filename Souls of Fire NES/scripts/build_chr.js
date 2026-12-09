/**
 * SOULS OF FIRE - NES 64KB CHR-ROM, Title Art, Pentagram Map & Ending Scene Generator
 * Generates:
 *   assets/chr_full.chr        (65536 bytes, 64 x 1KB MMC3 CHR banks)
 *   src/pentagram_data.inc     (Exact pentagram map nametable, attrs & 5 chord tile overlays)
 *   src/title_art.inc          (Title screen nametable & attrs for grass, split 45-deg swords, logo)
 *   src/ending_art.inc         (Ending green field, A+C tree, Kitsune & Penelo scene nametable & attrs)
 *   scratch/chr_preview_*.png  (Optional PNG previews for visual verification)
 */
const fs = require('fs');
const path = require('path');
const zlib = require('zlib');

const ROOT = path.resolve(__dirname, '..');
fs.mkdirSync(path.join(ROOT, 'assets'), { recursive: true });
fs.mkdirSync(path.join(ROOT, 'src'), { recursive: true });

const TOTAL_BANKS = 64; // 64 x 1KB = 64KB
const chr = Buffer.alloc(TOTAL_BANKS * 1024, 0);

// Write an 8x8 tile (array of 8 strings with '.', '1', '2', '3') into (bank1k, tileIdx 0..63)
function setTile(bank1k, tileIdx, rows) {
  const base = bank1k * 1024 + tileIdx * 16;
  for (let y = 0; y < 8; y++) {
    const r = (rows[y] || '........').padEnd(8, '.');
    let p0 = 0, p1 = 0;
    for (let x = 0; x < 8; x++) {
      const ch = r[x];
      const v = ch === '1' ? 1 : ch === '2' ? 2 : ch === '3' ? 3 : 0;
      p0 = (p0 << 1) | (v & 1);
      p1 = (p1 << 1) | ((v >> 1) & 1);
    }
    chr[base + y] = p0;
    chr[base + 8 + y] = p1;
  }
}

// Write a 2KB-addressed tile index (0..127) starting at even bank1k
function setTile2K(evenBank, idx, rows) {
  setTile(evenBank + (idx >> 6), idx & 63, rows);
}

// Helper: rasterize a multi-tile pixel buffer (W x H of values 0..3) into consecutive tiles
function packPixelGrid(bankStart, startTile, grid, wTiles, hTiles) {
  let idx = startTile;
  for (let ty = 0; ty < hTiles; ty++) {
    for (let tx = 0; tx < wTiles; tx++) {
      const rows = [];
      for (let py = 0; py < 8; py++) {
        let s = '';
        for (let px = 0; px < 8; px++) {
          const v = grid[ty * 8 + py][tx * 8 + px] || 0;
          s += v === 0 ? '.' : String(v);
        }
        rows.push(s);
      }
      setTile2K(bankStart, idx++, rows);
    }
  }
  return idx;
}

// Deduplicating tile packer for full-screen scenes (2KB = 128 tiles max per slot)
function packSceneTiles(evenBank, startIdx, maxIdx, pixelGrid, tileW, tileH) {
  const tileMap = new Map();
  const tiles = [];
  const nt = [];
  let nextIdx = startIdx;

  // Seed tile 0 (empty) if startIdx === 0
  function getTileKey(tx, ty) {
    let key = '';
    const rows = [];
    for (let py = 0; py < 8; py++) {
      let r = '';
      for (let px = 0; px < 8; px++) {
        const v = pixelGrid[ty * 8 + py][tx * 8 + px] || 0;
        r += v === 0 ? '.' : String(v);
      }
      rows.push(r);
      key += r;
    }
    return { key, rows };
  }

  for (let ty = 0; ty < tileH; ty++) {
    for (let tx = 0; tx < tileW; tx++) {
      const { key, rows } = getTileKey(tx, ty);
      if (key === '.'.repeat(64)) {
        nt.push(0);
        continue;
      }
      if (tileMap.has(key)) {
        nt.push(tileMap.get(key));
      } else {
        if (nextIdx > maxIdx) {
          // Reuse closest tile if full
          nt.push(startIdx);
        } else {
          const id = nextIdx++;
          tileMap.set(key, id);
          tiles.push({ id, rows });
          setTile2K(evenBank, id, rows);
          nt.push(id);
        }
      }
    }
  }
  return { nt, used: nextIdx - startIdx, nextIdx };
}

// ============================================================================
// 1. FONT & UI TILES (CHR_BG_FONT = Banks 0-1, indices $00..$7F)
// ============================================================================
const FONT_5X7 = {
  '0': ['01110','10001','10011','10101','11001','10001','01110'],
  '1': ['00100','01100','00100','00100','00100','00100','01110'],
  '2': ['01110','10001','00001','00110','01000','10000','11111'],
  '3': ['11110','00001','00001','01110','00001','00001','11110'],
  '4': ['00010','00110','01010','10010','11111','00010','00010'],
  '5': ['11111','10000','11110','00001','00001','10001','01110'],
  '6': ['01110','10000','11110','10001','10001','10001','01110'],
  '7': ['11111','00001','00010','00100','01000','01000','01000'],
  '8': ['01110','10001','10001','01110','10001','10001','01110'],
  '9': ['01110','10001','10001','01111','00001','00010','01100'],
  'A': ['01110','10001','10001','11111','10001','10001','10001'],
  'B': ['11110','10001','10001','11110','10001','10001','11110'],
  'C': ['01110','10001','10000','10000','10000','10001','01110'],
  'D': ['11100','10010','10001','10001','10001','10010','11100'],
  'E': ['11111','10000','10000','11110','10000','10000','11111'],
  'F': ['11111','10000','10000','11110','10000','10000','10000'],
  'G': ['01110','10001','10000','10111','10001','10001','01110'],
  'H': ['10001','10001','10001','11111','10001','10001','10001'],
  'I': ['01110','00100','00100','00100','00100','00100','01110'],
  'J': ['00111','00010','00010','00010','10010','10010','01100'],
  'K': ['10001','10010','10100','11000','10100','10010','10001'],
  'L': ['10000','10000','10000','10000','10000','10000','11111'],
  'M': ['10001','11011','10101','10101','10001','10001','10001'],
  'N': ['10001','11001','10101','10011','10001','10001','10001'],
  'O': ['01110','10001','10001','10001','10001','10001','01110'],
  'P': ['11110','10001','10001','11110','10000','10000','10000'],
  'Q': ['01110','10001','10001','10001','10101','10010','01101'],
  'R': ['11110','10001','10001','11110','10100','10010','10001'],
  'S': ['01111','10000','10000','01110','00001','00001','11110'],
  'T': ['11111','00100','00100','00100','00100','00100','00100'],
  'U': ['10001','10001','10001','10001','10001','10001','01110'],
  'V': ['10001','10001','10001','10001','10001','01010','00100'],
  'W': ['10001','10001','10001','10101','10101','11011','10001'],
  'X': ['10001','10001','01010','00100','01010','10001','10001'],
  'Y': ['10001','10001','01010','00100','00100','00100','00100'],
  'Z': ['11111','00001','00010','00100','01000','10000','11111'],
  ':': ['00000','00100','00100','00000','00100','00100','00000'],
  '.': ['00000','00000','00000','00000','00000','01100','01100'],
  '!': ['00100','00100','00100','00100','00100','00000','00100'],
  '?': ['01110','10001','00010','00100','00100','00000','00100'],
  '+': ['00000','00100','00100','11111','00100','00100','00000'],
  '-': ['00000','00000','00000','11111','00000','00000','00000'],
  '/': ['00001','00010','00010','00100','01000','01000','10000'],
  '>': ['10000','11000','11100','11110','11100','11000','10000'],
  "'": ['00100','00100','01000','00000','00000','00000','00000'],
  ',': ['00000','00000','00000','00000','00100','00100','01000'],
  ' ': ['00000','00000','00000','00000','00000','00000','00000'],
};

function makeFontTile(ch) {
  const g = FONT_5X7[ch] || FONT_5X7[' '];
  const rows = [];
  for (let y = 0; y < 8; y++) {
    let r = '';
    for (let x = 0; x < 8; x++) {
      const main = (y < 7 && x >= 1 && x <= 5 && g[y][x - 1] === '1');
      const shad = (y > 0 && y <= 7 && x >= 2 && x <= 6 && g[y - 1][x - 2] === '1');
      if (main) r += '3';
      else if (shad) r += '1';
      else r += '.';
    }
    rows.push(r);
  }
  return rows;
}

function writeFontBank(evenBank) {
  // $00: Empty
  setTile2K(evenBank, 0x00, Array(8).fill('........'));
  // $01-$09: Ornate RPG Frame
  setTile2K(evenBank, 0x01, ['........','.3333333','.3222222','.3211111','.321....','.321....','.321....','.321....']);
  setTile2K(evenBank, 0x02, ['........','33333333','22222222','11111111','........','........','........','........']);
  setTile2K(evenBank, 0x03, ['........','3333333.','2222223.','1111123.','....123.','....123.','....123.','....123.']);
  setTile2K(evenBank, 0x04, ['.321....','.321....','.321....','.321....','.321....','.321....','.321....','.321....']);
  setTile2K(evenBank, 0x05, Array(8).fill('........'));
  setTile2K(evenBank, 0x06, ['....123.','....123.','....123.','....123.','....123.','....123.','....123.','....123.']);
  setTile2K(evenBank, 0x07, ['.321....','.321....','.321....','.321....','.3211111','.3222222','.3333333','........']);
  setTile2K(evenBank, 0x08, ['........','........','........','........','11111111','22222222','33333333','........']);
  setTile2K(evenBank, 0x09, ['....123.','....123.','....123.','....123.','1111123.','2222223.','3333333.','........']);

  // $0A: Full Heart, $0B: Empty Heart
  setTile2K(evenBank, 0x0A, ['........','.22..22.','23222222','23222222','22222222','.222222.','..2222..','...22...']);
  setTile2K(evenBank, 0x0B, ['........','.11..11.','1..11..1','1......1','1......1','.1....1.','..1..1..','...11...']);
  // $0C: Fireball MP full, $0D: MP empty
  setTile2K(evenBank, 0x0C, ['...3....','..323...','.23322..','.23332..','.22322..','..222...','...2....','........']);
  setTile2K(evenBank, 0x0D, ['...1....','..1.1...','.1...1..','.1...1..','.1...1..','..1.1...','...1....','........']);
  // $0E: Sword icon, $0F: Scroll icon
  setTile2K(evenBank, 0x0E, ['......3.','.....32.','....32..','...32...','.2.2....','..2.....','.2.2....','2.......']);
  setTile2K(evenBank, 0x0F, ['.333333.','3222223.','.321123.','.322223.','.321123.','3222223.','.333333.','........']);

  // $10-$19: 0-9
  for (let i = 0; i < 10; i++) setTile2K(evenBank, 0x10 + i, makeFontTile(String(i)));
  setTile2K(evenBank, 0x1A, makeFontTile(':'));
  setTile2K(evenBank, 0x1B, makeFontTile('.'));
  setTile2K(evenBank, 0x1C, makeFontTile('!'));
  setTile2K(evenBank, 0x1D, makeFontTile('?'));
  setTile2K(evenBank, 0x1E, makeFontTile('+'));
  // $1F: Copyright (c)
  setTile2K(evenBank, 0x1F, ['..3333..','.3....3.','3..33..3','3.3....3','3.3....3','3..33..3','.3....3.','..3333..']);
  // $20: Space
  setTile2K(evenBank, 0x20, Array(8).fill('........'));
  // $21-$3A: A-Z
  for (let i = 0; i < 26; i++) setTile2K(evenBank, 0x21 + i, makeFontTile(String.fromCharCode(65 + i)));
  setTile2K(evenBank, 0x3B, makeFontTile('-'));
  setTile2K(evenBank, 0x3C, makeFontTile('/'));
  setTile2K(evenBank, 0x3D, makeFontTile('>'));
  setTile2K(evenBank, 0x3E, makeFontTile("'"));
  setTile2K(evenBank, 0x3F, makeFontTile(','));

  // $40-$49: 10 Distinct Mystery Rune Symbols (Scrolls 1..10 -> AL EJ AV EL LA)
  const RUNES = [
    ['...33...','..3..3..','.3.33.3.','3..33..3','33333333','..3..3..','.3....3.','........'], // 0: A (Triangle Sun)
    ['.33.....','.3.3....','.3..3...','.3...3..','.3..333.','.3....3.','.333333.','........'], // 1: L (Hooked Staff)
    ['.333333.','...33...','.333333.','...33...','.333333.','..3..3..','.3....3.','........'], // 2: E (Trident)
    ['..33333.','....3...','....3...','..3.3.3.','..3.3...','...33...','....3...','........'], // 3: J (Crescent Blade)
    ['...33...','.3.33.3.','3..33..3','33333333','...33...','..3..3..','.3....3.','........'], // 4: A2 (Star Spire)
    ['3.....3.','33...33.','.3...3..','.33.33..','..3.3...','..333...','...3....','........'], // 5: V (Twin Fang)
    ['.333333.','.3....3.','.333333.','...33...','.333333.','.3....3.','.333333.','........'], // 6: E2 (Hourglass)
    ['..33....','..3.3...','..3..3..','..3..3..','..33333.','.....3..','..33333.','........'], // 7: L2 (Serpent)
    ['.3..3...','.3..3...','.3..3...','.33333..','.3..3.3.','.3....3.','.333333.','........'], // 8: L3 (Twin Pillar)
    ['...33...','..3333..','.3.33.3.','33333333','.3.33.3.','..3..3..','.3....3.','........'], // 9: A3 (Diamond Crown)
  ];
  for (let i = 0; i < 10; i++) setTile2K(evenBank, 0x40 + i, RUNES[i]);

  // $4A: Gold Armor Icon, $4B: Silver Armor Icon, $4C: Star, $4D: Solid Block, $4E: Boss Bar Full, $4F: Boss Bar Empty
  setTile2K(evenBank, 0x4A, ['..2222..','.233332.','23322332','22233222','.233332.','.222222.','..2..2..','........']);
  setTile2K(evenBank, 0x4B, ['..3333..','.322223.','32233223','33322333','.322223.','.333333.','..3..3..','........']);
  setTile2K(evenBank, 0x4C, ['...3....','...3....','.3.3.3..','..333...','3333333.','..333...','.3.3.3..','...3....']);
  setTile2K(evenBank, 0x4D, Array(8).fill('11111111'));
  setTile2K(evenBank, 0x4E, ['........','22222222','33333333','22222222','22222222','11111111','........','........']);
  setTile2K(evenBank, 0x4F, ['........','11111111','1......1','1......1','1......1','11111111','........','........']);

  // $50-$53: Big decorative scroll edges for Temple reveal
  setTile2K(evenBank, 0x50, ['.2222222','23333333','23222222','23211111','2321....','.221....','..21....','..21....']);
  setTile2K(evenBank, 0x51, ['22222222','33333333','22222222','11111111','........','........','........','........']);
  setTile2K(evenBank, 0x52, ['2222222.','33333332','22222232','11111232','....1232','....122.','....12..','....12..']);
  setTile2K(evenBank, 0x53, ['..21....','..21....','.221....','2321....','23211111','23222222','23333333','.2222222']);
  setTile2K(evenBank, 0x54, ['....12..','....12..','....122.','....1232','11111232','22222232','33333332','2222222.']);
  setTile2K(evenBank, 0x55, ['..21....','..21....','..21....','..21....','..21....','..21....','..21....','..21....']);
  setTile2K(evenBank, 0x56, ['....12..','....12..','....12..','....12..','....12..','....12..','....12..','....12..']);
  // $57-$5A: Twinkling star tiles (for Title & Ending skies)
  setTile2K(evenBank, 0x57, ['........','........','...1....','..131...','...1....','........','........','........']);
  setTile2K(evenBank, 0x58, ['........','...2....','...3....','.23332..','...3....','...2....','........','........']);
  setTile2K(evenBank, 0x59, ['........','........','........','...2....','........','........','........','........']);
  setTile2K(evenBank, 0x5A, ['...1....','..121...','.12321..','1233321.','.12321..','..121...','...1....','........']);
}

writeFontBank(0); // CHR_BG_FONT = 0

// ============================================================================
// 2. KITSUNE SKELETON HUD PORTRAITS (CHR_BG_KITSUNE = Banks 2-3, tiles $80..$F7)
//    6 stages x (4x5 tiles = 20 tiles) = 120 tiles!
//    Palette: 0=black, 1=dark steel/bone shadow ($00), 2=silver/warm bone ($10), 3=bright gleam ($30)
// ============================================================================
function drawKitsunePortrait(stage) {
  // 32x40 canvas
  const W = 32, H = 40;
  const g = Array.from({ length: H }, () => Array(W).fill(0));
  const px = (x, y, c) => { if (x >= 0 && x < W && y >= 0 && y < H) g[y][x] = c; };
  const rect = (x, y, w, h, c) => { for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) px(x + i, y + j, c); };

  // Subtle dark HUD pedestal glow at bottom
  for (let x = 4; x < 28; x++) px(x, 38, 1);
  for (let x = 6; x < 26; x++) px(x, 39, 1);

  // --- SKULL / HELM (y=2..13, x=11..20) ---
  if (stage < 5) {
    // Classic expressive Skeleton Skull
    rect(12, 3, 8, 2, 3);
    rect(11, 5, 10, 5, 3);
    rect(12, 10, 8, 2, 2);
    rect(13, 12, 6, 2, 2);
    // Shading on skull sides
    px(11, 5, 2); px(20, 5, 2); px(11, 9, 1); px(20, 9, 1);
    // Eye sockets (dark with fierce pinpoint gleam)
    rect(12, 6, 3, 3, 0); rect(17, 6, 3, 3, 0);
    px(13, 7, 1); px(18, 7, 1);
    // Nose cavity & teeth
    px(15, 9, 0); px(16, 9, 0);
    px(13, 12, 0); px(15, 12, 0); px(17, 12, 0); px(19, 12, 0);
    // Neck spine
    rect(15, 14, 2, 2, 2);
  } else {
    // Stage 5: Fox-eared Silver Knight Helm over glowing skull!
    // Fox-like silver ear crests
    px(11, 1, 3); px(11, 2, 3); px(12, 2, 2); px(12, 3, 2);
    px(20, 1, 3); px(20, 2, 3); px(19, 2, 2); px(19, 3, 2);
    // Silver helmet dome
    rect(11, 3, 10, 3, 3);
    rect(10, 5, 12, 8, 2);
    rect(12, 4, 8, 2, 3);
    px(15, 3, 3); px(16, 3, 3); // crest ridge
    // Visor slit showing glowing skull eyes
    rect(11, 7, 10, 3, 0);
    px(13, 8, 3); px(18, 8, 3);
    // Chin guard
    rect(12, 11, 8, 3, 2);
    rect(14, 11, 4, 2, 3);
    px(11, 10, 1); px(20, 10, 1);
    // Armored gorget
    rect(13, 14, 6, 2, 3);
  }

  // --- TORSO / RIBCAGE (y=16..26, x=11..20) ---
  if (stage < 5) {
    // Bare ribs & spine
    rect(15, 16, 2, 11, 2); // spine
    for (const ry of [17, 19, 21, 23]) {
      rect(11, ry, 10, 1, 3);
      px(11, ry, 2); px(20, ry, 2);
    }
    // Pelvis
    rect(12, 25, 8, 2, 2);
    rect(13, 26, 6, 1, 1);
  } else {
    // Stage 5: Gleaming Silver Breastplate & Belt
    rect(10, 16, 12, 10, 2);
    rect(11, 16, 10, 4, 3);
    rect(12, 17, 2, 6, 3); // specular highlight
    rect(18, 17, 2, 6, 1); // shaded steel
    // Emblem on chest (twin diamond)
    px(15, 18, 1); px(16, 18, 1);
    px(14, 19, 1); px(17, 19, 1);
    px(15, 20, 1); px(16, 20, 1);
    // Silver waist belt & tassets
    rect(10, 24, 12, 2, 1);
    rect(14, 24, 4, 2, 3);
    rect(11, 26, 10, 2, 2);
  }

  // --- LEFT ARM (viewer's left, x=5..10, y=16..27) ---
  if (stage >= 1) {
    // Silver Pauldron + Armored Arm & Gauntlet!
    rect(6, 15, 5, 4, 3); // pauldron
    rect(6, 18, 5, 1, 1);
    rect(6, 19, 4, 5, 2); // arm plate
    rect(6, 19, 1, 5, 3); // gleam
    rect(5, 24, 5, 4, 3); // gauntlet
    rect(6, 25, 3, 2, 2);
    px(5, 27, 1); px(9, 27, 1);
  } else {
    // Bare bone left arm
    rect(8, 16, 3, 2, 2);
    rect(7, 18, 2, 5, 2);
    px(7, 18, 3);
    rect(6, 23, 3, 3, 2);
    px(6, 26, 1); px(8, 26, 1);
  }

  // --- RIGHT ARM (viewer's right, x=21..26, y=16..27) ---
  if (stage >= 2) {
    // Silver Pauldron + Armored Arm & Gauntlet!
    rect(21, 15, 5, 4, 3);
    rect(21, 18, 5, 1, 1);
    rect(22, 19, 4, 5, 2);
    rect(22, 19, 1, 5, 3);
    rect(22, 24, 5, 4, 3);
    rect(23, 25, 3, 2, 2);
    px(22, 27, 1); px(26, 27, 1);
  } else {
    // Bare bone right arm
    rect(21, 16, 3, 2, 2);
    rect(23, 18, 2, 5, 2);
    px(23, 18, 3);
    rect(23, 23, 3, 3, 2);
    px(23, 26, 1); px(25, 26, 1);
  }

  // --- LEFT LEG (viewer's left, x=10..15, y=27..37) ---
  if (stage >= 3) {
    // Silver Greave & Sabaton!
    rect(10, 27, 5, 4, 2);
    rect(11, 27, 2, 4, 3);
    rect(10, 31, 5, 2, 3); // knee guard
    rect(10, 33, 5, 3, 2);
    rect(11, 33, 1, 3, 3);
    rect(9, 36, 6, 2, 3);  // armored boot
    rect(9, 37, 6, 1, 1);
  } else {
    // Bare bone left leg
    rect(12, 27, 2, 5, 2);
    px(11, 31, 3); px(14, 31, 2); // knee
    rect(12, 32, 2, 4, 2);
    rect(10, 36, 4, 2, 2);
  }

  // --- RIGHT LEG (viewer's right, x=17..22, y=27..37) ---
  if (stage >= 4) {
    // Silver Greave & Sabaton!
    rect(17, 27, 5, 4, 2);
    rect(18, 27, 2, 4, 3);
    rect(17, 31, 5, 2, 3);
    rect(17, 33, 5, 3, 2);
    rect(18, 33, 1, 3, 3);
    rect(17, 36, 6, 2, 3);
    rect(17, 37, 6, 1, 1);
  } else {
    // Bare bone right leg
    rect(18, 27, 2, 5, 2);
    px(17, 31, 2); px(20, 31, 3);
    rect(18, 32, 2, 4, 2);
    rect(18, 36, 4, 2, 2);
  }

  return g;
}

for (let st = 0; st < 6; st++) {
  const g = drawKitsunePortrait(st);
  packPixelGrid(2, st * 20, g, 4, 5);
}

// ============================================================================
// 3. TITLE SCREEN ART (CHR_BG_TITLE0 = Banks 4-5, CHR_BG_TITLE1 = Banks 6-7)
//    - Banks 4-5 (R0): Font/UI/Stars + Grassy Field tiles ($60..$7F)
//    - Banks 6-7 (R1): 45-degree Leaning Silver (left) & Gold (right) Swords
//      sharing the same planted tip in the grassy field + "SOULS OF FIRE" banner!
// ============================================================================
writeFontBank(4); // Copy font/stars into Title R0 so PRESS START & credits work cleanly!

// Grassy meadow ground tiles in Bank 4-5 ($60..$6F)
setTile2K(4, 0x60, ['..3..2..','..2.32.2','3.222232','23222222','22212212','12112111','11111111','11111111']); // Tall lush grass edge A
setTile2K(4, 0x61, ['.2....3.','22.3..2.','22322.23','22222322','12212221','11121121','11111111','11111111']); // Tall lush grass edge B
setTile2K(4, 0x62, ['22122212','12112111','11111111','11211111','11111211','11111111','11111111','11111111']); // Meadow soil/grass fill A
setTile2K(4, 0x63, ['12112111','11111111','11121111','11111111','11111121','11111111','12111111','11111111']); // Meadow soil fill B
setTile2K(4, 0x64, ['...33...','..3223..','.221122.','22111122','11111111','11111111','11111111','11111111']); // Sword impact turf mound

// Now render the Title Screen center composition (32x20 tiles = 256x160 px, rows 2..21)
// into Banks 6-7 (R1 -> tile IDs $80..$FF, 128 tiles max)!
// Palette 0 (attrs=0): Sparkling Night Sky / White Text / Silver Sword ($0F, $00, $10, $30)
// Palette 1 (attrs=1): Golden Sword & "SOULS OF FIRE" Flame Gold ($0F, $16, $27, $38)
// Palette 2 (attrs=2): Grassy Field ($0F, $0A, $1A, $2A)
// Palette 3 (attrs=3): Twilight Indigo / Stars ($0F, $02, $12, $30)
const TW = 256, TH = 160; // Rows 2..21 (Y=16..175)
const titleGrid = Array.from({ length: TH }, () => Array(TW).fill(0));
const titleAttr = Array.from({ length: 10 }, () => Array(16).fill(0)); // 16x10 metatile palette map (covers rows 2..21)

function tPx(x, y, c) {
  const ix = Math.round(x), iy = Math.round(y);
  if (ix >= 0 && ix < TW && iy >= 0 && iy < TH) titleGrid[iy][ix] = c;
}

// Draw 45-degree leaning sword from tip (cx, cy) going up-left (dir=-1) or up-right (dir=+1)
function drawAngledSword(tipX, tipY, dir, len) {
  // Along blade vector u = (dir * 0.707, -0.707), perpendicular n = (0.707, dir * 0.707)
  // Step finely along length s = 0..len
  for (let s = 0; s <= len; s += 0.5) {
    const bx = tipX + dir * s * 0.7071;
    const by = tipY - s * 0.7071;
    // Blade taper near tip
    let halfW = s < 10 ? (s / 10) * 3.5 : 3.5;
    if (s > len - 18 && s < len - 13) {
      // Ornate Crossguard!
      for (let w = -11; w <= 11; w += 0.5) {
        const gx = bx + w * 0.7071;
        const gy = by + dir * w * 0.7071;
        const c = Math.abs(w) > 8 ? 3 : (Math.abs(s - (len - 15.5)) < 1.0 ? 3 : 2);
        tPx(gx, gy, c);
      }
    } else if (s >= len - 13 && s <= len - 3) {
      // Wrapped Hilt
      for (let w = -2; w <= 2; w += 0.5) {
        const hx = bx + w * 0.7071;
        const hy = by + dir * w * 0.7071;
        tPx(hx, hy, ((Math.floor(s) % 3) === 0) ? 1 : 2);
      }
    } else if (s > len - 3) {
      // Round Pommel Jewel
      for (let w = -3.5; w <= 3.5; w += 0.5) {
        const px2 = bx + w * 0.7071;
        const py2 = by + dir * w * 0.7071;
        tPx(px2, py2, Math.abs(w) < 1.8 ? 3 : 2);
      }
    } else {
      // Main Blade with bright edge + central fuller ridge
      for (let w = -halfW; w <= halfW; w += 0.5) {
        const kx = bx + w * 0.7071;
        const ky = by + dir * w * 0.7071;
        let c = 2;
        if (w * dir < -1.2) c = 3; // upper edge gleams bright
        else if (Math.abs(w) < 0.7) c = 1; // fuller groove
        else if (w * dir > 2.2) c = 1; // lower edge shadow
        tPx(kx, ky, c);
      }
    }
  }
}

// Tip meets at exact center ground: X=128, Y=154 (which is screen Y = 16+154 = 170, planted in grass!)
drawAngledSword(128, 154, -1, 118); // Left Silver Sword leaning -45 deg!
drawAngledSword(128, 154, +1, 118); // Right Gold Sword leaning +45 deg!

// Draw big stylized "SOULS" (row y=26..40) "OF" (y=46..56) "FIRE" (y=62..76) right BETWEEN the two leaning swords!
function drawBigText(text, centerX, topY, scaleX, scaleY) {
  const totalW = text.length * (6 * scaleX) - scaleX;
  let x0 = Math.floor(centerX - totalW / 2);
  for (let i = 0; i < text.length; i++) {
    const glyph = FONT_5X7[text[i]] || FONT_5X7[' '];
    for (let gy = 0; gy < 7; gy++) {
      for (let gx = 0; gx < 5; gx++) {
        if (glyph[gy][gx] === '1') {
          // Drop shadow first
          for (let sy = 0; sy < scaleY; sy++) {
            for (let sx = 0; sx < scaleX; sx++) {
              tPx(x0 + gx * scaleX + sx + 1, topY + gy * scaleY + sy + 1, 1);
            }
          }
        }
      }
    }
    for (let gy = 0; gy < 7; gy++) {
      for (let gx = 0; gx < 5; gx++) {
        if (glyph[gy][gx] === '1') {
          const col = gy < 2 ? 3 : gy < 5 ? 2 : 1; // Fiery vertical gradient!
          for (let sy = 0; sy < scaleY; sy++) {
            for (let sx = 0; sx < scaleX; sx++) {
              tPx(x0 + gx * scaleX + sx, topY + gy * scaleY + sy, col);
            }
          }
        }
      }
    }
    x0 += 6 * scaleX;
  }
}

drawBigText('SOULS', 128, 20, 2, 2);
drawBigText('OF', 128, 40, 2, 2);
drawBigText('FIRE', 128, 60, 2, 2);

// Pack only the NON-EMPTY tiles into Banks 6-7 (starting at tile index 0 -> tile ID $80..$FF in R1!)
// Wait: we want the swords and logo to stay within 128 tiles! Let's check tile count!
const titlePacked = packSceneTiles(6, 1, 127, titleGrid, 32, 20);
console.log(`Title screen split-swords + logo used ${titlePacked.used}/127 tiles in CHR_BG_TITLE1`);

// Assign Title palettes cleanly per 16x16 metatile:
// Left half (cols 0..7) = Palette 0 (Silver sword!) except logo center cols 5..10 rows 1..5 = Palette 1 (Gold/Fire logo!)
// Right half (cols 8..15) = Palette 1 (Gold sword & logo!)
for (let my = 0; my < 10; my++) {
  for (let mx = 0; mx < 16; mx++) {
    let p = mx < 8 ? 0 : 1;
    // Logo area is x=80..176 (mx=5..10), y=16..79 (my=1..4)
    if (mx >= 5 && mx <= 10 && my >= 1 && my <= 4) p = 1;
    // Center tip where silver meets gold: left is silver (0), right is gold (1)
    titleAttr[my][mx] = p;
  }
}

// Write src/title_art.inc (Nametable tiles for rows 2..21, with $80 offset for non-zero tiles!)
{
  let out = '; Auto-generated by scripts/build_chr.js - Title Screen Split Swords & Logo\n';
  out += 'title_swords_nt:\n';
  for (let r = 0; r < 20; r++) {
    const rowBytes = [];
    for (let c = 0; c < 32; c++) {
      const t = titlePacked.nt[r * 32 + c];
      rowBytes.push(t === 0 ? '$00' : '$' + (0x80 + t).toString(16).toUpperCase().padStart(2, '0'));
    }
    out += '    .byte ' + rowBytes.slice(0, 16).join(',') + '\n';
    out += '    .byte ' + rowBytes.slice(16, 32).join(',') + '\n';
  }
  // Full 64-byte attribute table for title screen
  // Rows 0..1 (my=0) = sky pal 0, Rows 2..21 (my=1..10 -> wait: screen row 2..21 = 10 metatiles starting at row 2!
  // Let's map screen metatile rows 0..14 properly:
  // row 0..1 (sy=0): sky pal 3
  // row 2..21 (sy=1..10): titleAttr[sy-1][mx]
  // row 22..23 (sy=11): grassy field pal 2!
  // row 24..25 (sy=12): grassy field / PRESS START pal 0!
  // row 26..29 (sy=13..14): credits pal 0!
  const fullMeta = Array.from({ length: 16 }, () => Array(16).fill(0));
  for (let mx = 0; mx < 16; mx++) {
    fullMeta[0][mx] = 3;
    for (let my = 0; my < 10; my++) fullMeta[my + 1][mx] = titleAttr[my][mx];
    fullMeta[11][mx] = 2; // Grassy field!
    fullMeta[12][mx] = 0; // PRESS START
    fullMeta[13][mx] = 0; // © 2026 / Author
    fullMeta[14][mx] = 0;
  }
  // Also make the bottom grass row of the sword tip (sy=10, rows 20..21) grass green EXCEPT center tip cols 7..8!
  for (let mx = 0; mx < 16; mx++) {
    if (mx < 7 || mx > 8) fullMeta[10][mx] = 2;
  }
  out += 'title_attr_tbl:\n';
  const attrBytes = [];
  for (let ay = 0; ay < 8; ay++) {
    for (let ax = 0; ax < 8; ax++) {
      const tl = fullMeta[ay * 2][ax * 2];
      const tr = fullMeta[ay * 2][ax * 2 + 1];
      const bl = fullMeta[ay * 2 + 1][ax * 2];
      const br = fullMeta[ay * 2 + 1][ax * 2 + 1];
      attrBytes.push('$' + (tl | (tr << 2) | (bl << 4) | (br << 6)).toString(16).toUpperCase().padStart(2, '0'));
    }
  }
  for (let i = 0; i < 64; i += 16) out += '    .byte ' + attrBytes.slice(i, i + 16).join(',') + '\n';
  fs.writeFileSync(path.join(ROOT, 'src', 'title_art.inc'), out);
}

// ============================================================================
// 4. PENTAGRAM OVERWORLD ART (CHR_BG_MAP0 = Banks 8-9, CHR_BG_MAP1 = Banks 10-11)
// ============================================================================
// Banks 8-9 (R0, $00..$7F): Overworld terrain, trees, mountains, 5 Dungeon Gates, Central Temple
setTile2K(8, 0x00, Array(8).fill('........')); // Dark meadow ground
setTile2K(8, 0x01, ['........','..1.....','.121....','........','.....1..','....121.','........','........']); // Grass tufts
setTile2K(8, 0x02, ['..1111..','.122221.','12233221','12222221','.112211.','...11...','...11...','..1111..']); // Pine tree
setTile2K(8, 0x03, ['...33...','..3223..','.322123.','32111123','21111112','11111111','11111111','........']); // Mountain peak
setTile2K(8, 0x04, ['........','..1111..','.122221.','12222221','.122221.','..1111..','........','........']); // Path stone
// Dungeon Castle Gate (2x2 metatiles: $10,$11 / $12,$13)
setTile2K(8, 0x10, ['3.3.3.3.','33333333','22222222','21221222','22222222','22211111','221.....','221.....']);
setTile2K(8, 0x11, ['.3.3.3.3','33333333','22222222','22212212','22222222','11111222','.....122','.....122']);
setTile2K(8, 0x12, ['221.....','221.....','221.....','221.....','221.....','221.....','22222222','11111111']);
setTile2K(8, 0x13, ['.....122','.....122','.....122','.....122','.....122','.....122','22222222','11111111']);
// Cleared Dungeon Gate (gleaming crown flag on top: $14,$15 / $16,$17)
setTile2K(8, 0x14, ['..333...','3.323.3.','33333333','22222222','22233333','22322222','22322222','22322222']);
setTile2K(8, 0x15, ['...333..','.3.323.3','33333333','22222222','33333222','22222322','22222322','22222322']);
setTile2K(8, 0x16, ['22322222','22323322','22323322','22322222','22322222','22322222','33333333','22222222']);
setTile2K(8, 0x17, ['22222322','22332322','22332322','22222322','22222322','22222322','33333333','22222222']);
// Central Grand Temple (4x3 tiles: $20..$2B)
setTile2K(8, 0x20, ['........','.......3','.....333','...33222','.3322222','33333333','22222222','.321321.']);
setTile2K(8, 0x21, ['......33','....3322','..332223','33222333','22223322','33333333','22222222','.321321.']);
setTile2K(8, 0x22, ['33......','2233....','322233..','33322233','22332222','33333333','22222222','.123123.']);
setTile2K(8, 0x23, ['........','3.......','333.....','22233...','2222233.','33333333','22222222','.123123.']);
setTile2K(8, 0x24, ['.321321.','.321321.','.321321.','.321321.','.321321.','.321321.','.321321.','.321321.']);
setTile2K(8, 0x25, ['.321....','.321..33','.321.32.','.321.3..','.321.3..','.321.3..','.321.3..','.321.3..']);
setTile2K(8, 0x26, ['....123.','33..123.','.23.123.','..3.123.','..3.123.','..3.123.','..3.123.','..3.123.']);
setTile2K(8, 0x27, ['.123123.','.123123.','.123123.','.123123.','.123123.','.123123.','.123123.','.123123.']);
setTile2K(8, 0x28, ['33333333','22222222','33333333','11111111','........','........','........','........']);
setTile2K(8, 0x29, ['33333333','22222222','33333333','11111111','........','........','........','........']);
setTile2K(8, 0x2A, ['33333333','22222222','33333333','11111111','........','........','........','........']);
setTile2K(8, 0x2B, ['33333333','22222222','33333333','11111111','........','........','........','........']);
// Dungeon number badges 1-5 ($31..$35)
for (let i = 1; i <= 5; i++) setTile2K(8, 0x30 + i, makeFontTile(String(i)));
// Border wall & message box tiles copy into $40..$7F? Actually we swap R0 to Font when showing overworld message box or use bottom HUD!
// Still put mini font A-Z, space, punct into Bank 8? No, we have $40..$7F = 64 tiles, enough for full A-Z + space + period!
setTile2K(8, 0x40, Array(8).fill('........')); // space
for (let i = 0; i < 26; i++) setTile2K(8, 0x41 + i, makeFontTile(String.fromCharCode(65 + i)));
setTile2K(8, 0x5B, makeFontTile('.'));
setTile2K(8, 0x5C, makeFontTile('!'));
setTile2K(8, 0x5D, makeFontTile(':'));
setTile2K(8, 0x5E, makeFontTile('/'));
for (let i = 0; i < 10; i++) setTile2K(8, 0x60 + i, makeFontTile(String(i)));

// Now mathematically rasterize the EXACT 5-pointed Pentagram in Banks 10-11 (R1 -> tile IDs $80..$FF)!
// 5 Pentagram Vertices (in pixel coordinates inside 256x176 overworld playfield):
//   D1 (Top):          (128, 24)  -> tile (16, 3)
//   D2 (Bottom-Right): (192, 152) -> tile (24, 19)
//   D3 (Top-Left):     (48,  68)  -> tile (6, 8)
//   D4 (Top-Right):    (208, 68)  -> tile (26, 8)
//   D5 (Bottom-Left):  (64,  152) -> tile (8, 19)
//   Central Temple:    (128, 96)  -> tiles (14..17, 10..12)
// Notice the star chord sequence:
//   Chord 0 (guides to D1 -> D2): D1(128,24) -> D2(192,152)
//   Chord 1 (guides to D3):       D2(192,152) -> D3(48,68)
//   Chord 2 (guides to D4):       D3(48,68)  -> D4(208,68)
//   Chord 3 (guides to D5):       D4(208,68) -> D5(64,152)
//   Chord 4 (closes pentagram!):  D5(64,152) -> D1(128,24)
const VERTS = [
  { x: 128, y: 24 },  // D1 Top
  { x: 192, y: 152 }, // D2 Bottom-Right
  { x: 48,  y: 68 },  // D3 Top-Left
  { x: 208, y: 68 },  // D4 Top-Right
  { x: 64,  y: 152 }, // D5 Bottom-Left
];
const CHORDS = [
  [0, 1], // D1 -> D2
  [1, 2], // D2 -> D3
  [2, 3], // D3 -> D4
  [3, 4], // D4 -> D5
  [4, 0], // D5 -> D1
];

const owLineGrid = Array.from({ length: 176 }, () => Array(256).fill(0));
const pentaTileMap = new Map();
let pentaNextId = 1;
const chordTileEntries = [[], [], [], [], []]; // list of {tx, ty, tileId} per chord (cumulative!)

function packSingleTileAt(grid, tx, ty) {
  let key = '';
  const rows = [];
  for (let py = 0; py < 8; py++) {
    let r = '';
    for (let px2 = 0; px2 < 8; px2++) {
      const v = grid[ty * 8 + py][tx * 8 + px2] || 0;
      r += v === 0 ? '.' : String(v);
    }
    rows.push(r);
    key += r;
  }
  if (key === '.'.repeat(64)) return 0;
  if (pentaTileMap.has(key)) return pentaTileMap.get(key);
  if (pentaNextId <= 127) {
    const id = pentaNextId++;
    pentaTileMap.set(key, id);
    setTile2K(10, id, rows);
    return id;
  }
  return 1;
}

function rasterLine(x0, y0, x1, y1, chordIdx) {
  const steps = Math.max(Math.abs(x1 - x0), Math.abs(y1 - y0)) * 2;
  const touched = new Map();
  for (let i = 0; i <= steps; i++) {
    const t = i / steps;
    const x = Math.round(x0 + (x1 - x0) * t);
    const y = Math.round(y0 + (y1 - y0) * t);
    const tx = x >> 3, ty = y >> 3;
    const inTemple = (tx >= 14 && tx <= 17 && ty >= 10 && ty <= 12);
    let inGate = false;
    for (const v of VERTS) {
      const gx = (v.x >> 3) - 1, gy = (v.y >> 3) - 1;
      if (tx >= gx && tx <= gx + 1 && ty >= gy && ty <= gy + 1) inGate = true;
    }
    if (inTemple || inGate) continue;
    for (let dy = -1; dy <= 1; dy++) {
      for (let dx = -1; dx <= 1; dx++) {
        const px2 = x + dx, py2 = y + dy;
        if (px2 >= 0 && px2 < 256 && py2 >= 0 && py2 < 176) {
          const c = (dx === 0 && dy === 0) ? 3 : ((Math.abs(dx) + Math.abs(dy) === 1) ? 2 : 1);
          if (c > owLineGrid[py2][px2]) owLineGrid[py2][px2] = c;
          const ttx = px2 >> 3, tty = py2 >> 3;
          touched.set(tty * 32 + ttx, { tx: ttx, ty: tty });
        }
      }
    }
  }
  // Pack each tile touched by THIS chord right now (cumulative, zero future chord bleed!)
  for (const { tx, ty } of touched.values()) {
    const tid = packSingleTileAt(owLineGrid, tx, ty);
    if (tid > 0) chordTileEntries[chordIdx].push({ tx, ty, tid });
  }
}

for (let c = 0; c < 5; c++) {
  const a = VERTS[CHORDS[c][0]], b = VERTS[CHORDS[c][1]];
  rasterLine(a.x, a.y, b.x, b.y, c);
}
console.log(`Pentagram overworld lines used ${pentaNextId - 1}/127 tiles in CHR_BG_MAP1`);

// Write src/pentagram_data.inc
{
  let out = '; Auto-generated by scripts/build_chr.js - Pentagram Overworld Lines & Chords\n';
  for (let c = 0; c < 5; c++) {
    out += `penta_chord_${c}:\n`;
    const list = chordTileEntries[c];
    out += `    .byte ${list.length}\n`;
    for (const { tx, ty, tid } of list) {
      const tile = 0x80 + tid;
      const addr = 0x2000 + ty * 32 + tx;
      out += `    .byte $${((addr >> 8) & 0xFF).toString(16).toUpperCase().padStart(2,'0')}, $${(addr & 0xFF).toString(16).toUpperCase().padStart(2,'0')}, $${tile.toString(16).toUpperCase().padStart(2,'0')}\n`;
    }
  }
  out += 'penta_chord_lo: .byte <penta_chord_0, <penta_chord_1, <penta_chord_2, <penta_chord_3, <penta_chord_4\n';
  out += 'penta_chord_hi: .byte >penta_chord_0, >penta_chord_1, >penta_chord_2, >penta_chord_3, >penta_chord_4\n';
  // Also emit interpolated pulse-orb waypoints (16 points per chord!) so a blazing star orb travels along the active pulsing pentagram line!
  for (let c = 0; c < 5; c++) {
    const a = VERTS[CHORDS[c][0]], b = VERTS[CHORDS[c][1]];
    const xs = [], ys = [];
    for (let i = 0; i < 16; i++) {
      const t = i / 15;
      xs.push(Math.round(a.x + (b.x - a.x) * t));
      ys.push(Math.round(a.y + (b.y - a.y) * t));
    }
    out += `penta_orb_x_${c}: .byte ${xs.join(',')}\n`;
    out += `penta_orb_y_${c}: .byte ${ys.join(',')}\n`;
  }
  out += 'penta_orb_x_lo: .byte <penta_orb_x_0, <penta_orb_x_1, <penta_orb_x_2, <penta_orb_x_3, <penta_orb_x_4\n';
  out += 'penta_orb_x_hi: .byte >penta_orb_x_0, >penta_orb_x_1, >penta_orb_x_2, >penta_orb_x_3, >penta_orb_x_4\n';
  out += 'penta_orb_y_lo: .byte <penta_orb_y_0, <penta_orb_y_1, <penta_orb_y_2, <penta_orb_y_3, <penta_orb_y_4\n';
  out += 'penta_orb_y_hi: .byte >penta_orb_y_0, >penta_orb_y_1, >penta_orb_y_2, >penta_orb_y_3, >penta_orb_y_4\n';
  fs.writeFileSync(path.join(ROOT, 'src', 'pentagram_data.inc'), out);
}

// ============================================================================
// 5. DUNGEON TILESETS (CHR_BG_DUNG_A = 12-13, CHR_BG_DUNG_B = 14-15)
//    Metatile 0..15 each uses 4 tiles: (mt*4 + 0, +1, +2, +3) for TL, TR, BL, BR
//    That's 64 tiles total ($00..$3F in R0)! Plus extra decorative/banner tiles in $40..$7F!
// ============================================================================
function buildDungeonTileset(evenBank, style) {
  const putMT = (mt, tl, tr, bl, br) => {
    setTile2K(evenBank, mt * 4 + 0, tl);
    setTile2K(evenBank, mt * 4 + 1, tr);
    setTile2K(evenBank, mt * 4 + 2, bl);
    setTile2K(evenBank, mt * 4 + 3, br);
  };
  const empty = Array(8).fill('........');
  // 0: MT_AIR (subtle stone background ambiance)
  putMT(0, empty, empty, empty, empty);

  // 1: MT_SOLID (Rich beveled dungeon masonry bricks)
  if (style === 'A') {
    const b1 = ['11111111','13333332','13222221','12222221','12221111','12212332','12212221','11111111'];
    const b2 = ['11111111','33321332','22211221','22211221','11111221','23321221','22211221','11111111'];
    putMT(1, b1, b2, b2, b1);
  } else {
    // Ancient temple carved blocks (for swamp / frost / gilded reef)
    const b1 = ['11111111','13333331','13222211','13211211','13211211','13222211','11111111','12222221'];
    const b2 = ['11111111','13333331','13222211','13233211','13233211','13222211','11111111','12222221'];
    putMT(1, b1, b2, b2, b1);
  }

  // 2: MT_FLOOR (Walkable stone slab with crisp bright top rim)
  const flT = ['33333333','22222222','11111111','12222212','12222212','12111112','12222221','11111111'];
  const flB = ['12221222','12221222','11111111','22122221','22122221','11111111','12222122','11111111'];
  putMT(2, flT, flT, flB, flB);

  // 3: MT_PLAT (One-way wooden/stone bridge ledge)
  const plL = ['33333333','22222222','11111111','.21..21.','.11..11.','........','........','........'];
  const plR = ['33333333','22222222','11111111','.12..12.','.11..11.','........','........','........'];
  putMT(3, plL, plR, empty, empty);

  // 4: MT_SPIKE (Razor floor spikes)
  const sp = ['...3....','...3....','..323...','..322...','.3221...','.3221...','322111..','11111111'];
  putMT(4, empty, empty, sp, sp);

  // 5: MT_LADDER (Climbable iron/timber ladder)
  const ladL = ['.32.....','.3233333','.3211111','.32.....','.32.....','.3233333','.3211111','.32.....'];
  const ladR = ['.....23.','3333323.','1111123.','.....23.','.....23.','3333323.','1111123.','.....23.'];
  putMT(5, ladL, ladR, ladL, ladR);

  // 6: MT_PILLAR (Background decorative fluted stone column)
  const pilL = ['..12321.','..12321.','..12321.','..12321.','..12321.','..12321.','..12321.','..12321.'];
  const pilR = ['.12321..','.12321..','.12321..','.12321..','.12321..','.12321..','.12321..','.12321..'];
  putMT(6, pilL, pilR, pilL, pilR);

  // 7: MT_TORCH (Wall sconce with blazing flame!)
  const torTL = ['......3.','.....32.','....332.','....232.','.....22.','....111.','.....1..','.....1..'];
  const torTR = ['.3......','23......','233.....','232.....','22......','111.....','1.......','1.......'];
  const torBL = ['......1.','......1.','.....11.','........','........','........','........','........'];
  const torBR = ['.1......','.1......','.11.....','........','........','........','........','........'];
  putMT(7, torTL, torTR, torBL, torBR);

  // 8: MT_EXIT_L, 9: MT_EXIT_R (Glowing arched doorway!)
  const drTL = ['..333333','.3222222','321.....','321.....','321.....','321.....','321.....','321.....'];
  const drTR = ['333333..','2222223.','.....123','.....123','.....123','.....123','.....123','.....123'];
  const drBL = ['321.....','321.....','321.....','321.....','321.....','321.....','321.....','333.....'];
  const drBR = ['.....123','.....123','.....123','.....123','.....123','.....123','.....123','.....333'];
  putMT(8, drTL, drTR, drBL, drBR);
  putMT(9, drTL, drTR, drBL, drBR);

  // 10: MT_EXIT_UP, 11: MT_EXIT_DN (Shaft opening with ladder)
  putMT(10, ladL, ladR, ladL, ladR);
  putMT(11, ladL, ladR, ladL, ladR);

  // 12: MT_WATER (Bubbling lava / acid / abyss hazard!)
  const watT = ['........','.33..33.','32233223','22122212','21122112','11111111','12111211','11111111'];
  const watB = ['11211111','11111211','11111111','12111111','11111121','11111111','11121111','11111111'];
  putMT(12, watT, watT, watB, watB);

  // 13: MT_CHECKPT (Checkpoint Fire Brazier!)
  const cpTL = ['......3.','.....32.','....332.','....232.','...3333.','..22222.','...1222.','....122.'];
  const cpTR = ['.3......','23......','233.....','232.....','3333....','22222...','2221....','221.....'];
  const cpBL = ['.....12.','.....12.','....122.','...2222.','..33333.','.222222.','1111111.','11111111'];
  const cpBR = ['21......','21......','221.....','2222....','33333...','222222..','.1111111','11111111'];
  putMT(13, cpTL, cpTR, cpBL, cpBR);

  // 14: MT_SWORD_PED (Dungeon 1 Sword Pedestal!)
  const swTL = ['......3.','......3.','......2.','......2.','....3333','......2.','.....12.','....122.'];
  const swTR = ['.2......','.2......','.3......','.3......','3333....','.2......','.21.....','.221....'];
  const swBL = ['...33333','..322222','..211111','..21....','..21....','.3333333','22222222','11111111'];
  const swBR = ['33333...','222223..','111112..','....12..','....12..','3333333.','22222222','11111111'];
  putMT(14, swTL, swTR, swBL, swBR);

  // 15: MT_SCROLL_PED (Glowing Scroll Shrine Pedestal!)
  const scTL = ['........','....3333','...32222','....3212','....3222','...32222','....3333','........'];
  const scTR = ['........','3333....','22223...','2123....','2223....','22223...','3333....','........'];
  putMT(15, scTL, scTR, swBL, swBR);
}

buildDungeonTileset(12, 'A'); // CHR_BG_DUNG_A
buildDungeonTileset(14, 'B'); // CHR_BG_DUNG_B

// ============================================================================
// 6. ENDING ILLUSTRATION: KITSUNE & PENELO IN GREEN FIELD UNDER "A+C" TREE!
//    CHR_BG_END0 (Banks 16-17 -> R0) + CHR_BG_END1 (Banks 18-19 -> R1)
//    We have 256 tiles total across R0 (128) + R1 (128) for a rich 32x19 postcard scene
//    (rows 0..18 = 152px illustration, rows 19..27 = love story dialogue box using HUD/font!)
// ============================================================================
const EW = 256, EH = 160; // 32 x 20 tiles (exact 16x16 attribute boundary at row 20!)
const endGrid = Array.from({ length: EH }, () => Array(EW).fill(0));
const endMeta = Array.from({ length: 10 }, () => Array(16).fill(0));
function ePx(x, y, c) {
  const ix = Math.round(x), iy = Math.round(y);
  if (ix >= 0 && ix < EW && iy >= 0 && iy < EH) endGrid[iy][ix] = c;
}
function eRect(x, y, w, h, c) { for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) ePx(x + i, y + j, c); }
function eDisc(cx, cy, r, c) {
  for (let y = -r; y <= r; y++) for (let x = -r; x <= r; x++)
    if (x * x + y * y <= r * r) ePx(cx + x, cy + y, c);
}

// Palettes for Ending Postcard:
// Pal 0 (Green Field & Tree Leaves): $21 (sky blue!), $0A (deep green), $1A (meadow green), $2A (sunlit leaf)
// Pal 1 (Oak Trunk & "A+C" Carved Bark): $21 (sky), $07 (dark bark), $17 (warm brown), $38 (carved light wood!)
// Pal 2 (Kitsune - Silver Armored Skeleton): $21 (sky), $00 (dark steel), $10 (silver), $30 (white bone/gleam)
// Pal 3 (Penelo - Yellow Armored Shark): $21 (sky), $17 (shadow gold), $28 (bright yellow shark/gold), $38 (cream highlight)

// 1. Soft distant rolling hills (y = 108..151) - clean tile-friendly waves so zero tiles overflow!
for (let x = 0; x < EW; x++) {
  const hillY = 112 + (((x >> 4) % 2 === 0) ? 0 : 2);
  for (let y = hillY; y < EH; y++) {
    let c = (y - hillY < 3) ? 3 : ((y < 128) ? 2 : 1);
    if (y === 120 && (x % 16 === 4 || x % 16 === 11)) c = 3; // neat meadow wildflowers
    ePx(x, y, c);
  }
}

// 2. Majestic Oak Tree Trunk on the left-center (x = 48..95, y = 40..136) -> metatile cols 3..5!
for (let y = 42; y <= 134; y++) {
  const flare = y > 120 ? (y - 120) * 0.5 : 0;
  const xL = Math.round(52 - flare);
  const xR = Math.round(92 + flare);
  for (let x = xL; x <= xR; x++) {
    let c = 2;
    if (x - xL < 4) c = 1;
    else if (xR - x < 5) c = 1;
    else if (x % 8 === 0) c = 1; // clean vertical bark texture grain
    ePx(x, y, c);
  }
}

// Carve crisp, unmistakable "A+C" right into the Oak Tree bark (x=56..88, y=72..92)!
// Carved wood uses bright color 3 with dark recessed edge 1!
function drawCarvedChar(ch, ox, oy) {
  const g = FONT_5X7[ch];
  for (let gy = 0; gy < 7; gy++) {
    for (let gx = 0; gx < 5; gx++) {
      if (g[gy][gx] === '1') {
        eRect(ox + gx * 2, oy + gy * 2, 2, 2, 1);       // carved shadow
        eRect(ox + gx * 2 + 1, oy + gy * 2 + 1, 2, 2, 3); // bright inner bark
      }
    }
  }
}
// Light recessed bark plaque around A+C
eRect(55, 70, 35, 21, 1);
eRect(56, 71, 33, 19, 2);
drawCarvedChar('A', 57, 73);
drawCarvedChar('+', 67, 73);
drawCarvedChar('C', 77, 73);

// 3. Lush Oak Tree Canopy overhanging the whole left & center (y = 0..56, x = 8..184)
const canopyClusters = [
  [36, 36, 26], [68, 26, 30], [104, 24, 30], [142, 30, 26], [170, 40, 20], [50, 44, 22], [124, 42, 22]
];
for (const [cx, cy, r] of canopyClusters) eDisc(cx, cy, r, 1);
for (const [cx, cy, r] of canopyClusters) eDisc(cx, cy - 3, r - 4, 2);
for (const [cx, cy, r] of canopyClusters) eDisc(cx - 2, cy - 8, Math.max(4, r - 11), 3);

// 4. KITSUNE (White Fox with Red Ear Tips & Silver Armor!) sitting under the tree at x=112..143 (cols 7..8), y=80..126!
//    BG Palette 2: $21 (sky), 1=$16 (crimson red ear tips & nose!), 2=$10 (silver armor!), 3=$30 (snow-white fox fur!)
{
  const kx = 116, ky = 84;
  // Tall adorable pointed White Fox Ears with bright RED ear tips (y=80..85 -> 100% inside my=5 BG2 Red/Silver/White!)
  ePx(kx + 4, ky - 4, 1); ePx(kx + 5, ky - 4, 1);
  eRect(kx + 4, ky - 3, 3, 2, 1); eRect(kx + 4, ky - 1, 4, 3, 3);
  ePx(kx + 13, ky - 4, 1); ePx(kx + 14, ky - 4, 1);
  eRect(kx + 12, ky - 3, 3, 2, 1); eRect(kx + 11, ky - 1, 4, 3, 3);
  // Soft rounded snow-white fox head facing gently right toward Penelo!
  eRect(kx + 4, ky + 2, 12, 10, 3);
  eRect(kx + 14, ky + 6, 4, 4, 3);  // cute fox muzzle
  ePx(kx + 17, ky + 6, 1);          // cute nose tip
  eRect(kx + 5, ky + 3, 3, 7, 2);   // soft silver cheek shading
  ePx(kx + 11, ky + 6, 1); ePx(kx + 12, ky + 6, 1); // warm happy closed-eye smile!
  // Gleaming Silver Knight Armor torso + fox collar
  eRect(kx + 5, ky + 12, 10, 2, 3); // fluffy white neck ruff
  eRect(kx + 3, ky + 14, 15, 14, 2);
  eRect(kx + 5, ky + 15, 10, 5, 3); // gleaming silver chest highlight
  ePx(kx + 10, ky + 17, 1);         // tiny red heart/crest on silver armor
  // Silver armored arm reaching warmly around Penelo!
  eRect(kx + 14, ky + 16, 13, 5, 2);
  eRect(kx + 15, ky + 16, 11, 2, 3);
  // Silver armored legs sitting neatly on green meadow (y <= 126)
  eRect(kx + 3, ky + 28, 16, 8, 2);
  eRect(kx + 5, ky + 29, 10, 3, 3);
  eRect(kx + 16, ky + 31, 9, 6, 2);
  eRect(kx + 17, ky + 31, 7, 2, 3);
}

// 5. PENELO (Yellow Shark with Golden Armor! Purple Hair & 3-Black-Striped Tail layered via Hardware Sprites!)
//    BG Palette 3: $21 (sky), 1=$0F (crisp black outline & eyes!), 2=$28 (bright sunny yellow shark & gold!), 3=$38 (cream highlight!)
{
  const px0 = 144, py0 = 80;
  // Cute Yellow Shark Head leaning lovingly toward Kitsune! (Purple hair sprite layers cleanly over top!)
  eRect(px0 + 4, py0 + 3, 14, 11, 2);
  eRect(px0 + 1, py0 + 6, 5, 5, 2);   // adorable shark snout facing Kitsune
  eRect(px0 + 2, py0 + 10, 10, 4, 3); // soft cream shark lower jaw
  ePx(px0 + 6, py0 + 7, 1); ePx(px0 + 7, py0 + 7, 1); // happy smiling eye!
  ePx(px0 + 13, py0 + 10, 1); ePx(px0 + 15, py0 + 10, 1); // subtle shark gills
  // Golden Armored Torso
  eRect(px0 + 4, py0 + 14, 14, 15, 2);
  eRect(px0 + 6, py0 + 15, 10, 5, 3); // gleaming gold breastplate
  ePx(px0 + 4, py0 + 20, 1); ePx(px0 + 17, py0 + 20, 1); // crisp belt trim
  // Golden arm resting affectionately against Kitsune!
  eRect(px0 + 0, py0 + 19, 8, 4, 3);
  // Golden armored legs sitting neatly on meadow (y <= 126; 3-black-striped shark tail sprite sweeps right!)
  eRect(px0 + 3, py0 + 29, 15, 8, 2);
  eRect(px0 + 5, py0 + 30, 10, 3, 3);
  eRect(px0 + 16, py0 + 31, 4, 5, 2); // tail base connecting cleanly into 3-black-striped tail sprite!
}

// 6. Little glowing heart floating right above Kitsune & Penelo!
const hrt = ['..22..22..','.23322332.','.23333332.','..233332..','...2332...','....22....'];
for (let j = 0; j < hrt.length; j++) for (let i = 0; i < hrt[j].length; i++)
  if (hrt[j][i] !== '.') ePx(134 + i, 68 + j, Number(hrt[j][i]));

// Assign palettes per 16x16 metatile (16 cols x 10 rows):
for (let my = 0; my < 10; my++) {
  for (let mx = 0; mx < 16; mx++) {
    let p = 0; // default lush green meadow & oak leaves (keeps row my=8..9 100% green meadow!)
    // Oak trunk + A+C bark: cols 3..5, rows 3..7 (y=48..127)
    if (mx >= 3 && mx <= 5 && my >= 3 && my <= 7) p = 1;
    // Kitsune (Silver skeleton): cols 7..8, rows 5..7 (y=80..127)
    if (mx >= 7 && mx <= 8 && my >= 5 && my <= 7) p = 2;
    // Penelo (Yellow armored shark): cols 9..10, rows 5..7 (y=80..127)
    if (mx >= 9 && mx <= 10 && my >= 5 && my <= 7) p = 3;
    // Floating heart above them: col 8, row 4
    if (mx === 8 && my === 4) p = 3;
    endMeta[my][mx] = p;
  }
}

// Pack Ending Postcard tiles across Banks 16-17 (R0, up to 127 tiles) AND Banks 18-19 (R1, up to 128 tiles) = 255 tiles!
{
  const tileMap = new Map();
  const nt = [];
  let nextId = 1; // 0 = empty sky
  setTile2K(16, 0, Array(8).fill('........'));

  for (let ty = 0; ty < 20; ty++) {
    for (let tx = 0; tx < 32; tx++) {
      let key = '';
      const rows = [];
      for (let py = 0; py < 8; py++) {
        let r = '';
        for (let px2 = 0; px2 < 8; px2++) {
          const v = endGrid[ty * 8 + py][tx * 8 + px2] || 0;
          r += v === 0 ? '.' : String(v);
        }
        rows.push(r);
        key += r;
      }
      if (key === '.'.repeat(64)) {
        nt.push(0);
      } else if (tileMap.has(key)) {
        nt.push(tileMap.get(key));
      } else if (nextId < 256) {
        const id = nextId++;
        tileMap.set(key, id);
        if (id < 128) setTile2K(16, id, rows);
        else setTile2K(18, id - 128, rows);
        nt.push(id);
      } else {
        // Fallback solid green fill
        nt.push(1);
      }
    }
  }
  console.log(`Ending A+C tree + Kitsune & Penelo postcard used ${nextId - 1}/255 tiles`);

  let out = '; Auto-generated by scripts/build_chr.js - Ending A+C Tree Scene\n';
  out += 'ending_tree_nt:\n';
  for (let r = 0; r < 20; r++) {
    const rb = [];
    for (let c = 0; c < 32; c++) rb.push('$' + nt[r * 32 + c].toString(16).toUpperCase().padStart(2, '0'));
    out += '    .byte ' + rb.slice(0, 16).join(',') + '\n';
    out += '    .byte ' + rb.slice(16, 32).join(',') + '\n';
  }
  // Attribute table for 32x30 screen:
  // rows 0..17 (my=0..8) = Ending Postcard, row 18..19 (my=9) = green meadow -> white box at row 20 (my=10..14)!
  const fullM = Array.from({ length: 16 }, () => Array(16).fill(2));
  for (let my = 0; my < 10; my++) for (let mx = 0; mx < 16; mx++) fullM[my][mx] = endMeta[my][mx];
  out += 'ending_tree_attr:\n';
  const ab = [];
  for (let ay = 0; ay < 8; ay++) {
    for (let ax = 0; ax < 8; ax++) {
      const tl = fullM[ay * 2][ax * 2];
      const tr = fullM[ay * 2][ax * 2 + 1];
      const bl = fullM[ay * 2 + 1][ax * 2];
      const br = fullM[ay * 2 + 1][ax * 2 + 1];
      ab.push('$' + (tl | (tr << 2) | (bl << 4) | (br << 6)).toString(16).toUpperCase().padStart(2, '0'));
    }
  }
  for (let i = 0; i < 64; i += 16) out += '    .byte ' + ab.slice(i, i + 16).join(',') + '\n';
  fs.writeFileSync(path.join(ROOT, 'src', 'ending_art.inc'), out);
}

// ============================================================================
// 7. PLAYER SPRITE BANKS 32..37 (CHR_SP_PL_0 .. CHR_SP_PL_5)
//    Appealing Classic NES Human Heroine (Sorceress Youngling -> Full Golden Armor!)
//    Palette SP0: 1=$04 (rich deep purple hair/tunic), 2=$28 (gleaming gold armor), 3=$37 (warm peach human skin & bright gleam!)
// ============================================================================
function drawPlayerPose(stage, pose) {
  const g = Array.from({ length: 24 }, () => Array(16).fill(0));
  const px = (x, y, c) => { if (x >= 0 && x < 16 && y >= 0 && y < 24) g[y][x] = c; };
  const rect = (x, y, w, h, c) => { for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) px(x + i, y + j, c); };

  const bob = (pose === 1) ? 1 : 0;

  // --- APPEALING HUMAN HEAD & FLOWING HAIR (y=0..8) ---
  // Flowing purple hair crown + ponytail/locks cascading behind
  rect(4, 1 + bob, 8, 2, 1);
  rect(3, 2 + bob, 9, 2, 1);
  rect(2, 4 + bob, 4, 5, 1); // flowing back hair / ponytail!
  px(1, 6 + bob, 1); px(1, 7 + bob, 1);
  // Warm peach human face (color 3 = $37!) with gentle chin
  rect(6, 3 + bob, 6, 5, 3);
  px(6, 3 + bob, 1); px(7, 3 + bob, 1); // cute bangs over forehead
  px(10, 5 + bob, 1); // crisp expressive eye!
  px(11, 7 + bob, 3); // cute profile nose/chin
  // Stage 5: Radiant Golden Circlet / Crown Helm over her hair!
  if (stage >= 5) {
    rect(4, 0 + bob, 8, 2, 2);
    rect(5, 0 + bob, 6, 1, 3);
    px(11, 1 + bob, 2);
  }
  // Slender human neck
  rect(7, 8 + bob, 3, 1, 3);

  // --- GRACEFUL HUMAN TORSO & SORCERESS TUNIC (y=9..16) ---
  if (stage < 5) {
    // Fitted purple sorceress tunic with golden trim & waist sash
    rect(5, 9 + bob, 6, 5, 1);
    rect(6, 10 + bob, 4, 2, 2); // gold bodice trim
    rect(4, 14 + bob, 8, 3, 1); // flared tunic hem
    rect(5, 13 + bob, 6, 1, 2); // gold belt
  } else {
    // Stage 5: Gleaming Golden Breastplate & Armored Skirt!
    rect(5, 9 + bob, 7, 5, 2);
    rect(6, 10 + bob, 5, 2, 3); // bright gold sheen
    rect(4, 14 + bob, 8, 3, 2);
    rect(5, 13 + bob, 7, 1, 1); // dark sash belt
    px(8, 13 + bob, 3);
  }

  // --- BACK ARM (Left Arm -> Gleaming Gold Gauntlet at Stage >= 1!) ---
  const lArmCol = stage >= 1 ? 2 : 3;
  const lArmHi  = stage >= 1 ? 3 : 1;
  if (pose === 4) {
    rect(2, 10, 3, 4, lArmCol);
  } else if (pose === 5) {
    rect(11, 9, 4, 2, lArmCol);
  } else {
    rect(3, 10 + bob, 2, 5, lArmCol);
    px(3, 10 + bob, lArmHi); // shoulder/pauldron
    if (stage >= 1) rect(2, 9 + bob, 3, 2, 2); // gold pauldron!
  }

  // --- FRONT ARM (Right Arm -> Gleaming Gold Gauntlet at Stage >= 2!) ---
  const rArmCol = stage >= 2 ? 2 : 3;
  const rArmHi  = stage >= 2 ? 3 : 1;
  if (pose === 4) {
    // Extended sword arm!
    rect(11, 10, 5, 2, rArmCol);
    px(14, 10, 3);
    if (stage >= 2) rect(10, 9, 3, 2, 3);
  } else if (pose === 5) {
    // Casting outstretched hand!
    rect(11, 10, 5, 2, rArmCol);
    px(15, 10, 3);
  } else if (pose === 6) {
    rect(11, 7, 2, 5, rArmCol);
  } else {
    rect(11, 10 + bob, 2, 5, rArmCol);
    px(11, 10 + bob, rArmHi);
    if (stage >= 2) rect(10, 9 + bob, 3, 2, 2); // gold pauldron!
  }

  // --- HUMAN LEGS & BOOTS (Left Leg Gold at Stage >= 3, Right Leg Gold at Stage >= 4!) ---
  const lLeg = stage >= 3 ? 2 : 3;
  const lBoot = stage >= 3 ? 3 : 1;
  const rLeg = stage >= 4 ? 2 : 3;
  const rBoot = stage >= 4 ? 3 : 1;

  if (pose === 1) { // Walk A (graceful stride)
    rect(4, 17, 2, 4, lLeg); rect(3, 20, 3, 3, lBoot);
    rect(10, 17, 2, 4, rLeg); rect(10, 20, 3, 3, rBoot);
  } else if (pose === 2) { // Walk B (passing step)
    rect(6, 17, 2, 4, lLeg); rect(6, 20, 3, 3, lBoot);
    rect(8, 17, 2, 4, rLeg); rect(8, 20, 3, 3, rBoot);
  } else if (pose === 3) { // Jump (athletic tuck)
    rect(4, 16, 2, 4, lLeg); rect(3, 19, 3, 2, lBoot);
    rect(10, 15, 2, 4, rLeg); rect(10, 18, 3, 2, rBoot);
  } else { // Idle / Attack / Cast / Climb
    rect(5, 17, 2, 4, lLeg); rect(5, 20, 3, 3, lBoot);
    rect(9, 17, 2, 4, rLeg); rect(9, 20, 3, 3, rBoot);
  }
  return g;
}

for (let st = 0; st < 6; st++) {
  let tIdx = 0;
  for (let pose = 0; pose < 7; pose++) {
    const g = drawPlayerPose(st, pose);
    for (let ty = 0; ty < 3; ty++) {
      for (let tx = 0; tx < 2; tx++) {
        const rows = [];
        for (let py = 0; py < 8; py++) {
          let r = '';
          for (let px2 = 0; px2 < 8; px2++) {
            const v = g[ty * 8 + py][tx * 8 + px2];
            r += v === 0 ? '.' : String(v);
          }
          rows.push(r);
        }
        setTile(32 + st, tIdx++, rows);
      }
    }
  }
}

// ============================================================================
// 8. WEAPONS, FIREBALLS, PICKUPS & EFFECTS (Bank 38 = CHR_SP_WEAPONS)
// ============================================================================
// $40..$43 (tiles 0..3): Sword Slash Arc (16x16)
setTile(38, 0, ['....3333','..332222','.322111.','321.....','21......','........','........','........']);
setTile(38, 1, ['333.....','22233...','..1223..','....223.','.....23.','.....23.','....32..','...32...']);
setTile(38, 2, ['........','........','........','........','........','.....33.','....322.','...321..']);
setTile(38, 3, ['..32....','.32.....','32......','2.......','........','........','........','........']);
// $44..$45 (tiles 4..5): Magic Fireball (2 frames, fiery orb!)
setTile(38, 4, ['...22...','..2332..','1233332.','23333332','1233332.','..2332..','...22...','........']);
setTile(38, 5, ['..2..2..','.23232..','2333332.','12333332','2333332.','.23232..','..2..2..','........']);
// $46 (tile 6): Heart pickup
setTile(38, 6, ['........','.22..22.','23222222','23222222','22222222','.222222.','..2222..','...22...']);
// $47 (tile 7): Mana Crystal pickup
setTile(38, 7, ['...3....','..323...','.32323..','.23332..','.22322..','..222...','...2....','........']);
// $48 (tile 8): Enemy projectile (dark orb)
setTile(38, 8, ['..1111..','.123321.','12333321','12333321','.123321.','..1111..','........','........']);
// $49 (tile 9): Sparkle / Teleport / Impact star
setTile(38, 9, ['...3....','...3....','.2.3.2..','3333333.','.2.3.2..','...3....','...3....','........']);
// $4A..$4D (tiles 10..13): Floating Scroll Collectible (16x16)
setTile(38, 10, ['..333333','.3222222','.3211222','..322222','..321122','..322222','.3222222','..333333']);
setTile(38, 11, ['33333...','222223..','221123..','22223...','22113...','22223...','222223..','33333...']);
setTile(38, 12, ['...3....','..323...','...3....','........','........','........','........','........']);
setTile(38, 13, ['....3...','...323..','....3...','........','........','........','........','........']);

// ============================================================================
// 9. TITLE SCREEN FALLING VERTICAL SPLIT SWORD SPRITES (Bank 39 = CHR_SP_TITLE_SW)
//    Left half (Silver palette) & Right half (Gold palette) meet cleanly at center!
//    Each half is 8x48 pixels = 6 vertical tiles!
//    Tiles 0..5: Left Silver Half (Pommel, Hilt, Crossguard, Blade top, Blade mid, Blade tip)
//    Tiles 6..11: Right Gold Half (Mirror of left, rendered with Gold sprite palette!)
//    Tiles 12..15: Twinkling Title Star Sprites & Impact Grass Sparkles
// ============================================================================
// Left Silver half (aligned right edge of 8px tile so it touches Right Gold half seamlessly!)
setTile(39, 0, ['......33','.....322','.....322','......32','......22','......21','......22','......21']); // Pommel + upper hilt
setTile(39, 1, ['......22','......21','..333333','.3222222','..111122','.....322','.....321','.....321']); // Crossguard + blade base
setTile(39, 2, ['.....321','.....321','.....321','.....321','.....321','.....321','.....321','.....321']); // Blade shaft
setTile(39, 3, ['.....321','.....321','.....321','.....321','.....321','.....321','.....321','.....321']); // Blade shaft
setTile(39, 4, ['.....321','.....321','.....321','.....321','.....321','......32','......32','.......3']); // Blade taper
setTile(39, 5, ['.......3','........','........','........','........','........','........','........']); // Tip point

// Right Gold half (aligned left edge of 8px tile)
setTile(39, 6, ['33......','223.....','223.....','23......','22......','12......','22......','12......']);
setTile(39, 7, ['22......','12......','333333..','2222223.','221111..','223.....','123.....','123.....']);
setTile(39, 8, ['123.....','123.....','123.....','123.....','123.....','123.....','123.....','123.....']);
setTile(39, 9, ['123.....','123.....','123.....','123.....','123.....','123.....','123.....','123.....']);
setTile(39, 10, ['123.....','123.....','123.....','123.....','123.....','23......','23......','3.......']);
setTile(39, 11, ['3.......','........','........','........','........','........','........','........']);

// Star sparkle frames (tiles 12..14) & grass impact puff (tile 15)
setTile(39, 12, ['........','........','...3....','..333...','...3....','........','........','........']);
setTile(39, 13, ['...2....','...3....','.2.3.2..','2333332.','.2.3.2..','...3....','...2....','........']);
setTile(39, 14, ['........','........','........','...2....','........','........','........','........']);
setTile(39, 15, ['..3..3..','.32..23.','32....23','........','........','........','........','........']);

// ============================================================================
// 10. ALL 5 DUNGEON ENEMY RACES + GUARDIAN BOSSES (Banks 40..44 = CHR_SP_ENEMY_D1..D5)
//     Each bank (64 tiles) contains:
//       Tiles 0..11:  Regular Race Warrior (Walk Frame 0 = 0..5, Walk Frame 1 = 6..11, 16x24)
//       Tiles 12..23: Leaper / Stalker variant (Frame 0 = 12..17, Frame 1 = 18..23, 16x24)
//       Tiles 24..35: Mystic / Caster variant (Frame 0 = 24..29, Frame 1 = 30..35, 16x24)
//       Tiles 36..59: Towering Dungeon Guardian Boss (24x32 = 12 tiles x 2 frames = 24 tiles!)
// ============================================================================
function drawEnemyRace(bank, race) {
  // Helper to pack 16x24
  function pack16x24(startTile, g) {
    let idx = startTile;
    for (let ty = 0; ty < 3; ty++)
      for (let tx = 0; tx < 2; tx++) {
        const rows = [];
        for (let py = 0; py < 8; py++) {
          let r = '';
          for (let px2 = 0; px2 < 8; px2++) r += g[ty * 8 + py][tx * 8 + px2] || '.';
          rows.push(r);
        }
        setTile(bank, idx++, rows);
      }
  }
  function pack24x32(startTile, g) {
    let idx = startTile;
    for (let ty = 0; ty < 4; ty++)
      for (let tx = 0; tx < 3; tx++) {
        const rows = [];
        for (let py = 0; py < 8; py++) {
          let r = '';
          for (let px2 = 0; px2 < 8; px2++) r += g[ty * 8 + py][tx * 8 + px2] || '.';
          rows.push(r);
        }
        setTile(bank, idx++, rows);
      }
  }

  function makeMob(variant, frame) {
    const g = Array.from({ length: 24 }, () => Array(16).fill(0));
    const px = (x, y, c) => { if (x >= 0 && x < 16 && y >= 0 && y < 24) g[y][x] = c; };
    const rect = (x, y, w, h, c) => { for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) px(x + i, y + j, c); };
    const step = frame === 1 ? 1 : 0;

    // Distinct animal-person silhouettes!
    if (race === 'wolf_black' || race === 'wolf_red') {
      // Pointed wolf ears + muzzle facing left!
      px(6, 0, 2); px(7, 1, 2); px(10, 0, 2); px(10, 1, 2);
      rect(4, 2, 8, 6, 1);
      rect(1, 4, 4, 3, 2); // wolf snout!
      px(2, 5, 3);         // fang
      px(5, 4, 3);         // fierce eye
      // Shaggy mane & body
      rect(4, 8, 8, 8, 1);
      rect(5, 9, 5, 5, 2);
      // Bushy wolf tail on right
      rect(12, 12 + step, 3, 4, 2);
      px(14, 11 + step, 3);
    } else if (race === 'alligator') {
      // Long toothed alligator snout + spiky back scales!
      rect(0, 4, 7, 4, 2); // long gator jaw!
      px(1, 7, 3); px(3, 7, 3); px(5, 7, 3); // sharp teeth!
      rect(5, 2, 7, 6, 1);
      px(7, 3, 3);         // yellow eye
      // Armored scaly torso & back ridges
      rect(4, 8, 8, 9, 1);
      rect(5, 9, 5, 6, 3); // belly scales
      px(12, 8, 2); px(12, 11, 2); px(12, 14, 2); // dorsal spikes
      rect(12, 15, 4, 3, 2); // heavy gator tail
    } else if (race === 'fox') {
      // Sleek large pointed fox ears + fluffy huge white tail!
      px(5, 0, 3); px(6, 0, 3); px(6, 1, 2);
      px(10, 0, 3); px(11, 0, 3); px(10, 1, 2);
      rect(4, 2, 8, 5, 3);
      rect(1, 4, 4, 2, 3); // sharp fox muzzle
      px(5, 4, 1);         // ice-blue eye
      // Robed agile body
      rect(4, 7, 8, 9, 2);
      rect(5, 8, 6, 6, 3);
      // Big fluffy fox tail!
      rect(12, 9 + step, 4, 7, 3);
      px(14, 8 + step, 2);
    } else if (race === 'shark') {
      // Iconic Yellow Shark dorsal fin + shark head + gills + tailfin!
      rect(8, 0, 3, 3, 2); px(10, 1, 3); // dorsal fin!
      rect(2, 2, 10, 6, 2);
      rect(0, 4, 4, 3, 2); // pointed shark nose
      rect(2, 6, 6, 2, 3); // pale jaw + teeth
      px(5, 4, 1);         // sharp eye
      px(10, 5, 1); px(11, 5, 1); // gills
      // Muscular warrior torso
      rect(4, 8, 8, 8, 2);
      rect(5, 9, 5, 6, 3);
      // Shark tailfin!
      rect(12, 13, 3, 3, 2);
      px(14, 11, 3); px(14, 16, 3);
    }

    // Weapon / Variant differentiation
    if (variant === 0) {
      // Melee blade/claw
      rect(1, 10 + step, 3, 2, 3);
      px(0, 9 + step, 3);
    } else if (variant === 1) {
      // Leaper: crouched dynamic pose
      rect(2, 11, 3, 3, 3);
    } else {
      // Caster: holding glowing mystic staff!
      rect(1, 4, 1, 15, 2);
      rect(0, 2, 3, 3, 3);
    }

    // Legs (animated walk!)
    if (frame === 0) {
      rect(4, 16, 3, 7, 1); rect(4, 21, 3, 2, 2);
      rect(9, 16, 3, 7, 1); rect(9, 21, 3, 2, 2);
    } else {
      rect(3, 16, 3, 6, 1); rect(2, 21, 3, 2, 2);
      rect(10, 16, 3, 6, 1); rect(10, 21, 3, 2, 2);
    }
    return g;
  }

  function makeBoss(frame) {
    // 24x32 towering Dungeon Guardian!
    const g = Array.from({ length: 32 }, () => Array(24).fill(0));
    const px = (x, y, c) => { if (x >= 0 && x < 24 && y >= 0 && y < 32) g[y][x] = c; };
    const rect = (x, y, w, h, c) => { for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) px(x + i, y + j, c); };
    const bob = frame === 1 ? 1 : 0;

    // Crown / Horns / Ears / Fin
    if (race === 'shark') {
      rect(11, 0 + bob, 5, 5, 3); // Huge dorsal fin!
    } else if (race === 'alligator') {
      rect(7, 1 + bob, 3, 3, 3); rect(13, 1 + bob, 3, 3, 3); // Spiked crown
    } else {
      rect(7, 0 + bob, 3, 4, 3); rect(14, 0 + bob, 3, 4, 3); // Giant wolf/fox ears
    }
    // Massive Head & Snout
    rect(6, 4 + bob, 12, 8, 2);
    rect(2, 6 + bob, 6, 5, 2);
    rect(3, 9 + bob, 5, 2, 3); // fangs/jaw
    rect(7, 6 + bob, 3, 2, 3); // blazing boss eye!
    // Massive Armored Torso & Pauldrons
    rect(5, 12 + bob, 14, 12, 1);
    rect(6, 13 + bob, 12, 9, 2);
    rect(8, 14 + bob, 8, 6, 3); // chest armor core
    // Giant Boss Weapon (axe/trident/staff) on left
    rect(1, 8 + bob * 2, 3, 16, 3);
    rect(0, 6 + bob * 2, 5, 5, 3);
    // Tail on right
    rect(19, 18, 5, 5, 2);
    // Heavy Legs
    rect(6 + frame, 24, 5, 8, 1); rect(6 + frame, 29, 5, 3, 3);
    rect(13 - frame, 24, 5, 8, 1); rect(13 - frame, 29, 5, 3, 3);
    return g;
  }

  pack16x24(0, makeMob(0, 0));  pack16x24(6, makeMob(0, 1));
  pack16x24(12, makeMob(1, 0)); pack16x24(18, makeMob(1, 1));
  pack16x24(24, makeMob(2, 0)); pack16x24(30, makeMob(2, 1));
  pack24x32(36, makeBoss(0));   pack24x32(48, makeBoss(1));
}

drawEnemyRace(40, 'wolf_black'); // D1: Black Wolf People
drawEnemyRace(41, 'wolf_red');   // D2: Red Wolf People
drawEnemyRace(42, 'alligator');  // D3: Green Alligator People
drawEnemyRace(43, 'fox');        // D4: White Fox People
drawEnemyRace(44, 'shark');      // D5: Yellow Shark People

// ============================================================================
// 11. OVERWORLD SPRITES (Bank 45 = CHR_SP_OVERWLD)
//     Cute Human Sorceress Top-Down Sprite (16x16 x 2 frames), Pulsing Orb
//     Palette SP0: 1=$04 (purple hair/tunic), 2=$28 (gold trim), 3=$37 (warm peach face)
// ============================================================================
setTile(45, 0, ['...11111','..111111','.1111333','.1133133','.1133333','..113333','..112222','.1111221']);
setTile(45, 1, ['11111...','111111..','3331111.','3313311.','3333311.','333311..','222211..','1221111.']);
setTile(45, 2, ['.1111112','..111222','..111111','...11111','...33...','...11...','..111...','........']);
setTile(45, 3, ['2111111.','222111..','111111..','11111...','...33...','...11...','...111..','........']);

setTile(45, 4, ['...11111','..111111','.1111333','.1133133','.1133333','..113333','..112222','.1111221']);
setTile(45, 5, ['11111...','111111..','3331111.','3313311.','3333311.','333311..','222211..','1221111.']);
setTile(45, 6, ['.1111112','..111222','..111111','...11111','....33..','....11..','...111..','........']);
setTile(45, 7, ['2111111.','222111..','111111..','11111...','..33....','..11....','..111...','........']);
// Pulsing Pentagram Star Orb (tiles 8..9)
setTile(45, 8, ['...3....','..323...','.32323..','3233323.','.32323..','..323...','...3....','........']);
setTile(45, 9, ['........','...2....','..232...','.23332..','..232...','...2....','........','........']);

// ============================================================================
// 12. ENDING CHARACTER SPRITES (Bank 46 = CHR_SP_ENDING)
//     Multi-palette NES layered sprites for maximum cuteness & fidelity!
//     - Tiles 0..11:  PENELO Body (Yellow Shark in Golden Armor, 16x24 x 2 walk frames, SP0: $0F black / $28 yellow / $38 cream)
//     - Tiles 12..23: KITSUNE Body (White Fox with Red Ear Tips in Silver Armor, 16x24 x 2 walk frames, SP1: $16 red / $10 silver / $30 white)
//     - Tile 24:      Floating Heart Sprite (SP2: Rose Pink)
//     - Tiles 25..28: PENELO Purple Hair Overlay (16x16 = 4 tiles, SP3: $04/$14/$24 vibrant purple hair!)
//     - Tiles 29..32: PENELO 3-Black-Striped Yellow Shark Tail (16x16 = 4 tiles, SP0: yellow shark tail + 3 crisp BLACK stripes!)
//     - Tiles 33..36: KITSUNE Fluffy White Fox Tail with Red Tip (16x16 = 4 tiles, SP1: snow-white fluffy tail + bright RED tip!)
//     - Tiles 37..40: PENELO Purple Hair Overlay facing LEFT (for Scene 2 sitting under the A+C tree!)
// ============================================================================
function buildEndingSprites() {
  function pack2x3(start, g) {
    let idx = start;
    for (let ty = 0; ty < 3; ty++)
      for (let tx = 0; tx < 2; tx++) {
        const rows = [];
        for (let py = 0; py < 8; py++) {
          let r = '';
          for (let px2 = 0; px2 < 8; px2++) r += g[ty * 8 + py][tx * 8 + px2] || '.';
          rows.push(r);
        }
        setTile(46, idx++, rows);
      }
  }
  function pack2x2(start, g) {
    let idx = start;
    for (let ty = 0; ty < 2; ty++)
      for (let tx = 0; tx < 2; tx++) {
        const rows = [];
        for (let py = 0; py < 8; py++) {
          let r = '';
          for (let px2 = 0; px2 < 8; px2++) r += g[ty * 8 + py][tx * 8 + px2] || '.';
          rows.push(r);
        }
        setTile(46, idx++, rows);
      }
  }

  // --- PENELO Body (16x24 x 2 frames, facing right, SP0: 1=black, 2=bright yellow shark/gold, 3=cream) ---
  for (let f = 0; f < 2; f++) {
    const g = Array.from({ length: 24 }, () => Array(16).fill(0));
    const rect = (x, y, w, h, c) => { for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) if (x+i>=0&&x+i<16&&y+j>=0&&y+j<24) g[y+j][x+i]=c; };
    // Cute rounded yellow shark head & snout facing right
    rect(4, 2, 9, 7, 2);
    rect(11, 4, 4, 4, 2); // friendly shark snout
    rect(6, 7, 8, 2, 3);  // soft cream shark jaw/chin
    g[5][10] = 1; g[5][11] = 1; // cute dark eye!
    g[7][6] = 1; g[7][8] = 1;   // subtle gill marks
    // Golden armored torso
    rect(4, 9, 8, 8, 2);
    rect(5, 10, 6, 4, 3); // golden breastplate shine
    rect(4, 15, 8, 2, 1); // crisp black belt
    g[15][7] = 3; g[15][8] = 3;
    // Golden armored legs
    rect(4 + f, 17, 3, 6, 2); rect(5 + f, 18, 2, 4, 3);
    rect(9 - f, 17, 3, 6, 2); rect(10 - f, 18, 2, 4, 3);
    pack2x3(f * 6, g);
  }

  // --- KITSUNE Body (16x24 x 2 frames, facing right, SP1: 1=crimson RED ear tips, 2=silver armor, 3=snow WHITE fox fur!) ---
  for (let f = 0; f < 2; f++) {
    const g = Array.from({ length: 24 }, () => Array(16).fill(0));
    const rect = (x, y, w, h, c) => { for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) if (x+i>=0&&x+i<16&&y+j>=0&&y+j<24) g[y+j][x+i]=c; };
    // Tall pointed WHITE fox ears with bright RED tips!
    g[0][4] = 1; g[1][4] = 1; g[1][5] = 1; g[2][4] = 3; g[2][5] = 3;
    g[0][10] = 1; g[1][10] = 1; g[1][9] = 1; g[2][9] = 3; g[2][10] = 3;
    // Cute snow-white fox face & muzzle facing right!
    rect(3, 3, 9, 6, 3);
    rect(11, 5, 4, 3, 3); // fox muzzle
    g[5][14] = 1;         // tiny nose tip
    g[5][10] = 1;         // warm eye
    rect(4, 9, 8, 1, 3);  // fluffy white collar
    // Gleaming Silver Knight Armor torso
    rect(4, 10, 8, 7, 2);
    rect(5, 11, 6, 4, 3); // silver shine
    g[12][8] = 1;         // tiny crimson heart crest
    rect(12, 11, 3, 2, 3);// armored gauntlet
    // Silver armored legs
    rect(4 + f, 17, 3, 6, 2); rect(5 + f, 18, 2, 4, 3);
    rect(9 - f, 17, 3, 6, 2); rect(10 - f, 18, 2, 4, 3);
    pack2x3(12 + f * 6, g);
  }

  // Tile 24: Floating Heart sprite
  setTile(46, 24, ['........','.22..22.','23222222','23222222','22222222','.222222.','..2222..','...22...']);

  // --- Tiles 25..28: PENELO Purple Hair Overlay (16x16, facing right, SP3: 1=deep purple, 2=vibrant purple, 3=lavender shine!) ---
  {
    const g = Array.from({ length: 16 }, () => Array(16).fill(0));
    const rect = (x, y, w, h, c) => { for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) if (x+i>=0&&x+i<16&&y+j>=0&&y+j<16) g[y+j][x+i]=c; };
    rect(3, 0, 10, 3, 2);
    rect(4, 1, 8, 1, 3);  // shiny lavender hair highlight!
    rect(2, 2, 5, 6, 2);  // flowing purple side/back locks
    rect(1, 5, 4, 5, 1);  // lush purple ponytail trailing down!
    rect(2, 6, 2, 3, 2);
    rect(8, 2, 5, 2, 2);  // cute purple bangs sweeping across forehead
    g[3][12] = 3;
    pack2x2(25, g);
  }

  // --- Tiles 29..32: PENELO 3-Black-Striped Yellow Shark Tail (16x16, extending LEFT behind her when facing right; H-flip for right!) ---
  {
    const g = Array.from({ length: 16 }, () => Array(16).fill(0));
    const rect = (x, y, w, h, c) => { for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) if (x+i>=0&&x+i<16&&y+j>=0&&y+j<16) g[y+j][x+i]=c; };
    // Sleek yellow shark tail tapering toward crescent shark tailfin on the left!
    rect(5, 6, 11, 5, 2);
    rect(6, 7, 10, 2, 3);
    // 3 CRISP BLACK STRIPES across the yellow shark tail!! (x=13, x=10, x=7)
    rect(13, 6, 2, 5, 1); // Black Stripe #1!
    rect(10, 6, 2, 5, 1); // Black Stripe #2!
    rect(7,  6, 2, 5, 1); // Black Stripe #3!
    // Crescent Shark Tailfin on the left (x=0..5)
    rect(3, 4, 3, 8, 2);
    rect(1, 2, 3, 4, 2); rect(2, 2, 1, 3, 3); // upper fin lobe
    rect(1, 10, 3, 4, 2);                     // lower fin lobe
    pack2x2(29, g);
  }

  // --- Tiles 33..36: KITSUNE Fluffy White Fox Tail with Bright RED Tip (16x16, extending LEFT behind him!) ---
  {
    const g = Array.from({ length: 16 }, () => Array(16).fill(0));
    const rect = (x, y, w, h, c) => { for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) if (x+i>=0&&x+i<16&&y+j>=0&&y+j<16) g[y+j][x+i]=c; };
    // Big fluffy snow-white fox tail curving gracefully up & left!
    rect(6, 6, 10, 6, 3);
    rect(4, 4, 7, 7, 3);
    rect(8, 10, 7, 2, 2); // soft silver underside shading
    // Bright RED fox tail tip (color 1 = $16)!
    rect(1, 3, 5, 5, 1);
    rect(0, 4, 2, 3, 1);
    g[3][4] = 3; g[6][4] = 3; // fluffy jagged white-to-red fur transition!
    pack2x2(33, g);
  }

  // --- Tiles 37..40: PENELO Purple Hair Overlay for Scene 2 sitting facing LEFT (16x16, SP3) ---
  {
    const g = Array.from({ length: 16 }, () => Array(16).fill(0));
    const rect = (x, y, w, h, c) => { for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) if (x+i>=0&&x+i<16&&y+j>=0&&y+j<16) g[y+j][x+i]=c; };
    rect(2, 0, 12, 4, 2);
    rect(4, 1, 8, 1, 3);   // bright lavender shine!
    rect(9, 3, 6, 7, 2);   // flowing purple back locks cascading down!
    rect(11, 7, 5, 6, 1);  // lush dark-purple lower locks
    rect(11, 5, 3, 4, 2);
    rect(2, 3, 5, 2, 2);   // cute bangs facing Kitsune
    g[4][3] = 3;
    pack2x2(37, g);
  }
}
buildEndingSprites();

// Write the final 64KB CHR-ROM file!
fs.writeFileSync(path.join(ROOT, 'assets', 'chr_full.chr'), chr);
console.log('Wrote assets/chr_full.chr (' + chr.length + ' bytes)');
