import apiTargetJson from '../../generated/mobile-api-target.json';

/** Avoid importing ./endpoint here — it imports this module (circular init broke URL checks). */
const PRODUCTION_GRAPHQL = 'https://www.tutorix.tech/api/graphql';
const PRODUCTION_FRONTEND = 'https://www.tutorix.tech';
const QA_GRAPHQL = 'https://dev.tutorix.tech/api/graphql';
const QA_FRONTEND = 'https://dev.tutorix.tech';

const ALLOWED_RELEASE_HOSTS = new Set([
  'www.tutorix.tech',
  'tutorix.tech',
  'dev.tutorix.tech',
  'dev-admin.tutorix.tech',
]);

export type MobileBundleApiTarget = {
  target: string;
  graphql: string;
  frontend: string;
  versionName?: string;
  versionCode?: number;
};

const apiTarget = apiTargetJson as MobileBundleApiTarget;

function isAllowedReleaseMobileUrl(value: string): boolean {
  try {
    const url = new URL(value);
    return (
      url.protocol === 'https:' &&
      ALLOWED_RELEASE_HOSTS.has(url.hostname.toLowerCase())
    );
  } catch {
    return false;
  }
}

let loggedReleaseBuildInfo = false;

/** One line in logcat for Play/sideload release builds (grep `Tutorix Build`). */
export function logMobileReleaseBuildInfo(): void {
  if (loggedReleaseBuildInfo) {
    return;
  }
  loggedReleaseBuildInfo = true;
  const target = getMobileBundleTarget();
  console.warn('[Tutorix Build]', {
    versionName: apiTarget.versionName ?? 'unknown',
    versionCode: apiTarget.versionCode ?? 0,
    bundleTarget: target,
    configuredGraphql: apiTarget.graphql ?? '',
    resolvedGraphql: getBundledReleaseGraphQLEndpoint(),
    configuredFrontend: apiTarget.frontend ?? '',
  });
}

/** Baked into the release bundle via mobile-api-target.json (see write-mobile-api-target.sh). */
export function getBundledReleaseGraphQLEndpoint(): string {
  const fromBundle = (apiTarget.graphql ?? '').trim();
  if (fromBundle && isAllowedReleaseMobileUrl(fromBundle)) {
    return fromBundle;
  }
  if (apiTarget.target === 'qa') {
    return QA_GRAPHQL;
  }
  return PRODUCTION_GRAPHQL;
}

export function getBundledReleaseFrontendOrigin(): string {
  const fromBundle = (apiTarget.frontend ?? '').trim().replace(/\/$/, '');
  if (fromBundle && isAllowedReleaseMobileUrl(fromBundle)) {
    return fromBundle;
  }
  if (apiTarget.target === 'qa') {
    return QA_FRONTEND;
  }
  return PRODUCTION_FRONTEND;
}

export function getMobileBundleTarget(): 'qa' | 'store' {
  return apiTarget.target === 'qa' ? 'qa' : 'store';
}