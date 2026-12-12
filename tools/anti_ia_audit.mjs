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

// semSimetria: fração de células iguais ao espelho vertical/horizontal em
// godot/data/generated/migdog.json (biomes.<chave>.rows, 30x20), contando
// TODAS as células — inclusive '.' de chão, que infla a base; o limiar é
// sobre essa contagem. Acima de 0.85 em qualquer eixo vira achado, exceto
// a cidade: exceção declarada (praça do VIGIA), anotada e nunca alertada.
export const LIMIAR_SIMETRIA = 0.85;
export function auditarSimetria(rows) {
  const altura = rows?.length ?? 0;
  const largura = altura ? rows[0].length : 0;
  const total = altura * largura;
  if (!total) return { vertical: 0, horizontal: 0, maximo: 0 };
  let v = 0;
  let h = 0;
  for (let y = 0; y < altura; y++) {
    for (let x = 0; x < largura; x++) {
      if (rows[y][x] === rows[y][largura - 1 - x]) v++;
      if (rows[y][x] === rows[altura - 1 - y][x]) h++;
    }
  }
  const vertical = v / total;
  const horizontal = h / total;
  return { vertical, horizontal, maximo: Math.max(vertical, horizontal) };
}
const medicoesSimetria = [];
{
  const alvo = 'godot/data/generated/migdog.json';
  if (!existsSync(rel(alvo))) {
    achado('semSimetria', alvo, 'não medido (migdog.json ausente)',
      'Regenerar a migração dos mapas e rodar a auditoria de novo.');
  } else {
    let migdog = null;
    try { migdog = JSON.parse(ler(alvo)); } catch { migdog = null; }
    for (const [chave, bioma] of Object.entries(migdog?.biomes ?? {})) {
      if (!Array.isArray(bioma?.rows)) continue;
      const s = auditarSimetria(bioma.rows);
      const excecao = chave === 'cidade';
      const alerta = !excecao && s.maximo > LIMIAR_SIMETRIA;
      const nome = bioma.name ? `${chave} (${bioma.name})` : chave;
      medicoesSimetria.push(
        `- **${nome}** — vertical=${s.vertical.toFixed(3)} horizontal=${s.horizontal.toFixed(3)} máx=${s.maximo.toFixed(3)}` +
        (excecao ? ' — exceção declarada (praça do VIGIA); não vira alerta'
          : alerta ? ` — ALERTA (> ${LIMIAR_SIMETRIA})` : ''));
      if (alerta) {
        achado('semSimetria', `${alvo} → ${nome}`,
          `espelho vertical ${s.vertical.toFixed(3)}, horizontal ${s.horizontal.toFixed(3)} (máx ${s.maximo.toFixed(3)} > ${LIMIAR_SIMETRIA}; contagem de todas as células)`,
          'Quebrar o espelho movendo parede/prop de um lado; conferir o novo score nesta auditoria.');
      }
    }
    if (!medicoesSimetria.length) {
      achado('semSimetria', alvo, 'não medido (migdog.json sem biomas com rows)',
        'Conferir a estrutura biomes.<chave>.rows do JSON gerado.');
    }
  }
}

