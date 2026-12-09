/**
 * SOULS OF FIRE - 5 Full 24-Room Side-Scrolling Dungeons Generator
 * Generates src/levels/dungeon1.s .. dungeon5.s (PRG Banks 4..8)
 *
 * Each room is 16x11 metatiles (256x176 playfield above the 56px MMC3 split HUD).
 * Metatile IDs (0..15, packed 2 per byte = 88 bytes/room):
 *   0=AIR, 1=SOLID, 2=FLOOR, 3=PLAT, 4=SPIKE, 5=LADDER, 6=PILLAR, 7=TORCH,
 *   8=EXIT_L, 9=EXIT_R, 10=EXIT_UP, 11=EXIT_DN, 12=WATER/LAVA,
 *   13=CHECKPT, 14=SWORD_PED, 15=SCROLL_PED
 */
const fs = require('fs');
const path = require('path');

const ROOT = path.resolve(__dirname, '..');
fs.mkdirSync(path.join(ROOT, 'src', 'levels'), { recursive: true });

const MT = {
  AIR: 0, SOLID: 1, FLOOR: 2, PLAT: 3, SPIKE: 4, LADDER: 5, PILLAR: 6, TORCH: 7,
  EXIT_L: 8, EXIT_R: 9, EXIT_UP: 10, EXIT_DN: 11, WATER: 12, CHECKPT: 13, SWORD: 14, SCROLL: 15
};

// Deterministic PRNG per dungeon so layouts are rich, distinct, and 100% reproducible
function mulberry32(a) {
  return function() {
    a |= 0; a = a + 0x6D2B79F5 | 0;
    let t = Math.imul(a ^ a >>> 15, 1 | a);
    t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t;
    return ((t ^ t >>> 14) >>> 0) / 4294967296;
  };
}

function emptyRoom() {
  const g = Array.from({ length: 11 }, () => Array(16).fill(MT.AIR));
  // Ceiling & bottom floor defaults
  for (let x = 0; x < 16; x++) {
    g[0][x] = MT.SOLID;
    g[10][x] = MT.FLOOR;
  }
  // Left & right walls
  for (let y = 1; y < 10; y++) {
    g[y][0] = MT.SOLID;
    g[y][15] = MT.SOLID;
  }
  return g;
}

function openLeft(g, y = 9) {
  g[y - 2][0] = MT.AIR;
  g[y - 1][0] = MT.AIR;
  g[y][0] = MT.EXIT_L;
  g[10][0] = MT.FLOOR;
  g[10][1] = MT.FLOOR;
  g[10][2] = MT.FLOOR;
  g[y][1] = MT.AIR; g[y - 1][1] = MT.AIR;
  g[y][2] = MT.AIR; g[y - 1][2] = MT.AIR;
}

function openRight(g, y = 9) {
  g[y - 2][15] = MT.AIR;
  g[y - 1][15] = MT.AIR;
  g[y][15] = MT.EXIT_R;
  g[10][15] = MT.FLOOR;
  g[10][14] = MT.FLOOR;
  g[10][13] = MT.FLOOR;
  g[y][14] = MT.AIR; g[y - 1][14] = MT.AIR;
  g[y][13] = MT.AIR; g[y - 1][13] = MT.AIR;
}

function openUp(g, x = 8) {
  g[0][x] = MT.EXIT_UP;
  for (let y = 1; y <= 9; y++) {
    g[y][x] = MT.LADDER; // Unconditionally clear spikes, walls, everything along shaft!
  }
  // Clear a generous safe buffer on BOTH sides of the ladder (top & bottom) — ZERO spikes or walls blocking access!
  for (const cx of [x - 1, x + 1]) {
    for (let y = 1; y <= 9; y++) {
      if (g[y][cx] === MT.SPIKE || g[y][cx] === MT.WATER) g[y][cx] = MT.AIR;
    }
    // Keep base approach (rows 7..9) and top arrival (rows 1..3) completely clear of solid walls too!
    for (const y of [1, 2, 3, 7, 8, 9]) {
      if (g[y][cx] === MT.SOLID) g[y][cx] = MT.AIR;
    }
  }
  // Wide solid floor around ladder base so stepping off never drops into lava/water!
  for (let cx = x - 2; cx <= x + 2; cx++) {
    if (cx >= 1 && cx <= 14) g[10][cx] = MT.FLOOR;
  }
}

