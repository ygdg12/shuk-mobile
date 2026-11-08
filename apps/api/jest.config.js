module.exports = {
  // `ts` first: `libs/shared/src` also contains stale compiled `.js` siblings, and
  // resolving those instead of the sources would test yesterday's code.
  moduleFileExtensions: ['ts', 'js', 'json'],
  rootDir: 'src',
  testRegex: '.*\\.spec\\.ts$',
  transform: { '^.+\\.(t|j)s$': 'ts-jest' },
  collectCoverageFrom: ['**/*.(t|j)s'],
  coverageDirectory: '../coverage',
  testEnvironment: 'node',
  moduleNameMapper: {
    '^@shuk/shared(.*)$': '<rootDir>/../../../libs/shared/src$1',
  },
};