// semIntacto: lê tools/intacto_probe.json (py -3 tools/intacto_probe.py).
// Limiares calibrados sobre a distribuição medida dos 20 tiles atuais:
// - stddev de luminância < 8 (0-255): tile quase chapado. O piso_asfalto
//   mede 7,69 e o próximo tile, 18,95 — a separação é limpa, sem zona cinza.
// - costura (col 0 vs W-1, linha 0 vs H-1) > 20: degrau médio por canal
//   entre as bordas que se encontram no wrap; hoje 0,00 em todos — as
//   bordas opostas são a mesma moldura constante, o que mascara o defeito,
//   medido pelo salto borda->interior abaixo.
// - salto borda->interior > 30 e > 2x o gradiente interno: moldura de 1px
//   (#2B241C do contorno em godot/tools/normalize_art.py) saltando pro
//   interior bem acima do passo típico entre vizinhos = grade visível a
//   cada tile. Mesma causa-raiz nos tiles: um achado consolidado os nomeia.
export const LIMIARES_INTACTO = { stddev: 8, costura: 20, saltoBorda: 30, razaoSalto: 2 };
export function auditarIntacto(tiles) {
  const achadosTile = [];
  const num = (v) => (Number.isFinite(Number(v)) ? Number(v) : 0);
  const comSalto = [];
  for (const t of tiles) {
    const onde = `godot/assets/sprites/tiles/${t.arquivo}`;
    const stddev = num(t.stddev_luminancia);
    if (stddev < LIMIARES_INTACTO.stddev) {
      achadosTile.push({ onde, medicao:
        `stddev de luminância ${stddev.toFixed(2)} (< ${LIMIARES_INTACTO.stddev}) — tile quase chapado; saturação HSV média ${num(t.saturacao_media_hsv).toFixed(2)}`,
        sugestao: 'Adicionar desgaste/variação legível (mancha, rachadura, passagem) ou outra variante do mesmo material.' });
    }
    const costuraX = num(t.costura_x);
    const costuraY = num(t.costura_y);
    if (Math.max(costuraX, costuraY) > LIMIARES_INTACTO.costura) {
      achadosTile.push({ onde, medicao:
        `costura alta: coluna 0 vs W-1 = ${costuraX.toFixed(2)}, linha 0 vs H-1 = ${costuraY.toFixed(2)} (limiar ${LIMIARES_INTACTO.costura})`,
        sugestao: 'Tornar o tile seamless (bordas opostas casando no wrap) e re-medir.' });
    }
    const salto = Math.max(num(t.salto_borda_x), num(t.salto_borda_y));
    const gradiente = num(t.gradiente_interno);
    if (salto > LIMIARES_INTACTO.saltoBorda && gradiente > 0 && salto > LIMIARES_INTACTO.razaoSalto * gradiente) {
      comSalto.push({ t, salto, gradiente });
    }
  }
  if (comSalto.length) {
    const lista = comSalto
      .map(({ t, salto }) => `${t.arquivo} (${num(t.salto_borda_x).toFixed(1)}/${num(t.salto_borda_y).toFixed(1)}, máx ${salto.toFixed(1)})`)
      .join(', ');
    const moldura = comSalto.every(({ t }) => num(t.cores_borda_unicas) === 1)
      ? '; bordas opostas são a mesma cor constante (cores_borda_unicas=1), por isso costura_x/y medem 0,00' : '';
    achadosTile.push({
      onde: 'godot/assets/sprites/tiles/{piso_,parede_}_*.png',
      medicao: `${comSalto.length}/${tiles.length} tiles com salto borda->interior > ${LIMIARES_INTACTO.saltoBorda} e > ${LIMIARES_INTACTO.razaoSalto}x o gradiente interno${moldura}: ${lista}`,
      sugestao: 'Remover a moldura de 1px dos tiles no normalize_art.py (não tratar a borda da imagem como vizinha de transparente), regenerar e re-medir; conferir a grade a cada 64px no visual.',
    });
  }
  return achadosTile;
}
{
  const alvo = 'tools/intacto_probe.json';
  if (!existsSync(rel(alvo))) {
    achado('semIntacto', '—', 'não medido ainda (tools/intacto_probe.json ausente — rode py -3 tools/intacto_probe.py)',
      'Generalizar a prova do hospital (tiles.test T3) pro Godot no passe de desgaste.');
  } else {
    let dados = null;
    try { dados = JSON.parse(ler(alvo)); } catch { dados = null; }
    const tiles = Array.isArray(dados?.tiles) ? dados.tiles : [];
    if (!tiles.length) {
      achado('semIntacto', alvo, 'não medido (JSON do probe sem tiles)',
        'Rodar py -3 tools/intacto_probe.py e conferir a saída.');
    } else {
      for (const f of auditarIntacto(tiles)) achado('semIntacto', f.onde, f.medicao, f.sugestao);
    }
  }
}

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
if (medicoesSimetria.length) {
  md += `\n## semSimetria — medições por mapa (godot/data/generated/migdog.json)\n\n`;
  md += `Fração de células iguais ao espelho vertical/horizontal contando todas as células (inclusive '.' de chão, que infla a base; o limiar ${LIMIAR_SIMETRIA} é sobre essa contagem). Acima do limiar vira achado acima, exceto a exceção declarada.\n\n`;
  md += medicoesSimetria.join('\n') + '\n';
}
writeFileSync(rel('docs/AUDITORIA-ANTI-IA.md'), md);
console.log(`AUDITORIA ANTI-IA: ${achados.length} achado(s) em ${Object.keys(porPortao).length} portão(ões) — relatório em docs/AUDITORIA-ANTI-IA.md`);
for (const a of achados) console.log(`- [${a.portao}] ${a.onde}: ${a.medicao}`);
