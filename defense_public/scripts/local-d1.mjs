import {DatabaseSync} from 'node:sqlite';
import {readFileSync,readdirSync} from 'node:fs';

export function localD1(){
  const db=new DatabaseSync(':memory:'),migrations=new URL('../deploy/cloudflare/migrations/',import.meta.url);
  db.exec('PRAGMA foreign_keys=ON');
  for(const file of readdirSync(migrations).filter(f=>f.endsWith('.sql')).sort())db.exec(readFileSync(new URL(file,migrations),'utf8'));
  function prepare(sql,values=[]){
    return {
      bind(...args){return prepare(sql,args);},
      first(){return db.prepare(sql).get(...values)??null;},
      execute(){
        const statement=db.prepare(sql);
        if(statement.columns().length)return {results:statement.all(...values)};
        statement.run(...values);return {results:[]};
      },
    };
  }
  async function batch(statements){
    // No await between BEGIN and COMMIT: a second request cannot interleave.
    db.exec('BEGIN');
    try{const results=statements.map(s=>s.execute());db.exec('COMMIT');return results;}
    catch(error){db.exec('ROLLBACK');throw error;}
  }
  return {db,DB:{prepare,batch}};
}
