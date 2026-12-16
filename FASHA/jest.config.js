const { jestConfig } = require("@salesforce/sfdx-lwc-jest/config");

module.exports = {
  ...jestConfig,
  modulePathIgnorePatterns: ["<rootDir>/.localdevserver"],
  collectCoverageFrom: [
    "force-app/main/default/lwc/**/*.js",
    "!**/__tests__/**"
  ],
  coverageThreshold: {
    global: { statements: 90, branches: 90, functions: 90, lines: 90 }
  }
};
