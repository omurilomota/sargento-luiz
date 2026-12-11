// Auditoria mecânica da checklist completa.
// Uso: node tools/verificar_tudo.mjs
// - Reprova (exit 1) se houver item `pendente` ou item `done` cuja
//   evidência (caminho#símbolo) não confira no disco.
// - `bloqueado` é reportado à parte, com o motivo na própria linha.
// - Itens `- [ ]` soltos no TODO.md aparecem como avulsos (só lista,
//   não reprova: o TODO tem backlog histórico do TS inteiro).
import { readFileSync, existsSync } from 'node:fs';

const raiz = new URL('..', import.meta.url).pathname.replace(/^\/([a-zA-Z]:)/, '$1');
const checklist = readFileSync(new URL('../docs/CHECKLIST-COMPLETO.md', import.meta.url), 'utf8');
const itens = [];
for (const linha of checklist.split(/\r?\n/)) {
  const m = linha.match(/^-\s*\[(done|pendente|bloqueado)\]\s+(\S+)\s+(.*?)\s*\|\s*evidência:\s*(\S+)$/);
  if (m) itens.push({ status: m[1], id: m[2], titulo: m[3], evidencia: m[4] });
}

let falhas = 0;
const contagem = { done: 0, pendente: 0, bloqueado: 0 };
for (const item of itens) {
  contagem[item.status] += 1;
  // evidência: caminho#símbolo (símbolo é substring buscada no arquivo)
  const [caminho, simbolo] = item.evidencia.split('#');
  const completo = new URL('../' + caminho, import.meta.url);
  if (!existsSync(completo)) {
    console.log(`FALHA ${item.id}: caminho da evidência não existe (${caminho})`);
    falhas += 1;
    continue;
  }
  if (item.status === 'done') {
    const conteudo = readFileSync(completo, 'utf8');
    if (simbolo && !conteudo.includes(simbolo)) {
      console.log(`FALHA ${item.id}: símbolo "${simbolo}" não está em ${caminho}`);
      falhas += 1;
    }
  }
  if (item.status === 'pendente') {
    console.log(`PENDENTE ${item.id}: ${item.titulo}`);
    falhas += 1;
  } else if (item.status === 'bloqueado') {
    console.log(`BLOQUEADO ${item.id}: ${item.titulo}`);
  }
}

let avulsos = 0;
try {
  const todo = readFileSync(new URL('../TODO.md', import.meta.url), 'utf8');
  avulsos = (todo.match(/^- \[ \]/gm) || []).length;
} catch { /* sem TODO, segue */ }

console.log(`\nItens: done=${contagem.done} pendente=${contagem.pendente} bloqueado=${contagem.bloqueado}`);
console.log(`TODO.md com ${avulsos} item(ns) aberto(s) fora da checklist (backlog histórico)`);
if (falhas > 0) {
  console.log(`AUDITORIA REPROVOU: ${falhas} problema(s)`);
  process.exit(1);
}
console.log('AUDITORIA OK: zero pendência executável; bloqueados listados acima.');