function openDown(g, x = 8) {
  g[10][x] = MT.EXIT_DN;
  for (let y = 5; y <= 9; y++) {
    g[y][x] = MT.LADDER; // Unconditionally overwrite spikes, walls, platforms!
  }
  // Clear all traps & blocking walls around ladder entrance & sides!
  for (const cx of [x - 1, x + 1]) {
    for (let y = 4; y <= 9; y++) {
      if (g[y][cx] === MT.SPIKE || g[y][cx] === MT.WATER || g[y][cx] === MT.SOLID) {
        g[y][cx] = MT.AIR;
      }
    }
  }
  // Wide solid floor flanking the downward ladder exit!
  for (const cx of [x - 2, x - 1, x + 1, x + 2]) {
    if (cx >= 1 && cx <= 14) g[10][cx] = MT.FLOOR;
  }
}

// Build a complete 24-room dungeon with horizontal corridors + vertical towers + checkpoints + Scroll 1 + Boss/Scroll 2!
// Room flow graph (all 24 rooms connected seamlessly in an exploratory SMB 8-1 / Zelda II journey!):
//   0(Start) -R-> 1(Sword Shrine in D1 / Hall) -R-> 2 -R-> 3 -R-> 4(Tower Base)
//   4 -U-> 5(Upper Tower) -R-> 6(High Bridge) -R-> 7(Crypt Ledge) -R-> 8(SCROLL #1 SHRINE!)
//   8 -D-> 9(CHECKPOINT #1!) -R-> 10(Pit Gauntlet) -R-> 11(Spike Run) -R-> 12(Catwalk)
//   12 -D-> 13(Deep Cavern) -R-> 14(Pillar Hall) -R-> 15(Abyssal Crossing) -R-> 16(CHECKPOINT #2!)
//   16 -U-> 17(Ascent Shaft) -R-> 18(Elite Corridor) -R-> 19(Twin Platforms) -R-> 20(Flame Steps)
//   20 -R-> 21(Inner Keep) -R-> 22(Guardian Ante-Chamber) -R-> 23(GUARDIAN BOSS + SCROLL #2!)
function generateDungeon(dIdx) {
  const rand = mulberry32(1000 + dIdx * 7919);
  const rooms = [];

  for (let r = 0; r < 24; r++) {
    const g = emptyRoom();
    const exits = { l: 255, r: 255, u: 255, d: 255 };
    let flags = 0; // bit0=checkpt, bit1=scroll1, bit2=scroll2, bit3=sword, bit4=boss
    const enemies = []; // up to 4: {type: 1..4, x, y}

    // Helper: add decorative torches & pillars
    const addDecor = () => {
      g[3][3] = MT.TORCH;
      g[3][12] = MT.TORCH;
      if (r % 2 === 0) {
        for (let y = 1; y <= 9; y++) {
          if (g[y][5] === MT.AIR) g[y][5] = MT.PILLAR;
          if (g[y][10] === MT.AIR) g[y][10] = MT.PILLAR;
        }
      }
    };

    // Wire exact room connectivity so backtracking and forward progress ALWAYS line up!
    if (r === 0) { exits.r = 1; }
    else if (r === 1) { exits.l = 0; exits.r = 2; }
    else if (r === 2) { exits.l = 1; exits.r = 3; }
    else if (r === 3) { exits.l = 2; exits.r = 4; }
    else if (r === 4) { exits.l = 3; exits.u = 5; }
    else if (r === 5) { exits.d = 4; exits.r = 6; }
    else if (r === 6) { exits.l = 5; exits.r = 7; }
    else if (r === 7) { exits.l = 6; exits.r = 8; }
    else if (r === 8) { exits.l = 7; exits.d = 9; }
    else if (r === 9) { exits.u = 8; exits.r = 10; }
    else if (r === 10) { exits.l = 9; exits.r = 11; }
    else if (r === 11) { exits.l = 10; exits.r = 12; }
    else if (r === 12) { exits.l = 11; exits.d = 13; }
    else if (r === 13) { exits.u = 12; exits.r = 14; }
    else if (r === 14) { exits.l = 13; exits.r = 15; }
    else if (r === 15) { exits.l = 14; exits.r = 16; }
    else if (r === 16) { exits.l = 15; exits.u = 17; }
    else if (r === 17) { exits.d = 16; exits.r = 18; }
    else if (r === 18) { exits.l = 17; exits.r = 19; }
    else if (r === 19) { exits.l = 18; exits.r = 20; }
    else if (r === 20) { exits.l = 19; exits.r = 21; }
    else if (r === 21) { exits.l = 20; exits.r = 22; }
    else if (r === 22) { exits.l = 21; exits.r = 23; }
    else if (r === 23) { exits.l = 22; }

    // --- Design distinct room architecture per room archetype ---
    if (r === 0) {
      // Entry Hall: grand torches, raised welcome platform, 1 scout enemy
      addDecor();
      g[7][6] = MT.PLAT; g[7][7] = MT.PLAT; g[7][8] = MT.PLAT; g[7][9] = MT.PLAT;
      enemies.push({ type: 1, x: 176, y: 136 });
    } else if (r === 1 && dIdx === 0) {
      // DUNGEON 1 ROOM 1: THE SACRED TWIN SWORD SHRINE!
      addDecor();
      // Raised altar in center holding the Sword Pedestal!
      g[8][6] = MT.SOLID; g[8][7] = MT.SOLID; g[8][8] = MT.SOLID; g[8][9] = MT.SOLID;
      g[9][5] = MT.SOLID; g[9][6] = MT.SOLID; g[9][7] = MT.SOLID; g[9][8] = MT.SOLID; g[9][9] = MT.SOLID; g[9][10] = MT.SOLID;
      g[7][7] = MT.SWORD; // Sword pedestal!
      g[5][6] = MT.TORCH; g[5][9] = MT.TORCH;
      flags |= 0x08; // SWORD ROOM
      enemies.push({ type: 1, x: 196, y: 136 });
    } else if (r === 8) {
      // SCROLL #1 SHRINE CHAMBER!
      addDecor();
      // Multi-tier platform climb to the Scroll Pedestal!
      g[8][4] = MT.PLAT; g[8][5] = MT.PLAT;
      g[6][6] = MT.PLAT; g[6][7] = MT.PLAT; g[6][8] = MT.PLAT; g[6][9] = MT.PLAT;
      g[5][7] = MT.SCROLL;
      g[4][5] = MT.TORCH; g[4][10] = MT.TORCH;
      flags |= 0x02; // SCROLL 1
      enemies.push({ type: 2, x: 120, y: 136 });
      enemies.push({ type: 3, x: 192, y: 136 });
    } else if (r === 9 || r === 16) {
      // CHECKPOINT SHRINE ROOMS!
      addDecor();
      g[9][6] = MT.CHECKPT;
      g[6][5] = MT.TORCH; g[6][10] = MT.TORCH;
      flags |= 0x01; // CHECKPOINT
      // Safe sanctuary — 1 light guard on far side
      enemies.push({ type: 1, x: 192, y: 136 });
    } else if (r === 22) {
      // GUARDIAN ANTE-CHAMBER (dramatic colonnade leading to Boss!)
      for (let x = 3; x <= 12; x += 3) {
        for (let y = 1; y <= 9; y++) g[y][x] = MT.PILLAR;
        g[4][x + 1] = MT.TORCH;
      }
      g[7][5] = MT.PLAT; g[7][6] = MT.PLAT; g[7][9] = MT.PLAT; g[7][10] = MT.PLAT;
      enemies.push({ type: 2, x: 112, y: 136 });
      enemies.push({ type: 3, x: 176, y: 136 });
    } else if (r === 23) {
      // GUARDIAN BOSS ARENA & SCROLL #2 CHAMBER!
      g[3][2] = MT.TORCH; g[3][13] = MT.TORCH;
      g[3][6] = MT.TORCH; g[3][9] = MT.TORCH;
      // Tactical battle ledges for dodging the Guardian!
      g[7][3] = MT.PLAT; g[7][4] = MT.PLAT; g[7][5] = MT.PLAT;
      g[7][10] = MT.PLAT; g[7][11] = MT.PLAT; g[7][12] = MT.PLAT;
      g[5][7] = MT.PLAT; g[5][8] = MT.PLAT;
      flags |= 0x14; // BOSS (0x10) + SCROLL 2 (0x04)
      enemies.push({ type: 4, x: 184, y: 128 }); // THE DUNGEON GUARDIAN!
    } else {
      // VARIED ACTION-PLATFORMING ROOMS (6 classic NES archetypes rotated & seeded by dungeon!)
      const pattern = (r + dIdx * 2) % 6;
      addDecor();
      if (pattern === 0) {
        // SMB 8-1 Style Pit & Stepping Platforms!
        for (let x = 5; x <= 10; x++) g[10][x] = MT.WATER;
        g[8][5] = MT.PLAT; g[8][6] = MT.PLAT;
        g[7][8] = MT.PLAT; g[7][9] = MT.PLAT;
        g[8][10] = MT.PLAT;
        enemies.push({ type: 1, x: 112, y: 88 });
        enemies.push({ type: 2, x: 192, y: 136 });
      } else if (pattern === 1) {
        // Double-Deck Stone Fortress with Spike Pit & High Road
        g[9][6] = MT.SPIKE; g[9][7] = MT.SPIKE; g[9][8] = MT.SPIKE;
        g[7][4] = MT.PLAT; g[7][5] = MT.PLAT; g[7][6] = MT.PLAT; g[7][7] = MT.PLAT;
        g[7][8] = MT.PLAT; g[7][9] = MT.PLAT; g[7][10] = MT.PLAT;
        g[5][6] = MT.PLAT; g[5][7] = MT.PLAT; g[5][8] = MT.PLAT;
        enemies.push({ type: 3, x: 112, y: 88 });
        enemies.push({ type: 1, x: 176, y: 136 });
        if (dIdx >= 2) enemies.push({ type: 2, x: 88, y: 88 });
      } else if (pattern === 2) {
        // Stepped Pyramid Stairway (classic Castlevania / SMB 8-1!)
        g[9][4] = MT.SOLID; g[9][5] = MT.SOLID; g[8][5] = MT.SOLID;
        g[9][6] = MT.SOLID; g[8][6] = MT.SOLID; g[7][6] = MT.SOLID;
        g[9][9] = MT.SOLID; g[8][9] = MT.SOLID; g[7][9] = MT.SOLID;
        g[9][10] = MT.SOLID; g[8][10] = MT.SOLID; g[9][11] = MT.SOLID;
        g[10][7] = MT.WATER; g[10][8] = MT.WATER;
        enemies.push({ type: 2, x: 144, y: 88 });
        enemies.push({ type: 1, x: 196, y: 136 });
      } else if (pattern === 3) {
        // Vertical Multi-Ledge Shaft / Tower Room
        g[8][3] = MT.PLAT; g[8][4] = MT.PLAT; g[8][5] = MT.PLAT;
        g[6][6] = MT.PLAT; g[6][7] = MT.PLAT; g[6][8] = MT.PLAT; g[6][9] = MT.PLAT;
        g[4][10] = MT.PLAT; g[4][11] = MT.PLAT; g[4][12] = MT.PLAT;
        g[8][10] = MT.PLAT; g[8][11] = MT.PLAT;
        enemies.push({ type: 1, x: 104, y: 72 });
        enemies.push({ type: 3, x: 176, y: 104 });
      } else if (pattern === 4) {
        // Broken Bridge over Abyss with Floating Platforms
        for (let x = 4; x <= 11; x++) g[10][x] = MT.WATER;
        g[9][4] = MT.PLAT; g[9][5] = MT.PLAT;
        g[7][7] = MT.PLAT; g[7][8] = MT.PLAT;
        g[9][10] = MT.PLAT; g[9][11] = MT.PLAT;
        g[5][5] = MT.PLAT; g[5][6] = MT.PLAT; g[5][9] = MT.PLAT; g[5][10] = MT.PLAT;
        enemies.push({ type: 2, x: 112, y: 88 });
        enemies.push({ type: 3, x: 168, y: 120 });
      } else {
        // Twin Spike Traps & Raised Battlements
        g[9][5] = MT.SPIKE; g[9][10] = MT.SPIKE;
        g[8][3] = MT.SOLID; g[8][7] = MT.SOLID; g[8][8] = MT.SOLID; g[8][12] = MT.SOLID;
        g[6][5] = MT.PLAT; g[6][6] = MT.PLAT; g[6][9] = MT.PLAT; g[6][10] = MT.PLAT;
        enemies.push({ type: 1, x: 112, y: 104 });
        enemies.push({ type: 2, x: 196, y: 136 });
        if (dIdx >= 1) enemies.push({ type: 3, x: 88, y: 72 });
      }
      // Extra spice in later dungeons (D3..D5)
      if (dIdx >= 3 && enemies.length < 3 && rand() > 0.4) {
        enemies.push({ type: (r % 3) + 1, x: 152, y: 136 });
      }
    }

    // Apply doorways & ladders AFTER room geometry so exits are ALWAYS unobstructed!
    if (exits.l !== 255) openLeft(g, 9);
    if (exits.r !== 255) openRight(g, 9);
    if (exits.u !== 255) openUp(g, 8);
    if (exits.d !== 255) openDown(g, 8);

    // Extra safety pass: NEVER allow spikes directly beside doorways, checkpoints, or pedestals!
    for (let y = 1; y <= 9; y++) {
      for (let x = 1; x <= 14; x++) {
        if (g[y][x] === MT.SPIKE) {
          const nearDoor = (exits.l !== 255 && x <= 3) || (exits.r !== 255 && x >= 12);
          const nearLadder = (exits.u !== 255 || exits.d !== 255) && Math.abs(x - 8) <= 2;
          if (nearDoor || nearLadder) g[y][x] = MT.AIR;
        }
      }
    }

    // Automated structural audit: verify ZERO traps/walls block any ladder or doorway in this room!
    for (let y = 0; y <= 10; y++) {
      for (let x = 0; x <= 15; x++) {
        const t = g[y][x];
        if (t === MT.LADDER || t === MT.EXIT_UP || t === MT.EXIT_DN) {
          for (const dx of [-1, 1]) {
            const nx = x + dx;
            if (nx >= 0 && nx <= 15 && g[y][nx] === MT.SPIKE) {
              throw new Error(`AUDIT FAIL: Dungeon ${dIdx + 1} Room ${r} has SPIKE beside ladder at (${nx},${y})!`);
            }
          }
        }
      }
    }
    if (exits.u !== 255) {
      if (g[0][8] !== MT.EXIT_UP) throw new Error(`AUDIT FAIL: D${dIdx+1} R${r} missing EXIT_UP`);
      for (let y = 1; y <= 9; y++) {
        if (g[y][8] !== MT.LADDER) throw new Error(`AUDIT FAIL: D${dIdx+1} R${r} blocked UP ladder at y=${y}`);
      }
      if (g[10][8] !== MT.FLOOR) throw new Error(`AUDIT FAIL: D${dIdx+1} R${r} missing floor under UP ladder`);
    }
    if (exits.d !== 255) {
      if (g[10][8] !== MT.EXIT_DN) throw new Error(`AUDIT FAIL: D${dIdx+1} R${r} missing EXIT_DN`);
      for (let y = 5; y <= 9; y++) {
        if (g[y][8] !== MT.LADDER) throw new Error(`AUDIT FAIL: D${dIdx+1} R${r} blocked DOWN ladder at y=${y}`);
      }
      if (g[10][7] !== MT.FLOOR || g[10][9] !== MT.FLOOR) throw new Error(`AUDIT FAIL: D${dIdx+1} R${r} missing floor flanking DOWN ladder`);
    }

    // STRICT SAFE & GROUNDED ENEMY PLACEMENT:
    // 1. NEVER spawn near any doorway/ladder entrance (no immediate player damage!)
    // 2. ALWAYS spawn standing directly on a solid FLOOR / SOLID / PLAT tile with clear AIR above (never floating!)
    const isStandable = t => (t === MT.FLOOR || t === MT.SOLID || t === MT.PLAT);
    const isClear = t => (t === MT.AIR || t === MT.PILLAR || t === MT.TORCH);
    const isSafeCol = col => {
      if (col < 2 || col > 13) return false;
      if (exits.l !== 255 && col <= 4) return false;           // Keep clear of Left entry!
      if (exits.r !== 255 && col >= 11) return false;          // Keep clear of Right entry!
      if ((exits.u !== 255 || exits.d !== 255) && col >= 6 && col <= 10) return false; // Keep clear of Ladder shaft!
      return true;
    };

    const validEnemies = [];
    for (const en of enemies) {
      if (en.type === 4) {
        // Boss spawns safely on right side of Boss Arena (Room 23, col 11 -> x=176, standing on floor y=128)
        en.x = 176;
        en.y = 128;
        validEnemies.push(en);
        continue;
      }
      // Find closest safe column that has real solid ground beneath it and clear headspace!
      let prefCol = Math.min(12, Math.max(3, en.x >> 4));
      let prefRow = Math.min(9, Math.max(2, (en.y + 24) >> 4));
      let placed = null;

      // Search expanding outward from preferred column for a valid grounded spot
      for (let dc = 0; dc <= 10 && !placed; dc++) {
        for (const sign of (dc === 0 ? [0] : [-1, 1])) {
          const c = prefCol + dc * sign;
          if (!isSafeCol(c)) continue;
          // Search downward from preferred row, then scan entire column from row 3..10
          for (let r = prefRow; r <= 10; r++) {
            if (isStandable(g[r][c]) && r >= 3 && isClear(g[r - 1][c]) && isClear(g[r - 2][c])) {
              // Ensure room to stand (avoid spikes/water directly adjacent)
              if (g[r - 1][c] !== MT.SPIKE && g[r][c] !== MT.WATER) {
                placed = { type: en.type, x: c * 16, y: r * 16 - 24 };
                break;
              }
            }
          }
          if (placed) break;
          for (let r = 3; r <= 10; r++) {
            if (isStandable(g[r][c]) && isClear(g[r - 1][c]) && isClear(g[r - 2][c])) {
              placed = { type: en.type, x: c * 16, y: r * 16 - 24 };
              break;
            }
          }
        }
      }
      if (placed) validEnemies.push(placed);
    }

    rooms.push({ g, exits, flags, enemies: validEnemies });
  }
  return rooms;
}

