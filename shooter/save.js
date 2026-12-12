// The only boundary between historical storage and current game state.
import { PROFILE_VERSION, createProfile, ACHIEVEMENTS, grantAchievement } from './meta.js';

const record = value => value !== null && typeof value === 'object' && !Array.isArray(value);

function moveChaos(save, campaign) {
  if (record(save.best)) {
    save.best = { ...save.best };
    for (const mode of ['easy', 'normal', 'hard']) {
      const key = mode + '-3';
      if (Object.hasOwn(save.best, key)) {
        save.best[mode + '-5'] = save.best[key];
        delete save.best[key];
      }
    }
  }
  if (record(campaign.claims)) {
    campaign.claims = Object.fromEntries(Object.entries(campaign.claims)
      .map(([key, value]) => [key.replace(/:3$/, ':5'), value]));
  }
  if (Array.isArray(campaign.tickets)) {
    campaign.tickets = campaign.tickets
      .filter(t => t?.source === 'shop' || t?.dungeon < 4)
      .map(t => t.dungeon === 3 ? { ...t, dungeon: 5 } : t);
  }
}

export function readSave(raw) {
  if (!record(raw) || ('campaign' in raw && !record(raw.campaign))) throw new TypeError('Expected a save object');
  const version = Number(raw.campaign?.version ?? 0);
  if (!Number.isInteger(version) || version < 0 || version > PROFILE_VERSION) {
    throw new RangeError('Unsupported campaign version');
  }

  if (version === PROFILE_VERSION || !Object.keys(raw).length) {
    return { ...raw, campaign: createProfile(raw.campaign) };
  }

  const save = { ...raw }, campaign = { ...raw.campaign };
  if (save.settings?.mode === 'relaxed') save.settings = { ...save.settings, mode: 'easy' };
  if (version < 3) moveChaos(save, campaign);
  const profile = createProfile(campaign);
  if (version < 8) {
    const clears = Object.keys(profile.clears);
    for (const { id, dungeon } of ACHIEVEMENTS) {
      if (clears.some(key => key.endsWith(`:abyss:${dungeon}`))) grantAchievement(profile, id);
    }
  }
  return { ...save, campaign: profile };
}

// Import/export tools accept the complete localStorage value, never a bare campaign.
export function convertSave(raw) {
  if (!record(raw) || !['campaign', 'settings', 'best', 'tutorial'].some(key => Object.hasOwn(raw, key))) {
    throw new TypeError('Expected astral-bloom-v1 JSON');
  }
  if (raw.campaign?.version === PROFILE_VERSION && record(raw.campaign)) return raw;
  const save = readSave(raw);
  return { ...save, campaign: { ...raw.campaign, ...save.campaign } };
}
