/**
 * GraphQL endpoint for the React Native app.
 *
 * Dev (`__DEV__`) may use localhost / LAN. Release builds allow only production
 * (`TUTORIX_STORE_BUILD`) or staging QA (`TUTORIX_QA_BUILD`) HTTPS hosts; other
 * env values fall back to production so local `.env` cannot ship by accident.
 */

import {
  getBundledReleaseGraphQLEndpoint,
  getMobileBundleTarget,
  logMobileReleaseBuildInfo,
} from './bundle-api-target';

export const PRODUCTION_MOBILE_GRAPHQL_ENDPOINT =
  'https://www.tutorix.tech/api/graphql';

export const PRODUCTION_MOBILE_HOSTS: readonly string[] = [
  'www.tutorix.tech',
  'tutorix.tech',
];

/** Staging hosts allowed in QA release builds (`TUTORIX_QA_BUILD=1` + `.env.qa`). */
export const QA_MOBILE_HOSTS: readonly string[] = [
  'dev.tutorix.tech',
  'dev-admin.tutorix.tech',
];

export function isProductionMobileUrl(value: string): boolean {
  try {
    const url = new URL(value);
    return (
      url.protocol === 'https:' &&
      PRODUCTION_MOBILE_HOSTS.includes(url.hostname.toLowerCase())
    );
  } catch {
    return false;
  }
}

export function isQaMobileUrl(value: string): boolean {
  try {
    const url = new URL(value);
    return (
      url.protocol === 'https:' &&
      QA_MOBILE_HOSTS.includes(url.hostname.toLowerCase())
    );
  } catch {
    return false;
  }
}

/** Release builds: production (store) or staging (QA) HTTPS only — no localhost. */
export function isAllowedReleaseMobileUrl(value: string): boolean {
  return isProductionMobileUrl(value) || isQaMobileUrl(value);
}

const DEV_DEFAULT_ENDPOINT = 'http://localhost:3000/api/graphql';

declare const __DEV__: boolean;

export function isInsecureMobileGraphQLEndpoint(endpoint: string): boolean {
  try {
    const url = new URL(endpoint);
    const host = url.hostname.toLowerCase();
    if (url.protocol !== 'https:') {
      return true;
    }
    return (
      host === 'localhost' ||
      host === '127.0.0.1' ||
      host === '10.0.2.2' ||
      host === '0.0.0.0'
    );
  } catch {
    return true;
  }
}

export function resolveMobileGraphQLEndpoint(options: {
  env?: Record<string, string | undefined>;
  isDev: boolean;
}): string {
  const env = options.env ?? {};
  const fromEnv = (
    env.NX_GRAPHQL_ENDPOINT ||
    env.GRAPHQL_ENDPOINT ||
    env.VITE_GRAPHQL_ENDPOINT ||
    ''
  ).trim();

  if (options.isDev) {
    return fromEnv || DEV_DEFAULT_ENDPOINT;
  }

  if (fromEnv && isAllowedReleaseMobileUrl(fromEnv)) {
    return fromEnv;
  }

  return PRODUCTION_MOBILE_GRAPHQL_ENDPOINT;
}

function isDevRuntime(): boolean {
  return typeof __DEV__ !== 'undefined' && __DEV__;
}

/**
 * Environment variable names (in order of priority):
 * - NX_GRAPHQL_ENDPOINT
 * - GRAPHQL_ENDPOINT
 * - VITE_GRAPHQL_ENDPOINT (root `.env`; copied onto NX_ at Metro load)
 *
 * Release: production HTTPS (`TUTORIX_STORE_BUILD` + `.env.store`) or staging QA
 * (`TUTORIX_QA_BUILD` + `.env.qa`). See `npm run mobile:store:*` and `mobile:qa:*`.
 */
export function getGraphQLEndpoint(): string {
  const isDev = isDevRuntime();

  if (!isDev) {
    logMobileReleaseBuildInfo();
    const endpoint = getBundledReleaseGraphQLEndpoint();
    console.warn(
      '[GraphQL Endpoint - Mobile] Using endpoint:',
      endpoint,
      `(bundle target: ${getMobileBundleTarget()})`,
    );
    return endpoint;
  }

  // Dev: Metro/Babel may still inline process.env; each read must be direct.
  const endpoint = resolveMobileGraphQLEndpoint({
    env: {
      NX_GRAPHQL_ENDPOINT: process.env.NX_GRAPHQL_ENDPOINT,
      GRAPHQL_ENDPOINT: process.env.GRAPHQL_ENDPOINT,
      VITE_GRAPHQL_ENDPOINT: process.env.VITE_GRAPHQL_ENDPOINT,
    },
    isDev: true,
  });

  console.warn('[GraphQL Endpoint - Mobile] Using endpoint:', endpoint);
  return endpoint;
}
