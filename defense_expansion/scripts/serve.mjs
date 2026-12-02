import http from 'node:http';
import fs from 'node:fs/promises';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
const game=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
const server=http.createServer(async(req,res)=>{try{const pathname=decodeURIComponent(new URL(req.url,'http://localhost').pathname);const files={'/balance':'dist/StarGardenExpansionBalanceLab.html','/lab':'dist/StarGardenExpansionBalanceLab.html','/StarGardenExpansionBalanceLab.html':'dist/StarGardenExpansionBalanceLab.html','/':'dist/StarGardenExpansion.html','/StarGardenExpansion.html':'dist/StarGardenExpansion.html','/unlocked':'test-results/unlocked/StarGardenExpansionUnlocked.html','/bright':'dist/StarGardenExpansionBright.html','/unlocked-bright':'test-results/unlocked/StarGardenExpansionUnlockedBright.html'};if(!files[pathname]){res.writeHead(404);res.end('Not found');return;}const bytes=await fs.readFile(path.join(game,files[pathname]));res.writeHead(200,{'Content-Type':'text/html; charset=utf-8','Cache-Control':'no-store'});res.end(bytes);}catch{res.writeHead(500);res.end('Build the standalone game first.');}});
server.listen(Number(process.env.GARDEN_PORT||4178),'127.0.0.1',()=>console.log('Star Garden: http://127.0.0.1:'+server.address().port));
