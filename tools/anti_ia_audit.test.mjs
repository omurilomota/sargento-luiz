// Mordida do semEpico: fixture com nome épico TEM que ser acusada, e os
// chefes reais do Godot TEM que passar. Se este teste ficar verde com a
// fixture limpa, o portão não morde e é teatro (docs/ANTI-IA.md).
import { readFileSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { auditarEpico } from './anti_ia_audit.mjs';

const raiz = join(dirname(fileURLToPath(import.meta.url)), '..');
const fx = auditarEpico(join(raiz, 'tools/fixtures/anti_ia'),
  (a) => readFileSync(join(raiz, 'tools/fixtures/anti_ia', a), 'utf8'));
const reais = auditarEpico(join(raiz, 'godot/data/bosses'),
  (a) => readFileSync(join(raiz, 'godot/data/bosses', a), 'utf8'));

let falhas = 0;
if (fx.length !== 1 || !fx[0].sujo.includes('PRIME')) {
  console.log('FALHA mordida semEpico: fixture INFERNO PRIME não foi acusada');
  falhas++;
} else {
  console.log('OK mordida semEpico: fixture reprovada como esperado');
}
if (reais.length !== 0) {
  console.log('FALHA semEpico: chefes reais sujos:', JSON.stringify(reais));
  falhas++;
} else {
  console.log('OK semEpico: nenhum chefe real com nome épico');
}
process.exit(falhas ? 1 : 0);
