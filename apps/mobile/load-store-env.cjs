const path = require('path');
const { config } = require('dotenv');

function isStoreBuild(env = process.env) {
  return env.TUTORIX_STORE_BUILD === '1' || env.TUTORIX_STORE_BUILD === 'true';
}

function isQaBuild(env = process.env) {
  return env.TUTORIX_QA_BUILD === '1' || env.TUTORIX_QA_BUILD === 'true';
}

/**
 * Overlay bundle env (QA or store) on the root `.env` so release JS inlines the
 * intended API and legal URLs. QA wins if both flags are set.
 * @param {NodeJS.ProcessEnv} [env]
 * @returns {'qa' | 'store' | false}
 */
function applyBundleEnv(env = process.env) {
  if (isQaBuild(env)) {
    if (isStoreBuild(env)) {
      console.warn(
        '[bundle-env] TUTORIX_QA_BUILD takes precedence over TUTORIX_STORE_BUILD',
      );
    }
    config({
      path: path.resolve(__dirname, '.env.qa'),
      override: true,
    });
    return 'qa';
  }
  if (isStoreBuild(env)) {
    config({
      path: path.resolve(__dirname, '.env.store'),
      override: true,
    });
    return 'store';
  }
  return false;
}

/**
 * @param {NodeJS.ProcessEnv} [env]
 * @returns {boolean}
 */
function applyStoreEnv(env = process.env) {
  return applyBundleEnv(env) === 'store';
}

/**
 * @param {NodeJS.ProcessEnv} [env]
 * @returns {boolean}
 */
function applyQaEnv(env = process.env) {
  return applyBundleEnv(env) === 'qa';
}

module.exports = {
  isStoreBuild,
  isQaBuild,
  applyStoreEnv,
  applyQaEnv,
  applyBundleEnv,
};