const DUNG_META = [
  { id: 1, bank: 'BANK4', name: 'BLACK WOLF DEN  ', guardian: 'ALPHA FENRIR    ', tileset: 12, enemyChr: 40, song: 3 },
  { id: 2, bank: 'BANK5', name: 'RED WOLF CRYPT  ', guardian: 'BLOODFANG ALPHA ', tileset: 12, enemyChr: 41, song: 3 },
  { id: 3, bank: 'BANK6', name: 'ALLIGATOR MIRE  ', guardian: 'SWAMP KING SOBEK', tileset: 14, enemyChr: 42, song: 4 },
  { id: 4, bank: 'BANK7', name: 'WHITE FOX KEEP  ', guardian: 'FROST NINE-TAIL ', tileset: 14, enemyChr: 43, song: 3 },
  { id: 5, bank: 'BANK8', name: 'YELLOW SHARK RF ', guardian: 'GILDED MEGALODON', tileset: 14, enemyChr: 44, song: 4 },
];

for (let d = 0; d < 5; d++) {
  const m = DUNG_META[d];
  const rooms = generateDungeon(d);
  let out = `; ============================================================================\n`;
  out += `; SOULS OF FIRE - Dungeon ${m.id}: ${m.name.trim()} (24 Interconnected Rooms)\n`;
  out += `; Auto-generated by scripts/build_levels.js -> ${m.bank} ($A000-$BFFF)\n`;
  out += `; ============================================================================\n`;
  out += `.segment "${m.bank}"\n\n`;
  out += `; Fixed header table at $A000 of every Dungeon Data Bank:\n`;
  out += `;   +$00: tileset_chr (1), enemy_chr (1), song_id (1), reserved (1)\n`;
  out += `;   +$04: 16-byte dungeon title ASCII\n`;
  out += `;   +$14: 16-byte guardian name ASCII\n`;
  out += `;   +$24: room_meta_tbl (24 x 16 = 384 bytes: exitL, exitR, exitU, exitD, flags, e0t,e0x,e0y, e1t,e1x,e1y, e2t,e2x,e2y, res,res)\n`;
  out += `;   +$1A4: room_grid_tbl (24 x 88 = 2112 bytes: nibble-packed 16x11 metatiles)\n\n`;

  out += `dung${m.id}_header:\n`;
  out += `    .byte ${m.tileset}, ${m.enemyChr}, ${m.song}, ${d}\n`;
  out += `    .byte "${m.name}"\n`;
  out += `    .byte "${m.guardian}"\n\n`;

  out += `dung${m.id}_room_meta:\n`;
  for (let r = 0; r < 24; r++) {
    const rm = rooms[r];
    const e = [0, 1, 2].map(i => rm.enemies[i] || { type: 0, x: 0, y: 0 });
    out += `    .byte ${rm.exits.l}, ${rm.exits.r}, ${rm.exits.u}, ${rm.exits.d}, $${rm.flags.toString(16).toUpperCase().padStart(2,'0')}`;
    out += `, ${e[0].type},${e[0].x},${e[0].y}, ${e[1].type},${e[1].x},${e[1].y}, ${e[2].type},${e[2].x},${e[2].y}, 0, 0 ; Room ${r}\n`;
  }

  out += `\ndung${m.id}_room_grids:\n`;
  for (let r = 0; r < 24; r++) {
    out += `    ; Room ${r} (88 bytes nibble-packed: hi-nibble=even col, lo-nibble=odd col)\n`;
    const rm = rooms[r];
    for (let y = 0; y < 11; y++) {
      const rowBytes = [];
      for (let x = 0; x < 16; x += 2) {
        const b = ((rm.g[y][x] & 0x0F) << 4) | (rm.g[y][x + 1] & 0x0F);
        rowBytes.push('$' + b.toString(16).toUpperCase().padStart(2, '0'));
      }
      out += `    .byte ${rowBytes.join(',')}\n`;
    }
  }
  fs.writeFileSync(path.join(ROOT, 'src', 'levels', `dungeon${m.id}.s`), out);
}
console.log('Generated all 5 full 24-room dungeons (120 rooms total)!');
