import { EVENT_DUNGEONS } from './content.js';
const EVENT_ASSETS = EVENT_DUNGEONS.map(d => d.asset);


const resolveAsset = path => (globalThis.ASTRAL_EMBEDDED_ASSETS?.[path] ?? globalThis.ASTRAL_EMBEDDED_ASSETS?.[path.startsWith('assets/') ? path.slice(7) : `assets/${path}`] ?? path);
const numbered = (root, group, count) => Array.from({ length: count }, (_, index) => resolveAsset(`${root}/${group}/${index}.webp`));

/**
 * Paths for the preprocessed, mobile-sized textures. These resolve transparently
 * through globalThis.ASTRAL_EMBEDDED_ASSETS when bundled in the single-file release,
 * or fall back to standard relative paths.
 */
export function createArtUrls(root = 'assets') {
  const heroes = numbered(root, 'heroes', 4);
  const bosses = numbered(root, 'bosses', 4);
  const enemies = numbered(root, 'enemies', 4);
  const companions = numbered(root, 'companions', 4);
  const secrets = numbered(root, 'secrets', 4);
  const sentinels = numbered(root, 'sentinels', 4);
  const relics = numbered(root, 'relics', 16);
  const tides = numbered(root, 'tides', 4);
  const bloomFx = numbered(root, 'bloom-fx', 4);
  const tideWorlds = numbered(root, 'tide-worlds', 2);
  const tideRelics = numbered(root, 'tide-relics', 6);
  const shieldRelics = numbered(root, 'shield-relics', 11);
  const celestialRelics = numbered(root, 'celestial-relics', 4);
  const balanceRelics = numbered(root, 'balance-relics', 6);
  const astralRelics = numbered(root, 'astral-relics', 6);
  const holyFlameUrl = resolveAsset(`${root}/holy-flame/0.webp`);
  const wardrobeFxUrl = resolveAsset(`${root}/wardrobe-veil/0.webp`);
  const shopItems = numbered(root, 'shop-items', 3);
  const costumes = numbered(root, 'costumes', 12);
  const costumeTickets = numbered(root, 'costume-tickets', 4);
  const worlds = numbered(root, 'worlds', 4);
  const eventBosses = EVENT_ASSETS.map(name => resolveAsset(`${root}/${name}/0.webp`));
  const eventWorlds = EVENT_ASSETS.map(name => resolveAsset(`${root}/${name}-world/0.webp`));
  const asteaUrl = resolveAsset(`${root}/astea/0.webp`);
  const celestialWorldUrl = resolveAsset(`${root}/celestial-world/0.webp`);
  const darkFairyUrl = resolveAsset(`${root}/companions/dark-fairy.webp`);
  // GPT effect sheets (2026-12-11): explosion, hitspark, shockwave, stardust / spellcircle,
  // dangersigil, godrays, beam / prism, petals, nebula, clockwork.
  const combatFx = numbered(root, 'combat-fx', 4);
  const spellFx = numbered(root, 'spell-fx', 4);
  const spellBackdrops = numbered(root, 'spell-backdrops', 4);
  // GPT attack art (2026-12-12): slash, streak, moon, shatter / knife, sunflare, shadowburst, eclipse.
  const lunaFx = numbered(root, 'luna-fx', 4);
  const heroFx = numbered(root, 'hero-fx', 4);
  const nightFx = numbered(root, 'night-fx', 4);
  const dreamFx = numbered(root, 'dream-fx', 4);

  const renderedBosses = [bosses[0], bosses[1], bosses[2], tides[0], tides[1], bosses[3], asteaUrl, ...eventBosses];
  const renderedEnemies = [enemies[0], enemies[1], enemies[2], tides[2], tides[3], enemies[3], enemies[1]];
  const renderedSentinels = [sentinels[0], sentinels[1], sentinels[2], tides[2], tides[3], sentinels[3], sentinels[1]];
  const renderedWorlds = [worlds[0], worlds[1], worlds[2], tideWorlds[0], tideWorlds[1], worlds[3], celestialWorldUrl, ...eventWorlds];
  const renderedHeroes = [...heroes, companions[0], companions[1], companions[2], secrets[0], secrets[1]];
  const renderedRelics = [...relics, ...tideRelics];
  for (let index = 0; index < shieldRelics.length; index++) renderedRelics[index === 10 ? 15 : 22 + index] = shieldRelics[index];
  renderedRelics.push(...celestialRelics, ...balanceRelics, ...astralRelics);

  return {
    heroes: renderedHeroes,
    bosses: renderedBosses,
    enemies: renderedEnemies,
    worlds: renderedWorlds,
    companions,
    secrets,
    sentinels: renderedSentinels,
    relics: renderedRelics,
    baseRelics: relics,
    shopItems,
    costumes,
    costumeTickets,
    tides,
    bloomFx,
    astea: [asteaUrl],
    dark: secrets[2],
    sigil: secrets[3],
    darkFairy: darkFairyUrl,
    holyFlame: holyFlameUrl,
    wardrobeFx: wardrobeFxUrl,
    combatFx,
    spellFx,
    spellBackdrops,
    lunaFx,
    heroFx,
    nightFx,
    dreamFx,
    urls: {
      heroes: renderedHeroes,
      bosses: renderedBosses,
      worlds: renderedWorlds,
      relics: renderedRelics,
      shopItems,
      costumes,
      costumeTickets,
      wardrobeFx: wardrobeFxUrl,
      dark: secrets[2],
      sigil: secrets[3]
    }
  };
}
