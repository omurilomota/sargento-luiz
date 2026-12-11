// Remove blocos [node] duplicados (mesmo parent+name) dos .tscn packados
// fora do editor — o pack em game-mode gravava os filhos da instância
// duas vezes com o mesmo unique_id, e o loader materializava irmãos
// duplicados (o runtime deduplicava apagando o nó mantido junto).
// Uso: node tools/dedup_scenes.mjs godot/scenes/levels/*.tscn
import { readFileSync, writeFileSync } from 'node:fs';

for (const caminho of process.argv.slice(2)) {
  const linhas = readFileSync(caminho, 'utf8').split(/\r?\n/);
  const blocos = []; // {chave, linhas}
  let atual = null;
  for (const l of linhas) {
    if (l.startsWith('[node ')) {
      const nome = (l.match(/name="([^"]+)"/) || [])[1] || '';
      const pai = (l.match(/parent="([^"]*)"/) || [])[1] || '';
      atual = { chave: pai + '|' + nome, linhas: [l] };
      blocos.push(atual);
    } else if (l.startsWith('[') && atual) {
      atual = null;
      blocos.push({ chave: null, linhas: [l] });
    } else if (atual) {
      atual.linhas.push(l);
    } else {
      blocos.push({ chave: null, linhas: [l] });
    }
  }
  const vistos = new Set();
  const saida = [];
  let removidos = 0;
  for (const b of blocos) {
    if (b.chave !== null) {
      if (vistos.has(b.chave)) { removidos++; continue; }
      vistos.add(b.chave);
    }
    saida.push(...b.linhas);
  }
  writeFileSync(caminho, saida.join('\n'), 'utf8');
  console.log(caminho, 'removidos:', removidos);
}
