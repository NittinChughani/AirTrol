import pg from 'pg';
import {handler} from './service.mjs';
import brands from './brands.json' with {type:'json'};
const pool=new pg.Pool({connectionString:process.env.DATABASE_URL,max:2,
  idleTimeoutMillis:10000,connectionTimeoutMillis:5000,statement_timeout:5000});
pool.on('error',()=>console.warn('Database unavailable'));
export default {fetch:handler(pool,brands)};
