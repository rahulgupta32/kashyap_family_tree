import { getDatabaseHost } from './helpers/disposable-db';

describe('Explicit disposable PostgreSQL host selection', () => {
  const original = process.env.DB_HOST;
  afterEach(() => {
    if (original === undefined) delete process.env.DB_HOST;
    else process.env.DB_HOST = original;
  });
  it.each(['127.0.0.1', 'localhost', 'isolated-postgres'])('honors %s without WSL substitution', host => {
    process.env.DB_HOST = host;
    expect(getDatabaseHost()).toBe(host);
  });
});
