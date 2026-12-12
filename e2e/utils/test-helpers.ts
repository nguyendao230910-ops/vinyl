import { Page, Locator, expect } from '@playwright/test';
import AxeBuilder from '@axe-core/playwright';

// Custom matchers and helpers
export async function checkAccessibility(page: Page, context?: string) {
  const accessibilityScanResults = await new AxeBuilder({ page })
    .withTags(['wcag2a', 'wcag2aa', 'wcag21a', 'wcag21aa'])
    .analyze();

  expect(accessibilityScanResults.violations).toEqual([]);
}

export async function checkNoConsoleErrors(page: Page) {
  const errors: string[] = [];
  page.on('console', (msg) => {
    if (msg.type() === 'error') {
      errors.push(msg.text());
    }
  });
  page.on('pageerror', (error) => {
    errors.push(error.message);
  });
  // Check at end of test
  return () => {
    expect(errors).toEqual([]);
  };
}

export async function checkNo5xxResponses(page: Page) {
  const failedRequests: string[] = [];
  page.on('response', (response) => {
    if (response.status() >= 500) {
      failedRequests.push(`${response.request().method()} ${response.url()} - ${response.status()}`);
    }
  });
  return () => {
    expect(failedRequests).toEqual([]);
  };
}

// iOS-specific helpers
export async function tapElement(page: Page, selector: string) {
  await page.locator(selector).tap();
}

export async function swipeElement(page: Page, selector: string, direction: 'left' | 'right' | 'up' | 'down') {
  const element = page.locator(selector);
  const box = await element.boundingBox();
  if (!box) throw new Error(`Element not found: ${selector}`);

  const startX = box.x + box.width / 2;
  const startY = box.y + box.height / 2;
  let endX = startX;
  let endY = startY;

  switch (direction) {
    case 'left': endX = startX - box.width * 0.8; break;
    case 'right': endX = startX + box.width * 0.8; break;
    case 'up': endY = startY - box.height * 0.8; break;
    case 'down': endY = startY + box.height * 0.8; break;
  }

  await page.mouse.move(startX, startY);
  await page.mouse.down();
  await page.mouse.move(endX, endY, { steps: 10 });
  await page.mouse.up();
}

export async function pullToRefresh(page: Page, selector: string) {
  const element = page.locator(selector);
  const box = await element.boundingBox();
  if (!box) throw new Error(`Element not found: ${selector}`);

  const startX = box.x + box.width / 2;
  const startY = box.y + 20;
  const endY = startY + 100;

  await page.mouse.move(startX, startY);
  await page.mouse.down();
  await page.mouse.move(startX, endY, { steps: 15 });
  await page.waitForTimeout(500);
  await page.mouse.up();
}

