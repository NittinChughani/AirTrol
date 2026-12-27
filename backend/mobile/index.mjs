import pg from 'pg';
import {createRemoteJWKSet} from 'jose';
import {service} from './service.mjs';

const pool = new pg.Pool({connectionString:process.env.DATABASE_URL,
  max:3, idleTimeoutMillis:10000, connectionTimeoutMillis:7000,
  statement_timeout:8000});
pool.on('error', () => console.warn('Database connection closed'));
const keys = createRemoteJWKSet(new URL('https://www.googleapis.com/oauth2/v3/certs'));
export default service(pool, keys, process.env.GOOGLE_SERVER_CLIENT_ID);
