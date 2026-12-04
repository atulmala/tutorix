const path = require('path');
const { config } = require('dotenv');
const { applyDevLanHost, applyGraphqlEndpointAlias } = require('./detect-lan-host.cjs');
const {
  applyBundleEnv,
  isQaBuild,
  isStoreBuild,
} = require('./load-store-env.cjs');

config({ path: path.resolve(__dirname, '../../.env') });
applyBundleEnv();
if (!isStoreBuild() && !isQaBuild()) {
  applyDevLanHost();
}
applyGraphqlEndpointAlias();

module.exports = function (api) {
  api.cache.using(
    () =>
      `${process.env.TUTORIX_STORE_BUILD || ''}|${process.env.TUTORIX_QA_BUILD || ''}|${process.env.DEV_LAN_HOST || ''}|${process.env.NX_GRAPHQL_ENDPOINT || ''}|${process.env.VITE_GRAPHQL_ENDPOINT || ''}|${process.env.VITE_FRONTEND_URL || ''}|${process.env.NX_FRONTEND_URL || ''}`,
  );

  // Simple inline plugin to replace process.env variables with actual values
  const inlineEnvPlugin = function ({ types: t }) {
    return {
      visitor: {
        MemberExpression(path) {
          // Replace process.env['VAR_NAME'] or process.env.VAR_NAME
          if (
            path.node.object &&
            path.node.object.type === 'MemberExpression' &&
            path.node.object.object &&
            path.node.object.object.type === 'Identifier' &&
            path.node.object.object.name === 'process' &&
            path.node.object.property &&
            path.node.object.property.type === 'Identifier' &&
            path.node.object.property.name === 'env' &&
            path.node.property &&
            (path.node.property.type === 'StringLiteral' ||
              path.node.property.type === 'Identifier')
          ) {
            let varName;
            if (path.node.property.type === 'StringLiteral') {
              varName = path.node.property.value;
            } else if (path.node.property.type === 'Identifier') {
              varName = path.node.property.name;
            }

            if (
              varName === 'NX_GRAPHQL_ENDPOINT' ||
              varName === 'GRAPHQL_ENDPOINT' ||
              varName === 'VITE_GRAPHQL_ENDPOINT' ||
              varName === 'DEV_LAN_HOST' ||
              varName === 'GOOGLE_MAPS_API_KEY' ||
              varName === 'VITE_GOOGLE_MAPS_API_KEY' ||
              varName === 'VITE_FRONTEND_URL' ||
              varName === 'NX_FRONTEND_URL'
            ) {
              const value = process.env[varName];
              if (value !== undefined) {
                path.replaceWith(t.stringLiteral(value));
              }
            }
          }
        },
      },
    };
  };

  // Release bundles drop console.log/info/debug; console.warn/error stay for Crashlytics context.
  const removeDebugConsolePlugin = function ({ types: t }) {
    const stripped = new Set(['log', 'info', 'debug']);
    return {
      visitor: {
        CallExpression(path) {
          const callee = path.node.callee;
          if (
            callee.type !== 'MemberExpression' ||
            callee.computed ||
            callee.object.type !== 'Identifier' ||
            callee.object.name !== 'console' ||
            callee.property.type !== 'Identifier' ||
            !stripped.has(callee.property.name)
          ) {
            return;
          }
          if (path.parentPath.isExpressionStatement()) {
            path.parentPath.remove();
          } else {
            path.replaceWith(t.identifier('undefined'));
          }
        },
      },
    };
  };
  const isProduction = api.env('production');

  if (
    process.env.NX_TASK_TARGET_TARGET === 'build' ||
    process.env.NX_TASK_TARGET_TARGET?.includes('storybook')
  ) {
    return {
      presets: [
        [
          '@nx/react/babel',
          {
            runtime: 'automatic',
          },
        ],
      ],
    };
  }

  return {
    presets: [
      ['module:@react-native/babel-preset', { useTransformReactJSX: true }],
    ],
    plugins: isProduction
      ? [inlineEnvPlugin, removeDebugConsolePlugin]
      : [inlineEnvPlugin],
  };
};