// Selectors by role/label (not CSS classes)
export const Selectors = {
  // S01 Onboarding
  onboardingWelcome: () => page.getByRole('heading', { name: /welcome/i }),
  onboardingAppleMusicBtn: () => page.getByRole('button', { name: /apple music/i }),
  onboardingSpotifyBtn: () => page.getByRole('button', { name: /spotify/i }),
  onboardingDemoBtn: () => page.getByRole('button', { name: /demo mode|skip/i }),
  onboardingLoading: () => page.getByRole('status', { name: /loading|connecting/i }),

  // S02 Turntable
  turntableVinyl: () => page.locator('[data-testid="vinyl-record"]').first(),
  turntableTonearm: () => page.locator('[data-testid="tonearm"]').first(),
  turntablePlayPause: () => page.getByRole('button', { name: /play|pause/i }),
  turntableNext: () => page.getByRole('button', { name: /next/i }),
  turntablePrevious: () => page.getByRole('button', { name: /previous/i }),
  turntableShuffle: () => page.getByRole('button', { name: /shuffle/i }),
  turntableRepeat: () => page.getByRole('button', { name: /repeat/i }),
  turntableProgress: () => page.locator('[data-testid="progress-bar"]').first(),
  trackTitle: () => page.locator('[data-testid="track-title"]').first(),
  trackArtist: () => page.locator('[data-testid="track-artist"]').first(),
  trackAlbum: () => page.locator('[data-testid="track-album"]').first(),
  vinylStyleButton: () => page.getByRole('button', { name: /vinyl style|change vinyl/i }),

  // S03 Vinyl Gallery
  vinylGallery: () => page.locator('[data-testid="vinyl-gallery"]').first(),
  vinylStyleCard: (name: string) => page.getByRole('button', { name: new RegExp(name, 'i') }),
  vinylStyleLock: (name: string) => page.locator(`[data-testid="vinyl-${name.toLowerCase()}"]`).getByLabel(/locked|premium/i),

  // S04 Library
  libraryTab: () => page.getByRole('tab', { name: /library/i }),
  librarySearch: () => page.getByRole('searchbox', { name: /search/i }),
  libraryFilterAlbums: () => page.getByRole('button', { name: /albums/i }),
  libraryFilterPlaylists: () => page.getByRole('button', { name: /playlists/i }),
  libraryFilterArtists: () => page.getByRole('button', { name: /artists/i }),
  albumCard: (title: string) => page.getByRole('button', { name: new RegExp(title, 'i') }),
  emptyState: () => page.getByText(/no (library|albums|tracks)/i),
  retryButton: () => page.getByRole('button', { name: /retry/i }),

  // S05 Album Detail
  sleeveTracklist: () => page.locator('[data-testid="tracklist"]').first(),
  trackRow: (title: string) => page.getByRole('button', { name: new RegExp(title, 'i') }),
  playAllButton: () => page.getByRole('button', { name: /play all/i }),
  shuffleButton: () => page.getByRole('button', { name: /shuffle/i }),

  // S07 Widget Config
  widgetConfigSize: (size: string) => page.getByRole('radio', { name: new RegExp(size, 'i') }),
  widgetConfigStyle: (style: string) => page.getByRole('radio', { name: new RegExp(style, 'i') }),
  widgetConfigToggle: (name: string) => page.getByRole('switch', { name: new RegExp(name, 'i') }),
  addToHomeScreen: () => page.getByRole('button', { name: /add to home screen/i }),

  // S08 Appearance
  colorPicker: () => page.locator('[data-testid="color-picker"]').first(),
  themeToggle: () => page.getByRole('switch', { name: /dark mode|theme/i }),
  labelColorPicker: () => page.locator('[data-testid="label-color-picker"]').first(),
  resetColors: () => page.getByRole('button', { name: /reset/i }),

  // S09 Settings
  settingsTab: () => page.getByRole('tab', { name: /settings/i }),
  connectionAppleMusic: () => page.getByRole('switch', { name: /apple music/i }),
  connectionSpotify: () => page.getByRole('switch', { name: /spotify/i }),
  restorePurchases: () => page.getByRole('button', { name: /restore purchases/i }),

  // S10 Premium
  premiumProCard: () => page.getByRole('button', { name: /pro.*lifetime/i }),
  premiumMonthlyCard: () => page.getByRole('button', { name: /premium.*monthly/i }),
  premiumYearlyCard: () => page.getByRole('button', { name: /premium.*yearly/i }),

  // S11 Share
  shareButton: () => page.getByRole('button', { name: /share/i }),
  shareTemplate: (name: string) => page.getByRole('button', { name: new RegExp(name, 'i') }),
  saveImageButton: () => page.getByRole('button', { name: /save image/i }),

  // Toast/Alerts
  toast: (message: string) => page.getByRole('alert', { name: new RegExp(message, 'i') }),
  errorToast: () => page.getByRole('alert').first(),
};

export function getPageSelectors(page: Page) {
  const selectors = {} as Record<string, () => Locator>;
  for (const [key, fn] of Object.entries(Selectors)) {
    selectors[key] = fn.bind(null, page);
  }
  return selectors;
}