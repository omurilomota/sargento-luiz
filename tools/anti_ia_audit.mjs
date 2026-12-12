// Auditoria anti-IA em MODO AUDITORIA (docs/ANTI-IA.md): mede e nomeia a
// dívida, nunca bloqueia (exit 0). Portão nasce assim; vira bloqueante por
// área quando o dono aprova o conserto. Cada checagem aqui tem mordida:
// o fixture em tools/fixtures/anti_ia/ viola de propósito e o relatório
// precisa acusá-lo (verificado por tools/anti_ia_audit.test.mjs).
import { readFileSync, readdirSync, writeFileSync, existsSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const raiz = join(dirname(fileURLToPath(import.meta.url)), '..');
const rel = (p) => join(raiz, p);
const ler = (p) => readFileSync(rel(p), 'utf8');
const achados = [];
const achado = (portao, onde, medicao, sugestao) =>
  achados.push({ portao, onde, medicao, sugestao });

// semEpico: nome QUE VAI PRA TELA (nome_exibicao ?? display_name) sem token épico.
const PROIBIDOS = ['PRIME', 'QUEEN', 'KING', 'LORD', 'MASTER', 'ULTRA', 'ALPHA', 'OMEGA', 'MOTHERSHIP', 'SENTINEL'];
function nomeExibicao(textoTres) {
  const ex = textoTres.match(/nome_exibicao\s*=\s*"([^"]*)"/);
  if (ex) return ex[1];
  const id = textoTres.match(/display_name\s*=\s*"([^"]*)"/);
  return id ? id[1] : '';
}
export function auditarEpico(dirBosses, lerArquivo) {
  const lista = [];
  for (const arq of readdirSync(dirBosses)) {
    if (!arq.endsWith('.tres')) continue;
    const nome = nomeExibicao(lerArquivo(arq));
    const sujo = PROIBIDOS.filter((t) => new RegExp(`(^|[^A-Z])${t}([^A-Z]|$)`, 'i').test(nome.toUpperCase().replace(/([a-z])([A-Z])/g, '$1 $2')));
    if (sujo.length) lista.push({ arq, nome, sujo });
  }
  return lista;
}
for (const v of auditarEpico(rel('godot/data/bosses'), (a) => readFileSync(join(rel('godot/data/bosses'), a), 'utf8'))) {
  achado('semEpico', `godot/data/bosses/${v.arq}`, `"${v.nome}" contém ${v.sujo.join(', ')}`, 'Renomear pro cargo/função (ex.: Dispersor).');
}

// semContador: contador de features em texto de venda (cena do menu / README do godot).
for (const alvo of ['godot/scenes/boot/main.tscn', 'godot/README.md']) {
  if (!existsSync(rel(alvo))) continue;
  ler(alvo).split('\n').forEach((linha, i) => {
    if (/\b\d+\s*(fases|chefes|armas|perks|inimigos)\b/i.test(linha) && /text\s*=/.test(linha)) {
      achado('semContador', `${alvo}:${i + 1}`, linha.trim(), 'Trocar o contador pela frase-cápsula (xícaras/crachá).');
    }
  });
}

// semChecklist: todo lugar declara pessoa/revela/custo (schema opcional hoje).
{
  const fonte = ler('godot/scripts/systems/run_state.gd');
  const entradas = fonte.match(/"map_key":\s*"([^"]+)"/g) || [];
  const comCampos = (fonte.match(/"pessoa":/g) || []).length;
  if (entradas.length && comCampos === 0) {
    achado('semChecklist', 'godot/scripts/systems/run_state.gd',
      `${entradas.length} lugares sem pessoa/revela/custo declarados`,
      'Dono preenche os campos (conteúdo é dele); schema vira obrigatório quando ele aprovar.');
  }
}

// semReset: sistema interativo novo precisa persistir (flag no save).
{
  const loot = existsSync(rel('godot/scripts/objects/loot_pickup.gd'))
    ? ler('godot/scripts/objects/loot_pickup.gd') : '';
  if (!/vasculhado_|has_flag|add_flag/.test(loot + ler('godot/scripts/levels/cidade_ruinas.gd'))) {
    achado('semReset', 'godot/scripts/objects/loot_pickup.gd',
      'interativo sem round-trip no save detectado por leitura estática',
      'Toda vasculha/corpo/porta nova grava flag persistente (contrato na F1).');
  }
}

// semSimetria / semIntacto: ainda não medidos automaticamente — dívida nomeada,
// nunca silêncio. (Mordida: estes dois entram quando os mapas da V3 existirem.)
achado('semSimetria', '—', 'não medido ainda (score de espelhamento por pendurar)',
  'Implementar com os distritos da V3; exceção declarada: praça do VIGIA.');
achado('semIntacto', '—', 'não medido ainda (variância/costura por pendurar)',
  'Generalizar a prova do hospital (tiles.test T3) pro Godot no passe de desgaste.');

const porPortao = {};
for (const a of achados) (porPortao[a.portao] ??= []).push(a);
let md = `# Auditoria Anti-IA — modo auditoria (não bloqueia)\n\n`;
md += `Gerado por \`tools/anti_ia_audit.mjs\`. Portões nascem reportando; bloqueiam por área quando o dono aprova o conserto (docs/ANTI-IA.md).\n`;
for (const portao of Object.keys(porPortao)) {
  md += `\n## ${portao} (${porPortao[portao].length})\n\n`;
  for (const a of porPortao[portao]) {
    md += `- **${a.onde}** — ${a.medicao}\n  - conserto sugerido: ${a.sugestao}\n`;
  }
}
writeFileSync(rel('docs/AUDITORIA-ANTI-IA.md'), md);
console.log(`AUDITORIA ANTI-IA: ${achados.length} achado(s) em ${Object.keys(porPortao).length} portão(ões) — relatório em docs/AUDITORIA-ANTI-IA.md`);
for (const a of achados) console.log(`- [${a.portao}] ${a.onde}: ${a.medicao}`);
